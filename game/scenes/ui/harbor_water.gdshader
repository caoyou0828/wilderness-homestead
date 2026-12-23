shader_type canvas_item;
render_mode unshaded;
uniform float tide_time;
uniform vec2 boat=vec2(482.0,62.0);

float salt(vec2 v) {
	vec3 p=fract(v.xyx*vec3(.0931,.0873,.1137));
	p+=dot(p,p.yzx+19.73);
	return fract((p.x+p.z)*p.y);
}

void fragment(){
	vec2 p=floor(UV*vec2(640.,190.));
	float t=tide_time;
	float near_water=smoothstep(0.,149.,p.y);
	float row=floor(p.y/(1.0+near_water));
	float chop=sin(row*.82+t*1.4)+.62*sin(row*.47-t*.91)+sin(p.x*.054+p.y*.142+t)*.52;
	float offset=floor(chop*(3.+near_water*6.));
	float fleck=salt(vec2(floor((p.x+offset)/(3.+near_water*10.)),row));
	vec3 upper=mix(vec3(.61,.40,.59),vec3(.23,.33,.55),smoothstep(0.,52.,p.y));
	vec3 sea=mix(upper,vec3(.125,.61,.62),near_water);
	sea*=.95+.11*fleck+.034*chop;
	float rippled=sin(p.x*.109+offset*.07+row*.27+t)+.62*sin(row*1.03-t*1.13);
	float reflection=abs(p.x-372.+offset*2.+12.*sin(row*31.));
	float path=1.-smoothstep(10.+p.y*.08,65.+p.y*.2,reflection);
	sea=mix(sea,vec3(1.,.551,.416),path*(.63-.36*near_water));
	float gold=path*step(.90,abs(rippled)*.61+fleck*.69);
	sea=mix(sea,vec3(1.,.89,.59),gold);
	sea=mix(sea,vec3(1.,.98,.78),path*step(.97,fleck)*step(.28,chop));
	sea=mix(sea,vec3(.94,.73,.82),.54*step(1.14,rippled)*step(.73,fleck));
	float wake=length((p-boat+vec2(offset*.9,0.))/vec2(74.,7.));
	float shade=1.-smoothstep(.65,1.14,wake);
	float mast=1.-smoothstep(.35,1.,abs(p.x-boat.x-offset*.8)/43.+abs(p.y-boat.y)/58.);
	shade+=step(boat.y,p.y)*mast*step(.26,fleck);
	sea=mix(sea,vec3(.14,.097,.29),min(.91,shade*.76));
	sea=mix(sea,vec3(1.,.84,.72),step(.88,wake)*step(wake,1.10)*step(.42,fleck)*.68);
	// 湾岸的三道潮线有各自的速度，浪尖下露出湿沙。
	float shore=137.+sin(p.x*.021)*12.+cos(.039*p.x)*2.8+.55*chop+.067*(p.x-350.);
	float crest=p.y-shore+sin(t*1.2+p.x*.011)*3.8+1.4*sin(t*2.23+p.x*.053);
	vec3 sand=mix(vec3(.81,.472,.41),vec3(1.,.768,.51),smoothstep(0.,12.,p.y-shore));
	sand+=.061*salt(p)-.027;
	sea=mix(sea,vec3(.50,.87,.77),.45*smoothstep(-23.,1.,crest));
	sea=mix(sea,sand,smoothstep(-.2,2.,crest));
	float froth=1.-smoothstep(1.,3.9,abs(crest)-fleck*.9);
	float trail=1.-smoothstep(.3,1.6,abs(crest+12.+3.*sin(t*1.7+p.x*.039)));
	float line=1.-smoothstep(.6,1.4,abs(crest+25.+5.*sin(t*1.5+p.x*.063)));
	sea=mix(sea,vec3(1.,.942,.79),clamp(froth+.65*trail+.47*line*step(.35,fleck),0.,1.));
	COLOR=vec4(sea,1.);
}
