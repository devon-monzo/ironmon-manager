POKEMON FOLDER LAYOUT
=====================

Desktop shortcuts (all open BizHawk with the Ironmon Tracker running)
  Each one uses ONE name everywhere: shortcut = icon (Launcher\Icons\<name>.ico) = tracker profile
  = settings file (Randomizer Settings\<name>.rnqs) = generated ROM (IronmonTracker\<name> AutoRandomized.gba)
  = attempts counter (IronmonTracker\<name> Attempts.txt) = BizHawk save (BizHawk...\GBA\SaveRAM\<name> AutoRandomized.SaveRAM)

  FireRed Kaizo 30   trainer levels +30%, wild +50%   ROM: FireRed 4 Dev patched.gba        game over: lead faints
  FireRed Kaizo 50   same as Kaizo 30 but trainers +50%  ROM: FireRed 4 Dev patched.gba     game over: lead faints
  Emerald Kaizo 50   same settings as FireRed Kaizo 50    ROM: Pokemon - Emerald (patched).gba game over: lead faints
  Emerald Nuzlocke   your Nuzlocke settings               ROM: Pokemon - Emerald (patched).gba game over: whole party faints

  The shortcut switches the tracker to its profile (same as picking it in the tracker's New Run menu),
  so the counter and New Run generation use that profile's settings.
  Close BizHawk before switching: the tracker saves its settings on exit and would undo the switch.
  To add one: put <name>.rnqs in Randomizer Settings, add a profile with that name in the tracker
  (gear icon -> New Run), make <name>.ico with Make-Icon.ps1, copy a shortcut and change -Profile "<name>" and its icon.

Folders
  BizHawk-2.11-win-x64\   the emulator
  IronmonTracker\         the tracker. It writes each new run's ROM here as "<settings name> AutoRandomized.gba"
                          (e.g. "FireRed Kaizo 30 AutoRandomized.gba"). Don't move those; the tracker always writes here.
  PokeRandoZX-v4_6_1\     the randomizer (PokeRandoZX.jar) the tracker runs on each new run
  ROMs\                   source ROMs the randomizer starts from (also playable as plain, unrandomized games)
  Randomizer Settings\   one .rnqs per profile, named like the profile
  Launcher\               Start-Ironmon.ps1   the script the shortcuts run
                          Start Ironmon.bat   double-click = last used profile; drag a ROM onto it = that ROM
                          Icons\              shortcut icons + Make-Icon.ps1 to make more
                          Tools\RnqsTool      makes .rnqs variants (see below)
  Patches\                ROM patch files the friend kit uses (file names are in Launcher\catalog.json)
  decomps\                pokefirered decomp project
  Archive\                old ROMs, old settings, zips, leftovers from deleted profiles, backups

Adjusting things manually
  Change a profile's settings/ROM:  in the tracker, gear icon -> New Run -> edit profile.
                                    (Profiles live in IronmonTracker\ironmon_tracker\NewRunProfiles.json; edit only with BizHawk closed.)
  New shortcut for a profile:       copy a shortcut, change the -Profile "<profile name>" part of its Target, change its icon.
  New level % settings file (cmd, from this folder):
      java -cp "PokeRandoZX-v4_6_1\PokeRandoZX.jar;Launcher\Tools" RnqsTool levels "Randomizer Settings\FireRed Kaizo 30.rnqs" "Randomizer Settings\New Name.rnqs" 40
  Check what a settings file does:
      java -cp "PokeRandoZX-v4_6_1\PokeRandoZX.jar;Launcher\Tools" RnqsTool info "Randomizer Settings\FireRed Kaizo 30.rnqs"
  New icon (PowerShell):
      Launcher\Icons\Make-Icon.ps1 -Sprite IronmonTracker\ironmon_tracker\images\pokemonUpdated\<id>.png -Badge K40 -Out Launcher\Icons\X.ico
      (sprite ids use the game's internal numbering, e.g. Charizard 6, Rayquaza 406)


Sharing with a friend (dist\Ironmon Kit.zip)
  Run Launcher\Build-Kit.ps1 (right-click -> Run with PowerShell) to rebuild dist\Ironmon Kit.zip after any change.
  The zip has the tracker, randomizer, settings, launcher, icons and patches, but no ROMs, saves or BizHawk.
  Your friend unzips it and runs Setup.bat: they pick games and shortcuts, Setup downloads BizHawk and Java,
  asks for their clean ROMs and patches them. Setup source: Launcher\Kit\.
  Games, run types, patches and checksums are listed in Launcher\catalog.json. To add a run type: add it there, then
  add "<game> <run type>.rnqs" to Randomizer Settings and "<game> <run type>.ico" to Launcher\Icons, for every game.
