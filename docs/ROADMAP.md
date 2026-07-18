# LabKOT — Product Roadmap

> **Last updated:** 2026-07-18 · Aspirational versions mapped to real gaps

[← Docs home](./README.md) · [Phases](./Phases.md) · [PRD](./PRD.md)

---

## Version Map

| Version | Theme | Status |
|---------|-------|--------|
| **v0.x / current** | LAN multi-terminal POS | In use / hardening |
| **v1.0** | Pilot-ready single restaurant | Partially complete |
| **v2.0** | Ops polish (print, menu admin, multi-waiter) | Planned |
| **v3.0** | Cloud backup + admin analytics | Planned |
| **v4.0** | Hardware QuiKOT + multi-station kitchen | Planned |
| **v5.0** | Multi-branch SaaS / enterprise | Planned |

---

## Version 1 — Pilot-Ready Single Site

**Goal:** One restaurant can run a supervised shift safely.

| Item | Priority |
|------|----------|
| LAN device auth | P0 |
| Billing keep-alive / always-on guidance | P0 |
| Await + error UX on writes | P0 |
| DB migrations + backup | P0 |
| Release signing | P0 |
| Real or explicitly waived printing | P0 |
| Integration test for 3-app sync | P1 |

---

## Version 2 — Operational Depth

| Item | Notes |
|------|-------|
| ESC/POS billing + KOT printers | Multi-printer Planned |
| Menu management UI | Replace static `menu_data` |
| Multi-waiter / sections | Remove `waiter-1` hardcode |
| Voids / discounts / manager PIN | Admin light |
| Day-close / Z report | From SQLite |
| Desktop billing master | Always-on PC |
| Sound alerts on kitchen | New ticket attention |

---

## Version 3 — Cloud & Analytics

| Item | Notes |
|------|-------|
| Encrypted backup sync | Outbox pattern |
| Owner web dashboard | Sales, peak hours |
| Remote support / diagnostics | Opt-in |
| Central menu publish | Multi-device menu push |

---

## Version 4 — Hardware & Kitchen Scale

| Item | Notes |
|------|-------|
| QuiKOT device pairing | See [HARDWARE.md](./HARDWARE.md) |
| Station routing | Grill / bar / cold |
| Expo / runner screens | Optional role |

---

## Version 5 — Enterprise / Marketplace

| Item | Notes |
|------|-------|
| Multi-branch tenants | Auth + isolation |
| Inventory + CRM | Integrations |
| Marketplace plugins | Accounting, delivery |
| Mobile customer ordering | Optional channel |
| AI insights | Demand / waste — late stage |

---

## Future Themes (Backlog)

| Theme | Status |
|-------|--------|
| SaaS subscriptions | Planned / Needs Verification commercially |
| AI features | Planned |
| Analytics | Planned (v3) |
| Cloud | Planned (v3) |
| Inventory | Planned (v5-ish) |
| CRM | Planned |
| Multi-branch | Planned (v5) |
| Mobile apps beyond Android flavors | iOS productization Planned |
| Desktop | Planned (v2) |
| Enterprise SSO / compliance | Planned |
| Hardware | Planned (v4) |
| Integrations / Marketplace | Planned (v5) |

---

## Explicitly Out of Scope (Near Term)

- Replacing billing master with pure cloud for every ticket (latency/reliability)
- Claiming offline-first clients before outbox exists
- Shipping QuiKOT before software pilot hardening

---

## How Roadmap Updates

When priorities change: update this file, [Phases.md](./Phases.md), and [Memory.md](./Memory.md) in the same PR.
