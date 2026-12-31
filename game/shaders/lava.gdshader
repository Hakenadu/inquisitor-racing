shader_type spatial;
uniform sampler2D noi : filter_linear_mipmap, repeat_enable;
varying vec3 w;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; }
void fragment(){
	vec2 p = w.xz * .0035; float t = TIME * .012;
	float a = texture(noi, p + vec2(t, -t * .6)).r; float b = texture(noi, p * 2.7 + a * .35 - vec2(t * 1.5, 0.)).r; float c = texture(noi, p * 9. + b * .3 + t).r;
	float v = abs(a - .5) * 1.4 + abs(b - .5) * .9 + (c - .5) * .22;
	float hot = 1. - smoothstep(.02, .2, v); float glow = 1. - smoothstep(.0, .42, v);
	ALBEDO = mix(vec3(.03, .022, .02), vec3(.09, .06, .05), c); ROUGHNESS = .85;
	EMISSION = vec3(1., .16, .015) * glow * glow * 1.1 + vec3(1., .55, .12) * hot * hot * 3.2;
	NORMAL_MAP = vec3(.5 + (b - .5) * .8, .5 + (c - .5) * .8, 1.);
}
