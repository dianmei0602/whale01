#include <metal_stdlib>
using namespace metal;

// 与 HTML 演示一致的透明声音柱：音量控制高度，音调控制能量左右位置。
[[ stitchable ]] half4 voiceBars(
    float2 position,
    half4 color,
    float2 size,
    float time,
    float level,
    float pitch
) {
    float2 uv = (position - size * 0.5) / min(size.x, size.y) * 2.0;
    if (length(uv) > 1.0) { return half4(0.0); }

    float t = time;
    float barMask = 0.0;
    float barGlow = 0.0;

    for (int i = 0; i < 21; i++) {
        float fi = float(i);
        float bx = (fi - 10.0) * 0.058;
        float nx = (fi - 10.0) / 10.0;

        float bell = max(0.16, 1.0 - 0.86 * nx * nx);
        float active = 0.20 + 0.80 * abs(sin(t * 2.3 + fi * 1.15));

        float pitchPos = pitch * 2.0 - 1.0;
        float bump = exp(-pow((nx - pitchPos) * 2.4, 2.0));

        float height = (0.055 + level * 0.70 * active + 0.03 * sin(t * 1.6 + fi * 0.55)) * bell;
        height *= 0.60 + 0.85 * bump;
        float top = max(0.018, height);
        float bottom = -top;

        float halfW = 0.018;
        float inX = 1.0 - smoothstep(halfW - 0.005, halfW, abs(uv.x - bx));
        float inY = (1.0 - smoothstep(top - 0.006, top, uv.y))
                  * smoothstep(bottom, bottom + 0.006, uv.y);

        float glowX = 1.0 - smoothstep(halfW, halfW + 0.012, abs(uv.x - bx));
        float glowY = (1.0 - smoothstep(top, top + 0.035, uv.y))
                    * smoothstep(bottom - 0.035, bottom, uv.y);

        barMask += inX * inY;
        barGlow += glowX * glowY;
    }

    barMask = min(barMask, 1.0);
    barGlow = min(barGlow, 1.0);

    float3 barColor = mix(float3(0.10, 0.72, 1.0), float3(0.28, 0.55, 1.0), pitch);
    float3 rgb = barColor * (0.90 + level * 0.30) + barColor * barGlow * 0.12;
    float alpha = clamp(barMask + barGlow * 0.16, 0.0, 1.0);

    return half4(half3(rgb), half(alpha));
}