shader_type spatial;
render_mode cull_disabled;
uniform vec2 city_axes = vec2(44.0,24.0);
uniform vec2 gate = vec2(-72.0,-37.0);
void fragment(){
	vec2 p = UV;
	float radius = length(p/city_axes);
	float lane = length(p - gate*clamp(dot(p,gate)/dot(gate,gate),0.0,1.0));
	float paved = 1.0-smoothstep(0.98,1.03,min(radius,lane/2.1));
	// Staggered flagstones. Fade the grout as its width approaches one pixel.
	vec2 tile = p/vec2(2.0,1.25);
	vec2 px = max(fwidth(tile),vec2(0.0001));
	tile.x += 0.5*mod(floor(tile.y),2.0);
	vec2 d = abs(fract(tile)-0.5);
	vec2 edge = smoothstep(vec2(0.481)-px,vec2(0.497)+px,d);
	float joint = max(edge.x,edge.y)*(1.0-smoothstep(.03,.12,max(px.x,px.y)));
	float tone = fract(dot(floor(tile),vec2(.317,.537)));
	vec3 color = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	ALBEDO = color*mix(1.0,.669+.046*tone-.085*joint,paved);
	ROUGHNESS=0.93;
}
