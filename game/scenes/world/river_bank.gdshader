shader_type canvas_item;

// R is the channel (including the span under a bridge), G is seawater.
// Each chunk includes two rows of neighbouring samples on every side.
uniform sampler2D channel : filter_linear, repeat_disable;
#include "res://scenes/world/plunge_pool.gdshaderinc"
uniform vec2 first_tile;
uniform bool winter;
uniform float tide = 0.0;
varying vec2 world_pixel;

void vertex() {
	world_pixel = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}

// Pair adjacent cubic B-spline weights into one bilinear lookup per quadrant.
vec2 coverage(vec2 tile) {
	vec2 coord = tile - first_tile - 0.5;
	vec2 f = fract(coord);
	vec2 s = 1.0-f;
	vec2 left = s*s*s / 6.0;
	vec2 right = f*f*f / 6.0;
	vec2 a = left + (4.0 - 6.0*f*f + 3.0*f*f*f) / 6.0;
	vec2 size = vec2(textureSize(channel,0));
	vec2 base = floor(coord)+0.5;
	vec2 lo = (base-left/a)/size;
	vec2 hi = (base+1.0+right/(1.0-a))/size;
	return mix(mix(texture(channel,hi).rg,texture(channel,vec2(lo.x,hi.y)).rg,a.x),
		mix(texture(channel,vec2(hi.x,lo.y)).rg,texture(channel,lo).rg,a.x),a.y);
}

float grain(vec2 v) {
	vec3 p=fract(v.xyx*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	vec2 p = floor(world_pixel)+0.5;
	vec2 field = coverage(p/32.0);
	float salt = smoothstep(0.08,0.88,field.g/max(0.01,field.r));
	float grit = grain(floor(p/2.0))-0.5;
	float bend = sin(dot(p,vec2(.053,.096))) + 0.5*sin(dot(p,vec2(-.15,.063)));
	// river_channel.gd follows the midpoint of the bank blend below, without grain.
	float depth = pool_depth(p-pool_center,(field.r-.48)*52.0) + bend + grit*.95;
	// 海浪只在固定岸线以外叠加薄薄一层水沫，桥面、内陆河与可走边界保持原状。
	if (depth < -2.0-15.0*salt) { discard; }
	vec3 water = mix(COLOR.rgb,vec3(.095,.56,.66),.40*salt);
	float opacity = smoothstep(-2.,-1.1,depth);
	if (depth < 15.0) {
		float wave = sin(dot(p,vec2(.12,.14)) + TIME*2.1) + sin(.19*p.y-TIME*1.8);
		float foam = depth - 4.8 - wave*(.62+salt);
		vec3 earth = mix(vec3(.49,.29,.18),vec3(.92,.73,.46),salt);
		vec3 rim = mix(vec3(.87,.66,.36),vec3(1.,.89,.64),salt);
		if (winter) {
			rim = vec3(.91,.96,1.);
			earth = mix(earth,vec3(.36,.42,.53),.65);
		}
		vec3 bank = mix(rim,earth,smoothstep(-1.6,.55,depth+grit)) + grit*.12;
		vec3 shallow = mix(vec3(.14,.53,.55),vec3(.41,.83,.76),smoothstep(1.5,6.0,depth));
		shallow = mix(shallow,vec3(.52,.84,.77),salt*.68);
		water = mix(shallow,water,smoothstep(3.0,14.0,depth+grit));
		float line = 1.0-smoothstep(.38,1.35,abs(foam));
		water = mix(water,vec3(.88,1.,.98),line*(.53+.20*wave+.22*salt));
		water = mix(bank,water,smoothstep(1.15,2.1,depth+salt*1.8));
		if (salt>0.01 && depth<1.0) {
			float crest = .5+.5*sin(TIME*1.42+bend*.51+.17*wave);
			float wash = depth + (3.0+9.0*tide)*(.25+.75*crest)+wave*.71;
			float spray = (1.0-smoothstep(.32,1.43,abs(wash)))*(.62+grit*.43);
			float wet = smoothstep(-15.0,-2.0,depth+tide*2.0);
			float film = smoothstep(-1.7,.85,wash);
			float factor = salt*(1.0-smoothstep(-1.8,.25,depth));
			vec3 shore = mix(vec3(.57,.38,.25),vec3(.47,.87,.81),film);
			shore = mix(shore,vec3(.93,1.,.95),spray);
			water = mix(water,shore,factor);
			opacity = max(opacity,factor*(wet*.24+film*.28+spray*.59));
		}
	}
	COLOR = vec4(water,opacity);
}
