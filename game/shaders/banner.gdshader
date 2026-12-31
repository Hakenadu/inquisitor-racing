shader_type spatial;
render_mode cull_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap;
uniform vec3 col : source_color = vec3(.4, .02, .03);
void vertex(){
	float k = (1. - UV.x * 0.) * UV.y; float ph = MODEL_MATRIX[3].x + MODEL_MATRIX[3].z;
	VERTEX.z += sin(UV.y * 5. - TIME * 3. + ph) * .35 * k + sin(UV.x * 6. + TIME * 2. + ph) * .15 * k;
}
void fragment(){
	vec2 u = UV; u.y = u.y * 1.6 - .28; u.x = (u.x - .5) * 1.12 + .5;
	vec4 a = (u.y > 0. && u.y < 1. && u.x > 0. && u.x < 1.) ? texture(art, u) : vec4(0.);
	float x = abs(UV.x - .5) * 2.;
	float gold = step(.84, x) * step(x, .92) + step(.03, UV.y) * step(UV.y, .05);
	float ray = .5 + .5 * sign(sin(atan(UV.x - .5, UV.y - .52) * 14.));
	vec3 c = mix(col * (.45 + .4 * ray), vec3(.75, .5, .16), clamp(gold, 0., 1.)); c = mix(c, a.rgb, a.a);
	float cut = .9 + .1 * abs(fract(UV.x * 3.) * 2. - 1.); if (UV.y > cut) discard;
	ALBEDO = c; ROUGHNESS = .85; EMISSION = c * .38;
}
