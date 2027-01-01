#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_time;
    float u_intensity;
    float u_hasArt;
    vec4 u_colorA;
    vec4 u_colorB;
    vec4 u_colorC;
    vec4 u_colorD;
};

layout(binding = 1) uniform sampler2D artTex;

vec2 rot2d(vec2 p, float a) {
    float c = cos(a);
    float s = sin(a);
    return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// Authentic Apple Music Full-Screen Fluid Album-Art Swirling Mesh Shader
// Warps & blends 3 slowly counter-rotating blurred layers of the live album cover + harmonic palette depth!
void main() {
    vec2 uv = qt_TexCoord0;
    float t = u_time * 0.14;

    // Fallback harmonic 4-orb palette mesh (always available even before cover image finishes loading)
    vec2 p1 = vec2(0.28 + 0.22 * sin(t * 1.1), 0.30 + 0.20 * cos(t * 0.9));
    vec2 p2 = vec2(0.76 + 0.18 * cos(t * 0.8 + 1.4), 0.28 + 0.24 * sin(t * 1.2));
    vec2 p3 = vec2(0.32 + 0.24 * cos(t * 0.7 + 2.6), 0.76 + 0.18 * sin(t * 1.0));
    vec2 p4 = vec2(0.74 + 0.20 * sin(t * 0.9 + 4.1), 0.72 + 0.22 * cos(t * 0.75));

    float w1 = exp(-3.0 * dot(uv - p1, uv - p1));
    float w2 = exp(-2.8 * dot(uv - p2, uv - p2));
    float w3 = exp(-3.2 * dot(uv - p3, uv - p3));
    float w4 = exp(-2.7 * dot(uv - p4, uv - p4));
    vec3 meshCol = (u_colorA.rgb * w1 + u_colorB.rgb * w2 + u_colorC.rgb * w3 + u_colorD.rgb * w4) / max(w1 + w2 + w3 + w4, 0.0001);

    vec3 col = meshCol;

    if (u_hasArt > 0.001) {
        // Organic liquid UV swirl across 3 counter-rotating zoomed samples of the blurred album cover
        vec2 c = uv - vec2(0.5);
        vec2 swirl1 = rot2d(c * 0.78, t * 0.42) + vec2(0.5) + vec2(0.08 * sin(t * 0.9 + uv.y * 2.2), 0.07 * cos(t * 0.8 + uv.x * 2.0));
        vec2 swirl2 = rot2d(c * 0.65, -t * 0.34 + 1.9) + vec2(0.5) + vec2(0.10 * cos(t * 0.7 - uv.x * 1.8), 0.09 * sin(t * 0.6 + uv.y * 2.4));
        vec2 swirl3 = rot2d(c * 0.92, t * 0.22 + 3.8) + vec2(0.5);

        vec3 s1 = texture(artTex, clamp(swirl1, vec2(0.04), vec2(0.96))).rgb;
        vec3 s2 = texture(artTex, clamp(swirl2, vec2(0.04), vec2(0.96))).rgb;
        vec3 s3 = texture(artTex, clamp(swirl3, vec2(0.04), vec2(0.96))).rgb;

        vec3 artFluid = s1 * 0.46 + s2 * 0.36 + s3 * 0.18;

        // Apple Music vibrancy boost so muted album covers become luminous atmospheric silk
        float luma = dot(artFluid, vec3(0.299, 0.587, 0.114));
        artFluid = mix(vec3(luma), artFluid, 1.52);
        artFluid = clamp(artFluid, 0.0, 1.0);

        col = mix(meshCol, artFluid, 0.86 * u_hasArt);
    }

    // Filmic contrast & soft vignette so crisp white SF Pro lyrics stay 100% legible everywhere
    float distCenter = length(uv - vec2(0.5));
    float vignette = smoothstep(1.18, 0.15, distCenter);
    float energy = 0.58 + 0.24 * u_intensity;
    col = mix(col * 0.32, col * energy, vignette);

    // Prevent overly bright white covers from washing out white lyrics
    float finalLuma = dot(col, vec3(0.299, 0.587, 0.114));
    if (finalLuma > 0.52) {
        col *= (0.52 / finalLuma);
    }

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
