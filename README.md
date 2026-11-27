# SSX Tricky for iPhone

A native iPhone port of **SSX Tricky** (original Xbox, US release), made by *static recompilation*: the game's Xbox
program is translated to C and compiled into a real iOS app, instead of being emulated. It's built on
[OpenTrickyNX](https://github.com/DevCrashDay/OpenTrickyNX) (the Switch port of
[OpenTricky](https://github.com/GiZcesi/OpenTricky)), with the graphics on Vulkan through MoltenVK, and runs at a
steady **60 or 120 frames per second** with **HD textures**, **touch controls**, **controller support** and an
in-game **settings panel**.

> **This is a hobby project, released as is.** It was built and tested on one iPhone (an iPhone Duo). It may not work
> on yours, and there's no guaranteed support. Claude built it with xador19, and it's shared because a lot of work went
> into it and it's cool that it exists. Issues and pull requests are welcome, but answers may be slow.

> **Unofficial.** This project isn't affiliated with, endorsed by or connected to Electronic Arts or Microsoft.

**No game files are included or downloaded by anything here.** You build the app yourself from **your own disc**. The
resulting `.ipa` contains code translated from that disc, so it's yours alone. Please don't share it.
**No game files, disc images (ISOs), ROMs or built `.ipa` files will ever be shared here**, and issues asking for them
will be closed without an answer.

## What you get

- **Native speed.** The game's own code runs as compiled ARM code. The Xbox's graphics, sound and input are
  reimplemented: graphics on Vulkan (MoltenVK on Metal), sound through SDL2, controllers through Apple's
  GameController framework.
- **60 or 120 fps**, your pick. 60 is the Xbox's own race rate. 120 needs a ProMotion screen and runs the phone warm.
- **Fill the screen** with a wider view of the course (not a stretched picture), or keep the original 4:3. Menus can
  fill the screen too.
- **Sharp picture:** render at your screen's resolution or below, with 2× or 4× anti-aliasing and up to 16×
  texture filtering.
- **HD textures:** Bl4ckH4nd's HD Remaster pack for the PS2 version works (it's matched to the Xbox textures by
  picture). Not included; bring your own.
- **Touch controls** (shown when no controller is connected), **controllers** (Xbox, PlayStation, MFi) with
  **rumble**.
- **Settings panel:** tap the screen to show the gear, or hold View + Menu on a controller. The same settings are in
  the iPhone's Settings app under SSX Tricky.
- **Pauses by itself** when you leave the app, and opens the game's pause menu when you come back mid-race.
- **The game's own icon**, taken from your disc's title image when the app is built.

## What you need

- **A Mac with Apple silicon** on macOS 14 or later, and **Xcode** (free, from the App Store). The build has to happen on a Mac: iOS doesn't
  allow apps to compile code, so your disc's program is translated and compiled before the app is made.
- **Your own copy** of SSX Tricky (USA) for the **original Xbox** as a disc image (`.iso` or `.xiso`). The build script
  checks the game's program inside it, so a Redump dump and an xiso both work.
- **An iPhone on iOS 16 or later.** A recent iPhone is recommended. 120 fps needs a ProMotion screen.
- **A way to sideload:** [Sideloadly](https://sideloadly.io) or [AltStore](https://altstore.io) with a free Apple ID,
  or Xcode with a developer account.

## Quick start

```bash
brew install cmake ninja python binutils gnu-sed
./make_ipa.sh "SSX Tricky (USA).iso"
```

That builds `dist/SSX Tricky.ipa`. The first run takes 10 to 30 minutes; later runs take under a minute. To build
without downloading anything, put `ssx-ios-deps.tar` from this repository's releases (when there is one) in the
project folder first. Then:

1. Install the `.ipa` with Sideloadly or AltStore.
2. Copy the same disc image onto the phone: Finder → your iPhone → **Files** → **SSX Tricky**.
3. Optionally, make a folder called `hdpack` there and copy the HD pack's `SLUS-20326` folder into it.
4. Open SSX Tricky.

**[BUILDING.md](BUILDING.md)** walks through every step: textures, saves, settings and troubleshooting.
Coders who want to change the port: see **[docs/DEVELOPING.md](docs/DEVELOPING.md)**.

## Known issues

- Played on one real phone so far (an iPhone Duo). Other iPhones should work but haven't been tried.
- **120 fps runs the phone hot.** Long sessions can make iOS slow it down. 60 is the cooler choice.
- The **HD pack is made for the PS2 version**, so it only covers about half of the Xbox version's race textures and few
  menus. Everything else keeps the Xbox textures.
- **Short stutters the first time** an effect appears: its shader is compiled on the phone, then kept, so later
  races are smooth.
- Without the app's larger memory permission (a free Apple ID can't grant it), very large texture memory settings may
  make iOS close the app. Lower *Texture memory* in settings if that happens.
- Free Apple ID installs expire after 7 days. Sideloadly or AltStore can refresh them, and your saves stay.
- This repository is the iOS port only. Upstream's Windows launcher and Switch build aren't in it (see
  [NOTICE.md](NOTICE.md)). Use [OpenTricky](https://github.com/GiZcesi/OpenTricky) or
  [OpenTrickyNX](https://github.com/DevCrashDay/OpenTrickyNX) for those.
- The app never downloads anything and has no update check. New versions are on this repository's releases page.

## How it works, briefly

1. **Translate.** [xboxrecomp](https://github.com/sp00nznet/xboxrecomp) reads the game's program (`default.xbe`) from
   your disc and translates its x86 code to C. OpenTricky's fix-up passes correct it, and one more pass
   (`port/tools/apple/musttail_pass.py`) turns the game's jumps into guaranteed tail calls, which iOS's small thread
   stacks need.
2. **Run.** The Xbox runtime in `xboxrecomp/src/` stands in for the console: kernel, memory, the graphics chip (drawn
   with Vulkan), audio and input.
3. **Draw.** Vulkan runs on the phone's Metal through [MoltenVK](https://github.com/KhronosGroup/MoltenVK). Shaders
   are compiled on the phone with glslang and cached.
4. **Build.** Everything is compiled into one app. No JIT and no emulator core run on the phone.

## What Claude added

On top of OpenTrickyNX:

- the iOS app: the scene lifecycle iOS 26 requires (with a small SDL2 patch), the game on its own big-stack thread,
  the Files-app folder, the icon from your disc, the Settings-app page and the in-game settings panel
- touch controls, GameController input and Core Haptics rumble, auto pause and the pause menu on return
- Vulkan on MoltenVK: vertex layouts baked into pipelines (MoltenVK lacks dynamic vertex input), sRGB output, a
  pipeline cache, and the screen-fill and menu-fill modes for wide phone screens
- speed: the game's x86 registers kept in one per-thread block read inline (Apple's thread-local variables were
  costing a third of the game thread), cheaper waits, and the tail-call pass that stopped crashes in long races
- `make_ipa.sh`: from your disc to an installable app in one command

## Credits

- [OpenTrickyNX](https://github.com/DevCrashDay/OpenTrickyNX) by DevCrashDay (crashday): the Switch port this is built
  on (GPL-3.0). Its README is kept in [docs/OpenTrickyNX-README.md](docs/OpenTrickyNX-README.md).
- [OpenTricky](https://github.com/GiZcesi/OpenTricky) by GiZcesi, which continues
  [SSX Tricky PC](https://github.com/MatiasRiveraC/SSX-Tricky-PC) by MatiasRiveraC: the PC port, its fixes and
  restored effects (GPL-3.0). See [CONTRIBUTORS.md](CONTRIBUTORS.md).
- [xboxrecomp](https://github.com/sp00nznet/xboxrecomp) by sp00nznet: the static recompiler and Xbox runtime (MIT).
- [xemu](https://xemu.app): parts of the graphics and audio emulation are adapted from it (LGPL-2.1-or-later).
- [SMAA](https://www.iryoku.com/smaa/) by Jorge Jimenez et al. (MIT).
- Button pictures: JulioCacko's [Free Input Prompts](https://juliocacko.itch.io/free-input-prompts) and a CC0 gamepad
  vector set (see `port/assets/btnicons`).
- Bl4ckH4nd: the SSX Tricky HD texture pack (not included).
- [SDL](https://github.com/libsdl-org/SDL), [MoltenVK](https://github.com/KhronosGroup/MoltenVK),
  [Vulkan-Headers](https://github.com/KhronosGroup/Vulkan-Headers) and
  [glslang](https://github.com/KhronosGroup/glslang), which `make_ipa.sh` downloads and builds.
- Some iOS pieces (touch controls, controller input and rumble) follow the approach of xador19's Jet Set Radio
  Future iOS port.

SSX Tricky is © Electronic Arts. Xbox is a trademark of Microsoft. This project isn't affiliated with or endorsed by
either.

## License

GPL-3.0-only ([LICENSE](LICENSE)), like OpenTricky and OpenTrickyNX. The vendored xboxrecomp keeps its MIT licence
([xboxrecomp/LICENSE](xboxrecomp/LICENSE)) and the xemu-derived files keep theirs. A built app is distributed under the
GPL-3.0. See [NOTICE.md](NOTICE.md).
