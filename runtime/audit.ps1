# Non-entry. etctl audit-begin/end/status. Begin writes task_id and scope_revision.
# 单号在开审时定死。模型改了单号就拒绝，避免报告挂到别的任务上。
param(
    [ValidateSet('begin', 'reopen', 'rework', 'end', 'cancel', 'status', 'check')]
    [string]$AuditAction
)
$ErrorActionPreference = 'Stop'

function Write-AuditError([string]$Msg) {
    [ordered]@{ ok = $false; error = $Msg } | ConvertTo-Json -Compress:$false
    exit 1
}

function Get-AuditWorkspace {
    return (Split-Path -Parent $PSScriptRoot)
}

function Read-AuditUtf8([string]$Path) { return [System.IO.File]::ReadAllText($Path) }

function Write-AuditUtf8([string]$Path, [string]$Text) {
    $enc = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($Path, $Text, $enc)
}

function Get-AuditFieldMap([string]$Text) {
    $map = @{}
    $bt = [char]96
    $colon = [char]0xFF1A
    foreach ($line in ($Text -split "`r?`n")) {
        $prefix = '- ' + $bt
        if (-not $line.StartsWith($prefix)) { continue }
        $rest = $line.Substring($prefix.Length)
        $end = $rest.IndexOf($bt)
        if ($end -lt 1) { continue }
        $name = $rest.Substring(0, $end)
        $mark = $bt + $colon + $bt
        $at = $rest.IndexOf($mark)
        if ($at -lt 0) { continue }
        $value = $rest.Substring($at + $mark.Length)
        if ($value.EndsWith($bt)) { $value = $value.Substring(0, $value.Length - 1) }
        $map[$name] = $value
    }
    return $map
}

function Get-AuditScope([string]$Root) {
    $path = Join-Path $Root 'contracts\current_scope.json'
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    return (Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Get-LiveTaskId([string]$Root) {
    $path = Join-Path $Root 'contracts\current.md'
    if (-not (Test-Path -LiteralPath $path)) { return '' }
    $map = Get-AuditFieldMap (Read-AuditUtf8 $path)
    return [string]$map['task_id']
}

function Get-AuditPath([string]$Root, [string]$TaskId) {
    return (Join-Path $Root ('contracts\audit\' + $TaskId + '.json'))
}

. (Join-Path $PSScriptRoot 'audit-report.ps1')

function Get-RunningAudits([string]$Root) {
    $dir = Join-Path $Root 'contracts\audit'
    $found = @()
    if (-not (Test-Path -LiteralPath $dir)) { return $found }
    Get-ChildItem -LiteralPath $dir -Filter '*.json' -File | ForEach-Object {
        try {
            $obj = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
            if ([string]$obj.status -eq 'running') { $found += $_.FullName }
        } catch { }
    }
    return ,$found
}

function Close-AuditFile([string]$Path) {
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($Path)
    $obj = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    $errors = Test-AuditReport $obj $stem -Closing
    if ($errors -and $errors.Count -gt 0) { Write-AuditError ([string]::Join('; ', $errors.ToArray())) }
    $text = Read-AuditUtf8 $Path
    $next = ([regex]'"status"\s*:\s*"running"').Replace($text, '"status": "ready"', 1)
    if ($next -eq $text) { Write-AuditError 'status was not running' }
    Write-AuditUtf8 $Path $next
    [ordered]@{ ok = $true; task_id = $stem; status = 'ready' } | ConvertTo-Json -Compress:$false
}

function Get-AuditLive {
    $root = Get-AuditWorkspace
    $scope = Get-AuditScope $root
    $live = Get-LiveTaskId $root
    if (-not $scope -or -not $live -or $live -eq 'none') { Write-AuditError 'no live card' }
    if ([string]$scope.task_id -ne $live) { Write-AuditError 'scope task_id mismatch contract' }
    if (@('implement', 'awaiting_verify') -notcontains [string]$scope.phase) { Write-AuditError ('cannot audit phase ' + [string]$scope.phase) }
    return [pscustomobject]@{ root = $root; scope = $scope; live = $live; path = (Get-AuditPath $root $live) }
}

function Remove-AuditPair([string]$JsonPath) {
    if (Test-Path -LiteralPath $JsonPath) { Remove-Item -LiteralPath $JsonPath -Force }
    $diff = [System.IO.Path]::ChangeExtension($JsonPath, '.diff')
    if (Test-Path -LiteralPath $diff) { Remove-Item -LiteralPath $diff -Force }
}

function Get-AuditLockStatus([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return 'missing' }
    try { $status = [string](Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json).status } catch { return 'running' }
    if ($status -eq 'running' -or $status -eq 'ready') { return $status }
    return 'other'
}

function Invoke-AuditCancel {
    $ctx = Get-AuditLive
    $status = Get-AuditLockStatus $ctx.path
    if ($status -eq 'missing') { Write-AuditError 'no audit report' }
    if ($status -eq 'ready') { Write-AuditError 'audit is ready' }
    if ($status -ne 'running') { Write-AuditError 'audit is not running' }
    # 校验失败或 JSON 坏了时 status 仍把源码写入卡住。取消只丢掉这份没通过的报告。
    Remove-AuditPair $ctx.path
    [ordered]@{ ok = $true; task_id = $ctx.live; removed = $true } | ConvertTo-Json -Compress:$false
}

function Invoke-AuditBegin {
    $ctx = Get-AuditLive
    if (Test-Path -LiteralPath $ctx.path) { Write-AuditError 'audit report already exists; use audit-reopen' }
    Write-OpenAudit $ctx 0
}

function Invoke-AuditReopen {
    $ctx = Get-AuditLive
    if (-not (Test-Path -LiteralPath $ctx.path)) { Write-AuditError 'no audit report' }
    $obj = Get-Content -LiteralPath $ctx.path -Raw -Encoding UTF8 | ConvertFrom-Json
    if ([string]$obj.task_id -ne $ctx.live) { Write-AuditError 'task_id must match file name' }
    if ([string]$obj.status -ne 'ready') { Write-AuditError 'audit is running' }
    $round = 0
    if ([string]$obj.audit_round -match '^\d+$') { $round = [int]$obj.audit_round }
    # 再审看的是返工后的代码。旧事实留着会和这一轮的 diff 对不上。
    Write-OpenAudit $ctx $round
}

function Update-AuditRoundText([string]$Text) {
    $m = [regex]::Match($Text, '"audit_round"\s*:\s*(\d+)')
    if (-not $m.Success) { return $null }
    $n = [int]$m.Groups[1].Value
    if ($n -ge 2) { return 'MAX' }
    return ([regex]'"audit_round"\s*:\s*\d+').Replace($Text, ('"audit_round": ' + ($n + 1)), 1)
}

function Invoke-AuditRework {
    $ctx = Get-AuditLive
    if (-not (Test-Path -LiteralPath $ctx.path)) { Write-AuditError 'no audit report' }
    $text = Read-AuditUtf8 $ctx.path
    $obj = $text | ConvertFrom-Json
    if ([string]$obj.status -ne 'ready') { Write-AuditError 'audit is running' }
    $next = Update-AuditRoundText $text
    if (-not $next) { Write-AuditError 'audit_round missing' }
    if ($next -eq 'MAX') { Write-AuditError 'audit_round max 2' }
    Write-AuditUtf8 $ctx.path $next
    $round = [int]([regex]::Match($next, '"audit_round"\s*:\s*(\d+)').Groups[1].Value)
    [ordered]@{ ok = $true; task_id = $ctx.live; audit_round = $round; status = 'ready' } | ConvertTo-Json -Compress:$false
}

function Invoke-AuditEnd {
    $root = Get-AuditWorkspace
    $live = Get-LiveTaskId $root
    $path = ''
    if ($live -and $live -ne 'none') {
        $candidate = Get-AuditPath $root $live
        if (Test-Path -LiteralPath $candidate) {
            $liveObj = Get-Content -LiteralPath $candidate -Raw -Encoding UTF8 | ConvertFrom-Json
            if ([string]$liveObj.status -eq 'running') { $path = $candidate }
        }
    }
    if (-not $path) {
        $running = @(Get-RunningAudits $root)
        if ($running.Count -eq 1) { $path = $running[0] }
        elseif ($running.Count -eq 0) { Write-AuditError 'no running audit' }
        else { Write-AuditError 'more than one running audit' }
    }
    Close-AuditFile $path
}

function Invoke-AuditStatus {
    $root = Get-AuditWorkspace
    $live = Get-LiveTaskId $root
    $scope = Get-AuditScope $root
    $path = ''
    if ($live -and $live -ne 'none') {
        $candidate = Get-AuditPath $root $live
        if (Test-Path -LiteralPath $candidate) { $path = $candidate }
    }
    if (-not $path) {
        $dir = Join-Path $root 'contracts\audit'
        if (Test-Path -LiteralPath $dir) {
            $files = @(Get-ChildItem -LiteralPath $dir -Filter '*.json' -File)
            if ($files.Count -eq 1) { $path = $files[0].FullName }
        }
    }
    if (-not $path) { Write-AuditError 'no audit report' }
    $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($path)
    $liveRev = $null
    if ($scope -and [string]$scope.task_id -eq $stem) { $liveRev = [int]$scope.scope_revision }
    $revMatch = $false
    if ($null -ne $liveRev) { $revMatch = ([int]$obj.scope_revision -eq $liveRev) }
    $diffMatch = 'unknown'
    $skippedOut = @()
    if ([string]$obj.diff_hash -and $scope -and [string]$scope.task_id -eq $stem) {
        $workspace = ''
        $tid = [string]$scope.target_id
        $targetPath = Join-Path $root ('targets\' + $tid + '.json')
        if ($tid -and (Test-Path -LiteralPath $targetPath)) {
            $target = Get-Content -LiteralPath $targetPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $workspace = [string]$target.workspace_path
        }
        $writes = @()
        if ($scope.PSObject.Properties.Name -contains 'write_paths' -and $null -ne $scope.write_paths) { $writes = @($scope.write_paths) }
        $snap = Get-AuditSnapshot $workspace $writes
        if ($snap.skipped -and $snap.skipped.Count -gt 0) { $skippedOut = $snap.skipped.ToArray() }
        $now = [string]$snap.hash
        if ($now -and $now -eq [string]$obj.diff_hash) { $diffMatch = 'true' }
        elseif ($now) { $diffMatch = 'false' }
    }
    $fn = 0
    $on = 0
    if ($null -ne $obj.findings) { $fn = @($obj.findings).Count }
    if ($null -ne $obj.old_logic) { $on = @($obj.old_logic).Count }
    $heldOut = @()
    $flatHeld = Get-FlatStrings $obj.held_overlap
    if ($flatHeld.Count -gt 0) { $heldOut = $flatHeld.ToArray() }
    [ordered]@{
        ok = $true; task_id = $stem; status = [string]$obj.status; result = [string]$obj.result
        scope_revision = [int]$obj.scope_revision; live_scope_revision = $liveRev; revision_match = $revMatch
        diff_match = $diffMatch; held_overlap = $(if ($heldOut.Count) { $heldOut } else { @() }); skipped = $(if ($skippedOut.Count) { $skippedOut } else { @() })
        audit_round = [int]$obj.audit_round; items = ($fn + $on)
    } | ConvertTo-Json -Compress:$false
}

if ($MyInvocation.InvocationName -eq '.') { return }
switch ($AuditAction) {
    'begin' { Invoke-AuditBegin; exit 0 }
    'reopen' { Invoke-AuditReopen; exit 0 }
    'rework' { Invoke-AuditRework; exit 0 }
    'end' { Invoke-AuditEnd; exit 0 }
    'cancel' { Invoke-AuditCancel; exit 0 }
    'status' { Invoke-AuditStatus; exit 0 }
    'check' { exit 0 }
    default { Write-AuditError 'audit action required' }
}
