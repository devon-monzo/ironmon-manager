# Ironmon Manager: play, create and edit profiles, show run stats, open folders. Double-click "Ironmon Manager.bat".
param([string]$Desktop = [Environment]::GetFolderPath('Desktop'))   # -Desktop only for testing
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')
$Yes = $false
function Fail($m) { throw $m }
UseJava
$official = @($catalog.games | ForEach-Object { $g = $_.name; $catalog.runTypes | ForEach-Object { "$g $($_.name)" } })
$overText = [ordered]@{ LeadPokemonFaints = 'your lead faints'; HighestLevelFaints = 'your highest level Pokemon faints'; EntirePartyFaints = 'the whole party faints' }

# What the rule editor can change. No list of values = a level percentage. Everything else: the full randomizer (W).
$rules = @(
    @{ Key = 'trainerLevels'; Name = 'Trainer levels' }
    @{ Key = 'wildLevels';    Name = 'Wild levels' }
    @{ Key = 'starters';      Name = 'Starters';       Choices = [ordered]@{ UNCHANGED = 'normal'; COMPLETELY_RANDOM = 'random'; RANDOM_WITH_TWO_EVOLUTIONS = 'random, that evolve twice' } }
    @{ Key = 'wild';          Name = 'Wild Pokemon';   Choices = [ordered]@{ UNCHANGED = 'normal'; RANDOM = 'random every encounter slot'; AREA_MAPPING = 'random, one-for-one per area'; GLOBAL_MAPPING = 'random, one-for-one in the whole game' } }
    @{ Key = 'trainers';      Name = 'Trainer teams';  Choices = [ordered]@{ UNCHANGED = 'normal'; RANDOM = 'random'; DISTRIBUTED = 'random, evenly spread'; MAINPLAYTHROUGH = 'random, evenly spread over the main story'; TYPE_THEMED = 'random, one type per trainer'; TYPE_THEMED_ELITE4_GYMS = 'random, one type for gyms and Elite Four' } }
    @{ Key = 'abilities';     Name = 'Abilities';      Choices = [ordered]@{ UNCHANGED = 'normal'; RANDOMIZE = 'random' } }
    @{ Key = 'stats';         Name = 'Base stats';     Choices = [ordered]@{ UNCHANGED = 'normal'; SHUFFLE = 'shuffled'; RANDOM = 'random' } }
    @{ Key = 'movesets';      Name = 'Movesets';       Choices = [ordered]@{ UNCHANGED = 'normal'; RANDOM_PREFER_SAME_TYPE = 'random, mostly own type'; COMPLETELY_RANDOM = 'random'; METRONOME_ONLY = 'Metronome only' } }
    @{ Key = 'evolutions';    Name = 'Evolutions';     Choices = [ordered]@{ UNCHANGED = 'normal'; RANDOM = 'random'; RANDOM_EVERY_LEVEL = 'evolve every level' } }
)

function Rnqs { $out = Invoke-Java -cp "$jar;$tools" RnqsTool @args; if ($out -match 'Exception|Error:') { throw "Couldn't read or change the rules file:`n$out" }; $out }
function ReadRules($file) { $h = @{}; foreach ($l in (Rnqs show $file) -split "`r?`n") { if ($l -match '^(\w+)=(.*)$') { $h[$matches[1]] = $matches[2] } }; $h }
function NeedClosed { if (Get-Process EmuHawk -ErrorAction SilentlyContinue) { throw 'Close BizHawk (EmuHawk) first: the tracker saves its own copy of the profiles and would undo this.' } }
function Attempts($p) { $f = AttemptsFile $p.Name; if (Test-Path -LiteralPath $f) { ([IO.File]::ReadAllText($f)).Trim() } else { [string]$p.AttemptsCount } }
function PickOver { $k = Pick 'When is the run over?' @($overText.Keys) { "when $($overText[$_])" }; $k }
# kit.json exists once Setup ran; keep its tick-list in step so running Setup again doesn't undo what was done here
function Remember($name, [bool]$on) {
    if (-not (Test-Path -LiteralPath $kitCfg)) { return }
    $c = Get-Content -LiteralPath $kitCfg -Raw | ConvertFrom-Json
    $sel = @($c.Selected | Where-Object { $_ -and $_ -ne $name }); if ($on) { $sel += $name }
    [ordered]@{ EmuHawk = $c.EmuHawk; Selected = $sel } | ConvertTo-Json | Set-Content -LiteralPath $kitCfg -Encoding UTF8
}

# Edits the rules file in place. Returns $true when done, $false to cancel.
function EditRules($file) {
    while ($true) {
        $now = ReadRules $file
        Say "`n=== Rules ===" Cyan
        $i = 0
        foreach ($r in $rules) {
            $i++; $v = $now[$r.Key]
            $t = if ($r.Choices) { if ($r.Choices.Contains($v)) { $r.Choices[$v] } else { $v } } else { '{0:+0;-0;0}%' -f [int]$v }
            Say ('   {0,2}. {1,-15} {2}' -f $i, $r.Name, $t) White
        }
        $k = (Read-Host "`nType a number to change it, W for the full randomizer window, Enter when done, X to cancel").Trim()
        if ($k -eq '') { return $true }
        if ($k -match '^[xX]$') { return $false }
        if ($k -match '^[wW]$') {
            Set-Clipboard $file
            Say '  In the randomizer: Load Settings, pick the file below, change what you like, then Save Settings over the same file.' White
            Say "  (Use Open ROM first. The file's path is on your clipboard: paste it in the file name box.)`n      $file" White
            Start-Process javaw.exe -ArgumentList '-Xmx4608M', '-jar', 'PokeRandoZX.jar', 'please-use-the-launcher' -WorkingDirectory (Split-Path $jar)
            Read-Host "`nPress Enter when you have saved it" | Out-Null
            continue
        }
        $x = 0
        if (-not [int]::TryParse($k, [ref]$x) -or $x -lt 1 -or $x -gt $rules.Count) { Say "  There is no '$k' in the list." Yellow; continue }
        $r = $rules[$x - 1]
        if ($r.Choices) {
            $v = Pick $r.Name @($r.Choices.Keys) { $r.Choices[$_] }
            if (-not $v) { continue }
        } else {
            $v = (Read-Host "$($r.Name): how much higher or lower, in % (-50 to 50, 0 = normal)").Trim().TrimEnd('%').TrimStart('+')
            $n = 0
            if (-not [int]::TryParse($v, [ref]$n) -or $n -lt -50 -or $n -gt 50) { Say '  That has to be a whole number from -50 to 50.' Yellow; continue }
            $v = $n
        }
        Rnqs edit $file $file "$($r.Key)=$v" | Out-Null
    }
}

function MakeIcon($name, $g) {
    $rest = $name -replace "^$($g.name)\s*", ''
    $badge = if ($rest -match '^(\w).*?(\d{1,2})\b') { $matches[1] + $matches[2] } else { ($rest -replace '[^A-Za-z0-9]', '') }
    if (-not $badge) { $badge = $g.name }
    $badge = $badge.Substring(0, [Math]::Min(3, $badge.Length)).ToUpper()
    $colors = '#C0392B', '#7B1FA2', '#1565C0', '#2E7D32', '#E65100', '#00838F', '#AD1457', '#424242'
    $sum = 0; foreach ($ch in $name.ToCharArray()) { $sum += [int]$ch }
    & (Join-Path $icons 'Make-Icon.ps1') -Sprite (Join-Path $tracker "ironmon_tracker\images\pokemonUpdated\$($g.sprite).png") -Badge $badge -BadgeColor $colors[$sum % $colors.Count] -Out (Join-Path $icons "$name.ico")
}

function CreateProfile {
    NeedClosed
    $g = Pick 'Create a profile: which game?' $catalog.games { "$($_.name)$(if (-not (Test-Path -LiteralPath (Join-Path $roms $_.rom))) { '   (needs a clean ROM)' })" }
    if (-not $g) { return }

    # Start from: this game's rules, your own rules for other games, the tracker's community ones, or a file.
    # (Other games' official rules are left out: they are the same rulesets.)
    $files = @(Get-ChildItem -LiteralPath $rs -Filter *.rnqs | Where-Object { $_.Name -like "$($g.name) *" -or $official -notcontains $_.BaseName } | Sort-Object { $_.Name -notlike "$($g.name) *" }, Name)
    $files += @(Get-ChildItem -LiteralPath (Join-Path $tracker 'ironmon_tracker\RandomizerSettings\Community Rulesets') -Filter "$($g.rules) *.rnqs" -ErrorAction SilentlyContinue)
    $base = Pick 'Start from which rules? (you can change them next)' (@($files) + 'a .rnqs file somewhere else, e.g. from a friend') { if ($_ -is [string]) { $_ } else { $_.BaseName } }
    if (-not $base) { return }
    if ($base -is [string]) {
        $path = (Read-Host "`nDrag the .rnqs file onto this window (or type its path) and press Enter").Trim().Trim('"')
        if (-not $path) { return }
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Can't find $path" }
        $base = Get-Item -LiteralPath $path
    }
    # Rules made from Standard or Ultimate keep the ROM those use, also when copied from one of your own profiles
    $spec = if ($base.DirectoryName -eq $rs -and $official -contains $base.BaseName) { SpecFor $g ($base.BaseName.Substring($g.name.Length + 1)) }
            else { OwnSpec $g (ReadProfiles | Where-Object Name -eq $base.BaseName | Select-Object -First 1) }
    if (-not (RomStep $g @($spec))) { return }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('ironmon-' + [guid]::NewGuid().ToString('N') + '.rnqs')
    Copy-Item -LiteralPath $base.FullName $tmp
    try {
        if (-not (EditRules $tmp)) { return }
        $same = (Sha1 $tmp) -eq (Sha1 $base.FullName)
        $have = @(ReadProfiles)
        # Unchanged rules that are already named for this game can keep their name
        $suggest = if ($same -and $base.DirectoryName -eq $rs -and $base.BaseName -like "$($g.name) *" -and $have.Name -notcontains $base.BaseName) { $base.BaseName }
        while ($true) {
            $name = (Read-Host "`nName for the profile, for example '$($g.name) Kaizo 40'$(if ($suggest) { ". Enter for '$suggest'" })").Trim()
            if (-not $name) { if (-not $suggest) { return }; $name = $suggest }
            if ($name -notmatch '^[A-Za-z0-9][A-Za-z0-9 +()-]{0,39}$') { Say '  Use up to 40 letters, numbers, spaces and + - ( ).' Yellow; continue }
            $to = Join-Path $rs "$name.rnqs"
            $reuse = $same -and $base.FullName -eq $to
            if ($have.Name -contains $name -or $official -contains $name -and -not $reuse -or (Test-Path -LiteralPath $to) -and -not $reuse -or
                (Test-Path -LiteralPath (Join-Path $tracker "$name AutoRandomized.gba")) -or (Test-Path -LiteralPath (AttemptsFile $name))) { Say "  '$name' is already used. Pick another name." Yellow; continue }
            break
        }
        $over = if ($reuse -and $official -contains $name) { ($catalog.runTypes | Where-Object { "$($g.name) $($_.name)" -eq $name }).over } else { PickOver }
        if (-not $over) { return }
        $p = NewProfile $name $g $over $spec.rom
        Say "`nMaking the first randomized game (10-20 seconds)..." Cyan
        if (-not $reuse) { Copy-Item -LiteralPath $tmp $to }
        try { FirstRom $p | Out-Null }
        catch {
            if (-not $reuse) { Remove-Item -LiteralPath $to }
            Remove-Item -LiteralPath $p.Paths.CurrentRom, "$($p.Paths.CurrentRom).log" -ErrorAction SilentlyContinue
            throw
        }
        if (-not (Test-Path -LiteralPath (Join-Path $icons "$name.ico"))) { MakeIcon $name $g }
        NeedClosed    # it may have been opened while the questions were answered
        WriteProfiles (@(ReadProfiles) + $p)
        MakeShortcut $name | Out-Null
        Remember $name $true
        Say "`n  OK  $name is ready, with a shortcut on your desktop." Green
    } finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
}

function EditProfile {
    NeedClosed
    $own = @(ReadProfiles | Where-Object { $_.Mode -eq 'Generate' -and $official -notcontains $_.Name } | Sort-Object Name)
    if (-not $own) { throw 'Only your own profiles can be edited, and there are none yet. Create one from an official ruleset instead.' }
    $p = Pick 'Edit which profile? (official rulesets stay as they are: create a profile from one to change it)' $own { $_.Name }
    if (-not $p) { return }
    if (-not (Test-Path -LiteralPath $p.Paths.Settings)) { throw "Its rules file is missing: $($p.Paths.Settings)" }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('ironmon-' + [guid]::NewGuid().ToString('N') + '.rnqs')
    Copy-Item -LiteralPath $p.Paths.Settings $tmp
    try {
        if (-not (EditRules $tmp)) { return }
        Say "`nThe run is over when $($overText[$p.GameOverCondition])." White
        $over = if ((Read-Host 'Press Enter to keep that, C to change it') -match '^[cC]') { PickOver }
        NeedClosed
        Copy-Item -LiteralPath $tmp $p.Paths.Settings -Force
        if ($over) { $all = @(ReadProfiles); ($all | Where-Object GUID -eq $p.GUID).GameOverCondition = $over; WriteProfiles $all }
        Say "`n  OK  Saved. The new rules start with your next New Run (A + B + Start); the current game stays as it is." Green
    } finally { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
}

function DeleteProfile {
    NeedClosed
    $p = Pick 'Delete which profile?' @(ReadProfiles | Sort-Object Name) { "$($_.Name)   ($(Attempts $_) attempts)" }
    if (-not $p) { return }
    if ((Read-Host "`nDelete '$($p.Name)'? Its files are moved to the Archive folder, not erased. Type yes") -ne 'yes') { return }
    NeedClosed
    $to = Join-Path $root "Archive\Deleted profiles\$($p.Name -replace '[\\/:*?"<>|]', '_') $(Get-Date -Format 'yyyy-MM-dd HHmmss')"
    New-Item -ItemType Directory -Force $to | Out-Null
    $p | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $to 'profile.json') -Encoding UTF8
    WriteProfiles @(ReadProfiles | Where-Object GUID -ne $p.GUID)
    $files = @($p.Paths.CurrentRom, "$($p.Paths.CurrentRom).log", (Join-Path $tracker "$($p.Name) PreviousAttempt.gba"), (Join-Path $tracker "$($p.Name) PreviousAttempt.gba.log"), (AttemptsFile $p.Name), $p.Paths.Tdat, $p.Paths.GachaMon)
    if ($p.Mode -eq 'Generate' -and $official -notcontains $p.Name) { $files += $p.Paths.Settings, (Join-Path $icons "$($p.Name).ico") }    # official rules stay available
    foreach ($f in $files) { if ($f -and (Test-Path -LiteralPath $f -PathType Leaf)) { Move-Item -LiteralPath $f $to } }
    RemoveShortcut $p.Name | Out-Null
    Remember $p.Name $false
    Say "`n  OK  Deleted. Its files are in $to" Green
}

function EmuDir { if (Test-Path -LiteralPath $kitCfg) { $e = (Get-Content -LiteralPath $kitCfg -Raw | ConvertFrom-Json).EmuHawk; if ($e) { return Split-Path $e } }; $bhDir }
function OpenThing {
    $things = @(
        @{ T = 'Kit folder'; P = $root }, @{ T = 'Clean ROMs'; P = $clean }, @{ T = 'Rules (Randomizer Settings)'; P = $rs }
        @{ T = 'BizHawk saves'; P = (Join-Path (EmuDir) 'GBA') }, @{ T = 'Tracker'; P = $tracker }
        @{ T = 'BizHawk on its own'; P = (Join-Path (EmuDir) 'EmuHawk.exe') }, @{ T = 'Setup (add official rulesets, repair)'; P = (Join-Path $root 'Setup.bat') }
    ) | Where-Object { Test-Path -LiteralPath $_.P }
    $t = Pick 'Open what?' $things { $_.T }
    if ($t) { Start-Process $t.P -WorkingDirectory $(if (Test-Path -LiteralPath $t.P -PathType Leaf) { Split-Path $t.P } else { $t.P }) }
}

# From Run History.csv, which the tracker extension Tools\RunHistory.lua adds a line to at every New Run
function ShowStats {
    $file = Join-Path $tracker 'Run History.csv'
    if (-not (Test-Path -LiteralPath $file)) { throw 'No runs saved yet. Start a game from here or its shortcut; every New Run (A + B + Start) then adds the run you just finished.' }
    $all = @(Import-Csv -LiteralPath $file -Encoding UTF8)
    # Always per profile: runs with different games or rules can't be compared
    $groups = @($all | Group-Object Profile | Sort-Object Name)
    $g = if ($groups.Count -gt 1) { Pick 'Stats for which profile?' $groups { '{0,-40} {1,4} runs, best {2} badges' -f $_.Name, $_.Count, ($_.Group | ForEach-Object { [int]$_.Badges } | Measure-Object -Maximum).Maximum } } else { $groups[0] }
    if (-not $g) { return }
    $which = $g.Name; $runs = @($g.Group)
    $played = @($runs | Where-Object Pokemon)
    Say "`n=== $which ===" Cyan
    Say "  Runs saved      $($runs.Count)$(if ($runs.Count -gt $played.Count) { " ($($runs.Count - $played.Count) restarted before getting a Pokemon)" })" White
    if (-not $played) { return }
    $count = { param($r) @($played | Where-Object Result -eq $r).Count }
    Say "  Won / lost / quit   $(& $count 'Won') / $(& $count 'Lost') / $(& $count 'Quit')" White
    Say ('  Average         level {0:0.#}, {1:0.#} badges, {2:0.#} trainers beaten' -f ($played | Measure-Object Level -Average).Average, ($played | Measure-Object Badges -Average).Average, ($played | Measure-Object Trainers -Average).Average) White
    $min = ($played | ForEach-Object { [int]$_.Minutes } | Measure-Object -Sum).Sum
    Say ('  Time played     {0:0.#} hours, {1:0} minutes per run' -f ($min / 60), ($min / $played.Count)) White
    $line = { param($r) "#$($r.Run)  $($r.Pokemon) Lv.$($r.Level), $($r.Badges) badge$(if ($r.Badges -ne '1') { 's' }), $($r.Result.ToLower())$(if ($r.BeatenBy) { " to $($r.BeatenBy)" })$(if ($r.Location) { " ($($r.Location))" })" }
    Say "`n  Best runs" Cyan
    $played | Sort-Object { $_.Result -eq 'Won' }, { [int]$_.Badges }, { [int]$_.Trainers }, { [int]$_.Level } -Descending | Select-Object -First 3 | ForEach-Object { Say "    $(& $line $_)" White }
    Say "`n  Runs that got at least this many badges" Cyan
    foreach ($b in 1..8) {
        $n = @($played | Where-Object { [int]$_.Badges -ge $b }).Count
        if ($n) { Say ('    {0}  {1,4}  {2,3:0}%  {3}' -f $b, $n, (100 * $n / $played.Count), ('#' * [math]::Ceiling(30 * $n / $played.Count))) White }
        elseif ($b -eq 1) { Say '    None yet' White }
    }
    $top = { param($title, $values)
        $g = @($values | Where-Object { $_ } | Group-Object | Sort-Object @{ e = 'Count'; Descending = $true }, Name | Select-Object -First 5)
        if ($g) { Say "`n  $title" Cyan; $g | ForEach-Object { Say ('    {0,4}x  {1}' -f $_.Count, $_.Name) White } } }
    & $top 'Most used Pokemon' $played.Pokemon
    & $top 'Beaten most by' @($played.BeatenBy | Where-Object { $_ } | ForEach-Object { $_ -replace ': .*$' })
    & $top 'Runs end most often at' @($played | Where-Object Result -eq 'Lost').Location
    Say "`n  Last runs" Cyan
    $played | Select-Object -Last 5 | ForEach-Object { Say "    $(& $line $_)" White }
    Say "`n  Everything is in $file (opens in Excel; close it there before pressing New Run)."
}

while ($true) {
    $list = @(ReadProfiles | Sort-Object Name)
    Say "`n==================== IRONMON MANAGER ====================" Cyan
    if (-not $list) { Say '  No profiles yet. Press C to create one.' }
    for ($i = 0; $i -lt $list.Count; $i++) { Say ('   {0,2}. {1,-40} {2,5} attempts' -f ($i + 1), $list[$i].Name, (Attempts $list[$i])) White }
    Say "`n   C  Create a profile (game, rules, icon, shortcut)`n   E  Edit a profile's rules`n   D  Delete a profile`n   S  Run stats`n   O  Open a folder or program`n   Q  Quit"
    $k = (Read-Host "`nType a number to play, or a letter").Trim()
    try {
        $x = 0
        if ([int]::TryParse($k, [ref]$x)) {
            if ($x -lt 1 -or $x -gt $list.Count) { throw "There is no number $x." }
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $launcher -Profile $list[$x - 1].Name
        }
        elseif ($k -eq 'c') { CreateProfile }
        elseif ($k -eq 'e') { EditProfile }
        elseif ($k -eq 'd') { DeleteProfile }
        elseif ($k -eq 's') { ShowStats }
        elseif ($k -eq 'o') { OpenThing }
        elseif ($k -eq 'q') { exit }
    } catch { Say "`n  $($_.Exception.Message)" Red }
}
