IRONMON KIT
===========

1. Right-click "Ironmon-Kit.zip" -> Extract All... and extract it somewhere permanent
   (for example Documents\Ironmon Kit). Don't run it from inside the zip.

2. Open the extracted folder and double-click Setup.bat.
   (If Windows says "Windows protected your PC": More info -> Run anyway.)

3. Pick your games (FireRed, LeafGreen, Ruby, Sapphire, Emerald) and the shortcuts you want: type the
   numbers to tick or untick, then press Enter. Each game has the official Ironmon rulesets: Standard,
   Ultimate, Kaizo, Survival and Super Kaizo (rules: https://ironmon.gg). Want your own? See below.

   Setup then gets everything ready. Anything you already have is ticked off automatically:
     - BizHawk (EmuHawk)          finds the one you have, wherever it is, or downloads 2.11
     - Ironmon Tracker            downloads the newest version
     - Randomizer                 downloads Universal Pokemon Randomizer ZX 4.6.1
     - Java                       downloaded into this kit's folder if you don't have it
     - Visual C++ Redistributable Microsoft's installer; Windows asks for permission, click Yes
     - .NET Framework 4.8         Windows 10/11 already has it
     - Your ROMs                  press P to pick each one, or put them in ROMs\Clean yourself
   If a download fails, or you'd rather do it yourself, it shows the steps and waits.

   Only clean, unpatched ROMs are needed. For FireRed and Emerald, Setup downloads DrMaple's "Faster"
   patch and applies it to a copy. The other games are played as they are.

4. Double-click a shortcut to play. Close BizHawk before switching to another one.
   When you lose, press the tracker's New Run combo (A + B + Start) for the next seed.

Already have a kit and downloaded a newer zip? Extract it anywhere and run its Setup.bat: it finds the kit you have and
updates it, keeping your profiles, attempts, saves and ROMs. Then you can delete the newly extracted folder.

Run Setup.bat again any time, it only changes what needs changing: to add or remove shortcuts, to update the tracker, after moving this folder, or if one stops working.
Unticking one only removes its shortcut; its attempts and saves stay. If Setup fails, Setup.log says why.
Start the game from the shortcuts, not EmuHawk.exe, or New Run may not find Java.


IRONMON MANAGER
---------------
The "Ironmon Manager" shortcut on your desktop does everything else from one window:
  - Play any profile and see its attempts
  - Create a profile: pick a game, start from any ruleset (or a friend's .rnqs file), change the rules,
    name it. It makes the icon, the first game and the desktop shortcut too.
  - Edit your own profiles' rules, or delete a profile (its files go to the Archive folder)
  - Run stats: best runs, how far you get (10 milestones, from the first rival to Champion), dry streaks,
    who or where you lose most and what your deepest runs had in common. A run is added when you press New Run
    (A + B + Start); runs from before this version aren't in it
  - Update: a yellow line tells you when a newer version of this kit is out. Press U to see what's new and install it;
    your profiles, attempts, saves, ROMs and run stats are kept. N shows the patch notes of the last few versions
  - Open the folders and programs you might need
To share your rules, send the .rnqs file from the Randomizer Settings folder.


GETTING YOUR ROMs
-----------------
The games aren't included; you use your own copy:
  FireRed   -> Pokemon FireRed (USA) v1.1   (v1.0 will not work)
  LeafGreen -> Pokemon LeafGreen (USA) v1.0 or v1.1
  Ruby      -> Pokemon Ruby (USA) v1.0, v1.1 or v1.2
  Sapphire  -> Pokemon Sapphire (USA) v1.0, v1.1 or v1.2
  Emerald   -> Pokemon Emerald (USA, Europe)
Setup tells you if a file is the wrong version or not clean.

Two ways to make your own copy:

  - From your cartridge: a cartridge reader such as the GB Operator, or a GBxCart RW with its
    FlashGBX software, copies a cartridge you own to a .gba file.
  - All of them can also be built from the free decompilation projects (follow INSTALL.md in each):
      https://github.com/pret/pokefirered   make firered_rev1, or make leafgreen_rev1
      https://github.com/pret/pokeruby      make ruby_rev2, or make sapphire_rev2
      https://github.com/pret/pokeemerald   make


CREDITS
-------
This kit only puts other people's work together:
  Faster FireRed and Faster Emerald, by DrMaple (with thanks to fusecv and Swoadz)
      https://github.com/DrMaple  (not included: Setup downloads them from DrMaple's releases)
  Ironmon Tracker, by besteon and contributors
      https://github.com/besteon/Ironmon-Tracker  (downloaded by Setup; its ruleset files and sprites are included, MIT licence)
  Universal Pokemon Randomizer ZX, by Ajarmar and contributors, based on Dabomstew's randomizer
      https://github.com/Ajarmar/universal-pokemon-randomizer-zx  (downloaded by Setup, GPL-3.0 licence)
  BizHawk, by TASEmulators
      https://github.com/TASEmulators/BizHawk  (downloaded by Setup)
  Ironmon challenge, by iateyourpie and the Ironmon community
      https://ironmon.gg  (the rules)
Not affiliated with Nintendo, Game Freak or The Pokemon Company.
