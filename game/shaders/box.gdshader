shader_type spatial;
render_mode blend_add, cull_disabled, shadows_disabled, unshaded;
void fragment(){
	vec2 q = abs(UV * vec2(3., 2.) - floor(UV * vec2(3., 2.)) - .5) * 2.;
	float e = smoothstep(.84, .95, max(q.x, q.y)); float f = pow(1. - abs(dot(NORMAL, VIEW)), 2.);
	float d = 1. - smoothstep(.0, .1, abs(length(q) - .55 - .08 * sin(TIME * 4.)));
	vec3 c = mix(vec3(1., .55, .1), vec3(1., .15, .05), .5 + .5 * sin(TIME * 2. + UV.y * 9.));
	ALBEDO = c * (e * 2.6 + f * .8 + d * 1.6 + .12); ALPHA = 1.;
}
