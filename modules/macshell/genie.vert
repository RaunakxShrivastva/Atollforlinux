#version 440
// Authentic macOS Genie minimize: cubic S-curve funnel pouring into the Dock target.
// Build:  /usr/lib/qt6/bin/qsb --qt6 -o genie.vert.qsb genie.vert
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    vec4 win;       // x, y, width (.z), height (.w)
    vec4 target;    // Dock slot x, y, width (.z), height (.w)
};

float sCurve(float t) {
    float c = clamp(t, 0.0, 1.0);
    return c * c * (3.0 - 2.0 * c);
}

void main()
{
    vec2 uv = qt_MultiTexCoord0;
    float p = clamp(progress, 0.0, 1.0);

    // Phase 1: bottom edges curve smoothly toward the dock slot
    float bend = sCurve(p / 0.42);
    // Phase 2: rows pour downward into the dock slot, bottom rows leading
    float fall = clamp((p - 0.16) / 0.84, 0.0, 1.0);
    fall = sCurve(fall);

    // Vertical position: bottom rows (uv.y = 1) lead the top rows (uv.y = 0)
    float rowDelay = (1.0 - uv.y) * 0.38;
    float rowT = sCurve(clamp((fall * 1.38) - rowDelay, 0.0, 1.0));
    float y0 = win.y + uv.y * win.w;
    float y1 = target.y + uv.y * target.w;
    float y = mix(y0, y1, rowT);

    // Horizontal S-curve funnel: normalized vertical progress toward dock
    float dockBottom = target.y + target.w;
    float span = max(1.0, dockBottom - win.y);
    float k = clamp((y - win.y) / span, 0.0, 1.0);
    // S-curve + slight exponential pinch creates the authentic concave macOS Genie neck
    float funnel = sCurve(pow(k, 1.25));

    // Blend from straight window edges -> curved funnel -> exact dock slot
    float leftCurve  = mix(win.x, target.x, funnel);
    float rightCurve = mix(win.x + win.z, target.x + target.z, funnel);
    float squeeze = clamp(bend * (1.0 - rowT) + rowT, 0.0, 1.0);

    float left  = mix(win.x, leftCurve, squeeze);
    float right = mix(win.x + win.z, rightCurve, squeeze);
    // Once row enters final drop, lock smoothly onto target width
    left  = mix(left, target.x, rowT * rowT);
    right = mix(right, target.x + target.z, rowT * rowT);

    float x = mix(left, right, uv.x);

    qt_TexCoord0 = uv;
    gl_Position = qt_Matrix * vec4(x, y, 0.0, 1.0);
}
