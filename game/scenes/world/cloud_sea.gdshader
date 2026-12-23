shader_type canvas_item;
render_mode unshaded;
uniform float altitude = 1.0;
uniform bool vista = false;
uniform vec4 hue : source_color = vec4(0.94,0.98,1.,1.);
uniform vec4 lantern_a = vec4(0.0);
uniform vec4 lantern_b = vec4(0.0);
float hash2(vec2 p){
	vec3 a=fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float swell(vec2 p){
	vec2 q=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash2(q),hash2(q+vec2(1,0)),f.x),mix(hash2(q+vec2(0,1)),hash2(q+1.),f.x),f.y);
}
float cloud(vec2 p){
	return swell(p)*0.57+swell(p*2.2)*0.26+swell(p*4.7)*0.12+swell(p*9.2)*0.05;
}
void fragment(){
	vec2 uv=floor(SCREEN_UV*vec2(640.,360.))/vec2(640.,360.);
	vec2 p=uv*vec2(5.5,9.);
	float t=TIME*.12;
	float a=cloud(p+vec2(t,sin(t)*.38));
	float b=cloud(p*1.55+vec2(-t*.82,a*1.3));
	float rim=smoothstep(.15,.59,length((uv-.5)*vec2(1.17,1.0)));
	float mask=(.12+.22*altitude)*(.16+rim);
	float density=smoothstep(.28,.69,a*.62+b*.38);
	if(vista){
		mask=smoothstep(.43,.8,uv.y+.3*(a-.5)+.12*(altitude-1.));
		density=.8+density*.2;
	}
	vec3 shade=mix(vec3(.52,.66,.85),hue.rgb,smoothstep(.26,.66,b*.3+a*.7));
	if(!vista){
		if(lantern_a.w > 0.001){
			float da = length((uv - lantern_a.xy) * vec2(1.778, 1.0));
			float ca = 1.0 - smoothstep(lantern_a.z * 0.30, lantern_a.z, da);
			mask *= mix(1.0, 0.08, ca * lantern_a.w);
			float rim_a = (1.0 - smoothstep(lantern_a.z * 0.55, lantern_a.z * 1.12, da)) * ca;
			shade = mix(shade, vec3(1.0, 0.90, 0.68), rim_a * 0.35 * lantern_a.w);
		}
		if(lantern_b.w > 0.001){
			float db = length((uv - lantern_b.xy) * vec2(1.778, 1.0));
			float cb = 1.0 - smoothstep(lantern_b.z * 0.30, lantern_b.z, db);
			mask *= mix(1.0, 0.08, cb * lantern_b.w);
			float rim_b = (1.0 - smoothstep(lantern_b.z * 0.55, lantern_b.z * 1.12, db)) * cb;
			shade = mix(shade, vec3(1.0, 0.90, 0.68), rim_b * 0.35 * lantern_b.w);
		}
	}
	COLOR*=vec4(shade,clamp(mask*density,0.,.95));
}
