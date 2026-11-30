# Non-entry. Invoked by etctl.ps1 next-id. May reset a settled commit plan. No SVN.
# Occupancy = outcomes ∪ live ∪ candidate stems ∪ commit_plan task_id ∪ held source_task (skip none).
$ErrorActionPreference = 'Stop'
$RuntimeRoot = $PSScriptRoot
$WorkspaceRoot = Split-Path -Parent $RuntimeRoot
. (Join-Path $RuntimeRoot 'check-helpers.ps1')

function Add-Occupied([hashtable]$Set, [string]$Id) {
    if (-not $Id -or $Id -eq 'none') { return }
    if ($Id -match '^t\d+$') { $Set[$Id] = 1 }
}

$occupied = @{}

$outcomesPath = Join-Path $WorkspaceRoot 'standards/records/task_outcomes.jsonl'
if (Test-Path -LiteralPath $outcomesPath) {
    foreach ($line in (Get-Content -LiteralPath $outcomesPath -Encoding UTF8)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try {
            $o = $line | ConvertFrom-Json
            Add-Occupied $occupied ([string]$o.task_id)
        } catch { }
    }
}

$cursorPath = Join-Path $WorkspaceRoot 'project_cursor.md'
if (Test-Path -LiteralPath $cursorPath) {
    $cursor = Get-FieldMap ([System.IO.File]::ReadAllText($cursorPath))
    Add-Occupied $occupied ([string]$cursor['task_id'])
}

$scopePath = Join-Path $WorkspaceRoot 'contracts/current_scope.json'
if (Test-Path -LiteralPath $scopePath) {
    try {
        $scope = Get-Content -LiteralPath $scopePath -Raw -Encoding UTF8 | ConvertFrom-Json
        Add-Occupied $occupied ([string]$scope.task_id)
    } catch { }
}

$contractPath = Join-Path $WorkspaceRoot 'contracts/current.md'
if (Test-Path -LiteralPath $contractPath) {
    $cf = Get-FieldMap ([System.IO.File]::ReadAllText($contractPath))
    Add-Occupied $occupied ([string]$cf['task_id'])
}

$candDir = Join-Path $WorkspaceRoot 'contracts/candidates'
if (Test-Path -LiteralPath $candDir) {
    Get-ChildItem -LiteralPath $candDir -Filter '*.json' -File | ForEach-Object {
        $stem = [System.IO.Path]::GetFileNameWithoutExtension($_.Name)
        Add-Occupied $occupied $stem
        try {
            $c = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
            Add-Occupied $occupied ([string]$c.task_id)
        } catch { }
    }
}

$planPath = Join-Path $WorkspaceRoot 'contracts/commit_plan.json'
if (Test-Path -LiteralPath $planPath) {
    try {
        $plan = Get-Content -LiteralPath $planPath -Raw -Encoding UTF8 | ConvertFrom-Json
        Add-Occupied $occupied ([string]$plan.task_id)
    } catch { }
}
$heldPath = Join-Path $WorkspaceRoot 'contracts/held_commit_plan.json'
if (Test-Path -LiteralPath $heldPath) {
    try {
        $held = Get-Content -LiteralPath $heldPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $mods = @()
        if ($held.PSObject.Properties.Name -contains 'modules' -and $null -ne $held.modules) { $mods = @($held.modules) }
        foreach ($m in $mods) { if ($m) { Add-Occupied $occupied ([string]$m.source_task) } }
    } catch { }
}

function Reset-SettledPlan([string]$Path) {
    $enc = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, "{`n  `"task_id`": `"none`",`n  `"summary`": `"`",`n  `"units`": []`n}`n", $enc)
}
$liveId = 'none'
if (Test-Path -LiteralPath $scopePath) {
    try {
        $liveScope = Get-Content -LiteralPath $scopePath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ([string]$liveScope.phase -ne 'idle' -and [string]$liveScope.task_id) { $liveId = [string]$liveScope.task_id }
    } catch { }
}
$planTid = ''
$pending = New-Object System.Collections.Generic.List[string]
if (Test-Path -LiteralPath $planPath) {
    $plan = Get-Content -LiteralPath $planPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $planTid = [string]$plan.task_id
    $units = @()
    if ($plan.PSObject.Properties.Name -contains 'units' -and $null -ne $plan.units) { $units = @($plan.units) }
    foreach ($u in $units) {
        if ([string]$u.status -ne 'committed') {
            $uid = [string]$u.id
            if (-not $uid) { $uid = '?' }
            $pending.Add($uid)
        }
    }
}
$foreign = $planTid -and $planTid -ne 'none' -and $planTid -ne $liveId
if ($pending.Count -gt 0 -and ($liveId -eq 'none' -or $foreign)) {
    [ordered]@{ ok = $false; error = ('active commit plan pending: ' + ($pending -join ', ') + '; etctl hold-plan to defer, or commit first') } | ConvertTo-Json -Compress:$false
    exit 1
}
if ($pending.Count -eq 0 -and $foreign) { Reset-SettledPlan $planPath }

$max = 0
foreach ($id in @($occupied.Keys)) {
    if ($id -match '^t(\d+)$') {
        $n = [int]$Matches[1]
        if ($n -gt $max) { $max = $n }
    }
}
$next = $max + 1
$tid = 't' + $next.ToString('000')
[ordered]@{ ok = $true; task_id = $tid; max_occupied = $max } | ConvertTo-Json -Compress:$false
exit 0