shader_type spatial;
render_mode world_vertex_coords, depth_draw_always, cull_back, specular_schlick_ggx;

// Gerstner waves. The same sum runs on the CPU in ocean.gd (get_height),
// so anything floating matches the rendered surface exactly.
const int WAVE_COUNT = 6;
uniform vec2 wave_dirs[6];
uniform vec2 wave_params[6]; // x = steepness, y = wavelength
uniform float wave_time = 0.0;
uniform float wave_scale = 1.0;
uniform float y_offset = 0.0;

uniform vec3 color_shallow : source_color = vec3(0.34, 0.95, 0.82);
uniform vec3 color_deep : source_color = vec3(0.04, 0.60, 0.66);
uniform vec3 color_abyss : source_color = vec3(0.02, 0.36, 0.52);
uniform vec3 color_crest : source_color = vec3(0.45, 0.95, 0.88);
uniform vec3 color_horizon : source_color = vec3(0.50, 0.88, 0.90);
uniform vec3 color_foam : source_color = vec3(1.0, 1.0, 1.0);

uniform float depth_falloff = 0.16;
uniform float clarity = 0.28;
uniform float refraction = 0.035;
uniform float facet_strength = 1.0;
uniform float foam_scale = 0.05;
uniform float crest_foam = 1.0;
uniform float shore_foam_width = 1.6;

uniform vec3 boat_pos = vec3(0.0);
uniform vec2 boat_fwd = vec2(0.0, -1.0);
uniform float boat_speed = 0.0;
uniform float boat_half_beam = 2.1;
uniform float boat_half_len = 7.0;

uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 v_world;
varying vec3 v_normal_w;
varying float v_jacobian;

void vertex() {
	vec3 p = VERTEX;
	vec2 xz = p.xz;
	vec3 disp = vec3(0.0);
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);
	for (int i = 0; i < WAVE_COUNT; i++) {
		vec2 d = wave_dirs[i];
		float steep = wave_params[i].x * wave_scale;
		float k = TAU / wave_params[i].y;
		float c = sqrt(9.8 / k);
		float a = steep / k;
		float f = k * (dot(d, xz) - c * wave_time);
		float s = sin(f);
		float co = cos(f);
		disp.x += d.x * a * co;
		disp.z += d.y * a * co;
		disp.y += a * s;
		tangent += vec3(-d.x * d.x * steep * s, d.x * steep * co, -d.x * d.y * steep * s);
		binormal += vec3(-d.x * d.y * steep * s, d.y * steep * co, -d.y * d.y * steep * s);
	}
	p += disp;
	p.y += y_offset;
	VERTEX = p;
	v_world = p;
	v_normal_w = normalize(cross(binormal, tangent));
	NORMAL = v_normal_w;
	// Determinant of the horizontal displacement: where it shrinks, the surface is
	// pinching into a crest, which is where foam belongs.
	v_jacobian = tangent.x * binormal.z - tangent.z * binormal.x;
}

float wake_mask(vec2 xz) {
	vec2 rel = xz - boat_pos.xz;
	vec2 right = vec2(-boat_fwd.y, boat_fwd.x);
	float along = dot(rel, -boat_fwd); // > 0 behind the boat's centre
	float side = abs(dot(rel, right));
	float sp = clamp(abs(boat_speed) / 8.0, 0.0, 1.0);
	// Churned water straight behind the stern.
	float behind = along - boat_half_len * 0.55;
	float len = 80.0 * sp + 0.001;
	float t = clamp(behind / len, 0.0, 1.0);
	float w = boat_half_beam * (0.75 + 2.4 * t);
	float core = (1.0 - smoothstep(w * 0.45, w, side)) * step(0.0, behind) * (1.0 - t);
	// The V spreading from the bow.
	float from_bow = along + boat_half_len;
	float arm_pos = max(from_bow, 0.0) * 0.36 + boat_half_beam * 0.55;
	float arm_w = 0.9 + from_bow * 0.035;
	float arm = (1.0 - smoothstep(0.0, arm_w, abs(side - arm_pos))) * step(0.0, from_bow);
	arm *= 1.0 - clamp(from_bow / (len * 1.2 + 16.0), 0.0, 1.0);
	return clamp(core * 0.8 + arm * 0.75, 0.0, 1.0) * sp;
}

void fragment() {
	float dist = length(VERTEX);

	// Low-poly facets up close, smooth analytic normal far away (facets shimmer at distance).
	vec3 smooth_n = normalize((VIEW_MATRIX * vec4(v_normal_w, 0.0)).xyz);
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(facet, smooth_n) < 0.0) {
		facet = -facet;
	}
	float facet_mix = (1.0 - smoothstep(70.0, 260.0, dist)) * facet_strength;
	vec3 n = normalize(mix(smooth_n, facet, facet_mix));
	NORMAL = n;

	// What is behind the water at this pixel.
	float zraw = texture(depth_tex, SCREEN_UV).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, zraw, 1.0);
	vec3 scene_v = up.xyz / max(up.w, 0.000001);
	bool nothing_behind = zraw < 0.0000001;
	float thickness = nothing_behind ? 500.0 : max(0.0, length(scene_v) - dist);
	vec3 scene_w = (INV_VIEW_MATRIX * vec4(scene_v, 1.0)).xyz;
	float vdepth = nothing_behind ? 500.0 : max(0.0, v_world.y - scene_w.y);

	// Refraction: nudge the lookup by the surface normal, but never pull in pixels
	// that are in front of the water.
	vec2 ref_uv = SCREEN_UV + n.xy * refraction * clamp(thickness, 0.0, 1.0);
	float zraw2 = texture(depth_tex, ref_uv).r;
	vec4 up2 = INV_PROJECTION_MATRIX * vec4(ref_uv * 2.0 - 1.0, zraw2, 1.0);
	float d2 = length(up2.xyz / max(up2.w, 0.000001));
	if (zraw2 > 0.0000001 && d2 < dist) {
		ref_uv = SCREEN_UV;
	}
	vec3 scene_col = texture(screen_tex, ref_uv).rgb;

	// Water body colour by vertical depth, lighter on crests, hazier at grazing angles.
	float deep_t = 1.0 - exp(-vdepth * depth_falloff);
	vec3 water = mix(color_shallow, color_deep, deep_t);
	water = mix(water, color_abyss, smoothstep(12.0, 60.0, vdepth) * 0.6);
	float crest_t = smoothstep(0.15, 1.3, v_world.y - y_offset);
	water = mix(water, color_crest, crest_t * 0.45);
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
	water = mix(water, color_horizon, fres * 0.35);
	float opacity = clamp(1.0 - exp(-thickness * clarity), 0.0, 1.0);

	// Foam: wave crests, anything touching the water, and the boat's wake.
	vec2 fuv = v_world.xz * foam_scale;
	float n1 = texture(foam_noise, fuv + vec2(wave_time * 0.012, wave_time * 0.007)).r;
	float n2 = texture(foam_noise, fuv * 2.7 - vec2(wave_time * 0.02, -wave_time * 0.011)).r;
	float noise = n1 * 0.6 + n2 * 0.4;
	float crest = smoothstep(0.86, 0.52, v_jacobian) * crest_foam;
	float shore = 1.0 - smoothstep(0.0, shore_foam_width, vdepth);
	float lines = 0.5 + 0.5 * sin(vdepth * 4.5 - wave_time * 1.7 + noise * 5.0);
	float wake = wake_mask(v_world.xz);
	float amount = crest * 0.95 + shore * (0.6 + 0.5 * lines) * 1.25 + wake;
	float foam = smoothstep(0.0, 0.07, amount - (noise * 0.82 + 0.13));
	foam *= 1.0 - smoothstep(350.0, 900.0, dist);

	ALBEDO = mix(water * opacity, color_foam, foam);
	EMISSION = scene_col * (1.0 - opacity) * (1.0 - foam);
	ROUGHNESS = mix(0.07, 0.85, foam);
	SPECULAR = 0.38;
	METALLIC = 0.0;
}
