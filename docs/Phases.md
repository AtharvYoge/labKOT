# LabKOT — Project Phases

> **Last updated:** 2026-07-18 · Status derived from git history + current codebase

[← Docs home](./README.md) · [ROADMAP](./ROADMAP.md) · [CHANGELOG](./CHANGELOG.md)

---

## Phase Status Legend

| Badge | Meaning |
|-------|---------|
| Completed | Shipped in repo |
| In Progress | Partially present / hardening |
| Planned | Not implemented |

---

## Phase 0 — Research & Problem Framing

| Field | Detail |
|-------|--------|
| **Objective** | Define restaurant floor sync problem (shouting, paper KOT, isolated devices) |
| **Features** | Product concept: role apps + shared state |
| **Files** | N/A (pre-code) |
| **Challenges** | Android sandbox prevents shared SQLite across app IDs |
| **Lessons** | Need a master server, not three local DBs |
| **Status** | Completed |
| **Completion** | 100% |
| **Dependencies** | None |

---

## Phase 1 — Project Setup

| Field | Detail |
|-------|--------|
| **Objective** | Flutter app scaffold, Android/iOS/desktop templates |
| **Features** | Base `restaurant_pos` project |
| **Files** | `pubspec.yaml`, platform folders, initial README |
| **Challenges** | Template noise vs product naming |
| **Lessons** | Keep `lib/` structure intentional early |
| **Status** | Completed |
| **Completion** | 100% |
| **Git** | Early commits through tables MVP |

---

## Phase 2 — Tables UI & Status Colors

| Field | Detail |
|-------|--------|
| **Objective** | Waiter floor plan with colored table cards |
| **Features** | `TablesScreen`, `TableCard`, `TableStatus` |
| **Files** | `lib/screens/tables/`, `lib/widgets/tables/`, models |
| **Challenges** | Overflow / layout on small screens |
| **Lessons** | Grid helpers matter for tablets |
| **Status** | Completed |
| **Completion** | 100% |
| **Git** | `cdce993` |

---

## Phase 3 — Menu, Orders, Kitchen Workflow (Local)

| Field | Detail |
|-------|--------|
| **Objective** | Shared in-process order service; kitchen status |
| **Features** | Menu, cart, kitchen dashboard, order models |
| **Files** | `order_service.dart`, menu/kitchen screens, widgets |
| **Challenges** | Keeping table status mapped from order status |
| **Lessons** | Central `OrderService` simplifies UI |
| **Status** | Completed |
| **Completion** | 100% |
| **Git** | `d08a7e6` |

---

## Phase 4 — SQLite Persistence

| Field | Detail |
|-------|--------|
| **Objective** | Persist tables, orders, items, billing requests |
| **Features** | `DatabaseService` v1, repositories, local backend |
| **Files** | `services/database/*`, `local_database_backend.dart` |
| **Challenges** | Separate app IDs cannot share one DB file |
| **Lessons** | Persistence alone ≠ multi-device sync |
| **Status** | Completed |
| **Completion** | 100% |
| **Dependencies** | Phase 3 |

---

## Phase 5 — LAN Communication (HTTP)

| Field | Detail |
|-------|--------|
| **Objective** | Billing master exposes HTTP API; clients use remote backend |
| **Features** | `LocalServerService`, `RemoteNetworkBackend`, `ServerConfig` |
| **Files** | `services/network/*` |
| **Challenges** | Emulator `127.0.0.1` vs `10.0.2.2` vs LAN IP |
| **Lessons** | Document deployment modes explicitly |
| **Status** | Completed |
| **Completion** | ~95% (auth/TLS Planned) |
| **Dependencies** | Phase 4 |

---

## Phase 6 — WebSocket Real-time Sync

| Field | Detail |
|-------|--------|
| **Objective** | Push `state_updated`; reconnect + HTTP backup |
| **Features** | `WebSocketService`, `SyncClientService`, reload queue |
| **Files** | WS + sync + `network_sync_status` |
| **Challenges** | Connection flicker; handshake reliability |
| **Lessons** | Debounce disconnect UI; ping keep-alive |
| **Status** | Completed |
| **Completion** | ~90% |
| **Git** | Included in `2d65298` era + subsequent local work |

---

## Phase 7 — Role Isolation & Flavors

| Field | Detail |
|-------|--------|
| **Objective** | Three installable apps; dedicated shells |
| **Features** | Gradle flavors, `main_billing` / `main_kitchen`, gates |
| **Files** | `android/app/build.gradle.kts`, app shells |
| **Challenges** | Must pass `-t` entry + `--flavor` together |
| **Lessons** | Flavor ≠ Dart entry automatically |
| **Status** | Completed |
| **Completion** | 100% |
| **Git** | `2d65298 stable multi-terminal architecture` |

---

## Phase 8 — Billing Counter & Payment Flow

| Field | Detail |
|-------|--------|
| **Objective** | Cashier queue, payment methods, complete payment |
| **Features** | `BillingCounterScreen`, printer simulation |
| **Files** | `screens/billing/`, `services/billing/` |
| **Challenges** | Simulated print vs real hardware |
| **Lessons** | Financial UX must stay separate from kitchen |
| **Status** | Completed (print = simulated) |
| **Completion** | ~80% |

---

## Phase 9 — Connection UX & Debug Tooling

| Field | Detail |
|-------|--------|
| **Objective** | Gate on first connect; debug banner; health states |
| **Features** | `ServerConnectionGate`, `NetworkDebugShell`, reconnect UX |
| **Files** | network widgets + status |
| **Challenges** | CONNECTED/DISCONNECTED flicker |
| **Lessons** | HTTP healthy ≠ WS connected |
| **Status** | Completed / hardening |
| **Completion** | ~85% |
| **Note** | Uncommitted local improvements may exist on working tree |

---

## Phase 10 — QuiKOT Hardware Integration

| Field | Detail |
|-------|--------|
| **Objective** | Physical call / KOT assist hardware |
| **Status** | Planned |
| **Completion** | 0% |
| **Dependencies** | Stable API, protocol design |
| **See** | [HARDWARE.md](./HARDWARE.md) |

---

## Phase 11 — Desktop Billing Master

| Field | Detail |
|-------|--------|
| **Objective** | Windows/macOS billing as preferred always-on master |
| **Status** | Planned |
| **Completion** | 0% (platform folders exist only) |

---

## Phase 12 — Admin Dashboard

| Field | Detail |
|-------|--------|
| **Objective** | Menu admin, voids, discounts, staff |
| **Status** | Planned |
| **Completion** | 0% |

---

## Phase 13 — Cloud Sync & Analytics

| Field | Detail |
|-------|--------|
| **Objective** | Backup, multi-branch, reports |
| **Status** | Planned |
| **Completion** | 0% |

---

## Phase 14 — Production Deployment Hardening

| Field | Detail |
|-------|--------|
| **Objective** | Release signing, auth, migrations, CI, printers |
| **Status** | In Progress / Planned mix |
| **Completion** | ~20% |
| **See** | [DEPLOYMENT.md](./DEPLOYMENT.md), [SECURITY.md](./SECURITY.md) |

---

## Summary Timeline

```text
Phase 0–8   ████████████████████  Core LAN POS (done)
Phase 9     ████████████████░░░░  UX hardening
Phase 10–13 ░░░░░░░░░░░░░░░░░░░░  Hardware / desktop / admin / cloud
Phase 14    ████░░░░░░░░░░░░░░░░  Production readiness
```

Roadmap through v5.0: [ROADMAP.md](./ROADMAP.md)
