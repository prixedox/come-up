shader_type spatial;
// Building windows and tower glass: by day the kit's flat colour; at dusk and night a share of the panes lights up,
// picked per window cell from its world position, in warm or cool light.

uniform vec4 albedo : source_color = vec4(0.1, 0.15, 0.19, 1.0);
uniform vec4 warm : source_color = vec4(1.0, 0.82, 0.52, 1.0);
uniform vec4 cool : source_color = vec4(0.72, 0.86, 1.0, 1.0);
uniform float glow = 0.0;
uniform vec3 cell = vec3(1.6, 3.0, 1.6);
uniform float share = 0.55;
uniform float roughness = 0.35;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	vec3 c = floor((world + 0.013) / cell);
	float on = step(1.0 - share, hash(c));
	vec3 tint = mix(warm.rgb, cool.rgb, step(0.7, hash(c + 17.0)));
	ALBEDO = albedo.rgb * (1.0 - on * min(glow, 1.0) * 0.6);
	EMISSION = tint * on * glow;
	ROUGHNESS = roughness;
}
