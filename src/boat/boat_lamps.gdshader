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
	ALBEDO = mix(c, vec3(1.0, 0.97, 0.88), lamp);
	ROUGHNESS = mix(0.8, 0.15, lamp);
	SPECULAR = mix(0.5, 0.9, lamp);
	EMISSION = vec3(1.0, 0.86, 0.6) * glow * lamp;
}
