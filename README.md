# LabKOT (`restaurant_pos`)

Role-isolated restaurant POS — **Waiter**, **Kitchen**, and **Billing** Flutter apps on a LAN master/client architecture.

## Documentation

**Start here:** [docs/README.md](docs/README.md)

| Doc | Description |
|-----|-------------|
| [docs/PRD.md](docs/PRD.md) | Product requirements |
| [docs/Architecture.md](docs/Architecture.md) | System architecture |
| [docs/API.md](docs/API.md) | HTTP + WebSocket API |
| [docs/Memory.md](docs/Memory.md) | Living project status |

## Quick start

```bash
flutter pub get

# Billing master first
flutter run --flavor billing -t lib/main_billing.dart -d <device>

# Then clients
flutter run --flavor waiter -t lib/main.dart -d <device>
flutter run --flavor kitchen -t lib/main_kitchen.dart -d <device>
```

LAN setup: [lib/services/network/LAN_SETUP.md](lib/services/network/LAN_SETUP.md)

## License

Private package (`publish_to: none`). See repository owner for distribution terms.
