---
name: native-ui-tester
description: Autonomously audits, tests, and visually verifies settings panels and UI changes in native Linux desktop apps (Qt/QML, GTK, Wayland/X11) without manual clicking.
---

# Native Linux UI & Settings Autonomous Tester

Use this skill whenever the user asks to test settings, verify UI controls, check visual regressions, or audit a native Linux desktop app.

## Phase 1: Static Wiring Audit (Fast Pre-Check)
Before launching the app, scan the settings panel source code and config/state layer:
1. Inventory every interactive control (toggles, sliders, dropdowns, color pickers, buttons).
2. Verify each control has:
   - An active event handler / signal-slot connection.
   - A state/config write path that persists across restarts.
   - A live UI update / repaint trigger.
3. Flag any dead, unwired, or non-persisting controls immediately.

## Phase 2: Automated State & Screenshot Capture
Do NOT rely on fragile screen-coordinate mouse clicking if config injection or IPC is available.

1. **Back up the user's current config** to `/tmp/app-config-backup` before modifying anything.
2. **Create a temporary test runner script** (`/tmp/run_ui_tests.sh` or `.py`) that:
   - Launches the app (or connects to the running instance if it supports live config reload).
   - Iterates through each setting (or logical groups like `default`, `min_values`, `max_values`, `toggles_flipped`).
   - Applies the setting change via config file mutation, IPC, CLI flag, or `QtTest`/`ydotool` as appropriate for the stack.
   - Waits `500ms–1000ms` for the UI to settle.
   - Captures a screenshot to `/tmp/ui-test-shots/<setting_name>_before.png` and `<setting_name>_after.png`:
     - **Wayland:** Use `grim` (use `hyprctl activewindow -j` or `slurp`/window geometry if cropping to the app/dock region).
     - **X11:** Use `import -window <id>` or `scrot`.
     - **Qt/QML (preferred if available):** Use `grabToImage()` inside a test harness for exact window capture.
3. **Restore the original config** from `/tmp/app-config-backup` as soon as the capture loop finishes.

## Phase 3: Autonomous Visual Inspection
You MUST inspect the captured PNGs yourself using your vision/file-reading capability:
1. Compare each `before.png` and `after.png` pair.
2. Check for:
   - **No-op bugs:** The setting changed in config, but the UI looks identical.
   - **Contrast & Readability:** White/light text blending into light backgrounds, or dark text on dark surfaces.
   - **Layout breakage:** Overlapping icons, clipped text, broken padding, or misaligned borders.
   - **Visual polish:** Confirm the effect looks user-friendly and matches the setting's label.

## Phase 4: Visual Report & Fix Loop
1. Generate a self-contained `/tmp/ui-test-shots/report.html` displaying all `before` and `after` screenshot pairs side-by-side with a Pass/Fail badge and your visual notes.
2. Present a concise summary table of:
   - Passed settings
   - Failed/Broken settings (with exact file + line number cause)
   - Visual/UX issues spotted in the screenshots
3. Ask the user if they want you to auto-fix the failed items and re-run the verification loop.

## Safety Rules
- Always back up and restore the user's real config file, even if the script crashes (use `trap` in bash or `try/finally` in Python).
- Never leave orphan app processes running after the test completes.
- Keep all temporary test scripts and screenshots inside `/tmp/ui-test-shots/` so the repo stays clean.
