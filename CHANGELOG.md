# Changelog

## 0.3.1 · 2026-12-27

- Block preview, trial and automatic resume when another ScreenSalvage desktop is detected.
- Preserve damaged startup history for diagnosis, disable resume and enforce the restart limit with a second copy.
- Distinguish a broken worker connection from Stop. Check rollback before retrying an explicitly saved desktop.
- Release the emergency shortcut on return to idle and reacquire it for protected operations.
- Expose the crop position and dimensions to assistive technology. Manual edits clear preset selection. Option or Alt with the arrow keys resizes the rectangle.

Verify and save your layout again after updating. This build remains an ad hoc signed, unnotarized preview.

## 0.3.0 · 2026-12-26

- Added optional per-user login standby, crash recovery, a separate freeze watchdog and a three-start budget per two minutes.
- Added verified-profile recovery after sleep, unlock and login. Old presets stay manual. Stop clears automatic resume.
- Improved editor contrast, keyboard navigation, message layout and accessibility labels.
- Added a downloadable disk image with both apps and a reversible login script, a pixel-art demo and reproducible recovery checks.

The preview is ad hoc signed and unnotarized. See [hardware and test limits](docs/TESTS.md).
