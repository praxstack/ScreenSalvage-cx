# ScreenSalvage CX

A free, local macOS utility for a 15-inch MacBook Air with damage along the left and bottom of its 2880 × 1864 panel. Calibrate a healthy rectangle and try a temporary Retina desktop inside it. Opening the app manually shows the calibration editor. Optional login standby stays in the menu bar.

**Experimental.** A real extended Retina desktop passed input, native fullscreen and rollback checks in an isolated test. The installed app still needs Screen Recording access to verify its live projection. Save your work first. **Control + Option + Command + S** stops the trial. Keep **Stop ScreenSalvage CX.app** nearby as a second exit.

![Calibration editor with a draggable desktop in the upper right](docs/calibration.png)

[Try the crop demo](https://praxstack.github.io/ScreenSalvage-cx/) · [Download the Apple silicon DMG](https://github.com/praxstack/ScreenSalvage-cx/releases/latest/download/ScreenSalvage-CX.dmg) · [Release and SHA-256](https://github.com/praxstack/ScreenSalvage-cx/releases/latest)

The public preview is ad hoc signed and unnotarized. macOS may block the download. Keep Gatekeeper enabled. You can build from source below. Copy **both** apps into your home Applications folder.

**Upgrading to 0.3.1.** Leave an existing ScreenSalvage desktop running until you are ready to switch. CX blocks Preview, Start and automatic recovery while it detects the other app or its desktop. Idle CX leaves the emergency shortcut available. After changing builds, verify and save the layout again to restore automatic resume.

## Calibrate in 60 seconds

1. **0–15 s** · Open **ScreenSalvage CX**. Start with **Conservative** for roughly 2 inches left and 3 inches bottom. Drag the white handles to match the damage. Drag inside to move or draw from the dotted area to replace the rectangle. Arrows move one pixel and Shift-Arrows move ten. The fields also accept points.
2. **15–30 s** · Leave a safety inset. The top automatically clears the notch and menu bar. Pick **Balanced** for extra height or **Larger** for bigger text. Choose **Preview area**. Check all four mint edges. Go **Back** to adjust.
3. **30–40 s** · Press **⌃⌥⌘S** during preview. Wait for **Stop shortcut tested**. If needed, allow Screen Recording using the normal macOS prompt and reopen the app. Permission setup may take longer. No Accessibility or input monitoring permission is required.
4. **40–60 s** · Click **Start trial**. Allow up to a few seconds for the virtual display to appear. Check the cursor, menu bar and all four corners. Click **Keep** only if usable. Doing nothing reverts after 30 seconds from Start, including connection time. Stop immediately with **⌃⌥⌘S** if anything looks wrong.
5. To reuse a checked layout, choose **Save verified profile** from the display icon in the menu bar, or **Save last verified** after stopping. Choose it later under **Presets**. These presets stay manual. To opt into automatic recovery, use the separate command below.

## Optional login standby

With both apps in `~/Applications`, quit CX, then run `./scripts/login-cx.sh enable` from the source checkout. The same script ships in the DMG. Check it with `./scripts/login-cx.sh status`. To remove startup and automatic resume while retaining your manual presets, run `./scripts/login-cx.sh disable`.

- At login, CX stays in the menu bar. No saved desktop means no trial. Open the app or choose **Calibrate…**.
- After a successful trial, click **Keep**, then **Save verified profile & resume** from the menu bar while the desktop is running. Saving after you stop only saves a preset.
- CX ends the display session before sleep, lock or user switching. When you return it waits five seconds, then checks readiness up to five times over about a minute. The screen identities, positions, modes, app build, crop, shortcut and capture permission must still match. A changed setup stays in standby.
- Each automatic attempt consumes the resume request before launch. Click **Keep** within 30 seconds to rearm it. A failed attempt, timeout, **Stop**, **Disable automatic resume** or **Quit ScreenSalvage CX** leaves recovery off until another verified save. The separate Stop app also cancels pending recovery.
- A per-user LaunchAgent restarts failed controllers. A separate watchdog checks the main thread with a 20-second limit. Four launches within two minutes stop the job. After two minutes, run `launchctl kickstart "gui/$(id -u)/org.praxstack.ScreenSalvageCX"` or log in again. Intentional quit stays stopped until login or a manual launch. A manual launch alone does not start the supervisor.
- CX archives malformed start history, disables automatic resume and checks a separate restart counter. If storage is unavailable, check the menu-bar warning and restart CX after fixing storage.
- Login standby starts after signing in. It cannot run at FileVault unlock or before login. It restores a layout, not unsaved work or individual app windows.

## How it works

On the laptop alone the trial requests an app-lifetime main-display change after a valid first frame. The built-in screen remains active. With another screen attached it uses **extended mode**. macOS may briefly shift a monitor when adding the desktop. The trial places the new desktop outside the leftmost screen and verifies the original positions and main display. The menu bar and Dock may remain on the original main display. Use the laptop alone for the intended primary desktop experience. A connected external monitor is never required.

The real pointer moves to the virtual display. If it slips onto the physical panel, click the image once to return it to the corresponding position, then click normally. Bring apps forward with Command-Tab and open a new window there. Existing windows, Spaces, Dock placement and fullscreen behavior remain under macOS control. ScreenSalvage does not move individual app windows.

The controller holds the emergency shortcut during preview, a trial or an awake recovery attempt. A separate, short-lived process owns the virtual display. They exchange heartbeats, each enforcing the 30-second deadline until Keep. Either process failing should end the trial. The controller compares display origins, modes and primary ID after exit. If you see a mismatch, check System Settings → Displays. The Stop utility quits ScreenSalvage CX only. It does not reset unrelated system settings.

## Build without your own Mac

Every pull request and every push to `main` is built and tested on GitHub's Macs by [`mac.yml`](.github/workflows/mac.yml). The finished DMG is attached to the run under **Actions → Mac build → Artifacts**. You can also start a run by hand there. Checks that need the damaged panel still need the real laptop.

## Build locally

Use Apple Silicon, macOS 15 or later and an Xcode toolchain with Swift 6.2 or later. No package downloads, developer account or paid signing required.

```sh
./scripts/check-cx.sh
./scripts/build.sh
open "dist/ScreenSalvage CX.app"
```

Copy both apps in `dist/` to `~/Applications/` for personal use. Builds use ad hoc signatures by default. If you have a local Apple development identity, use `SIGN_IDENTITY='Apple Development:' ./scripts/build.sh` to keep the signing identity consistent. Rebuilding or changing identities may require granting Screen Recording again.

If **Start trial** stays disabled after testing the shortcut, check **System Settings → Privacy & Security → Screen & System Audio Recording**. If an old copy is already enabled, remove its entry with **−**, add the installed copy with **+**, enable it and choose **Quit & Reopen**. Return to **Preview area** and confirm that the app itself reports **Screen Recording allowed**. Quit any running copy before replacing it. For the 30-second dry watchdog check, quit ScreenSalvage and run `"dist/ScreenSalvage CX.app/Contents/MacOS/Rescue" --probe`. It does not create a display.

## Boundaries

- The private CoreGraphics virtual-display API may change or reject a requested resolution. Unsupported modes, mirroring and missing privileges block the trial. Outline calibration remains available. Login startup is optional. There is no display driver, network access, saved capture or telemetry.
- ScreenCaptureKit streams only the new display. Protected video may be black. A scale other than 1× resamples a 2× backing surface. Tiny dialogs, incompatible fullscreen Spaces, Mission Control and other floating windows can interrupt visibility. A prolonged absence of capture callbacks can stop a static session defensively.
- Panel damage cannot be measured by software. The starting crop is an estimate. This utility cannot repair hardware or guarantee window positions after the virtual screen disappears.

See [design and attribution](DESIGN.md), [test results](docs/TESTS.md) and the [DeskPad MIT notice](DeskPad-LICENSE.md). Virtual-display declarations and setup are adapted from [Stengo/DeskPad](https://github.com/Stengo/DeskPad). The [BetterDisplay damaged-screen guide](https://betterdisplay.pro/guide/tutorials/use-the-working-part-of-a-damaged-screen/) informed the interaction design.
