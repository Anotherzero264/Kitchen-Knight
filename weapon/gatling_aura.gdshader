shader_type canvas_item;
render_mode unshaded;

uniform sampler2D bottle0 : filter_linear, repeat_disable;
uniform sampler2D bottle1 : filter_linear, repeat_disable;
uniform sampler2D bottle2 : filter_linear, repeat_disable;
uniform vec4 rect0;
uniform vec4 rect1;
uniform vec4 rect2;
uniform vec4 tint : source_color;
uniform float width_px;
uniform float adhesion;
uniform float flow;
uniform float clock;
uniform vec2 lag0;
uniform vec2 lag1;
uniform vec2 lag2;
uniform vec4 hands;
varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

// Each padded distance map stores distance from the actual bottle silhouette.
float distance_to_bottle(sampler2D field, vec4 box, vec2 p) {
	vec2 size = vec2(textureSize(field, 0));
	vec2 scale = box.zw / (size - 128.0);
	vec2 uv = ((p - box.xy) / scale + 64.0) / size;
	vec2 outside = max(abs(uv - 0.5) - 0.5, vec2(0.0));
	return texture(field, uv).r * 63.75 * scale.x + length(outside * box.zw);
}

float join(float a, float b, float k) {
	float h = max(k - abs(a-b), 0.0);
	return min(a,b) - h*h / (4.0*k);
}

float film(sampler2D field, vec4 box, vec2 p, vec2 lag) {
	float now = distance_to_bottle(field, box, p);
	float mid = distance_to_bottle(field, box, p - lag * 0.48);
	float tail = distance_to_bottle(field, box, p - lag);
	float pull = length(lag);
	return join(now, join(mid + pull * 0.13, tail + pull * 0.31, 0.01 + pull * 0.65), 0.01 + pull * 0.55);
}

void fragment() {
	float wave = sin(pos.y*0.084 + clock*2.8 + sin(pos.x*0.075 - clock));
	float ripple = sin(pos.x*0.116 - clock*2.1 + cos(pos.y*0.12 + clock*1.4));
	float a = film(bottle0, rect0, pos, lag0);
	float b = film(bottle1, rect1, pos, lag1);
	float c = film(bottle2, rect2, pos, lag2);
	// Sort distances so the membrane stays continuous as bottles swap depth.
	float first = min(a,min(b,c));
	float last = max(a,max(b,c));
	float middle = a+b+c-first-last;
	float k = 0.01 + adhesion * (24.0 + flow * 1.6 * wave);
	float d = join(join(first,middle,k),last,k);
	vec2 palm = pos - hands.xy;
	palm.x = abs(palm.x) - hands.z;
	d = min(d, length(palm) - hands.w);
	float edge = max(width_px * 0.45, width_px + flow * (0.62*wave + 0.38*ripple)) - d;
	float mask = smoothstep(-0.9,0.9,edge);
	vec2 normal = normalize(-vec2(dFdx(edge),dFdy(edge)) + vec2(0.00001));
	float lit = smoothstep(0.25,0.99,dot(normal,vec2(-0.6,-0.8)));
	float gleam = 1.0-smoothstep(0.15,1.6,abs(edge-1.5));
	float shimmer = smoothstep(-0.65,0.85,wave*0.55+ripple*0.65);
	vec3 col = mix(tint.rgb,vec3(0.83,0.65,1.0),0.12+0.22*shimmer);
	col = mix(col,vec3(1.0,0.91,1.0),gleam*(0.18+0.72*lit)*shimmer);
	float glow = 0.20*(1.0-smoothstep(0.0,7.0,-edge));
	COLOR = vec4(col,tint.a*max(glow,mask*(0.76+0.13*shimmer)));
}
