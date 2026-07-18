# LabKOT — Product Requirements Document (PRD)

> **Status:** Living document · **Last updated:** 2026-07-18 · **Based on:** codebase in `restaurant_pos/`

[← Docs home](./README.md) · [Architecture](./Architecture.md) · [Roadmap](./ROADMAP.md)

---

## Vision

LabKOT becomes the operational nervous system of a restaurant floor: **waiters, kitchen, and billing** share one live truth about tables and orders — over the restaurant LAN, without shouting and without mandatory cloud.

## Mission

Deliver role-isolated Flutter apps that turn table lifecycle and kitchen tickets into synchronized digital workflows, starting with small single-floor restaurants and expanding toward multi-branch SaaS + hardware (QuiKOT).

## Why LabKOT Exists

Restaurants lose time and accuracy when:

- Waiters shout or walk tickets to the kitchen
- Kitchen and floor disagree on “ready”
- Billing waits on paper or verbal handoffs
- Devices cannot share state because each app has its own sandbox

LabKOT solves the **same-restaurant multi-device sync** problem with a **billing master** (SQLite + LAN server) and thin waiter/kitchen clients.

## Product Philosophy

1. **Role isolation** — One job per app (waiter / kitchen / billing)
2. **Single source of truth** — Billing device owns the database
3. **LAN-first** — Day service works without internet
4. **Real-time preferred, polling as backup** — WebSocket + HTTP fallback
5. **Honest status** — Document what works; mark Planned features clearly

---

## Restaurant Problems (Current Market)

| Pain | Typical symptom | LabKOT response (today) |
|------|-----------------|-------------------------|
| Kitchen communication | Verbal / paper KOT | Digital kitchen dashboard |
| Manual calling | “Table 5 ready!” | Waiter ready queue + snackbars |
| Order confusion | Lost tickets | Central order list on master |
| Slow service | Status unknown | Color-coded table grid |
| Billing dependency | Cashier waits for verbal bill request | Bill-request → billing queue |
| Delayed serving | Food sits at pass | Food-ready → Mark Delivered flow |

---

## Target Users & Personas

| Persona | Primary app | Needs |
|---------|-------------|-------|
| Waiter | Waiter | Fast table → menu → send; ready & bill queues |
| Kitchen staff | Kitchen | Large readable tickets; New → Preparing → Ready |
| Cashier | Billing | Pending bills; mark paid; print (planned real printer) |
| Owner / manager | **Planned** Admin | Reports, voids, menu — not implemented |

### Restaurant Types

| Type | Fit today | Notes |
|------|-----------|-------|
| Small restaurants | **Primary target** | ≤12 tables seeded; single billing tablet |
| Medium restaurants | Partial | Needs multi-waiter, menu admin, printers |
| Cloud kitchens | Poor fit | No table floor model; delivery integrations Planned |
| Fine dining | Partial | Missing courses, splits, fine-grained modifiers |
| Multi-branch | Not supported | Each site is an isolated LAN island |

---

## Modules

| Module | Status | Notes |
|--------|--------|-------|
| Waiter App | **Implemented** | Tables, menu, queues |
| Kitchen App | **Implemented** | KDS-style dark dashboard |
| Billing App | **Implemented** | Master + payment queue |
| QuiKOT Hardware | **Planned** | See [HARDWARE.md](./HARDWARE.md) |
| Admin | **Planned** | Not in codebase |
| Reports | **Planned** | Not in codebase |
| Cloud Sync | **Planned** | `lib/README.md` mentions Firebase historically; **not implemented** |

---

## Core Features

### 1. Table Management

| Field | Value |
|-------|-------|
| **Description** | Grid of restaurant tables with live `TableStatus` colors |
| **Workflow** | Seed 12 tables → status updates from orders / waiter / billing |
| **Status** | Implemented |
| **Priority** | P0 |
| **Dependencies** | `OrderService`, `DefaultTablesData`, SQLite on master |
| **Risks** | Hardcoded waiter id `waiter-1` for queues |

### 2. Order Placement

| Field | Value |
|-------|-------|
| **Description** | Menu cart → review sheet → send to kitchen |
| **Workflow** | Table tap → Menu → quantities → Review → `addOrder` |
| **Status** | Implemented |
| **Priority** | P0 |
| **Dependencies** | Static `menu_data.dart`, HTTP `POST /api/orders` on clients |
| **Risks** | UI does not always await network completion |

### 3. Kitchen Queue & Status

| Field | Value |
|-------|-------|
| **Description** | List active orders; set New / Preparing / Ready |
| **Workflow** | Kitchen sees `kitchenOrders` → status buttons → `updateKitchenStatus` |
| **Status** | Implemented |
| **Priority** | P0 |
| **Dependencies** | Sync from master |
| **Risks** | No station routing; no sound alert |

### 4. Food Ready & Delivered

| Field | Value |
|-------|-------|
| **Description** | Waiter marks food delivered → table `dining` |
| **Workflow** | Ready FAB → queue → Mark Delivered |
| **Status** | Implemented |
| **Priority** | P0 |
| **Dependencies** | `TableStatus.ready` |
| **Risks** | Easy to miss FAB under load |

### 5. Bill Request & Billing Queue

| Field | Value |
|-------|-------|
| **Description** | Waiter requests bill → cashier pays → table available |
| **Workflow** | Dining → Request Bill → Billing queue → Mark Paid |
| **Status** | Implemented |
| **Priority** | P0 |
| **Dependencies** | Billing master running |
| **Risks** | Billing app SPOF |

### 6. Payment Completion

| Field | Value |
|-------|-------|
| **Description** | Cash / Card / UPI; clears table |
| **Workflow** | `completePayment` on master |
| **Status** | Implemented (methods enum + DB billing_requests) |
| **Priority** | P0 |
| **Dependencies** | SQLite |
| **Risks** | UI payment status display partially hardcoded |

### 7. Real-time Sync

| Field | Value |
|-------|-------|
| **Description** | WebSocket `state_updated` + 4s HTTP backup poll |
| **Workflow** | Mutation → master reload → broadcast → clients reload snapshot |
| **Status** | Implemented |
| **Priority** | P0 |
| **Dependencies** | Port 8765, cleartext LAN |
| **Risks** | No auth; full snapshot sync |

### 8. Receipt Printing

| Field | Value |
|-------|-------|
| **Description** | Format receipt text |
| **Workflow** | `PrinterService.buildReceipt` / `print` |
| **Status** | **Simulated only** (snackbar preview) |
| **Priority** | P1 for pilot |
| **Dependencies** | None yet |
| **Risks** | Owner expects physical printer |

### 9. QuiKOT Hardware

| Field | Value |
|-------|-------|
| **Description** | Hardware call / KOT assist device |
| **Status** | **Planned** — no firmware or protocol in repo |
| **Priority** | P2 |
| **Dependencies** | Stable LAN API, hardware design |
| **Risks** | Scope creep before software pilot |

### 10. Notifications / Analytics / Inventory / AI

| Feature | Status |
|---------|--------|
| Rich push notifications | Partial snackbars only; **Planned** deeper |
| Analytics | **Planned** |
| Inventory | **Planned** |
| Customer feedback | **Planned** |
| AI insights | **Planned** |

---

## Use Cases & User Stories

1. **As a waiter**, I place an order so kitchen sees it without walking a ticket. — **Done**
2. **As kitchen**, I mark Preparing then Ready so floor knows food is done. — **Done**
3. **As a waiter**, I mark delivered then request bill. — **Done**
4. **As cashier**, I see billing queue and complete payment. — **Done**
5. **As owner**, I print GST invoices and day-close reports. — **Planned**
6. **As multi-waiter team**, I only see my section’s tables. — **Not implemented** (hardcoded `waiter-1`)

---

## Functional Requirements (Summary)

| ID | Requirement | Status |
|----|-------------|--------|
| FR-01 | Three role-isolated Android apps | Done |
| FR-02 | Billing owns SQLite | Done |
| FR-03 | HTTP API for mutations + state | Done |
| FR-04 | WebSocket live sync | Done |
| FR-05 | Table lifecycle states | Done |
| FR-06 | Kitchen status New/Preparing/Ready | Done |
| FR-07 | Payment methods cash/card/upi | Done |
| FR-08 | Auth on LAN API | **Not implemented** |
| FR-09 | Real ESC/POS printing | **Not implemented** |
| FR-10 | Menu admin UI | **Not implemented** (static data) |

---

## Non-Functional Requirements

| Area | Target | Current |
|------|--------|---------|
| Offline-first | Clients queue when master down | **Partial** — clients wait; no offline outbox |
| Fast sync | Sub-second UI update on LAN | **Good** with WS; 4s poll backup |
| Security | Trusted devices only | **Weak** — cleartext, no auth |
| Performance | Busy service night | Full snapshot; kitchen 1s rebuild timer |
| Scalability | Multi-restaurant SaaS | **Not designed** |
| Reliability | Billing crash recovery | SPOF; no keep-alive service yet |

---

## Business Model (Aspirational)

> Status: **Planned / Needs Verification** — no billing, subscriptions, or licensing code in repo.

Possible future models:

- Hardware + software bundle (QuiKOT + apps)
- Per-restaurant SaaS after cloud sync
- One-time license for LAN-only SKU

### Pricing

**Not defined in codebase.** Treat as product planning only.

---

## KPIs & Success Metrics (Proposed)

| KPI | Pilot target |
|-----|--------------|
| Order → kitchen visible latency | < 2s on LAN |
| Missed ready notifications | Near zero with training |
| Billing outage minutes / shift | Track manually |
| Staff preference vs paper KOT | Qualitative survey |

---

## Future Scope

See [ROADMAP.md](./ROADMAP.md) and [Phases.md](./Phases.md).

Priority before first live restaurant: auth, billing keep-alive, await/error UX on orders, real printing or signed waiver, DB backup/migrations.
