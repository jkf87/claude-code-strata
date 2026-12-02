<#
.SYNOPSIS
  Adds a `claude --strata` switch to your PowerShell profile that runs Claude Code
  against a local Strata server. Plain `claude` keeps working as before.

.DESCRIPTION
  - Reads the settings from `strata connect claude-code` (address, key, model,
    context and output limits) and writes them into a marked block of your profile.
  - The Strata variables are set only while `claude --strata` runs and are
    restored afterwards, so the same window can still run normal `claude`.
  - If your profile already defines a `claude` function (for example another
    mode switch), it is kept: every call without --strata goes to it.
  - Re-running replaces the block (run it again after you change the model).

.PARAMETER ProfilePath   Profile to write. Default: $PROFILE (current user, current host).
.PARAMETER Flag          The switch name. Default: --strata
.PARAMETER ServerDefaults Also set "anthropic_thinking": "on_request" in Strata's
                          run-defaults.json (applies at the next `strata launch`).
.PARAMETER Check         After installing, send one test prompt through `claude --strata`.
.PARAMETER Uninstall     Remove the block from the profile.
#>
[CmdletBinding()]
param(
    [string]$ProfilePath = $PROFILE,
    [string]$Flag = "--strata",
    [switch]$ServerDefaults,
    [switch]$Check,
    [switch]$Uninstall
)

$ErrorActionPreference = "Stop"
$begin = "# >>> strata-claude-code >>>"
$end   = "# <<< strata-claude-code <<<"
$utf8Bom = New-Object System.Text.UTF8Encoding $true

function Get-ProfileText([string]$path) {
    if (Test-Path -LiteralPath $path) { return [IO.File]::ReadAllText($path) }
    return ""
}

function Remove-Block([string]$text) {
    $pattern = "(?s)\r?\n?" + [regex]::Escape($begin) + ".*?" + [regex]::Escape($end) + "\r?\n?"
    return [regex]::Replace($text, $pattern, "`r`n")
}

function Save-Profile([string]$path, [string]$text) {
    $dir = Split-Path -Parent $path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    if (Test-Path -LiteralPath $path) {
        $backup = "$path.bak-" + (Get-Date -Format "yyyyMMdd-HHmmss")
        Copy-Item -LiteralPath $path -Destination $backup
        Write-Host "Backup: $backup" -ForegroundColor DarkGray
    }
    # Windows PowerShell 5.1 reads BOM-less files as ANSI: keep a BOM so non-ASCII text survives.
    [IO.File]::WriteAllText($path, $text.TrimEnd() + "`r`n", $utf8Bom)
}

# ---------------------------------------------------------------- uninstall
if ($Uninstall) {
    $text = Get-ProfileText $ProfilePath
    if ($text -notmatch [regex]::Escape($begin)) { Write-Host "No strata-claude-code block in $ProfilePath."; return }
    Save-Profile $ProfilePath (Remove-Block $text)
    Write-Host "Removed the strata-claude-code block from $ProfilePath. Open a new window." -ForegroundColor Green
    return
}

# ---------------------------------------------------------------- read settings from Strata
if (-not (Get-Command strata -ErrorAction SilentlyContinue)) {
    throw "The 'strata' command was not found. Install Strata and start a model first (strata launch)."
}
$out = & strata connect claude-code 2>&1 | Out-String
$envs = [ordered]@{}
foreach ($line in $out -split "`r?`n") {
    if ($line -match '^\s*set\s+([A-Z0-9_]+)=(.*)$') { $envs[$Matches[1]] = $Matches[2].Trim() }
}
if (-not $envs.Contains("ANTHROPIC_BASE_URL") -or -not $envs.Contains("ANTHROPIC_AUTH_TOKEN")) {
    Write-Host $out
    throw "Could not read ANTHROPIC_BASE_URL / ANTHROPIC_AUTH_TOKEN from 'strata connect claude-code'. Is a model serving? (strata launch --status)"
}
if ($envs["ANTHROPIC_BASE_URL"] -match '/v1/?$') {
    Write-Warning "ANTHROPIC_BASE_URL ends in /v1; Claude Code adds /v1/messages itself. Removing it."
    $envs["ANTHROPIC_BASE_URL"] = $envs["ANTHROPIC_BASE_URL"] -replace '/v1/?$', ''
}

Write-Host "Settings from strata connect claude-code:" -ForegroundColor Cyan
foreach ($k in $envs.Keys) { Write-Host ("  {0,-42} {1}" -f $k, $envs[$k]) }

# ---------------------------------------------------------------- build the profile block
function ConvertTo-PsLiteral([string]$s) { "'" + ($s -replace "'", "''") + "'" }
$envLines = ($envs.Keys | ForEach-Object { "    {0} = {1}" -f $_, (ConvertTo-PsLiteral $envs[$_]) }) -join "`r`n"
$flagLit  = ConvertTo-PsLiteral $Flag
$model    = if ($envs.Contains("ANTHROPIC_MODEL")) { $envs["ANTHROPIC_MODEL"] } else { "strata" }
$label    = ConvertTo-PsLiteral ("[STRATA MODE] Claude Code -> {0} @ {1}" -f $model, $envs["ANTHROPIC_BASE_URL"])

$block = @"
$begin
# Written by install.ps1 (claude-code-strata). Re-run it after changing the Strata model.
`$global:StrataClaudeFlag = $flagLit
`$global:StrataClaudeEnv = [ordered]@{
$envLines
}
# Keep an existing claude function (another mode switch) for calls without the flag.
if ((Test-Path Function:\claude) -and (`${function:claude}.ToString() -notmatch 'StrataClaudeEnv')) {
    `$global:StrataClaudePrev = `${function:claude}
}
function global:claude {
    if (`$args.Count -gt 0 -and `$args[0] -eq `$global:StrataClaudeFlag) {
        `$rest = @()
        if (`$args.Count -gt 1) { `$rest = `$args[1..(`$args.Count - 1)] }
        `$names = @(`$global:StrataClaudeEnv.Keys) + 'ANTHROPIC_API_KEY'
        `$saved = @{}
        foreach (`$k in `$names) { `$saved[`$k] = [Environment]::GetEnvironmentVariable(`$k, 'Process') }
        Write-Host $label -ForegroundColor Magenta
        try {
            # An API key would win over the local token: hide it for this run.
            [Environment]::SetEnvironmentVariable('ANTHROPIC_API_KEY', `$null, 'Process')
            foreach (`$k in `$global:StrataClaudeEnv.Keys) {
                [Environment]::SetEnvironmentVariable(`$k, `$global:StrataClaudeEnv[`$k], 'Process')
            }
            `$exe = Get-Command claude -CommandType ExternalScript, Application -ErrorAction Stop | Select-Object -First 1
            & `$exe.Source @rest
        }
        finally {
            foreach (`$k in `$saved.Keys) { [Environment]::SetEnvironmentVariable(`$k, `$saved[`$k], 'Process') }
        }
    }
    elseif (`$global:StrataClaudePrev) {
        & `$global:StrataClaudePrev @args
    }
    else {
        `$exe = Get-Command claude -CommandType ExternalScript, Application -ErrorAction Stop | Select-Object -First 1
        & `$exe.Source @args
    }
}
$end
"@

$text = Remove-Block (Get-ProfileText $ProfilePath)
Save-Profile $ProfilePath ($text.TrimEnd() + "`r`n`r`n" + $block)
Write-Host "Installed '$Flag' into $ProfilePath" -ForegroundColor Green

# ---------------------------------------------------------------- optional: Strata server default
if ($ServerDefaults) {
    $defaultsPath = Join-Path $env:APPDATA "Strata\run-defaults.json"
    $obj = [pscustomobject]@{}
    if (Test-Path -LiteralPath $defaultsPath) {
        Copy-Item -LiteralPath $defaultsPath -Destination ("$defaultsPath.bak-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
        $raw = [IO.File]::ReadAllText($defaultsPath)
        if ($raw.Trim()) { $obj = $raw | ConvertFrom-Json }
    }
    $obj | Add-Member -NotePropertyName anthropic_thinking -NotePropertyValue "on_request" -Force
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $defaultsPath) | Out-Null
    [IO.File]::WriteAllText($defaultsPath, ($obj | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding $false))
    Write-Host "Set anthropic_thinking=on_request in $defaultsPath" -ForegroundColor Green
    Write-Host "  It applies at the next start: strata launch --stop, then strata launch ..." -ForegroundColor DarkGray
}

# ---------------------------------------------------------------- optional: test
if ($Check) {
    . $ProfilePath
    Write-Host "Test prompt through claude $Flag ..." -ForegroundColor Cyan
    claude $Flag -p "Reply with exactly: STRATA OK"
}
else {
    Write-Host "Open a new PowerShell window (or run: . `$PROFILE), then: claude $Flag" -ForegroundColor Cyan
}
