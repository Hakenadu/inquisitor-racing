shader_type spatial;
render_mode unshaded;
varying float id; 
void vertex(){
	id = float(INSTANCE_ID); float sp = 30. + fract(id * .37) * 60.; float len = 2600.;
	float o = mod(TIME * sp + id * 317., len) - len * .5; VERTEX.z -= o;
}
void fragment(){ float bk = step(.5, UV2.x); ALBEDO = mix(vec3(.02), mix(vec3(1., .5, .15), vec3(.3, .7, 1.), step(.5, fract(id * .5))) * 5., bk); }
