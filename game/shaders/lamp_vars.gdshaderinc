// Shared by the inside of a street lamp: reflector, filament and glass.
instance uniform float on : instance_index(1) = 1.0;      // how much light is still in it
instance uniform float heat : instance_index(8) = 1.0;    // white hot 1, orange .6, dull red .3, cold 0
instance uniform float crack : instance_index(9) = 0.0;
instance uniform float soot : instance_index(10) = 0.0;
vec3 hot(float h) {
	vec3 c = mix(vec3(0.0), vec3(0.42, 0.020, 0.004), smoothstep(0.0, 0.16, h)); c = mix(c, vec3(1.05, 0.13, 0.015), smoothstep(0.14, 0.36, h));
	c = mix(c, vec3(1.9, 0.62, 0.12), smoothstep(0.34, 0.66, h)); return mix(c, vec3(2.4, 1.62, 0.85), smoothstep(0.62, 1.0, h));
}
