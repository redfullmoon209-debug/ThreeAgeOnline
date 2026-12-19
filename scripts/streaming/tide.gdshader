shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec2 water_pos;
void vertex(){
	water_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	VERTEX.y+=sin(water_pos.x*1.8+water_pos.y*.4+TIME*1.3)*.042;
}
void fragment(){
	vec2 p=water_pos;
	float foam=sin(TIME*1.5+p.x*2.4+1.2*sin(p.y*1.6))*.26+.13*sin(p.y*5.3+TIME);
	float shore=27.+3.*sin(p.y*.08)+1.8*sin(p.y*.19);
	float d=p.x-shore+foam;
	float waves=sin(p.x*4.8+p.y*.71+TIME*2.+sin(p.y*2.1))+cos(p.y*4.2-p.x*1.91+TIME);
	vec3 c=mix(vec3(.19,.84,.79),vec3(.045,.35,.60),smoothstep(.5,33.,d));
	c+=.19*smoothstep(1.63,1.88,waves);
	c=mix(c,vec3(.88,1.,.96),1.-smoothstep(.4,1.22,d+foam));
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
}
