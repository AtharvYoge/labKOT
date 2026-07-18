# LabKOT — Design System

> **Last updated:** 2026-07-18 · Documents **current UI** plus **target** brand direction

[← Docs home](./README.md) · [PRD](./PRD.md)

---

## Brand Philosophy

**Restaurant Operations Intelligence** — calm, industrial clarity for people under pressure.

Tagline (product intent): **Stop Shouting. Start Serving.**

Principles:

- Minimal chrome; one job per screen
- Professional / industrial, not “food blog”
- Premium SaaS hierarchy (clear primary actions)
- Toast POS–style usability (few taps, large targets)
- **Do not use food imagery** as primary UI decoration
- **QuiKOT Red** reserved for QuiKOT interactions only (hardware / brand call-to-action)

> **Note:** A full branded design token set is **not yet implemented** in code. Apps currently use Material 3 `ColorScheme.fromSeed`. Target tokens below are the design system to converge on; current seeds are listed under “Implemented Today.”

---

## Implemented Today (Code)

| App | Seed color | Notes |
|-----|------------|-------|
| Waiter (`WaiterApp`) | `Colors.teal` | Material 3 |
| Billing (`BillingApp`) | `Colors.indigo` | Material 3 |
| Kitchen (`KitchenApp`) | `Colors.deepOrange` | Material 3; scaffold override dark |

Kitchen dashboard hardcodes:

| Token | Value |
|-------|-------|
| Background | `#1E1E1E` |
| AppBar | `#2D2D2D` |
| Title / body | White / `Colors.white70` |

Table status colors (`TableStatus`):

| Status | Color |
|--------|-------|
| available | green |
| occupied | red |
| preparing | orange |
| ready | blue |
| dining | teal |
| billing | purple |

Order status colors (`OrderStatus`):

| Status | Color |
|--------|-------|
| newOrder | blue |
| preparing | orange |
| ready | green |

Typography: **system / Material defaults** — no custom `fontFamily` in `pubspec.yaml`.

---

## Target Color Palette (Design Direction)

| Token | Role | Guidance |
|-------|------|----------|
| Primary | Brand actions | Neutral cool industrial (not default purple AI look) |
| Secondary | Supporting actions | Muted slate |
| Background | Page canvas | Soft neutral (avoid cream+terracotta cliché) |
| Surface | Panels | Slight elevation over background |
| Success | Paid / ready-positive | Green aligned with status |
| Warning | Preparing / attention | Orange |
| Error | Failures | Distinct from table “occupied” red where possible |
| **QuiKOT Red** | QuiKOT hardware / brand CTA only | Do not use for table occupied if conflicting — **Needs Verification** when hardware ships |

Document concrete hex values when brand kit is finalized. Until then, prefer Material seeds above.

---

## Typography

| Level | Guidance |
|-------|----------|
| Font family | Planned custom; today Material default |
| H1 / screen title | Bold, ≥20–24 kitchen, 18–20 waiter |
| Body | 14–16 |
| Meta / captions | 12–13, secondary color |
| Kitchen tickets | Prefer large, high-contrast |

---

## Spacing Scale

Prefer 4pt grid as used in padding (`8`, `12`, `16`):

| Token | px |
|-------|----|
| xs | 4 |
| sm | 8 |
| md | 12 |
| lg | 16 |
| xl | 24 |
| xxl | 32 |

---

## Radius, Elevation, Shadows

- Current UI: Material defaults / light borders (e.g. billing bottom bar `Colors.black12`)
- Prefer subtle elevation over heavy multi-shadow stacks
- Cards: use when they contain interaction (order card, bill card); avoid decorative card spam

---

## Components

| Component | Location | Notes |
|-----------|----------|-------|
| TableCard | `widgets/tables/` | Status color + seats |
| OperationalQueueSheet | `widgets/tables/` | Ready / bill queues |
| MenuItemCard / QuantitySelector | `widgets/menu/` | Cart building |
| OrderReviewSheet | `widgets/menu/` | Confirm send |
| KitchenOrderCard | `widgets/kitchen/` | Ticket + elapsed |
| OrderStatusButtons | `widgets/kitchen/` | Status transitions |
| BillSummaryCard | `widgets/billing/` | Pay + simulated print |
| ServerConnectionGate | `widgets/network/` | Waiting for master |
| NetworkDebugBanner | `widgets/network/` | Debug only |

### Buttons

- Kitchen: large status chips/buttons
- Waiter: FAB.extended for queues
- Billing: actions on `BillSummaryCard`

### Dialogs / Sheets

- Prefer modal bottom sheets for queues and order review

### Navigation

- Waiter: push `MenuScreen` from table
- Kitchen / Billing: single-route home
- No bottom tab bar today

---

## Motion

- Keep motion purposeful; kitchen timer updates elapsed badges every 1s
- Avoid noisy infinite animations
- Planned: subtle enter for new kitchen tickets

---

## Loading / Empty / Error

| State | Current |
|-------|---------|
| Loading / connecting | `ServerConnectionGate` — “Waiting for Billing Server…” |
| Empty kitchen | “No incoming orders” |
| Empty billing | “No requested bills in queue” |
| Empty queues | Sheet empty messages |
| Errors | Snackbars / debug logs — improve user-facing write errors |

---

## Themes

| Theme | Status |
|-------|--------|
| Light (waiter/billing) | Default Material light from seed |
| Dark (kitchen) | Partial hardcode on kitchen screen |
| Full dark/light design tokens | Planned |

---

## Accessibility

- Large kitchen type helps low vision under stress
- **Needs Verification:** TalkBack labels, contrast audits, hit target ≥48dp everywhere
- Color is primary status signal — add icons/labels for color-blind safety (Planned)

---

## Responsive Design

| Form factor | Support |
|-------------|---------|
| Phone | Supported (grid cross-axis via `GridLayoutHelper`) |
| Tablet | Intended; Needs Verification on real devices |
| Desktop | Scaffold only; not product UX yet |

---

## Design Principles Checklist

- [x] Minimal role screens
- [x] Industrial kitchen dark surface
- [ ] Unified brand tokens across apps
- [ ] QuiKOT Red discipline enforced in code
- [ ] No food stock photography
- [ ] Apple-level whitespace polish
- [ ] Stripe-like hierarchy for billing totals
