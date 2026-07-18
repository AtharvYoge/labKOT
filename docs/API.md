# LabKOT — LAN API Reference

> **Last updated:** 2026-07-18 · **Base:** `http://<host>:8765` · **Auth:** None (Planned)

[← Docs home](./README.md) · [Architecture](./Architecture.md) · [SECURITY](./SECURITY.md)

---

## Overview

The billing master runs `LocalServerService` (`dart:io` `HttpServer`) bound to **all IPv4 interfaces** (`0.0.0.0`) on port **8765**.

| Item | Value |
|------|-------|
| Protocol | HTTP/1.1 cleartext |
| WebSocket | `ws://<host>:8765/ws` |
| Content-Type | `application/json` for JSON bodies/responses |
| Authentication | **Not implemented** |
| Versioning | **Not implemented** (no `/v1` prefix) |
| CORS | Not applicable (mobile clients) |

Host resolution: see `ServerConfig` / [README](./README.md).

---

## Status Codes

| Code | When |
|------|------|
| 200 | Success (`_respondOk` / JSON state) |
| 404 | Unknown path or bad WS path |
| 500 | Handler exception (body may be `e.toString()`) |
| 503 | Server started without `OrderService` attached |

---

## HTTP Routes

### `GET /api/state`

Returns full operational snapshot.

**Response JSON**

```json
{
  "orders": [ /* Order */ ],
  "tables": [ /* Table */ ],
  "notifications": [ /* WaiterNotification */ ]
}
```

---

### `POST /api/orders`

Create order (waiter).

**Request**

```json
{
  "tableNumber": 3,
  "notes": "No onion",
  "items": [
    {
      "menuItemId": "item-1",
      "name": "Paneer Tikka",
      "quantity": 2,
      "unitPrice": 12.5
    }
  ]
}
```

| Field | Type | Required |
|-------|------|----------|
| `tableNumber` | int | Yes |
| `items` | array | Yes |
| `notes` | string? | No |

**Response:** `200` empty body on success.

---

### `PATCH /api/orders/:orderId/status`

Kitchen status update.

**Request**

```json
{
  "status": "preparing"
}
```

`status` must be an `OrderStatus` enum name: `newOrder` | `preparing` | `ready`.

**Response:** `200` empty body.

---

### `POST /api/tables/:tableNumber/food-delivered`

Waiter marks food delivered → table `dining`.

**Response:** `200` empty body.

---

### `POST /api/tables/:tableNumber/bill-requested`

Waiter requests bill → table `billing`.

**Response:** `200` empty body.

---

### `POST /api/tables/:tableNumber/complete-payment`

Cashier completes payment → table `available`.

**Request**

```json
{
  "paymentMethod": "cash"
}
```

| Field | Type | Default |
|-------|------|---------|
| `paymentMethod` | string | `"cash"` |

Typical values: `cash`, `card`, `upi` (enum names).

**Response:** `200` empty body.

---

## WebSocket

### Connect

```text
GET /ws  (Upgrade: websocket)
```

### Server → Client Events

**`state_updated`**

```json
{
  "event": "state_updated",
  "reason": "state_changed",
  "at": 1710000000000
}
```

Client action: call `syncFromServerPush()` → `GET /api/state` (payload does not include the snapshot).

**`ping`** (keep-alive every 20s)

```json
{
  "event": "ping"
}
```

Client action: ignore (connection stay-alive).

### Client → Server

No application command channel documented beyond HTTP mutations. Clients do not send business events over WS today.

### Reconnect

Clients reconnect after ~2s on failure (`SyncClientService`).

---

## Models (JSON)

### Order

| Field | Type |
|-------|------|
| `orderId` | string |
| `tableNumber` | int |
| `items` | OrderItem[] |
| `notes` | string? |
| `timestamp` | int (ms epoch) |
| `readyAt` | int? |
| `diningStartedAt` | int? |
| `billRequestedAt` | int? |
| `orderStatus` | `newOrder` \| `preparing` \| `ready` |

### OrderItem

| Field | Type |
|-------|------|
| `menuItemId` | string? |
| `name` | string |
| `quantity` | int |
| `unitPrice` | number |

### Table

| Field | Type |
|-------|------|
| `id` | int |
| `number` | int |
| `seats` | int |
| `status` | `available` \| `occupied` \| `preparing` \| `ready` \| `dining` \| `billing` |

### WaiterNotification

| Field | Type |
|-------|------|
| `id` | string |
| `message` | string |
| `createdAt` | int (ms) |
| `orderId` | string? |
| `tableNumber` | int? |

Codec: `StateJsonCodec`.

---

## Future APIs (Planned)

- Authentication / device tokens
- Health `GET /api/health`
- Delta / event log instead of full snapshot
- Print job enqueue
- Menu CRUD
- Idempotency keys on `POST /api/orders`
- TLS / `wss://`
