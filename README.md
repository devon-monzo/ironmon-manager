# Ironmon Kit

One-click setup for randomized FireRed and Emerald runs (Nuzlocke, Kaizo, Ironmon) on Windows with BizHawk and the Ironmon Tracker.
Players' instructions are in [Launcher/Kit/README.txt](Launcher/Kit/README.txt); the folder layout is in [README.txt](README.txt).

## Build

The kit zip is a build artefact: `dist/Ironmon Kit.zip`, not in git. From WSL, in this folder:

```sh
powershell.exe -NoProfile -ExecutionPolicy Bypass -File Launcher/Build-Kit.ps1
```

Two third-party programs are not in git but must be in this folder to build:

| Folder | What |
|---|---|
| `IronmonTracker/` | [Ironmon Tracker](https://github.com/besteon/Ironmon-Tracker) 9.4.0 |
| `PokeRandoZX-v4_6_1/` | [Universal Pokemon Randomizer ZX](https://github.com/Ajarmar/universal-pokemon-randomizer-zx) 4.6.1 |

ROMs are never committed or packed: `.gitignore` is an allowlist, and the build stops if it finds one.

## Where things are

- `Launcher/catalog.json`: games, run types, patches and ROM checksums
- `Launcher/Kit/Setup.ps1`: what a player runs
- `Launcher/Start-Ironmon.ps1`: what the shortcuts run
- `Patches/`, `Randomizer Settings/`, `Launcher/Icons/`: the files the catalog names
