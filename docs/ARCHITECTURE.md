# PhishGuard Architecture

## Core Principle: n8n Runs the Logic

PhishGuard strictly separates orchestration/intelligence (inside **n8n**) from API/UI/persistence:

- **Flutter App (`frontend/`)**: Cross-platform UI for forwarding messages, reading plain-English verdicts, reviewing unclear/high-impact cases with explicit human confirmation dialogs, browsing the Community Trending Scams feed, and monitoring n8n health/errors.
- **Dart Backend (`backend/`)**: Thin `shelf` HTTP API + atomic JSON-file persistence store. It **never** bypasses n8n:
  - `POST /api/triage` forwards every message straight to **n8n Workflow 01**.
  - `POST /api/reviews/:id/decision` forwards every analyst action straight to **n8n Workflow 02**.
  - Internal callback routes (`/api/internal/*`) are guarded by `X-PhishGuard-Internal-Key` so only n8n writes verdicts, review-queue entries, approved community alerts, audit logs, error logs, and trend digests.
- **n8n Suite (`n8n/workflows/`)**: Four modular, credential-free workflows covering triage, human approval, global error monitoring, and scheduled trending advisories.

## End-to-End Flow

```mermaid
flowchart LR
  U["User / Analyst (Flutter)"] -->|HTTP JSON| B["Dart Backend (shelf)"]
  B -->|POST /webhook/phishguard-triage| W1["n8n WF 01: Core Triage"]
  W1 --> P["Extract Indicators & Redact PII"]
  P -->|"Has URL/Domain?"| TI["URLhaus + VirusTotal + RDAP"]
  P -->|No URL| AGG["Aggregate TI + Heuristics"]
  TI -->|"OK or Error Fallback"| AGG
  AGG --> AI["Gemini API (or Rules Fallback)"]
  AI --> SW{"Switch Verdict"}
  SW -->|"SCAM (>=70)"| Q1["Stage Approval in Backend"]
  SW -->|"NEEDS_REVIEW (35-69 / low conf)"| Q2["Queue Unclear Case"]
  SW -->|"LIKELY_SAFE (<35)"| Q3["Log Safe Verdict"]
  U -->|"Human confirms"| B2["POST /api/reviews/:id/decision"]
  B2 -->|POST /webhook/phishguard-review-decision| W2["n8n WF 02: Human Approval"]
  W2 -->|"humanConfirmed=true"| CF["Publish Anonymized Scam / Blocklist"]
  W4["n8n WF 04: Schedule (6h)"] -->|"Fetch & Summarize"| CF
  W3["n8n WF 03: Error Trigger"] -->|"Log & Alert"| ERR["Ops Error Monitor"]
```

## Decision Thresholds (Workflow 01)

| Signal | Condition | Verdict | Auto Action | Blocked Until Human Approval |
| :--- | :--- | :--- | :--- | :--- |
| Strong malicious TI hit OR composite score ≥ 70 with confidence ≥ 0.70 | High confidence | `SCAM` | Return plain-English warning + stage approval record (`APPROVAL_TO_PUBLISH`) | Publishing to Community Feed; sending domain to external blocklist webhook |
| Composite score 35–69 OR confidence < 0.70 OR ≥2 TI services degraded on borderline item | Ambiguous | `NEEDS_REVIEW` | Return cautious explanation + enqueue `UNCLEAR_VERDICT` | Final classification, publishing, or blocking |
| Score < 35 with confidence ≥ 0.70 and no malicious TI hits | Low risk | `LIKELY_SAFE` | Return calm verdict with caveats + log case | N/A |

## Human-in-the-Loop Risk Gate (Workflow 02)

Why gate high-risk actions?
1. **Defamation / false-positive risk**: Auto-publishing a legitimate startup's domain to a public Trending Scams feed can cause real harm.
2. **Irreversibility**: Dispatching a domain blocklist or abuse report to external security partners is hard to undo.

Enforcement exists in **two layers**:
- **Flutter UI**: `approval_dialog.dart` requires the analyst to read the impact warning, enter a reviewer note, and explicitly tick a confirmation checkbox before sending `humanConfirmed: true`.
- **n8n Workflow 02**: `Validate Reviewer Approval` rejects any `APPROVE_SCAM_PUBLISH` or `APPROVE_BLOCK_DOMAIN` call lacking `reviewerId` or `humanConfirmed === true` with HTTP `400`.

## Security & Synthetic Data Hygiene

- **Credential-free exports**: Zero `"credentials"` blocks or hardcoded keys in `n8n/workflows/*.json`.
- **Defanged URLs everywhere**: Links are rendered as `hxxps://domain[.]tld` in Flutter and Community Feed payloads, never as clickable links.
- **PII redaction in two layers**: Both `PiiRedactor` (Dart) and `Extract Indicators & Redact PII` (n8n) scrub card-like sequences, ID numbers, and inline `password:`/`otp:`/`pin:` secrets before AI calls or persistence.
- **Synthetic dataset**: All samples use RFC-reserved `.invalid`, `.example`, `.example.org`, fictional brands (`AuroraBank`, `NovaPay`, `CrestHire`, `SwiftParcel`), and `555-01xx` phone numbers.
