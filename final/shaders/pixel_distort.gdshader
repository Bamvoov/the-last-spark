shader_type canvas_item;

uniform float pixel_size : hint_range(1.0, 24.0) = 1.0;
uniform float distortion : hint_range(0.0, 0.08) = 0.0;
uniform float time_sec = 0.0;

void fragment() {
	vec2 tex_size = vec2(textureSize(TEXTURE, 0));
	vec2 grid = max(vec2(1.0), tex_size / pixel_size);
	vec2 uv = floor(UV * grid) / grid;
	float row_jitter = sin(uv.y * 42.0 + time_sec * 18.0) * cos(uv.y * 19.0 - time_sec * 11.0);
	uv.x += row_jitter * distortion;
	uv.y += sin(uv.x * 28.0 + time_sec * 14.0) * distortion * 0.45;
	COLOR = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
}
