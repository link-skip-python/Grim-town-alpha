shader_type spatial;
// The clothes of somebody unhurt (gore/skin.gdshader takes over once they are).
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform bool painted = false;              // vertex colours: skin that matches a borrowed head

#include "res://look/relief.gdshaderinc"

void fragment() {
	vec4 bumps = relief(albedo, UV, VERTEX, NORMAL, 0.030, 0.006);
	ALBEDO = texture(albedo, UV).rgb * tint * (painted ? COLOR.rgb : vec3(1.0)) * bumps.w;
	NORMAL = bumps.xyz;
	ROUGHNESS = clamp(0.86 - 0.12 * (bumps.w - 0.8), 0.6, 0.95);
	SPECULAR = 0.4;
}
