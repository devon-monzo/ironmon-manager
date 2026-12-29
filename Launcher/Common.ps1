# Shared by the kit's Setup.ps1 and Manager.ps1 (dot-sourced, so everything here lands in their scope).
Add-Type -AssemblyName System.IO.Compression.FileSystem
$ProgressPreference = 'SilentlyContinue'    # Invoke-WebRequest is very slow with its progress bar on
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$root    = Split-Path $PSScriptRoot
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
$profFile = Join-Path $tracker 'ironmon_tracker\NewRunProfiles.json'
$launcher = Join-Path $root 'Launcher\Start-Ironmon.ps1'
$catalog = Get-Content -LiteralPath (Join-Path $root 'Launcher\catalog.json') -Raw | ConvertFrom-Json

function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }
function UseJava { $env:Path = "$javaDir\bin;" + [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') }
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

# Numbered list, returns the picked item or nothing (Enter = back)
function Pick($title, $items, [scriptblock]$text = { $_ }) {
    $items = @($items)
    while ($true) {
        Say "`n=== $title ===" Cyan
        for ($i = 0; $i -lt $items.Count; $i++) { Say ('   {0,2}. {1}' -f ($i + 1), ($items[$i] | ForEach-Object $text)) White }
        $k = (Read-Host "`nType a number, or just Enter to go back").Trim()
        if ($k -eq '') { return }
        $x = 0
        if ([int]::TryParse($k, [ref]$x) -and $x -ge 1 -and $x -le $items.Count) { return $items[$x - 1] }
        Say "  There is no '$k' in the list." Yellow
    }
}

# --- Kit versions ---------------------------------------------------------------------------------
$kitApi = 'https://api.github.com/repos/devon-monzo/ironmon-manager/releases'
function KitVersion($dir) { $f = Join-Path $dir 'Launcher\version.txt'; if (Test-Path -LiteralPath $f) { [version]([IO.File]::ReadAllText($f).Trim()) } else { [version]'0.0' } }
# The newest release on GitHub, or nothing if GitHub can't be reached
function LatestKit {
    try {
        $r = Invoke-RestMethod -Uri "$kitApi/latest" -UseBasicParsing -TimeoutSec 5
        $a = $r.assets | Where-Object name -eq 'Ironmon-Kit.zip' | Select-Object -First 1
        if ($a) { @{ Version = [version]($r.tag_name -replace '^v', ''); Url = $a.browser_download_url; Sha256 = ($a.digest -replace '^sha256:', '') } }
    } catch {}
}
# The patch notes (the text of each GitHub release), newest first: Version, Date, Lines
function KitNotes {
    $all = Invoke-RestMethod -Uri "$kitApi`?per_page=30" -UseBasicParsing -TimeoutSec 10
    $all | Where-Object { -not $_.draft -and -not $_.prerelease -and $_.tag_name -match '^v?\d+(\.\d+)+$' } | ForEach-Object {
        # Plain text for this window: no bold or code marks, and links as just their text
        $text = $_.body -replace '\*\*|`', '' -replace '\[([^\]]+)\]\([^)]+\)', '$1' -replace '(?m)^#+ *', ''
        [pscustomobject]@{ Version = [version]($_.tag_name -replace '^v', ''); Date = ([datetime]$_.published_at).ToString('yyyy-MM-dd'); Lines = @($text.Trim() -split "`r?`n") }
    } | Sort-Object Version -Descending
}

# Copies the kit's own files that are new or different from one kit folder to another. Nothing else there is touched.
function CopyKit($from, $to) {
    $from = (Get-Item -LiteralPath $from).FullName
    $files = @('Setup.ps1', 'Setup.bat', 'README.txt' | ForEach-Object { Get-Item -LiteralPath (Join-Path $from $_) }) +
             @(Get-ChildItem -LiteralPath (Join-Path $from 'Launcher') -Recurse -File | Where-Object Name -ne 'kit.json') +
             @(Get-ChildItem -LiteralPath (Join-Path $from 'Randomizer Settings') -Filter '* Ironmon *.rnqs' -File)
    $roms = Join-Path $from 'ROMs\Clean'
    if (Test-Path -LiteralPath $roms) { $files += @(Get-ChildItem -LiteralPath $roms -File) }    # ROMs you already put in the new folder
    $n = 0
    # The version goes last: if copying stops halfway, the kit still counts as out of date
    foreach ($f in @($files | Where-Object Name -ne 'version.txt') + @($files | Where-Object Name -eq 'version.txt')) {
        $dest = Join-Path $to $f.FullName.Substring($from.Length + 1)
        if ((Test-Path -LiteralPath $dest) -and (Sha1 $dest) -eq (Sha1 $f.FullName)) { continue }
        New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
        Copy-Item -LiteralPath $f.FullName $dest -Force; $n++
    }
    $n
}

# --- ROMs ---------------------------------------------------------------------------------------
# A game can have a second patched ROM for some run types ("plain" in the catalog). DrMaple's newest Emerald patch raises
# levels 6%, which Kaizo and up require but Standard and Ultimate must not have.
function SpecFor($g, $type) { if ($g.plain -and $g.plain.for -contains $type) { $g.plain } else { $g } }
function IsReady($spec) { $o = Join-Path $roms $spec.rom; (Test-Path -LiteralPath $o) -and $spec.romSha1 -contains (Sha1 $o) }
function Download($url, $sha256) {
    $file = Join-Path ([IO.Path]::GetTempPath()) ('ironmonkit-' + [guid]::NewGuid().ToString('N') + [IO.Path]::GetExtension($url))
    Say "      downloading $url"
    Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing
    if ($sha256 -and (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $sha256) {
        Remove-Item -LiteralPath $file; throw 'the download is damaged or not the expected file (checksum mismatch)'
    }
    $file
}
# Patches aren't ours to pass on, so they come from their author's own releases. Kept in Patches\ after the first time.
function GetPatch($p) {
    $f = Join-Path $patches $p.file
    if ((Test-Path -LiteralPath $f) -and (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash -eq $p.sha256) { return $f }
    New-Item -ItemType Directory -Force $patches | Out-Null
    Move-Item -LiteralPath (Download $p.url $p.sha256) $f -Force
    $f
}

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
function PickFile($title, $filter) {
    Add-Type -AssemblyName System.Windows.Forms
    $d = New-Object Windows.Forms.OpenFileDialog
    $d.Title = $title; $d.Filter = $filter
    $owner = New-Object Windows.Forms.Form -Property @{ TopMost = $true }
    try { if ($d.ShowDialog($owner) -eq 'OK') { $d.FileName } } finally { $owner.Dispose(); $d.Dispose() }
}
function PickRom($g) { $f = PickFile "Pick your clean $($g.name) ROM" 'GBA ROM or zip (*.gba;*.zip)|*.gba;*.zip'; if ($f) { AddRom $f } }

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
    if ($g.revisions -notcontains $rev) { return "$($g.name) v1.$rev, but v1.$($g.revisions -join ' or v1.') is needed" }
    'the right game and version, but not clean: already patched, randomized, or a bad copy'
}

# Finds the clean ROM (by checksum, so the file name doesn't matter) and puts it in ROMs\, patched if the game has a patch
function PatchRom($g, $specs) {
    $todo = @($specs | Where-Object { -not (IsReady $_) })
    if (-not $todo) { return $true }
    foreach ($z in Get-ChildItem -LiteralPath $clean -Filter *.zip -File) { try { AddRom $z.FullName } catch { Say "      $($z.Name): can't open this zip" Yellow } }
    $known = @($catalog.games | ForEach-Object { $_.rom; if ($_.plain) { $_.plain.rom } })
    $files = @(Get-ChildItem -LiteralPath $clean, $roms -Filter *.gba -File | Where-Object { $_.DirectoryName -eq $clean -or $known -notcontains $_.Name })
    $src = $files | Where-Object { $g.cleanSha1 -contains (Sha1 $_.FullName) } | Select-Object -First 1
    if (-not $src) {
        foreach ($f in $files) { $why = WhyNot $f.FullName $g; if ($why) { Say "      $($f.Name): $why" Yellow } }
        return $false
    }
    foreach ($spec in $todo) {
        $patch = $null
        if ($spec.patch) {
            try { $patch = GetPatch $spec.patch }
            catch {
                Say "      Couldn't download the patch: $($_.Exception.Message)" Yellow
                Say "      Try again, or download it yourself and save it as:`
      $(Join-Path $patches $spec.patch.file)`
      from $($spec.patch.url)" Yellow
                return $false
            }
        }
        $out = Join-Path $roms $spec.rom; $tmp = "$out.tmp"
        try {
            $log = if ($patch) { Invoke-Java -cp $tools PatchTool apply $patch $src.FullName $tmp } else { Copy-Item -LiteralPath $src.FullName $tmp }
            if (-not (Test-Path -LiteralPath $tmp) -or $spec.romSha1 -notcontains (Sha1 $tmp)) { throw "$($src.Name) + $($spec.patch.file) didn't give the expected ROM.`
$log" }
            Move-Item -LiteralPath $tmp $out -Force
        } finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
        Say "      $(if ($patch) { 'patched' } else { 'copied' }) $($src.Name) -> $($spec.rom)"
    }
    $true
}
function RomStep($g, $specs) {
    New-Item -ItemType Directory -Force $clean | Out-Null
    Step "$($g.name) ROM" @(
        "Needed: a clean (unpatched) $($g.needs)"
        "Press P to pick the file, or put it in this folder yourself (.gba or .zip, any name):"
        "      $clean"
        'It gets checked, and your file is not changed. (See "Getting your ROMs" in README.txt.)'
    ) { PatchRom $g $specs } $clean -canSkip -pick { PickRom $g }
}

# --- Tracker profiles ---------------------------------------------------------------------------
# One name is used everywhere: profile = shortcut = icon = settings file = generated ROM = attempts file
function ReadProfiles { if (Test-Path -LiteralPath $profFile) { (Get-Content -LiteralPath $profFile -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $_.Value } } }
function WriteProfiles($list) {
    $json = [ordered]@{}
    foreach ($e in $list) { $json[$e.GUID] = $e }
    $text = if ($json.Count) { $json | ConvertTo-Json -Depth 5 -Compress } else { '{}' }
    [IO.File]::WriteAllText($profFile, $text)
}
# The ROM a profile of your own starts from: the one it already uses, if that is one of ours
function OwnSpec($g, $p) { if ($g.plain -and $p -and $p.Paths.Rom -and (Split-Path $p.Paths.Rom -Leaf) -eq $g.plain.rom) { $g.plain } else { $g } }
# A profile for this name; keeps the id and attempts of an existing one
function NewProfile($name, $g, $over, $rom, $old) {
    [pscustomobject][ordered]@{
        Name = $name; GameVersion = $g.version; AttemptsCount = $(if ($old) { [int]$old.AttemptsCount } else { 0 })
        GameOverCondition = $over; LastUsedDate = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        GUID = $(if ($old) { $old.GUID } else { [guid]::NewGuid().ToString() }); Mode = 'Generate'
        Paths = [pscustomobject][ordered]@{
            GachaMon   = Join-Path $tracker "gachamon\$name RecentGachaMons.gccg"
            Settings   = Join-Path $rs "$name.rnqs"
            Tdat       = Join-Path $tracker "tracker_notes\$name.tdat"
            Rom        = Join-Path $roms $rom
            CurrentRom = Join-Path $tracker "$name AutoRandomized.gba"
            Jar        = $jar
        }
    }
}
function AttemptsFile($name) { Join-Path $tracker "$name Attempts.txt" }
# Makes the first randomized game; returns $false if there already was one
function FirstRom($p) {
    if (Test-Path -LiteralPath $p.Paths.CurrentRom) { return $false }
    $res = Invoke-Java -Xmx4608M -jar $jar cli -s $p.Paths.Settings -i $p.Paths.Rom -o $p.Paths.CurrentRom -l
    if ($res -notmatch 'Randomized successfully') { throw "Randomizing $($p.Name) failed:`n$res" }
    $att = AttemptsFile $p.Name
    if (-not (Test-Path -LiteralPath $att)) { [IO.File]::WriteAllText($att, '0') }
    $true
}
$sh = New-Object -ComObject WScript.Shell
# The kit folder a shortcut belongs to, or nothing if it isn't one of a kit's shortcuts
function ShortcutKit($lnk) {
    $s = $sh.CreateShortcut($lnk)
    if ("$($s.TargetPath)|$($s.Arguments)" -match '([A-Za-z]:\\[^"|]*|\\\\[^"|]*)\\Launcher\\(Start-Ironmon\.ps1|Ironmon Manager\.bat)') { $matches[1] }
}
# Where this kit's shortcut goes. A name used by another kit (that still exists) or by something else is left alone:
# ours then gets this folder's name behind it.
function ShortcutPath($name) {
    $leaf = Split-Path $root -Leaf
    $names = @($name, "$name ($leaf)") + @(2..20 | ForEach-Object { "$name ($leaf $_)" }) | ForEach-Object { Join-Path $Desktop "$_.lnk" }
    foreach ($l in $names) { if ((Test-Path -LiteralPath $l) -and (ShortcutKit $l) -eq $root) { return $l } }
    foreach ($l in $names) {
        if (-not (Test-Path -LiteralPath $l)) { return $l }
        $k = ShortcutKit $l
        if ($k -and -not (Test-Path -LiteralPath (Join-Path $k 'Launcher\Start-Ironmon.ps1'))) { return $l }    # its kit was moved or deleted
    }
    throw "There are too many shortcuts named $name on the desktop"
}
# Writes the shortcut only if something about it is different. Returns what happened, for the Setup window.
function SaveShortcut($name, $target, $arguments, $icon, $about, $style) {
    $lnk = ShortcutPath $name
    $is = Test-Path -LiteralPath $lnk
    $s = $sh.CreateShortcut($lnk)
    $label = [IO.Path]::GetFileNameWithoutExtension($lnk)
    $iconAt = if (Test-Path -LiteralPath $icon) { "$icon,0" } else { $s.IconLocation }
    if ($is -and $s.TargetPath -eq $target -and $s.Arguments -eq $arguments -and $s.IconLocation -eq $iconAt -and $s.WorkingDirectory -eq $root) { return "$label (no change)" }
    $s.TargetPath = $target; $s.Arguments = $arguments; $s.WorkingDirectory = $root; $s.WindowStyle = $style; $s.Description = $about
    if ($iconAt) { $s.IconLocation = $iconAt }
    $s.Save()
    "$label ($(if ($is) { 'updated' } else { 'new' }))"
}
function MakeShortcut($name) {
    SaveShortcut $name "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$launcher`" -Profile `"$name`"" (Join-Path $icons "$name.ico") "BizHawk + Ironmon Tracker ($name)" 7
}
function MakeManagerShortcut { SaveShortcut 'Ironmon Manager' (Join-Path $root 'Launcher\Ironmon Manager.bat') '' (Join-Path $icons 'Ironmon Manager.ico') 'Play, create and edit Ironmon profiles' 1 }
# Only ever removes a shortcut that belongs to this kit
function RemoveShortcut($name) {
    $lnk = ShortcutPath $name
    if ((Test-Path -LiteralPath $lnk) -and (ShortcutKit $lnk) -eq $root) { Remove-Item -LiteralPath $lnk; $true } else { $false }
}
