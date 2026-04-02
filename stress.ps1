#!/usr/bin/env pwsh
# stress.ps1 — 마이크로서비스 스트레스 테스트
#
# 사용법:
#   .\stress.ps1                          # 기본값: 10초, 동시 10개
#   .\stress.ps1 -Duration 30 -Concurrency 20
#   .\stress.ps1 -Duration 60 -Concurrency 50 -Target ex1

param(
    [int]$Duration = 10,       # 테스트 시간 (초)
    [int]$Concurrency = 10,       # 동시 요청 수
    [string]$Target = "all"     # all | ex1 | ex2 | ex3
)

$ErrorActionPreference = "Stop"

# ── 대상 서비스 ──
$allServices = @{
    ex1 = "http://localhost:8081"
    ex2 = "http://localhost:8082"
    ex3 = "http://localhost:8083"
}

if ($Target -eq "all") {
    $services = $allServices
}
elseif ($allServices.ContainsKey($Target)) {
    $services = @{ $Target = $allServices[$Target] }
}
else {
    Write-Host "Unknown target: $Target (use all, ex1, ex2, ex3)" -ForegroundColor Red
    exit 1
}

# ── 시나리오 정의 ──
# 각 시나리오별 가중치(weight)로 실제 트래픽 비율 조절
$scenarios = @(
    @{ name = "Health Check"; method = "GET"; path = "/api/health"; weight = 5; body = $null }
    @{ name = "Create Sample"; method = "POST"; path = "/api/samples"; weight = 20; body = '{"name":"stress-__RND__"}' }
    @{ name = "List Samples"; method = "GET"; path = "/api/samples"; weight = 30; body = $null }
    @{ name = "Get by ID"; method = "GET"; path = "/api/samples/1"; weight = 25; body = $null }
    @{ name = "Chain Call"; method = "GET"; path = "/api/chain"; weight = 10; body = $null }
    @{ name = "Service Info"; method = "GET"; path = "/api/info"; weight = 10; body = $null }
)

# 가중치 기반 시나리오 선택 테이블
$totalWeight = ($scenarios | Measure-Object -Property weight -Sum).Sum
$weightTable = @()
foreach ($s in $scenarios) {
    for ($i = 0; $i -lt $s.weight; $i++) { $weightTable += $s }
}

Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  Stress Test" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  Duration    : ${Duration}s"
Write-Host "  Concurrency : $Concurrency"
Write-Host "  Targets     : $($services.Keys -join ', ')"
Write-Host "  Scenarios   : $($scenarios.Count) types (weighted)"
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""

# ── 사전 데이터 준비 (Get by ID 가 404 안 나도록) ──
Write-Host "--- Preparing seed data ---" -ForegroundColor Yellow
$seedIds = @{}
foreach ($svc in $services.Keys) {
    $base = $services[$svc]
    $ids = [System.Collections.Generic.List[int]]::new()
    for ($i = 0; $i -lt 5; $i++) {
        try {
            $r = Invoke-RestMethod -Uri "$base/api/samples" -Method POST `
                -ContentType "application/json" -Body "{`"name`":`"seed-$i`"}"
            $ids.Add([int]$r.id)
        }
        catch {}
    }
    $seedIds[$svc] = $ids
    Write-Host "  $svc : seeded $($ids.Count) items (ids: $($ids -join ','))"
}
Write-Host ""

# ── 스트레스 실행 (Runspace Pool) ──
Write-Host "--- Running stress test (${Duration}s) ---" -ForegroundColor Yellow

$scriptBlock = {
    param($BaseUrls, $WeightTable, $DurationSec, $SeedIds)

    $results = [System.Collections.Generic.List[psobject]]::new()
    $rand = [System.Random]::new()
    $client = [System.Net.Http.HttpClient]::new()
    $client.Timeout = [TimeSpan]::FromSeconds(10)
    $deadline = [DateTime]::UtcNow.AddSeconds($DurationSec)
    $baseKeys = @($BaseUrls.Keys)

    while ([DateTime]::UtcNow -lt $deadline) {
        $scenario = $WeightTable[$rand.Next($WeightTable.Count)]
        $svcKey = $baseKeys[$rand.Next($baseKeys.Count)]
        $baseUrl = $BaseUrls[$svcKey]

        # Get by ID 시나리오는 seed 데이터의 ID를 사용
        $path = $scenario.path
        if ($path -eq "/api/samples/1" -and $SeedIds.ContainsKey($svcKey)) {
            $ids = $SeedIds[$svcKey]
            if ($ids.Count -gt 0) {
                $pick = $ids[$rand.Next($ids.Count)]
                $path = "/api/samples/$pick"
            }
        }
        $url = "$baseUrl$path"
        $method = $scenario.method

        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $statusCode = 0
        $err = $null

        try {
            if ($method -eq "GET") {
                $resp = $client.GetAsync($url).GetAwaiter().GetResult()
            }
            elseif ($method -eq "POST") {
                $bodyText = $scenario.body -replace "__RND__", $rand.Next(999999)
                $content = [System.Net.Http.StringContent]::new($bodyText, [System.Text.Encoding]::UTF8, "application/json")
                $resp = $client.PostAsync($url, $content).GetAwaiter().GetResult()
            }
            elseif ($method -eq "DELETE") {
                $resp = $client.DeleteAsync($url).GetAwaiter().GetResult()
            }
            $statusCode = [int]$resp.StatusCode
            $resp.Dispose()
        }
        catch {
            $err = $_.Exception.Message
            $statusCode = -1
        }
        $sw.Stop()

        $results.Add([psobject]@{
                service  = $svcKey
                scenario = $scenario.name
                status   = $statusCode
                ms       = $sw.Elapsed.TotalMilliseconds
                error    = $err
            })
    }
    $client.Dispose()
    return $results
}

# Runspace Pool 생성
$pool = [RunspaceFactory]::CreateRunspacePool(1, $Concurrency)
$pool.Open()

$jobs = @()
for ($i = 0; $i -lt $Concurrency; $i++) {
    $ps = [PowerShell]::Create()
    $ps.RunspacePool = $pool
    $ps.AddScript($scriptBlock).AddArgument($services).AddArgument($weightTable).AddArgument($Duration).AddArgument($seedIds) | Out-Null
    $handle = $ps.BeginInvoke()
    $jobs += @{ ps = $ps; handle = $handle }
}

# 진행 표시
$startTime = [DateTime]::UtcNow
$endTime = $startTime.AddSeconds($Duration)
while ([DateTime]::UtcNow -lt $endTime) {
    $elapsed = ([DateTime]::UtcNow - $startTime).TotalSeconds
    $pct = [math]::Min(100, [int]($elapsed / $Duration * 100))
    $bar = "#" * ($pct / 2) + "-" * (50 - $pct / 2)
    Write-Host -NoNewline "`r  [$bar] $pct% ($([int]$elapsed)s / ${Duration}s)  "
    Start-Sleep -Milliseconds 500
}
Write-Host "`r  [##################################################] 100% (${Duration}s / ${Duration}s)  "
Write-Host ""

# 결과 수집
Write-Host "--- Collecting results ---" -ForegroundColor Yellow
$allResults = [System.Collections.Generic.List[psobject]]::new()
foreach ($j in $jobs) {
    $data = $j.ps.EndInvoke($j.handle)
    foreach ($batch in $data) {
        if ($batch -is [System.Collections.IEnumerable]) {
            foreach ($r in $batch) { $allResults.Add($r) }
        }
        else {
            $allResults.Add($batch)
        }
    }
    $j.ps.Dispose()
}
$pool.Close()
$pool.Dispose()

# ── 결과 분석 ──
$total = $allResults.Count
if ($total -eq 0) {
    Write-Host "  No requests completed!" -ForegroundColor Red
    exit 1
}

$latencies = $allResults | ForEach-Object { $_.ms } | Sort-Object
$successes = ($allResults | Where-Object { $_.status -ge 200 -and $_.status -lt 400 }).Count
$errors = $total - $successes

$p50 = $latencies[[math]::Floor($total * 0.50)]
$p90 = $latencies[[math]::Floor($total * 0.90)]
$p95 = $latencies[[math]::Floor($total * 0.95)]
$p99 = $latencies[[math]::Min($total - 1, [math]::Floor($total * 0.99))]
$avg = ($latencies | Measure-Object -Average).Average
$maxMs = ($latencies | Measure-Object -Maximum).Maximum

Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  Results Summary" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Total Requests  : $total"
Write-Host "  Throughput      : $([math]::Round($total / $Duration, 1)) req/s"
Write-Host "  Success         : $successes ($([math]::Round($successes / $total * 100, 1))%)" -ForegroundColor Green
if ($errors -gt 0) {
    Write-Host "  Errors          : $errors ($([math]::Round($errors / $total * 100, 1))%)" -ForegroundColor Red
}
else {
    Write-Host "  Errors          : 0" -ForegroundColor Green
}
Write-Host ""
Write-Host "  Latency (ms)" -ForegroundColor Yellow
Write-Host "    Avg           : $([math]::Round($avg, 1))"
Write-Host "    p50           : $([math]::Round($p50, 1))"
Write-Host "    p90           : $([math]::Round($p90, 1))"
Write-Host "    p95           : $([math]::Round($p95, 1))"
Write-Host "    p99           : $([math]::Round($p99, 1))"
Write-Host "    Max           : $([math]::Round($maxMs, 1))"

# ── 서비스별 통계 ──
Write-Host ""
Write-Host "  Per Service" -ForegroundColor Yellow
foreach ($svc in ($services.Keys | Sort-Object)) {
    $svcData = $allResults | Where-Object { $_.service -eq $svc }
    $cnt = $svcData.Count
    if ($cnt -eq 0) { continue }
    $svcOk = ($svcData | Where-Object { $_.status -ge 200 -and $_.status -lt 400 }).Count
    $svcErr = $cnt - $svcOk
    $svcAvg = ($svcData | ForEach-Object { $_.ms } | Measure-Object -Average).Average
    $color = if ($svcErr -eq 0) { "Green" } else { "Yellow" }
    Write-Host "    $svc : $cnt reqs, $([math]::Round($cnt / $Duration, 1)) rps, avg $([math]::Round($svcAvg, 1))ms, err $svcErr" -ForegroundColor $color
}

# ── 시나리오별 통계 ──
Write-Host ""
Write-Host "  Per Scenario" -ForegroundColor Yellow
$scenarioNames = $allResults | ForEach-Object { $_.scenario } | Select-Object -Unique | Sort-Object
foreach ($sn in $scenarioNames) {
    $snData = $allResults | Where-Object { $_.scenario -eq $sn }
    $cnt = $snData.Count
    if ($cnt -eq 0) { continue }
    $snOk = ($snData | Where-Object { $_.status -ge 200 -and $_.status -lt 400 }).Count
    $snErr = $cnt - $snOk
    $snAvg = ($snData | ForEach-Object { $_.ms } | Measure-Object -Average).Average
    $color = if ($snErr -eq 0) { "Green" } else { "Yellow" }
    Write-Host "    $($sn.PadRight(16)) : $cnt reqs, avg $([math]::Round($snAvg, 1))ms, err $snErr" -ForegroundColor $color
}

# ── HTTP 상태 코드 분포 ──
Write-Host ""
Write-Host "  Status Code Distribution" -ForegroundColor Yellow
$allResults | Group-Object { $_.status } | Sort-Object Name | ForEach-Object {
    $code = $_.Name
    $count = $_.Count
    $pct = [math]::Round($count / $total * 100, 1)
    $color = if ($code -ge 200 -and $code -lt 400) { "Green" } elseif ($code -ge 400 -and $code -lt 500) { "Yellow" } else { "Red" }
    Write-Host "    HTTP $code : $count ($pct%)" -ForegroundColor $color
}

# ── 에러 상세 (있으면) ──
$errItems = $allResults | Where-Object { $_.status -lt 200 -or $_.status -ge 400 }
if ($errItems.Count -gt 0 -and $errItems.Count -le 10) {
    Write-Host ""
    Write-Host "  Error Details (first 10)" -ForegroundColor Red
    $errItems | Select-Object -First 10 | ForEach-Object {
        Write-Host "    [$($_.service)] $($_.scenario) -> HTTP $($_.status) ($([math]::Round($_.ms, 0))ms)" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host "  Done — check Grafana at http://localhost:3000" -ForegroundColor Cyan
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""
