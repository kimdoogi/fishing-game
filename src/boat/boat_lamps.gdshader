// The trawler's squid-fishing lamps. The boat is one textured mesh, so the
// bulbs are picked out by colour (pale yellow glass in the texture) above a
// height on the mast. Lit only by the cyan sky from below they used to read as
// flat green blobs; now they glow warm white.
shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float lamp_y = 0.0;      // mesh-local height above which pale-yellow texels are bulbs
uniform float glow = 1.0;        // emission strength, raised in dark zones

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float pale_yellow = step(0.85, c.r) * step(0.85, c.g) * step(c.b, 0.88);
	float lamp = pale_yellow * step(lamp_y, local_y);
	// Glass bulb by day: warm frosted glass, darker toward the rim so it reads
	// as a round bulb rather than a flat white blob.
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 bulb = mix(vec3(0.95, 0.74, 0.42), vec3(0.5, 0.36, 0.2), smoothstep(0.3, 0.95, rim));
	ALBEDO = mix(c, bulb, lamp);
	ROUGHNESS = mix(0.8, 0.2, lamp);
	SPECULAR = mix(0.5, 0.9, lamp);
	EMISSION = vec3(1.0, 0.78, 0.42) * (glow * (1.0 - 0.6 * rim) + 0.12) * lamp;
}
