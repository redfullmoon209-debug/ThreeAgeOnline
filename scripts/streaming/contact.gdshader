shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
void fragment(){
	float mask=1.-smoothstep(.14,.5,length(UV-.5));
	ALBEDO=vec3(.035,.09,.115);
	ALPHA=.39*mask;
}
