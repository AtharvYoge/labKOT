# LabKOT — Architecture

> **Last updated:** 2026-07-18 · **Stack:** Flutter / Dart · SQLite · `dart:io` HttpServer · WebSocket

[← Docs home](./README.md) · [API](./API.md) · [DATABASE](./DATABASE.md) · [SECURITY](./SECURITY.md)

---

## System Overview

LabKOT is a **hub-and-spoke LAN POS**:

- **Hub:** Billing flavor — `OrderService.master()` + SQLite + `LocalServerService` (HTTP + WS on port **8765**)
- **Spokes:** Waiter and Kitchen — `OrderService.client()` + `RemoteNetworkBackend` + `SyncClientService`

There is **no Shelf package**, **no Riverpod**, and **no Firebase** in the current dependency tree. State is exposed via `OrderProvider` (`InheritedNotifier`).

---

## High-Level Diagram

```mermaid
flowchart TB
  subgraph clients [Client Devices]
    W[WaiterApp<br/>OrderService.client]
    K[KitchenApp<br/>OrderService.client]
  end

  subgraph master [Billing Device]
    B[BillingApp<br/>OrderService.master]
    LDB[(SQLite)]
    HTTP[LocalServerService :8765]
    WS[WebSocketService /ws]
    B --> LDB
    B --> HTTP
    HTTP --> WS
  end

  W -->|HTTP mutations + GET /api/state| HTTP
  K -->|HTTP mutations + GET /api/state| HTTP
  W -->|WS state_updated| WS
  K -->|WS state_updated| WS
```

### ASCII

```text
 Waiter / Kitchen                 Billing (Master)
 ┌──────────────────┐            ┌─────────────────────────────┐
 │ OrderService     │  HTTP/WS   │ OrderService.master()       │
 │  .client()       │◄──────────►│ LocalDatabaseBackend        │
 │ RemoteNetwork    │            │ LocalServerService 0.0.0.0  │
 │ SyncClientService│            │ WebSocketService            │
 └──────────────────┘            │ restaurant_pos.db           │
                                 └─────────────────────────────┘
```

---

## Apps

| App | Entry | Shell | OrderService | Home |
|-----|-------|-------|--------------|------|
| Waiter | `main.dart` | `WaiterApp` / `app.dart` | `client()` | `ServerConnectionGate` → `TablesScreen` |
| Billing | `main_billing.dart` | `BillingApp` | `master()` | `BillingCounterScreen` |
| Kitchen | `main_kitchen.dart` | `KitchenApp` | `client()` | `ServerConnectionGate` → `KitchenDashboardScreen` |

Android flavors set distinct `applicationId`s so three apps can install side-by-side.

---

## Communication

| Layer | Implementation | Notes |
|-------|----------------|-------|
| HTTP | `dart:io` `HttpServer` | Not Shelf |
| WebSocket | `WebSocketTransformer` + `web_socket_channel` on clients | Cleartext `ws://` |
| Config | `ServerConfig` | Port 8765 fixed |
| Codec | `StateJsonCodec` | Full snapshot JSON |

### Sync Flow

1. Client or master mutates state (HTTP or local DB).
2. Master reloads from SQLite into memory.
3. Master broadcasts `{ "type": "state_updated", "reason": "..." }` over WS.
4. Clients call `syncFromServerPush()` → `GET /api/state` → replace in-memory lists.
5. Every 4s, clients also HTTP-poll as backup.

Reload concurrency is guarded with `_isReloading` / `_reloadQueued` in `OrderService`.

---

## Order Lifecycle

```text
newOrder → preparing → ready   (OrderStatus — kitchen)
```

## Table Lifecycle

```text
available → occupied → preparing → ready → dining → billing → available
```

Post-kitchen states (`dining`, `billing`) are protected from being overwritten by order→table sync (`isPostKitchen`).

```mermaid
stateDiagram-v2
  [*] --> available
  available --> occupied: order placed
  occupied --> preparing: kitchen preparing
  preparing --> ready: kitchen ready
  ready --> dining: food delivered
  dining --> billing: bill requested
  billing --> available: payment complete
```

---

## Folder Structure (`lib/`)

| Path | Purpose |
|------|---------|
| `main*.dart` | Entry points |
| `*_app.dart` | Role shells + themes |
| `screens/` | Full pages |
| `widgets/` | Reusable UI (tables, menu, kitchen, billing, network) |
| `models/` | Domain enums/classes |
| `services/order_service.dart` | Central operational store |
| `services/*_workflow*.dart` | Thin role workflow helpers |
| `services/database/` | SQLite + repositories |
| `services/network/` | LAN server, client, WS, status, codec |
| `services/billing/` | Billing workflow + printer simulation |
| `providers/` | `OrderProvider` |
| `data/` | Static menu + default tables |
| `utils/` | Formatters, mappers, layout helpers |

### Important Files

| File | Responsibilities | Dependencies |
|------|------------------|--------------|
| `order_service.dart` | Snapshot, mutations, master/client/local modes, sync orchestration | backends, sync, server, WS |
| `local_server_service.dart` | Bind `:8765`, route HTTP, upgrade WS | `OrderService`, `WebSocketService` |
| `local_database_backend.dart` | SQLite-backed `OrderBackend` | repositories, `DatabaseService` |
| `remote_network_backend.dart` | HTTP client backend | `http`, `ServerConfig` |
| `sync_client_service.dart` | WS connect/reconnect | `web_socket_channel` |
| `database_service.dart` | Open DB v1, schema `onCreate` | `sqflite` / FFI |
| `printer_service.dart` | Receipt text simulation | models |

---

## Technology Stack (Actual)

| Technology | Used? | Notes |
|------------|-------|-------|
| Flutter / Dart | Yes | SDK `^3.12.0` |
| SQLite (`sqflite`) | Yes | Master only for ops data |
| `http` | Yes | Client HTTP |
| `web_socket_channel` | Yes | Client WS |
| `dart:io` HttpServer | Yes | Master server |
| Shelf | **No** | Not a dependency |
| Riverpod | **No** | Not used |
| Provider package | **No** | Custom `InheritedNotifier` |
| Firebase | **No** | Mentioned in old `lib/README.md` only |

### Platforms

| Platform | Status |
|----------|--------|
| Android | Primary — flavors + INTERNET + cleartext |
| iOS / macOS / Windows / Linux / Web | Template scaffolds present; not flavor-productized |

---

## Data Flow (Place Order)

```mermaid
sequenceDiagram
  participant W as Waiter UI
  participant C as OrderService.client
  participant H as LocalServerService
  participant M as OrderService.master
  participant DB as SQLite
  participant K as Kitchen client

  W->>C: addOrder(...)
  C->>H: POST /api/orders
  H->>M: addOrder
  M->>DB: insert
  M->>M: reload + broadcast
  H-->>K: WS state_updated
  K->>H: GET /api/state
  K->>K: notifyListeners → UI
```

---

## QuiKOT

**Planned.** No hardware bridge code in this repository. See [HARDWARE.md](./HARDWARE.md).

---

## Scaling Strategy (Current Limits)

| Scale | Verdict |
|-------|---------|
| 1 restaurant, trusted LAN | Feasible with caveats (billing SPOF) |
| 5 restaurants | 5 isolated deployments only |
| 20 restaurants / SaaS | Requires cloud/edge redesign |

Full snapshot sync and embedding the server in the billing Flutter process limit horizontal scale.

---

## Future Cloud Architecture (Planned)

```text
Edge (restaurant)                  Cloud (Planned)
┌─────────────────────┐           ┌──────────────────┐
│ Billing / edge box  │ ───────►  │ Auth + tenants   │
│ Local SQLite/outbox │  sync     │ Menu / analytics │
│ Waiter / Kitchen    │           │ Backup / admin   │
└─────────────────────┘           └──────────────────┘
```

Not implemented.

---

## Related

- [API.md](./API.md) — endpoints & payloads  
- [DATABASE.md](./DATABASE.md) — schema  
- [SECURITY.md](./SECURITY.md) — exposure & auth gaps  
- [Phases.md](./Phases.md) — how architecture evolved  
