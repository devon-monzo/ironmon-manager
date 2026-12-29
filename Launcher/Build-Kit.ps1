# Builds dist\Ironmon-Kit.zip (a build artefact, not in git): Setup, the Manager, the official rulesets and icons.
# Setup downloads the rest (tracker, randomizer, BizHawk, Java, patches), so this builds from a fresh git clone.
# Right-click -> Run with PowerShell (or: powershell -ExecutionPolicy Bypass -File Build-Kit.ps1). Re-run any time things change.
# To publish: raise Launcher\version.txt (everyone's Manager compares it with the newest release's tag, so they must match), build, commit, push, then
#   gh release create v<version> "dist/Ironmon-Kit.zip" --notes "- What changed"     (the Manager shows these notes to everyone as the patch notes)
$ErrorActionPreference = 'Stop'
$P     = Split-Path $PSScriptRoot
$stage = Join-Path $env:TEMP 'IronmonKitBuild'
$kit   = Join-Path $stage 'Ironmon Kit'
$zip   = Join-Path $P 'dist\Ironmon-Kit.zip'
Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $kit | Out-Null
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
Copy-Item "$P\Launcher\Start-Ironmon.ps1","$P\Launcher\Start Ironmon.bat","$P\Launcher\catalog.json","$P\Launcher\version.txt","$P\Launcher\Tracker Settings.ini","$P\Launcher\Common.ps1","$P\Launcher\Manager.ps1","$P\Launcher\Ironmon Manager.bat" "$kit\Launcher\"
Copy-Item "$P\Launcher\Tools\*.class","$P\Launcher\Tools\*.java","$P\Launcher\Tools\*.lua" "$kit\Launcher\Tools\"
Copy-Item "$PSScriptRoot\Kit\Setup.ps1","$PSScriptRoot\Kit\Setup.bat","$PSScriptRoot\Kit\README.txt" "$kit\"
Copy-Item "$P\Launcher\Licenses" "$kit\Launcher\" -Recurse
# Safety net: no ROMs, saves or patches (not ours to pass on; Setup downloads them) may end up in the zip
$bad = Get-ChildItem $kit -Recurse -File -Include *.gba,*.ips,*.ups,*.bps,*.sav,*.SaveRAM,*.State
if ($bad) { throw "Refusing to build, found: $($bad.FullName -join ', ')" }
New-Item -ItemType Directory -Force (Split-Path $zip) | Out-Null
Remove-Item $zip -ErrorAction SilentlyContinue
Compress-Archive -Path $kit -DestinationPath $zip
Remove-Item $stage -Recurse -Force
Write-Host "Built $zip ($([math]::Round((Get-Item $zip).Length / 1MB, 1)) MB)"
