shader_type canvas_item;
render_mode unshaded;

uniform float clearing_x = 1280.0;
uniform float life : hint_range(0., 1.) = 0.0;
uniform float heartbeat = 0.0;
uniform float dread : hint_range(0., 1.) = 0.0;
uniform float mist_time = 0.0;

const float FRAME_WIDTH = 640.0;
const float GROVE_WIDTH = 320.0;
const float OVERLAP = 64.0;

float grove_source_x(float grove, float local_x) {
	// Shift and vary the width of each crop. Sample only the bare forest on the left of the painting.
	float start = 18.0 + 13.0 * cos(grove * 2.17);
	float scale_x = 0.86 + 0.065 * sin(grove * 1.89);
	return (start + local_x * scale_x) / FRAME_WIDTH;
}

void fragment() {
	float world_x = UV.x * (clearing_x + FRAME_WIDTH);
	float grove = floor(world_x / GROVE_WIDTH);
	float local_x = mod(world_x, GROVE_WIDTH);
	vec2 clearing_uv = vec2((world_x - clearing_x) / FRAME_WIDTH, UV.y);
	bool at_clearing = world_x >= clearing_x;

	float source_x = at_clearing ? clearing_uv.x : grove_source_x(grove, local_x);
	vec3 art = texture(TEXTURE, vec2(source_x, UV.y)).rgb;
	float join_x = at_clearing ? world_x - clearing_x : local_x;
	if (world_x >= GROVE_WIDTH && join_x < OVERLAP) {
		float prior_grove = at_clearing ? floor(clearing_x / GROVE_WIDTH) - 1.0 : grove - 1.0;
		float prior_x = grove_source_x(prior_grove, GROVE_WIDTH + join_x);
		vec3 previous = texture(TEXTURE, vec2(prior_x, UV.y)).rgb;
		art = mix(previous, art, smoothstep(0.0, OVERLAP, join_x));
	}

	float luminance = dot(art, vec3(0.299, 0.587, 0.114));
	vec3 dead = vec3(0.012, 0.012, 0.025) + luminance * vec3(0.26, 0.26, 0.34);
	vec3 result = dead;
	if (at_clearing) {
		float distance_to_root = length((clearing_uv - vec2(0.89, 0.825)) * vec2(1.6, 1.0));
		float warmth = 1.0 - smoothstep(life * 1.92 - 0.19, life * 1.92 + 0.01, distance_to_root);
		float bark = smoothstep(0.03, 0.29, art.r - art.b);
		vec3 glow = vec3(1.0, 0.58, 0.11) * bark * heartbeat * exp(-distance_to_root * 4.0);
		result = mix(dead, art, warmth) + glow;
	}

	float approach = smoothstep(clearing_x - 340.0, clearing_x + 170.0, world_x);
	float drift = sin(world_x * 0.009 - mist_time * 0.32) + 0.42 * sin(world_x * 0.022 + mist_time * 0.21);
	float mist_y = 0.75 + drift * 0.026;
	float fog = exp(-pow(abs(UV.y - mist_y) * 14.0, 2.0));
	result += vec3(0.033, 0.011, 0.048) * approach * fog * (1.0 - life);
	float shadow = mix(0.52, 0.27, 1.0 - smoothstep(0.0, 0.95, clearing_uv.x));
	COLOR = vec4(result * mix(1.0, shadow, dread), 1.0);
}
