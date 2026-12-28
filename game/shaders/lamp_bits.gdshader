shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;
// Sparks, drops, smoke and glass of a lamp. Thrown by plain formulas in the vertex shader: nothing to compute per frame, same at every frame rate.
// instance basis: x = speed, y = (size, kind, life), z = (birth, random, floor height)
uniform float clock = 0.0; uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
varying float kind; varying float age; varying float rn; varying vec2 q;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz; vec3 v = MODEL_MATRIX[0].xyz; float size = MODEL_MATRIX[1].x; kind = floor(MODEL_MATRIX[1].y + 0.5); float life = max(MODEL_MATRIX[1].z, 0.01); float t = clock - MODEL_MATRIX[2].x; rn = MODEL_MATRIX[2].y; float low = MODEL_MATRIX[2].z;
	age = t / life; q = UV * 2.0 - 1.0; vec3 e = normalize(CAMERA_POSITION_WORLD - p); vec3 at; vec3 now; float near = distance(CAMERA_POSITION_WORLD, p);
	if (kind < 1.5 || kind > 2.5) {
		float g = 9.8; float hit = (v.y + sqrt(max(v.y * v.y + 2.0 * g * (p.y - low), 0.0))) / g;
		if (t < hit) { at = p + v * t - vec3(0.0, 0.5 * g * t * t, 0.0); now = v - vec3(0.0, g * t, 0.0); }
		else {
			vec3 h = vec3(p.x + v.x * hit, low, p.z + v.z * hit); vec3 w = vec3(v.x * 0.55 + (rn - 0.5) * 1.2, (g * hit - v.y) * 0.26, v.z * 0.55 + (fract(rn * 7.0) - 0.5) * 1.2); float o = t - hit; float rest = 2.0 * w.y / g;
			at = h + w * min(o, rest) - vec3(0.0, 0.5 * g * pow(min(o, rest), 2.0), 0.0); now = o < rest ? w - vec3(0.0, g * o, 0.0) : vec3(0.02, 0.0, 0.0); if (kind > 0.5 && kind < 1.5) size = 0.0;
		}
		at.y += 0.008;
		if (kind > 2.5) { float a = t < hit + 0.3 ? t * (9.0 + 14.0 * rn) + rn * 40.0 : rn * 40.0; vec3 X = vec3(cos(a), sin(a) * 0.6, sin(a * 0.7)); vec3 Y = normalize(cross(X, vec3(rn, 0.7, 1.0 - rn))); at += (X * q.x + Y * q.y * 0.6) * size; }
		else { vec3 T = normalize(now + vec3(1e-4)); vec3 x = normalize(cross(T, e) + vec3(1e-5)); float w = max(size, near * 0.0010); at += x * q.x * w + T * q.y * (w * 1.5 + length(now) * (kind < 0.5 ? 0.016 : 0.012)); }
	} else {
		float k = 1.0 - exp(-1.6 * t); at = p + v * k / 1.6 + vec3(sin(t * 1.7 + rn * 6.0) * 0.05 * t, 0.10 * t, cos(t * 1.3 + rn * 9.0) * 0.04 * t); float s = size * (0.35 + 1.5 * k + 0.35 * t); vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), e)); vec3 y = cross(e, x);
		float a = rn * 6.283 + t * (rn - 0.5) * 1.4; at += (x * cos(a) + y * sin(a)) * q.x * s + (y * cos(a) - x * sin(a)) * q.y * s;
	}
	VERTEX = (t < 0.0 || age > 1.0) ? vec3(0.0, -50.0, 0.0) : at;
}
void fragment() {
	float r = length(q);
	if (kind < 0.5) { float c = (1.0 - smoothstep(0.5, 1.0, abs(q.x))) * (1.0 - smoothstep(0.6, 1.0, abs(q.y))); ALBEDO = mix(mix(vec3(2.6, 2.1, 1.5), vec3(2.2, 0.85, 0.16), smoothstep(0.05, 0.4, age)), vec3(0.7, 0.07, 0.01), smoothstep(0.45, 1.0, age)) * c; ALPHA = c * 0.4; }
	else if (kind < 1.5) { float c = (1.0 - smoothstep(0.55, 1.0, abs(q.x))) * (1.0 - smoothstep(0.7, 1.0, abs(q.y))) * 0.7; ALBEDO = vec3(0.42, 0.52, 0.72) * c; ALPHA = c; }
	else if (kind < 2.5) {
		float n = texture(paint, q * vec2(0.12, 0.05) + vec2(rn, rn * 3.7 + age * 0.05)).r; float d = (1.0 - r) * 1.1 + (n - 0.5) * 1.7 - 0.26 - age * 0.45; float c = smoothstep(0.0, 0.45, d) * smoothstep(1.0, 0.5, age) * smoothstep(0.0, 0.06, age) * 0.24;
		ALBEDO = mix(vec3(0.16, 0.20, 0.32), vec3(0.34, 0.39, 0.54), n) * c * (1.0 - step(1.0, r)); ALPHA = c * (1.0 - step(1.0, r));
	}
	else { float c = step(q.y, 1.0 - abs(q.x + 0.3 * (rn - 0.5)) * 1.9) * smoothstep(1.0, 0.85, age); float g = 0.35 + 0.65 * abs(sin(age * 60.0 * (0.4 + rn) + rn * 9.0)) * (1.0 - step(0.6, age)); ALBEDO = vec3(0.50, 0.62, 0.82) * g * c; ALPHA = c * 0.75; }
}
