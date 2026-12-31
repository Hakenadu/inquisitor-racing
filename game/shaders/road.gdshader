shader_type spatial;
// Fahrbahn: Stahlplatten, Nässe, laufende Leuchtlinien. UV.x = -1..1 quer, UV.y = Meter. COLOR.rgb = Zonenfarbe, COLOR.a = Typ
uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noi : filter_linear_mipmap, repeat_enable;
varying flat float kind;
void vertex(){ kind = UV2.y; }
float line(float d, float w){ float a = fwidth(d) + .0001; return 1. - smoothstep(w - a, w + a, abs(d)); }
void fragment(){
	float m = UV2.x * UV.x; // Meter quer
	vec2 uv = vec2(m, UV.y) / 9.;
	vec3 a = texture(alb, uv).rgb;
	float wet = smoothstep(.42, .62, texture(noi, vec2(m, UV.y) * .013).r);
	vec3 z = COLOR.rgb;
	vec3 e = vec3(0.);
	float mag = step(.5, kind) * step(kind, 1.5);
	float lip = step(1.5, kind) * step(kind, 2.5);
	float st = step(2.5, kind);
	float edge = UV2.x - abs(m);
	e += z * line(edge - .55, .13) * 3.5;
	// Mittelstreifen
	e += z * line(abs(m) - UV2.x * .33, .05) * step(.5, fract(UV.y / 8.)) * .7;
	// Richtungspfeile
	float ch = fract((UV.y + abs(m) * .9) / 24. - TIME * .9);
	e += z * smoothstep(.94, .96, ch) * smoothstep(UV2.x * .33, UV2.x * .30, abs(m)) * .55;
	// Magnetgitter
	vec2 g = abs(fract(vec2(m, UV.y) / 2.) - .5);
	float gr = smoothstep(.46, .5, max(g.x, g.y));
	float pulse = pow(fract(UV.y / 60. - TIME * 1.6), 6.);
	e += mag * z * gr * (.25 + pulse * 4.);
	// Absprung
	float c2 = step(.5, fract((UV.y + abs(m) * .8) / 4. - TIME * 3.));
	e += lip * c2 * mix(z, vec3(1., .85, .3), .5) * 2.2;
	// Startfeld
	float ck = mod(floor(m / 1.25) + floor(UV.y / 1.25), 2.);
	a = mix(a, vec3(ck * .85 + .02), st);
	ALBEDO = a * (1. - .45 * wet) * .8;
	NORMAL_MAP = mix(texture(nrm, uv).rgb, vec3(.5, .5, 1.), wet * .8);
	NORMAL_MAP_DEPTH = .8;
	ROUGHNESS = mix(.62, .08, wet);
	METALLIC = .55 * (1. - st);
	SPECULAR = .6;
	EMISSION = e;
}
