# Contributing to LabKOT

> **Last updated:** 2026-07-18

[← Docs home](./README.md) · [Rules](./Rules.md) · [TESTING](./TESTING.md)

---

## Developer Setup

1. Install Flutter (Dart SDK compatible with `^3.12.0`)
2. Clone `git@github.com:AtharvYoge/labKOT.git`
3. `cd restaurant_pos && flutter pub get`
4. Read [Architecture.md](./Architecture.md) and [Rules.md](./Rules.md)
5. Run billing, then waiter/kitchen per [README](./README.md)

---

## Coding Workflow

1. Create a branch from latest `main`
2. Implement the smallest change that solves the problem
3. `flutter analyze` + `flutter test`
4. Update docs (`Memory.md` always; others as needed)
5. Open PR with test plan

---

## Git Workflow

```bash
git checkout main
git pull origin main
git checkout -b feature/short-description
# ... work ...
git add -A
git commit -m "feat: short description"
git push -u origin HEAD
```

Never force-push `main`.

---

## Branch Naming

| Prefix | Use |
|--------|-----|
| `feature/` | New capability |
| `fix/` | Bug fix |
| `docs/` | Documentation only |
| `chore/` | Tooling / cleanup |
| `refactor/` | No behavior change (prefer small) |

---

## Commit Standards

- Imperative mood: `fix:`, `feat:`, `docs:`, `test:`, `chore:`
- Explain *why* in body when non-obvious
- Do not commit secrets, keystores, or large binaries

Example:

```text
docs: create comprehensive engineering knowledge base

Add /docs as the single source of truth for architecture,
API, database, security, and project memory.
```

---

## Review Checklist

- [ ] Matches existing architecture (master/client)
- [ ] No silent API/schema breaks
- [ ] Tests added or manual test noted
- [ ] Docs updated
- [ ] No unnecessary dependencies
- [ ] UI follows role boundaries

---

## Definition of Done

- Code compiles on target flavor(s)
- Analyze clean of errors
- Tests pass
- Behavior matches PR description
- `Memory.md` updated
- Related docs updated if API/DB/UI/architecture/phases changed

---

## Documentation Expectations

`/docs` is the source of truth. Prefer updating docs over leaving stale `lib/README.md` comments.

---

## AI Contribution Guidelines

Follow [Rules.md — Boundaries for AI](./Rules.md). Especially:

- Do not invent features
- Mark Planned / Needs Verification
- Update Memory on every session that changes code
- Ask before rewriting architecture
