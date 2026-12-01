shader_type canvas_item;

uniform float u_time = 0.0;
uniform float u_active : hint_range(0.0, 1.0) = 0.45;
uniform float u_em_glitch : hint_range(0.0, 1.5) = 0.0;

float rand1(float n) {
	return fract(sin(n) * 43758.5453123);
}

void fragment() {
	// Barrel distortion for curved 1979 CRT tube glass
	vec2 centered = UV * 2.0 - 1.0;
	float r2 = dot(centered, centered);
	vec2 warped = centered * (1.0 + 0.085 * r2);
	vec2 uv = warped * 0.5 + 0.5;

	// Smooth rounded-rectangle glass tube mask so edges melt into the physical monitor bezel
	vec2 q = abs(centered) - vec2(0.84, 0.82);
	float rounded_dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float edge_mask = 1.0 - smoothstep(0.10, 0.19, rounded_dist);

	if (edge_mask <= 0.001 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		// Horizontal scan jitter during System Failure EM surge
		vec2 sample_uv = uv;
		if (u_em_glitch > 0.01) {
			float row = floor(uv.y * 55.0);
			float tear = (rand1(row + floor(u_time * 24.0)) - 0.5) * 0.045 * u_em_glitch;
			sample_uv.x = clamp(sample_uv.x + tear, 0.0, 1.0);
		}

		// Sample main phosphor + subtle 4-tap bloom
		vec4 base = texture(TEXTURE, sample_uv);
		vec2 px = vec2(0.0035, 0.0045);
		vec3 bloom = (
			texture(TEXTURE, clamp(sample_uv + vec2(px.x, 0.0), 0.0, 1.0)).rgb +
			texture(TEXTURE, clamp(sample_uv - vec2(px.x, 0.0), 0.0, 1.0)).rgb +
			texture(TEXTURE, clamp(sample_uv + vec2(0.0, px.y), 0.0, 1.0)).rgb +
			texture(TEXTURE, clamp(sample_uv - vec2(0.0, px.y), 0.0, 1.0)).rgb
		) * 0.25;

		vec3 col = base.rgb + bloom * 0.42;

		// Subtle P39 dark-green CRT background glow even on blank areas
		float radial = clamp(1.0 - r2 * 0.48, 0.2, 1.0);
		vec3 tube_base = vec3(0.014, 0.048, 0.022) * (0.55 + 0.55 * u_active) * radial;
		col = max(col, tube_base) + tube_base * 0.35;

		// Crisp CRT horizontal scanlines
		float scan = 0.84 + 0.16 * sin(sample_uv.y * 230.0 * 3.14159265);
		col *= scan;

		// Subtle 60Hz phosphor refresh hum
		col *= 0.97 + 0.03 * sin(u_time * 52.0);

		// Subtle glass reflection highlight in upper-left of tube
		vec2 refl = uv - vec2(0.24, 0.18);
		float glass_sheen = exp(-dot(refl * vec2(1.4, 2.2), refl * vec2(1.4, 2.2)) * 12.0) * 0.075;
		col += vec3(0.55, 0.72, 0.60) * glass_sheen;

		// Inner CRT glass shadow vignette
		float vig = clamp(1.0 - r2 * 0.28, 0.35, 1.0);
		col *= vig;

		COLOR = vec4(col, edge_mask * 0.96);
	}
}
