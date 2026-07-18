# LabKOT — Hardware (QuiKOT)

> **Last updated:** 2026-07-18 · **Status:** Planned — **not implemented in this repository**

[← Docs home](./README.md) · [PRD](./PRD.md) · [API](./API.md)

---

## Hardware Vision

**QuiKOT** is the intended physical companion for LabKOT: a simple, durable device that reduces shouting and speeds kitchen / floor signaling (e.g., call waiter, acknowledge ticket, station alerts).

Product intent (aspirational):

- Instant physical actions mapped to LabKOT workflows
- Reliable on restaurant LAN
- Distinct **QuiKOT Red** interaction language in software UI (see [Design.md](./Design.md))

---

## Current Repository Reality

| Area | Status |
|------|--------|
| ESP32 firmware | **Not present** |
| Arduino sketches | **Not present** |
| GPIO mapping docs in code | **Not present** |
| Hardware protocol over LAN | **Not present** |
| BLE / MQTT / serial bridge | **Not present** |
| QuiKOT string references in Dart | **None found** |

All sections below describe **Planned** design placeholders for future work.

---

## Planned Architecture

```text
┌─────────────┐     Wi‑Fi / BLE      ┌──────────────────┐
│ QuiKOT Device│ ───────────────────► │ Billing Master   │
│ (MCU)        │   Planned protocol   │ or print bridge  │
└─────────────┘                       └──────────────────┘
```

Preferred integration point: **billing master** or a dedicated always-on bridge (so kitchen tablets are not SPOF).

---

## Planned Communication

| Option | Notes |
|--------|-------|
| HTTP to LabKOT API | Reuse `/api/*` with device auth |
| Dedicated `/api/hardware/*` | Cleaner separation |
| MQTT | Possible for multi-device fleets |

**Needs Verification** when hardware POC starts.

---

## Planned Button Logic (Example)

| Button | Intended effect |
|--------|-----------------|
| Call waiter | Notification to waiter app |
| Bump / acknowledge | Advance kitchen status (**dangerous without confirm**) |
| Panic / manager | Alert channel |

Do not wire destructive kitchen transitions to single buttons without debounce + confirm UX.

---

## ESP32 / Arduino

**Planned.** No pin maps, power budgets, or PCB files in repo.

When added, document:

- Board revision
- GPIO map
- Power (PoE / USB / battery)
- Enclosure constraints (kitchen grease/heat)

---

## Protocol Documentation

**Planned.** Should include:

- Message framing
- Auth (device certificates or tokens)
- Idempotency
- Offline behavior if master unreachable

---

## Hardware Roadmap

| Stage | Goal |
|-------|------|
| H0 | Paper protocol + mock HTTP device simulator |
| H1 | ESP32 prototype → `bill-requested` or notify only |
| H2 | Station-specific KOT lights |
| H3 | Production QuiKOT SKU + LabKOT pairing app |

Software pilot (auth, reliability, printing) should precede hardware commitment.

---

## Related Software Dependencies

- Stable authenticated LAN API ([API.md](./API.md), [SECURITY.md](./SECURITY.md))
- Design tokens for QuiKOT Red ([Design.md](./Design.md))
