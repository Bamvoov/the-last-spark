shader_type canvas_item;

uniform float desaturation : hint_range(0.0, 1.0) = 1.0;
uniform float tree_life : hint_range(0.0, 1.0) = 0.0;
uniform float heartbeat : hint_range(0.0, 1.5) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 grey = mix(tex.rgb, vec3(lum), desaturation);
	float dist_to_root = length((UV - vec2(0.86, 0.78)) * vec2(1.8, 1.0));
	float warmth = tree_life > 0.001 ? (1.0 - smoothstep(tree_life * 2.1 - 0.2, tree_life * 2.1 + 0.02, dist_to_root)) : 0.0;
	vec3 rgb = mix(grey, tex.rgb, warmth);
	float bark = smoothstep(0.02, 0.25, tex.r - tex.b + lum * 0.3);
	rgb += vec3(1.0, 0.62, 0.14) * bark * heartbeat * exp(-dist_to_root * 3.8);
	COLOR = vec4(rgb, tex.a);
}
