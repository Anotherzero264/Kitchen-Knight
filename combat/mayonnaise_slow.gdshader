shader_type canvas_item;
render_mode unshaded;
uniform vec4 splashes[12];
uniform int splash_count = 0;
uniform float strength = 1.0;
uniform vec4 tint : source_color = vec4(1.0,0.96,0.80,1.0);
varying vec2 pos;
void vertex() {
	pos = VERTEX;
}
float blob(vec2 p, float seed) {
	float angle = atan(p.y,p.x+0.00001);
	float edge = 0.72 + 0.15*sin(angle*3.0+seed) + 0.10*cos(angle*5.0-seed) + 0.045*sin(angle*8.0+seed);
	return edge-length(p);
}
void fragment() {
	float field = -10.0;
	for (int i=0;i<splash_count;i++) {
		vec4 s = splashes[i];
		vec2 p = (pos-s.xy)/max(s.z,0.001);
		float d = blob(p,s.w);
		for(int j=0;j<4;j++) {
			float a = s.w+float(j)*1.61;
			vec2 center = vec2(cos(a),sin(a))*(0.88+0.19*sin(a*2.3));
			d=max(d, (0.11+0.06*cos(a*3.1))-length(p-center));
		}
		field=max(field,d);
	}
	float alpha = smoothstep(-0.022,0.018,field);
	float rim = smoothstep(0.015,0.10,field);
	vec3 color = mix(tint.rgb*vec3(0.84,0.79,0.65),tint.rgb,rim);
	vec2 n = normalize(vec2(dFdx(field),dFdy(field))+vec2(0.00001));
	float shine = (1.0-smoothstep(0.02,0.07,abs(field-0.10)))*smoothstep(0.15,0.85,dot(n,vec2(0.4,0.92)));
	color = mix(color,vec3(1.0,0.995,0.96),shine*0.88);
	COLOR = vec4(color, alpha * strength * texture(TEXTURE,UV).a);
}
