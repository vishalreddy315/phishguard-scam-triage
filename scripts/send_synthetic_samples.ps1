<#
.SYNOPSIS
  Sends synthetic PhishGuard sample messages through the Dart backend -> n8n triage pipeline.
.PARAMETER BackendUrl
  Base URL of the running Dart backend (default: http://localhost:8080).
#>
param(
  [string]$BackendUrl = "http://localhost:8080"
)

$ErrorActionPreference = "Stop"
$SamplesPath = Join-Path $PSScriptRoot "..\data\synthetic_samples.json"
$Samples = Get-Content $SamplesPath -Raw | ConvertFrom-Json

Write-Host "Sending $($Samples.Count) synthetic messages to $BackendUrl/api/triage ..." -ForegroundColor Cyan

foreach ($s in $Samples) {
  $payload = @{
    channel = $s.channel
    sender  = $s.sender
    subject = $s.subject
    message = $s.message
  } | ConvertTo-Json -Depth 5

  try {
    $res = Invoke-RestMethod -Method Post -Uri "$BackendUrl/api/triage" -ContentType "application/json" -Body $payload -TimeoutSec 50
    Write-Host "[$($s.label)] verdict=$($res.verdict) score=$($res.riskScore)/100 ai=$($res.aiStatus) ti=$($res.threatIntel.mode)" -ForegroundColor Green
  } catch {
    Write-Host "[$($s.label)] ERROR: $($_.Exception.Message)" -ForegroundColor Red
  }
}

Write-Host "`nCheck Review Queue & Community Feed in the Flutter app!" -ForegroundColor Cyan
