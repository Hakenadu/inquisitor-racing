shader_type spatial;
uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment(){
	vec2 uv = vec2(UV.y / 6., UV.x / 6.);
	ALBEDO = texture(alb, uv).rgb * 1.1; NORMAL_MAP = texture(nrm, uv).rgb;
	ROUGHNESS = .42; METALLIC = .7;
	float glow = UV2.x;
	float p = .55 + 2.5 * pow(fract(UV.y / 90. - TIME * 1.2), 10.);
	EMISSION = COLOR.rgb * glow * p * 3.2;
	if (glow > .5) ALBEDO = vec3(.02);
}
