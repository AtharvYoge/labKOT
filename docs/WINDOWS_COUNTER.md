# LabKOT Counter — Windows deployment

Restaurant owners install **LabKOT Counter Setup.exe**. They do **not** need Flutter, Dart, Android Studio, Git, Node, or a terminal.

Waiter and Kitchen Android apps are unchanged: they still use Find Counter / manual IP against HTTP **8765** and UDP discovery **8766**.

---

## Customer install

1. Download `LabKOT Counter Setup.exe`.
2. Run the installer (Windows will ask for administrator permission for Program Files + firewall).
3. Keep **Create a Desktop shortcut** checked if you want a desktop icon.
4. Leave **Start LabKOT Counter when Windows starts** unchecked unless the restaurant wants Counter to open at logon.
5. Finish and launch Counter.
6. Open **Settings**. Confirm **Status: Online**, copy the LAN IP, port **8765**.
7. Put Waiter/Kitchen tablets on the **same Wi‑Fi/LAN** and use Find Counter or paste the IP.

Persistent restaurant data (not in Program Files):

`%LOCALAPPDATA%\LabKOT\Counter\`

| Path | Contents |
|------|----------|
| `restaurant_pos.db` | SQLite (orders, menu, config) |
| `backups\` | Daily copies (`restaurant_pos-YYYYMMDD.db`, last 7) |
| `logs\` | `counter-YYYYMMDD.log` (last 7 days) |

---

## Build machine prerequisites (developers only)

- Windows 10/11 x64
- [Flutter](https://docs.flutter.dev/get-started/install/windows) with **Windows desktop** enabled (`flutter config --enable-windows-desktop`)
- Visual Studio 2022 with **Desktop development with C++**
- [Inno Setup 6](https://jrsoftware.org/isinfo.php) (`ISCC.exe`)
- This repository

Customers need none of these.

### Exact build command

From `restaurant_pos/` in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File tool/build_windows_counter.ps1
```

Equivalent steps:

```powershell
dart run tool/validate_release.dart
flutter build windows --release -t lib/main_billing.dart --dart-define=LABKOT_VERSION_NAME=1.0.0 --dart-define=LABKOT_VERSION_CODE=1
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" /DMyAppVersion=1.0.0 installer\windows\labkot_counter.iss
```

**Do not** run `flutter build windows` without `-t lib/main_billing.dart` — the default entry is Waiter.

The script also writes `dist/windows/latest.json` (version, installer name, SHA‑256, size) — the manifest installed Counters use to detect updates.

### Brand icon

`windows/runner/resources/app_icon.ico` is built from the official LabKOT logo (`windows/runner/resources/labkot_logo.png`). It is referenced by `Runner.rc` (window/taskbar/exe) and `SetupIconFile` in the Inno script (installer exe). To regenerate:

```powershell
dart run tool/generate_windows_icon.dart
```

### GitHub Actions (Windows runner)

Workflow: `.github/workflows/windows-counter.yml` on `windows-latest`.

It installs Flutter (stable) and Inno Setup 6, then runs the **same** local command:

```powershell
powershell -ExecutionPolicy Bypass -File tool/build_windows_counter.ps1
```

That script still compiles `installer/windows/labkot_counter.iss`. The job uploads `dist/windows/LabKOT Counter Setup.exe` as the `labkot-counter-setup` artifact (30-day retention). It does **not** create a GitHub Release — releases are published by the separate workflow below.

Download: Actions → **Windows Counter installer** → latest run → Artifacts.

### Publishing a release (auto-update feed)

Workflow: `.github/workflows/windows-counter-release.yml`.

1. Bump `version:` in `pubspec.yaml` (e.g. `1.0.1+2`) and merge to `main`.
2. Tag and push: `git tag counter-v1.0.1 && git push origin counter-v1.0.1`.
3. The workflow verifies the tag matches pubspec, builds with the same script, then publishes a GitHub Release containing:
   - `LabKOT-Counter-Setup-1.0.1.exe`
   - `latest.json` (version + SHA‑256 + size)

Installed Counters poll `https://github.com/AtharvYoge/labKOT/releases/latest/download/latest.json` (override with `--dart-define=LABKOT_UPDATE_FEED_URL=...`; empty disables updates). Release assets must be publicly downloadable for customer machines — if the repository is private, host these two files on any HTTPS URL and point the dart-define at it.

### In-app auto-update (customer experience)

Customers never use GitHub, Flutter, a terminal, or USB media:

1. Counter (Windows release build) checks the feed ~20s after launch and every 12 hours. Offline restaurants are unaffected — background failures are silent.
2. When a newer version is published, an **Update available** chip appears in the Counter app bar and in **Settings → Software update**.
3. Staff click **Install update** and confirm. Counter downloads the installer to the system temp folder, verifies its **SHA‑256 and size** against the manifest, launches it silently (`/SILENT /AUTORELAUNCH=1`), and exits.
4. The installer waits for the single-instance mutex to clear, replaces binaries in Program Files **only**, and reopens Counter as the same Windows user.

Data safety: updates never write, delete, or migrate anything under `%LOCALAPPDATA%\LabKOT\Counter` — SQLite database, backups, logs, and configuration survive every update. If a download fails verification, nothing is installed and Counter keeps running.

### Output

| Artifact | Location |
|----------|----------|
| Unpackaged release | `build/windows/x64/runner/Release/labkot.exe` (+ DLLs + `data/`) |
| Versioned installer | `dist/windows/LabKOT-Counter-Setup-1.0.0.exe` |
| Customer filename | `dist/windows/LabKOT Counter Setup.exe` |

Installer technology: **Inno Setup 6**. Product **LabKOT Counter**, publisher **LabKOT**, install dir `{autopf}\LabKOT\Counter`.

### Versioning

Bump `version:` in `pubspec.yaml` (example `1.0.1+2`). The PowerShell script reads `1.0.1` and passes `/DMyAppVersion=1.0.1` to Inno. Flutter maps the same version into `labkot.exe` resources.

### Upgrade

Run a newer Setup.exe over the existing install. Binaries in Program Files are replaced. `%LOCALAPPDATA%\LabKOT\Counter\restaurant_pos.db` is **not** touched.

### Uninstall

Windows Apps & Features → LabKOT Counter. Firewall rules named `LabKOT Counter HTTP` / `Discovery` / `Discovery Out` are removed. The uninstaller asks before deleting the database; **No is the default**. Reinstalling Setup.exe reuses the preserved DB.

### Rollback

Keep the previous `LabKOT-Counter-Setup-{version}.exe`. Uninstall is optional; installing an older Setup over the current binaries is enough if the schema version in SQLite is still compatible (`DatabaseService.dbVersion`). Always keep a copy from `backups\`.

### Firewall

Idempotent `installer/windows/firewall.ps1` (Private profile only):

- Inbound TCP **8765** → `labkot.exe` (`LabKOT Counter HTTP`) — Waiter/Kitchen HTTP + WebSocket
- Inbound UDP **8766** (`LabKOT Counter Discovery`)
- Outbound UDP **8766** (`LabKOT Counter Discovery Out`)

Counter **sends** UDP beacons to 8766; tablets **listen**. Inbound 8766 on the PC is unused by current protocol but installed as requested. Public profile is not opened.

### Auto-start

Optional installer task, **default off**. Writes HKCU `Software\Microsoft\Windows\CurrentVersion\Run` → `LabKOT Counter`. Single-instance mutex `Local\LabKOTCounterSingleton` focuses the existing window instead of starting a second HTTP/SQLite process.

### LAN IP

Counter lists IPv4 adapters, skips `127.0.0.0/8`, `0.0.0.0`, and `169.254.0.0/16`, prefers RFC1918 (`10/8`, `172.16/12`, `192.168/16`). Settings → **Refresh Network** (Windows also refreshes every 15s). The IP is never hardcoded.

---

## Smoke-test checklist

Run on a clean Windows PC **without Flutter**.

1. Clean Windows machine, no Flutter installed.
2. Install `LabKOT Counter Setup.exe`.
3. Launch Counter from Desktop or Start Menu.
4. Settings shows HTTP listening on **8765** (Status Online).
5. WebSocket hub health is OK (same HTTP server `/ws`).
6. UDP discovery health is OK (or a warning if the AP blocks UDP — manual IP still works).
7. LAN IP is a private IPv4, not `127.0.0.1`.
8. Windows Firewall has the LabKOT Private rules.
9. Android Waiter **Find Counter** (or typed IP) connects — **do not** change Waiter code.
10. Android Kitchen **Find Counter** connects — **do not** change Kitchen code.
11. Waiter order appears on Kitchen.
12. Kitchen status updates sync back to Counter.
13. Quit and reopen Counter; tables/config remain.
14. Restart Windows.
15. If auto-start was checked, Counter launches once (not twice).
16. `restaurant_pos.db` still present under LocalAppData.
17. Install a newer Setup.exe over the existing install.
18. Database still intact after upgrade.
19. Uninstall, choose **No** to deleting data; folder remains.
20. Reinstall; Counter shows the same restaurant data.
21. Occupy port 8765 with another process; Counter shows a port-in-use message and does **not** change port.
22. If UDP beacon fails, HTTP/manual IP still works.
23. Launch Counter twice; one window, one server.
24. Confirm Waiter/Kitchen networking files were not modified (`RemoteNetworkBackend`, `SyncClientService`, `ServerConfig` client flow, UDP payload `LABKOT|<port>`, connection screen).
25. Publish a newer `counter-v*` release; within 12h (or after relaunch) the **Update available** chip appears.
26. Settings → Software update → **Install update**: Counter closes, reinstalls silently, reopens on the new version.
27. After the auto-update, `restaurant_pos.db`, `backups\`, `logs\`, and all settings are unchanged.

---

## Developer run (unpackaged)

```powershell
flutter run -d windows -t lib/main_billing.dart
```

SQLite then uses `%LOCALAPPDATA%\LabKOT\Counter\restaurant_pos.db` (not Program Files, not `.dart_tool`). A one-time copy from the old FFI `.dart_tool` path runs only if the new file does not exist.
