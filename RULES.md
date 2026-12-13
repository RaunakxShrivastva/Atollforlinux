# Glance-Linux Strict Porting Rules
1. SOURCE OF TRUTH: `_reference/glance` is the exact macOS SwiftUI source.
Inspect its views, colors, spacing, corner radii and state machines
before writing QML. Never invent generic UI.
2. NO CHEAP ANIMATIONS: No linear easing or robotic 200ms NumberAnimations.
Port SwiftUI .spring() to QML SpringAnimation or Easing.OutBack /
Easing.BezierSpline.
3. DO NOT REWRITE EXISTING SHELL: Never overwrite my Dynamic Notch or
Lock Overlay. Only inject the Face ID state and Edge Light layer.
4. VISUAL FIDELITY:
- Vector icons (QtQuick.Shapes / SVG), never emojis or pixelated PNGs.
- Dark-mode typography (Inter or system sans-serif), generous padding,
frosted translucent surfaces where Glance uses .ultraThinMaterial.
5. ZERO PLACEHOLDERS: No // TODO or mock functions in final wired code.
6. ISOLATED TESTING: Every phase includes a standalone test_<name>.py
runner so I can inspect and approve before moving forward.
