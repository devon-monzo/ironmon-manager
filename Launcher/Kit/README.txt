IRONMON KIT
===========

1. Right-click "Ironmon Kit.zip" -> Extract All... and extract it somewhere permanent
   (for example Documents\Ironmon Kit). Don't run it from inside the zip.

2. Open the extracted folder and double-click Setup.bat.
   (If Windows says "Windows protected your PC": More info -> Run anyway.)

3. Pick your games (FireRed, Emerald) and the shortcuts you want: type the numbers to tick or untick,
   then press Enter. For each game there is:
     Nuzlocke              random trainers and wild Pokemon, normal levels, game over when the whole party faints
     Kaizo 30 / Kaizo 50   trainer levels +30% / +50%, wild +50%, game over when your lead faints
     Ironmon Standard, Ultimate, Kaizo, Survival, Super Kaizo    the official rulesets (rules: https://ironmon.gg)

   Setup then gets everything ready. Anything you already have is ticked off automatically:
     - Java                       downloaded into this kit's folder
     - BizHawk 2.11 (EmuHawk)     downloaded into this kit's folder
     - Visual C++ Redistributable Microsoft's installer; Windows asks for permission, click Yes
     - .NET Framework 4.8         Windows 10/11 already has it
     - Your ROMs                  press P to pick each one, or put them in ROMs\Clean yourself
   If a download fails, or you'd rather do it yourself, it shows the steps and waits.

   Only clean, unpatched ROMs are needed. The patches are in the Patches folder and Setup applies them
   to a copy.

4. Double-click a shortcut to play. Close BizHawk before switching to another one.
   When you lose, press the tracker's New Run combo (A + B + Start) for the next seed.

Run Setup.bat again any time: to add or remove shortcuts, after moving this folder, or if one stops working.
Unticking one only removes its shortcut; its attempts and saves stay. If Setup fails, Setup.log says why.
Start the game from the shortcuts, not EmuHawk.exe, or New Run may not find Java.


GETTING YOUR ROMs
-----------------
The games aren't included; you use your own copy:
  FireRed  -> Pokemon FireRed (USA) v1.1   (v1.0 will not work)
  Emerald  -> Pokemon Emerald (USA, Europe)
Setup tells you if a file is the wrong version or not clean.

Two ways to make your own copy:

  - From your cartridge: a cartridge reader such as the GB Operator, or a GBxCart RW with its
    FlashGBX software, copies a cartridge you own to a .gba file.
  - Both can also be built from the free decompilation projects (follow INSTALL.md in each):
      https://github.com/pret/pokefirered   then run: make firered_rev1   -> pokefirered_rev1.gba
      https://github.com/pret/pokeemerald   then run: make                -> pokeemerald.gba
