# Non-entry. Invoked by etctl.ps1 promote. Live card must be idle. Gates on active commit_plan only; held_commit_plan does not block. No SVN.
param([string]$TaskId, [string]$ParkedBy)
$ErrorActionPreference = 'Stop'
$RuntimeRoot = $PSScriptRoot
$WorkspaceRoot = Split-Path -Parent $RuntimeRoot
. (Join-Path $RuntimeRoot 'check-helpers.ps1')
. (Join-Path $RuntimeRoot 'candidate-index.ps1')

function Write-PromoteError([string]$Msg) {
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
        if ($lastField -lt 0) { Write-PromoteError ('cannot insert field ' + $Name) }
        $lines.Insert($lastField + 1, $newLine)
    }
    return ($lines -join $nl)
}

if ($ParkedBy -and ([string]::IsNullOrWhiteSpace($TaskId) -or $TaskId -eq 'none')) {
    # 收口已把 resume_task_id 从活卡抹掉。活动槽清空后只认 parked_by，避免另开窗口手提。
    $hits = New-Object System.Collections.Generic.List[string]
    $dir = Join-Path $WorkspaceRoot 'contracts\candidates'
    if (Test-Path -LiteralPath $dir) {
        Get-ChildItem -LiteralPath $dir -Filter '*.json' -File | ForEach-Object {
            try {
                $obj = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
                $by = ''
                if ($obj.PSObject.Properties.Name -contains 'parked_by') { $by = [string]$obj.parked_by }
                $parked = ($obj.PSObject.Properties.Name -contains 'parked') -and [bool]$obj.parked
                if ($parked -and $by -eq $ParkedBy) { $hits.Add([string]$obj.task_id) }
            } catch { }
        }
    }
    if ($hits.Count -eq 0) {
        [ordered]@{ ok = $true; promoted = $false } | ConvertTo-Json -Compress:$false
        exit 0
    }
    if ($hits.Count -gt 1) { Write-PromoteError 'more than one parked card' }
    $TaskId = $hits[0]
}
function Remove-HeldOwned([object]$Cand) {
    # 被插的卡提回来，它的 write_paths 不再算别人的暂留。目录项不拆。
    $writes = @()
    if ($Cand.PSObject.Properties.Name -contains 'write_paths' -and $null -ne $Cand.write_paths) { $writes = @($Cand.write_paths) }
    if ($writes.Count -eq 0) { return }
    $tid = 'trunk'; if ($Cand.target_id) { $tid = [string]$Cand.target_id }
    $tp = Join-Path $WorkspaceRoot ('targets/' + $tid + '.json')
    if (-not (Test-Path -LiteralPath $tp)) { return }
    $ws = [string](Get-Content -LiteralPath $tp -Raw -Encoding UTF8 | ConvertFrom-Json).workspace_path
    if (-not $ws) { return }
    $env:ET81_HELD_WS = $ws
    $env:ET81_HELD_PATHS = (($writes | ForEach-Object { [string]$_ }) -join '|')
    try {
        & py -3 -c "import os,sys; sys.path.insert(0, sys.argv[1]); import held_paths; held_paths.strike({'workspace_path': os.environ.get('ET81_HELD_WS',''), 'paths': [p for p in os.environ.get('ET81_HELD_PATHS','').split('|') if p]})" $RuntimeRoot
        if ($LASTEXITCODE -ne 0) { Write-PromoteError 'held strike failed' }
    } finally {
        Remove-Item Env:ET81_HELD_WS -ErrorAction SilentlyContinue
        Remove-Item Env:ET81_HELD_PATHS -ErrorAction SilentlyContinue
    }
}

if ([string]::IsNullOrWhiteSpace($TaskId) -or $TaskId -eq 'none') { Write-PromoteError 'task_id required' }
$candPath = Join-Path $WorkspaceRoot ('contracts/candidates/' + $TaskId + '.json')
if (-not (Test-Path -LiteralPath $candPath)) { Write-PromoteError ('missing candidates/' + $TaskId + '.json') }

$contract = Get-FieldMap (Read-Utf8 (Join-Path $WorkspaceRoot 'contracts/current.md'))
$scope = Get-Content -LiteralPath (Join-Path $WorkspaceRoot 'contracts/current_scope.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if ([string]$contract['contract_status'] -ne 'idle' -or [string]$scope.phase -ne 'idle') {
    Write-PromoteError 'live card not idle; harvest first'
}

$cand = Get-Content -LiteralPath $candPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ([string]$cand.task_id -ne $TaskId) { Write-PromoteError 'candidate task_id mismatch file' }
$phase = [string]$cand.phase
$isParked = ($cand.PSObject.Properties.Name -contains 'parked' -and [bool]$cand.parked)
$okPhase = @('discovery', 'awaiting_scope')
if ($isParked) { $okPhase = @('discovery', 'awaiting_scope', 'implement', 'awaiting_verify') }
if ($okPhase -notcontains $phase) { Write-PromoteError ('candidate phase cannot promote: ' + $phase) }
$goal = [string]$cand.goal
if (-not $goal) { Write-PromoteError 'candidate goal required' }

$stamp = Get-Stamp
$planPath = Join-Path $WorkspaceRoot 'contracts/commit_plan.json'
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
    if ($pending.Count -gt 0) { Write-PromoteError ('active commit plan pending: ' + ($pending -join ', ') + '; etctl hold-plan to defer, or commit first') }
    if (-not ([string]$plan.task_id -eq 'none' -and $units.Count -eq 0)) {
        Write-Utf8 $planPath "{`n  `"task_id`": `"none`",`n  `"summary`": `"`",`n  `"units`": []`n}`n"
    }
}
Remove-HeldOwned $cand
$scopeOut = [ordered]@{}
foreach ($p in $cand.PSObject.Properties) {
    if (@('goal', 'parked', 'parked_by', 'parent_task_id') -contains $p.Name) { continue }
    $scopeOut[$p.Name] = $p.Value
}
$scopeJson = $scopeOut | ConvertTo-Json -Compress:$false -Depth 8
$scopeJson = [regex]::Replace($scopeJson, '\\u([0-9a-fA-F]{4})', { param($m) [char][int]('0x' + $m.Groups[1].Value) })
Write-Utf8 (Join-Path $WorkspaceRoot 'contracts/current_scope.json') ($scopeJson.TrimEnd() + "`n")

$cStatus = 'discovery'
if (@('implement', 'awaiting_verify') -contains $phase) { $cStatus = 'active' }
$contractText = Read-Utf8 (Join-Path $WorkspaceRoot 'contracts/current.md')
$contractText = Set-MdField $contractText 'task_id' $TaskId
$contractText = Set-MdField $contractText 'contract_status' $cStatus
$contractText = Set-MdField $contractText 'goal' $goal
if ($cStatus -eq 'active') {
    $promotedProfile = 'none'
    if ($cand.profile_id) { $promotedProfile = [string]$cand.profile_id }
    if (-not $promotedProfile -or $promotedProfile -eq 'none') { Write-PromoteError 'parked implement needs profile_id' }
    $accept = ''
    if ($cand.PSObject.Properties.Name -contains 'validation' -and $null -ne $cand.validation) {
        $accept = (@($cand.validation) -join '; ')
    }
    if (-not $accept) { $accept = $goal }
    $contractText = Set-MdField $contractText 'profile_ref' ('profiles/' + $promotedProfile + '.json')
    $contractText = Set-MdField $contractText 'source_root_mode' 'normal'
    $contractText = Set-MdField $contractText 'acceptance' $accept
}
$contractText = Set-HeaderTime $contractText $stamp
Write-Utf8 (Join-Path $WorkspaceRoot 'contracts/current.md') $contractText

$cursorStatus = 'in_progress'
if (@('awaiting_scope', 'awaiting_verify') -contains $phase) { $cursorStatus = 'awaiting_approval' }
$profileId = 'none'
if ($cand.profile_id) { $profileId = [string]$cand.profile_id }
$cursorText = Read-Utf8 (Join-Path $WorkspaceRoot 'project_cursor.md')
$cursorText = Set-MdField $cursorText 'task_id' $TaskId
$cursorText = Set-MdField $cursorText 'task_status' $cursorStatus
$cursorText = Set-MdField $cursorText 'active_profile' $profileId
$cursorText = Set-MdField $cursorText 'contract_ref' 'contracts/current.md'
$cursorText = Set-MdField $cursorText 'blocked' 'false'
$tid = 'trunk'
if ($cand.target_id) { $tid = [string]$cand.target_id }
$targetPath = Join-Path $WorkspaceRoot ('targets/' + $tid + '.json')
if (Test-Path -LiteralPath $targetPath) {
    $tgt = Get-Content -LiteralPath $targetPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([string]$tgt.workspace_path) { $cursorText = Set-MdField $cursorText 'source_root' ([string]$tgt.workspace_path) }
}
$cursorText = Set-HeaderTime $cursorText $stamp
Write-Utf8 (Join-Path $WorkspaceRoot 'project_cursor.md') $cursorText

Remove-Item -LiteralPath $candPath
Update-CandidateIndex $WorkspaceRoot $stamp
[ordered]@{ ok = $true; task_id = $TaskId; phase = $phase } | ConvertTo-Json -Compress:$false
exit 0
