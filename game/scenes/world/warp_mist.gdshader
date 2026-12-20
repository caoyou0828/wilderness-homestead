shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float veil;
float hash2(vec2 p) {
	vec3 a=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float noise2(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+1.),f.x),f.y);
}
float smoke(vec2 p) {
	return noise2(p)*.55+noise2(p*2.25)*.28+noise2(p*5.)*.12+noise2(p*11.)*.05;
}
void fragment(){
	vec2 uv=floor(UV*144.)/144.;
	vec2 p=vec2((uv.x-.5)*2.,.80-uv.y);
	float h=p.y;
	float a=smoke(vec2(p.x*2.4,h*6.-clock*2.8));
	float b=smoke(vec2(p.x*4.1+a*2.+clock,h*8.-clock*4.5+a));
	float n=.56*a+.44*b;
	float radius=.58-.28*h+.15*sin(21.*h-clock*6.)+(.5-n)*.48;
	float side=1.-smoothstep(radius*.52,radius+.18,abs(p.x));
	float cap=1.-smoothstep(.51*veil,.82*veil+.04,h+.30*(.5-n));
	float density=side*cap*smoothstep(-.095,.048,h)*veil;
	float core=1.-smoothstep(.22,.5,length(vec2(p.x,(h-.13)*1.93)));
	float alpha=max(core*smoothstep(.48,.94,veil),density*1.65);
	vec3 col=mix(vec3(.21,.035,.44),vec3(.63,.18,.94),smoothstep(.19,.64,n));
	col=mix(col,vec3(.99,.72,1.),smoothstep(.57,.81,b));
	col+=vec3(.18,.10,.20)*smoothstep(.85,1.,veil);
	COLOR=vec4(col,clamp(alpha,0.,1.));
}
