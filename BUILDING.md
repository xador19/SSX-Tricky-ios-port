# Building SSX Tricky for your iPhone

This guide goes from your own SSX Tricky disc to the game on your iPhone. You only need to type a couple of commands.
Everything else is clicking.

**Before you start:** this is an unofficial hobby port with no guaranteed support. It's been played on one phone (an
iPhone Duo).

## 1. Get the Mac ready (once)

You need a Mac with Apple silicon (M1 or newer) on macOS 14 or later, and about **10 GB of free space**, plus room for your disc image.

1. Install **Xcode** from the Mac App Store, open it once and let it install its components. Make sure the **iOS**
   platform is installed (Xcode → Settings → Components).
2. Install **Homebrew** from [brew.sh](https://brew.sh) if you don't have it.
3. Open **Terminal** and install the tools:
   ```bash
   brew install cmake ninja python binutils gnu-sed
   ```
4. Download this project (the green **Code** button → **Download ZIP**, or `git clone`) and put it in a folder
   **without spaces in its path**, for example `~/SSX-iOS`.

## 2. Get your disc ready

You need **your own** SSX Tricky (USA) disc for the **original Xbox**, as a disc image: a full dump (`.iso`) or an
`.xiso` both work. The script reads the game's program from it and checks it by its sha256 hash, so it tells you if
the disc is a different version or region (only the US release is supported).

## 3. Build the app

In Terminal, go to the project folder and run the script with your disc image:

```bash
cd ~/SSX-iOS
./make_ipa.sh ~/Downloads/"SSX Tricky (USA).iso"
```

**Building without a download (optional):** the libraries and Python packages the build needs can come from one file,
`ssx-ios-deps.tar`, on this repository's releases page (when one has it). Put it in the project folder (next to
`make_ipa.sh`) and the script uses it instead of the internet. Either way every file is checked against the same
sha256 hashes, listed in `port/tools/apple/deps.lock` and `requirements.txt`.

The script takes 7 steps and prints each one. **The first run takes 10 to 30 minutes.** It translates the game,
downloads (or takes from the deps archive) and builds the libraries it needs (SDL2, MoltenVK, the Vulkan headers and
glslang, each checked against a known checksum), then builds the app. Later runs reuse all of that. When it's done you get:

```
Done: dist/SSX Tricky.ipa
```

Other options: `--name` (the name under the icon), `--bundle-id`, and `--clean` (start over).
`./make_ipa.sh --help` lists them.

> The `.ipa` contains code translated from your disc. Keep it to yourself.

## 4. Install it on your iPhone

### With Sideloadly (easiest)

1. Install [Sideloadly](https://sideloadly.io) on the Mac and connect your iPhone with a cable.
2. Drag `dist/SSX Tricky.ipa` into Sideloadly, enter your Apple ID and press **Start**.
3. On the iPhone: **Settings → General → VPN & Device Management**, trust your Apple ID.
4. On iOS 16 and later, turn on **Developer Mode** when asked (Settings → Privacy & Security → Developer Mode). The
   phone restarts.

With a free Apple ID the app works for 7 days. Re-install it with Sideloadly to refresh it. Your saves and files stay.

### With AltStore

Install [AltStore](https://altstore.io), then in AltStore → My Apps press **+** and pick the `.ipa` (send it to the
phone with AirDrop or Files first). AltStore refreshes it for you every week.

## 5. Put your disc (and textures) on the phone

The app reads everything from its own folder, which you can open from the Mac or from the Files app.

1. Connect the iPhone, open **Finder**, select the iPhone and go to the **Files** tab.
2. Drag your disc image onto **SSX Tricky**. Use the same disc you built from. It's read straight from the image, so
   nothing needs unpacking.
3. **HD textures (optional):** the pack is Bl4ckH4nd's *SSX Tricky* HD Remaster for the PS2 version (SLUS-20326),
   from [Bl4ckH4nd's PS2 packs thread on GBAtemp](https://gbatemp.net/threads/my-ps2-packs.621422/). It isn't
   included. On the Mac, make a folder named `hdpack`, put the pack's `SLUS-20326` folder (the one that holds
   `replacements`) inside it, and drag `hdpack` onto **SSX Tricky**. It's about 1.3 GB, so the copy takes a few
   minutes.

The folder ends up like this:

```
SSX Tricky/
  SSX Tricky (USA).iso           your disc image
  hdpack/SLUS-20326/replacements the HD textures (optional)
  hdd/                           your saves (back them up from here)
  SSX Tricky env.txt             advanced switches (optional, see below)
  SSX Tricky.log                 the last run's log
```

## 6. Play

- **Settings:** tap the screen and press the gear that appears, or hold **View + Menu** on a controller. The same
  settings are in the iPhone's **Settings app → SSX Tricky**. Picture settings apply from the next start.
  - **Screen:** *Fill screen* (a wider view of the course) or *Original 4:3*; **Menus fill the screen**; **Wide menus**
  - **Resolution:** Screen (100%), High (75%, the default), Balanced (50%) or Xbox (640×480)
  - **Anti-aliasing** Off / 2× / 4×, **Texture filtering** up to 16×
  - **Frame rate** 60 (the Xbox's) or 120 (needs a ProMotion screen; warmer)
  - **Show frame rate**
  - **HD textures**, **HD menus** and **Texture memory** (how many HD textures stay loaded at once)
  - **Pause menu on return**, **Vibration**
  - **Touch controls:** Automatic (only without a controller), Always or Off, plus opacity and button size
- **Controllers:** connect one in iPhone Settings → Bluetooth. Xbox, PlayStation and MFi pads work, with rumble.
- **Touch controls:** the stick appears where your left thumb lands. A, B, X, Y are on the right, LB/LT above the
  stick, RB/RT above the buttons (grabs and tweaks), Back and Start at the top.
- **Saves:** the game saves to the `hdd` folder. Copy it out now and then to back it up.

### Advanced: the env file

A text file named `SSX Tricky env.txt` in the app's folder can set any of the game's switches, one `KEY=VALUE` per
line, `#` for comments. It wins over the settings panel. Examples:

```
XBOX_FPS_CAP=60
XBOX_FPS_LOG=1
```

The switches are listed in [docs/DEVELOPING.md](docs/DEVELOPING.md).

## Troubleshooting

- **The script stops with an error:** it names a log in `build/ios-release/logs/`. Look at the end of that file. Run
  the script again after fixing the problem; finished steps are skipped. `--clean` starts over.
- **"this is not SSX Tricky (USA) for the original Xbox":** the disc is another region or version, or modified. Only
  the US Xbox release is supported.
- **"Xcode has no iOS SDK":** Xcode → Settings → Components → install iOS.
- **"move this folder somewhere without spaces":** some of the build tools can't handle spaces in paths.
- **"missing tools":** run the `brew install` line from step 1 again.
- **The app opens to a message about the disc:** the disc image isn't in the SSX Tricky folder yet (step 5), or it's
  still copying.
- **HD textures don't show:** check the folder is `hdpack/SLUS-20326/replacements`, and that *HD textures* is on.
  Only part of the game is covered by the pack.
- **The app closes by itself:** it may be running out of memory. Lower *Texture memory* or *Resolution*, or turn HD
  textures off. If it keeps happening, the end of `SSX Tricky.log` in the app's folder says where it stopped.
- **The phone gets hot or slows down at 120 fps:** switch to 60 in settings.
- **The app stopped opening after a week:** that's the free Apple ID limit. Re-install it with Sideloadly or
  refresh it in AltStore.
