shader_type canvas_item;

uniform float desaturation = 1.0;
uniform float tree_life = 0.0;
uniform float heartbeat = 0.0;
uniform float mist_time = 0.0;
uniform float arrival_shadow = 0.0;
uniform float camera_x = 0.0;

vec2 grove(float x, float y, float start, float crop, float scale_x) {
	return vec2((crop + (x - start) * scale_x) / 720.0, y);
}

void fragment() {
	float x = UV.x * 1600.0;
	float y = UV.y;
	// Blend staggered, forward-facing crops. The last crop retains the original tree and floor alignment.
	vec4 tex = texture(TEXTURE, grove(x, y, 0.0, 0.0, 0.91));
	if (x >= 385.0 && x < 1360.0) {
		tex = mix(tex, texture(TEXTURE, grove(x, y, 385.0, 91.0, 0.70)), smoothstep(385.0, 485.0, x));
		if (x >= 790.0) {
			tex = mix(tex, texture(TEXTURE, grove(x, y, 790.0, 14.0, 0.83)), smoothstep(790.0, 895.0, x));
		}
	}
	if (x >= 1264.0) {
		vec4 tree = texture(TEXTURE, grove(x, y, 1360.0, 480.0, 1.0));
		tex = mix(tex, tree, smoothstep(1264.0, 1360.0, x));
	}
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 grey = mix(tex.rgb, vec3(lum), desaturation);
	vec2 tree_uv = vec2((480.0 + x - 1360.0) / 720.0, y);
	float dist_to_root = length((tree_uv - vec2(0.86, 0.78)) * vec2(1.8, 1.0));
	float warmth = tree_life > 0.001 ? 1.0 - smoothstep(tree_life * 2.1 - 0.2, tree_life * 2.1 + 0.02, dist_to_root) : 0.0;
	float fog_y = 0.69 + 0.04 * sin((x - camera_x * 0.33) * 0.011 - mist_time * 0.38);
	float fog = exp(-pow((y - fog_y) * 15.0, 2.0)) * (1.0 - smoothstep(0.8, 0.855, y));
	vec3 rgb = mix(grey, tex.rgb, warmth) + vec3(0.014, 0.017, 0.029) * fog;
	float bark = smoothstep(0.02, 0.25, tex.r - tex.b + lum * 0.3);
	rgb += vec3(1.0, 0.62, 0.14) * bark * heartbeat * exp(-dist_to_root * 3.8);
	float shadow_front = mix(830.0, 1700.0, arrival_shadow);
	float shadow = (1.0 - smoothstep(shadow_front - 160.0, shadow_front, x)) * smoothstep(0.0, 0.23, arrival_shadow);
	rgb *= mix(vec3(1.0), vec3(0.13, 0.10, 0.26), shadow * mix(0.35, 1.0, arrival_shadow));
	COLOR = vec4(rgb, tex.a);
}
