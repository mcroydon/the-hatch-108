shader_type canvas_item;

uniform float u_time = 0.0;
uniform float u_alert_intensity : hint_range(0.0, 2.0) = 0.0;
uniform float u_alert_speed : hint_range(0.5, 16.0) = 2.5;
uniform float u_em_intensity : hint_range(0.0, 2.0) = 0.0;
uniform float u_crt_glow : hint_range(0.0, 1.5) = 0.75;
uniform float u_whiteout : hint_range(0.0, 1.0) = 0.0;
uniform vec2 u_beacon_left = vec2(0.1003, 0.1337);
uniform vec2 u_beacon_right = vec2(0.8984, 0.1321);
uniform vec2 u_crt_center = vec2(0.5000, 0.6650);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;

	// Electromagnetic lensing & shake during System Failure
	if (u_em_intensity > 0.001) {
		vec2 dir = uv - vec2(0.5, 0.42);
		float dist = length(dir);
		float wave = sin(dist * 28.0 - u_time * 18.0) * 0.006 * u_em_intensity;
		vec2 jitter = vec2(
			sin(u_time * 71.0) * 0.004,
			cos(u_time * 59.0) * 0.004
		) * u_em_intensity;
		uv += normalize(dir + vec2(0.0001)) * wave + jitter;
		uv = clamp(uv, vec2(0.001), vec2(0.999));
	}

	// Chromatic aberration under electromagnetic stress
	vec3 col;
	if (u_em_intensity > 0.01) {
		float ca = 0.0045 * u_em_intensity;
		col.r = texture(TEXTURE, clamp(uv + vec2(ca, 0.0), 0.0, 1.0)).r;
		col.g = texture(TEXTURE, uv).g;
		col.b = texture(TEXTURE, clamp(uv - vec2(ca, 0.0), 0.0, 1.0)).b;
	} else {
		col = texture(TEXTURE, uv).rgb;
	}

	// Subtle overhead fluorescent hum micro-flicker (heavier during EM anomaly)
	float hum = 1.0 + 0.012 * sin(u_time * 37.7) + 0.006 * sin(u_time * 113.0);
	if (u_em_intensity > 0.05) {
		float dip = step(0.18, hash21(vec2(floor(u_time * 19.0), 7.0)));
		hum *= mix(1.0, 0.55 + 0.45 * dip, min(1.0, u_em_intensity));
	}
	col *= hum;

	// Ambient green phosphor spill from the CRT onto the beige bezel and desk
	vec2 crt_d = (uv - u_crt_center) * vec2(1.78, 1.0);
	float crt_falloff = exp(-dot(crt_d, crt_d) * 7.5);
	col += vec3(0.03, 0.14, 0.05) * crt_falloff * u_crt_glow;

	// Dual caged red emergency beacon strobes
	if (u_alert_intensity > 0.001) {
		// Alternating rotating beacon pulse (left and right slightly out of phase)
		float pulse_l = pow(0.5 + 0.5 * sin(u_time * u_alert_speed), 2.2);
		float pulse_r = pow(0.5 + 0.5 * sin(u_time * u_alert_speed + 2.2), 2.2);

		vec2 dl = (uv - u_beacon_left) * vec2(1.78, 1.0);
		vec2 dr = (uv - u_beacon_right) * vec2(1.78, 1.0);

		float core_l = exp(-dot(dl, dl) * 95.0);
		float halo_l = exp(-dot(dl, dl) * 3.8);
		float core_r = exp(-dot(dr, dr) * 95.0);
		float halo_r = exp(-dot(dr, dr) * 3.8);

		// Red wash across the concrete walls
		vec3 red_wash = vec3(0.95, 0.10, 0.06) * (
			(halo_l * 0.52 + core_l * 1.15) * pulse_l +
			(halo_r * 0.52 + core_r * 1.15) * pulse_r
		) * u_alert_intensity;

		// Slight warm crimson ambient tint across entire room during intense klaxon
		float global_pulse = 0.5 * (pulse_l + pulse_r);
		col = mix(col, col * vec3(1.22, 0.72, 0.68), clamp(u_alert_intensity * global_pulse * 0.35, 0.0, 0.55));
		col += red_wash;
	}

	// Electromagnetic white-blue discharge climax flash
	if (u_whiteout > 0.001) {
		vec3 flash_col = vec3(0.92, 0.97, 1.0);
		col = mix(col, flash_col, clamp(u_whiteout, 0.0, 1.0));
	}

	COLOR = vec4(col, 1.0);
}
