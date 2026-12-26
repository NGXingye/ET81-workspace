param(
    [Parameter(Position = 0)]
    [ValidateSet('check', 'status', 'packet', 'begin-implement','continue-implement','release-implement','close-implement', 'promote', 'interrupt', 'guard', 'idle', 'diagnose', 'finalize', 'context', 'docs', 'sync-ignores', 'hold-plan', 'restore-plan', 'next-id', 'audit-reference', 'audit-begin', 'audit-reopen', 'audit-rework', 'audit-end', 'audit-cancel', 'audit-status')]
    [string]$Command = 'check',
    [Parameter(Position = 1)]
    [string]$TaskId,
    [string]$Changed,
    [string]$Before,
    [string]$Note,
    [string]$Docs,
    [string]$Symbol,
    [ValidateSet('time','patch','minor','major')][string]$Bump = 'minor',
    [switch]$Strict,
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$RuntimeRoot = $PSScriptRoot
$WorkspaceRoot = Split-Path -Parent $RuntimeRoot

function Get-MdFields([string]$Rel) {
    $path = Join-Path $WorkspaceRoot $Rel
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    . (Join-Path $RuntimeRoot 'check-helpers.ps1')
    return Get-FieldMap (Get-Content -LiteralPath $path -Raw -Encoding UTF8)
}

function Get-JsonFile([string]$Rel) {
    $path = Join-Path $WorkspaceRoot $Rel
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    return (Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Write-PacketError([string]$Msg) {
    [ordered]@{ ok = $false; error = $Msg } | ConvertTo-Json -Compress:$false
    exit 1
}

if ($Command -in 'audit-begin','audit-reopen','idle','interrupt','close-implement','release-implement') {
    $op = if ($Command -eq 'release-implement') {'release'} else {'close'}
    py -3 -X utf8 "$RuntimeRoot/grant.py" $op
    if ($LASTEXITCODE -ne 0 -or $Command -in 'close-implement','release-implement') { exit $LASTEXITCODE }
}
switch ($Command) {
    'audit-reference' {
        $opts = @($TaskId)
        if ($Docs) { $opts += @('--docs', $Docs) }
        if ($Symbol) { $opts += @('--symbol', $Symbol) }
        & py -3 -X utf8 (Join-Path $RuntimeRoot 'audit-reference.py') @opts
        exit $LASTEXITCODE
    }
    { $_ -in @('context','docs') } {
        $opts = @($Command, $TaskId, '--bump', $Bump)
        if ($Before) { $opts += @('--before', $Before) }
        if ($Note) { $opts += @('--note', $Note) }
        if ($DryRun) { $opts += '--dry-run' }
        & py -3 -X utf8 (Join-Path $RuntimeRoot 'knowledge.py') @opts
        exit $LASTEXITCODE
    }
    'check' {
        $check = Join-Path $RuntimeRoot 'check-workspace.ps1'
        if ($Strict) { & $check -Strict } else { & $check }
        exit $LASTEXITCODE
    }
    'status' {
        $cursor = Get-MdFields 'project_cursor.md'
        $contract = Get-MdFields 'contracts/current.md'
        $scope = Get-JsonFile 'contracts/current_scope.json'
        $payload = [ordered]@{
            workspace_root  = $WorkspaceRoot
            task_id         = $(if ($cursor) { $cursor['task_id'] } else { $null })
            task_status     = $(if ($cursor) { $cursor['task_status'] } else { $null })
            contract_status = $(if ($contract) { $contract['contract_status'] } else { $null })
            active_profile  = $(if ($cursor) { $cursor['active_profile'] } else { $null })
            phase           = $(if ($scope) { $scope.phase } else { $null })
            scope_revision  = $(if ($scope) { $scope.scope_revision } else { $null })
            target_id       = $(if ($scope) { $scope.target_id } else { $null })
            intent          = $(if ($scope) { $scope.intent } else { $null })
            size            = $(if ($scope) { $scope.size } else { $null })
            route           = $(if ($scope) { $scope.route } else { $null })
        }
        $cands = @()
        $candDir = Join-Path $WorkspaceRoot 'contracts/candidates'
        if (Test-Path -LiteralPath $candDir) {
            Get-ChildItem -LiteralPath $candDir -Filter '*.json' -File | ForEach-Object {
                $o = Get-JsonFile ('contracts/candidates/' + $_.Name)
                if ($o) {
                    $cands += [ordered]@{
                        task_id = [string]$o.task_id
                        phase   = [string]$o.phase
                        goal    = $(if ($o.goal) { [string]$o.goal } else { '' })
                    }
                }
            }
        }
        $payload['candidates'] = $cands
        $activePlan = Get-JsonFile 'contracts/commit_plan.json'
        if ($activePlan) {
            $units = @()
            if ($activePlan.PSObject.Properties.Name -contains 'units' -and $null -ne $activePlan.units) { $units = @($activePlan.units) }
            $pending = @($units | Where-Object { [string]$_.status -ne 'committed' } | ForEach-Object { [string]$_.id })
            $payload['commit_plan'] = [ordered]@{ task_id = [string]$activePlan.task_id; units = $units.Count; pending = $pending }
        } else { $payload['commit_plan'] = $null }
        $heldPlan = Get-JsonFile 'contracts/held_commit_plan.json'
        if ($heldPlan) {
            $mods = @()
            if ($heldPlan.PSObject.Properties.Name -contains 'modules' -and $null -ne $heldPlan.modules) { $mods = @($heldPlan.modules) }
            $ids = @($mods | ForEach-Object { if ($_) { [string]$_.id } })
            $payload['held_commit_plan'] = [ordered]@{ modules = $ids.Count; ids = $ids }
        } else { $payload['held_commit_plan'] = $null }
        $payload | ConvertTo-Json -Compress:$false -Depth 5
        exit 0
    }
    'packet' {
        $contract = Get-MdFields 'contracts/current.md'
        $scope = Get-JsonFile 'contracts/current_scope.json'
        if (-not $contract -or -not $scope) { Write-PacketError 'missing current.md or current_scope.json' }
        if ([string]$contract['contract_status'] -ne 'active') { Write-PacketError 'contract must be active' }
        if ([string]$scope.phase -ne 'implement') { Write-PacketError 'phase must be implement' }
        $writes = @($scope.write_paths)
        if ($writes.Count -eq 0) { Write-PacketError 'write_paths empty' }
        $plan = @()
        if ($scope.PSObject.Properties.Name -contains 'plan' -and $null -ne $scope.plan) { $plan = @($scope.plan) }
        if ($plan.Count -eq 0) { Write-PacketError 'plan empty; discovery must write change steps' }
        $tid = [string]$scope.target_id
        if (-not $tid -or $tid -eq 'none') { Write-PacketError 'target_id required' }
        $target = Get-JsonFile ('targets/' + $tid + '.json')
        if (-not $target) { Write-PacketError ('missing targets/' + $tid + '.json') }
        $ops = @($scope.edit_ops)
        $valid = @($scope.validation)
        $reads = @($scope.read_paths)
        if ($reads.Count -eq 0) { $reads = $writes }
        $round = 1
        if ($scope.PSObject.Properties.Name -contains 'implement_round') { $round = [int]$scope.implement_round }
        if ($round -lt 1) { $round = 1 }
        if ($round -gt 3) { Write-PacketError 'implement_round max 3; set phase blocked' }
        $fb = @()
        if ($scope.PSObject.Properties.Name -contains 'verify_feedback') { $fb = @($scope.verify_feedback) }
        $forbidden = @()
        if ($target.PSObject.Properties.Name -contains 'forbidden') { $forbidden = @($target.forbidden) }
        $payload = [ordered]@{
            ok               = $true
            task_id          = [string]$scope.task_id
            goal             = [string]$contract['goal']
            target_id        = $tid
            workspace_path   = [string]$target.workspace_path
            vcs              = [string]$target.vcs
            forbidden        = $forbidden
            profile_id       = $(if ($scope.profile_id) { [string]$scope.profile_id } else { 'none' })
            intent           = [string]$scope.intent
            size             = [string]$scope.size
            scope_revision   = [int]$scope.scope_revision
            implement_round  = $round
            edit_ops         = $ops
            read_paths       = $reads
            write_paths      = $writes
            plan             = $plan
            validation       = $valid
            verify_feedback  = $fb
            acceptance       = $(if ($contract['acceptance']) { [string]$contract['acceptance'] } else { '' })
        }
        if ($contract['out_of_scope']) { $payload['out_of_scope'] = [string]$contract['out_of_scope'] }
        $ev = @()
        if ($scope.PSObject.Properties.Name -contains 'evidence') { $ev = @($scope.evidence) }
        if ($ev.Count -gt 0) { $payload['evidence'] = $ev }
        $payload | ConvertTo-Json -Compress:$false -Depth 6
        exit 0
    }
    { $_ -in 'begin-implement','continue-implement' } {
        & (Join-Path $RuntimeRoot 'begin-implement.ps1') -Mode ($Command.Split('-')[0])
        exit $LASTEXITCODE
    }
    'promote' {
        if (-not $TaskId) {
            [ordered]@{ ok = $false; error = 'task_id required' } | ConvertTo-Json -Compress:$false
            exit 1
        }
        & (Join-Path $RuntimeRoot 'promote.ps1') -TaskId $TaskId
        exit $LASTEXITCODE
    }
    'interrupt' {
        if (-not $TaskId) {
            [ordered]@{ ok = $false; error = 'task_id required' } | ConvertTo-Json -Compress:$false
            exit 1
        }
        & (Join-Path $RuntimeRoot 'interrupt.ps1') -TaskId $TaskId
        exit $LASTEXITCODE
    }
    'guard' {
        if (-not $TaskId) {
            [ordered]@{ ok = $false; error = 'path required' } | ConvertTo-Json -Compress
            exit 1
        }
        & (Join-Path $RuntimeRoot 'guard.ps1') -Path $TaskId
        exit $LASTEXITCODE
    }
    'sync-ignores' {
        & (Join-Path $RuntimeRoot 'sync-svn-ignores.ps1') -DryRun:$DryRun
        exit $LASTEXITCODE
    }
    { $_ -in @('diagnose','finalize') } {
        & py -3 -X utf8 (Join-Path $RuntimeRoot 'finalize.py') $Command $TaskId $Changed
        exit $LASTEXITCODE
    }
    'idle' {
        & (Join-Path $RuntimeRoot 'idle.ps1')
        exit $LASTEXITCODE
    }
    'hold-plan' {
        & (Join-Path $RuntimeRoot 'hold-plan.ps1') -Action hold
        exit $LASTEXITCODE
    }
    'restore-plan' {
        & (Join-Path $RuntimeRoot 'hold-plan.ps1') -Action restore
        exit $LASTEXITCODE
    }
    'next-id' {
        & (Join-Path $RuntimeRoot 'next-id.ps1')
        exit $LASTEXITCODE
    }
    'audit-begin' {
        & (Join-Path $RuntimeRoot 'audit.ps1') -AuditAction begin
        exit $LASTEXITCODE
    }
    'audit-reopen' {
        & (Join-Path $RuntimeRoot 'audit.ps1') -AuditAction reopen
        exit $LASTEXITCODE
    }
    'audit-rework' {
        & (Join-Path $RuntimeRoot 'audit.ps1') -AuditAction rework
        exit $LASTEXITCODE
    }
    'audit-end' {
        & (Join-Path $RuntimeRoot 'audit.ps1') -AuditAction end
        exit $LASTEXITCODE
    }
    'audit-cancel' {
        & (Join-Path $RuntimeRoot 'audit.ps1') -AuditAction cancel
        exit $LASTEXITCODE
    }
    'audit-status' {
        & (Join-Path $RuntimeRoot 'audit.ps1') -AuditAction status
        exit $LASTEXITCODE
    }
}
