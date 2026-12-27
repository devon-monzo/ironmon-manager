# Builds dist\Ironmon-Kit.zip (a build artefact, not in git): everything a friend needs except the games themselves
# (Setup downloads BizHawk and Java).
# Right-click -> Run with PowerShell (or: powershell -ExecutionPolicy Bypass -File Build-Kit.ps1). Re-run any time things change.
$ErrorActionPreference = 'Stop'
$P     = Split-Path $PSScriptRoot
$stage = Join-Path $env:TEMP 'IronmonKitBuild'
$kit   = Join-Path $stage 'Ironmon Kit'
$zip   = Join-Path $P 'dist\Ironmon-Kit.zip'
Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $kit | Out-Null
function RC($from, $to, [string[]]$xf = @(), [string[]]$xd = @()) {
    $a = @($from, $to, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP'); if ($xf) { $a += '/XF'; $a += $xf }; if ($xd) { $a += '/XD'; $a += $xd }
    & robocopy @a | Out-Null; if ($LASTEXITCODE -ge 8) { throw "robocopy failed: $from" }
}
# Tracker, minus ROMs, your saves/notes/collection/logs and machine-specific files
RC "$P\IronmonTracker" "$kit\IronmonTracker" -xf @('*.gba','*.log','*Attempts.txt','RandomizerErrorLog.txt','*.bak*','NewRunProfiles.json*',
    'crashreport.txt','errorlog.txt','knownworkingdir.txt','osexecute-output.txt','*.tdat','*.gccg','*.State') -xd @('saved_games','backup_saves')
foreach ($d in 'saved_games','backup_saves','tracker_notes','gachamon') { New-Item -ItemType Directory -Force "$kit\IronmonTracker\$d" | Out-Null }
# Tracker settings: keep your options/theme, clear stream connection details and paths (Setup fills the paths in)
$ini = [IO.File]::ReadAllText("$kit\IronmonTracker\Settings.ini")
$clear = @{ Java_Path = 'java'; WebSocketIP = ''; CommandRoles = ''; AutoConnectStartup = 'false'; Active_Profile = ''; Settings_File = ''; Source_ROM = ''; Randomizer_JAR = ''; ROMs_Folder = '' }
foreach ($k in $clear.Keys) { $v = $clear[$k]; $ini = [regex]::Replace($ini, "(?m)^$k=[^\r\n]*", { param($m) "$k=$v" }) }
[IO.File]::WriteAllText("$kit\IronmonTracker\Settings.ini", $ini)
# Randomizer (its config.ini only holds your own folder paths)
RC "$P\PokeRandoZX-v4_6_1" "$kit\PokeRandoZX-v4_6_1" -xf @('config.ini','error_*.txt')
# Only the official rulesets: your own rules and icons stay out of the kit.
# Everything in the catalog must have its settings and icon, or a friend's Setup would break on it
$catalog = Get-Content "$P\Launcher\catalog.json" -Raw | ConvertFrom-Json
New-Item -ItemType Directory -Force "$kit\Randomizer Settings","$kit\Launcher\Icons","$kit\Launcher\Tools","$kit\ROMs\Clean" | Out-Null
foreach ($g in $catalog.games) {
    foreach ($t in $catalog.runTypes) {
        $n = "$($g.name) $($t.name)"
        Copy-Item -LiteralPath "$P\Randomizer Settings\$n.rnqs" "$kit\Randomizer Settings\"
        Copy-Item -LiteralPath "$P\Launcher\Icons\$n.ico" "$kit\Launcher\Icons\"
    }
}
Copy-Item "$P\Launcher\Icons\Make-Icon.ps1","$P\Launcher\Icons\Ironmon Manager.ico" "$kit\Launcher\Icons\"
Copy-Item "$P\Launcher\Start-Ironmon.ps1","$P\Launcher\Start Ironmon.bat","$P\Launcher\catalog.json","$P\Launcher\Common.ps1","$P\Launcher\Manager.ps1","$P\Launcher\Ironmon Manager.bat" "$kit\Launcher\"
Copy-Item "$P\Launcher\Tools\*.class","$P\Launcher\Tools\*.java" "$kit\Launcher\Tools\"
Copy-Item "$PSScriptRoot\Kit\Setup.ps1","$PSScriptRoot\Kit\Setup.bat","$PSScriptRoot\Kit\README.txt" "$kit\"
Copy-Item "$PSScriptRoot\Kit\Licenses\PokeRandoZX LICENSE.txt" "$kit\PokeRandoZX-v4_6_1\LICENSE.txt"
# Safety net: no ROMs, saves or patches (not ours to pass on; Setup downloads them) may end up in the zip
$bad = Get-ChildItem $kit -Recurse -File -Include *.gba,*.ips,*.ups,*.bps,*.sav,*.SaveRAM,*.State
if ($bad) { throw "Refusing to build, found: $($bad.FullName -join ', ')" }
New-Item -ItemType Directory -Force (Split-Path $zip) | Out-Null
Remove-Item $zip -ErrorAction SilentlyContinue
Compress-Archive -Path $kit -DestinationPath $zip
Remove-Item $stage -Recurse -Force
Write-Host "Built $zip ($([math]::Round((Get-Item $zip).Length / 1MB, 1)) MB)"
