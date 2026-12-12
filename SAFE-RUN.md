# SAFE-RUN — running hxmcord without trusting it

You don't have to trust an exe to run it. Run it somewhere disposable.

## 1. quick check first (always, 30 seconds)

```powershell
powershell -ExecutionPolicy Bypass -File Verify-Hxmcord.ps1 -Path .\hxmcord.exe
```

or by hand:

```
certutil -hashfile hxmcord.exe SHA256
```

must equal the sha256 in the README. For a scan without uploading, paste the
hash into https://www.virustotal.com/gui/home/search — the report is for the
exact file.

## 2. one-shot: Windows Sandbox (Windows 10/11 Pro, Enterprise, Education)

The sandbox is a disposable Windows VM in a window. The exe runs inside it;
your PC is outside it; closing the window erases everything.

One-time enable (admin PowerShell, then reboot):

```
dism /online /Enable-Feature /FeatureName:Containers-DisposableClientVM /All /NoRestart
```

Run:

```powershell
powershell -ExecutionPolicy Bypass -File Try-Hxmcord.ps1
```

What it does:

- downloads the latest exe, checks its sha256 against the repo's
  `SHA256SUMS.txt`, deletes it and stops if the hash does not match
- maps three folders into the sandbox:
  - `hxmcord-sandbox\app` — read-only, the verified exe
  - `hxmcord-sandbox\work` — read-write, this is where `input\`, `output\`
    and `logs\` live (on your PC, survives the sandbox)
  - `hxmcord-sandbox\cache` — read-write, browser cache
- boots the sandbox and runs: `--version`, licence `--selftest`, folder
  staging (`--check-files`), browser `--driver-check`, then the tool itself

Inside the sandbox it uses Microsoft Edge, which the sandbox already ships —
no browser install needed. Pass `-Channel ""` to use the bundled chromium
instead (downloads once into `cache\`, then reuses it).

One honest caveat: a sandbox is a **new machine every boot**, and the licence
binds to the machine that activates it. Use the sandbox to inspect and trial
the build. For daily running, use the VM pattern below so activation sticks.

If the sandbox fails to boot: open `hxmcord-sandbox\run.wsb`, set
`<vGPU>Disable</vGPU>`, save, and double-click the file.

## 3. daily: a persistent Windows VM (full isolation, activate once)

`hxmcord.exe` is a native Windows build — it does **not** run on macOS or Linux
directly. On those hosts you run it inside a Windows VM (UTM or Parallels on
Apple silicon, VirtualBox/VMware on Intel and Linux) — same steps as below,
just one layer out. No appetite for a local VM? Section 4 is the rented-Windows
route.

This is the pattern for actually running the tool day to day: full isolation,
and the licence stays valid because the VM is the same machine every time.

Any hypervisor works — VirtualBox (free) is the easy one:

1. install VirtualBox, create a Windows 11 VM: 4 GB RAM, 2 vCPU, 40 GB disk
2. install Windows inside the VM
3. in the VM's network settings, **fix the adapter MAC** (Advanced → MAC
   Address — leave it set, don't regenerate). The licence hash includes the
   MAC; a drifting MAC means a re-activation prompt on every boot
4. copy `hxmcord.exe` into the VM, verify the hash there, then take a
   snapshot named `clean`
5. activate once: `hxmcord.exe --activate <key>`
6. run normally. When you want a factory-fresh box: roll back to `clean`
   and activate again with the same key — instant, because the machine id
   didn't change. No reset burned

Want results to keep across rollbacks? Copy `output\` out of the VM before
rolling back, or run the VM without rollbacks — either way the VM is the
boundary; your host never sees the exe.

USB tethering (`adb`) mode needs real USB passthrough — enable it on the VM
(VirtualBox: Devices → USB). Windows Sandbox cannot do this.

## 4. no local VM: a Windows RDP server (easiest from macOS/Linux)

Rent a Windows VPS with RDP — any provider, a 4 GB class box is plenty — log
in with Remote Desktop, and run the gen there. Nothing Windows-shaped touches
your own machine at all.

1. pick a **dedicated** Windows VPS — not a shared RDP, not a box anyone else
   logs into; the licence binds to it
2. log in over RDP, put `hxmcord.exe` in `C:\hxmcord`
3. verify the hash on the server (`Verify-Hxmcord.ps1`), then
   `hxmcord.exe --activate <key>` — the key now belongs to that server
4. run it there; copy `output\` back over the RDP clipboard

Caveats, straight:

- the key binds to the server's hardware — move servers and you need a reset
- on a shared RDP box your key lives on someone else's machine — don't
- pick a host that's fine with this kind of workload before you fill it

## 5. no Pro edition, no VM: Sandboxie-Plus

Free and open source: https://sandboxie-plus.com

1. install Sandboxie-Plus
2. right-click `hxmcord.exe` → **Run Sandboxed** → any box
3. everything it writes/registers lands in the sandbox; delete the box to
   wipe it

This is a process sandbox, not a virtual machine — lighter to set up, weaker
wall than virtualization (it isolates files and registry, not the kernel).
For a hard boundary use the VM in section 3.

## 6. what actually leaves the machine

Inside whatever box you pick, the exe talks to:

- the licence server (activation, heartbeat, updates)
- the proxies you put in `input\proxies.txt`
- your mailbox provider's API
- the captcha provider
- Discord — through the browser it drives, via your proxy

That's the whole list. There is no telemetry endpoint, no second update
source, and the updater only installs artifacts signed by the licence key.

## 7. the fine print

- activation binds your key to machine GUID + volume serial + MAC — run the
  VM on a fixed MAC so it stays one machine
- resets are manual: ask whoever sold you the key, same as the README says
- a hash mismatch is the one thing that means stop — the scripts enforce it
