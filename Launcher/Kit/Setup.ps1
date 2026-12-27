# Ironmon Kit setup. Double-click Setup.bat. Safe to run again any time (add/remove games, repair, after moving the folder).
# Installs what's missing, patches your clean ROMs, then makes the tracker profiles and desktop shortcuts you pick.
# Games, run types and patches are listed in Launcher\catalog.json.
param(
    [string[]]$Select,      # shortcut names, e.g. -Select 'FireRed Kaizo 30','Emerald Nuzlocke'  (skips the menus)
    [switch]$Separate,      # don't look for a kit that is already set up; make this folder one of its own
    [switch]$Yes,           # never ask: install what's missing, stop with an error if something can't be done
    [string]$Desktop = [Environment]::GetFolderPath('Desktop')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Launcher\Common.ps1')

# Pinned downloads: the versions the kit was tested with, checked against the publishers' SHA-256
$bizhawk = @{ Page = 'https://github.com/TASEmulators/BizHawk/releases/tag/2.11'
              Url  = 'https://github.com/TASEmulators/BizHawk/releases/download/2.11/BizHawk-2.11-win-x64.zip'
              Sha256 = '722b5aac5e1d89f890b2875b0150f4a86f5762d211f7cd47029cac70434955c0' }
$jre     = @{ Page = 'https://adoptium.net/temurin/releases/?os=windows&package=jre&version=8'
              Url  = 'https://github.com/adoptium/temurin8-binaries/releases/download/jdk8u514-b01/OpenJDK8U-jre_x64_windows_hotspot_8u514b01.zip'
              Sha256 = '24c1162da5716dc261a57544a9a97ab302f5b3bd425ebea68769a39a29af3efe' }
$rando   = @{ Page = 'https://github.com/Ajarmar/universal-pokemon-randomizer-zx/releases/tag/v4.6.1'
              Url  = 'https://github.com/Ajarmar/universal-pokemon-randomizer-zx/releases/download/v4.6.1/PokeRandoZX-v4_6_1.zip'
              Sha256 = '26051fe8a6665ea0582dfcd4d1c3e4889da42a2f731f5fc530fff0cb691a43fd' }
# The tracker is the exception: Setup gets the newest release. This one is the fallback if GitHub can't say what the newest is.
$trackerPin = @{ Version = [version]'9.4.0'; Page = 'https://github.com/besteon/Ironmon-Tracker/releases/latest'
              Url  = 'https://github.com/besteon/Ironmon-Tracker/releases/download/v9.4.0/Ironmon-Tracker.zip'
              Sha256 = '7b22dc7a2802e8a2138df046e126730a7195f6d87638d9cfbd02d3160b6899f8' }
$vcredist = 'https://aka.ms/vs/17/release/vc_redist.x64.exe'

function Done($code = 0) { if (-not $Yes) { Read-Host "`nPress Enter to close" | Out-Null }; try { Stop-Transcript | Out-Null } catch {}; exit $code }
function Fail($m) { Say "`n$m" Red; Say "(Details are in $root\Setup.log)"; Done 1 }
# Unpacks next to the destination first, so an interrupted run never leaves a half-filled folder behind
function InstallZip($src, $dest, $exe) {
    $zip = Download $src.Url $src.Sha256
    $tmp = "$dest.unpacking"
    try {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $tmp)
        $from = $tmp
        if (-not (Test-Path -LiteralPath (Join-Path $from $exe))) { $from = (Get-ChildItem -LiteralPath $tmp -Directory | Select-Object -First 1).FullName }
        if (-not $from -or -not (Test-Path -LiteralPath (Join-Path $from $exe))) { throw "$exe is not in the download" }
        if (Test-Path -LiteralPath $dest) {
            if (Get-ChildItem -LiteralPath $dest -Force) { throw "$dest already has files in it; move them away first" }
            Remove-Item -LiteralPath $dest
        }
        Move-Item -LiteralPath $from $dest
    } finally {
        Remove-Item -LiteralPath $zip -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    }
}

if ($root -match '\\Temp\\.*\.zip|\.zip\\') { Fail "It looks like Setup is running from inside the zip.`nRight-click the zip -> Extract All..., then run Setup.bat from the extracted folder." }
try { Start-Transcript -LiteralPath (Join-Path $root 'Setup.log') -Force | Out-Null } catch {}
trap { Fail "Something went wrong: $($_.Exception.Message)`n$($_.InvocationInfo.PositionMessage)" }
Get-ChildItem -LiteralPath $root -Recurse -File | Unblock-File -ErrorAction SilentlyContinue   # files from a downloaded zip
Say "Ironmon Kit setup`nThis folder: $root" Cyan
if ($root -match '[^\x20-\x7E]') { Say "Warning: this folder's path has accented or non-English characters, which the tracker can't always handle.`nIf New Run fails, move the kit somewhere like C:\Ironmon Kit and run Setup again." Yellow }

# --- Already have a kit? ------------------------------------------------------------------------
# A newly extracted zip updates the kit that is already there, so profiles, attempts and saves carry on.
function KitVersion($dir) { $f = Join-Path $dir 'Launcher\version.txt'; if (Test-Path -LiteralPath $f) { [version]([IO.File]::ReadAllText($f).Trim()) } else { [version]'0.0' } }
function IsSetUp($dir) { (Test-Path -LiteralPath (Join-Path $dir 'Launcher\Start-Ironmon.ps1')) -and (Test-Path -LiteralPath (Join-Path $dir 'IronmonTracker\ironmon_tracker\NewRunProfiles.json')) }
function OtherKits {
    $try = @(Get-ChildItem -LiteralPath $Desktop -Filter *.lnk -File -ErrorAction SilentlyContinue | ForEach-Object { ShortcutKit $_.FullName })
    $dirs = @((Split-Path $root), (Split-Path (Split-Path $root)), $Desktop, [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'), (Join-Path $env:USERPROFILE 'Downloads'), $env:USERPROFILE)
    foreach ($d in [IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady }) { $dirs += $d.Name, (Join-Path $d.Name 'Games') }
    foreach ($dir in $dirs | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique) {
        # "Extract All" often puts the kit one folder deeper: Ironmon-Kit (1)\Ironmon Kit
        $try += @(Get-ChildItem -LiteralPath $dir -Directory -Filter '*Ironmon*' -ErrorAction SilentlyContinue | ForEach-Object {
            $_.FullName; Get-ChildItem -LiteralPath $_.FullName -Directory -Filter '*Ironmon*' -ErrorAction SilentlyContinue | ForEach-Object FullName })
    }
    # Not the project folder the kit is built from: its files are the originals
    $try | Where-Object { $_ -and $_ -ne $root -and (IsSetUp $_) -and -not (Test-Path -LiteralPath (Join-Path $_ 'Launcher\Build-Kit.ps1')) } | Sort-Object -Unique
}
# Copies only the kit's own files that are new or different. Nothing else in the other folder is touched.
function UpdateKit($to) {
    $mine = @('Setup.ps1', 'Setup.bat', 'README.txt' | ForEach-Object { Get-Item -LiteralPath (Join-Path $root $_) }) +
            @(Get-ChildItem -LiteralPath (Join-Path $root 'Launcher') -Recurse -File | Where-Object Name -ne 'kit.json') +
            @(Get-ChildItem -LiteralPath $rs -Filter '* Ironmon *.rnqs' -File)
    if (Test-Path -LiteralPath $clean) { $mine += @(Get-ChildItem -LiteralPath $clean -File) }    # ROMs you already put in the new folder
    $n = 0
    foreach ($f in $mine) {
        $dest = Join-Path $to $f.FullName.Substring($root.Length + 1)
        if ((Test-Path -LiteralPath $dest) -and (Sha1 $dest) -eq (Sha1 $f.FullName)) { continue }
        New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
        Copy-Item -LiteralPath $f.FullName $dest -Force; $n++
    }
    $n
}
if (-not $Separate -and -not (IsSetUp $root)) {
    $kits = @(OtherKits)
    $use = $null
    if ($Yes -and $kits.Count -gt 1) { Fail "There is more than one kit already:`n  $($kits -join "`n  ")`nRun Setup.bat in the one you want to update, or use -Separate." }
    if ($kits -and $Yes) { $use = $kits[0] }
    while ($kits -and -not $use) {
        Say "`n=== You already have an Ironmon Kit ===" Cyan
        for ($i = 0; $i -lt $kits.Count; $i++) { $v = KitVersion $kits[$i]; Say ('   {0,2}. {1}   ({2})' -f ($i + 1), $kits[$i], $(if ($v -gt [version]'0.0') { "version $v" } else { 'before version 1.3' })) White }
        Say "  Updating keeps its profiles, attempts, saves and ROMs, and only changes what is out of date." White
        $k = (Read-Host "`nPress Enter to update number 1, type another number, or N to set up this folder as a separate kit").Trim()
        if ($k -match '^[nN]') { break }
        if ($k -eq '') { $k = '1' }
        $x = 0
        if ([int]::TryParse($k, [ref]$x) -and $x -ge 1 -and $x -le $kits.Count) { $use = $kits[$x - 1] } else { Say "  Didn't understand '$k'." Yellow }
    }
    if ($use) {
        if ((KitVersion $use) -gt (KitVersion $root)) { Say "`n  The kit in $use is newer than this one, so its files stay as they are." Yellow }
        else { $n = UpdateKit $use; Say "`n  OK  $use`n      $(if ($n) { "$n file(s) updated" } else { 'its files were already up to date' })" Green }
        Say "  Continuing there. You can delete this folder afterwards: $root" White
        $more = @('-Desktop', $Desktop); if ($Yes) { $more += '-Yes' }; if ($Select) { $more += '-Select', ($Select -join ',') }
        try { Stop-Transcript | Out-Null } catch {}
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $use 'Setup.ps1') @more
        exit $LASTEXITCODE
    }
}

# --- What do you want to play? ------------------------------------------------------------------
$cfg = if (Test-Path -LiteralPath $kitCfg) { Get-Content -LiteralPath $kitCfg -Raw | ConvertFrom-Json }
$existing = @(ReadProfiles)

$all = @(foreach ($g in $catalog.games) { foreach ($t in $catalog.runTypes) {
    [pscustomobject]@{ Name = "$($g.name) $($t.name)"; About = $t.about; On = $false; Group = $g.name; Game = $g; Over = $t.over; Spec = (SpecFor $g $t.name) }
} }
# Profiles made with the Manager: listed too, so a moved or shared folder can be repaired
foreach ($e in $existing) {
    $g = $catalog.games | Where-Object version -eq $e.GameVersion | Select-Object -First 1
    $official = $g -and (@($catalog.runTypes | ForEach-Object { "$($g.name) $($_.name)" }) -contains $e.Name)
    if ($g -and -not $official -and (Test-Path -LiteralPath (Join-Path $rs "$($e.Name).rnqs"))) {
        [pscustomobject]@{ Name = $e.Name; About = 'your own'; On = $false; Group = $g.name; Game = $g; Over = $e.GameOverCondition; Spec = (OwnSpec $g $e) }
    }
})
$all = @($catalog.games | ForEach-Object { $n = $_.name; $all | Where-Object Group -eq $n })
# Tick what was picked last time; kits from before the menu existed: the profiles they made; first time: the defaults
$before = @(if ($cfg -and $cfg.Selected) { $cfg.Selected } else { $existing | ForEach-Object Name | Where-Object { $all.Name -contains $_ } })
$ticked = if ($before) { $before } else { $catalog.defaults }
if ($Select) {
    $Select = @($Select | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $unknown = $Select | Where-Object { $all.Name -notcontains $_ }
    if ($unknown) { Fail "Unknown: $($unknown -join ', ')`nChoose from: $($all.Name -join ', ')" }
    $ticked = $Select
}
foreach ($a in $all) { $a.On = $ticked -contains $a.Name }
if ($Select -or $Yes) { $chosen = @($all | Where-Object On) }
else {
    $gameItems = @($catalog.games | ForEach-Object { $n = $_.name; [pscustomobject]@{ Name = $n; About = "you need a clean ROM: $($_.needs)"; On = [bool]($all | Where-Object { $_.On -and $_.Group -eq $n }); Group = '' } })
    $gameNames = @(Menu 'Which games?' $gameItems | ForEach-Object Name)
    $chosen = @(Menu 'Which shortcuts?' @($all | Where-Object { $gameNames -contains $_.Group }))
}
Say "`nSetting up: $($chosen.Name -join ', ')`n" Cyan

Step 'BizHawk is closed' @('Close BizHawk (EmuHawk) if it is open.') { -not (Get-Process EmuHawk -ErrorAction SilentlyContinue) } | Out-Null

# --- Programs ---------------------------------------------------------------------------------
# The launcher puts <kit>\Java first on PATH too, so the tracker's New Run finds the same Java
Step 'Java (the randomizer needs it)' @(
    "1. Go to: $($jre.Page)"
    '2. Download the Windows x64 JRE ".msi" and run it (the default options are fine).'
) {
    UseJava
    [bool](Get-Command java.exe -ErrorAction SilentlyContinue) -and (Invoke-Java -version) -match '64-Bit'    # 32-bit Java can't give the randomizer enough memory
} $jre.Page -auto { InstallZip $jre $javaDir 'bin\java.exe' } -autoText 'Downloads Java (about 40 MB) into this kit''s own folder. Nothing is installed on your PC.' | Out-Null

Step '.NET Framework 4.8 (BizHawk needs it)' @(
    'Windows 10/11 normally has this already.'
    '1. Go to: https://dotnet.microsoft.com/download/dotnet-framework/net48'
    '2. Download "Runtime", install it, and restart your PC if it asks. Then run Setup again.'
) { $r = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -ErrorAction SilentlyContinue).Release; $r -ge 528040 } 'https://dotnet.microsoft.com/download/dotnet-framework/net48' | Out-Null

Step 'Visual C++ Redistributable (BizHawk needs it)' @(
    "1. Download: $vcredist"
    '2. Run VC_redist.x64.exe and click Install.'
) { $v = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' -ErrorAction SilentlyContinue; $v -and $v.Installed -eq 1 } $vcredist -auto {
    $exe = Download $vcredist
    try {
        # This link always serves the newest version, so check Microsoft's signature instead of a fixed checksum
        $sig = Get-AuthenticodeSignature -LiteralPath $exe
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') { throw 'the download is not signed by Microsoft' }
        Start-Process -FilePath $exe -ArgumentList '/install', '/passive', '/norestart' -Verb RunAs -Wait
    } finally { Remove-Item -LiteralPath $exe -ErrorAction SilentlyContinue }
} -autoText 'Downloads and runs Microsoft''s installer. Windows will ask for permission: click Yes.' | Out-Null

# Every BizHawk on this PC we can find, best first: this kit's own, then newest version
function FindEmus {
    $try = @(Join-Path $bhDir 'EmuHawk.exe') + @(Get-Process EmuHawk -ErrorAction SilentlyContinue | ForEach-Object Path)
    # Windows remembers each program that was ever started, so this finds it in any folder, on any drive
    foreach ($key in 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache',
                     'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Compatibility Assistant\Store') {
        $try += @((Get-Item $key -ErrorAction SilentlyContinue).Property | Where-Object { $_ -match '^(.+\\EmuHawk\.exe)' } | ForEach-Object { $_ -replace '(?i)(\\EmuHawk\.exe).*$', '$1' })
    }
    # Never started yet: look for a BizHawk folder in the usual places, on every drive
    $dirs = @($root, (Split-Path $root), [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'), (Join-Path $env:USERPROFILE 'Downloads'), $env:USERPROFILE, $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA)
    foreach ($d in [IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady }) { $dirs += $d.Name, (Join-Path $d.Name 'Games'), (Join-Path $d.Name 'Emulators') }
    foreach ($dir in $dirs | Where-Object { $_ -and (Test-Path -LiteralPath $_) }) {
        $try += @(Get-ChildItem -LiteralPath $dir -Directory -Filter '*BizHawk*' -ErrorAction SilentlyContinue | ForEach-Object {
            $_.FullName; Get-ChildItem -LiteralPath $_.FullName -Directory -ErrorAction SilentlyContinue | ForEach-Object FullName } | ForEach-Object { Join-Path $_ 'EmuHawk.exe' })
    }
    $try | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Sort-Object -Unique | ForEach-Object {
        [pscustomobject]@{ Path = $_; Version = EmuVersion $_; Own = $_ -like "$root\*" }
    } | Sort-Object @{ e = 'Own'; Descending = $true }, @{ e = 'Version'; Descending = $true }
}
function EmuVersion($exe) { $v = (Get-Item -LiteralPath $exe).VersionInfo; [version]('{0}.{1}.{2}' -f $v.FileMajorPart, $v.FileMinorPart, $v.FileBuildPart) }
$minEmu = [version]'2.8.0'    # older ones don't run the tracker properly
$dlEmu  = { InstallZip $bizhawk $bhDir 'EmuHawk.exe' }

$emu = if ($cfg -and $cfg.EmuHawk -and (Test-Path -LiteralPath $cfg.EmuHawk)) { $cfg.EmuHawk }    # chosen last time
if (-not $emu) {
    $found = @(FindEmus)
    $old   = @($found | Where-Object { $_.Version -lt $minEmu })
    $found = @($found | Where-Object { $_.Version -ge $minEmu })
    foreach ($o in $old) { Say "      BizHawk $($o.Version) in $(Split-Path $o.Path) is too old for the tracker" Yellow }
    if ($found -and ($Yes -or $found[0].Own)) { $emu = $found[0].Path }
    while (-not $emu) {
        Say "`n=== BizHawk / EmuHawk (the emulator) ===" Cyan
        if ($found) {
            Say '  You already have BizHawk:' White
            for ($i = 0; $i -lt $found.Count; $i++) { Say ('   {0,2}. version {1}   {2}' -f ($i + 1), $found[$i].Version, (Split-Path $found[$i].Path)) White }
            $k = (Read-Host "`nPress Enter to use number 1, type another number, P to pick a different EmuHawk.exe, or D to download a separate copy for this kit").Trim()
            if ($k -eq '') { $k = '1' }
        } else {
            if ($Yes) { break }
            Say "  No BizHawk found on this PC. Setup can download version 2.11 (about 90 MB) from its official GitHub page into this kit." White
            $k = (Read-Host "`nPress Enter to download it, or P if you do have it, to pick your EmuHawk.exe").Trim()
            if ($k -eq '') { $k = 'd' }
        }
        $x = 0
        if ($k -match '^[dD]') { break }
        if ($k -match '^[pP]') {
            $f = PickFile 'Pick your EmuHawk.exe' 'EmuHawk.exe|EmuHawk.exe'
            if ($f) { if ((EmuVersion $f) -ge $minEmu) { $emu = $f } else { Say "  That is version $(EmuVersion $f); the tracker needs $minEmu or newer." Yellow } }
        }
        elseif ([int]::TryParse($k, [ref]$x) -and $x -ge 1 -and $x -le $found.Count) { $emu = $found[$x - 1].Path }
        else { Say "  Didn't understand '$k'." Yellow }
    }
}
if (-not $emu) {
    $own = Join-Path $bhDir 'EmuHawk.exe'
    if (-not (Test-Path -LiteralPath $own)) { try { & $dlEmu } catch { Say "  That didn't work: $($_.Exception.Message)`n  Here is how to do it by hand:" Yellow } }
    Step 'BizHawk 2.11 / EmuHawk (the emulator)' @(
        "1. Go to: $($bizhawk.Page)"
        '2. Under "Assets", download  BizHawk-2.11-win-x64.zip'
        '3. Right-click it -> Extract All... and extract it INTO this folder (make it if needed):'
        "      $bhDir"
        "   so that this file exists:  $own"
    ) { Test-Path -LiteralPath $own } $bizhawk.Page | Out-Null
    $emu = $own
} else { Say "  OK  BizHawk $(EmuVersion $emu)" Green }
Say "      using $emu"

# --- Tracker and randomizer ---------------------------------------------------------------------
function LatestTracker {
    try {
        $r = Invoke-RestMethod -Uri 'https://api.github.com/repos/besteon/Ironmon-Tracker/releases/latest' -UseBasicParsing -TimeoutSec 20
        $a = $r.assets | Where-Object name -eq 'Ironmon-Tracker.zip' | Select-Object -First 1
        if ($a) { return @{ Version = [version]($r.tag_name -replace '^v', ''); Page = $trackerPin.Page; Url = $a.browser_download_url; Sha256 = ($a.digest -replace '^sha256:', '') } }
    } catch { Say "      Couldn't ask GitHub for the newest tracker, using $($trackerPin.Version)" Yellow }
    $trackerPin
}
function TrackerVersion {
    $f = Join-Path $tracker 'ironmon_tracker\Main.lua'
    if ((Test-Path -LiteralPath $f) -and (Test-Path -LiteralPath (Join-Path $tracker 'Ironmon-Tracker.lua')) -and
        [IO.File]::ReadAllText($f) -match 'Main\.Version\s*=\s*\{\s*major\s*=\s*"(\d+)",\s*minor\s*=\s*"(\d+)",\s*patch\s*=\s*"(\d+)"') { [version]"$($matches[1]).$($matches[2]).$($matches[3])" }
}
# Copies the release over what's there. Saves, notes, attempts, settings and profiles aren't in a release, so they stay.
function InstallTracker($t) {
    $tmp = "$tracker.new"
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    try {
        InstallZip $t $tmp 'Ironmon-Tracker.lua'
        & robocopy.exe $tmp $tracker /E /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "couldn't copy the tracker into $tracker" }
    } finally { if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force } }
}
$latest = LatestTracker
$have = TrackerVersion
if ($have -and $latest.Version -gt $have -and -not $Yes) {
    Say "`n=== Ironmon Tracker update ===" Cyan
    Say "  You have $have, the newest is $($latest.Version). Your saves, attempts, notes and settings are kept." White
    if ((Read-Host "`nPress Enter to update, S to keep $have") -notmatch '^[sS]') {
        try { InstallTracker $latest; $have = TrackerVersion } catch { Say "  The update didn't work, continuing with what you have: $($_.Exception.Message)" Yellow }
    }
}
if (-not $have) { try { InstallTracker $latest } catch { Say "  That didn't work: $($_.Exception.Message)" Yellow } }
Step 'Ironmon Tracker' @(
    "1. Go to: $($latest.Page)"
    '2. Under "Assets", download  Ironmon-Tracker.zip  and open it'
    '3. Copy what is inside its Ironmon-Tracker folder INTO this folder (make it if needed):'
    "      $tracker"
) { [bool](TrackerVersion) } $latest.Page | Out-Null
Say "      version $(TrackerVersion)"
foreach ($d in 'saved_games', 'backup_saves', 'tracker_notes', 'gachamon') { New-Item -ItemType Directory -Force (Join-Path $tracker $d) | Out-Null }
if (-not (Test-Path -LiteralPath (Join-Path $tracker 'Settings.ini'))) { Copy-Item -LiteralPath (Join-Path $root 'Launcher\Tracker Settings.ini') (Join-Path $tracker 'Settings.ini') }

if (-not (Test-Path -LiteralPath $jar)) { try { InstallZip $rando (Split-Path $jar) 'PokeRandoZX.jar' } catch { Say "  That didn't work: $($_.Exception.Message)" Yellow } }
Step 'Universal Pokemon Randomizer ZX 4.6.1' @(
    "1. Go to: $($rando.Page)"
    '2. Under "Assets", download  PokeRandoZX-v4_6_1.zip  and extract it INTO this folder (make it if needed):'
    "      $(Split-Path $jar)"
) { Test-Path -LiteralPath $jar } $rando.Page | Out-Null

# --- ROMs ---------------------------------------------------------------------------------------
$ready = @{}
foreach ($g in $catalog.games | Where-Object { $chosen.Group -contains $_.name }) {
    $n = $g.name
    if (RomStep $g @(($chosen | Where-Object Group -eq $n).Spec | Sort-Object rom -Unique)) { $ready[$g.name] = $true }
}
if ($ready.Count -eq 0) { Fail 'No ROMs are set up, so there is nothing to play yet. Run Setup again once you have one.' }

# --- Profiles, first ROMs, shortcuts -------------------------------------------------------------
Say "`nChecking tracker profiles..." Cyan
$play = @($chosen | Where-Object { $ready.ContainsKey($_.Group) })
$changed = 0
$made = @(foreach ($p in $play) {
    $old = $existing | Where-Object Name -eq $p.Name | Select-Object -First 1
    $new = NewProfile $p.Name $p.Game $(if ($old.GameOverCondition) { $old.GameOverCondition } else { $p.Over }) $p.Spec.rom $old
    # Already right (same folder, rules, ROM and randomizer): keep it exactly as the tracker left it
    if ($old -and $old.Paths.Settings -eq $new.Paths.Settings -and $old.Paths.Rom -eq $new.Paths.Rom -and $old.Paths.Jar -eq $new.Paths.Jar -and
        $old.Paths.CurrentRom -eq $new.Paths.CurrentRom) { $old; Say "  OK  $($p.Name) (no change)" Green }
    else { $changed++; $new; Say "  OK  $($p.Name) ($(if ($old) { 'updated' } else { 'new' }))" Green }
})
if ($changed) { WriteProfiles (@($existing) + $made) }    # same id = replaced; everything else already there stays
# The tracker needs an active profile. Leave the current one if it still works.
$ini = Join-Path $tracker 'Settings.ini'
$text = [IO.File]::ReadAllText($ini)
function IniValue($key) { [regex]::Match($text, "(?m)^$key=([^\r\n]*)").Groups[1].Value }
$active = @(ReadProfiles) | Where-Object GUID -eq (IniValue 'Active_Profile') | Select-Object -First 1
if (-not $active -or $active.Mode -eq 'Generate' -and ((IniValue 'Settings_File') -ne $active.Paths.Settings -or (IniValue 'Source_ROM') -ne $active.Paths.Rom -or
    (IniValue 'Randomizer_JAR') -ne $active.Paths.Jar -or -not (Test-Path -LiteralPath $active.Paths.Settings))) {
    $first = if ($active -and (Test-Path -LiteralPath $active.Paths.Settings)) { $active } else { $made[0] }
    $values = [ordered]@{ Active_Profile = $first.GUID; Settings_File = $first.Paths.Settings; Source_ROM = $first.Paths.Rom
                          Randomizer_JAR = $jar; ROMs_Folder = ''; Generate_ROM_each_time = 'true'; Use_premade_ROMs = 'false'; Game_Over_condition = $first.GameOverCondition }
    foreach ($k in $values.Keys) { $v = [string]$values[$k]; $text = [regex]::Replace($text, "(?m)^$k=[^\r\n]*", { param($m) "$k=$v" }) }
    [IO.File]::WriteAllText($ini, $text)
}

Say 'Making the first randomized game where there is none yet (10-20 seconds each)...' Cyan
foreach ($p in $made) { $new = FirstRom $p; Say "  OK  $($p.Name)$(if (-not $new) { ' (already had one)' })" Green }

Say 'Checking the shortcuts on your desktop...' Cyan
foreach ($p in $play) { Say "  OK  $(MakeShortcut $p.Name)" Green }
# Unticked: only the shortcut goes. The profile, attempts and saves stay.
foreach ($a in $all | Where-Object { $chosen.Name -notcontains $_.Name }) { if (RemoveShortcut $a.Name) { Say "  Removed $($a.Name)" Yellow } }
Say "  OK  $(MakeManagerShortcut)" Green
if (-not $cfg -or $cfg.EmuHawk -ne $emu -or (@($cfg.Selected) -join '|') -ne ($chosen.Name -join '|')) {
    [ordered]@{ EmuHawk = $emu; Selected = @($chosen.Name) } | ConvertTo-Json | Set-Content -LiteralPath $kitCfg -Encoding UTF8
}

$skipped = @($chosen.Group | Select-Object -Unique | Where-Object { -not $ready.ContainsKey($_) })
if ($skipped) { Say "`nSkipped: $($skipped -join ', '). Run Setup again when you have the ROM." Yellow }
Say "`nAll set! Double-click a shortcut on your desktop to play. Close BizHawk before switching to another one." Green
Done
