//
//  HeroProgress.metal
//  MoviesAPICore
//

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Fills the view from the leading edge up to `progress` (0...1) with a soft,
/// anti-aliased edge and a highlight that rides just behind the leading edge.
///
/// Use with `.colorEffect`. The source color is the fill color, so apply it
/// to a filled shape (e.g. `Capsule().fill(.white)`).
[[ stitchable ]] half4 heroProgress(
    float2 position,
    half4 color,
    float2 size,
    float progress
) {
    // Match the old indicator: starts at half width, grows to full width.
    float fill = (0.5 + 0.5 * clamp(progress, 0.0, 1.0)) * size.x;

    // 1pt anti-aliased leading edge.
    float mask = 1.0 - smoothstep(fill - 1.0, fill, position.x);

    // Soft glow near the leading edge, dimmer toward the trailing end.
    float glow = exp(-pow((position.x - (fill - 2.0)) / 3.0, 2.0)) * 0.35;
    float falloff = mix(0.75, 1.0, position.x / max(fill, 1.0));

    half4 base = color * half(falloff);
    base.rgb = mix(base.rgb, half3(1.0), half(glow));
    return base * half(mask);
}
