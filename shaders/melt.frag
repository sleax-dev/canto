#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_right; // where the right side starts to fade, 0..1; 1 keeps it
    float u_bottom;
};

layout(binding = 1) uniform sampler2D source;

// A picture that dissolves into what lies behind it
void main() {
    float right = 1.0 - smoothstep(u_right, 1.0, qt_TexCoord0.x);
    float bottom = 1.0 - smoothstep(u_bottom, 1.0, qt_TexCoord0.y);
    fragColor = texture(source, qt_TexCoord0) * (right * right * bottom * bottom * qt_Opacity);
}
