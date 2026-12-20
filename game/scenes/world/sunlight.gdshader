shader_type canvas_item;
render_mode unshaded;

uniform float moment;
uniform bool island;
uniform float darkness;
uniform sampler2D coast_map : filter_linear, repeat_disable;
uniform float world_width;
uniform float mist_strength;
uniform float sun_strength;
uniform float warmth;
uniform float sun_side;
varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float random_value(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float haze(vec2 coord) {
	vec2 cell = floor(coord);
	vec2 s = smoothstep(vec2(0.0), vec2(1.0), fract(coord));
	return mix(mix(random_value(cell), random_value(cell + vec2(1,0)), s.x),
		mix(random_value(cell + vec2(0,1)), random_value(cell + vec2(1,1)), s.x), s.y);
}

void fragment() {
	vec2 p = floor(world_pos / 2.0) * 2.0;
	float time = moment * 0.045;
	float fog = haze(p * vec2(0.004,0.018) - vec2(time,0.0));
	fog = fog * 0.72 + haze(p * vec2(0.011,0.04) - time*1.5) * 0.28;
	float shaft = (p.x - p.y * sun_side * 0.6) * 0.011;
	float beam = haze(vec2(shaft + time, time*0.25));
	float mask = smoothstep(0.39, 0.87, beam) * (0.3 + 0.7*haze(p*0.006 + time));
	float mist = mist_strength * smoothstep(0.25,0.93,fog);
	float light = sun_strength * mask;
	vec3 gold = mix(vec3(1.0,0.99,0.79),vec3(1.0,0.74,0.37),warmth);
	vec3 tint = mix(gold,vec3(0.85,0.94,0.98),mist/max(mist+light,0.001));
	COLOR = vec4(tint, mist + light);
	if (island) {
		float sea = texture(coast_map, p/world_width).r;
		if (sea > 0.05) {
			float curl = haze(p*vec2(0.017,0.024) + vec2(time*2.7, time));
			float veil = smoothstep(0.13,0.78,sea + 0.39*(fog-0.5) + 0.18*(curl-0.5));
			vec3 cloud = mix(vec3(0.34,0.31,0.56),vec3(0.89,0.90,1.0),fog*0.8+curl*0.2);
			cloud *= mix(vec3(1.0), vec3(0.44,0.49,0.66), darkness);
			float alpha = veil + COLOR.a*(1.0-veil);
			COLOR = vec4(mix(tint,cloud,veil/max(alpha,0.001)),alpha);
		}
	}
}
