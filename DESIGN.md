# Decision • a temporary desktop for a damaged MacBook

Window confinement cannot move system menus, native Spaces, or fullscreen content. Follow [DeskPad](https://github.com/Stengo/DeskPad/tree/c3349f0e237e000cb4826fb3ea1cdd1c44949461)'s virtual monitor pattern and [the damaged-screen workflow](https://betterdisplay.pro/guide/tutorials/use-the-working-part-of-a-damaged-screen/), using original Swift with a small Objective-C bridge adapted from DeskPad (MIT, see DeskPad-LICENSE.md). Use [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-in-macos) locally with only the new display ID, rendering complete Retina frames, including the cursor, in a nonactivating aspect-fit panel. No recording, network, launch agents or settings automation.

## Before any switch

- Upper-right editor within a conservative 2-inch left, 3-inch bottom exclusion on a 2880 × 1864 panel. Use physical pixels as source of truth. Convert by actual logical width and height separately. Respect the menu bar, notch and a user buffer. Eight handles, move, draw, numeric fields, presets, arrows, true-size outline and explicit review.
- Register a global Carbon shortcut (Control Option Command S). Require a delivered matching hotkey during preview in the same running controller. No synthetic proof. Fail closed on collision, capture denial, unrecognized hardware or mirrored topology. Normal macOS consent only.
- Only an explicit Start can launch a trial. A separate disposable process owns the virtual display and all temporary configuration. Controller retains the shortcut and can terminate its own child. Child has a monotonic trial deadline and requires live controller heartbeats over a private pipe, even after Keep. Parent enforces timeout independently. EOF, screen loss, missing first frame, sleep and stream failure stop the session. No persistent display configuration. On exit compare original physical origins, main ID and modes, surface mismatches. Never disable, capture exclusively, blank, mirror or rescale the panel.

## While running

Request a single 2× mode through undocumented CGVirtualDisplay classes after checking selectors. Verify an independent screen, expected HiDPI size and first frame before promotion. For a laptop alone make the virtual screen primary using a CoreGraphics app-lifetime transaction, leaving a short shared edge on the right. On a multi-display setup use an extended desktop only and leave all existing origins and primary unchanged. Verify geometry after changes, stop on mismatch. App-only settings unwind when the owner exits. No permanent restore calls. Window placement remains subject to macOS.

Move the real pointer onto the new desktop. Native apps receive gestures, keyboard focus and drags directly. Re-enter via a mapped click on the preview if the pointer escapes. Show Keep and Stop on the virtual desktop with a countdown. Save only via an explicit action after Keep. No automatic resume. A one-click quit utility targets only this app.

## Evidence boundary

The highest risk is whether the private display mode is honored and stays visible through primary changes and fullscreen Spaces. The isolated, non-mutating proof checks runtime availability, coordinate round trips, trial expiration, lost heartbeat, pipe closure and registration. It cannot establish that live display creation, screen recording permission, primary switching or native fullscreen work. Those require a separate user-triggered, timed hardware trial. Refuse unsafe states and retain outline calibration as a fallback. No claim that an outline fixes the desktop.

Proof run on Apple Silicon, macOS 27.3.1, Xcode 27.3, Swift 6.4.4. Three XCTest cases passed. The command-line probe found every listed selector and successfully registered the shortcut. A 1920 × 1243 pt scaled desktop with 38 pt top clearance gave a 2400 × 1098 px safe region at (468, 69), mapping inward to a 1600 × 731 pt window at (312, 465). The command-line capture preflight result is not permission for the packaged app. No displays were created or moved.
