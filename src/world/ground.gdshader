// Procedural surfaces for the harbour: paving, wooden planks, asphalt and stone.
// Patterns are laid out in world space so neighbouring slabs line up, and every
// vertical face below the waterline gets a dark, wet, weedy band.
shader_type spatial;
render_mode diffuse_burley;

uniform int pattern = 0;            // 0 paving, 1 planks (run along X), 2 asphalt, 3 stone blocks
uniform vec3 base_color : source_color = vec3(0.80, 0.79, 0.74);
uniform vec3 line_color : source_color = vec3(0.55, 0.54, 0.50);
uniform float tile = 1.6;           // paving stone / plank / block size in metres
uniform float water_y = 0.0;        // world height of the sea surface

// Moving furniture and decks use their mesh axes; harbour slabs share world axes.
uniform bool object_space = false;
varying vec3 surface_pos;
varying vec3 surface_normal;

void vertex() {
	surface_pos = object_space ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	surface_normal = object_space ? NORMAL : normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return v;
}

// Distance (in metres) to the nearest joint of a running-bond grid.
float joints(vec2 uv, vec2 size, out vec2 id) {
	vec2 g = uv / size;
	g.x += 0.5 * mod(floor(g.y), 2.0);
	id = floor(g);
	vec2 f = fract(g);
	vec2 d = min(f, 1.0 - f) * size;
	return min(d.x, d.y);
}

void fragment() {
	bool top = surface_normal.y > 0.5;
	vec2 uv = top ? surface_pos.xz : (abs(surface_normal.x) > 0.5 ? vec2(surface_pos.z, surface_pos.y) : vec2(surface_pos.x, surface_pos.y));
	vec3 col = base_color;
	float rough = 0.9;
	vec2 id;

	if (pattern == 0) {
		if (top) {
			float j = joints(uv, vec2(tile, tile), id);
			float h = hash(id);
			// A few stones are a warmer or cooler shade, like patched paving.
			col *= 0.82 + 0.24 * h;
			col = mix(col, col * vec3(1.08, 1.0, 0.86), step(0.8, hash(id + 7.0)));
			col = mix(col, col * vec3(0.9, 0.96, 1.05), step(0.85, hash(id + 13.0)));
			// Speckled concrete grit and a few dark stains.
			col *= 0.9 + 0.14 * noise(uv * 14.0);
			col *= 1.0 - 0.18 * smoothstep(0.62, 0.8, fbm(uv * 0.6 + id * 0.37));
			// Worn, darker rims toward each joint, then the joint itself.
			col *= mix(0.84, 1.0, smoothstep(0.02, 0.16, j));
			col = mix(line_color * 0.8, col, smoothstep(0.018, 0.045, j));
		} else {
			float j = joints(uv, vec2(tile * 1.6, tile * 0.7), id);
			col *= 0.84 + 0.12 * hash(id);
			col = mix(line_color * 0.85, col, smoothstep(0.02, 0.05, j));
		}
		// Broad grime and old water stains.
		col *= 0.80 + 0.26 * fbm(uv * 0.25);
	} else if (pattern == 1) {
		// Boards across the pier: each board spans X, joints run every `tile` along Z.
		float along = top ? surface_pos.z : uv.y;
		float b = floor(along / tile);
		float f = fract(along / tile);
		float footprint = max(fwidth(along / tile), 0.001);
		float distance_to_joint = min(f, 1.0 - f);
		float gap = smoothstep(0.018 - footprint * 0.5, 0.036 + footprint * 0.5, distance_to_joint);
		gap = mix(gap, 0.95, smoothstep(0.25, 1.0, footprint));
		float grain = fbm(vec2(surface_pos.x * 0.6 + b * 7.0, along * 9.0));
		col *= 0.82 + 0.22 * hash(vec2(b, 3.0)) + 0.12 * (grain - 0.5);
		col = mix(col * 0.35, col, gap);
		// Bolt heads over the posts.
		rough = 0.85;
	} else if (pattern == 2) {
		col *= 0.86 + 0.16 * noise(uv * 9.0) + 0.10 * (fbm(uv * 0.2) - 0.5);
		rough = 0.95;
	} else {
		float j = joints(uv, vec2(tile * 1.4, tile), id);
		col *= 0.80 + 0.25 * hash(id) + 0.15 * (fbm(uv * 1.5) - 0.5);
		col = mix(line_color, col, smoothstep(0.03, 0.08, j));
		rough = 0.95;
	}

	// Wet band and weed line on vertical faces near the water.
	if (!object_space && !top) {
		float wet = 1.0 - smoothstep(water_y + 0.5, water_y + 1.1 + 0.3 * noise(vec2(uv.x * 0.7, 0.0)), surface_pos.y);
		col = mix(col, col * vec3(0.42, 0.50, 0.46), wet);
		float weed = wet * (1.0 - smoothstep(water_y - 0.4, water_y + 0.35, surface_pos.y));
		col = mix(col, vec3(0.16, 0.30, 0.20), weed * 0.7);
		rough = mix(rough, 0.35, wet);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
}
