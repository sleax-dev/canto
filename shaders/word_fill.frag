#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_progress; // 0..1 across the word
    float u_feather;  // soft edge as a fraction of the word width
    float u_dim;      // opacity of the part not sung yet
};

layout(binding = 1) uniform sampler2D source;

// Karaoke sweep with a soft edge: bright where already sung, dim where not
void main() {
    float edge = u_progress * (1.0 + u_feather) - u_feather;
    float lit = 1.0 - smoothstep(edge, edge + u_feather, qt_TexCoord0.x);
    fragColor = texture(source, qt_TexCoord0) * mix(u_dim, 1.0, lit) * qt_Opacity;
}
