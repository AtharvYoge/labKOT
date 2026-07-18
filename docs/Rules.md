# LabKOT — Engineering Rules

> **Last updated:** 2026-07-18 · Handbook for humans and AI contributors

[← Docs home](./README.md) · [CONTRIBUTING](./CONTRIBUTING.md) · [Architecture](./Architecture.md)

---

## Coding Standards

- Prefer clear, readable Dart over clever abstractions.
- Match existing style in the file you edit (imports, naming, spacing).
- Keep PRs focused; do not mix refactors with features unless approved.
- Run `flutter analyze` and relevant tests before merge.
- Do not introduce new state-management frameworks without approval.

## Naming Conventions

| Kind | Convention | Example |
|------|------------|---------|
| Files | `snake_case.dart` | `order_service.dart` |
| Classes | `PascalCase` | `OrderService` |
| Members | `camelCase` | `markFoodDelivered` |
| Private | `_leadingUnderscore` | `_isReloading` |
| Constants | `camelCase` or `lowerCamel` as in file | `port = 8765` |
| Enums | `camelCase` values | `OrderStatus.newOrder` |
| Android flavors | lowercase | `waiter`, `billing`, `kitchen` |

## Folder Structure Rules

| Location | Allowed |
|----------|---------|
| `screens/` | Full pages only — compose widgets, call services |
| `widgets/` | Reusable UI — no direct SQLite |
| `models/` | Pure data / enums — no Flutter networking |
| `services/` | Business logic, DB, network |
| `providers/` | DI / Inherited widgets only |
| `data/` | Static seed data |
| `utils/` | Pure helpers |
| `docs/` | Project documentation (source of truth) |

Do not create parallel “v2” trees. Extend existing folders.

## State Management Rules

- **Canonical store:** `OrderService` (+ `NetworkSyncStatus` for connection UX).
- **UI binding:** `OrderProvider` / `ListenableBuilder` / listeners.
- Use `OrderService.master()` only in billing shell.
- Use `OrderService.client()` only in waiter/kitchen shells.
- Use `OrderService.local()` for tests.
- Do not add Riverpod/Bloc/GetX without an ADR and docs update.

## Database Rules

- Only the **billing master** writes operational SQLite in production topology.
- Schema changes require `onUpgrade` + [DATABASE.md](./DATABASE.md) + version bump.
- Repositories own SQL; UI never opens the DB.
- Do not call `clearAllData()` in production paths without explicit tooling.

## Networking Rules

- Port **8765** is the LAN contract; changing it requires docs + config migration.
- Prefer extending `LocalServerService` routes over ad-hoc sockets.
- Clients must tolerate WS disconnect (reconnect + HTTP backup already exist).
- Log with `NetworkDebugLog` tags; do not `print` ad hoc in network layer.
- Never assume TLS exists today — cleartext is current reality (see Security).

## UI Rules

- Role apps keep separate themes (teal / indigo / deepOrange seeds today).
- Kitchen dashboard intentionally dark; do not force Material light onto it without design review.
- Reuse existing cards/sheets before inventing new containers.
- Await network mutations in UI when user-visible success depends on them.
- Debug banners only in `kDebugMode` (`NetworkDebugShell`).

## Component / Reusable Widget Rules

Prefer extending:

- `TableCard`, `KitchenOrderCard`, `OrderStatusButtons`
- `BillSummaryCard`, `OperationalQueueSheet`
- `ServerConnectionGate`, `NetworkDebugShell`

Avoid duplicating status colors — use enum extensions on `TableStatus` / `OrderStatus`.

## Error Handling Rules

- Surface failures to users for order submit and payment.
- Server handlers: log with stack; avoid leaking internals in production (today may write `e.toString()` — improve carefully).
- Client sync push may use `throwOnError: false` — do not silently ignore *user-initiated* writes.

## Logging Standards

| Tag | Use |
|-----|-----|
| `[POS-SERVER]` | Billing HTTP server |
| `[POS-CLIENT]` | HTTP client |
| `[POS-SYNC]` | Reloads / snapshots |
| `[POS-WS]` | WebSocket |
| `[POS-UI]` | Significant UI rebuild signals |
| `[POS-ERROR]` | Failures |

## Comments & Documentation

- Comment *why*, not what, for non-obvious constraints (e.g. post-kitchen protection).
- Update `/docs` when behavior, API, schema, or phases change.
- Mark unimplemented features **Planned**; mark uncertainty **Needs Verification**.

## Testing Standards

- Unit-test domain logic with `OrderService.local()`.
- Widget tests for critical waiter/kitchen flows.
- Any new network route needs at least a documented manual test (integration harness Planned).
- Do not delete existing tests to “make CI green.”

## Git Rules

| Item | Rule |
|------|------|
| Branch | `main` is default; feature branches `feature/<slug>`, fixes `fix/<slug>` |
| Commits | Imperative, scoped (`docs:`, `fix:`, `feat:`) |
| Hooks | Do not skip hooks unless explicitly requested |
| Force push | Never to `main` |

## Pull Request Rules

- Describe why, test plan, and docs touched.
- Screenshots for UI changes when possible.
- Checklist: analyze, tests, docs Memory/Phases/API as needed.

## Performance Rules

- Avoid full-screen rebuild storms; kitchen already uses a 1s timer — do not add more global timers lightly.
- Prefer incremental UI updates over re-decoding huge snapshots when introducing deltas (future).
- Keep debug logging behind `kDebugMode`.

## Offline Rules

- Today clients **cannot** operate without billing master.
- Do not pretend offline-first in UX copy until an outbox exists.
- Document startup order: billing first.

## Security Rules

- Do not weaken cleartext flags “for convenience” on public Wi‑Fi demos without warning.
- No secrets in git.
- Treat LAN API as untrusted until auth ships.
- Release signing must not ship with debug keys for production stores.

---

## Boundaries for AI

### AI MUST NOT

- Delete or rewrite working architecture without approval
- Change public HTTP/WS contracts silently
- Rename files/packages casually
- Remove comments wholesale
- Duplicate large code blocks instead of reusing widgets/services
- Invent QuiKOT, Admin, Firebase, Shelf, or Riverpod as if implemented
- Add dependencies for convenience
- Force-push or rewrite git history

### AI SHOULD

- Read existing implementation first
- Reuse `OrderService`, backends, widgets
- Ask before architectural changes
- Update `docs/Memory.md` (and related docs) when changing code
- Prefer smallest viable change

---

## Preferred Packages (Approved)

| Package | Purpose |
|---------|---------|
| `flutter` / SDK | UI |
| `cupertino_icons` | Icons |
| `sqflite` / `sqflite_common_ffi` | SQLite |
| `path` | Paths |
| `http` | HTTP client |
| `web_socket_channel` | WS client |
| `flutter_lints` | Lint |
| `flutter_test` | Tests |

## Avoided Packages (Unless Approved)

| Package | Why |
|---------|-----|
| Riverpod / Bloc / GetX | Conflicts with current `OrderProvider` model |
| Shelf | Server already uses `dart:io` HttpServer |
| Firebase stack | Cloud sync Planned; not current architecture |
| Random network discovery libs | Prefer explicit `ServerConfig` until designed |
| Heavy DI frameworks | Premature for current size |

New dependencies require: PR justification, `pubspec` pin, docs update (Memory + Architecture if architectural).
