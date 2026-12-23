shader_type canvas_item;
render_mode unshaded;

// The blue channel of the terrain mask excludes bridge decks, piers and falls.
// Sample it continuously so a diagonal bank casts one unbroken reflection.
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform float moment;
uniform float daylight;
uniform float storm;
uniform float dusk;
uniform float zoom;
#include "res://scenes/world/plunge_pool.gdshaderinc"

varying vec2 world_pixel;

void vertex() {
	world_pixel = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}

float hash2(vec2 v) {
	vec3 p = fract(v.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	float coverage = smoothstep(0.5,0.84,texture(TEXTURE,UV).b);
	vec2 pool_offset=world_pixel-pool_center;
	if (abs(pool_offset.x)<125. && abs(pool_offset.y)<90.) {
		coverage=smoothstep(2.,13.,pool_depth(pool_offset,coverage*13.0));
	}
	if (coverage <= 0.0) { discard; }
	vec2 p = floor(world_pixel);
	float t = moment;
	float band = floor(p.y*0.5);
	float chop = sin(0.068*p.x+0.43*band-2.3*t) + 0.66*sin(1.04*band+1.4*t+0.025*p.x);
	float wind = sin(0.021*p.x + 0.059*p.y - 1.3*t);
	vec2 row = vec2(0.,TEXTURE_PIXEL_SIZE.y);
	float edge = 20.0*(texture(TEXTURE,UV-row*0.5).b + texture(TEXTURE,UV-row).b
		+ texture(TEXTURE,UV-row*1.5).b);
	float mirror = (1.0-smoothstep(2.0, 60.0,edge))*(1.0-storm*0.38);
	vec2 offset = vec2(round(chop * (1.8+storm) + wind), -2.22*edge + floor(2.0*chop));
	vec2 reflected_uv = SCREEN_UV + offset*SCREEN_PIXEL_SIZE*zoom;
	mirror *= smoothstep(0.0,0.045,reflected_uv.y);
	// Skip warm/green foreground pixels where branches, reeds or the player cover water.
	vec3 surface = texture(scene, SCREEN_UV).rgb;
	float water_mask = smoothstep(0.025, 0.11, surface.b - surface.r)
		* smoothstep(-0.035, 0.035, surface.b - surface.g);
	vec3 reflected = texture(scene,clamp(reflected_uv,vec2(0.001),vec2(0.999))).rgb;
	vec3 cool = mix(vec3(0.08,0.18,0.36),vec3(0.33,0.78,0.86),daylight);
	vec3 sky = mix(cool,vec3(0.89,0.55,0.49),dusk*0.58);
	float sun_path = 0.5 + 0.5*sin(0.024*p.x + 0.003*p.y + wind*0.4);
	float tip = step(1.29, chop+wind*0.4) * step(0.49,hash2(vec2(floor(p.x*0.17),band)));
	float glint = (0.12+0.75*pow(max(sun_path, 0.0),4.0))*tip*(1.0-0.88*storm);
	vec3 highlight = mix(vec3(0.66,0.88,1.0),vec3(1.0,0.91,0.63),dusk);
	vec3 water = mix(sky, reflected, mirror*0.92);
	float opacity = 0.11+0.31*mirror+0.045*chop+0.048*wind;
	COLOR = vec4(mix(water,highlight,glint), coverage * water_mask * clamp(opacity+glint*0.45,0.0,0.66));
}
