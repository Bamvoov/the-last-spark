shader_type canvas_item;

uniform vec2 size = vec2(640.0, 360.0);
uniform vec2 spark;
uniform vec2 shard;
uniform float darkness = 0.0;
uniform float shard_light = 0.0;
uniform float tunnel = 0.0;
uniform float tunnel_x = 0.0;
uniform float tunnel_bottom = 0.0;
uniform float flash = 0.0;

float grain(vec2 pixel) {
	return fract(sin(dot(floor(pixel / 3.0), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * size;
	float radius = 25.0 + 2.0 * sin(TIME * 2.0);
	float glow = 1.0 - smoothstep(5.0, radius + 14.0, distance(p, spark));
	float gold = 1.0 - smoothstep(0.0, 29.0, distance(p, shard));
	float snow = grain(p);
	vec3 ink = vec3(0.009, 0.012, 0.023)
		+ (glow * 0.37 + gold * shard_light * 0.73) * vec3(0.62, 0.35, 0.08) * (0.41 + 0.42 * snow);
	float crack = abs(p.x - tunnel_x - 3.0 * sin(floor(p.y / 14.0)));
	float opening = (1.0 - smoothstep(4.0, 28.0, crack)) * tunnel
		* (1.0 - smoothstep(tunnel_bottom + 8.0, tunnel_bottom + 25.0, p.y));
	ink += vec3(0.90, 0.64, 0.23) * opening * (0.64 + 0.30 * snow);
	ink = mix(ink, vec3(1.0, 0.89, 0.57), flash);
	COLOR = vec4(ink, darkness * (1.0 - glow * 0.95 * (1.0 - flash)));
}
