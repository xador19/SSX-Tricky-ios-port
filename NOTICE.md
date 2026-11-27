# Notices

## What this repository contains

Source code and build scripts only. **No part of SSX Tricky is included:** no disc image, executable, translated game
code, textures, audio, video, logos or other assets. `make_ipa.sh` reads the player's own disc on their own Mac, and the
translated code it produces (`port/src/recomp/gen/`) is never committed.

Some files describe the game without containing it, as they do upstream:

- `port/src/seeds.json` and `port/tools/fork/extra_seeds.txt`: addresses of functions in the game's program, so the
  translator finds all of its code.
- `port/assets/hdtex_index.txt`: which texture of the HD pack replaces which texture of the disc, as hashes and pack
  file names only (no picture data). It's made by `port/tools/hdtex_index.py` from a pack and a disc.

The HD texture pack is a third-party work and is **not** included. The player supplies it. The app's icon is made at
build time from the title image on the player's own disc (`port/ios/game_icon.py`); without it, a drawn icon in
`port/ios/icon` is used.

### Left out of this repository

Upstream OpenTrickyNX also carries these, which this release leaves out:

- artwork taken from the game or made by others without a licence to pass on: `port/assets/btnicons/ps2/` (pictures
  of the PS2 version's button prompts, for the optional "PS2 original" button style; the build turns it off when the
  folder is missing) and `port/src/ssx_recomp.ico` (the Windows program icon)
- the Windows and Switch tooling, which this iOS port doesn't use, and which downloads from servers this project
  doesn't control: the Windows launcher (`port/launcher/`, which checked upstream's GitHub releases and could download
  and install updates) with its libraries and fonts (`port/third_party/`), its release signing (`tools/publish/`), the
  Windows builder (`port/tools/windows/`, which downloaded and ran the MSYS2 and Docker installers and an NVK SDK), the
  Windows and Switch build scripts (`build*.sh`, `build*.bat`, `OpenTrickyNX Builder.bat`, `port/switch/`,
  `port/tools/build_glslang_switch.sh`, `port/tools/switch/codegen_bench/`, `make_forwarder.py`, `make_release.py`),
  the launcher's JSON fuzz tests (`port/tests/fuzz/`), xboxrecomp's Linux package installer (`xboxrecomp/tools/linux/`)
  and the matching guides (`docs/building.md`, `docs/switch.md`, `docs/windows-guide.md`)
- upstream's GitHub workflows, issue templates and contributor licence terms (its Discord, Switch builds and
  relicensing grant)

Use [OpenTricky](https://github.com/GiZcesi/OpenTricky) or [OpenTrickyNX](https://github.com/DevCrashDay/OpenTrickyNX)
for Windows and the Switch.

## This is a modified version of OpenTrickyNX

As the GPL-3.0 (section 5a) asks: this repository is a modified version of
[OpenTrickyNX](https://github.com/DevCrashDay/OpenTrickyNX) at commit `c3a93882da5c95a565b2f0367d6bce9bc4a66cb5`
(2026-10-22), changed by xador19 and Claude in November 2026 to run on iOS. What changed:

- added: the iOS app (`port/src/posix/apple/`, `port/ios/`), the Apple translation pass (`port/tools/apple/`),
  `make_ipa.sh`, and the documents README.md, BUILDING.md, NOTICE.md, `docs/DEVELOPING.md` and
  `docs/RELEASE-NOTES-v0.1.md` (upstream's README is kept as `docs/OpenTrickyNX-README.md`)
- changed for Apple platforms: the build (`port/posix.cmake`), start-up and disc lookup (`port/src/main.c`,
  `port/src/posix/`), the Vulkan renderer for MoltenVK (`xboxrecomp/src/d3d/`), the guest registers
  (`xboxrecomp/src/kernel/xbox_guest_regs.*`), threads and waits (`xboxrecomp/src/platform/win32_compat.c`) and a few
  smaller files. The changed places are marked "iOS port" or "Apple" in their comments.
- left out: the files listed under *Left out of this repository* above

## Licenses

| Part | License | Where |
|---|---|---|
| OpenTrickyNX, OpenTricky and SSX Tricky PC (`port/`, changes in `xboxrecomp/`) | GPL-3.0-only | [LICENSE](LICENSE) |
| The iOS port added here (`port/src/posix/apple/`, `port/ios/`, `port/tools/apple/`, `make_ipa.sh`, and the Apple changes elsewhere) | GPL-3.0-only | [LICENSE](LICENSE) |
| xboxrecomp by sp00nznet (`xboxrecomp/`) | MIT | [xboxrecomp/LICENSE](xboxrecomp/LICENSE) |
| Code adapted from xemu (`xboxrecomp/src/nv2a/`, `xboxrecomp/src/apu/`, see each file's header) | LGPL-2.1-or-later | file headers |
| SMAA (`xboxrecomp/src/d3d/smaa/`) | MIT | file headers |
| SDL2 patch for the iOS scene lifecycle (`port/ios/patches/sdl2-ios-scene.patch`) | zlib, like SDL | [SDL](https://github.com/libsdl-org/SDL) |
| Button pictures by JulioCacko (`port/assets/btnicons/juliocacko/`) | CC0-1.0 | its `License.txt` |
| Gamepad vectors (`port/assets/btnicons/pads/src/`) and the pictures made from them | CC0-1.0 | its `Readme.txt` |
| bcdec (`xboxrecomp/src/nv2a/bcdec/`) | MIT or Unlicense | file header |

Downloaded and built by `make_ipa.sh` (pinned versions, checked by sha256, listed in `port/tools/apple/deps.lock`; or
taken from the deps archive, `port/tools/apple/make_deps_archive.sh`, which holds the same files unchanged), and linked
into the app:

| Library | Version | License |
|---|---|---|
| [SDL2](https://github.com/libsdl-org/SDL) | 2.32.10, with the patch above | zlib |
| [MoltenVK](https://github.com/KhronosGroup/MoltenVK) | 1.4.1 | Apache-2.0 |
| [Vulkan-Headers](https://github.com/KhronosGroup/Vulkan-Headers) | 1.4.363 | Apache-2.0 / MIT |
| [glslang](https://github.com/KhronosGroup/glslang) | 15.1.0 | BSD-3-Clause and others (see its LICENSE.txt) |

Used only on the Mac during the build, not in the app: Python with
[capstone](https://www.capstone-engine.org/) (BSD-3-Clause), [NumPy](https://numpy.org) (BSD-3-Clause) and
[Pillow](https://python-pillow.org) (MIT-CMU), and Homebrew's binutils and GNU sed.

Because the app links GPL-3.0-only code, **a built app as a whole is under the GPL-3.0**. Its complete source is this
repository plus the library versions listed above. The code translated from the player's disc is the player's own
copy of the game and is not part of this licence grant.

## Trademarks

SSX and SSX Tricky are trademarks of Electronic Arts Inc. Xbox is a trademark of Microsoft Corporation. PlayStation is a
trademark of Sony Interactive Entertainment. This project isn't affiliated with or endorsed by any of them.
