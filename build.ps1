#!/usr/bin/env pwsh
# build.ps1 — ex1, ex2, ex3 Maven 빌드

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot

foreach ($svc in @("ex1", "ex2", "ex3")) {
    $dir = Join-Path $root $svc
    Write-Host "`n========== Building $svc ==========" -ForegroundColor Cyan
    Push-Location $dir
    try {
        ./mvnw.cmd package -DskipTests -B
        if ($LASTEXITCODE -ne 0) { throw "Build failed for $svc" }
        Write-Host "[$svc] Build OK" -ForegroundColor Green
    }
    finally {
        Pop-Location
    }
}

Write-Host "`nAll services built successfully." -ForegroundColor Green
