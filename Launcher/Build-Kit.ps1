# Builds "Ironmon Kit.zip" in the Pokemon folder: everything a friend needs except BizHawk, Java and the games themselves.
# Right-click -> Run with PowerShell (or: powershell -ExecutionPolicy Bypass -File Build-Kit.ps1). Re-run any time things change.
$ErrorActionPreference = 'Stop'
$P     = Split-Path $PSScriptRoot
$stage = Join-Path $env:TEMP 'IronmonKitBuild'
$kit   = Join-Path $stage 'Ironmon Kit'
$zip   = Join-Path $P 'Ironmon Kit.zip'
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
$clear = @{ WebSocketIP = ''; CommandRoles = ''; AutoConnectStartup = 'false'; Active_Profile = ''; Settings_File = ''; Source_ROM = ''; Randomizer_JAR = ''; ROMs_Folder = '' }
foreach ($k in $clear.Keys) { $v = $clear[$k]; $ini = [regex]::Replace($ini, "(?m)^$k=[^\r\n]*", { param($m) "$k=$v" }) }
[IO.File]::WriteAllText("$kit\IronmonTracker\Settings.ini", $ini)
# Randomizer (its config.ini only holds your own folder paths)
RC "$P\PokeRandoZX-v4_6_1" "$kit\PokeRandoZX-v4_6_1" -xf @('config.ini','error_*.txt')
# The four profiles' settings, launcher, icons, tools, patches
$names = 'FireRed Kaizo 30','FireRed Kaizo 50','Emerald Kaizo 50','Emerald Nuzlocke'
New-Item -ItemType Directory -Force "$kit\Randomizer Settings","$kit\Launcher\Icons","$kit\Launcher\Tools","$kit\Patches","$kit\ROMs" | Out-Null
foreach ($n in $names) { Copy-Item -LiteralPath "$P\Randomizer Settings\$n.rnqs" "$kit\Randomizer Settings\"; Copy-Item -LiteralPath "$P\Launcher\Icons\$n.ico" "$kit\Launcher\Icons\" }
Copy-Item "$P\Launcher\Icons\Make-Icon.ps1" "$kit\Launcher\Icons\"
Copy-Item "$P\Launcher\Start-Ironmon.ps1","$P\Launcher\Start Ironmon.bat" "$kit\Launcher\"
Copy-Item "$P\Launcher\Tools\*.class","$P\Launcher\Tools\*.java" "$kit\Launcher\Tools\"
Copy-Item "$P\Patches\*" "$kit\Patches\"
Copy-Item "$PSScriptRoot\Kit\Setup.ps1","$PSScriptRoot\Kit\Setup.bat","$PSScriptRoot\Kit\README.txt" "$kit\"
# Without the FireRed patch the kit can only take an already-patched FireRed ROM: say so in the README
if (-not (Get-ChildItem "$P\Patches" -Filter 'FireRed*')) {
    $r = [IO.File]::ReadAllText("$kit\README.txt")
    $r = $r.Replace('FireRed  -> Pokemon FireRed (USA) v1.1     (or a FireRed ROM that already has the "4 Dev" patch)',
                    'FireRed  -> a FireRed ROM that already has the "4 Dev" patch (this version of the kit can''t patch a clean FireRed yet)')
    $r = $r.Replace('        FireRed: https://github.com/pret/pokefirered   - follow INSTALL.md, then run:  make firered_rev1' + "`r`n", '')
    $r = $r.Replace('They build pokeemerald.gba / pokefirered_rev1.gba; pick those in Setup.', 'It builds pokeemerald.gba; pick that in Setup. (FireRed needs the patched ROM, see above.)')
    [IO.File]::WriteAllText("$kit\README.txt", $r)
}
# Safety net: no ROMs or saves may end up in the zip
$bad = Get-ChildItem $kit -Recurse -File -Include *.gba,*.sav,*.SaveRAM,*.State
if ($bad) { throw "Refusing to build, found: $($bad.FullName -join ', ')" }
Remove-Item $zip -ErrorAction SilentlyContinue
Compress-Archive -Path $kit -DestinationPath $zip
Remove-Item $stage -Recurse -Force
$fr = if (Get-ChildItem "$P\Patches" -Filter 'FireRed*') { 'included' } else { 'MISSING - your friend will need an already-patched FireRed ROM' }
Write-Host "Built $zip ($([math]::Round((Get-Item $zip).Length / 1MB, 1)) MB)`nFireRed patch: $fr"
