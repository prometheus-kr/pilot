#!/usr/bin/env pwsh
# test.ps1 — ex1, ex2, ex3 마이크로서비스 통합 테스트

$ErrorActionPreference = "Stop"

$services = @(
    @{ name = "ex1"; port = 8081 },
    @{ name = "ex2"; port = 8082 },
    @{ name = "ex3"; port = 8083 }
)

$pass = 0
$fail = 0

function Test-Step {
    param([string]$Label, [scriptblock]$Action)
    try {
        $result = & $Action
        Write-Host "  [PASS] $Label" -ForegroundColor Green
        $script:pass++
        return $result
    }
    catch {
        Write-Host "  [FAIL] $Label — $($_.Exception.Message)" -ForegroundColor Red
        $script:fail++
        return $null
    }
}

Write-Host "`n============================================" -ForegroundColor Cyan
Write-Host "  Microservice Integration Test" -ForegroundColor Cyan
Write-Host "============================================`n" -ForegroundColor Cyan

# ── 1. Health Check ──
Write-Host "--- 1. Health Check ---" -ForegroundColor Yellow
foreach ($svc in $services) {
    Test-Step "$($svc.name) health" {
        $r = Invoke-RestMethod -Uri "http://localhost:$($svc.port)/api/health" -Method Get
        if ($r.status -ne "UP") { throw "status=$($r.status)" }
    }
}

# ── 2. 각 서비스에 데이터 생성 ──
Write-Host "`n--- 2. Create Samples ---" -ForegroundColor Yellow
$createdIds = @{}
foreach ($svc in $services) {
    $id = Test-Step "$($svc.name) POST /api/samples" {
        $body = @{ name = "test-$($svc.name)-$(Get-Date -Format 'HHmmss')" } | ConvertTo-Json
        $r = Invoke-RestMethod -Uri "http://localhost:$($svc.port)/api/samples" -Method Post -Body $body -ContentType "application/json"
        if (-not $r.id) { throw "No id returned" }
        Write-Host "         created id=$($r.id) name=$($r.name)" -ForegroundColor DarkGray
        return $r.id
    }
    $createdIds[$svc.name] = $id
}

# ── 3. 생성된 데이터 개별 조회 ──
Write-Host "`n--- 3. Get Sample by ID ---" -ForegroundColor Yellow
foreach ($svc in $services) {
    $id = $createdIds[$svc.name]
    if ($id) {
        Test-Step "$($svc.name) GET /api/samples/$id" {
            $r = Invoke-RestMethod -Uri "http://localhost:$($svc.port)/api/samples/$id" -Method Get
            if ($r.id -ne $id) { throw "Expected id=$id, got $($r.id)" }
            Write-Host "         id=$($r.id) name=$($r.name)" -ForegroundColor DarkGray
        }
    }
}

# ── 4. 전체 목록 조회 ──
Write-Host "`n--- 4. List All Samples ---" -ForegroundColor Yellow
foreach ($svc in $services) {
    Test-Step "$($svc.name) GET /api/samples" {
        $r = Invoke-RestMethod -Uri "http://localhost:$($svc.port)/api/samples" -Method Get
        $count = if ($r -is [array]) { $r.Count } else { 1 }
        Write-Host "         count=$count" -ForegroundColor DarkGray
        if ($count -lt 1) { throw "Empty list" }
    }
}

# ── 5. 체인 호출 (ex1 → ex2 → ex3) ──
Write-Host "`n--- 5. Chain Call (ex1 -> ex2 -> ex3) ---" -ForegroundColor Yellow
Test-Step "ex1 GET /api/chain" {
    $r = Invoke-RestMethod -Uri "http://localhost:8081/api/chain" -Method Get
    if ($r.service -ne "ex1") { throw "Expected ex1, got $($r.service)" }
    if ($r.next.service -ne "ex2") { throw "Expected next=ex2, got $($r.next.service)" }
    if ($r.next.next.service -ne "ex3") { throw "Expected next.next=ex3" }
    Write-Host "         ex1 -> ex2 -> ex3 (End of chain)" -ForegroundColor DarkGray
}

# ── 6. 서비스 간 직접 호출 ──
Write-Host "`n--- 6. Direct Service Calls ---" -ForegroundColor Yellow
$calls = @(
    @{ from = "ex1"; to = "ex2"; port = 8081 },
    @{ from = "ex1"; to = "ex3"; port = 8081 },
    @{ from = "ex2"; to = "ex1"; port = 8082 },
    @{ from = "ex2"; to = "ex3"; port = 8082 },
    @{ from = "ex3"; to = "ex1"; port = 8083 },
    @{ from = "ex3"; to = "ex2"; port = 8083 }
)
foreach ($c in $calls) {
    Test-Step "$($c.from) -> $($c.to) via /api/call/$($c.to)" {
        $r = Invoke-RestMethod -Uri "http://localhost:$($c.port)/api/call/$($c.to)" -Method Get
        if ($r.response.service -ne $c.to) { throw "Expected $($c.to), got $($r.response.service)" }
    }
}

# ── 7. 데이터 삭제 ──
Write-Host "`n--- 7. Delete Samples ---" -ForegroundColor Yellow
foreach ($svc in $services) {
    $id = $createdIds[$svc.name]
    if ($id) {
        Test-Step "$($svc.name) DELETE /api/samples/$id" {
            Invoke-WebRequest -Uri "http://localhost:$($svc.port)/api/samples/$id" -Method Delete | Out-Null
        }
    }
}

# ── 8. 삭제 확인 ──
Write-Host "`n--- 8. Verify Deletion ---" -ForegroundColor Yellow
foreach ($svc in $services) {
    $id = $createdIds[$svc.name]
    if ($id) {
        Test-Step "$($svc.name) GET /api/samples/$id returns 400" {
            try {
                Invoke-WebRequest -Uri "http://localhost:$($svc.port)/api/samples/$id" -Method Get -ErrorAction Stop | Out-Null
                throw "Expected error but got 200"
            }
            catch {
                $status = $_.Exception.Response.StatusCode.value__
                if ($status -ne 400) { throw "Expected 400, got $status" }
            }
        }
    }
}

# ── Result ──
Write-Host "`n============================================" -ForegroundColor Cyan
Write-Host "  Results: $pass passed, $fail failed" -ForegroundColor $(if ($fail -eq 0) { "Green" } else { "Red" })
Write-Host "============================================`n" -ForegroundColor Cyan

if ($fail -gt 0) { exit 1 }
