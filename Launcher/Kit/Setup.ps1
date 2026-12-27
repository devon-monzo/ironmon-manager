# Ironmon Kit setup. Double-click Setup.bat. Safe to run again any time.
# Walks you through each step, waits for you to do it, checks it, then makes the profiles and desktop shortcuts.
param([string]$Desktop = [Environment]::GetFolderPath('Desktop'))   # -Desktop only for testing
$ErrorActionPreference = 'Stop'

$root    = $PSScriptRoot
$tracker = Join-Path $root 'IronmonTracker'
$rs      = Join-Path $root 'Randomizer Settings'
$roms    = Join-Path $root 'ROMs'
$patches = Join-Path $root 'Patches'
$tools   = Join-Path $root 'Launcher\Tools'
$icons   = Join-Path $root 'Launcher\Icons'
$jar     = Join-Path $root 'PokeRandoZX-v4_6_1\PokeRandoZX.jar'
$kitCfg  = Join-Path $root 'Launcher\kit.json'
$bhDir   = Join-Path $root 'BizHawk-2.11-win-x64'

function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }
function Done { Read-Host "`nPress Enter to close" | Out-Null; exit }
function Fail($m) { Say "`n$m" Red; Done }
function Sha1($f) { (Get-FileHash -LiteralPath $f -Algorithm SHA1).Hash.ToLower() }
function RefreshPath { $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') }
function Invoke-Java { $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { & java.exe @args 2>&1 | Out-String } finally { $ErrorActionPreference = $old } }

# Shows what to do, waits for Enter, re-checks; repeats until the check passes (or the user skips, if allowed)
function Step($title, [string[]]$todo, [scriptblock]$check, [string]$open, [switch]$canSkip) {
    if (& $check) { Say "  OK  $title" Green; return $true }
    while ($true) {
        Say "`n=== $title ===" Cyan
        $todo | ForEach-Object { Say "  $_" White }
        $keys = 'Press Enter when you have done this'
        if ($open)    { $keys += ', O to open it for you' }
        if ($canSkip) { $keys += ', S to skip' }
        $k = Read-Host "`n$keys"
        if ($open -and $k -match '^[oO]') { Start-Process $open; continue }
        if ($canSkip -and $k -match '^[sS]') { Say "  Skipped: $title" Yellow; return $false }
        if (& $check) { Say "  OK  $title" Green; return $true }
        Say "  That didn't work yet - check the steps above and try again." Yellow
    }
}

Get-ChildItem -LiteralPath $root -Recurse -File | Unblock-File -ErrorAction SilentlyContinue   # files from a downloaded zip
Say "Ironmon Kit setup`nThis folder: $root`n" Cyan
if ($root -match '\\Temp\\|\.zip\\') { Fail "It looks like Setup is running from inside the zip.`nRight-click the zip -> Extract All..., then run Setup.bat from the extracted folder." }

Step 'BizHawk is closed' @('Close BizHawk (EmuHawk) if it is open.') { -not (Get-Process EmuHawk -ErrorAction SilentlyContinue) } | Out-Null

# --- Programs ---------------------------------------------------------------------------------
Step 'Java installed (the randomizer needs it)' @(
    '1. Go to: https://adoptium.net/temurin/releases/?os=windows&package=jre'
    '2. Download the Windows x64 JRE ".msi" and run it (the default options are fine).'
) { RefreshPath; [bool](Get-Command java.exe -ErrorAction SilentlyContinue) } 'https://adoptium.net/temurin/releases/?os=windows&package=jre' | Out-Null

Step '.NET Framework 4.8 installed (BizHawk needs it)' @(
    'Windows 10/11 normally has this already.'
    '1. Go to: https://dotnet.microsoft.com/download/dotnet-framework/net48'
    '2. Download "Runtime", install it, and restart your PC if it asks. Then run Setup again.'
) { $r = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -ErrorAction SilentlyContinue).Release; $r -ge 528040 } 'https://dotnet.microsoft.com/download/dotnet-framework/net48' | Out-Null

Step 'Visual C++ Redistributable installed (BizHawk needs it)' @(
    '1. Download: https://aka.ms/vs/17/release/vc_redist.x64.exe'
    '2. Run VC_redist.x64.exe and click Install.'
) { $v = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' -ErrorAction SilentlyContinue; $v -and $v.Installed -eq 1 } 'https://aka.ms/vs/17/release/vc_redist.x64.exe' | Out-Null

function FindEmu {
    if (Test-Path $kitCfg) { $e = (Get-Content $kitCfg -Raw | ConvertFrom-Json).EmuHawk; if ($e -and (Test-Path -LiteralPath $e)) { return $e } }
    foreach ($dir in @($root, (Split-Path $root), [Environment]::GetFolderPath('Desktop'), (Join-Path $env:USERPROFILE 'Downloads'), $env:USERPROFILE, 'C:\')) {
        $hit = Get-ChildItem -LiteralPath $dir -Directory -Filter 'BizHawk*' -ErrorAction SilentlyContinue | ForEach-Object {
                   $_.FullName; Get-ChildItem -LiteralPath $_.FullName -Directory -ErrorAction SilentlyContinue | ForEach-Object FullName } |
               ForEach-Object { Join-Path $_ 'EmuHawk.exe' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        if ($hit) { return $hit }
    }
}
New-Item -ItemType Directory -Force $bhDir | Out-Null
Step 'BizHawk 2.11 (the emulator)' @(
    '1. Go to: https://github.com/TASEmulators/BizHawk/releases/tag/2.11'
    '2. Under "Assets", download  BizHawk-2.11-win-x64.zip'
    '3. Right-click it -> Extract All... and extract it INTO this folder:'
    "      $bhDir"
    "   so that this file exists:  $bhDir\EmuHawk.exe"
    '   (Already have BizHawk somewhere else? Copy its folder there instead.)'
) { $script:emu = FindEmu; [bool]$script:emu } 'https://github.com/TASEmulators/BizHawk/releases/tag/2.11' | Out-Null
@{ EmuHawk = $emu } | ConvertTo-Json | Set-Content -LiteralPath $kitCfg -Encoding UTF8
Say "      using $emu"

# --- ROMs ---------------------------------------------------------------------------------------
$frPatch = Get-ChildItem -LiteralPath $patches -Filter 'FireRed*' -File -ErrorAction SilentlyContinue | Select-Object -First 1
$emPatch = Get-ChildItem -LiteralPath $patches -Filter 'Emerald*' -File -ErrorAction SilentlyContinue | Select-Object -First 1
$games = @(
    @{ Game = 'FireRed'; Out = 'FireRed 4 Dev patched.gba';       Sha = '1096c9f2d53e7e2d3a84a8c17f900c665e69d683'; Patch = $frPatch
       Need = $(if ($frPatch) { 'Pokemon FireRed (USA) v1.1, or one already "4 Dev" patched' } else { 'Pokemon FireRed with the "4 Dev" patch already applied' }) },
    @{ Game = 'Emerald'; Out = 'Pokemon - Emerald (patched).gba'; Sha = '4fc4b1b0a3ce70d3b5dc08e2bf6fbe2da1dec6e4'; Patch = $emPatch
       Need = 'Pokemon Emerald (USA, Europe), or one already Faster Emerald patched' }
)
New-Item -ItemType Directory -Force $roms | Out-Null
# Looks at every .gba in ROMs\: keeps the ones that are already right, patches clean ones, ignores the rest
function SortRoms {
    foreach ($g in $games) {
        $out = Join-Path $roms $g.Out
        if ((Test-Path -LiteralPath $out) -and (Sha1 $out) -eq $g.Sha) { continue }
        foreach ($f in Get-ChildItem -LiteralPath $roms -Filter *.gba -File) {
            if ($f.FullName -eq $out) { continue }
            if ((Sha1 $f.FullName) -eq $g.Sha) { Copy-Item -LiteralPath $f.FullName $out -Force; break }
            if ($g.Patch) {
                Invoke-Java -cp $tools PatchTool apply $g.Patch.FullName $f.FullName $out | Out-Null
                if ((Test-Path -LiteralPath $out) -and (Sha1 $out) -eq $g.Sha) { Say "      patched $($f.Name) -> $($g.Out)"; break }
                Remove-Item -LiteralPath $out -ErrorAction SilentlyContinue
            }
        }
    }
    $script:ready = @{}
    foreach ($g in $games) { $o = Join-Path $roms $g.Out; if ((Test-Path -LiteralPath $o) -and (Sha1 $o) -eq $g.Sha) { $script:ready[$g.Game] = $o } }
}
SortRoms
foreach ($g in $games) {
    Step "$($g.Game) ROM" @(
        "Put your own copy of $($g.Game) in this folder (any file name ending in .gba):"
        "      $roms"
        "Needed: $($g.Need)."
        $(if ($g.Patch) { 'Setup checks it and patches it for you.' } else { 'Setup checks it is the right one.' }) + ' (See "Getting your ROMs" in README.txt.)'
    ) { SortRoms; $script:ready.ContainsKey($g.Game) } $roms -canSkip | Out-Null
}
if ($ready.Count -eq 0) { Fail 'No ROMs are set up, so there is nothing to play yet. Run Setup again once they are in the ROMs folder.' }

# --- Profiles, first ROMs, shortcuts -------------------------------------------------------------
Say "`nCreating tracker profiles..." Cyan
$profiles = @(@(
    @{ Name = 'FireRed Kaizo 30'; Game = 'FireRed'; Version = 'firered'; Over = 'LeadPokemonFaints' },
    @{ Name = 'FireRed Kaizo 50'; Game = 'FireRed'; Version = 'firered'; Over = 'LeadPokemonFaints' },
    @{ Name = 'Emerald Kaizo 50'; Game = 'Emerald'; Version = 'emerald'; Over = 'LeadPokemonFaints' },
    @{ Name = 'Emerald Nuzlocke'; Game = 'Emerald'; Version = 'emerald'; Over = 'EntirePartyFaints' }
) | Where-Object { $ready.ContainsKey($_.Game) })
$profFile = Join-Path $tracker 'ironmon_tracker\NewRunProfiles.json'
$existing = @{}
if (Test-Path $profFile) { (Get-Content $profFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $existing[$_.Value.Name] = $_.Value } }
$json = [ordered]@{}
foreach ($p in $profiles) {
    $old  = $existing[$p.Name]
    $guid = if ($old) { $old.GUID } else { [guid]::NewGuid().ToString() }
    $json[$guid] = [ordered]@{
        Name = $p.Name; GameVersion = $p.Version; AttemptsCount = $(if ($old) { [int]$old.AttemptsCount } else { 0 })
        GameOverCondition = $p.Over; LastUsedDate = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); GUID = $guid; Mode = 'Generate'
        Paths = [ordered]@{
            GachaMon   = Join-Path $tracker "gachamon\$($p.Name) RecentGachaMons.gccg"
            Settings   = Join-Path $rs "$($p.Name).rnqs"
            Tdat       = Join-Path $tracker "tracker_notes\$($p.Name).tdat"
            Rom        = $ready[$p.Game]
            CurrentRom = Join-Path $tracker "$($p.Name) AutoRandomized.gba"
            Jar        = $jar
        }
    }
    $p.Guid = $guid
}
[IO.File]::WriteAllText($profFile, ($json | ConvertTo-Json -Depth 5 -Compress))
$ini = Join-Path $tracker 'Settings.ini'
$first = $json[$profiles[0].Guid]
$text = [IO.File]::ReadAllText($ini)
$values = [ordered]@{ Active_Profile = $first.GUID; Settings_File = $first.Paths.Settings; Source_ROM = $first.Paths.Rom
                      Randomizer_JAR = $jar; ROMs_Folder = ''; Generate_ROM_each_time = 'true'; Use_premade_ROMs = 'false'; Game_Over_condition = $first.GameOverCondition }
foreach ($k in $values.Keys) { $v = [string]$values[$k]; $text = [regex]::Replace($text, "(?m)^$k=[^\r\n]*", { param($m) "$k=$v" }) }
[IO.File]::WriteAllText($ini, $text)

Say 'Making the first randomized game for each profile (10-20 seconds each)...' Cyan
foreach ($p in $profiles) {
    $q = $json[$p.Guid]
    if (Test-Path -LiteralPath $q.Paths.CurrentRom) { Say "  OK  $($p.Name) (already had one)" Green; continue }
    $res = Invoke-Java -Xmx4608M -jar $jar cli -s $q.Paths.Settings -i $q.Paths.Rom -o $q.Paths.CurrentRom -l
    if ($res -notmatch 'Randomized successfully') { Fail "Randomizing $($p.Name) failed:`n$res" }
    $att = Join-Path $tracker "$($p.Name) Attempts.txt"
    if (-not (Test-Path -LiteralPath $att)) { [IO.File]::WriteAllText($att, '0') }
    Say "  OK  $($p.Name)" Green
}

Say 'Putting shortcuts on your desktop...' Cyan
$sh = New-Object -ComObject WScript.Shell
foreach ($p in $profiles) {
    $s = $sh.CreateShortcut((Join-Path $Desktop "$($p.Name).lnk"))
    $s.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $s.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$root\Launcher\Start-Ironmon.ps1`" -Profile `"$($p.Name)`""
    $s.WorkingDirectory = $root; $s.IconLocation = (Join-Path $icons "$($p.Name).ico") + ',0'; $s.WindowStyle = 7
    $s.Description = "BizHawk + Ironmon Tracker ($($p.Name))"; $s.Save()
    Say "  OK  $($p.Name)" Green
}
$skipped = $games | Where-Object { -not $ready.ContainsKey($_.Game) } | ForEach-Object Game
if ($skipped) { Say "`nSkipped: $($skipped -join ', '). Put the ROM in $roms and run Setup again to add it." Yellow }
Say "`nAll set! Double-click a shortcut on your desktop to play. Close BizHawk before switching to another one." Green
Done
