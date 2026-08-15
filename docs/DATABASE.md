# LabKOT — Database

> **Last updated:** 2026-08-01 · **Engine:** SQLite via `sqflite` · **Version:** `3`

[← Docs home](./README.md) · [Architecture](./Architecture.md) · [API](./API.md)

---

## Overview

Operational data lives **only on the billing master** in `restaurant_pos.db` under the app databases path.

Waiter/kitchen clients do **not** own an operational SQLite store (`RemoteNetworkBackend`).

> Stale comment in `DatabaseService` previously said all apps share one DB file — **incorrect** for current architecture. Master owns the file.

Financial history is stored separately from the operational order queue (Step 3A).

---

## Version History

| Version | Change | Migration |
|---------|--------|-----------|
| 1 | Initial operational schema (`onCreate`) | Create only |
| 2 | Immutable sales ledger (`sales`, `sale_items`) + indexes | `onUpgrade`: add ledger tables only — **no wipe** |
| 3 | Configuration engine (`configuration_meta`, `configuration_sections`) | `onUpgrade`: add config tables only — **no wipe** |

### Migrating 1 → 2

`DatabaseService.onUpgrade`:

1. If `oldVersion < 2`, call `createV2SalesLedgerSchema`
2. Existing `restaurant_tables`, `orders`, `order_items`, `billing_requests` rows are untouched
3. No reinstall required

### Migrating 2 → 3

1. If `oldVersion < 3`, call `createV3ConfigurationSchema`
2. Existing operational + ledger data untouched
3. Defaults seeded on first `ConfigurationRepository.ensureDefaults()`

Fresh installs run `onCreate` at version 3 (operational + ledger + configuration).

---

## Schema

### `restaurant_tables`

| Column | Type | Constraints |
|--------|------|-------------|
| `table_number` | INTEGER | PRIMARY KEY |
| `table_id` | INTEGER | NOT NULL |
| `seats` | INTEGER | NOT NULL |
| `status` | TEXT | NOT NULL |
| `waiter_id` | TEXT | NOT NULL |
| `updated_at` | INTEGER | NOT NULL |

Seed: 12 tables from `DefaultTablesData` / `TableRepository`.

### `orders`

| Column | Type | Constraints |
|--------|------|-------------|
| `order_id` | TEXT | PRIMARY KEY |
| `table_number` | INTEGER | NOT NULL |
| `notes` | TEXT | nullable |
| `order_status` | TEXT | NOT NULL |
| `created_at` | INTEGER | NOT NULL |
| `ready_at` | INTEGER | nullable |
| `dining_started_at` | INTEGER | nullable |
| `bill_requested_at` | INTEGER | nullable |
| `updated_at` | INTEGER | NOT NULL |

### `order_items`

| Column | Type | Constraints |
|--------|------|-------------|
| `id` | INTEGER | PRIMARY KEY AUTOINCREMENT |
| `order_id` | TEXT | NOT NULL |
| `menu_item_id` | TEXT | nullable |
| `name` | TEXT | NOT NULL |
| `quantity` | INTEGER | NOT NULL |
| `unit_price` | REAL | NOT NULL |

> No formal SQLite `FOREIGN KEY` clause in operational `onCreate` — referential integrity is app-enforced.

### `billing_requests`

| Column | Type | Constraints |
|--------|------|-------------|
| `id` | INTEGER | PRIMARY KEY AUTOINCREMENT |
| `order_id` | TEXT | NOT NULL |
| `table_number` | INTEGER | NOT NULL |
| `requested_at` | INTEGER | NOT NULL |
| `payment_method` | TEXT | nullable |
| `paid_at` | INTEGER | nullable |
| `status` | TEXT | NOT NULL |

### `sales` (v2 — financial ledger)

Immutable completed-sale header. Written once at payment; never deleted by operational cleanup.

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `sale_id` | TEXT | PRIMARY KEY | |
| `order_id` | TEXT | nullable | Reference to operational order (may already be deleted) |
| `table_number` | INTEGER | NOT NULL | |
| `paid_at` | INTEGER | NOT NULL | Epoch ms — exact payment instant |
| `paid_date` | TEXT | NOT NULL | Local `YYYY-MM-DD` for calendar/daily queries |
| `payment_method` | TEXT | NOT NULL | Enum name string (`cash` / `card` / `upi` / future) |
| `subtotal` | REAL | NOT NULL | Snapshot at payment |
| `tax_amount` | REAL | NOT NULL | Snapshot at payment |
| `tax_rate` | REAL | NOT NULL | Rate used at payment (e.g. `0.05`) |
| `grand_total` | REAL | NOT NULL | Snapshot at payment |
| `item_count` | INTEGER | NOT NULL | Sum of quantities |
| `line_count` | INTEGER | NOT NULL | Number of `sale_items` |
| `currency_code` | TEXT | NOT NULL DEFAULT `INR` | |
| `notes` | TEXT | nullable | |
| `status` | TEXT | NOT NULL DEFAULT `completed` | Reserved for future refund/void |
| `discount_amount` | REAL | NOT NULL DEFAULT `0` | Reserved |
| `tip_amount` | REAL | NOT NULL DEFAULT `0` | Reserved |
| `created_at` | INTEGER | NOT NULL | |

### `sale_items` (v2)

| Column | Type | Constraints |
|--------|------|-------------|
| `id` | INTEGER | PRIMARY KEY AUTOINCREMENT |
| `sale_id` | TEXT | NOT NULL | FK → `sales.sale_id` |
| `menu_item_id` | TEXT | nullable |
| `name` | TEXT | NOT NULL |
| `quantity` | INTEGER | NOT NULL |
| `unit_price` | REAL | NOT NULL |
| `line_total` | REAL | NOT NULL | Snapshot of qty × unit price |

---

## Relationships (Logical)

```mermaid
erDiagram
  restaurant_tables ||--o{ orders : has
  orders ||--|{ order_items : contains
  orders ||--o{ billing_requests : billed_as
  sales ||--|{ sale_items : contains
  sales }o--o| orders : references
```

Operational orders may be deleted after payment. Sales remain permanently.

---

## Indexes (v2)

| Index | Table | Purpose |
|-------|-------|---------|
| `idx_sales_paid_at` | `sales` | Range / chronological queries |
| `idx_sales_paid_date` | `sales` | Today’s sales, daily revenue, calendar |
| `idx_sales_payment_method` | `sales` | Payment breakdown |
| `idx_sale_items_sale_id` | `sale_items` | Join lines for a sale / top items |

---

## Repository Layer

| Class | Role |
|-------|------|
| `DatabaseService` | Open connection, schema create/upgrade, `clearAllData()` |
| `TableRepository` | Seed/fetch/update tables |
| `OrderRepository` | Orders, items, billing requests, payment/delete helpers |
| `SaleRepository` | Immutable sales ledger insert + reporting queries |
| `LocalDatabaseBackend` | Implements `OrderBackend` for master/local modes |

### Payment transaction (atomic)

```text
BEGIN
  INSERT sales + sale_items
  UPDATE billing_requests → paid
  DELETE order_items + orders for table
  UPDATE restaurant_tables → available
COMMIT
```

Any failure rolls back the entire unit — no paid bill without a sale, no orphan sale lines.

### Query Flow

```text
OrderService.master
  → LocalDatabaseBackend
    → OrderRepository / TableRepository / SaleRepository
      → DatabaseService.database
        → SQLite
```

After writes, master reloads snapshot into memory and may broadcast WS.

---

## Migrations

Implemented via `onUpgrade`. When changing schema again:

1. Bump `DatabaseService.dbVersion`
2. Extend `onUpgrade` with a new `oldVersion < N` branch
3. Prefer additive changes (new tables/columns)
4. Update this document

---

## Optimization

- Multi-table payment writes run inside a single SQLite transaction
- Avoid `clearAllData` in production paths
- Ledger indexes support daily/calendar reporting without full table scans

---

## Future Database Plan (Planned)

- Refunds / voids via `sales.status` (no redesign of core columns)
- Discounts / tips via reserved amount columns
- Soft deletes / void reasons
- Encrypted DB at rest (see [SECURITY.md](./SECURITY.md))
- Outbox for cloud sync / multi-branch (`tenant_id`)
- Formal FK PRAGMA if needed
