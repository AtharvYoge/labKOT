# LabKOT — Database

> **Last updated:** 2026-07-18 · **Engine:** SQLite via `sqflite` · **Version:** `1`

[← Docs home](./README.md) · [Architecture](./Architecture.md) · [API](./API.md)

---

## Overview

Operational data lives **only on the billing master** in `restaurant_pos.db` under the app databases path.

Waiter/kitchen clients do **not** own an operational SQLite store (`RemoteNetworkBackend`).

> Stale comment in `DatabaseService` still says all apps share one DB file — **incorrect** for current architecture.

---

## Version History

| Version | Change | Migration |
|---------|--------|-----------|
| 1 | Initial schema (`onCreate`) | Create only — **no `onUpgrade`** |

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

> No formal SQLite `FOREIGN KEY` clause in `onCreate` today — referential integrity is app-enforced. **Needs Verification** if FK PRAGMA enabled elsewhere.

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

---

## Relationships (Logical)

```mermaid
erDiagram
  restaurant_tables ||--o{ orders : has
  orders ||--|{ order_items : contains
  orders ||--o{ billing_requests : billed_as
```

---

## Indexes

Only primary keys today. No secondary indexes. Adequate for ~12 tables / modest order volume; add indexes when reporting queries grow.

---

## Repository Layer

| Class | Role |
|-------|------|
| `DatabaseService` | Open connection, schema create, `clearAllData()` |
| `TableRepository` | Seed/fetch/update tables |
| `OrderRepository` | Orders, items, billing requests, payment/delete helpers |
| `LocalDatabaseBackend` | Implements `OrderBackend` for master/local modes |

### Query Flow

```text
OrderService.master
  → LocalDatabaseBackend
    → OrderRepository / TableRepository
      → DatabaseService.database
        → SQLite
```

After writes, master reloads snapshot into memory and may broadcast WS.

---

## Migrations

**Not implemented.** Next schema change must:

1. Bump `_dbVersion`
2. Implement `onUpgrade`
3. Update this document
4. Provide backup/export guidance

---

## Optimization

- Keep transactions around multi-table writes when adding complex ops
- Avoid `clearAllData` in production paths
- Consider event/outbox tables before cloud sync

---

## Future Database Plan (Planned)

- Proper FK constraints + indexes
- Audit log table
- Soft deletes / void reasons
- Encrypted DB at rest (see [SECURITY.md](./SECURITY.md))
- Outbox for cloud sync
- `tenant_id` / multi-branch (SaaS)
