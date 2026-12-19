# PhishGuard n8n Workflows

All core triage, threat-intelligence enrichment, AI analysis, human-approval gating, error monitoring, and trending-scam aggregation logic runs inside **n8n**.

Every exported JSON in `n8n/workflows/` is **completely credential-free** (no embedded API keys, tokens, or `"credentials"` blocks). External keys are read safely from environment variables (`$env.*`) and every external HTTP node uses `retryOnFail` + `onError: "continueErrorOutput"` so workflows degrade gracefully even before optional keys are added.

## Included Workflows

| File | Trigger | External Service(s) | Decision Branches | Error Handling |
| :--- | :--- | :--- | :--- | :--- |
| `01_phishguard_core_triage.json` | Webhook (`POST /webhook/phishguard-triage`) | URLhaus API, VirusTotal v3, RDAP (`rdap.org`), Gemini `:generateContent`, Dart backend callbacks | `Valid Request?`, `Has URL / Domain?`, `Switch Verdict Branch` (`SCAM` / `NEEDS_REVIEW` / `LIKELY_SAFE`) | Validation `400` response, per-service fallback nodes, AI rules-engine fallback, backend degraded response |
| `02_human_review_and_community_feed.json` | Webhook (`POST /webhook/phishguard-review-decision`) | Dart backend (`/api/internal/community-feed`, `/api/internal/reviews/resolve`, `/api/internal/audit-log`), optional community & blocklist webhooks | `Approval Gate Valid?`, `Switch Analyst Action` (`APPROVE_SCAM_PUBLISH`, `APPROVE_BLOCK_DOMAIN`, `MARK_SAFE_FALSE_POSITIVE`, `ESCALATE_INVESTIGATION`) | Explicit `humanConfirmed=true` guard (`400`), webhook warning fallback, `502` action error response |
| `03_error_monitor_alert.json` | `Error Trigger` | Dart backend (`/api/internal/error-logs`), optional Ops alert webhook | `Is Critical Severity?` | Local dead-letter fallback node if backend/alert webhooks fail |
| `04_trending_scams_digest.json` | `Schedule Trigger` (every 6 hours) | Dart backend (`/api/community/feed`, `/api/internal/trending-digest`), Gemini `:generateContent` | `Enough Reports for Advisory?` | Feed fetch error handler, template advisory fallback, digest publish error log |

## Import & Activation Steps

1. Start n8n (see root [docker-compose.yml](../docker-compose.yml) or run `npx n8n`).
   - Make sure `N8N_BLOCK_ENV_ACCESS_IN_NODE=false` is set if you want `$env.*` variables read inside nodes.
2. Open `http://localhost:5678` -> **Workflows** -> **Import from File**.
3. Import all 4 JSON files from `n8n/workflows/`.
4. Open **Workflow 01** (`Settings` -> **Error Workflow**) and select **PhishGuard 03 - Global Error Monitor & Alerting** so uncaught errors automatically fire Workflow 03.
5. Toggle **Active** on Workflows 01, 02, 03, and 04.
6. Set optional environment variables (see root [.env.example](../.env.example)):
   - `PHISHGUARD_BACKEND_URL` (e.g., `http://backend:8080` in Docker, or `http://localhost:8080` natively)
   - `PHISHGUARD_INTERNAL_SECRET` (must match backend `INTERNAL_API_SECRET`)
   - `URLHAUS_AUTH_KEY`, `VIRUSTOTAL_API_KEY`, `GEMINI_API_KEY` (optional — workflows run in clean fallback / synthetic `.invalid` demo mode when blank)
   - `COMMUNITY_ALERT_WEBHOOK_URL`, `BLOCKLIST_WEBHOOK_URL`, `ERROR_ALERT_WEBHOOK_URL` (optional Slack/Discord/SOC webhooks)
   - `SYNTHETIC_DEMO_TI` (`true` by default for `.invalid` sample messages; set `false` for pure live-API mode)

## Privacy & Human-Approval Guarantees

- PII sequences (card-like numbers, ID numbers, inline `password:`/`otp:`/`pin:` values) are redacted **before** AI analysis or backend storage.
- URLs returned to the Flutter UI and published to the Community Feed are **defanged** (`hxxps://domain[.]tld`).
- **Nothing** is auto-published to the public Community Feed or sent to an external blocklist webhook without a human reviewer setting `humanConfirmed: true` through Workflow 02.
