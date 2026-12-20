shader_type canvas_item;

// RGBA stores meadow, prairie, forest and rock coverage. The remainder is sand.
uniform sampler2D zones : filter_linear, repeat_disable;
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform float world_size;
uniform int season;
varying vec2 world_pixel;

void vertex() {
	world_pixel = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash_cell(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise_at(vec2 p) {
	vec2 c = floor(p);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hash_cell(c),hash_cell(c+vec2(1,0)),f.x),
		mix(hash_cell(c+vec2(0,1)),hash_cell(c+vec2(1,1)),f.x),f.y);
}

vec3 surface(vec2 cell, float row) {
	return texture(sheet,(cell + vec2(0,row))/vec2(12,7)).rgb;
}

void fragment() {
	vec2 p = floor(world_pixel) + 0.5;
	vec2 t = p / 32.0;
	// Sample in world space so adjacent chunks agree even at diagonal corners.
	vec2 warp = vec2(noise_at(p/21.0),noise_at(p/19.0+71.0))-0.5;
	vec2 uv = (t + warp*0.68 + (hash_cell(floor(p/2.0))-0.5)*0.14)/world_size;
	vec2 d = vec2(0.94/world_size,0.0);
	vec4 w = texture(zones,uv)*4.0;
	w += 2.0*(texture(zones,uv+d.xy)+texture(zones,uv-d.xy)
		+texture(zones,uv+d.yx)+texture(zones,uv-d.yx));
	w += texture(zones,uv+d.xx)+texture(zones,uv-d.xx)
		+texture(zones,uv+vec2(d.x,-d.x))+texture(zones,uv+vec2(-d.x,d.x));
	w /= 16.0;
	float sand = max(0.0,1.0-dot(w,vec4(1.0)));
	vec2 cell = fract(t) + vec2(floor(hash_cell(floor(t))*12.0),0);
	vec3 grass;
	if (season >= 2) {
		grass = surface(cell,float(season+3))*(w.r+w.g*vec3(1.06,1.03,0.87)+w.b*vec3(0.78,0.84,0.92));
	} else {
		grass = surface(cell,0.0)*w.r + surface(cell,1.0)*w.g + surface(cell,2.0)*w.b;
		if (season == 1) { grass *= vec3(0.86,1.0,0.82); }
	}
	COLOR = vec4(grass + surface(cell,3.0)*w.a + surface(cell,4.0)*sand,1.0);
}
