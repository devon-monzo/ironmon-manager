# Ironmon Kit

One-click setup for randomized Ironmon runs of the five GBA Pokemon games, on Windows with BizHawk and the Ironmon Tracker.

## [Download Ironmon-Kit.zip](../../releases/latest/download/Ironmon-Kit.zip)

1. Extract the zip somewhere permanent, then double-click `Setup.bat`.
2. Pick your games and rulesets. Setup downloads the emulator and Java, asks for your own clean ROMs (not included), and patches them.
3. Play from the shortcuts on your desktop.

Use the link above, not GitHub's green **Code** button: that one only has the source and won't run.

Players' instructions are in [Launcher/Kit/README.txt](Launcher/Kit/README.txt); the folder layout is in [README.txt](README.txt).

## Build

The kit zip is a build artefact: `dist/Ironmon-Kit.zip`, not in git. From WSL, in this folder:

```sh
powershell.exe -NoProfile -ExecutionPolicy Bypass -File Launcher/Build-Kit.ps1
```

Two third-party programs are not in git but must be in this folder to build:

| Folder | What |
|---|---|
| `IronmonTracker/` | [Ironmon Tracker](https://github.com/besteon/Ironmon-Tracker) 9.4.0 |
| `PokeRandoZX-v4_6_1/` | [Universal Pokemon Randomizer ZX](https://github.com/Ajarmar/universal-pokemon-randomizer-zx) 4.6.1 |

ROMs are never committed or packed: `.gitignore` is an allowlist, and the build stops if it finds one. Patches are downloaded from their author, never packed.

To publish a new version, build, commit and push, then:

```sh
gh release create v1.2 "dist/Ironmon-Kit.zip" --generate-notes
```

## Where things are

- `Launcher/catalog.json`: games, run types, patches and ROM checksums
- `Launcher/Kit/Setup.ps1`: what a player runs
- `Launcher/Manager.ps1`: the Ironmon Manager (create, edit, play, back up)
- `Launcher/Common.ps1`: shared by Setup and the Manager
- `Launcher/Start-Ironmon.ps1`: what the shortcuts run
- `Randomizer Settings/`, `Launcher/Icons/`: the files the catalog names

Only the official Ironmon rulesets are tracked. Personal rules and icons are ignored by git and left out of the kit.

## Credits

This kit only puts other people's work together:

- [Faster FireRed and Faster Emerald](https://github.com/DrMaple), by DrMaple (with thanks to fusecv and Swoadz) (not included: Setup downloads them from DrMaple's releases)
- [Ironmon Tracker](https://github.com/besteon/Ironmon-Tracker), by besteon and contributors (included, MIT licence)
- [Universal Pokemon Randomizer ZX](https://github.com/Ajarmar/universal-pokemon-randomizer-zx), by Ajarmar and contributors, based on Dabomstew's randomizer (included, GPL-3.0 licence)
- [BizHawk](https://github.com/TASEmulators/BizHawk), by TASEmulators (downloaded by Setup)
- [Ironmon challenge](https://ironmon.gg), by iateyourpie and the Ironmon community (the rules)

Not affiliated with Nintendo, Game Freak or The Pokemon Company.
