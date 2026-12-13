shader_type canvas_item;

uniform float desaturation = 1.0;
uniform float tree_life = 0.0;
uniform float greenery_wave = 0.0;
uniform float heartbeat = 0.0;
uniform float mist_time = 0.0;
uniform float arrival_shadow = 0.0;
uniform float camera_x = 0.0;
uniform sampler2D lush_forest_tex : filter_nearest;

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
	float tree_blend = 0.0;
	if (x >= 1264.0) {
		tree_blend = smoothstep(1264.0, 1360.0, x);
		vec4 tree = texture(TEXTURE, grove(x, y, 1360.0, 480.0, 1.0));
		tex = mix(tex, tree, tree_blend);
	}
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 grey = mix(tex.rgb, vec3(lum), desaturation);
	vec2 tree_uv = vec2((480.0 + x - 1360.0) / 720.0, y);
	float dist_to_root = length((tree_uv - vec2(0.86, 0.78)) * vec2(1.8, 1.0));
	float warmth = tree_life > 0.001 ? 1.0 - smoothstep(tree_life * 2.1 - 0.2, tree_life * 2.1 + 0.02, dist_to_root) : 0.0;
	float fog_y = 0.69 + 0.04 * sin((x - camera_x * 0.33) * 0.011 - mist_time * 0.38);
	float fog = exp(-pow((y - fog_y) * 15.0, 2.0)) * (1.0 - smoothstep(0.8, 0.855, y));
	vec3 rgb = mix(grey, tex.rgb, warmth) + vec3(0.014, 0.017, 0.029) * fog;

	// Expanding greenery & sunlit forest restoration from the Great Golden Tree.
	float wave_dist = length(vec2((x - 1506.0) / 1600.0, (y - 0.50) * 0.48));
	float wave_front = greenery_wave * 1.18;
	float greenery = greenery_wave > 0.001 ? 1.0 - smoothstep(wave_front - 0.14, wave_front, wave_dist) : 0.0;
	float wave_edge = (greenery_wave > 0.001 && greenery_wave < 0.995)
		? smoothstep(wave_front - 0.15, wave_front - 0.05, wave_dist) * (1.0 - smoothstep(wave_front - 0.05, wave_front + 0.02, wave_dist))
		: 0.0;
	if (greenery > 0.001) {
		vec4 lush = texture(lush_forest_tex, vec2(fract(x / 720.0), y));
		float is_lush_sky = smoothstep(0.02, -0.07, lush.g - lush.b) * (1.0 - smoothstep(0.55, 0.80, y));
		float is_green = clamp(smoothstep(-0.02, 0.06, lush.g - lush.r) + smoothstep(0.835, 0.855, y) * (1.0 - smoothstep(0.88, 0.90, y)), 0.0, 1.0);
		vec3 lush_lit = lush.rgb * vec3(1.12, 1.44, 0.98);
		lush_lit = mix(lush_lit, lush_lit * vec3(0.92, 1.25, 0.82) + vec3(0.08, 0.22, 0.05), is_green * 0.65);
		vec3 dawn_sky = mix(vec3(0.22, 0.50, 0.42), vec3(0.88, 0.82, 0.46), smoothstep(0.05, 0.82, y) * 0.68);
		lush_lit = mix(lush_lit, dawn_sky + lush.rgb * 0.22, is_lush_sky * 0.88);
		float golden_bark = smoothstep(0.04, 0.22, tex.r - tex.b);
		float trunk_core = smoothstep(1435.0, 1485.0, x) * smoothstep(0.28, 0.42, y) * (1.0 - smoothstep(0.84, 0.88, y));
		float keep_gold = tree_blend * clamp(max(golden_bark, trunk_core) * (1.0 - smoothstep(0.845, 0.885, y) * 0.65), 0.0, 1.0);
		vec3 gold_lit = tex.rgb * vec3(1.24, 1.18, 0.96) + vec3(0.18, 0.14, 0.03) * greenery;
		vec3 restored = mix(lush_lit, gold_lit, keep_gold);
		rgb = mix(rgb, restored, greenery);
	}
	rgb += vec3(1.0, 0.86, 0.36) * wave_edge * 0.65;

	float bark = smoothstep(0.02, 0.25, tex.r - tex.b + lum * 0.3);
	rgb += vec3(1.0, 0.62, 0.14) * bark * heartbeat * exp(-dist_to_root * 3.8);
	float shadow_front = mix(830.0, 1700.0, arrival_shadow);
	float shadow = (1.0 - smoothstep(shadow_front - 160.0, shadow_front, x)) * smoothstep(0.0, 0.23, arrival_shadow);
	rgb *= mix(vec3(1.0), vec3(0.13, 0.10, 0.26), shadow * mix(0.35, 1.0, arrival_shadow));
	COLOR = vec4(rgb, tex.a);
}
