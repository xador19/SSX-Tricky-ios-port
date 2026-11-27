# Developing SSX Tricky for iPhone

Notes for coders who want to change or fix the port. Players want [BUILDING.md](../BUILDING.md) instead.

The code is plain C and Objective-C. The parts that need special knowledge are the game hooks: changing those means
reading the game's x86 code and its memory, with a disassembler such as Ghidra.

Upstream's own documentation still applies to everything that isn't iOS-specific:
[OpenTrickyNX-README.md](OpenTrickyNX-README.md) and [xboxrecomp/docs](../xboxrecomp/docs). Upstream's Windows and Switch
tooling isn't in this repository ([NOTICE.md](../NOTICE.md)).

## How the pieces fit

```
your disc ──▶ port/tools/extract_iso.py ──▶ game_files/default.xbe
                                                 │
              port/tools/apple/regen.sh ◀────────┘   (xboxrecomp + fix-up passes + musttail pass)
                         │
                         ▼
              port/src/recomp/gen/*.c  (the game's code as C; never committed) ─┐
xboxrecomp/src/  (Xbox runtime: kernel, nv2a → Vulkan, audio, input) ───────────┤
port/src/  (OpenTricky: settings, hooks, fixes)  ───────────────────────────────┼──▶ CMake/Ninja ──▶ ssx_tricky.app
port/src/posix/apple/ + port/ios/  (the iOS app) ───────────────────────────────┤
SDL2 (patched), MoltenVK, Vulkan-Headers, glslang  (downloaded by make_ipa.sh) ─┘
```

1. **Translation.** `port/tools/fork_regen.sh` runs xboxrecomp's four steps (XBE analysis, disassembly seeded with
   `port/src/seeds.json` and `port/tools/fork/extra_seeds.txt`, function identification, translation) and then the
   fix-up passes: upstream's in `xboxrecomp/tools/audit/fix*.py`, OpenTricky's in `port/tools/fork/`. The output is the
   same byte for byte every run. `port/tools/apple/regen.sh` wraps it for macOS (Homebrew binutils and GNU sed on
   `PATH`) and adds the Apple pass.
2. **The Apple pass.** `port/tools/apple/musttail_pass.py` turns each translated `sub_X(); return;` (an x86 jump into
   another function) into `__attribute__((musttail)) return sub_X();`. Without it, loops built from jumps grow the
   native stack until a long race crashes. Thread stacks are also 16 MB (`xboxrecomp/src/platform/win32_compat.c`).
3. **Runtime.** `xboxrecomp/src/` stands in for the Xbox: `kernel/` (the kernel's exports, memory, files, threads),
   `nv2a/` (the graphics chip's command stream), `d3d/` (the Vulkan renderer), `apu/` (sound), `platform/` (Win32 on
   POSIX). The game's disc is read straight from the image (`kernel/xbox_xdvdfs.c`).
4. **The app.** `port/src/posix/apple/` holds everything iOS: start-up, the scene, input, touch, settings. It's built
   as a plain CMake app bundle (Ninja, not an Xcode project); `make_ipa.sh` zips it into an unsigned `.ipa`.

## Where things live

| Path | What it is |
|---|---|
| `make_ipa.sh` | The player's build: checks, translation, dependencies, app, `.ipa`. |
| `port/tools/apple/deps.lock`, `requirements.txt` | Every build download: exact version, sha256 and official URL. |
| `port/tools/apple/make_deps_archive.sh` | Bundles them into `ssx-ios-deps.tar` for a release, for builds with no network. |
| `port/posix.cmake` | The macOS/iOS/Linux/Switch build. The `if(IOS)` blocks make the app bundle, its resources and icon. |
| `port/src/posix/apple/ot_apple_main.c` | `main`: the game on a 64 MB thread, the main thread runs UIKit/SDL. `ios_prepare` sets the Documents folder, the log, `SSX Tricky env.txt` and the defaults for the phone. |
| `port/src/posix/apple/ot_apple_mt.h` | Forced into every host file: SDL calls that must run on the main thread are sent there. |
| `port/src/posix/apple/ot_ios_scene.m` | The UIScene delegate (iOS 26 needs one): auto pause, sound pause, rumble stop, the pause menu on return (a Start press injected mid-race). |
| `port/src/posix/apple/ot_apple_gc.m` | Controllers through GameController (SDL2's iOS joystick never updated), merged with touch; Core Haptics rumble; View + Menu opens the panel. |
| `port/src/posix/apple/ot_ios_touch.m` | The on-screen controls. |
| `port/src/posix/apple/ot_ios_settings.m` | The Settings-app page and panel settings → environment variables the game reads. Measures the screen for *Fill screen*. |
| `port/src/posix/apple/ot_ios_panel.m` | The in-game settings panel and the gear that appears on a tap. |
| `port/ios/Info.plist.in`, `port/ios/Settings.bundle` | The app's plist (scene manifest, Files sharing, 120 Hz) and Settings-app page. |
| `port/ios/game_icon.py` | The icon: the disc's `$$XTIMAGE` title picture (DXT1) decoded at build time. `port/ios/icon/` is the drawn fallback. |
| `port/ios/patches/sdl2-ios-scene.patch` | Puts SDL2's windows into the app's scene. |
| `xboxrecomp/src/kernel/xbox_guest_regs.h` | The game's x86 registers. On Apple they're fields of one per-thread struct whose address is read inline from the thread's pthread slot (`TPIDRRO_EL0`), once per function. |
| `xboxrecomp/src/d3d/d3d8_vk_*.c` | The Vulkan renderer. MoltenVK has no dynamic vertex input, so vertex layouts are baked into pipelines (static VI tokens); the pipeline cache is saved to disk. |
| `xboxrecomp/src/d3d/d3d8_vk_device.c` | Presenting: `OT_MENU_FIT` (how 4:3 menus fill a wide screen), pausing while the app is away. |
| `port/src/fps_cap.c` | The frame limiter (60/120). |
| `port/src/hud_anchor.c`, `aspect.c`, `drawdist.c`, ... | OpenTricky's game hooks (below). |

## How the game hooks work

The translated code calls every function by its Xbox address, `sub_000C6730()` and so on. A hook replaces one of them
with hand-written C:

1. Write `void hook_hud_000C6730(void)` in a file in `port/src/`. It can read and write the guest registers (`g_eax`,
   `g_esp`, ...) and memory (`MEM32(addr)`), and call the original `sub_000C6730()` itself.
2. Register it in that file's `recomp_lookup_manual()` part: `if (xbox_va == 0x000C6730u) return hook_hud_000C6730;`.
   That covers indirect calls.
3. `port/tools/fork/fix_manual_hook_calls.py` (run by the translation) finds each such line and rewrites every direct
   call to `sub_000C6730` in the translated code into a call to the hook. So after adding a hook, translate again
   (`./make_ipa.sh` does it when you delete `build/ios-release/translated.*`, or run `port/tools/apple/regen.sh`).

Hooks touched by the iOS port: `hook_hud_000C6730` (`hud_anchor.c`) also stamps `g_ot_race_hud_ms`, which tells the
scene delegate a race is on screen, so coming back to the app opens the pause menu only in a race. `fps_cap.c`'s
`guest_wait` calls the game's own wait function (`sub_00151D07`) for the frame limiter.

Fixes to the translation itself are passes, not edits: nothing in `port/src/recomp/gen/` is changed by hand. Each pass
in `port/tools/fork/` has a docstring explaining which game bug it fixes and how.

## Debug switches

Set them in `SSX Tricky env.txt` on the phone, or in the environment on the Mac. A selection (there are about 300; grep
for `getenv("XBOX_` and `getenv("OT_`):

| Switch | What it does |
|---|---|
| `XBOX_FPS_LOG=1` | Prints the frame rate, shader compiles and texture uploads every 2 seconds. |
| `XBOX_PERF=1` | Per-frame timing of the game, render and draw threads (costs a little time itself). |
| `XBOX_SHOW_FPS=1` | The frame rate on screen. |
| `XBOX_FPS_CAP=60` / `120` | The frame limiter. |
| `XBOX_RENDER=WxH`, `XBOX_ASPECT=auto`, `XBOX_MSAA=1/2/4`, `XBOX_ANISO=0..16` | The picture. |
| `OT_MENU_FIT=fill/stretch/fit` | How the 4:3 menus fill a wide screen. |
| `XBOX_HD_TEXTURES=<folder>`, `XBOX_HD_TEXTURES_MENUS=1`, `XBOX_HD_TEXTURES_MB=<n>` | The HD pack. |
| `XBOX_HD_TINT=1` | Tints every HD-replaced texture red, to see what the pack covers. |
| `OT_SHOT_EVERY=<s>`, `OT_SHOT_DIR=<folder>` | Saves a PNG of the picture every few seconds. |
| `OT_PRESENT_LOG=1` | Logs the size and position of each presented picture. |
| `OT_SHADER_LOG=1` | Logs shader compiles. |
| `OT_TOUCH=1` | Touch controls even with a controller connected. |
| `XBOX_INPUT_AUTOPRESS=START@78,A@81+1.5x40` | Scripted button presses (seconds), for test runs that reach a race by themselves. |
| `XBOX_MUTE=1` | No sound. |

## Testing on a Mac

The same code builds as a Mac program, which is much faster to test than a phone. With Homebrew's `sdl2`,
`molten-vk`, `vulkan-headers` and `glslang` installed and the game translated:

```bash
cmake -S port -B build-mac -G Ninja -DCMAKE_BUILD_TYPE=Release -DXBOX_VULKAN=ON
cmake --build build-mac
```

Put the disc image next to `build-mac/ssx_tricky` (it takes the first `.iso` in its folder) and run it. For a muted,
scripted race with timing:

```bash
XBOX_MUTE=1 SDL_AUDIODRIVER=dummy XBOX_RENDER=2668x1878 XBOX_ASPECT=auto XBOX_FPS_CAP=120 \
XBOX_PERF=1 XBOX_FPS_LOG=1 XBOX_INPUT_AUTOPRESS="START@78,A@81+1.5x40" ./ssx_tricky
```

macOS's `sample <pid> 20` shows where each thread spends its time.

## Rough edges

- iOS gives no JIT, so everything the game runs must be translated ahead of time. A function the translation missed
  shows up in the log as an unresolved call target with its address: add it to `port/tools/fork/extra_seeds.txt`
  and translate again.
- The app has no kernel entitlements with a free Apple ID (no larger memory limit, no extended address space).
- Downloads happen only in `make_ipa.sh`, on the Mac, while building: the four library archives in
  `port/tools/apple/deps.lock` and the three Python wheels in `port/tools/apple/requirements.txt`, each checked by
  sha256 before use. `port/tools/apple/make_deps_archive.sh` bundles them all into `dist/ssx-ios-deps.tar` for a
  release; with that file in the project folder `make_ipa.sh` uses no network. To update a dependency, change its line
  in `deps.lock` (or `requirements.txt`) and make a new archive. The app itself never connects anywhere for updates or
  content.
