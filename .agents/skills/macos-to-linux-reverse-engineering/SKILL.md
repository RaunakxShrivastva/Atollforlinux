---
name: macos-to-linux-reverse-engineering
description: Framework and methodology for reverse-engineering macOS Swift/SwiftUI desktop toolkits (such as Vorssaint) and porting them with 100% architectural and functional parity to Linux using Quickshell (Qt6/QML), Python, and Wayland/Hyprland IPC.
---

# macOS to Linux Reverse Engineering & Porting Guide

This skill guides the automated inspection, decomposition, and native Linux reimplementation of macOS utility apps (specifically Vorssaint and similar toolkits).

## 1. Source Code Extraction Pipeline

When porting a feature from `/tmp/vorssaint-utils/Sources/Vorssaint/`:
1. **Locate Feature Model & Logic**:
   - Services are under `Services/<Feature>/`.
   - UI views are under `UI/<Feature>/`.
   - Data structures, notification keys, and persistent settings are in `Core/` or the feature's support files.
2. **Deconstruct SwiftUI to QML Components**:
   - `VStack` / `HStack` / `ZStack` -> `ColumnLayout` / `RowLayout` / `Item` with `anchors`.
   - `@State` / `@Binding` / `@ObservedObject` -> QML `property` / singleton services with signal notifications.
   - `withAnimation(.spring(...))` -> Quickshell `NumberAnimation` with cubic bezier or spring curves.
   - Custom shapes & masks -> `MultiEffect` mask with smooth squircle radii.
3. **Map macOS APIs to Linux Equivalents**:
   - `CoreAudio / AudioServerPlugIn` -> PipeWire / PulseAudio via `libpulse` / `wpctl` / `pactl`.
   - `SkyLight / WindowServer / CGWindowList` -> Hyprland IPC (`hyprctl -j clients`, `hyprctl dispatch`) + `grim`.
   - `IOKit / SMC / AppleSMC` -> Linux `/sys/class/hwmon/`, `/sys/class/thermal/`, `lm_sensors`.
   - `NSWorkspace / RunningApplication` -> `/proc/`, `desktop_entries.json`, `hyprctl`.
   - `NSPasteboard` -> Wayland clipboard protocols via `wl-clipboard` (`wl-paste -w`).
   - `AVFoundation / ScreenCaptureKit` -> `grim`, `slurp`, `wf-recorder`, PipeWire portal loopback.
   - `Vision framework (OCR)` -> `tesseract-ocr` pipeline.

## 2. Verification Protocol
1. **Asset Export**: Extract native SVGs and icons from `Resources/` to `assets/`.
2. **Daemon Integrity**: Keep helper scripts in `bin/` with JSON output for asynchronous QML consumption.
3. **Non-blocking Execution**: Always execute background tasks via `Process` or dedicated Python services without locking the QML rendering thread.
