shader_type spatial;
render_mode unshaded, cull_disabled;

// One vertex palette and the same three ink values in preview, WebGL and field.
void fragment(){
	vec3 n = normalize(NORMAL);
	vec3 sun = normalize(mat3(VIEW_MATRIX) * vec3(0.52,0.76,0.44));
	float v = dot(n, sun);
	vec3 band = mix(vec3(0.69,0.64,0.76),vec3(0.91,0.86,0.89),smoothstep(-0.24,-0.205,v));
	band = mix(band,vec3(1.06,1.02,0.98),smoothstep(0.37,0.41,v));
	float rim = smoothstep(0.78,0.98,1.0-abs(dot(n,VIEW))) * max(v,0.0);
	vec3 paint = COLOR.rgb * band + vec3(0.15,0.12,0.09)*rim;
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint,vec3(0.0)),vec3(2.2));
}
