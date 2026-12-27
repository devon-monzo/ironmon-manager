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
  To add or change one, use the Ironmon Manager (desktop shortcut, or Launcher\Ironmon Manager.bat): it creates, edits,
  plays and deletes profiles, and opens the folders below.

Folders
  BizHawk-2.11-win-x64\   the emulator
  IronmonTracker\         the tracker. It writes each new run's ROM here as "<settings name> AutoRandomized.gba"
                          (e.g. "FireRed Kaizo 30 AutoRandomized.gba"). Don't move those; the tracker always writes here.
  PokeRandoZX-v4_6_1\     the randomizer (PokeRandoZX.jar) the tracker runs on each new run
  ROMs\                   source ROMs the randomizer starts from (also playable as plain, unrandomized games)
  Randomizer Settings\   one .rnqs per profile, named like the profile
  Launcher\               Ironmon Manager.bat  create, edit, play (Manager.ps1; Common.ps1 is shared with Setup)
                          Start-Ironmon.ps1   the script the shortcuts run
                          Start Ironmon.bat   double-click = last used profile; drag a ROM onto it = that ROM
                          Icons\              shortcut icons + Make-Icon.ps1 to make more
                          Tools\RnqsTool      reads and changes .rnqs rules for the Manager
                          Tools\RunHistory.lua  tracker extension that adds each run to IronmonTracker\Run History.csv (S in the Manager)
  Patches\                ROM patches by DrMaple, downloaded when needed (links are in Launcher\catalog.json); not in git or the zip
  decomps\                pokefirered decomp project
  Archive\                old ROMs, old settings, zips, leftovers from deleted profiles, backups

Sharing with a friend (dist\Ironmon-Kit.zip)
  Run Launcher\Build-Kit.ps1 to rebuild dist\Ironmon-Kit.zip after any change.
  The zip only has Setup, the Manager, the official rulesets and icons. Setup downloads everything else.
  Your own rules (anything not named "<game> Ironmon ...") stay out of the zip and out of git. Send a friend the .rnqs
  file instead; the Manager can create a profile from it.
  Your friend unzips it and runs Setup.bat: they pick games and shortcuts, Setup finds or downloads the programs,
  asks for their clean ROMs and patches them. Setup source: Launcher\Kit\.
  Games, run types, patches and checksums are listed in Launcher\catalog.json. To add a run type: add it there, then
  add "<game> <run type>.rnqs" to Randomizer Settings and "<game> <run type>.ico" to Launcher\Icons, for every game.
