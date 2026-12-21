shader_type spatial;
render_mode unshaded;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = UV;
	float lamp = exp(-3.8*length((p-vec2(.72,.23))*vec2(1.35,.86)));
	float stain = texture(dirt,p*vec2(.85,.55)).r;
	float shade = .8+.2*smoothstep(.02,.13,fract(p.y*13.));
	float edge = smoothstep(0.,.16,min(min(p.x,1.-p.x),min(p.y,1.-p.y)));
	ALBEDO = vec3(.51,.42,.29)*(.058+lamp)*(.48+stain)*shade*(.45+.55*edge);
}
