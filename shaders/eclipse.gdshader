shader_type canvas_item;
render_mode unshaded;
uniform float fractures = 0.0;
uniform float silhouette = 0.0;
uniform float dissolve = 0.0;
uniform float flash = 0.0;
uniform bool trim_sheet_mark = true;
uniform vec4 edge : source_color = vec4(0.86,0.34,1.0,1.0);

void fragment() {
	// The bottom corner of the sheet carries a mark outside the character.
	if (trim_sheet_mark && UV.x > 0.931 && UV.y > 0.90) discard;
	vec2 cell = floor(UV * vec2(390.,292.));
	float grain = fract(sin(dot(cell,vec2(41.21,17.13))) * 1537.64);
	float value = mix(grain,fract(UV.y*2.),0.58);
	if (value < dissolve) discard;
	COLOR.rgb *= 1.0 - 0.94 * silhouette;
	if (fractures > 0.0) {
		vec2 p = UV * 7.0 + 0.08 * sin(UV.yx * 93.0);
		float nearest = 4.0;
		float second = 4.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 tile = floor(p) + vec2(float(x),float(y));
				vec2 seed = fract(sin(vec2(dot(tile,vec2(37.,17.)),dot(tile,vec2(13.,59.)))) * 7351.);
				float d = length(tile + seed - p);
				second = min(second, max(nearest, d));
				nearest = min(nearest, d);
			}
		}
		float crack = 1.0 - smoothstep(0.0, 0.085, second - nearest);
		float spread = smoothstep(0.0, 0.12, fractures - length(UV - vec2(0.56,0.48)));
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0,0.78,0.24), crack * spread);
	}
	float rim = step(0.001,dissolve)*(1.0-smoothstep(0.,0.07,value-dissolve));
	COLOR.rgb = mix(COLOR.rgb,edge.rgb,rim);
	COLOR.rgb = mix(COLOR.rgb,vec3(1.,0.94,0.79),flash);
}
