---
name: pixel-perfect-apple-ui
description: Rigorous standards and automated verification procedures for replicating macOS Apple Liquid Glass, squircle geometry, spring animations, and typography with 100% pixel-perfect accuracy on Linux using Qt6/QML and Quickshell.
---

# Pixel-Perfect Apple UI Specification & Verification

Use this skill whenever designing, refining, or reviewing macOS-style interfaces in Atoll for Linux to ensure exact 1:1 fidelity with native Apple design language.

## 1. Design Language Standards

### A. Liquid Glass Platter & Surface
- **Background**: Translucent frosted glass matching dark/light mode context.
  - Normal state: `Qt.rgba(1.0, 1.0, 1.0, 0.12)` or `Qt.rgba(0.11, 0.11, 0.12, 0.75)`
  - Hover state: Smooth brightening transition to `Qt.rgba(1.0, 1.0, 1.0, 0.22)`
- **Specular Border**: Single 1px crisp specular edge highlight:
  - Normal state: `Qt.rgba(1.0, 1.0, 1.0, 0.24)`
  - Hover state: `Qt.rgba(1.0, 1.0, 1.0, 0.38)`
- **Multi-layer Blur**: `Quickshell.Widgets.BackgroundEffect` or `QtQuick.Effects.MultiEffect` with Gaussian blur radius 24–40px.

### B. Squircle Curvature (Continuous Corner Radii)
- Never use simple circular pills unless explicitly requested.
- Use continuous rounded squircle corners (`radius: 12-14px` for dock widgets, `radius: 18-24px` for notch & island cards, `radius: 10-12px` for buttons).
- Container elements must enforce `clip: true` and appropriate child margins (at least 3-6px from container borders) so internal content never clips or spills out.

### C. Motion & Spring Dynamics
- **Apple CASpringAnimation Translation**:
  - Damping: `0.75 - 0.82` (zero harsh bouncing, quick settling).
  - Duration: `180ms - 240ms` for micro-interactions; `320ms - 420ms` for panel expansions.
  - Easing: `Easing.BezierSpline` with control points `[0.25, 0.1, 0.25, 1.0]` (Apple standard ease-out).

## 2. Automated Visual Verification Loop
Before considering any visual task complete:
1. Capture real framebuffer screenshot using `grim`.
2. Crop the exact component bounding box.
3. Inspect pixel dimensions, margins, text elision, and color balance with `read_file`.
4. Validate that zero elements breach boundary borders.
