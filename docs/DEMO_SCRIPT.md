# PhishGuard — 3-Minute Demo Script

**Total runtime:** ~2:55 | **Data used:** Strictly synthetic `.invalid` / `.example` samples

---

## 0:00 – 0:25 | Hook & Rule Alignment (25s)
- **Show:** Flutter **Triage** screen + n8n canvas tab open side-by-side.
- **Say:**
  > "People get fake bank KYC texts, fake job offers asking for deposits, and phishing refund links every day. We built **PhishGuard** — a Flutter frontend with a thin Dart backend where **n8n runs the entire core logic**: extraction, threat intelligence, AI analysis, verdict branching, error handling, and human approval."
- **Highlight:** The green **n8n Connected** badge and the synthetic-data safety banner.

## 0:25 – 1:05 | Live Scam Triage (40s)
- **Click:** **Fake Bank KYC SMS** synthetic sample chip -> **Analyze via n8n**.
- **Point at the verdict card:**
  - Risk gauge score (~90+/100), **Likely Scam** badge, `Bank Impersonation`.
  - Plain-English explanation & recommended next steps.
  - **Defanged URLs** (`hxxp://aurorabank-kyc-update[.]invalid/login?id=99182`) — non-clickable for safety.
  - Threat Intel breakdown (`URLhaus`, `VirusTotal`, `RDAP` with graceful fallback tags when API keys are blank + synthetic `.invalid` TI match).
  - **Yellow banner:** *"Human Approval Required Before Publishing or Blocking"* — prove it was **NOT** auto-published yet.
- **Optional quick glance:** Switch to the n8n tab and click **Executions** to show the green path through Workflow 01 (Extract -> Parallel TI -> Merge -> AI/Fallback -> Switch Verdict -> Backend Callback).

## 1:05 – 1:35 | Unclear Case -> Human Review Queue (30s)
- **Click:** **Unclear Recruiter Outreach** chip -> **Analyze via n8n**.
- **Point at:** Verdict is **Needs Human Review** (amber), queued with explanation (*mixed signals / confidence below 0.70*).
- **Quick mention:** If we click **Legitimate Digest**, it goes down the `LIKELY_SAFE` branch instead — showing all 3 Switch branches live!

## 1:35 – 2:15 | Human-in-the-Loop Approval (40s)
- **Navigate to:** **Review** tab (point out pending badge count!).
- **Click:** On the `Fake Bank KYC SMS` item, click **Approve & Publish**.
- **Show the modal:** Enter note `"Confirmed lookalike KYC phishing domain"`, tick the explicit confirmation checkbox, click **Approve & Publish**.
- **Say:**
  > "Publishing publicly or blocking a domain is risky and hard to undo. n8n Workflow 02 actually enforces `humanConfirmed === true` — without it, it rejects the request with HTTP 400. Now that a human approved it, n8n anonymizes and publishes the alert."
- **Optional:** On the unclear recruiter email, click **Mark Safe** to show false-positive handling via Workflow 02.

## 2:15 – 2:40 | Stretch: Community Feed & Scheduled Advisory (25s)
- **Navigate to:** **Community** tab.
- **Show:** The newly approved `Bank Impersonation (SMS)` alert now appears with its report count incremented, defanged domain, and `"Verified by analyst-demo"` badge!
- **Point at top dark banner:** Explain **n8n Workflow 04** runs every 6 hours to compute trending scam categories and produce a plain-English advisory.

## 2:40 – 3:00 | Reliability, Error Handling & Closing (20s)
- **Navigate to:** **n8n Ops** tab.
- **Show:** All 4 exported credential-free workflows, the live **Human-Approval Audit Log**, and **Workflow 03 (`Error Trigger`)** error monitor panel.
- **Close:**
  > "All 4 n8n workflows are exported without credentials in the GitHub repo, validated by an automated script, and handle external API failures gracefully. Thank you!"
