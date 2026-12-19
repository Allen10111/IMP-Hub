$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$standalone = [IO.File]::ReadAllText((Join-Path $root 'ink_dalgona_auto.lua')).Replace("`r`n", "`n").Trim()
$backend = [IO.File]::ReadAllText((Join-Path $root 'allen_scripts_backend.lua')).Replace("`r`n", "`n")
$match = [regex]::Match($backend, '(?s)DalgonaAuto=\[====\[\s*(.*?)\]====\]')
if (-not $match.Success) { throw 'Bundled DalgonaAuto source missing' }
if ($match.Groups[1].Value.Trim() -cne $standalone) {
    throw 'Standalone and bundled Auto-complete sources differ'
}
foreach ($required in @(
    'not M.OneShotAuto',
    'if c.ScanAttempts>10 then',
    'self.NextScan=os.clock()+1;self.Context=scan()',
    'and os.clock()-context.BoundAt<.35 then return end',
    'self.ScanAttempts=0'
)) {
    if (-not $standalone.Contains($required)) { throw "Missing guard: $required" }
}
$completion = [regex]::Escape('context.AutoSubmitted=true;c.Requests+=1') + '\s*--[^\n]*\n\s*c:SetEnabled\(false\)'
if ($standalone -notmatch $completion) {
    throw 'Completion must stop Auto-complete immediately after submission'
}
Write-Output 'PASS: source parity, scan limits, wait guard, reset, and completion stop.'
Write-Output 'Static checks only; these do not execute Lua or verify Potassium.'
