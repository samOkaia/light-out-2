// The inked, painted light shared by every surface.
// Real light underneath (slopes from the surface pictures, gloss, wet highlights), then gathered into brushed tones like a painter over film.
const float TONES = 5.0;
float painted(float v, float brush) {
	// v: real light, 0..1+. The brush picture shifts the borders between tones, so they look laid by hand, not computed.
	float s = sqrt(max(v, 0.0)); float x = s * TONES + (brush - 0.5) * 0.95;
	float f = fract(x); float w = clamp(fwidth(x) * 0.8, 0.10, 0.5);
	float t = (floor(x) + smoothstep(0.5 - w, 0.5 + w, f)) / TONES;
	t = mix(s, t, 0.62); return max(t * t - 0.004, 0.0);
}
vec3 cotangent(vec3 n, vec3 p, vec2 uv, vec2 slope) {
	vec3 dp1 = dFdx(p), dp2 = dFdy(p); vec2 du1 = dFdx(uv), du2 = dFdy(uv);
	vec3 a = cross(dp2, n), b = cross(n, dp1); vec3 T = a * du1.x + b * du2.x; vec3 B = a * du1.y + b * du2.y;
	float m = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12)); return normalize(n + (T * m * slope.x + B * m * slope.y) * sign(dot(cross(dp1, dp2), n) + 1e-9));
}
