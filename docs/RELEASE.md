# LabKOT — Commercial release

> Packaging, licensing hooks, diagnostics, onboarding, and validation.  
> Does **not** redesign OrderService, WorkflowRuntime, or ConfigurationService.

[← Docs home](./README.md) · [DEPLOYMENT](./DEPLOYMENT.md) · [SECURITY](./SECURITY.md)

---

## Versioning

| Source | Value |
|--------|--------|
| `pubspec.yaml` | `1.0.0+1` |
| `AppReleaseInfo` | mirrors via defaults / `--dart-define` |

Dart-defines:

```bash
--dart-define=LABKOT_CHANNEL=production
--dart-define=LABKOT_VERSION_NAME=1.0.0
--dart-define=LABKOT_VERSION_CODE=1
--dart-define=LABKOT_BUILD_LABEL=ci-42
--dart-define=LABKOT_STRICT_RELEASE=true
```

---

## Feature flags (Studio → Features)

| Flag | Default | Purpose |
|------|---------|---------|
| `commercialLicensing` | off | Enforce offline license entitlement |
| `firstRunOnboarding` | off | Counter first-run checklist |

License format: `LK-XXXX-XXXX-XXXX` (local fingerprint only — no license server).

---

## Surfaces

- **Studio → Release** — activate license, release checks, copy diagnostics JSON, reset onboarding
- **Settings** — version / channel / license status / copy diagnostics
- **OnboardingGate** — wraps Counter shell when `firstRunOnboarding` is on

---

## Android packaging

Application IDs unchanged: `com.labkot.billing` / `waiter` / `kitchen`.  
Kotlin namespace: `com.labkot.pos`.

```bash
# Dev release (debug keys allowed — warning logged)
flutter build apk --flavor billing -t lib/main_billing.dart --release

# Commercial (requires android/key.properties)
cp android/key.properties.example android/key.properties
# edit passwords + storeFile
flutter build appbundle --flavor billing -t lib/main_billing.dart --release \
  -PLABKOT_REQUIRE_RELEASE_KEYSTORE=true \
  --dart-define=LABKOT_CHANNEL=production
```

Script: `tool/build_release.sh`

---

## Platform identities

| Platform | ID / name |
|----------|-----------|
| iOS / macOS | `com.labkot.pos` / LabKOT |
| Linux / Windows binary | `labkot` |
| Web | LabKOT PWA manifest |

---

## Validation

```bash
flutter test test/commercial_release_test.dart
dart run tool/validate_release.dart
```

`ReleaseValidator` checks channel, restaurant profile, license (when flagged), onboarding, kitchen printer, staff auth.

---

## Architecture boundary

Release state is stored in `labkot_release_state.json` under application support — **not** in the sales ledger or configuration snapshot sync path.
