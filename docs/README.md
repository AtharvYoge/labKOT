# LabKOT — Engineering Documentation

> **Status:** Active development · **Package:** `restaurant_pos` · **Version:** `1.0.0+1` · **Last updated:** 2026-07-18

LabKOT is a **role-isolated restaurant POS** built with Flutter. Three Android product flavors share one codebase:

| Flavor | Application ID | Entry point | Role |
|--------|----------------|-------------|------|
| **Waiter** | `com.labkot.waiter` | `lib/main.dart` | Floor tables, menu, orders |
| **Billing** | `com.labkot.billing` | `lib/main_billing.dart` | Master server + SQLite + payments |
| **Kitchen** | `com.labkot.kitchen` | `lib/main_kitchen.dart` | Kitchen display / status updates |

Billing owns persistence and runs a LAN HTTP + WebSocket server on port **8765**. Waiter and kitchen are thin clients.

---

## Product Vision

Stop shouting across the kitchen. LabKOT synchronizes **table state**, **orders**, and **billing** across dedicated waiter, kitchen, and cashier devices on the restaurant LAN — without requiring cloud connectivity for day-to-day service.

See [PRD.md](./PRD.md) for the full product requirements.

---

## Screenshots

> **Needs Verification / Placeholder** — Product screenshots are not yet checked into this repository.

| Role | Suggested capture |
|------|-------------------|
| Waiter | Tables grid with status colors |
| Kitchen | Dark kitchen dashboard with order cards |
| Billing | Billing queue with bill summary cards |

---

## Architecture Overview

```text
┌─────────────┐     HTTP/WS      ┌──────────────────────────────┐
│ Waiter App  │ ───────────────► │  Billing Master (port 8765)  │
└─────────────┘                  │  • OrderService.master()     │
┌─────────────┐     HTTP/WS      │  • SQLite (restaurant_pos.db)│
│ Kitchen App │ ───────────────► │  • LocalServerService        │
└─────────────┘                  │  • WebSocket hub             │
                                 └──────────────────────────────┘
```

Full diagrams: [Architecture.md](./Architecture.md)

---

## Folder Structure

```text
restaurant_pos/
├── docs/                 ← This knowledge base
├── lib/
│   ├── main*.dart        Entry points (waiter / billing / kitchen)
│   ├── *_app.dart        MaterialApp shells per role
│   ├── screens/          Full-page UI
│   ├── widgets/          Reusable UI
│   ├── models/           Domain types
│   ├── services/         Business logic, DB, network
│   ├── providers/        OrderProvider (InheritedNotifier)
│   ├── data/             Static menu + default tables
│   └── utils/            Formatters, mappers
├── android/              Flavors: waiter, billing, kitchen
├── ios/ macos/ linux/ windows/ web/   Platform scaffolds (flavors Android-first)
├── test/                 Unit + widget tests
└── pubspec.yaml
```

---

## Installation

```bash
cd restaurant_pos
flutter pub get
```

**Requirements**

- Flutter SDK compatible with Dart `^3.12.0`
- Android emulator or device (primary target)
- Billing app started **before** waiter/kitchen

---

## Development Setup

1. Clone: `git@github.com:AtharvYoge/labKOT.git`
2. `cd restaurant_pos && flutter pub get`
3. Start an Android emulator (or connect a device)
4. Start **billing** first, then waiter and/or kitchen

### Server host configuration

Clients resolve the billing host via `ServerConfig` (`lib/services/network/server_config.dart`):

| Mode | Host | When to use |
|------|------|-------------|
| `sameDevice` (default on Android) | `127.0.0.1` | Both apps on same emulator/device |
| `androidEmulatorToHost` | `10.0.2.2` | Billing on host machine |
| `restaurantLan` | Billing Wi‑Fi IP | Physical tablets |

See `lib/services/network/LAN_SETUP.md`.

---

## Running Apps

```bash
# Billing (master) — start first
flutter run --flavor billing -t lib/main_billing.dart -d <device>

# Waiter
flutter run --flavor waiter -t lib/main.dart -d <device>

# Kitchen
flutter run --flavor kitchen -t lib/main_kitchen.dart -d <device>
```

List devices: `flutter devices`

---

## Desktop Setup

Platform folders (`macos/`, `windows/`, `linux/`) exist from the Flutter template. **Primary development and flavors are Android.** Desktop billing as a dedicated master is **Planned** — not productized yet. SQLite FFI is configured for desktop platforms in `DatabaseService` for local/test use.

---

## Flutter Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run --flavor <waiter|billing|kitchen> -t <entry> -d <device>
```

---

## Build Commands

```bash
# Debug APKs
flutter build apk --flavor billing -t lib/main_billing.dart --debug
flutter build apk --flavor waiter -t lib/main.dart --debug
flutter build apk --flavor kitchen -t lib/main_kitchen.dart --debug

# Release (currently uses debug signing — see DEPLOYMENT.md)
flutter build apk --flavor billing -t lib/main_billing.dart --release
```

---

## Environment Variables

**None implemented today.** Host/port configuration is code-level via `ServerConfig`. No `.env` file is used.

> **Planned:** Environment / runtime config for restaurant LAN IP without rebuilds.

---

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Connection refused | Start billing first; confirm `[POS-SERVER] Server listening` |
| Waiting for Billing Server… | Clients retry every 2s — check `ServerConfig` mode |
| Blank tables | Wait for first successful `GET /api/state` |
| Works on emulator, not tablets | Use `ServerConfig.configureRestaurantLan('<billing-ip>')` |
| Log filters | `[POS-SERVER]`, `[POS-CLIENT]`, `[POS-SYNC]`, `[POS-WS]`, `[POS-ERROR]` |

---

## Documentation Index

| Document | Description |
|----------|-------------|
| [PRD.md](./PRD.md) | Product requirements |
| [Architecture.md](./Architecture.md) | System design |
| [Rules.md](./Rules.md) | Engineering handbook |
| [Phases.md](./Phases.md) | Project phases & completion |
| [Design.md](./Design.md) | Design system |
| [Memory.md](./Memory.md) | Living project memory |
| [API.md](./API.md) | HTTP + WebSocket API |
| [DATABASE.md](./DATABASE.md) | SQLite schema |
| [HARDWARE.md](./HARDWARE.md) | QuiKOT hardware (Planned) |
| [DEPLOYMENT.md](./DEPLOYMENT.md) | Builds & release |
| [RELEASE.md](./RELEASE.md) | Commercial packaging, license, diagnostics |
| [TESTING.md](./TESTING.md) | Test strategy |
| [SECURITY.md](./SECURITY.md) | Threat model & controls |
| [CONTRIBUTING.md](./CONTRIBUTING.md) | Contributor guide |
| [CHANGELOG.md](./CHANGELOG.md) | Version history |
| [ROADMAP.md](./ROADMAP.md) | Long-term roadmap |

---

## Related In-Repo Docs

- [`lib/services/network/LAN_SETUP.md`](../lib/services/network/LAN_SETUP.md) — LAN setup guide
- [`lib/README.md`](../lib/README.md) — `lib/` folder map (partially outdated; prefer this docs set)

---

## License / Publishing

`publish_to: 'none'` in `pubspec.yaml`. Not published to pub.dev.
