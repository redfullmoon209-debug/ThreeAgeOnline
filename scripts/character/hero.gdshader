shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 seams; // shoulder, shirt hem, sleeve, shorts
uniform vec4 lengths; // ankle, wrist, age, neck
uniform vec3 layers;
uniform vec3 trim;
uniform vec3 glove;
uniform bool plain;

// Coordinates are from the weighted bind mesh so the cut follows each limb.
vec3 garment(vec3 skin, vec2 xy, vec2 za) {
	float y=xy.y;
	float x=abs(xy.x);
	float z=za.x;
	float arm=za.y-1.;
	float shoulder=seams.x;
	vec3 ink=vec3(.105,.172,.241);
	vec3 gold=vec3(.995,.734,.297);
	vec3 ivory=vec3(.97,.943,.86);
	vec3 edge=plain ? vec3(.265,.407,.462) : trim;
	vec3 linen=plain ? vec3(.72,.803,.825) : ivory;
	vec3 pants=mix(ink,edge,.19);
	if (y>lengths.w-.015) return skin;
	if (arm>.47) {
		if (layers.y>2.5) {
			float band=y-lengths.y+.09;
			if (band>.0 && band<.024) return band>.018 ? gold : edge;
		} else if (layers.y>.5 && y<lengths.y) return glove;
		float s=y-seams.z;
		if(s<0.) return skin;
		if(s<.014) return ink;
		if(s<.021 && !plain) return gold;
		return edge;
	}
	if (y<seams.y) {
		if(y<lengths.x+.035) return ink;
		if(y<lengths.x+.092 && lengths.z<1.5) return ivory;
		if(y<lengths.x+.108 && lengths.z<1.5) return edge;
		if(lengths.z<1.5 && layers.x<.5){
			if(y<seams.w) return skin;
			if(y<seams.w+.021) return edge;
			if(y<seams.w+.027 && !plain) return gold;
		}
		return pants;
	}
	if(y<seams.y+.026) return edge;
	if(y<seams.y+.033 && !plain) return gold;
	float neck=y-shoulder-.016-1.2*max(x-.028,0.);
	if(neck>.0) return skin;
	if(neck>-.022 && x<.086) return edge;
	if(layers.x>.5) return trim;
	if(x>.116+.19*(shoulder-y)) return edge;
	if (!plain && z>.065) {
		// Small embroidered leaf and stem on the chest.
		vec2 p=vec2(xy.x-.065,y-shoulder+.094);
		if(length(vec2(p.x*.95+p.y*.53,p.y*.53))<.018) return edge;
		if(length(vec2(p.x*1.3-p.y*.65,p.y*.54+.005))<.013) return edge;
		if(abs(p.x)<.003 && abs(p.y+.021)<.029) return gold;
	}
	return linen;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float lambert = dot(n,normalize(vec3(-.45,.72,.59)));
	float sky = clamp(.5+.5*n.y,0.,1.);
	vec3 fill = mix(vec3(.68,.64,.73),vec3(.92,.955,1.01),sky);
	vec3 key = mix(fill,vec3(1.10,1.045,.98),smoothstep(-.14,.82,lambert));
	float glint = pow(1.0-clamp(abs(dot(n,VIEW)),0.,1.),3.) * smoothstep(-.4,.8,n.y);
	vec3 pigment=UV2.y>.5 ? garment(COLOR.rgb,UV,UV2) : COLOR.rgb;
	// Soften the folds of the adult tunic while keeping the original silhouette.
	if (UV2.y>.5 && UV2.y<1.47 && lengths.z>1.5 && UV.y>seams.y && UV.y<seams.x) {
		key=mix(key,vec3(.98,.97,.96),.58);
		glint*=.15;
	}
	vec3 paint = pigment * key + vec3(.13,.14,.14)*glint;
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint,vec3(0.0)),vec3(2.2));
}
