# Restaurant POS — LAN Server Setup

The **billing app** is the master: it owns SQLite and runs the HTTP + WebSocket server on port **8765**.

Waiter and kitchen apps are **clients** — they do not store operational data locally.

## Startup order (required)

1. Start **billing** first and wait until the debug banner shows **CONNECTED** / server running.
2. Start **waiter** and **kitchen**.

If billing is not running, clients show **“Waiting for Billing Server…”** and retry every 2 seconds.

## Choose the right host (`server_config.dart`)

| Scenario | Configuration | Client connects to |
|----------|---------------|-------------------|
| Waiter + billing on **same emulator/phone** (two app installs) | `ServerConfig.configureSameDevice()` | `127.0.0.1:8765` |
| Waiter on emulator, server on **Mac/PC host** | `ServerConfig.configureAndroidEmulatorToHost()` | `10.0.2.2:8765` |
| **Real tablets** on restaurant Wi‑Fi | `ServerConfig.configureRestaurantLan('192.168.1.23')` | billing tablet IP |
| Custom | `ServerConfig.configureHost('10.0.2.15')` | any IPv4 |

Set configuration in `main.dart` / `main_billing.dart` **before** `runApp()`:

```dart
void main() {
  // Example: two physical tablets
  // ServerConfig.configureRestaurantLan('192.168.1.23');
  runApp(const WaiterApp());
}
```

### Android emulator notes

- `127.0.0.1` inside an app = **that device only**. Works when billing and waiter are on the **same** emulator instance.
- `10.0.2.2` = special alias to your **development machine** (host), not another emulator.
- Two different emulators: use the billing emulator’s IP (check billing app logs for `Reachable at x.x.x.x:8765`) and `ServerConfig.configureHost('10.0.2.15')`.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Connection refused | Start billing app first; confirm port 8765 is listening (billing logs `[POS-SERVER] Server listening`). |
| DISCONNECTED on waiter | Wrong `ServerConfig` mode — switch using table above. |
| Blank tables | Wait for retry UI; verify billing banner shows server running. |
| Works on emulator, not on tablets | Use `configureRestaurantLan` with billing tablet Wi‑Fi IP; same network required. |

## Logs

Filter logcat / console:

- `[POS-SERVER]` — billing master
- `[POS-CLIENT]` — waiter/kitchen
- `[POS-SYNC]` — state reload
- `[POS-ERROR]` — failures, timeouts

## Architecture (unchanged)

- WebSocket push: `state_updated` → clients reload from `GET /api/state`
- SQLite only on billing device
- Role-isolated flavors: waiter / kitchen / billing
