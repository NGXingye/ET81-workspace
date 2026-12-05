# Non-entry. Audit report shape. Unknown fields are rejected: they are usually a fix or a rank.
$ErrorActionPreference = 'Stop'

function Get-JsonProp($Obj, [string]$Name) {
    if ($Obj -and $Obj.PSObject.Properties.Name -contains $Name) { return $Obj.$Name }
    return $null
}

function Test-NameSet($Obj, [string[]]$Allowed) {
    foreach ($p in @($Obj.PSObject.Properties.Name)) {
        if ($Allowed -notcontains $p) { return $p }
    }
    return ''
}

function Add-AuditItemError([System.Collections.Generic.List[string]]$Errors, [string]$Where, [string]$Msg) {
    $Errors.Add($Where + ': ' + $Msg)
}

function Test-AuditItems($Items, [string]$Kind, [string[]]$Required, [string[]]$Allowed, [hashtable]$Enums, [System.Collections.Generic.List[string]]$Errors) {
    if ($null -eq $Items) { return 0 }
    $n = 0
    foreach ($item in @($Items)) {
        $n++
        $where = $Kind + '[' + $n + ']'
        if (-not $item) { Add-AuditItemError $Errors $where 'empty'; continue }
        $bad = Test-NameSet $item $Allowed
        if ($bad) { Add-AuditItemError $Errors $where ('unknown field ' + $bad) }
        foreach ($name in $Required) {
            $value = Get-JsonProp $item $name
            if ($null -eq $value -or [string]$value -eq '') { Add-AuditItemError $Errors $where ('missing ' + $name) }
        }
        foreach ($key in @($Enums.Keys)) {
            $value = [string](Get-JsonProp $item $key)
            if ($value -and (@($Enums[$key]) -notcontains $value)) { Add-AuditItemError $Errors $where ('bad ' + $key) }
        }
        $line = Get-JsonProp $item 'line'
        if ($null -ne $line -and ([string]$line -notmatch '^\d+$' -or [int]$line -lt 1)) { Add-AuditItemError $Errors $where 'line must be >= 1' }
    }
    return $n
}

function Test-AuditReport($Obj, [string]$Stem, [switch]$Closing) {
    $errors = New-Object System.Collections.Generic.List[string]
    if (-not $Obj) { $errors.Add('invalid json'); Write-Output -NoEnumerate $errors; return }
    $bad = Test-NameSet $Obj @('task_id', 'scope_revision', 'status', 'result', 'diff_hash', 'held_overlap', 'skipped', 'audit_round', 'land', 'findings', 'old_logic', 'out_of_scope')
    if ($bad) { $errors.Add('unknown field ' + $bad) }
    if ([string]$Obj.task_id -ne $Stem) { $errors.Add('task_id must match file name') }
    if ([string]$Obj.scope_revision -notmatch '^\d+$') { $errors.Add('scope_revision required') }
    if (@('running', 'ready') -notcontains [string]$Obj.status) { $errors.Add('status must be running or ready') }
    $result = [string]$Obj.result
    if ($Closing) {
        if (@('none', 'items') -notcontains $result) { $errors.Add('result must be none or items') }
    } elseif (@('open', 'none', 'items') -notcontains $result) { $errors.Add('result invalid') }
    $skipped = Get-JsonProp $Obj 'skipped'
    if ($null -ne $skipped) {
        foreach ($s in @($skipped)) {
            if ($s -isnot [string] -or -not $s) { $errors.Add('skipped must be strings'); break }
        }
    }
    $round = Get-JsonProp $Obj 'audit_round'
    if ($null -eq $round -or [string]$round -notmatch '^\d+$' -or [int]$round -gt 2) { $errors.Add('audit_round must be 0..2') }
    $land = Get-JsonProp $Obj 'land'
    if ($null -ne $land -and @('closed', 'open') -notcontains [string]$land) { $errors.Add('land must be closed or open') }
    $fn = Test-AuditItems (Get-JsonProp $Obj 'findings') 'findings' @('path', 'line', 'fact', 'conflict', 'conflict_from', 'certainty', 'dimension') @('path', 'line', 'fact', 'conflict', 'conflict_from', 'impact', 'certainty', 'certainty_basis', 'dimension') @{ conflict_from = @('goal', 'plan', 'standards', 'source'); certainty = @('verified', 'inferred'); dimension = @('root', 'authority', 'impact', 'generality', 'cost', 'old_intent') } $errors
    $on = Test-AuditItems (Get-JsonProp $Obj 'old_logic') 'old_logic' @('path', 'line', 'kind', 'fact', 'label', 'goal_relation') @('path', 'line', 'kind', 'fact', 'svn_note', 'intent_trace', 'dependents', 'goal_relation', 'label') @{ kind = @('removed', 'rewritten', 'bypassed'); goal_relation = @('direct', 'bypass'); label = @('bug', 'intentional', 'unknown') } $errors
    $oc = Test-AuditItems (Get-JsonProp $Obj 'out_of_scope') 'out_of_scope' @('path', 'line', 'fact') @('path', 'line', 'fact') @{} $errors
    if ($oc -gt 1) { $errors.Add('out_of_scope max 1') }
    if ($fn -gt 7) { $errors.Add('findings max 7') }; if ($on -gt 2) { $errors.Add('old_logic max 2') }
    # old_logic 单独封顶。和 findings 加在一起的话，旧意图会把冲突条目挤掉。
    if ($Closing -and $result -eq 'none' -and ($fn + $on + $oc) -gt 0) { $errors.Add('result none cannot contain items') }; if ($Closing -and $result -eq 'items' -and ($fn + $on + $oc) -lt 1) { $errors.Add('result items needs at least one') }
    Write-Output -NoEnumerate $errors
}
function Get-HeldOverlap([string]$Root, [string]$Workspace, [string[]]$Writes) {
    $hits = New-Object System.Collections.Generic.List[string]
    $heldPath = Join-Path $Root 'contracts\held_commit_plan.json'
    if (-not (Test-Path -LiteralPath $heldPath) -or -not $Workspace) { Write-Output -NoEnumerate $hits; return }
    $held = Get-Content -LiteralPath $heldPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $mods = @(); if ($held.PSObject.Properties.Name -contains 'modules' -and $null -ne $held.modules) { $mods = @($held.modules) }
    $want = $Workspace.Replace('/', '\').TrimEnd('\').ToLowerInvariant()
    foreach ($mod in $mods) {
        if (-not $mod) { continue }
        $ws = [string]$mod.workspace_path
        if (-not $ws -or $ws.Replace('/', '\').TrimEnd('\').ToLowerInvariant() -ne $want) { continue }
        $paths = @(); if ($mod.PSObject.Properties.Name -contains 'paths' -and $null -ne $mod.paths) { $paths = @($mod.paths) }
        foreach ($write in $Writes) {
            $w = ([string]$write).Replace('\', '/').Trim('/')
            foreach ($heldRel in $paths) {
                $h = ([string]$heldRel).Replace('\', '/').Trim('/')
                if ((($w -eq $h) -or $w.StartsWith($h.TrimEnd('/') + '/') -or $h.StartsWith($w + '/')) -and -not $hits.Contains($w)) { $hits.Add($w) }
            }
        }
    }
    Write-Output -NoEnumerate $hits
}

function Get-FlatStrings($Value) {
    # 单元素列表会散成字符串。散成字符串后再 ToArray，开审就崩。
    $list = New-Object System.Collections.Generic.List[string]
    if ($null -eq $Value) { Write-Output -NoEnumerate $list; return }
    if ($Value -is [string]) { if ($Value) { $list.Add($Value) }; Write-Output -NoEnumerate $list; return }
    foreach ($item in $Value) {
        if ($null -eq $item -or [string]$item -eq '') { continue }
        if ($item -is [System.Collections.IEnumerable] -and -not ($item -is [string])) {
            foreach ($inner in $item) { if ($inner) { $list.Add([string]$inner) } }
        } else { $list.Add([string]$item) }
    }
    Write-Output -NoEnumerate $list
}

function ConvertTo-JsonStringArray($Items) {
    $flat = Get-FlatStrings $Items
    if ($flat.Count -eq 0) { return '[]' }
    $quoted = foreach ($item in $flat) { '"' + ($item -replace '\\', '\\' -replace '"', '\"') + '"' }
    return '[' + ($quoted -join ', ') + ']'
}

function Invoke-SvnDiffUtf8([string[]]$Paths) {
    # 这台 svn 的 --xml 只能搭配 --summarize，没有差异正文。导出用统一 diff。
    $quoted = foreach ($a in (@('diff', '--non-interactive', '--') + @($Paths))) { if ($a -match '[\s"]') { '"' + ($a -replace '"', '\"') + '"' } else { $a } }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'svn'; $psi.Arguments = ($quoted -join ' '); $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = New-Object System.Text.UTF8Encoding $false
    $proc = [System.Diagnostics.Process]::Start($psi)
    $text = $proc.StandardOutput.ReadToEnd(); $null = $proc.StandardError.ReadToEnd(); $proc.WaitForExit()
    if ($proc.ExitCode -ne 0) { return '' }
    return $text
}

function Get-AddedDiff([string]$Rel, [string]$Full) {
    $lines = [System.IO.File]::ReadAllLines($Full)
    $b = New-Object System.Text.StringBuilder
    [void]$b.AppendLine('Index: ' + $Rel); [void]$b.AppendLine('==================================================================='); [void]$b.AppendLine('--- /dev/null'); [void]$b.AppendLine('+++ ' + $Rel); [void]$b.AppendLine('@@ -0,0 +1,' + $lines.Length + ' @@')
    foreach ($line in $lines) { [void]$b.AppendLine('+' + $line) }
    return $b.ToString().TrimEnd()
}
function Get-AuditSnapshot([string]$Workspace, [string[]]$Writes, [switch]$ExportDiff) {
    $skipped = New-Object System.Collections.Generic.List[string]
    $export = New-Object System.Collections.Generic.List[string]
    $added = New-Object System.Text.StringBuilder
    $hash = ''; $diff = ''
    if (-not $Workspace -or -not (Test-Path -LiteralPath $Workspace)) {
        foreach ($rel in @($Writes)) { if ($rel) { $skipped.Add(([string]$rel) + ' missing') } }
        return [pscustomobject]@{ hash = $hash; skipped = $skipped; diff = $diff }
    }
    # PS 5.1 在 Stop 下会把 svn 的 stderr 当异常抛出，未入库文件会让开审直接失败。
    $ErrorActionPreference = 'Continue'
    $sb = New-Object System.Text.StringBuilder
    foreach ($rel in @($Writes)) {
        $text = [string]$rel
        if (-not $text) { continue }
        $full = Join-Path $Workspace ($text.Replace('/', '\'))
        if (-not (Test-Path -LiteralPath $full)) { $skipped.Add($text + ' missing'); continue }
        $st = (& svn status --non-interactive -- $full 2>$null | Out-String).TrimStart()
        if ($st -match '^I') { $skipped.Add($text + ' I'); continue }
        # 未入库但文件在：svn diff 没有正文。整文件按新增写进 diff，不能跳过。
        if ($st -match '^\?') {
            $chunk = Get-AddedDiff $text $full
            [void]$sb.AppendLine($text); [void]$sb.AppendLine($chunk); [void]$added.AppendLine($chunk)
            continue
        }
        $out = & svn diff --non-interactive -- $full 2>$null
        if ($LASTEXITCODE -ne 0) { $skipped.Add($text + ' svn'); return [pscustomobject]@{ hash = ''; skipped = $skipped; diff = '' } }
        [void]$sb.AppendLine($text); [void]$sb.AppendLine((($out | Out-String).TrimEnd())); $export.Add($full)
    }
    if ($sb.Length -gt 0) {
        $sha = [System.Security.Cryptography.SHA256]::Create()
        try {
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($sb.ToString())
            $hash = ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '').Substring(0, 16).ToLowerInvariant()
        } finally { $sha.Dispose() }
    }
    if ($ExportDiff -and $export.Count -gt 0) { $diff = Invoke-SvnDiffUtf8 @($export.ToArray()) }
    $svnBlank = $ExportDiff -and $export.Count -gt 0 -and -not [string]$diff.Trim()
    if ($added.Length -gt 0) { $diff = (([string]$diff).TrimEnd() + "`n" + $added.ToString().TrimEnd()).TrimStart() }
    return [pscustomobject]@{ hash = $hash; skipped = $skipped; diff = $diff; failed = [bool]$svnBlank }
}
function Write-OpenAudit($Ctx, [int]$Round) {
    $scope = $Ctx.scope
    $writes = @()
    if ($scope.PSObject.Properties.Name -contains 'write_paths' -and $null -ne $scope.write_paths) { $writes = @($scope.write_paths) }
    $workspace = ''
    $tid = [string]$scope.target_id
    if ($tid -and $tid -ne 'none') {
        $targetPath = Join-Path $Ctx.root ('targets\' + $tid + '.json')
        if (Test-Path -LiteralPath $targetPath) {
            $workspace = [string](Get-Content -LiteralPath $targetPath -Raw -Encoding UTF8 | ConvertFrom-Json).workspace_path
        }
    }
    $overlap = Get-FlatStrings (Get-HeldOverlap $Ctx.root $workspace $writes)
    $snap = Get-AuditSnapshot $workspace $writes -ExportDiff
    if ($snap.failed) { Write-AuditError 'svn diff export empty' }
    $skipped = Get-FlatStrings $snap.skipped
    $dir = Join-Path $Ctx.root 'contracts\audit'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $rev = [int]$scope.scope_revision
    $json = @"
{
  "task_id": "$($Ctx.live)",
  "scope_revision": $rev,
  "status": "running",
  "result": "open",
  "diff_hash": "$($snap.hash)",
  "held_overlap": $(ConvertTo-JsonStringArray $overlap),
  "skipped": $(ConvertTo-JsonStringArray $skipped),
  "audit_round": $Round,
  "land": "closed",
  "findings": [],
  "old_logic": [],
  "out_of_scope": []
}
"@
    $overlapOut = @(); $skippedOut = @()
    if ($overlap.Count -gt 0) { $overlapOut = $overlap.ToArray() }; if ($skipped.Count -gt 0) { $skippedOut = $skipped.ToArray() }
    Write-AuditUtf8 $Ctx.path ($json.Trim() + "`n")
    Write-AuditUtf8 (Join-Path $dir ($Ctx.live + '.diff')) (([string]$snap.diff).TrimEnd() + "`n")
    [ordered]@{
        ok = $true; task_id = $Ctx.live; scope_revision = $rev; diff_hash = [string]$snap.hash
        held_overlap = $overlapOut; skipped = $skippedOut; audit_round = $Round; intent = [string]$scope.intent
        diff_path = ('contracts/audit/' + $Ctx.live + '.diff'); status = 'running'
    } | ConvertTo-Json -Compress:$false
}
function Test-AuditReports([hashtable]$State, [string]$WorkspaceRoot) {
    $dir = Join-Path $WorkspaceRoot 'contracts\audit'
    if (-not (Test-Path -LiteralPath $dir)) { return }
    $live = ''
    $scopePath = Join-Path $WorkspaceRoot 'contracts\current_scope.json'
    if (Test-Path -LiteralPath $scopePath) {
        $scope = Get-Content -LiteralPath $scopePath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($scope -and [string]$scope.phase -ne 'idle') { $live = [string]$scope.task_id }
    }
    $cands = @{}
    $candDir = Join-Path $WorkspaceRoot 'contracts\candidates'
    if (Test-Path -LiteralPath $candDir) {
        Get-ChildItem -LiteralPath $candDir -Filter '*.json' -File | ForEach-Object { $cands[$_.BaseName] = $true }
    }
    Get-ChildItem -LiteralPath $dir -Filter '*.json' -File | ForEach-Object {
        $rel = 'contracts/audit/' + $_.Name
        $obj = $null
        try { $obj = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { Add-CheckError $State 'AUDIT' ($rel + ' invalid json'); return }
        $reportErrors = Test-AuditReport $obj $_.BaseName
        foreach ($err in $reportErrors) {
            if ($err -is [string] -and $err) { Add-CheckError $State 'AUDIT' ($rel + ' ' + $err) }
        }
        $id = [string]$obj.task_id
        if ($id -and $id -ne $live -and -not $cands.Contains($id)) { Add-CheckError $State 'AUDIT' ($rel + ' task is not the live card or a candidate') }
        if ([string]$obj.status -eq 'running' -and $id -ne $live) { Add-CheckError $State 'AUDIT' ($rel + ' running audit must stay on the live card') }
    }
}
