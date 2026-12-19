# PhishGuard — Scam Message Triage (PS5)

A scam message triage service built with **n8n** (core orchestration & intelligence), **Dart** (thin API & persistence backend), and **Flutter** (cross-platform UI).

Users forward a suspicious SMS, email, WhatsApp, or job offer message and receive:
1. Extracted links (safely **defanged**), sender details, phone numbers, and UPI/payment handles.
2. Threat intelligence checks (**URLhaus**, **VirusTotal v3**, and **RDAP domain age**) combined with **AI analysis** (Google Gemini with deterministic rules fallback).
3. A **plain-English explanation** of the risk and clear next steps.
4. Automatic queuing of unclear or high-impact cases for **Human-in-the-Loop review**.
5. A stretch **Community Feed of Trending Scams** fed strictly by human-approved, anonymized alerts and summarized on a schedule.

> **Synthetic Data Only:** All bundled samples and seeded feed entries use RFC-reserved `.invalid` / `.example` domains, fictional brands (`AuroraBank`, `NovaPay`, `CrestHire`, `SwiftParcel`), and `555-01xx` phone numbers. Never submit real personal data, OTPs, or passwords.

---

## Hackathon Rules Compliance Matrix

| Rule | How PhishGuard Meets It |
| :--- | :--- |
| **n8n runs the core logic** | The Dart backend never runs triage or approval logic itself — it forwards `POST /api/triage` to **n8n Workflow 01** and `POST /api/reviews/:id/decision` to **n8n Workflow 02**. |
| **Trigger + external service + branch + error handling per workflow** | All **4** workflows include all four elements (see [n8n/README.md](n8n/README.md) and run `python scripts/validate_workflows.py`). |
| **Human approves risky/hard-to-undo actions** | Publishing to the public Community Feed and sending external domain blocklist reports are blocked in both the **Flutter UI modal** and **n8n Workflow 02** unless `reviewerId` and `humanConfirmed: true` are explicitly provided. |
| **Sample / synthetic data only** | Built-in redaction in both Dart and n8n + strictly synthetic `.invalid`/`.example` dataset in [data/synthetic_samples.json](data/synthetic_samples.json). |
| **Credential-free workflow JSONs, repo, 3-min demo** | Zero `"credentials"` blocks or API keys anywhere in `n8n/workflows/*.json`; full 3-minute walkthrough in [docs/DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md). |

---

## Repository Structure

```text
ps5/
├── n8n/workflows/          # 4 credential-free exported n8n workflows + import guide
├── backend/                # Dart 3 (shelf) thin API + atomic JSON persistence store
├── frontend/               # Flutter 3 cross-platform app (Web, Android, Windows, iOS, macOS)
├── data/                   # Strictly synthetic sample messages
├── scripts/                # Workflow validator, synthetic demo sender, local env checker
├── docs/                   # Architecture diagram & 3-minute demo script
├── docker-compose.yml      # Optional 1-command backend + n8n stack
└── .env.example            # Optional API key placeholders (copy to .env locally)
```

---

## Quick Start

### 1. Validate n8n Workflows (Zero Setup)
```powershell
python scripts/validate_workflows.py
```

### 2. Start n8n + Dart Backend

**Option A — Docker Compose (recommended for instant n8n + backend)**
```powershell
Copy-Item .env.example .env   # Optional: add URLHAUS_AUTH_KEY / VIRUSTOTAL_API_KEY / GEMINI_API_KEY
docker compose up --build
```
- Dart backend: `http://localhost:8080/api/health`
- n8n editor: `http://localhost:5678`

**Option B — Run Natively**
```powershell
# Terminal 1: n8n (enable $env access inside nodes)
$env:N8N_BLOCK_ENV_ACCESS_IN_NODE="false"
$env:PHISHGUARD_BACKEND_URL="http://localhost:8080"
$env:PHISHGUARD_INTERNAL_SECRET="phishguard-local-dev-secret-change-me"
npx n8n

# Terminal 2: Dart backend
cd backend
dart pub get
dart run bin/server.dart
```

### 3. Import & Activate the 4 n8n Workflows
1. Open `http://localhost:5678` -> **Workflows** -> **Import from File**.
2. Import all 4 JSON files from `n8n/workflows/`.
3. Open **PhishGuard 01** -> **Settings** -> **Error Workflow** -> select **PhishGuard 03 - Global Error Monitor & Alerting**.
4. Toggle **Active** on all 4 workflows.

*(Optional)* Configure `URLHAUS_AUTH_KEY`, `VIRUSTOTAL_API_KEY`, and `GEMINI_API_KEY` via `.env`. Without keys, n8n exercises its real error-handling fallbacks cleanly and uses the built-in synthetic `.invalid` threat-intel catalog + deterministic rules analyzer so the full demo works immediately.

### 4. Run the Flutter Frontend
> Note: `frontend/` contains the clean Dart/Flutter `lib/`, `test/`, and `pubspec.yaml` sources. Generate platform runner folders once with `flutter create`.

```powershell
cd frontend
flutter create . --platforms=web,windows,android
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080
```
For Android emulator, use `--dart-define=API_BASE_URL=http://10.0.2.2:8080`.

### 5. Send Synthetic Demo Samples (Optional CLI Check)
```powershell
.\scripts\send_synthetic_samples.ps1
```

---

## Running Tests
```powershell
# Validate all n8n workflow JSONs (schema, zero secrets, mandatory rule nodes)
python scripts/validate_workflows.py

# Dart backend unit tests
cd backend; dart test

# Flutter widget tests
cd frontend; flutter test
```

## Documentation
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — Mermaid data flow, verdict thresholds, human-approval gates, and privacy design.
- [docs/DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md) — Timed 3-minute demo script for judges.
- [n8n/README.md](n8n/README.md) — Per-workflow breakdown and `$env` reference.
