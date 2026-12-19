shader_type spatial;
render_mode cull_disabled;
void fragment(){
	vec2 p=UV;
	float r=length(p);
	float across=min(abs(p.x),abs(p.y));
	float ring=min(abs(r-44.),min(abs(r-85.),abs(r-120.)));
	float lane=min(across,ring);
	float road=min(lane,max(r-20.,0.));
	vec2 tile=p/vec2(1.56,1.);
	vec2 px=max(fwidth(tile),vec2(.0001));
	tile.x+=.5*mod(floor(tile.y),2.);
	vec2 edge=smoothstep(vec2(.474)-px,vec2(.495)+px,abs(fract(tile)-.5));
	float joint=max(edge.x,edge.y)*(1.-smoothstep(.02,.1,max(px.x,px.y)));
	float tone=fract(dot(floor(tile),vec2(.317,.537)));
	vec3 stone=mix(vec3(.54,.51,.42),vec3(.90,.78,.61),tone*.46);
	stone*=1.-.22*joint;
	float verge=smoothstep(4.1,4.21,road);
	stone=mix(stone,vec3(.29,.33,.31),verge);
	stone=mix(stone,vec3(.96,.77,.42),1.-smoothstep(.06,.10,abs(road-4.52)));
	float grass=.034*sin(p.x*1.73+sin(p.y*2.3))+.065*sin(p.y*.37+p.x*.29);
	vec3 color=OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	vec3 garden=vec3(.29,.49,.30)+grass;
	vec3 c=mix(garden,stone,1.-smoothstep(4.92,5.08,road));
	// Brass inlay and a twelve-petal lotus around the sacred spring.
	float petal=abs(cos(6.*atan(p.y,p.x+.00001)));
	float outline=abs(r-(10.7+4.8*petal));
	float trim=min(abs(r-16.0),abs(r-23.7));
	vec3 brass=vec3(.90,.64,.23);
	vec3 jade=vec3(.09,.32,.31);
	c=mix(c,jade,1.-smoothstep(.21,.26,trim));
	c=mix(c,brass,1.-smoothstep(.068,.105,trim));
	c=mix(c,jade,.70*(1.-smoothstep(.07,.14,outline)));
	c=mix(c,jade,.35*(1.-smoothstep(.67,.80,abs(r-19.98))));
	c*=.78+.22*smoothstep(8.4,11.,r);
	c=mix(c,color,smoothstep(143.,151.,r));
	ALBEDO=c;
	ROUGHNESS=.91;
}
