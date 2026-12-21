shader_type canvas_item;
render_mode unshaded;

uniform vec4 dust : source_color = vec4(0.47, 0.245, 0.105, 0.52);
uniform vec4 pepper : source_color = vec4(0.205, 0.09, 0.035, 0.79);
uniform float drift_speed : hint_range(0.0, 3.0) = 1.0;
uniform float grain_sway : hint_range(0.0, 0.10, 0.005) = 0.045;
uniform float grain_density : hint_range(0.0, 1.0) = 0.56;
uniform float fall_distance : hint_range(0.0, 0.5) = 0.32;
uniform float mist_expansion : hint_range(0.0, 0.4) = 0.24;
uniform float mist_sink : hint_range(0.0, 0.2) = 0.075;
uniform float lifetime = 4.0;
uniform float coarse_progress = 0.0;
uniform float fine_progress = 0.0;
uniform float spread = 1.0;
uniform float draw_diameter = 4.6;
uniform float age = 0.0;
uniform float phase = 0.0;
uniform float opacity = 1.0;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Each grid cell owns one landing point and one stable flight duration.
// Only inspect rows which can cross this pixel at the current time.
float falling_grains(vec2 p, float scale, float seed, float progress, bool coarse) {
	vec2 grid = (p + seed) * scale;
	float aa = max(fwidth(grid.x) * 0.55, 0.005);
	// Skip the extra mist padding outside all possible grain trajectories.
	if (abs(p.x) > 1.2 || abs(p.y) > 1.1 + fall_distance) {
		return 0.0;
	}
	float travel = fall_distance * scale;
	float low = grid.y + travel * (1.0 - min(progress / 0.55, 1.0));
	float high = grid.y + travel * (1.0 - progress);
	// Include adjacent cells so grains crossing a column boundary stay visible.
	float sway = grain_sway * scale * (coarse ? 0.45 : 1.0);
	float margin = (progress < 1.0 ? sway : 0.0) + aa;
	int first_col = int(floor(grid.x - margin));
	int last_col = int(floor(grid.x + margin));
	float result = 0.0;
	for (int row = int(floor(low - aa)); row <= int(floor(high + aa)); row++) {
		for (int col = first_col; col <= last_col; col++) {
			vec2 id = vec2(float(col), float(row));
			if (hash(id) > grain_density) {
				continue;
			}
			// Convert the drawn radius from grid cells to cloud coordinates.
			// Both fine layers share a size range despite their different scales.
			float r = 0.030 + 0.105 * pow(hash(id + 5.1), 3.0);
			float smallest = coarse ? 0.030 / 10.0 : 0.030 / 43.0;
			float largest = coarse ? 0.135 / 10.0 : 0.135 / 21.0;
			float size_ratio = clamp((r / scale - smallest) / (largest - smallest), 0.0, 1.0);
			float duration = mix(1.0, 0.55, sqrt(size_ratio));
			float u = min(progress / duration, 1.0);
			vec2 offset = vec2(hash(id + 13.2), hash(id - 7.1)) - 0.5;
			vec2 target = id + 0.5 + offset * 0.58;
			vec2 landing = target / scale - seed;
			float mask = coarse
				? 1.0 - smoothstep(0.24, 0.95, length(landing / vec2(1.0, 0.76)))
				: 1.0 - smoothstep(0.18, 1.03, length(landing));
			target.y -= travel * (1.0 - u);
			// A single wind-driven arc, with no lateral motion after landing.
			float direction = hash(id + 19.5) < 0.5 ? -1.0 : 1.0;
			float bend = 4.0 * u * (1.0 - u);
			float gust = 0.76 + 0.24 * sin(u * 5.0 + hash(id + 4.7) * TAU);
			target.x += direction * sway * bend * gust * (1.0 - 0.52 * size_ratio);
			float dot_alpha = 1.0 - smoothstep(r - aa, r + aa, length(grid - target));
			// Fade each deposit at its own pace, independent of damage ticks.
			float end = mix(0.63, 1.0, hash(id + 62.7));
			float elapsed = clamp((age - 0.5) / (lifetime - 0.5), 0.0, 1.0);
			float residue = 1.0 - smoothstep(end * 0.36, end, elapsed);
			result += mask * dot_alpha * residue * (0.36 + 0.64 * hash(id + 2.2));
		}
	}
	return result;
}
// Positive canvas Y points down. Sample above the ground at release,
// then let each layer approach the ground at its own settling speed.
vec2 settling_layer(vec2 p, float k, float layer_age) {
	float landing = lifetime * (0.86 + 0.07 * k);
	float u = clamp(layer_age / landing, 0.0, 1.0);
	p.y += fall_distance * (1.0 - u) - mist_sink * smoothstep(0.0, 1.0, u);
	float t = u * 3.0 * drift_speed;
	float breeze = sin(phase + k + t * 0.8) - sin(phase + k);
	p.x -= 0.036 * breeze + 0.022 * sin(p.y * 4.0 + phase + t);
	return p;
}

void fragment() {
	vec2 p = (UV - 0.5) * draw_diameter;
	float elapsed = clamp((age - 0.5) / (lifetime - 0.5), 0.0, 1.0);
	float expansion = 1.0 + mist_expansion * (1.0 - pow(1.0 - elapsed, 2.0));
	float mist = 0.0;
	float grains = falling_grains(p, 10.0, phase, coarse_progress, true);
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		// Expand the wisps together with their silhouette, leaving grains fixed.
		vec2 layer = settling_layer(p, k, age) / expansion;
		vec2 q = layer / spread;
		vec2 uv = layer + phase + k * 14.7;
		float billow = value_noise(uv * 3.3);
		float detail = value_noise(uv * 8.0 + billow);
		float field = mix(billow, detail, 0.31);
		float edge = 1.0 - smoothstep(0.18, 1.03, length(q) + 0.46 * (0.5 - field));
		// Let thin patches dissolve first. Keep the noise attached to the
		// settling layer so the remaining wisps drift without flickering.
		float pocket = value_noise(uv * 5.2 + vec2(1.7, 3.6));
		float persistence = clamp(0.47 * field + 0.38 * pocket + 0.15 * edge, 0.0, 1.0);
		float end = mix(0.42, 1.0, smoothstep(0.18, 0.83, persistence));
		float wisp = 1.0 - smoothstep(end - 0.36, end, elapsed);
		mist += edge * smoothstep(0.13, 0.86, field) * wisp;
		if (i > 0) {
			float scale = i == 1 ? 21.0 : 43.0;
			grains += falling_grains(p, scale, phase + k * 14.7, fine_progress, false) * (1.0 - k * 0.24);
		}
	}
	float dilute = 1.0 / (1.0 + age / lifetime);
	float fog = dust.a * (1.0 - exp(-mist * 0.92)) * dilute / expansion;
	float bits = clamp(grains * pepper.a, 0.0, 1.0) * sqrt(dilute);
	vec3 tint = mix(dust.rgb, vec3(0.79, 0.48, 0.24), smoothstep(0.8, 2.8, mist) * 0.68);
	float alpha = opacity * (fog + bits * (1.0 - fog));
	COLOR = vec4(mix(tint, pepper.rgb, bits), alpha);
}
