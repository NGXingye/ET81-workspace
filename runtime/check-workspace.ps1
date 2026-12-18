param([switch]$Strict)
$ErrorActionPreference = 'Stop'
$WorkspaceRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'check-helpers.ps1')
. (Join-Path $PSScriptRoot 'boundary.ps1')
. (Join-Path $PSScriptRoot 'candidate-index.ps1')
. (Join-Path $PSScriptRoot 'audit-report.ps1')
$State = New-CheckState

$RequiredFiles = @(
    'AGENTS.md', 'project_index.md', 'project_cursor.md',
    'global_rules/_index.md', 'global_rules/md_governance.md', 'global_rules/kv_budget.md',
    'global_rules/code_governance.md', 'global_rules/runtime_code.md',
    'contracts/_index.md', 'contracts/_template.md', 'contracts/_template_scope.json',
    'contracts/_template_commit_plan.json',
    'contracts/commit_plan.json', 'contracts/held_commit_plan.json',
    'contracts/current.md', 'contracts/current_scope.json', 'contracts/candidates/_index.md',
    'profiles/_index.md', 'profiles/_template.json', 'profiles/control.json',
    'standards/_index.md', 'standards/audit/source_import_record.md',
    'standards/records/task_outcomes.jsonl', 'standards/framework.md',
    'runtime/_index.md', 'runtime/etctl.ps1', 'runtime/check-helpers.ps1',
    'runtime/check-workspace.ps1', 'runtime/begin-implement.ps1', 'runtime/promote.ps1',
    'runtime/interrupt.ps1', 'runtime/hold-plan.ps1', 'runtime/commit-units.py', 'runtime/check-commit-plan.py',
    'runtime/schema/current_scope.schema.json', 'runtime/schema/commit_plan.schema.json',
    'runtime/schema/held_work.schema.json', 'runtime/schema/audit.schema.json',
    'runtime/audit.ps1', 'runtime/audit-report.ps1',
    'runtime/schema/target.schema.json', 'runtime/schema/profile.schema.json',
    'targets/_index.md', 'targets/trunk.json', 'targets/SkillEditor.json',
    'targets/BridgeEditor.json', 'targets/ActionEditor.json',
    'active.code-workspace', '.cursor/rules/et81-cold-start.mdc', 'commit.cmd'
)
foreach ($rel in $RequiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $WorkspaceRoot $rel))) {
        Add-CheckError $State 'MISSING' $rel
    }
}

Get-ChildItem -LiteralPath $WorkspaceRoot -Recurse -Filter '*.md' -File | ForEach-Object {
    $rel = $_.FullName.Substring($WorkspaceRoot.Length).TrimStart('\', '/').Replace('\', '/')
    if ($rel -like '.git/*') { return }
    Test-MarkdownShape $State $rel (Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8)
}

$cursorFields = $null
$CursorPath = Join-Path $WorkspaceRoot 'project_cursor.md'
if (Test-Path -LiteralPath $CursorPath) {
    $cursorFields = Get-FieldMap (Get-Content -LiteralPath $CursorPath -Raw -Encoding UTF8)
    Test-FieldBudget $State 'project_cursor.md' $cursorFields @(
        'workspace_root', 'trunk_markdown_access', 'init_baseline_status',
        'source_root', 'source_root_mode', 'version_control',
        'task_id', 'task_status', 'active_profile', 'contract_ref', 'blocked'
    ) 14
    foreach ($banned in @('allowed_write', 'allowed_read', 'allowed_write_paths', 'allowed_read_paths', 'acceptance', 'goal')) {
        if ($cursorFields.Contains($banned)) { Add-CheckError $State 'FIELD_DUP' ('project_cursor.md must not contain ' + $banned) }
    }
    if ($cursorFields['trunk_markdown_access'] -ne 'frozen') {
        Add-CheckError $State 'TRUNK_ACCESS' $cursorFields['trunk_markdown_access']
    }
    $sourceRoot = $cursorFields['source_root']
    if ([string]::IsNullOrWhiteSpace($sourceRoot)) { Add-CheckError $State 'SOURCE_ROOT' 'empty' }
    elseif (-not (Test-Path -LiteralPath $sourceRoot)) { Add-CheckError $State 'SOURCE_ROOT' $sourceRoot }
    else {
        $skipUnity = $false
        $sourceFull = [IO.Path]::GetFullPath($sourceRoot).TrimEnd('\')
        foreach ($t in @(Get-TargetObjects $WorkspaceRoot)) {
            if (-not $t.workspace_path) { continue }
            $targetFull = [IO.Path]::GetFullPath([string]$t.workspace_path).TrimEnd('\')
            if ($targetFull -eq $sourceFull -and [string]$t.editor -eq 'other') { $skipUnity = $true }
        }
        if (-not $skipUnity) {
            $versionFile = Join-Path $sourceRoot 'Unity/ProjectSettings/ProjectVersion.txt'
            $flatVersion = Join-Path $sourceRoot 'ProjectSettings/ProjectVersion.txt'
            if (-not (Test-Path -LiteralPath $versionFile) -and (Test-Path -LiteralPath $flatVersion)) { $versionFile = $flatVersion }
            $expect = Get-BaselineUnityVersion $WorkspaceRoot
            if (-not (Test-Path -LiteralPath $versionFile)) { Add-CheckError $State 'UNITY_VERSION' $versionFile }
            elseif (-not $expect) { Add-CheckWarning $State 'UNITY_VERSION' 'baseline has no Unity version' }
            elseif ((Get-Content -LiteralPath $versionFile -Raw -Encoding UTF8) -notmatch [regex]::Escape($expect)) {
                Add-CheckWarning $State 'UNITY_VERSION' ('ProjectVersion.txt does not match baseline ' + $expect)
            }
        }
    }
    $idle = ($cursorFields['task_status'] -eq 'idle')
    if ($idle) {
        foreach ($k in @('task_id', 'active_profile', 'contract_ref')) {
            if ($cursorFields[$k] -ne 'none') { Add-CheckError $State 'IDLE' ($k + ' must be none when idle') }
        }
        foreach ($k in @('isolated_source_root', 'blocker_reason', 'blocker_owner')) {
            if ($cursorFields.Contains($k)) { Add-CheckError $State 'IDLE' ($k + ' must be omitted when idle') }
        }
    } else {
        if ($cursorFields['contract_ref'] -ne 'contracts/current.md') {
            Add-CheckError $State 'CONTRACT_REF' $cursorFields['contract_ref']
        }
        if ($cursorFields['blocked'] -eq 'true') {
            if (-not $cursorFields.Contains('blocker_reason')) { Add-CheckError $State 'FIELD_MIN' 'blocker_reason required when blocked' }
            if (-not $cursorFields.Contains('blocker_owner')) { Add-CheckError $State 'FIELD_MIN' 'blocker_owner required when blocked' }
        }
        if ($cursorFields['source_root_mode'] -eq 'isolated' -and -not $cursorFields.Contains('isolated_source_root')) {
            Add-CheckError $State 'FIELD_MIN' 'isolated_source_root required when isolated'
        }
    }
}

$ContractPath = Join-Path $WorkspaceRoot 'contracts/current.md'
if (Test-Path -LiteralPath $ContractPath) {
    $cf = Get-FieldMap (Get-Content -LiteralPath $ContractPath -Raw -Encoding UTF8)
    Test-FieldBudget $State 'contracts/current.md' $cf @('task_id', 'contract_status') 10
    $cStatus = $cf['contract_status']
    if ($cStatus -eq 'idle') {
        if ($cf.Count -ne 2) { Add-CheckError $State 'FIELD_IDLE' ('contracts/current.md idle must have exactly 2 fields, got ' + $cf.Count) }
        if ($cursorFields -and ($cursorFields['task_status'] -ne 'idle')) { Add-CheckError $State 'CONTRACT' 'cursor not idle but contract is idle' }
    } elseif ($cStatus -eq 'discovery') {
        Test-FieldBudget $State 'contracts/current.md' $cf @('task_id', 'contract_status', 'goal') 10
        if ($cursorFields -and ($cursorFields['task_status'] -eq 'idle')) { Add-CheckError $State 'CONTRACT' 'cursor idle but contract is discovery' }
    } elseif ($cStatus -eq 'active') {
        Test-FieldBudget $State 'contracts/current.md' $cf @('task_id', 'contract_status', 'goal', 'profile_ref', 'source_root_mode', 'acceptance') 10
        if ($cursorFields -and ($cursorFields['task_status'] -eq 'idle')) { Add-CheckError $State 'CONTRACT' 'cursor idle but contract is active' }
        if ($cursorFields -and $cursorFields['active_profile'] -eq 'none') {
            Add-CheckError $State 'PROFILE' 'active_profile required when contract is active'
        }
    } else { Add-CheckError $State 'CONTRACT' ('unknown contract_status ' + $cStatus) }
    if ($cursorFields -and $cursorFields['active_profile'] -ne 'none') {
        $profilePath = Join-Path $WorkspaceRoot ('profiles/' + $cursorFields['active_profile'] + '.json')
        if (-not (Test-Path -LiteralPath $profilePath)) { Add-CheckError $State 'PROFILE' $cursorFields['active_profile'] }
    }

    $scopeObj = $null
    $scopePath = Join-Path $WorkspaceRoot 'contracts/current_scope.json'
    if (Test-Path -LiteralPath $scopePath) {
        $scopeObj = Get-JsonObject $scopePath
        Test-CurrentScopeJson $State 'contracts/current_scope.json' $scopeObj $cf $WorkspaceRoot
    }
    if ($cursorFields -and $scopeObj) {
        $phaseMap = @{
            idle            = 'idle'
            discovery       = 'in_progress'
            implement       = 'in_progress'
            harvest         = 'in_progress'
            awaiting_scope  = 'awaiting_approval'
            awaiting_verify = 'awaiting_approval'
            blocked         = 'blocked'
        }
        $expectStatus = $phaseMap[[string]$scopeObj.phase]
        if ($expectStatus -and $cursorFields['task_status'] -ne $expectStatus) {
            Add-CheckError $State 'PHASE' ('task_status=' + $cursorFields['task_status'] + ' mismatches phase=' + $scopeObj.phase)
        }
        $tid = [string]$scopeObj.target_id
        if ([string]$cursorFields['source_root_mode'] -ne 'isolated' -and $tid -and $tid -ne 'none' -and [string]$scopeObj.phase -ne 'idle') {
            $tObj = Get-JsonObject (Join-Path $WorkspaceRoot ('targets/' + $tid + '.json'))
            if ($tObj -and [string]$tObj.workspace_path) {
                $want = [IO.Path]::GetFullPath([string]$tObj.workspace_path).TrimEnd('\')
                $have = [IO.Path]::GetFullPath([string]$cursorFields['source_root']).TrimEnd('\')
                if ($want -ne $have) { Add-CheckError $State 'SOURCE_ROOT' ('must equal targets/' + $tid + '.json workspace_path') }
            }
        }
        $prof = [string]$scopeObj.profile_id
        if (-not $prof -or $prof -eq 'none') { $prof = [string]$cursorFields['active_profile'] }
        if ($cf -and $cf['contract_status'] -eq 'active' -and $prof) {
            if ($cursorFields['active_profile'] -ne 'none' -and $cursorFields['active_profile'] -ne $prof) { Add-CheckError $State 'PROFILE' 'active_profile conflicts with profile_id' }
            if ($cf['profile_ref'] -ne ('profiles/' + $prof + '.json')) { Add-CheckError $State 'PROFILE' 'profile_ref conflicts with profile_id' }
        }
        if ([string]$scopeObj.phase -ne 'idle' -and $prof -and $prof -ne 'none') { Test-ProfileMenu $State $WorkspaceRoot $scopeObj $prof }
        $planObj = Get-JsonObject (Join-Path $WorkspaceRoot 'contracts/commit_plan.json')
        if ($planObj -and [string]$scopeObj.phase -ne 'idle') {
            $planTid = [string]$planObj.task_id
            $liveTidPlan = [string]$scopeObj.task_id
            if ($planTid -and $planTid -ne 'none' -and $planTid -ne $liveTidPlan) {
                Add-CheckError $State 'COMMIT_PLAN' ('task_id ' + $planTid + ' is not live card ' + $liveTidPlan)
            }
        }
    }
}

Test-StandardsIndex $State $WorkspaceRoot

$candDir = Join-Path $WorkspaceRoot 'contracts/candidates'
if (Test-Path -LiteralPath $candDir) {
    $candFiles = @(Get-ChildItem -LiteralPath $candDir -Filter '*.json' -File)
    if ($candFiles.Count -gt 5) { Add-CheckError $State 'CANDIDATE' ('max 5 files, got ' + $candFiles.Count) }
    elseif ($candFiles.Count -gt 3) { Add-CheckWarning $State 'CANDIDATE' ('above 3 files, got ' + $candFiles.Count) }
    $liveTid = 'none'
    $livePath = Join-Path $WorkspaceRoot 'contracts/current_scope.json'
    if (Test-Path -LiteralPath $livePath) {
        $liveObj = Get-JsonObject $livePath
        if ($liveObj) { $liveTid = [string]$liveObj.task_id }
    }
    foreach ($f in $candFiles) {
        $rel = 'contracts/candidates/' + $f.Name
        $stem = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
        $candObj = Get-JsonObject $f.FullName
        Test-CandidateJson $State $rel $candObj $stem $liveTid $WorkspaceRoot
    }
    Test-CandidateIndex $State $WorkspaceRoot $liveTid
}

$targetsDir = Join-Path $WorkspaceRoot 'targets'
if (Test-Path -LiteralPath $targetsDir) {
    Get-ChildItem -LiteralPath $targetsDir -Filter '*.json' -File | ForEach-Object {
        $rel = 'targets/' + $_.Name
        $stem = [System.IO.Path]::GetFileNameWithoutExtension($_.Name)
        Test-TargetJson $State $rel (Get-JsonObject $_.FullName) $stem
    }
    Test-IgnoreDrift $State $WorkspaceRoot
}

Get-ChildItem -LiteralPath (Join-Path $WorkspaceRoot 'profiles') -Filter '*.json' -File | Where-Object {
    $_.Name -ne '_template.json'
} | ForEach-Object {
    $fault = Get-ProfileFault $_.FullName
    if ($fault) { Add-CheckError $State 'PROFILE' $fault }
}

if (Test-Path -LiteralPath (Join-Path $WorkspaceRoot 'tools')) {
    Add-CheckError $State 'DIR_STALE' 'tools/ must not exist; use runtime/'
}

$runtimeDir = Join-Path $WorkspaceRoot 'runtime'
$registered = @{}
$runtimeIndexPath = Join-Path $runtimeDir '_index.md'
if (Test-Path -LiteralPath $runtimeIndexPath) {
    [regex]::Matches((Get-Content -LiteralPath $runtimeIndexPath -Raw -Encoding UTF8), '\[[^\]]*\]\(([^)]+\.(ps1|py))\)') | ForEach-Object {
        $registered[([System.IO.Path]::GetFileName($_.Groups[1].Value))] = $true
    }
}
if (Test-Path -LiteralPath $runtimeDir) {
    Get-ChildItem -LiteralPath $runtimeDir -Recurse -File | Where-Object { $_.Extension -match '^\.(ps1|py)$' } | ForEach-Object {
        $rel = $_.FullName.Substring($WorkspaceRoot.Length).TrimStart('\', '/').Replace('\', '/')
        if (-not $registered.Contains($_.Name)) { Add-CheckError $State 'TOOL_UNREG' ($rel + ' not listed in runtime/_index.md') }
        Test-ToolFileSize $State $rel (Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8)
    }
}
Get-ChildItem -LiteralPath $WorkspaceRoot -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -match '^\.(ps1|py)$' } | ForEach-Object {
    Add-CheckError $State 'TOOL_UNREG' ($_.Name + ' must live under runtime/ and be indexed')
}

Test-AuditReports $State $WorkspaceRoot

Write-Host ('ET81 runtime check @ ' + $WorkspaceRoot)
Write-Host ('Errors: ' + $State.Errors.Count + ' Warnings: ' + $State.Warnings.Count)
$State.Warnings | ForEach-Object { Write-Host ('WARN  ' + $_) }
$State.Errors | ForEach-Object { Write-Host ('ERROR ' + $_) }
if ($State.Errors.Count -gt 0) { exit 1 }
if ($Strict -and $State.Warnings.Count -gt 0) { exit 2 }
exit 0
