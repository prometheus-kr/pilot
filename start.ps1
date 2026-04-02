#!/usr/bin/env pwsh
# start.ps1 — 빌드 후 docker-compose up

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot

Write-Host "=== Step 1: Maven Build ===" -ForegroundColor Yellow
& "$root\build.ps1"

Write-Host "`n=== Step 2: Docker Compose Up ===" -ForegroundColor Yellow
Push-Location $root
try {
    docker-compose up --build -d
    if ($LASTEXITCODE -ne 0) { throw "docker-compose up failed" }
    Write-Host "`nAll services started." -ForegroundColor Green
    Write-Host "  ex1 -> http://localhost:8081"
    Write-Host "  ex2 -> http://localhost:8082"
    Write-Host "  ex3 -> http://localhost:8083"
    Write-Host "  Chain test -> http://localhost:8081/api/chain"
}
finally {
    Pop-Location
}
