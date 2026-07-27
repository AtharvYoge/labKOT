# LabKOT — Project Memory

> **Living document** — update on every meaningful Cursor/engineering session.  
> **Last updated:** 2026-07-18

[← Docs home](./README.md)

---

## Snapshot

| Field | Value |
|-------|-------|
| **Current Version** | `1.0.0+1` (`pubspec.yaml`) — product maturity pre-production |
| **Package name** | `restaurant_pos` |
| **Git remote** | `git@github.com:AtharvYoge/labKOT.git` |
| **Current Branch** | `main` |
| **Latest Commit (origin)** | `2d65298` — *stable multi-terminal architecture* |
| **Working tree** | Dirty — network/UX changes + `LAN_SETUP.md` + `server_connection_gate.dart` not fully committed as of doc creation |
| **Current Milestone** | Counter live operations dashboard (Step 2) |
| **Current Sprint** | Operations command center from live OrderService state |
| **Database Version** | `1` (`DatabaseService._dbVersion`) — no `onUpgrade` |
| **LAN Port** | `8765` |

---

## Files Currently Being Modified

*At documentation creation time, uncommitted work included:*

- `lib/services/order_service.dart`
- `lib/services/network/*` (server, sync, status, config, WS, remote backend, debug log)
- `lib/widgets/network/network_debug_banner.dart`
- `lib/widgets/network/server_connection_gate.dart` (untracked)
- `lib/services/network/LAN_SETUP.md` (untracked)
- App shells / mains / tables / kitchen screens (connection UX wiring)
- **New:** entire `docs/` tree

---

## Recently Modified Files (Conceptual)

Network sync stack, connection gate, debug banner gating, flavor app builders.

---

## Completed Features

- Waiter / Kitchen / Billing role apps + Android flavors
- Table lifecycle + kitchen order status
- SQLite on billing master
- HTTP API + WebSocket sync + HTTP backup poll
- Billing payment completion (cash/card/upi)
- Simulated receipt text (`PrinterService`)
- Unit/widget tests for local `OrderService` flows
- LAN setup markdown guide

---

## Features In Progress

- Counter professional Billing workspace (two-pane) — implemented this sprint
- Connection health UX — local tree may still be dirty
- Production readiness items (auth, signing, migrations) — mostly Planned

## Completed Features (recent)

- LabKOT Counter shell (Dashboard / Billing / Sales / Reports / Settings)
- Desktop billing two-pane queue + detail with keyboard shortcuts (F2/F3)
- INR currency formatting via CurrencyFormatter
- Live operations dashboard (floor / kitchen / attention / pending bills)

---

## Known Bugs / Limitations

| Item | Severity | Notes |
|------|----------|-------|
| No LAN authentication | High | Any LAN client can mutate |
| Cleartext HTTP/WS | High | `usesCleartextTraffic=true` |
| Billing process SPOF | High | Server dies with billing app |
| Hardcoded `waiter-1` | Medium | Multi-waiter broken |
| `addOrder` often fire-and-forget in UI | Medium | False success risk |
| Payment status UI partially hardcoded | Low–Med | `BillSummaryCard` |
| No SQLite migrations | Medium | Schema v1 only |
| Release uses debug signing | High for store | `build.gradle.kts` TODO |
| Stale comments (`DatabaseService`, Firebase in `lib/README`) | Low | Docs debt |

---

## Pending Tasks

1. Commit/push docs knowledge base
2. Commit pending network/UX code (or reconcile with docs)
3. Add API auth + device pairing
4. Real printer integration
5. SQLite `onUpgrade` + backup
6. Billing foreground keep-alive
7. Await + error UI on order submit
8. Integration tests for 3-app sync

---

## Technical Debt

- `OrderService` god-object
- Full snapshot sync
- Unused / weakly wired `TableActionsSheet`
- Duplicate billing workflow file names
- Kitchen 1s full rebuild timer
- Infinite client connect retry

---

## Next Recommended Task

After docs land: **stabilize and commit network/UX working tree**, then Phase 14 pilot blockers (auth, keep-alive, await mutations, migrations).

---

## Packages

### Present (`pubspec.yaml`)

- `cupertino_icons`, `sqflite`, `sqflite_common_ffi`, `path`, `http`, `web_socket_channel`
- Dev: `flutter_lints`, `flutter_test`

### Recently Added

- Network stack deps (`http`, `web_socket_channel`) — already in tree

### Removed

- None recorded this session

**Not present:** Riverpod, Shelf, Firebase

---

## Architecture Notes

- Master/client/local factories on `OrderService`
- Bind `0.0.0.0:8765` on billing
- Default Android client host `127.0.0.1` (same device)
- QuiKOT / Admin / Cloud: **Planned only**

---

## Git Status Summary (at doc write)

```text
Branch: main (tracking origin/main)
HEAD:   2d65298
Dirty:  yes (network/UX + new docs/)
```

## Recent Commits Summary

| Hash | Message |
|------|---------|
| `2d65298` | stable multi-terminal architecture |
| `d08a7e6` | Add menu, shared order service, and live kitchen workflow |
| `6473fc7` | Initial restaurant POS MVP |
| `cdce993` | Add restaurant tables screen with status colors and overflow fix |

---

## Upcoming Goals

- Docs as single source of truth
- Pilot readiness (security + reliability)
- Hardware (QuiKOT) after software pilot
- Cloud later (v3+)

---

## Maintenance Rule

When Cursor changes code: update this file’s snapshot, completed/in-progress lists, debt, and package notes. Also touch Architecture/API/DATABASE/Phases/CHANGELOG when those domains change.
