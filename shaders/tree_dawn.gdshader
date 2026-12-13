shader_type canvas_item;
render_mode unshaded;

uniform sampler2D canopy : source_color, filter_linear_mipmap;
uniform float growth = 0.0;
uniform float opacity = 0.0;
uniform float clock = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.21,17.13))) * 1537.64);
}

void fragment() {
	// The world-space rectangle extends 1100 pixels above the roots.
	vec2 p = floor(UV * vec2(2400., 1400.) * 0.5) * 2.0 - vec2(1200., 1100.);
	float height = max(0., -p.y);
	float horizon = exp(-height / 310.);
	vec3 sky = mix(vec3(0.045,0.035,0.12),vec3(0.42,0.22,0.46),horizon);
	float star = hash(floor(p * 0.5));
	sky += step(0.997,star) * (0.4 + 0.25 * sin(clock * 2.0 + p.x)) * smoothstep(80.,340.,height);
	// Use the bare forest and its grass line under the new crown.
	float grove = fract((p.x + 430.) / 730.);
	float y = clamp((p.y * 0.69 + 308.) / 360.,0.,1.);
	vec3 forest = texture(TEXTURE,vec2(0.035 + grove * 0.54,y)).rgb;
	forest = mix(forest,texture(TEXTURE,vec2(0.035 + (grove - 1.) * 0.54 + 0.09,y)).rgb,smoothstep(0.84,1.,grove));
	vec3 scene = mix(forest,sky,smoothstep(135.,405.,height));
	scene *= 1.0 - smoothstep(26.,135.,p.y);
	float span = mix(550.,810.,growth);
	vec2 uv = p / span + vec2(0.55,0.925);
	vec4 tree = texture(canopy,clamp(uv,vec2(0.),vec2(1.)));
	float front = 0.24 + growth * 0.96 - height / span - abs(p.x / span) * 0.26;
	float bloom = smoothstep(-0.09,0.07,front + 0.045 * hash(floor(p / 8.)));
	float mask = tree.a * bloom * step(0.,uv.y) * step(uv.y,1.) * step(0.,uv.x) * step(uv.x,1.);
	float halo = exp(-length((p + vec2(0.,span * 0.64)) / vec2(330.,270.)));
	vec3 gold = vec3(1.,0.59,0.09);
	scene += gold * (halo * growth * 0.86 + 0.47 * exp(-length(p)/125.));
	vec3 bark = tree.rgb * vec3(1.48,1.12,0.61) + gold * (0.12 + 0.9 * (1.0 - bloom));
	scene = mix(scene,bark,mask);
	COLOR = vec4(scene,opacity);
}
