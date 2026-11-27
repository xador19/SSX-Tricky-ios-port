# SSX Tricky for iPhone v0.1: first release

SSX Tricky (original Xbox), **statically recompiled into a native iPhone app**, running at a steady **60 or 120 fps**
with HD textures, touch and controller support.

> **A hobby project, released as is.** It was built and tested on a single iPhone, with no guaranteed support. Claude
> built it with xador19, on top of OpenTrickyNX and OpenTricky.

### No game here: you build it from your own disc

There's no app to download. The game's code ends up inside the app, so each player builds their own from their own
Xbox disc on a Mac:

```bash
brew install cmake ninja python binutils gnu-sed
./make_ipa.sh "SSX Tricky (USA).iso"
```

Then install `dist/SSX Tricky.ipa` with Sideloadly or AltStore and copy your disc image into the app's folder. The full
guide is **[BUILDING.md](https://github.com/xador19/SSX-Tricky-ios-port/blob/main/BUILDING.md)**.

### What's in it

- **Native code**, no JIT: the Xbox program translated to C with xboxrecomp, graphics on Vulkan through MoltenVK
- **60 or 120 fps**, fixed, your choice
- **Fills the screen** with a wider view of the course, or the original 4:3
- **HD textures** from Bl4ckH4nd's PS2 pack (bring your own), up to 4× anti-aliasing and 16× texture filtering
- **Touch controls**, **controllers with rumble**, a **settings panel** (tap the screen, or View + Menu) and a
  Settings-app page
- **Auto pause** when you switch away, and the pause menu when you come back mid-race
- The game's own icon, from your disc

### Known issues

- Played on one real phone so far (iPhone Duo).
- 120 fps runs the phone hot; 60 is cooler.
- The HD pack is made for the PS2 version and covers about half the race textures.
- A short stutter the first time each effect appears.
- Free Apple ID installs need refreshing every 7 days.

### Thanks

[OpenTrickyNX](https://github.com/DevCrashDay/OpenTrickyNX), [OpenTricky](https://github.com/GiZcesi/OpenTricky) and
[SSX Tricky PC](https://github.com/MatiasRiveraC/SSX-Tricky-PC) for the port this builds on,
[xboxrecomp](https://github.com/sp00nznet/xboxrecomp) for the recompiler, [xemu](https://xemu.app),
[MoltenVK](https://github.com/KhronosGroup/MoltenVK), and Bl4ckH4nd for the HD textures.
