# hxmcord

Current build: **1.5.3** — `hxmcord.exe`, Windows 64-bit.

> [!TIP]
> **🛡️ No exe should be run blind — so don't run ours blind either. Here's a proper guide to try it without risking your setup.**
>
> Three ways to run the gen in isolation, full steps in **[SAFE-RUN.md](SAFE-RUN.md)**:
>
> 1. **One-shot — Windows Sandbox** (Pro/Enterprise/Education): `Try-Hxmcord.ps1` — hash-checked, nothing installs, everything disappears with the window.
> 2. **Daily — a persistent Windows VM**: activate once inside, snapshot, roll back when done on any Windows edition. On macOS/Linux the exe is Windows-native — run it in a Windows VM, or a rented Windows RDP server (SAFE-RUN.md §3-4).
> 3. **Home edition — Sandboxie-Plus**: right-click → Run sandboxed; delete the box to wipe it.
>
> And check any copy before it runs: **`Verify-Hxmcord.ps1`** matches it against [SHA256SUMS.txt](SHA256SUMS.txt), or look the sha256 up on [VirusTotal](https://www.virustotal.com/gui/home/search).


## download

Grab `hxmcord.exe` from the [latest release](../../releases/latest).

Verify it if you like — the sha256 is on the release page:

```powershell
certutil -hashfile hxmcord.exe SHA256
```

Or run the verifier — it checks the file against every hash in
[`SHA256SUMS.txt`](SHA256SUMS.txt), the repo's record of every build ever
published:

```powershell
powershell -ExecutionPolicy Bypass -File Verify-Hxmcord.ps1 -Path .\hxmcord.exe
```

Want a scan report for the exact file without uploading anything? Paste the
sha256 into [VirusTotal](https://www.virustotal.com/gui/home/search) — it
looks the file up by hash.


Every release also gets a GitHub build attestation. Verify it end-to-end:

```
gh attestation verify hxmcord.exe --repo notherveo/hxmcord
```

## setup

1. Put `hxmcord.exe` in **its own folder — `C:\hxmcord` is ideal.**

   > ⚠️ **Do not run it from OneDrive, Desktop, Documents, Downloads or Program
   > Files.** It writes `input/`, `output/`, `logs/` and `data/` next to itself,
   > and those folders either block that or silently redirect it to the cloud.
   > Running it from a OneDrive folder is the single most common problem.

   ```powershell
   mkdir C:\hxmcord
   move hxmcord.exe C:\hxmcord\
   cd C:\hxmcord
   ```

2. Activate your key:

   ```
   hxmcord.exe --activate YOUR-KEY-HERE
   ```

3. You'll get a welcome screen. After that just run `hxmcord.exe`.

If the folder genuinely can't be written to, the tool says so and puts its files
in `%LOCALAPPDATA%\hxmcord` instead rather than dying — but `C:\hxmcord` is the
right answer.

## files it makes

```
input/config.json     settings — every option, commented
input/proxies.txt     one proxy per line
input/accounts.txt    optional
output/               your results
logs/                 run logs
data/                 do not touch
nopecha/              solver extension — created automatically
```

Nothing lives inside the exe. Edit the config, close it, run it again — changes
apply on next launch.

## commands

```
hxmcord.exe                 run it
hxmcord.exe --activate KEY  bind this machine to your key
hxmcord.exe --status        show your licence and where the files are
hxmcord.exe --check-files   just create the folders
hxmcord.exe --driver-check  confirm the bundled browser driver starts
hxmcord.exe --version       version number
```

## licence

One key, one machine. The key binds to your hardware on first activation.

Updates are automatic — the tool checks on launch and replaces itself when a new
build is out. Nothing to re-download by hand.

If your hardware changes (new motherboard, new drive) you'll need a HWID reset.
Get in touch with the key you bought.

## requirements

- Windows 10 or 11, 64-bit
- Google Chrome installed (the tool drives a real browser profile)

## captcha

The solver extension is built in — nothing to install or configure. It stages
itself to `data/ninecaptcha/ext` on first run and your licence binds the keys.

If a run reports it cannot find the extension, the folder you launched from
isn't writable — see setup above.

## troubleshooting

**"key is bound to another machine"** — the key was activated on different
hardware. Ask for a HWID reset.

**"this key has been revoked" / "expired"** — contact whoever sold you the key.

**"licence server unreachable"** — your firewall or antivirus is blocking
`hxmcord.exe`. Allow it outbound on port 8080, or check that you have internet.

**Antivirus flags the exe** — some engines flag anything unsigned and packed.
It's a false positive, but check the sha256 against the release page before you
trust a copy from anywhere that isn't this repo. If you want to watch it run somewhere disposable
first, `Try-Hxmcord.ps1` boots the tool in Windows Sandbox — steps in
SAFE-RUN.md.
