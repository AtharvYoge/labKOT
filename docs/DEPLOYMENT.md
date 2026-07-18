# LabKOT — Deployment

> **Last updated:** 2026-07-18

[← Docs home](./README.md) · [TESTING](./TESTING.md) · [SECURITY](./SECURITY.md)

---

## Environments

| Environment | Purpose | Notes |
|-------------|---------|-------|
| Local emulator | Dev | `sameDevice` → `127.0.0.1:8765` |
| Host + emulator | Dev alternate | `10.0.2.2` |
| Restaurant LAN | Pilot | `configureRestaurantLan(ip)` |
| Play Store / public | Production | **Not ready** (signing, auth) |

---

## Development

```bash
flutter pub get
flutter run --flavor billing -t lib/main_billing.dart -d <id>
flutter run --flavor waiter -t lib/main.dart -d <id>
flutter run --flavor kitchen -t lib/main_kitchen.dart -d <id>
```

Startup order: **billing → waiter/kitchen**.

---

## Testing Builds

```bash
flutter test
flutter analyze
flutter build apk --flavor waiter -t lib/main.dart --debug
```

---

## Android APK

```bash
flutter build apk --flavor billing -t lib/main_billing.dart
flutter build apk --flavor waiter -t lib/main.dart
flutter build apk --flavor kitchen -t lib/main_kitchen.dart
```

Outputs under `build/app/outputs/flutter-apk/` (flavor-specific names).

### Application IDs

| Flavor | ID |
|--------|----|
| waiter | `com.labkot.waiter` |
| billing | `com.labkot.billing` |
| kitchen | `com.labkot.kitchen` |

---

## Android App Bundle

```bash
flutter build appbundle --flavor billing -t lib/main_billing.dart
# similarly for waiter / kitchen
```

**Blocker:** release `signingConfig` currently uses **debug keys** (`android/app/build.gradle.kts`). Store release requires a real keystore.

---

## Windows / macOS / Linux

```bash
flutter build windows   # Needs Verification on CI hosts
flutter build macos
flutter build linux
```

Desktop flavors and billing-as-service are **Planned**. Template runners exist.

---

## Play Store

**Not configured** for production:

- No store listing assets in repo
- Debug signing in release build type
- Cleartext traffic enabled
- No privacy policy / data safety docs in repo

---

## GitHub Releases

**No** `.github/workflows` CI found in project root. Releases are **manual** today.

**Planned:** CI build APKs on tag; attach to GitHub Release.

---

## Versioning

`pubspec.yaml`: `version: 1.0.0+1` → `versionName` / `versionCode`.

Use SemVer for product tags; keep [CHANGELOG.md](./CHANGELOG.md) in sync.

---

## Environment Variables

**None.** Configure host via `ServerConfig` in code before `runApp`.

**Planned:** runtime settings screen / secure storage for LAN IP.

---

## Release Checklist

- [ ] `flutter analyze` clean of errors
- [ ] `flutter test` green
- [ ] Billing starts and logs `Server listening`
- [ ] Waiter + kitchen sync on target network mode
- [ ] Release signing configured (not debug)
- [ ] Cleartext / network security reviewed
- [ ] Backup / DB export procedure documented for venue
- [ ] Version + CHANGELOG updated
- [ ] Memory.md updated

---

## CI/CD

| Item | Status |
|------|--------|
| GitHub Actions | **Not present** (Needs Verification if added later outside tree) |
| Codemagic / other | **Not present** |

---

## Rollback Strategy

| Layer | Approach |
|-------|----------|
| App binary | Sideload previous APK; uninstall is per flavor ID |
| Database | No automated migration rollback — **backup DB file before upgrades** |
| Config | Revert `ServerConfig` / reinstall known-good build |

---

## Operational Notes

- Keep billing tablet plugged in and foreground during service
- Same Wi‑Fi / VLAN for all devices
- Document billing IP for staff
