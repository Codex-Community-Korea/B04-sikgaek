shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D leaf_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_opacity : filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap_anisotropic;
void fragment() {
    vec4 color = texture(leaf_color,UV);
    vec3 vegetation = color.rgb*COLOR.rgb;
    float shade = dot(vegetation,vec3(0.22,0.69,0.09));
    ALBEDO = mix(vegetation,shade*vec3(0.92,0.99,0.86),0.22)*vec3(0.89,0.87,0.81);
    ALPHA = texture(leaf_opacity,UV).r;
    ALPHA_SCISSOR_THRESHOLD = clamp(0.41 - length(fwidth(UV))*0.52,0.34,0.41);
    NORMAL_MAP = texture(leaf_normal,UV).rgb;
    NORMAL_MAP_DEPTH = 0.33;
    ROUGHNESS = 0.87;
    SPECULAR = 0.19;
    RIM = 0.16;
    RIM_TINT = 0.65;
}