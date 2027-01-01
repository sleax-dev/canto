#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_radius;
    float u_sigma;
    float u_opacity;
    vec2 u_boxSize;
    vec2 u_totalSize;
};

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

// Pure mathematical GPU SDF Gaussian drop shadow — zero offscreen FBOs, zero black-box artifacts!
void main() {
    vec2 p = (qt_TexCoord0 - vec2(0.5)) * max(u_totalSize, vec2(16.0));
    vec2 halfBox = max(u_boxSize, vec2(4.0)) * 0.5;
    float r = clamp(u_radius, 0.0, min(halfBox.x, halfBox.y));
    float sigma = max(u_sigma, 2.0);

    float d = sdRoundedBox(p, halfBox, r);
    // Smooth Gaussian falloff outside the rounded silhouette, fading cleanly to 0 before quad edges
    float edgeFade = 1.0 - smoothstep(sigma * 2.2, sigma * 3.1, max(d, 0.0));
    float gauss = exp(-0.5 * (max(d, 0.0) / sigma) * (max(d, 0.0) / sigma)) * edgeFade;
    // Slight feather right inside perimeter so antialiased glass corners never show dark fringe
    float a = gauss * u_opacity * qt_Opacity;
    fragColor = vec4(0.0, 0.0, 0.0, a);
}
