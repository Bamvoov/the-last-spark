shader_type canvas_item;
render_mode unshaded;

uniform vec2 spark_position;
uniform vec2 shard_position;
uniform float spark_radius = 80.0;
uniform float spark_energy = 0.40;
uniform float shard_energy = 0.43;
varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float spark = 1.0 - smoothstep(5.0, spark_radius, distance(world_position, spark_position));
	float shard = 1.0 - smoothstep(4.0, 43.0, distance(world_position, shard_position));
	vec3 illumination = vec3(1.0, 0.83, 0.59) * (spark_energy * spark + shard_energy * shard);
	COLOR.rgb *= illumination;
}
