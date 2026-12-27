shader_type sky;
render_mode use_quarter_res_pass;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 c = mix(vec3(0.030, 0.058, 0.17), vec3(0.008, 0.016, 0.055), smoothstep(0.0, 0.7, h));
	vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.25) * 0.12;
	float n = texture(paint, uv + TIME * 0.0006).r + (texture(paint, uv * 3.1).r - 0.5) * 0.25;
	c = mix(c, c * 1.55 + vec3(0.004, 0.006, 0.015), smoothstep(0.55, 0.57, n) * step(0.02, h));
	c = mix(c, c * 1.35, smoothstep(0.68, 0.70, n) * step(0.02, h));
	COLOR = c;
}
