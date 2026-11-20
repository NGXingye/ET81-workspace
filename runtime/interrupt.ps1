# Non-entry. Invoked by etctl.ps1 interrupt. Parks the live card and raises the new one. No SVN.
param([Parameter(Mandatory = $true)][string]$TaskId)
$ErrorActionPreference = 'Stop'
$RuntimeRoot = $PSScriptRoot
$WorkspaceRoot = Split-Path -Parent $RuntimeRoot
. (Join-Path $RuntimeRoot 'check-helpers.ps1')
. (Join-Path $RuntimeRoot 'candidate-index.ps1')

function Write-InterruptError([string]$Msg) {
    [ordered]@{ ok = $false; error = $Msg } | ConvertTo-Json -Compress:$false
    exit 1
}
function Read-Utf8([string]$Path) { return [System.IO.File]::ReadAllText($Path) }
function Write-Utf8([string]$Path, [string]$Text) {
    $enc = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Text, $enc)
}
function Get-Stamp {
    $tz = [TimeZoneInfo]::FindSystemTimeZoneById('China Standard Time')
    $t = [TimeZoneInfo]::ConvertTimeFromUtc([datetime]::UtcNow, $tz)
    return ($t.ToString('yyyy-MM-dd HH:mm') + ' UTC+8')
}
function Set-HeaderTime([string]$Text, [string]$Stamp) {
    $hdr = $script:HdrTime
    $nl = "`n"
    if ($Text.Contains("`r`n")) { $nl = "`r`n" }
    $lines = [System.Collections.Generic.List[string]]::new()
    [void]$lines.AddRange([string[]]($Text -split "`r?`n", -1))
    if ($lines.Count -gt 0 -and $lines[0] -match [regex]::Escape($hdr)) { $lines[0] = '> ' + $hdr + $Stamp }
    return ($lines -join $nl)
}
function Set-MdField([string]$Text, [string]$Name, [string]$Value) {
    $bt = $script:HelperBt
    $colon = $script:HelperColon
    $prefix = '- ' + $bt + $Name + $bt + $colon
    $newLine = $prefix + $bt + $Value + $bt
    $nl = "`n"
    if ($Text.Contains("`r`n")) { $nl = "`r`n" }
    $lines = [System.Collections.Generic.List[string]]::new()
    [void]$lines.AddRange([string[]]($Text -split "`r?`n", -1))
    $found = $false
    $lastField = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i].StartsWith('- ' + $bt)) { $lastField = $i }
        if ($lines[$i].StartsWith($prefix)) { $lines[$i] = $newLine; $found = $true }
    }
    if (-not $found) {
        if ($lastField -lt 0) { Write-InterruptError ('cannot insert field ' + $Name) }
        $lines.Insert($lastField + 1, $newLine)
    }
    return ($lines -join $nl)
}
function Convert-ScopeJson($Ordered) {
    $json = $Ordered | ConvertTo-Json -Compress:$false -Depth 8
    $json = [regex]::Replace($json, '\\u([0-9a-fA-F]{4})', { param($m) [char][int]('0x' + $m.Groups[1].Value) })
    return ($json.TrimEnd() + "`n")
}
function Convert-FromObj($Obj, [string[]]$Skip) {
    $o = [ordered]@{}
    foreach ($p in $Obj.PSObject.Properties) {
        if ($Skip -contains $p.Name) { continue }
        $o[$p.Name] = $p.Value
    }
    return $o
}
function Remove-MdField([string]$Text, [string]$Name) {
    $prefix = '- ' + $script:HelperBt + $Name + $script:HelperBt + $script:HelperColon
    $nl = "`n"
    if ($Text.Contains("`r`n")) { $nl = "`r`n" }
    $kept = [System.Collections.Generic.List[string]]::new()
    foreach ($line in ($Text -split "`r?`n", -1)) {
        if ($line.StartsWith($prefix)) { continue }
        [void]$kept.Add($line)
    }
    return ($kept -join $nl)
}

if ([string]::IsNullOrWhiteSpace($TaskId) -or $TaskId -eq 'none') { Write-InterruptError 'task_id required' }
$candPath = Join-Path $WorkspaceRoot ('contracts/candidates/' + $TaskId + '.json')
if (-not (Test-Path -LiteralPath $candPath)) { Write-InterruptError ('missing candidates/' + $TaskId + '.json') }

$contractPath = Join-Path $WorkspaceRoot 'contracts/current.md'
$scopePath = Join-Path $WorkspaceRoot 'contracts/current_scope.json'
$cursorPath = Join-Path $WorkspaceRoot 'project_cursor.md'
$contract = Get-FieldMap (Read-Utf8 $contractPath)
$scope = Get-Content -LiteralPath $scopePath -Raw -Encoding UTF8 | ConvertFrom-Json
$liveId = [string]$contract['task_id']
$livePhase = [string]$scope.phase
if ($liveId -eq 'none' -or [string]$contract['contract_status'] -eq 'idle' -or $livePhase -eq 'idle') {
    Write-InterruptError 'no live card to interrupt'
}
if (@('discovery', 'awaiting_scope', 'implement', 'awaiting_verify') -notcontains $livePhase) {
    Write-InterruptError ('cannot interrupt phase ' + $livePhase)
}
$auditPath = Join-Path $WorkspaceRoot ('contracts\audit\' + $liveId + '.json')
$auditStatus = 'missing'
if (Test-Path -LiteralPath $auditPath) {
    try {
        $auditObj = Get-Content -LiteralPath $auditPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $auditStatus = [string]$auditObj.status
    } catch { $auditStatus = 'running' }
}
# 进行中的审计锁着源码。先勾走活卡的话，机检会一直报，直到有人收尾。
if ($auditStatus -eq 'running') { Write-InterruptError 'audit running; end or cancel first' }

$cand = Get-Content -LiteralPath $candPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ([string]$cand.task_id -ne $TaskId) { Write-InterruptError 'candidate task_id mismatch file' }
if (@('discovery', 'awaiting_scope') -notcontains [string]$cand.phase) { Write-InterruptError 'candidate phase cannot interrupt' }
$goal = [string]$cand.goal
if (-not $goal) { Write-InterruptError 'candidate goal required' }

$parkPath = Join-Path $WorkspaceRoot ('contracts/candidates/' + $liveId + '.json')
if (Test-Path -LiteralPath $parkPath) { Write-InterruptError ('park dest exists candidates/' + $liveId + '.json') }
$candDir = Join-Path $WorkspaceRoot 'contracts/candidates'
$others = @(Get-ChildItem -LiteralPath $candDir -Filter '*.json' -File | Where-Object { $_.BaseName -ne $TaskId })
$after = $others.Count + 1
# 平时 3 份。4 和 5 只留给这次勾回，超过 5 才拒绝。
if ($after -gt 5) { Write-InterruptError 'candidates would exceed 5 after park' }

$liveGoal = [string]$contract['goal']
if (-not $liveGoal) { Write-InterruptError 'live goal missing' }

$planPath = Join-Path $WorkspaceRoot 'contracts/commit_plan.json'
$resetPlan = $false
if (Test-Path -LiteralPath $planPath) {
    $plan = Get-Content -LiteralPath $planPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $units = @()
    if ($plan.PSObject.Properties.Name -contains 'units' -and $null -ne $plan.units) { $units = @($plan.units) }
    $pending = @()
    foreach ($u in $units) {
        if ([string]$u.status -ne 'committed') {
            $uid = [string]$u.id
            if (-not $uid) { $uid = '?' }
            $pending += $uid
        }
    }
    # 未交笔不在这里自动暂留，避免还没决定的提交被收进 held。
    if ($pending.Count -gt 0) { Write-InterruptError ('active commit plan pending: ' + ($pending -join ', ') + '; etctl hold-plan to defer, or commit first') }
    $planTid = [string]$plan.task_id
    # 别人的提交计划不自动清掉，新卡不能带着上一单的窗口开工。
    if ($planTid -and $planTid -ne 'none' -and $planTid -ne $liveId) {
        Write-InterruptError ('active commit plan belongs to ' + $planTid + ', not live card ' + $liveId)
    }
    if (-not ($planTid -eq 'none' -and $units.Count -eq 0)) { $resetPlan = $true }
}

$stamp = Get-Stamp
# 返回链留在被勾回的卡上。活卡只指向刚打断的那张，收口才不会一次跳回最早的任务。
$park = Convert-FromObj $scope @('goal', 'parked', 'parked_by', 'parent_task_id')
$park['goal'] = $liveGoal
$park['parked'] = $true
$park['parked_by'] = $TaskId
Write-Utf8 $parkPath (Convert-ScopeJson $park)

$live = Convert-FromObj $cand @('goal', 'parked', 'parked_by', 'implement_round', 'verify_feedback', 'resume_task_id', 'parent_task_id')
$live['resume_task_id'] = $liveId
Write-Utf8 $scopePath (Convert-ScopeJson $live)

$contractText = Read-Utf8 $contractPath
$contractText = Set-MdField $contractText 'task_id' $TaskId
$contractText = Set-MdField $contractText 'contract_status' 'discovery'
$contractText = Set-MdField $contractText 'goal' $goal
# 新卡停在发现，不能留着上一张开工卡的验收和门禁。
foreach ($drop in @('profile_ref', 'source_root_mode', 'acceptance', 'allowed_write', 'workspace_writes', 'out_of_scope', 'unblock')) {
    $contractText = Remove-MdField $contractText $drop
}
$contractText = Set-HeaderTime $contractText $stamp
Write-Utf8 $contractPath $contractText

$cursorStatus = 'in_progress'
if ([string]$cand.phase -eq 'awaiting_scope') { $cursorStatus = 'awaiting_approval' }
$profileId = 'none'
if ($cand.profile_id) { $profileId = [string]$cand.profile_id }
$cursorText = Read-Utf8 $cursorPath
$cursorText = Set-MdField $cursorText 'task_id' $TaskId
$cursorText = Set-MdField $cursorText 'task_status' $cursorStatus
$cursorText = Set-MdField $cursorText 'active_profile' $profileId
$cursorText = Set-MdField $cursorText 'contract_ref' 'contracts/current.md'
$cursorText = Set-MdField $cursorText 'blocked' 'false'
$srcTid = 'trunk'
if ($cand.target_id) { $srcTid = [string]$cand.target_id }
$targetPath = Join-Path $WorkspaceRoot ('targets/' + $srcTid + '.json')
if (Test-Path -LiteralPath $targetPath) {
    $tgt = Get-Content -LiteralPath $targetPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([string]$tgt.workspace_path) { $cursorText = Set-MdField $cursorText 'source_root' ([string]$tgt.workspace_path) }
}
$cursorText = Set-HeaderTime $cursorText $stamp
Write-Utf8 $cursorPath $cursorText

if ($resetPlan) {
    Write-Utf8 $planPath "{`n  `"task_id`": `"none`",`n  `"summary`": `"`",`n  `"units`": []`n}`n"
}

Remove-Item -LiteralPath $candPath
Update-CandidateIndex $WorkspaceRoot $stamp
$out = [ordered]@{ ok = $true; task_id = $TaskId; parked = $liveId; phase = [string]$cand.phase; candidate_count = $after }
if ($after -gt 3) { $out['warning'] = ('candidates above 3: ' + $after) }
$out | ConvertTo-Json -Compress:$false
exit 0
