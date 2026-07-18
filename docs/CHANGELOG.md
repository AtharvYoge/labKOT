# Changelog

All notable changes to LabKOT (`restaurant_pos`) are documented here.

Format inspired by [Keep a Changelog](https://keepachangelog.com/).  
Versioning aims for [SemVer](https://semver.org/) for product tags; `pubspec` may lag intentional product maturity.

[← Docs home](./README.md)

---

## Unreleased

### Added

- Comprehensive `/docs` engineering knowledge base (PRD, Architecture, API, Database, Security, etc.)
- LAN setup guide (`lib/services/network/LAN_SETUP.md`) — when committed with network work
- Server connection gate and connection health UX — **Needs Verification** against final commit set

### Changed

- Network sync hardening (WS reconnect, HTTP backup, debug banner gating) — present in working tree / pending commit as of 2026-07-18

### Fixed

- *(Pending formal release notes for uncommitted network UX)*

---

## v1.0.0+1 — 2026-05-31 (package version)

> Corresponds to pubspec `1.0.0+1` and commit `2d65298` era (“stable multi-terminal architecture”). Treat as **early product**, not production-certified 1.0.

### Added

- Multi-terminal architecture: billing master + waiter/kitchen clients
- Android product flavors (`waiter`, `billing`, `kitchen`) with distinct application IDs
- SQLite persistence on billing master
- LAN HTTP API + WebSocket sync
- Role-isolated app shells and workflows
- Billing counter payment flow
- Simulated receipt printing

### Changed

- From single-process shared service model toward networked master/client

### Fixed

- Multi-device sandbox limitation (separate DBs per applicationId) via central server

---

## Earlier — 2026-05-26 … 2026-05-27

### Added

- Tables screen with status colors (`cdce993`)
- Initial restaurant POS MVP (`6473fc7`)
- Menu, shared order service, live kitchen workflow (`d08a7e6`)

---

## Maintenance

On each release:

1. Move Unreleased notes into a new version section  
2. Bump `pubspec.yaml`  
3. Update [Memory.md](./Memory.md)  
4. Tag git release when appropriate  
