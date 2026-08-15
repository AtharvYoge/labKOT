# LabKOT — Hardware (QuiKOT)

> **Last updated:** 2026-08-06 · **Status:** Flutter H0 protocol + ESP32 firmware tree

[← Docs home](./README.md) · [PRD](./PRD.md) · [API](./API.md)

---

## Hardware Vision

**QuiKOT** is the physical companion for LabKOT: durable table / kitchen signaling
(call waiter, ticket alert, bump / ack, manager alert).

---

## Current Repository Reality

| Area | Status |
|------|--------|
| Flutter protocol + stubs | **Implemented** (`lib/models/hardware/*`, `lib/services/hardware/*`) |
| ESP32 firmware | **Implemented** — sibling [`quikot_firmware/`](../../quikot_firmware/) |
| Wire transport (Flutter LAN adapter) | Stub label only — firmware speaks WebSocket JSON ready for adapter |
| SoftAP provisioning / OTA / HAL | In `quikot_firmware/esp32` |

---

## Architecture

```text
┌─────────────┐   Wi‑Fi WebSocket    ┌──────────────────┐
│ QuiKOT ESP32│  ws://master:8766    │ Billing Master   │
│             │  /quikot  (JSON)     │ or print bridge  │
└─────────────┘                      └──────────────────┘
```

Envelope schema is shared with Dart `QuikotProtocolMessage` — see
[`quikot_firmware/docs/PROTOCOL.md`](../../quikot_firmware/docs/PROTOCOL.md).

**Do not change Flutter protocol fields** when extending firmware behavior;
add optional payload keys only (host ignores unknowns).

---

## Flutter ↔ Firmware mapping

| Flutter | Firmware |
|---------|----------|
| `QuikotMessageKind` | `kind` string |
| `QuikotCommandAction` | `set_led`, `buzz`, … |
| `QuikotEventAction` | `call_waiter`, `bump_ticket`, … |
| `SimulatedEsp32QuikotAdapter` | In-memory stand-in until LAN adapter ships |
| Feature `quikotHardware` | Gates host-side delivery |

---

## Related Software Dependencies

- Stable authenticated LAN API ([API.md](./API.md), [SECURITY.md](./SECURITY.md))
- Design tokens for QuiKOT Red ([Design.md](./Design.md))
- Firmware README: [`quikot_firmware/README.md`](../../quikot_firmware/README.md)
