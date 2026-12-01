shader_type canvas_item;

// Toggleable post-processing shader supporting:
//   u_svga_mode = 1.0 : Mid-90s Sierra On-Line SVGA pre-rendered aesthetic
//                       (ordered 4x4 Bayer dithering + vintage palette quantization
//                        + faint SVGA CRT scanline softness)
//   u_svga_mode = 0.0 : Clean modern HD photorealism (subtle film grain & vignette only)
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float u_svga_mode : hint_range(0.0, 1.0) = 0.0;
uniform float u_time = 0.0;

float bayer4x4(vec2 pos) {
	int x = int(mod(pos.x, 4.0));
	int y = int(mod(pos.y, 4.0));
	int idx = y * 4 + x;
	float m[16] = float[16](
		 0.0,  8.0,  2.0, 10.0,
		12.0,  4.0, 14.0,  6.0,
		 3.0, 11.0,  1.0,  9.0,
		15.0,  7.0, 13.0,  5.0
	);
	return (m[idx] / 16.0) - 0.5;
}

float grain(vec2 uv, float t) {
	return fract(sin(dot(uv + vec2(t * 0.07, t * 0.13), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
}

void fragment() {
	vec2 screen_size = vec2(textureSize(screen_texture, 0));
	vec3 hd_col = texture(screen_texture, SCREEN_UV).rgb;

	// Subtle filmic vignette for both modes
	vec2 centered = SCREEN_UV * 2.0 - 1.0;
	float vig = 1.0 - dot(centered, centered) * 0.10;
	hd_col *= vig;

	if (u_svga_mode <= 0.01) {
		// Clean HD photorealism with ultra-subtle film grain
		vec3 clean = hd_col + grain(SCREEN_UV * 640.0, floor(u_time * 12.0)) * 0.010;
		COLOR = vec4(clamp(clean, 0.0, 1.0), 1.0);
	} else {
		// Mid-90s Sierra SVGA (640x360 virtual dither grid, ~18 levels per channel)
		// Keeps text & fine artwork crisp while evoking 1995 Phantasmagoria / Rama SVGA CD-ROM look
		vec2 virtual_res = vec2(640.0, 360.0);
		vec2 svga_uv = (floor(SCREEN_UV * virtual_res) + 0.5) / virtual_res;
		vec3 sampled = mix(hd_col, texture(screen_texture, svga_uv).rgb, 0.42);

		float b = bayer4x4(floor(SCREEN_UV * virtual_res));
		float levels = 22.0;
		vec3 dithered = floor((sampled + b / levels) * levels + 0.5) / levels;

		// Faint vintage SVGA CRT row modulation
		float scan = 0.965 + 0.035 * sin(SCREEN_UV.y * 360.0 * 3.14159265);
		dithered *= scan * vig;

		vec3 out_col = mix(hd_col, dithered, u_svga_mode);
		COLOR = vec4(clamp(out_col, 0.0, 1.0), 1.0);
	}
}
