# LabKOT — Security

> **Last updated:** 2026-07-18 · Honest assessment of **current** posture

[← Docs home](./README.md) · [API](./API.md) · [DEPLOYMENT](./DEPLOYMENT.md)

---

## Threat Model (Current)

| Asset | Threat | Likelihood on shared Wi‑Fi | Impact |
|-------|--------|----------------------------|--------|
| Order / table state | Read or mutate via HTTP | High | Service disruption / fraud |
| WebSocket feed | Spoof / eavesdrop | High | Stale or malicious UI |
| SQLite on billing device | Physical theft / backup leak | Medium | PII + sales history |
| Billing process | Kill app / DoS port 8765 | Medium | Full outage |

**Trusted environment assumption today:** private POS VLAN or lab network only.

---

## Authentication

**Not implemented.** No tokens, API keys, mTLS, or login screens.

**Planned:** device pairing + bearer token on HTTP and WS upgrade.

---

## Authorization

**Not implemented.** Any client can call any route (waiter-equivalent powers).

**Planned:** role-scoped credentials (waiter vs kitchen vs billing admin).

---

## LAN Security

| Control | Status |
|---------|--------|
| Bind address | `0.0.0.0` — all interfaces |
| TLS | No — HTTP/`ws://` |
| Android cleartext | `usesCleartextTraffic="true"` |
| Firewall guidance | Docs only (operational) |

Recommendations for pilots:

- Dedicated SSID/VLAN for POS devices
- No guest network access to billing IP
- Prefer binding to specific interface when implemented

---

## Data Protection

| Topic | Status |
|-------|--------|
| SQLite encryption | **Not implemented** |
| Field-level encryption | No |
| Backups | Manual / none automated |
| PII | Minimal today (no customer profiles) — still protect sales data |

---

## Secrets

- No cloud API keys in repo
- No `.env` secrets system
- Do not commit keystores

---

## API Security

| Issue | Severity |
|-------|----------|
| Unauthenticated mutations | Critical |
| Exception text in HTTP 500 bodies | Medium |
| No rate limiting | Medium |
| No request size limits documented | Low–Med |

See [API.md](./API.md).

---

## Network Security

Cleartext LAN is acceptable **only** on isolated networks. Public/cafe Wi‑Fi demos are unsafe.

---

## Application Signing

Release builds currently use **debug signing**. Production distribution requires a private upload keystore.

---

## Future Security Plan

1. Device enrollment + rotating tokens  
2. TLS (local CA or tunnel)  
3. Restrict bind address  
4. SQLCipher or platform encrypted storage  
5. Audit log of mutations  
6. Secure release signing + Play App Signing  
7. Remove or gate cleartext in production flavors  

---

## Responsible Disclosure

No formal security@ address in repo yet. **Needs Verification** — until then, report issues privately to the repository owner (`AtharvYoge` / project maintainers) before public disclosure.
