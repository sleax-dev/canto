#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_radiusTop;
    float u_radiusBottom;
    vec2 u_size;
    vec2 u_crop; // the part of the picture that is shown, when its shape is another one
    vec4 qt_SubRect_source; // small pictures share one large texture
};

layout(binding = 1) uniform sampler2D source;

// Signed distance to a rounded box with independent top & bottom corner radii
float sdRoundedBoxTB(vec2 p, vec2 b, float rTop, float rBot) {
    float r = (p.y < 0.0) ? rTop : rBot;
    vec2 q = abs(p) - b + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
    vec2 sz = max(u_size, vec2(4.0));
    vec2 halfSz = sz * 0.5;
    vec2 at = (qt_TexCoord0 - qt_SubRect_source.xy) / qt_SubRect_source.zw - vec2(0.5);
    vec2 p = at * sz;
    float maxR = min(halfSz.x, halfSz.y);
    float d = sdRoundedBoxTB(p, halfSz, clamp(u_radiusTop, 0.0, maxR), clamp(u_radiusBottom, 0.0, maxR));
    float mask = 1.0 - smoothstep(-0.75, 0.75, d);
    vec4 col = texture(source, qt_SubRect_source.xy + (at * u_crop + vec2(0.5)) * qt_SubRect_source.zw);
    fragColor = col * (mask * qt_Opacity);
}
