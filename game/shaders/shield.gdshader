shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled;
uniform vec3 col = vec3(.25, .7, 1.);
void fragment(){
	float f = pow(1. - abs(dot(NORMAL, VIEW)), 2.2);
	vec2 g = UV * vec2(24., 14.); g.x += mod(floor(g.y), 2.) * .5; vec2 q = abs(fract(g) - .5);
	float hx = smoothstep(.4, .5, max(q.x, q.y));
	ALBEDO = col * (f * 1.3 + hx * (.12 + .1 * sin(TIME * 5. + UV.y * 20.))); ALPHA = .8;
}
