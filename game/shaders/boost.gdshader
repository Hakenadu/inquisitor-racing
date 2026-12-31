shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never;
void fragment(){
	float x = abs(UV.x * 2. - 1.);
	float c = fract(UV.y * 3. + x * .6 - TIME * -2.5);
	float s = smoothstep(.0, .12, c) * smoothstep(.62, .4, c);
	vec3 col = mix(vec3(1., .25, .02), vec3(1., .9, .35), s);
	ALBEDO = col * (s * 1.5 + .15 + smoothstep(.9, .97, x) * 2.);
	ALPHA = .9 * smoothstep(1., .985, x);
}
