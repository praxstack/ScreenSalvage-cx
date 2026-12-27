# Verification

## 0.3.1 release checks

Run these from the checkout on macOS. The browser check expects Chrome and a resolvable `playwright-core` module. The smoke script uses a disposable LaunchAgent and temporary files. It never targets the installed service.

```sh
./scripts/check-cx.sh
./scripts/dmg-cx.sh
python3 scripts/smoke-cx.py
node scripts/check-demo.cjs
```

| Check | Observed result |
| --- | --- |
| Native | 10 XCTest and 7 Swift Testing cases passed. Ten offscreen editor fixtures passed. Temporary recovery records rejected mismatched or unsaved profiles. |
| Coexistence | With ScreenSalvage running, the real controller rejected Preview and Start. No shortcut registered. All three display IDs, modes, origins and the main screen stayed unchanged. The conflict test skips when the other desktop is absent. |
| Disposable workers | Nine child-process cases covered pipe closure, late Stop, signal, clean exit, video error, deliberate Stop, heartbeat loss and pipe closure before clean or error exits. Failed rollback blocked retries in every case. |
| Shortcut | A Carbon test double checked collision handling, 100 registration and release cycles, one event handler and a failed release followed by retry. Real cross-app key handoff remains untested on this build. |
| Startup | The isolated service restarted after a kill and a freeze, stopped on the fourth start and stayed down after a clean quit. Damaged history was archived, recovery disarmed and repeated corruption still hit the restart limit. Separate file fixtures covered unreadable state and cooldown. |
| Demo | Chrome at 320, 390, 768 and 1440 pixels passed arrow movement, keyboard and pointer resizing, accessibility tree descriptions, live region updates, preset reset and overflow checks. VoiceOver audio was not tested. |
| DMG | Verified the image and both ad hoc signed arm64 apps at 0.3.1 build 4 on a read-only mount. Executables, login script and instructions matched the build. |

These checks ran alongside another desktop. No new projection, hardware sleep, reboot or login was triggered. Earlier hardware results below describe separate builds and diagnostic tools.

## Earlier observations on Apple Silicon

macOS 27.3.1, Xcode 27.3, Swift 6.4.4. A 2880 × 1864 built-in panel was scaled to 1920 × 1243 points with a 3840 × 2486 backing surface. An existing 1080p extended display stayed connected. The first app trial exposed a placement problem. Subsequent live display tests used a separate, temporary diagnostic with no capture code.

| Check | Result |
| --- | --- |
| SwiftPM XCTest | 10 passed, including multi-display placement. Insets, minimums, eight handles, drawing, negative origins, aspect-fit pointer mapping, trial deadline, Keep, stale pulses, malformed frames, idle status and pipe EOF. |
| Additional geometry sweep | 229,905 pointer samples passed across three scales and three origins. |
| Installed apps | Both Info.plists and ad hoc signatures verified. Editor launch, one-click quit, and relaunch observed. Physical modes, origins and primary ID stayed unchanged. |
| Preview-only integration | Original 678 × 424 pt window inside a 1600 × 731 pt outline. The revised installed editor measured 752 × 474 pt including its title bar and fit inside the current 1817 × 1056 pt outline. Start stayed disabled before shortcut delivery. Outline dismissed cleanly. |
| Disposable worker | Invalid direct launch rejected. Dry child exited after its test controller was killed. Continuous pulses still timed out at 30.14 seconds on the final build. A separate harness stopped after missing pulses even after Keep. |
| Recovery comparison | An earlier dry run returned exit 11 at 30.33 seconds. No detailed snapshot was recorded for that run. Three subsequent instrumented release runs had identical pre/post displays and passed. The original discrepancy remains unexplained. |
| Runtime | All required private selectors and Carbon registration were available. A successful command-line capture preflight does not establish GUI app consent. |

To reproduce from the source directory with the app closed, run `swift test`, `swift build`, then `"$(swift build --show-bin-path)/Rescue" --preview-check`. This briefly shows the editor and outline. The debug-only `--check-editor` renders the app's own views to `.build/`. The release `--probe` command in the README uses the real parent/child lease with virtual display creation disabled.

## Live hardware checks

The initial app trial created a virtual display but WindowServer inserted it at the existing external monitor’s origin. The external monitor temporarily moved right. The app rejected the unexpected layout, misreported a mode failure, and rolled back in about five seconds. Both original displays returned to their previous modes and positions. The new placement code verifies the mode separately and explicitly positions the virtual display beyond the leftmost physical monitor.

The follow-up diagnostic used the app’s virtual-display bridge, extended-placement logic, heartbeat, worker, and timeout, with a disposable AppKit input window. It did not capture screen contents or promote a main display. The tests used OS-delivered automation events and did not measure the physical panel.

| Check | Observation |
| --- | --- |
| Virtual display | 2044 × 1189 points with a 4088 × 2378 backing surface, origin (−2044, −1181). Both physical monitors matched their original geometry after placement. |
| Mouse and scroll | Window received down/up at (120, 148), drag from (143, 145) to (426.5, 111) and a scroll delta of −317. |
| Keyboard | The focused field reported the exact test string `cx`. |
| Native fullscreen | The window entered a 2044 × 1189 fullscreen Space on the virtual display and returned to its original 550 × 317 frame. |
| Emergency stop | The controller received Control + Option + Command + S while the input window had focus. The virtual display disappeared and both physical displays matched baseline. |
| Timed rollback | With no Keep action, the 30-second lease expired. The post-exit check after an additional second confirmed the original layout. |

## Still requires a visible, user-initiated trial

The rebuilt, locally signed app reported Screen Recording unavailable even with an enabled entry visible in System Settings. Start remained disabled. The display-only diagnostic cannot validate the video or mapped re-entry click.

- Test **⌃⌥⌘S** in preview. Allow Screen Recording via macOS. Do not continue if any outline edge is hidden.
- Start a trial, confirm the first frame, and let it expire without Keep. Verify normal display layout. Repeat and test the shortcut while another app has focus.
- In laptop-only mode verify the menu bar, Dock, text sharpness, cursor at four corners, app switching, clicks, selection drags, scrolling, typing and window placement. Check Mission Control and native fullscreen separately. Try returning via a click on the projection.
- Stop on any wrong or missing frame. Verify the display layout and window positions. After a successful trial, Keep, explicitly save and verify the saved preset after relaunch.

Projection, laptop-only primary switching, Mission Control, mapped re-entry, actual crash restoration with the display active, and physical visibility of the damaged panel remain unverified. No profile was armed in these tests.

## 0.3.0 recovery and packaging

The release checks ran on the same Mac. The test service had a unique launchd label, temporary state directory and no display or input access.

| Check | Observed result |
| --- | --- |
| `swift test` | 10 XCTest and 4 Swift Testing cases passed. The new cases cover boot changes, a backward clock, crash history round trips, bounded login delays, cancellation, overlapping sleep/lock/user events and duplicate wake notifications. |
| Debug `--check-recovery` | Passed against the real console dictionary and current screen identifiers. Missing, corrupt, unlisted and mismatched records failed closed. A matching fixture round-tripped and was consumed in temporary storage. Display snapshot unchanged. |
| Debug `--check-editor` | Ten light/dark renders passed at 752 × 446. Checked enabled actions, frames, numeric fields, arrow nudges, recovery overflow and Escape. |
| `python3 scripts/smoke-cx.py` after `./scripts/build.sh` | RunAtLoad reached PID 78713. SIGKILL restarted it as 78886. SIGSTOP triggered the six-second test watchdog, then PID 79042. Launch four exited successfully and stayed down for two throttle periods. A new bootstrap reached 79213 and a clean quit stayed stopped. Production uses a 20-second watchdog. |
| Installed controller | A real CX login job started in standby with no editor or virtual display. Opening the app reached the existing process. The shortcut passed, Screen Recording was denied, and Start stayed disabled. Stop exited with status 0. Disable and re-enable both succeeded. |
| DMG | Verified image integrity, mounted read-only and verified the ad hoc signatures and arm64 executables of both apps. The included login script matched source. |

The smoke job exercises launchd bootstrap and process failure on a logged-in Mac. Sleep, wake and new boot timing are simulated in state tests. Physical sleep, power loss, reboot, fresh login and end-to-end resumption of a verified projection have **not** been observed. The command-line probe and the GUI app can have different Screen Recording results.
