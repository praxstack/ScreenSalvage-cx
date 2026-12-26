# Verification

## Observed on Apple Silicon

macOS 27.3.1, Xcode 27.3, Swift 6.4.4. A 2880 × 1864 built-in panel was scaled to 1920 × 1243 points with a 3840 × 2486 backing surface. An existing 1080p extended display stayed connected. No live trial was initiated.

| Check | Result |
| --- | --- |
| SwiftPM XCTest | 9 passed. Insets, minimums, eight handles, drawing, negative origins, aspect-fit pointer mapping, trial deadline, Keep, stale pulses, malformed frames, idle status and pipe EOF. |
| Additional geometry sweep | 229,905 pointer samples passed across three scales and three origins. |
| Installed apps | Both Info.plists and ad hoc signatures verified. Editor launch, one-click quit, and relaunch observed. Physical modes, origins and primary ID stayed unchanged. |
| Preview-only integration | 678 × 424 pt window inside a 1600 × 731 pt outline. Start stayed disabled before shortcut delivery. Outline dismissed cleanly. |
| Disposable worker | Invalid direct launch rejected. Dry child exited after its test controller was killed. Continuous pulses still timed out at 30.14 seconds on the final build. A separate harness stopped after missing pulses even after Keep. |
| Recovery comparison | An earlier dry run returned exit 11 at 30.33 seconds. No detailed snapshot was recorded for that run. Three subsequent instrumented release runs had identical pre/post displays and passed. The original discrepancy remains unexplained. |
| Runtime | All required private selectors and Carbon registration were available. A successful command-line capture preflight does not establish GUI app consent. |

To reproduce from the source directory with the app closed, run `swift test`, `swift build`, then `"$(swift build --show-bin-path)/Rescue" --preview-check`. This briefly shows the editor and outline. The debug-only `--check-editor` renders the app's own views to `.build/`. The release `--probe` command in the README uses the real parent/child lease with virtual display creation disabled.

## Still requires a visible, user-initiated trial

- Test **⌃⌥⌘S** in preview. Allow Screen Recording via macOS. Do not continue if any outline edge is hidden.
- Start a trial, confirm the first frame, and let it expire without Keep. Verify normal display layout. Repeat and test the shortcut while another app has focus.
- In laptop-only mode verify the menu bar, Dock, text sharpness, cursor at four corners, app switching, clicks, selection drags, scrolling, typing and window placement. Check Mission Control and native fullscreen separately. Try returning via a click on the projection.
- Stop on any wrong or missing frame. Verify the display layout and window positions. After a successful trial, Keep, explicitly save and verify the saved preset after relaunch.

These live behaviors, actual crash restoration with the display active, and physical visibility of the damaged panel remain unverified. There is no automatic activation.
