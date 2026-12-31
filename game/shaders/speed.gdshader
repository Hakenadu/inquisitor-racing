shader_type canvas_item;
// Radiale Bewegungsunschärfe, Tempolinien, Vignette
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float amt = 0.; uniform float flash = 0.; uniform float zap = 0.; uniform int taps = 8;
float h(float n){ return fract(sin(n * 91.7) * 43758.5); }
void fragment(){
	vec2 d = SCREEN_UV - vec2(.5, .47); float r = length(d * vec2(1.15, 1.));
	float k = amt * smoothstep(.16, .75, r) * .16; vec3 c = vec3(0.);
	for(int i = 0; i < taps; i++){
		vec2 u = SCREEN_UV - d * k * float(i) / float(taps);
		c += vec3(textureLod(scr, u - d * k * .12, 0.).r, textureLod(scr, u, 0.).g, textureLod(scr, u + d * k * .12, 0.).b);
	}
	c /= float(taps);
	float a = atan(d.y, d.x) * 38.; float id = floor(a); float t = floor(TIME * 24.);
	float ln = step(.86, h(id + t * 1.7)) * smoothstep(.5, .1, abs(fract(a) - .5)) * smoothstep(.36 + .2 * h(id + t), .8, r);
	c += vec3(1., .85, .7) * ln * amt * .55;
	c *= 1. - .42 * smoothstep(.45, .95, r);
	c = mix(c, vec3(dot(c, vec3(.33))) * vec3(.75, .55, 1.2), zap * .6);
	c = mix(c, vec3(1., .3, .06), flash * .5) * (1. - flash * flash * .6);
	COLOR = vec4(c, 1.);
}
