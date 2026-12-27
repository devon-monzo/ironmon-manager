IRONMON KIT
===========

1. Right-click "Ironmon Kit.zip" -> Extract All... and extract it somewhere permanent
   (for example Documents\Ironmon Kit). Don't run it from inside the zip.

2. Open the extracted folder and double-click Setup.bat.
   (If Windows says "Windows protected your PC": More info -> Run anyway.)

3. Follow the steps in the Setup window. For each one it tells you exactly what to do and where
   to put files, then waits. Press Enter when you've done it and it checks. If something's missing
   it tells you and lets you try again. Press O on a step to open the page or folder it mentions.

   The steps (anything you already have is ticked off automatically):
     - Java                      (the randomizer needs it)
     - .NET Framework 4.8        (BizHawk needs it; Windows 10/11 already has it)
     - Visual C++ Redistributable (BizHawk needs it)
     - BizHawk 2.11              extract it into the BizHawk-2.11-win-x64 folder in this kit
     - Your ROMs                 put them in the ROMs folder in this kit; Setup patches them

   Then it makes the tracker profiles, the first randomized game for each, and these shortcuts
   on your desktop:
     FireRed Kaizo 30   trainer levels +30%, wild +50%, game over when your lead faints
     FireRed Kaizo 50   trainer levels +50%, wild +50%, game over when your lead faints
     Emerald Kaizo 50   trainer levels +50%, wild +50%, game over when your lead faints
     Emerald Nuzlocke   random trainers + area-random wild Pokemon, game over when the whole party faints

4. Double-click a shortcut to play. Close BizHawk before switching to another one.
   When you lose, press the tracker's New Run combo (A + B + Start) for the next seed.

Run Setup.bat again any time: to add a game you skipped, after moving this folder, or if a shortcut stops working.


GETTING YOUR ROMs
-----------------
The games aren't included; you use your own copy. Setup says which version each game needs.
Two ways to make your own copy:

  - From your cartridge: a cartridge reader such as the GB Operator, or a GBxCart RW with its
    FlashGBX software, copies a cartridge you own to a .gba file.
  - Emerald can also be built from the free decompilation project:
      https://github.com/pret/pokeemerald  (follow INSTALL.md, then run: make)  -> pokeemerald.gba
