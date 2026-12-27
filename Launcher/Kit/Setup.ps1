# Ironmon Kit setup. Double-click Setup.bat. Safe to run again any time (add/remove games, repair, after moving the folder).
# Installs what's missing, patches your clean ROMs, then makes the tracker profiles and desktop shortcuts you pick.
# Games, run types and patches are listed in Launcher\catalog.json.
param(
    [string[]]$Select,      # shortcut names, e.g. -Select 'FireRed Kaizo 30','Emerald Nuzlocke'  (skips the menus)
    [switch]$Yes,           # never ask: install what's missing, stop with an error if something can't be done
    [string]$Desktop = [Environment]::GetFolderPath('Desktop')
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'    # Invoke-WebRequest is very slow with its progress bar on
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root    = $PSScriptRoot
$tracker = Join-Path $root 'IronmonTracker'
$rs      = Join-Path $root 'Randomizer Settings'
$roms    = Join-Path $root 'ROMs'
$clean   = Join-Path $roms 'Clean'
$patches = Join-Path $root 'Patches'
$tools   = Join-Path $root 'Launcher\Tools'
$icons   = Join-Path $root 'Launcher\Icons'
$jar     = Join-Path $root 'PokeRandoZX-v4_6_1\PokeRandoZX.jar'
$kitCfg  = Join-Path $root 'Launcher\kit.json'
$bhDir   = Join-Path $root 'BizHawk-2.11-win-x64'
$javaDir = Join-Path $root 'Java'
$catalog = Get-Content -LiteralPath (Join-Path $root 'Launcher\catalog.json') -Raw | ConvertFrom-Json

# Pinned downloads: the versions the kit was tested with, checked against the publishers' SHA-256
$bizhawk = @{ Page = 'https://github.com/TASEmulators/BizHawk/releases/tag/2.11'
              Url  = 'https://github.com/TASEmulators/BizHawk/releases/download/2.11/BizHawk-2.11-win-x64.zip'
              Sha256 = '722b5aac5e1d89f890b2875b0150f4a86f5762d211f7cd47029cac70434955c0' }
$jre     = @{ Page = 'https://adoptium.net/temurin/releases/?os=windows&package=jre&version=8'
              Url  = 'https://github.com/adoptium/temurin8-binaries/releases/download/jdk8u514-b01/OpenJDK8U-jre_x64_windows_hotspot_8u514b01.zip'
              Sha256 = '24c1162da5716dc261a57544a9a97ab302f5b3bd425ebea68769a39a29af3efe' }
$vcredist = 'https://aka.ms/vs/17/release/vc_redist.x64.exe'

function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }
function Done($code = 0) { if (-not $Yes) { Read-Host "`nPress Enter to close" | Out-Null }; try { Stop-Transcript | Out-Null } catch {}; exit $code }
function Fail($m) { Say "`n$m" Red; Say "(Details are in $root\Setup.log)"; Done 1 }
function Sha1($f) { (Get-FileHash -LiteralPath $f -Algorithm SHA1).Hash.ToLower() }
function Invoke-Java { $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { & java.exe @args 2>&1 | Out-String } finally { $ErrorActionPreference = $old } }

# Shows what to do, waits, re-checks; repeats until the check passes (or the user skips, if allowed).
# With -auto, Enter lets Setup do it; if that fails you get the manual steps.
function Step($title, [string[]]$todo, [scriptblock]$check, [string]$open, [switch]$canSkip, [scriptblock]$auto, [string]$autoText, [scriptblock]$pick) {
    if (& $check) { Say "  OK  $title" Green; return $true }
    if ($auto) {
        $k = ''
        if (-not $Yes) {
            Say "`n=== $title ===" Cyan
            Say "  $autoText" White
            $k = Read-Host "`nPress Enter to let Setup do it, M to do it yourself"
        }
        if ($k -notmatch '^[mM]') {
            try { & $auto; if (& $check) { Say "  OK  $title" Green; return $true }; Say "  That didn't work." Yellow }
            catch { Say "  That didn't work: $($_.Exception.Message)" Yellow }
            Say '  Here is how to do it by hand:' Yellow
        }
    }
    if ($Yes) { if ($canSkip) { Say "  Skipped: $title" Yellow; return $false }; Fail "Can't continue without: $title" }
    while ($true) {
        Say "`n=== $title ===" Cyan
        $todo | ForEach-Object { Say "  $_" White }
        $keys = 'Press Enter when you have done this'
        if ($pick)    { $keys += ', P to pick the file' }
        if ($open)    { $keys += ', O to open it for you' }
        if ($canSkip) { $keys += ', S to skip' }
        $k = Read-Host "`n$keys"
        if ($open -and $k -match '^[oO]') { Start-Process $open; continue }
        if ($canSkip -and $k -match '^[sS]') { Say "  Skipped: $title" Yellow; return $false }
        if ($pick -and $k -match '^[pP]') { & $pick }
        if (& $check) { Say "  OK  $title" Green; return $true }
        Say "  That didn't work yet - check the steps above and try again." Yellow
    }
}

function Download($url, $sha256) {
    $file = Join-Path ([IO.Path]::GetTempPath()) ('ironmonkit-' + [guid]::NewGuid().ToString('N') + [IO.Path]::GetExtension($url))
    Say "      downloading $url"
    Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing
    if ($sha256 -and (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $sha256) {
        Remove-Item -LiteralPath $file; throw 'the download is damaged or not the expected file (checksum mismatch)'
    }
    $file
}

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

# Numbered tick-list. $items: objects with Name, About, On (and Group). Returns the ticked ones.
function Menu($title, $items) {
    while ($true) {
        Say "`n=== $title ===" Cyan
        $group = $null; $i = 0
        foreach ($it in $items) {
            $i++
            if ($it.Group -and $it.Group -ne $group) { $group = $it.Group; Say "  $group" White }
            $mark = if ($it.On) { 'x' } else { ' ' }
            Say ('   {0,2}. [{1}] {2,-30} {3}' -f $i, $mark, $it.Name, $it.About) $(if ($it.On) { 'Green' } else { 'Gray' })
        }
        $k = (Read-Host "`nType numbers to tick/untick (e.g. 1 3), A for all, N for none, Enter to continue").Trim()
        if ($k -eq '') {
            if ($items | Where-Object On) { return @($items | Where-Object On) }
            Say '  Tick at least one.' Yellow; continue
        }
        if ($k -match '^[aA]$') { foreach ($it in $items) { $it.On = $true }; continue }
        if ($k -match '^[nN]$') { foreach ($it in $items) { $it.On = $false }; continue }
        foreach ($n in [regex]::Matches($k, '\d+')) {
            $x = 0
            if ([int]::TryParse($n.Value, [ref]$x) -and $x -ge 1 -and $x -le @($items).Count) { $items[$x - 1].On = -not $items[$x - 1].On }
            else { Say "  There is no number $($n.Value)." Yellow }
        }
    }
}

if ($root -match '\\Temp\\.*\.zip|\.zip\\') { Fail "It looks like Setup is running from inside the zip.`nRight-click the zip -> Extract All..., then run Setup.bat from the extracted folder." }
try { Start-Transcript -LiteralPath (Join-Path $root 'Setup.log') -Force | Out-Null } catch {}
trap { Fail "Something went wrong: $($_.Exception.Message)`n$($_.InvocationInfo.PositionMessage)" }
Get-ChildItem -LiteralPath $root -Recurse -File | Unblock-File -ErrorAction SilentlyContinue   # files from a downloaded zip
Say "Ironmon Kit setup`nThis folder: $root" Cyan
if ($root -match '[^\x20-\x7E]') { Say "Warning: this folder's path has accented or non-English characters, which the tracker can't always handle.`nIf New Run fails, move the kit somewhere like C:\Ironmon Kit and run Setup again." Yellow }

# --- What do you want to play? ------------------------------------------------------------------
$cfg = if (Test-Path -LiteralPath $kitCfg) { Get-Content -LiteralPath $kitCfg -Raw | ConvertFrom-Json }
$profFile = Join-Path $tracker 'ironmon_tracker\NewRunProfiles.json'
$existing = @()
if (Test-Path -LiteralPath $profFile) { $existing = @((Get-Content -LiteralPath $profFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $_.Value }) }

$all = @(foreach ($g in $catalog.games) { foreach ($t in $catalog.runTypes) {
    [pscustomobject]@{ Name = "$($g.name) $($t.name)"; About = $t.about; On = $false; Group = $g.name; Game = $g; Over = $t.over }
} })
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
    $env:Path = "$javaDir\bin;" + [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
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

function FindEmu {
    if ($cfg -and $cfg.EmuHawk -and (Test-Path -LiteralPath $cfg.EmuHawk)) { return $cfg.EmuHawk }
    foreach ($dir in @($root, (Split-Path $root), [Environment]::GetFolderPath('Desktop'), (Join-Path $env:USERPROFILE 'Downloads'), $env:USERPROFILE, 'C:\')) {
        $hit = Get-ChildItem -LiteralPath $dir -Directory -Filter 'BizHawk*' -ErrorAction SilentlyContinue | ForEach-Object {
                   $_.FullName; Get-ChildItem -LiteralPath $_.FullName -Directory -ErrorAction SilentlyContinue | ForEach-Object FullName } |
               ForEach-Object { Join-Path $_ 'EmuHawk.exe' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        if ($hit) { return $hit }
    }
}
Step 'BizHawk 2.11 / EmuHawk (the emulator)' @(
    "1. Go to: $($bizhawk.Page)"
    '2. Under "Assets", download  BizHawk-2.11-win-x64.zip'
    '3. Right-click it -> Extract All... and extract it INTO this folder (make it if needed):'
    "      $bhDir"
    "   so that this file exists:  $bhDir\EmuHawk.exe"
) { $script:emu = FindEmu; [bool]$script:emu } $bizhawk.Page -auto { InstallZip $bizhawk $bhDir 'EmuHawk.exe' } -autoText 'Downloads BizHawk 2.11 (about 90 MB) from its official GitHub page into this kit.' | Out-Null
Say "      using $emu"

# --- ROMs ---------------------------------------------------------------------------------------
New-Item -ItemType Directory -Force $clean | Out-Null
function IsReady($g) { $o = Join-Path $roms $g.patchedRom; (Test-Path -LiteralPath $o) -and (Sha1 $o) -eq $g.patchedSha1 }

# Copies picked files into ROMs\Clean; zips are unpacked
function AddRom($path) {
    if ([IO.Path]::GetExtension($path) -ne '.zip') {
        $to = Join-Path $clean ([IO.Path]::GetFileName($path))
        if ($path -ne $to) { Copy-Item -LiteralPath $path $to -Force }
        return
    }
    $z = [IO.Compression.ZipFile]::OpenRead($path)
    try { foreach ($e in $z.Entries) { if ($e.Name -like '*.gba') { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $clean $e.Name), $true) } } }
    finally { $z.Dispose() }
}
function PickRom($g) {
    Add-Type -AssemblyName System.Windows.Forms
    $d = New-Object Windows.Forms.OpenFileDialog
    $d.Title = "Pick your clean $($g.name) ROM"; $d.Filter = 'GBA ROM or zip (*.gba;*.zip)|*.gba;*.zip'
    $owner = New-Object Windows.Forms.Form -Property @{ TopMost = $true }
    try { if ($d.ShowDialog($owner) -eq 'OK') { AddRom $d.FileName } } finally { $owner.Dispose(); $d.Dispose() }
}

# In plain words, why a file is not the clean ROM we want. Nothing if it's a different game we know about.
function WhyNot($file, $g) {
    $b = New-Object byte[] 192
    $fs = [IO.File]::OpenRead($file); try { $n = $fs.Read($b, 0, 192) } finally { $fs.Dispose() }
    if ($n -lt 192) { return 'not a GBA ROM' }
    $code = [Text.Encoding]::ASCII.GetString($b, 0xAC, 4); $rev = $b[0xBC]
    if ($code -ne $g.code) {
        if ($catalog.games.code -contains $code) { return }
        return "a different game or language (game code $code)"
    }
    if ($rev -ne $g.revision) { return "$($g.name) v1.$rev, but v1.$($g.revision) is needed" }
    'the right game and version, but not clean: already patched, randomized, or a bad copy'
}

# Finds the clean ROM (by checksum, so the file name doesn't matter) and patches it into ROMs\
function PatchRom($g) {
    if (IsReady $g) { return $true }
    foreach ($z in Get-ChildItem -LiteralPath $clean -Filter *.zip -File) { try { AddRom $z.FullName } catch { Say "      $($z.Name): can't open this zip" Yellow } }
    $known = $catalog.games.patchedRom
    $files = @(Get-ChildItem -LiteralPath $clean, $roms -Filter *.gba -File | Where-Object { $known -notcontains $_.Name })
    $src = $files | Where-Object { (Sha1 $_.FullName) -eq $g.cleanSha1 } | Select-Object -First 1
    if (-not $src) {
        foreach ($f in $files) { $why = WhyNot $f.FullName $g; if ($why) { Say "      $($f.Name): $why" Yellow } }
        return $false
    }
    $out = Join-Path $roms $g.patchedRom; $tmp = "$out.tmp"
    try {
        $log = Invoke-Java -cp $tools PatchTool apply (Join-Path $patches $g.patch) $src.FullName $tmp
        if (-not (Test-Path -LiteralPath $tmp) -or (Sha1 $tmp) -ne $g.patchedSha1) { throw "Patching $($src.Name) with $($g.patch) didn't give the expected ROM.`n$log" }
        Move-Item -LiteralPath $tmp $out -Force
    } finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
    Say "      patched $($src.Name) -> $($g.patchedRom)"
    $true
}
$ready = @{}
foreach ($g in $catalog.games | Where-Object { $chosen.Group -contains $_.name }) {
    $ok = Step "$($g.name) ROM" @(
        "Needed: a clean (unpatched) $($g.needs)"
        "Press P to pick the file, or put it in this folder yourself (.gba or .zip, any name):"
        "      $clean"
        'Setup checks it and patches a copy. Your file is not changed. (See "Getting your ROMs" in README.txt.)'
    ) { PatchRom $g } $clean -canSkip -pick { PickRom $g }
    if ($ok) { $ready[$g.name] = Join-Path $roms $g.patchedRom }
}
if ($ready.Count -eq 0) { Fail 'No ROMs are set up, so there is nothing to play yet. Run Setup again once you have one.' }

# --- Profiles, first ROMs, shortcuts -------------------------------------------------------------
Say "`nCreating tracker profiles..." Cyan
$play = @($chosen | Where-Object { $ready.ContainsKey($_.Group) })
$json = [ordered]@{}
foreach ($e in $existing) { $json[$e.GUID] = $e }    # keep everything already there: your own profiles, attempt counts of unticked ones
foreach ($p in $play) {
    $old  = $existing | Where-Object { $_.Name -eq $p.Name } | Select-Object -First 1
    $guid = if ($old) { $old.GUID } else { [guid]::NewGuid().ToString() }
    $json[$guid] = [pscustomobject][ordered]@{
        Name = $p.Name; GameVersion = $p.Game.version; AttemptsCount = $(if ($old) { [int]$old.AttemptsCount } else { 0 })
        GameOverCondition = $p.Over; LastUsedDate = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); GUID = $guid; Mode = 'Generate'
        Paths = [ordered]@{
            GachaMon   = Join-Path $tracker "gachamon\$($p.Name) RecentGachaMons.gccg"
            Settings   = Join-Path $rs "$($p.Name).rnqs"
            Tdat       = Join-Path $tracker "tracker_notes\$($p.Name).tdat"
            Rom        = $ready[$p.Group]
            CurrentRom = Join-Path $tracker "$($p.Name) AutoRandomized.gba"
            Jar        = $jar
        }
    }
    $p | Add-Member -NotePropertyName Guid -NotePropertyValue $guid
}
[IO.File]::WriteAllText($profFile, ($json | ConvertTo-Json -Depth 5 -Compress))
$ini = Join-Path $tracker 'Settings.ini'
$first = $json[$play[0].Guid]
$text = [IO.File]::ReadAllText($ini)
$values = [ordered]@{ Active_Profile = $first.GUID; Settings_File = $first.Paths.Settings; Source_ROM = $first.Paths.Rom
                      Randomizer_JAR = $jar; ROMs_Folder = ''; Generate_ROM_each_time = 'true'; Use_premade_ROMs = 'false'; Game_Over_condition = $first.GameOverCondition }
foreach ($k in $values.Keys) { $v = [string]$values[$k]; $text = [regex]::Replace($text, "(?m)^$k=[^\r\n]*", { param($m) "$k=$v" }) }
[IO.File]::WriteAllText($ini, $text)

Say 'Making the first randomized game for each (10-20 seconds each)...' Cyan
foreach ($p in $play) {
    $q = $json[$p.Guid]
    if (Test-Path -LiteralPath $q.Paths.CurrentRom) { Say "  OK  $($p.Name) (already had one)" Green; continue }
    $res = Invoke-Java -Xmx4608M -jar $jar cli -s $q.Paths.Settings -i $q.Paths.Rom -o $q.Paths.CurrentRom -l
    if ($res -notmatch 'Randomized successfully') { Fail "Randomizing $($p.Name) failed:`n$res" }
    $att = Join-Path $tracker "$($p.Name) Attempts.txt"
    if (-not (Test-Path -LiteralPath $att)) { [IO.File]::WriteAllText($att, '0') }
    Say "  OK  $($p.Name)" Green
}

Say 'Updating the shortcuts on your desktop...' Cyan
$sh = New-Object -ComObject WScript.Shell
$launcher = Join-Path $root 'Launcher\Start-Ironmon.ps1'
foreach ($p in $play) {
    $s = $sh.CreateShortcut((Join-Path $Desktop "$($p.Name).lnk"))
    $s.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $s.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$launcher`" -Profile `"$($p.Name)`""
    $s.WorkingDirectory = $root; $s.IconLocation = (Join-Path $icons "$($p.Name).ico") + ',0'; $s.WindowStyle = 7
    $s.Description = "BizHawk + Ironmon Tracker ($($p.Name))"; $s.Save()
    Say "  OK  $($p.Name)" Green
}
# Unticked: remove the shortcut, but only one that belongs to this kit. Its profile, attempts and saves stay.
foreach ($a in $all | Where-Object { $chosen.Name -notcontains $_.Name }) {
    $lnk = Join-Path $Desktop "$($a.Name).lnk"
    if ((Test-Path -LiteralPath $lnk) -and $sh.CreateShortcut($lnk).Arguments.Contains("`"$launcher`"")) { Remove-Item -LiteralPath $lnk; Say "  Removed $($a.Name)" Yellow }
}
[ordered]@{ EmuHawk = $emu; Selected = @($chosen.Name) } | ConvertTo-Json | Set-Content -LiteralPath $kitCfg -Encoding UTF8

$skipped = @($chosen.Group | Select-Object -Unique | Where-Object { -not $ready.ContainsKey($_) })
if ($skipped) { Say "`nSkipped: $($skipped -join ', '). Run Setup again when you have the ROM." Yellow }
Say "`nAll set! Double-click a shortcut on your desktop to play. Close BizHawk before switching to another one." Green
Done
