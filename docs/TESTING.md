# LabKOT — Testing

> **Last updated:** 2026-07-18

[← Docs home](./README.md) · [CONTRIBUTING](./CONTRIBUTING.md) · [DEPLOYMENT](./DEPLOYMENT.md)

---

## Testing Strategy

| Layer | Tooling | Coverage today |
|-------|---------|----------------|
| Unit | `flutter_test` | Order service (local), models, mappers, formatters |
| Widget | `flutter_test` | Tables/menu/kitchen happy paths with injected local service |
| Integration | — | **Not present** |
| Network LAN | Manual | Emulator multi-flavor runs |
| E2E restaurant sim | Manual | Checklist below |

---

## Test Files

| File | Focus |
|------|-------|
| `test/order_service_test.dart` | Lifecycle, status guards, payments, notifications (local) |
| `test/order_model_test.dart` | Totals / labels |
| `test/table_status_mapper_test.dart` | Order→table mapping |
| `test/elapsed_time_formatter_test.dart` | Time formatting |
| `test/widget_test.dart` | UI flows with `OrderService.local` |

**Not tested automatically:** `OrderService.master/client`, `LocalServerService`, WS reconnect, SQLite on device, billing UI.

---

## Commands

```bash
flutter test
flutter test test/order_service_test.dart
flutter analyze
```

---

## Manual Testing — Multi-App Sync

1. Start emulator/device.
2. Run billing flavor; confirm `[POS-SERVER] Server listening`.
3. Run waiter; confirm tables load (12).
4. Run kitchen; confirm empty or synced state.
5. Place order on waiter → appears on kitchen without restart.
6. Kitchen → Preparing → Ready.
7. Waiter Food Ready → Mark Delivered.
8. Waiter Bill Request.
9. Billing Mark Paid → table available everywhere.

### Device Matrix

| Device | Priority |
|--------|----------|
| Android emulator | P0 |
| Physical Android tablet | P0 for pilot |
| Second physical phone | P1 |
| iOS | P3 (not flavored) |
| Desktop | P3 |

---

## Regression Checklist

- [ ] Billing first startup order
- [ ] Wrong `ServerConfig` shows waiting UI (not crash)
- [ ] WS drop recovers (or HTTP poll within ~4s)
- [ ] Post-kitchen states not clobbered by kitchen status
- [ ] Payment only when table billing
- [ ] Debug banner absent in release/profile (`kDebugMode`)

---

## Restaurant Simulation Script

1. Seat 3 tables in parallel (multi-waiter if possible — today single `waiter-1`).
2. Burst 5 orders in 1 minute.
3. Mark statuses out of order intentionally — confirm guards.
4. Kill billing mid-service — observe client behavior (expected: stall).
5. Restart billing — confirm recovery path (**Needs Verification** for DB durability).

---

## Performance Benchmarks (Planned)

| Metric | Target |
|--------|--------|
| Order → kitchen UI | < 2s LAN |
| Snapshot size @ 100 orders | Measure + optimize |
| Kitchen timer CPU | Profile 1s rebuild |

No automated benchmarks in repo.

---

## Bug Reporting Format

```markdown
### Summary
### Role app (waiter/kitchen/billing)
### Steps to reproduce
### Expected
### Actual
### Device / OS / flavor / build
### Logs (filter POS-*)
### Severity
```
