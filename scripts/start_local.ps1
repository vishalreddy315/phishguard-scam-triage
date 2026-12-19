<#
.SYNOPSIS
  Quick local environment checker and startup helper for PhishGuard.
#>
$ErrorActionPreference = "Continue"
$Root = Split-Path $PSScriptRoot -Parent

Write-Host "=== PhishGuard Environment Check ===" -ForegroundColor Cyan
@('docker','node','npx','dart','flutter','python','git') | ForEach-Object {
  $cmd = Get-Command $_ -ErrorAction SilentlyContinue
  if ($cmd) {
    Write-Host "  [OK] $_ -> $($cmd.Source)" -ForegroundColor Green
  } else {
    Write-Host "  [MISSING] $_" -ForegroundColor Yellow
  }
}

Write-Host "`nRunning n8n workflow validation..." -ForegroundColor Cyan
python (Join-Path $PSScriptRoot "validate_workflows.py")

Write-Host "`nNext steps:" -ForegroundColor Cyan
Write-Host "  1. Backend + n8n (Docker): docker compose up --build"
Write-Host "     OR natively:  npx n8n   (in one terminal)"
Write-Host "                   cd backend; dart pub get; dart run bin/server.dart"
Write-Host "  2. Open http://localhost:5678, import all JSON files in n8n/workflows/, and toggle them Active."
Write-Host "  3. Frontend: cd frontend; flutter create . --platforms=web,windows,android; flutter pub get; flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080"
Write-Host "  4. Seed synthetic triage cases: .\scripts\send_synthetic_samples.ps1"
