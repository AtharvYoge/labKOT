# Restaurant POS — LAN Server Setup

The **billing / Counter app** is the master: it owns SQLite and runs the HTTP + WebSocket server on port **8765**. It also advertises itself on UDP **8766** so floor tablets can find it.

Waiter and kitchen apps are **clients** — they do not store operational data locally.

## Play Store / restaurant tablets (no rebuild)

1. Start **LabKOT Counter** on the billing computer. Confirm it is on restaurant Wi‑Fi. Copy the IP from **Counter → Settings** if needed.
2. Install **Waiter** or **Kitchen** from Play Store (or an APK). First launch opens **Connect to Counter**.
3. Tap **Find Counter**, or type the Counter IP and **Connect**.
4. The tablet saves that IP and reconnects after app restart or a brief disconnect.

Do **not** hardcode `127.0.0.1` or a developer-machine IP in `main.dart`. Floor apps persist the address chosen on the device.

## Startup order

1. Start **Counter** first until it shows the LAN server running.
2. Start **Waiter** / **Kitchen** and connect if prompted.

If Counter is down after a tablet already has a saved IP, the apps retry that host automatically and show an actionable error (Wi‑Fi, start Counter, copy IP from Settings).

## Developer / emulator shortcuts

These are optional. Production tablets use the connection screen.

| Scenario | Configuration | Client connects to |
|----------|---------------|-------------------|
| Waiter + billing on **same emulator/phone** | Type `127.0.0.1` on the connection screen (debug builds) or `ServerConfig.configureSameDevice()` | `127.0.0.1:8765` |
| Waiter on emulator, server on **Mac/PC host** | Type `10.0.2.2` on the connection screen | `10.0.2.2:8765` |
| **Real tablets** on restaurant Wi‑Fi | Find Counter or type the billing device IP | billing tablet IP |
| Tests | `ServerConfig.configureHost('127.0.0.1', portOverride: …)` | loopback test port |

### Android emulator notes

- `127.0.0.1` inside an app = **that device only**. Works when billing and waiter are on the **same** emulator instance.
- `10.0.2.2` = special alias to your **development machine** (host), not another emulator.
- Two different emulators: use the billing emulator’s IP (Counter → Settings) on the Waiter connection screen.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Connection refused | Start Counter first; copy the IP from Counter → Settings; same Wi‑Fi (not cellular). |
| Timed out / unreachable | Tablet is on the wrong network or the IP is stale. Re-enter the IP or tap Find Counter. |
| DISCONNECTED after restart | Confirm the saved IP still matches Counter → Settings. Use a different Counter to re-enter. |
| Find Counter finds nothing | UDP may be blocked on the AP. Type the IP manually — HTTP/WebSocket still work. |
| Works on emulator, not on tablets | Use the billing tablet Wi‑Fi IP, not `127.0.0.1`. |

## Logs

Filter logcat / console:

- `[POS-SERVER]` — billing master
- `[POS-CLIENT]` — waiter/kitchen
- `[POS-SYNC]` — state reload
- `[POS-ERROR]` — failures, timeouts

## Architecture (unchanged)

- HTTP + WebSocket on port 8765 (`GET /api/state`, `/ws`)
- UDP beacon on 8766 is discovery only — it does not replace LAN sync
- SQLite only on the billing device
- Role-isolated flavors: waiter / kitchen / billing
