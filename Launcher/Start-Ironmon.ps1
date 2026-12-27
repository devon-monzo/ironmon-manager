# Launches BizHawk with the Ironmon Tracker running.
#   -Profile "<name>"  switch the tracker to that New Run profile first, then load its current ROM
#   -Rom "<path>"      load a specific ROM (keeps whatever profile is active)
#   no arguments       load the active profile's current ROM
param([string]$Profile, [string]$Rom)

$ErrorActionPreference = 'Stop'
$base     = Split-Path $PSScriptRoot   # the Pokemon folder (this script lives in Pokemon\Launcher)
$emu      = Join-Path $base 'BizHawk-2.11-win-x64\EmuHawk.exe'
$kitCfg   = Join-Path $PSScriptRoot 'kit.json'   # written by the kit's Setup: BizHawk can live anywhere
if (Test-Path $kitCfg) { $emu = (Get-Content $kitCfg -Raw | ConvertFrom-Json).EmuHawk }
$jre      = Join-Path $base 'Java\bin'   # the kit's own Java, if Setup installed one; the tracker's New Run finds it through PATH
if (Test-Path -LiteralPath $jre) { $env:Path = "$jre;$env:Path" }
$tracker  = Join-Path $base 'IronmonTracker'
$lua      = Join-Path $tracker 'Ironmon-Tracker.lua'
$iniPath  = Join-Path $tracker 'Settings.ini'
$profPath = Join-Path $tracker 'ironmon_tracker\NewRunProfiles.json'

function Fail($msg) {
    Add-Type -AssemblyName PresentationFramework
    [System.Windows.MessageBox]::Show($msg, 'Ironmon launcher') | Out-Null
    exit 1
}

if (Get-Process EmuHawk -ErrorAction SilentlyContinue) {
    Fail "BizHawk is already running. Close it first (the tracker saves its settings on exit and would undo the profile switch)."
}

$profiles = (Get-Content $profPath -Raw | ConvertFrom-Json).PSObject.Properties.Value
$ini = [IO.File]::ReadAllText($iniPath)

if ($Profile) {
    $p = $profiles | Where-Object { $_.Name -eq $Profile }
    if (-not $p) { Fail "No tracker profile named '$Profile'. Profiles: $(($profiles.Name) -join ', ')" }
    # Do what the tracker does when you pick a profile in its menu (QuickloadScreen.setActiveProfile):
    # the New Run generator and the attempts counter read these settings, not the profile itself.
    $gen = $p.Mode -eq 'Generate'
    $values = [ordered]@{
        'Active_Profile'         = $p.GUID
        'Generate_ROM_each_time' = $gen.ToString().ToLower()
        'Use_premade_ROMs'       = (-not $gen).ToString().ToLower()
        'ROMs_Folder'            = $(if ($gen) { '' } else { $p.Paths.RomsFolder })
        'Randomizer_JAR'         = $(if ($gen) { $p.Paths.Jar } else { '' })
        'Source_ROM'             = $(if ($gen) { $p.Paths.Rom } else { '' })
        'Settings_File'          = $(if ($gen) { $p.Paths.Settings } else { '' })
    }
    if ($p.GameOverCondition) { $values['Game_Over_condition'] = $p.GameOverCondition }
    foreach ($k in $values.Keys) {
        $v = [string]$values[$k]
        $ini = [regex]::Replace($ini, "(?m)^$k=[^\r\n]*", { param($m) "$k=$v" })
    }
    [IO.File]::WriteAllText($iniPath, $ini)   # keeps UTF-8 without BOM, original line endings

    # The counter comes from "<settings file name> Attempts.txt"; start a new profile at its own count (0)
    if ($gen) {
        $attempts = Join-Path $tracker ("{0} Attempts.txt" -f [IO.Path]::GetFileNameWithoutExtension($p.Paths.Settings))
        if (-not (Test-Path -LiteralPath $attempts)) { [IO.File]::WriteAllText($attempts, [string][int]$p.AttemptsCount) }
    }
} else {
    $guid = [regex]::Match($ini, '(?m)^Active_Profile=(\S*)').Groups[1].Value
    $p = $profiles | Where-Object { $_.GUID -eq $guid }
}

# Run History (Tools\RunHistory.lua) is a tracker extension: put the current one in place and switch it on once.
# Switched off in the tracker's settings it stays off. Never a reason not to play.
try {
    $ext = Join-Path $tracker 'extensions'
    New-Item -ItemType Directory -Force $ext | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Tools\RunHistory.lua') $ext -Force
    if ($ini -notmatch '(?m)^RunHistory=') {
        $ini = if ($ini -match '(?m)^\[extensions\]') { [regex]::Replace($ini, '(?m)^\[extensions\][^\r\n]*', "[extensions]`r`nRunHistory=true") }
               else { $ini.TrimEnd() + "`r`n`r`n[extensions]`r`nRunHistory=true`r`n" }
        [IO.File]::WriteAllText($iniPath, $ini)
    }
} catch {}

if (-not $Rom) {
    if ($p -and $p.Paths.CurrentRom -and (Test-Path -LiteralPath $p.Paths.CurrentRom)) { $Rom = $p.Paths.CurrentRom }
    elseif ($p -and $p.Paths.Rom -and (Test-Path -LiteralPath $p.Paths.Rom))          { $Rom = $p.Paths.Rom }
    else { Fail "Couldn't find a ROM for profile '$($p.Name)'. Check its paths in the tracker (gear icon -> New Run)." }
}

Start-Process -FilePath $emu -WorkingDirectory (Split-Path $emu) -ArgumentList "--lua=`"$lua`"", "`"$Rom`""
