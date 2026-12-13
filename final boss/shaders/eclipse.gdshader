shader_type canvas_item;
render_mode unshaded;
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
	float rim = step(0.001,dissolve)*(1.0-smoothstep(0.,0.07,value-dissolve));
	COLOR.rgb = mix(COLOR.rgb,edge.rgb,rim);
	COLOR.rgb = mix(COLOR.rgb,vec3(1.,0.94,0.79),flash);
}
