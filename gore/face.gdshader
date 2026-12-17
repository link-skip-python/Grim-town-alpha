shader_type spatial;
render_mode sss_mode_skin;
// The head of somebody unhurt (skin.gdshader takes over once they are).

uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float skin = 0.28;
varying float eyeball;

#include "res://gore/face.gdshaderinc"
#include "res://look/relief.gdshaderinc"

void vertex() {
	eyeball = COLOR.a;
	VERTEX += face_moves(CUSTOM0.xyz, COLOR);
}

void fragment() {
	vec4 tex = texture(albedo, UV);
	ALBEDO = tex.rgb;
	float eye = step(0.6, eyeball);
	ROUGHNESS = mix(0.70, 0.10, eye);
	SPECULAR = mix(0.42, 0.55, eye);
#ifndef CUTOUT
	if (eye < 0.5) {
		vec4 pores = relief(albedo, UV, VERTEX, NORMAL, 0.006, 0.0022);
		NORMAL = pores.xyz;
		ALBEDO *= pores.w;
		ROUGHNESS = clamp(0.62 - 0.35 * (pores.w - 1.0), 0.45, 0.8);
	}
#endif
	SSS_STRENGTH = skin * (1.0 - eye * 0.8);
	SSS_TRANSMITTANCE_COLOR = vec4(0.65, 0.12, 0.05, 1.0) * step(0.01, skin);
	SSS_TRANSMITTANCE_DEPTH = 0.04;
#ifdef CUTOUT
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	SSS_STRENGTH = 0.0;
#endif
}
