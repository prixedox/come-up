shader_type spatial;
// The sea: the concept paint's water bands (shallow shelves light, deep water dark) under two scrolling ripple
// normal maps, with a sky-tinted fresnel and a sharp sun glint.
render_mode cull_disabled;

uniform sampler2D paint : source_color, filter_linear;
uniform sampler2D ripple_a : hint_normal;
uniform sampler2D ripple_b : hint_normal;
uniform vec4 deep : source_color = vec4(0.14, 0.31, 0.42, 1.0);
uniform vec4 sky : source_color = vec4(0.62, 0.76, 0.84, 1.0);
uniform float map_size = 5120.0;
uniform float night = 0.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world.xz / map_size;
	vec3 band = deep.rgb;
	if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		band = texture(paint, uv).rgb;
	}
	vec3 na = texture(ripple_a, world.xz / 70.0 + TIME * vec2(0.012, 0.007)).rgb;
	vec3 nb = texture(ripple_b, world.xz / 23.0 - TIME * vec2(0.010, 0.015)).rgb;
	NORMAL_MAP = normalize(mix(na, nb, 0.5));
	NORMAL_MAP_DEPTH = 0.6;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(band * mix(1.0, 0.25, night), sky.rgb, fres * 0.55);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	METALLIC = 0.0;
}
