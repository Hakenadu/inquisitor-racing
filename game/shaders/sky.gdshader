shader_type sky;
uniform sampler2D noi : filter_linear_mipmap, repeat_enable;
uniform vec3 pdir = vec3(-.35, .3, -.9);
uniform float bolt = 0.;
float n3(vec3 p){ return (texture(noi, p.xy * .31 + p.z * .17).r + texture(noi, p.yz * .33 + p.x * .11).r + texture(noi, p.zx * .29).r) / 3.; }
float h31(vec3 p){ p = fract(p * .3183 + .1); p *= 17.; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky(){
	vec3 d = EYEDIR; float up = max(d.y, 0.);
	vec3 c = mix(vec3(.30, .075, .03), vec3(.018, .010, .035), smoothstep(-.05, .5, d.y));
	c += vec3(.7, .2, .05) * exp(-abs(d.y + .02) * 11.) * .55;
	float a = n3(d * .9), b = n3(d * 2.3 + a), e = n3(d * 5.1 + b * .6);
	float neb = smoothstep(.47, .72, a * .5 + b * .32 + e * .22);
	c += neb * mix(vec3(.75, .10, .05), vec3(1., .42, .12), smoothstep(.5, .7, e)) * .55 * smoothstep(-.05, .35, d.y);
	c += smoothstep(.55, .75, n3(d * 1.4 + 3.)) * vec3(.10, .05, .3) * .5;
	vec3 cel = floor(d * 170.); float s = h31(cel); vec3 fp = fract(d * 170.) - .5;
	float st = step(.9965, s) * smoothstep(.38, .0, length(fp)) * smoothstep(.03, .25, d.y);
	vec3 pd = normalize(pdir); float cs = dot(d, pd); float ang = acos(clamp(cs, -1., 1.)); float R = .36;
	float disc = smoothstep(R, R - .003, ang);
	c += st * 2.2 * (1. - disc) * (1. - neb);
	if (ang < R + .25){
		vec3 rt = normalize(cross(pd, vec3(.25, 1., 0.))), u2 = cross(rt, pd);
		vec2 q = vec2(dot(d, rt), dot(d, u2)) / sin(R); float z = sqrt(max(0., 1. - dot(q, q)));
		vec3 n = vec3(q, z); vec3 ld = normalize(vec3(.75, .55, .12)); float l = max(0., dot(n, ld));
		float band = n3(vec3(q.y * 1.7 + n3(n * .7) * .5, q.x * .22, .4)); float cr = smoothstep(.52, .66, n3(n * 1.3));
		vec3 pc = mix(vec3(.16, .055, .035), vec3(.62, .27, .11), band) * l * 1.5;
		pc += cr * vec3(1., .35, .06) * (1. - l) * .4 * z;
		float rim = pow(1. - z, 3.);
		pc += rim * vec3(1., .5, .18) * (l * 2.4 + .05);
		c = mix(c, pc, disc);
		float hl = exp(-(ang - R) * 26.) * step(R, ang) * smoothstep(-.4, 1., dot(normalize(q), normalize(ld.xy)));
		c += hl * vec3(1., .45, .15) * .9;
	}
	c += bolt * vec3(.55, .4, 1.) * (.3 + neb);
	COLOR = c;
}
