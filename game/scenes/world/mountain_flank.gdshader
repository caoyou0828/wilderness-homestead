shader_type canvas_item;
render_mode unshaded;
uniform sampler2D slices : filter_linear, repeat_disable;
uniform vec2 extent;
uniform float level;
float hash2(vec2 p) {
	vec3 a=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float n(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+1.),f.x),f.y);
}
float fb(vec2 p) {
	return .54*n(p)+.27*n(p*2.1)+.13*n(p*4.4)+.06*n(p*9.3);
}
void fragment(){
	vec2 p=floor(UV*extent*.5)*2.-vec2(384.,0.);
	float y=(p.y+1.)/extent.y;
	vec4 cut=texture(slices,vec2(.25,y));
	vec2 base=texture(slices,vec2(.75,y)).rg;
	float edge=max(cut.x-p.x,p.x-cut.y);
	float under=max(p.x-base.y,base.x-p.x);
	float depth=max(0.,p.y-(extent.y-800.));
	float rough=fb(p*.035)-.5;
	float wave=fb(p*.009)-.5;
	float outer=under-80.+wave*118.+rough*46.;
	float taper=(214.-p.y)*1.35+abs(p.x-720.)*.43-82.+wave*70.;
	float alpha=1.-smoothstep(-12.,6.,min(max(outer,taper),max(edge+rough*10.,max(149.-p.y,depth)-12.)));
	alpha*=1.-smoothstep(360.,760.,depth+wave*125.);
	if(alpha<.001){discard;}
	float rim=max(max(edge,147.-p.y),p.y-(extent.y-800.))+rough*17.+wave*12.;
	vec2 q=p+vec2(rough*8.+wave*32.,rough*6.+wave*19.);
	// 倾斜岩层、贯穿裂缝和斜向冲刷沟。阴面逐步隐入山谷。
	float fault=q.x+q.y*.35+sin(q.y*.019+q.x*.008)*14.;
	float seam=q.y-q.x*.32+sin(q.x*.025)*6.+sin(q.x*.008+p.y*.011)*24.;
	float grains=n(p*vec2(.14,.32));
	float fold=fb(vec2(fault/72.,seam/185.));
	float ledge=fract(seam/53.+fold*1.32+wave*.78);
	float strata=clamp((fold-.38)*2.+rough*.36+ledge*.17+grains*.09,0.,1.);
	strata=floor(strata*8.)*.125;
	vec3 wall=mix(vec3(.19,.23,.31),vec3(.64,.64,.65),strata);
	float high=clamp(level-2.,0.,1.);
	float mid=1.-abs(level-2.);
	wall*=mix(vec3(1.04,1.,.94),vec3(.89,.96,1.1),high);
	wall+=mid*vec3(.054,-.014,.065);
	float crack=fract(fault/188.+fold*.44+rough*.12+wave*.72);
	wall*=1.-.22*step(.93,ledge)*smoothstep(.25,.56,fold)-.29*step(.969,crack)*smoothstep(.41,.64,fold);
	wall+=vec3(.084,.077,.064)*step(.89,ledge)*step(ledge,.93)*step(.39,fold);
	float ao=1.-smoothstep(0.,34.,abs(rim-9.));
	wall*=1.-.23*ao;
	float haze=smoothstep(60.,430.,rim+wave*100.);
	wall=mix(wall,vec3(.55,.66,.79),haze*.8);
	vec3 grass=mix(vec3(.45,.59,.34),vec3(.345,.52,.465),clamp(level-1.,0.,1.));
	grass=mix(grass,vec3(.54,.66,.65),max(level-2.,0.));
	grass+=floor((rough*.19+wave*.17+grains*.05)*22.)/22.;
	// 山腰沿岩缝生长的紫色花带，山顶积雪停在岩架与路肩上。
	float patch=wave+rough*.57+grains*.06;
	float bloom=smoothstep(.13,.27,patch)*mid;
	grass=mix(grass,vec3(.48,.388,.57)+.13*step(.64,grains),bloom*.76);
	float snow=smoothstep(-.12,-.04,patch+smoothstep(-80.,-6.,rim)*.19)*high;
	vec3 ice=mix(vec3(.64,.76,.84),vec3(.91,.96,.97),step(-.02,patch+.13*grains));
	grass=mix(grass,ice,snow*.92);
	float moss=rim+rough*50.+wave*60.;
	float shelf=smoothstep(.15,.32,wave+rough*.53)*smoothstep(.52,.9,ledge);
	wall=mix(wall,grass*.65,max(shelf,1.-smoothstep(9.,24.,moss)));
	wall=mix(wall,ice*.94,high*step(.74,ledge)*step(ledge,.92)*smoothstep(.38,.73,fold));
	wall=mix(wall,ice*.93,snow*(1.-smoothstep(1.,7.,rim)));
	vec3 terrain=mix(grass,wall,smoothstep(-3.,2.,rim));
	// 道路宽度随弯道的横向切线补偿，避免斜坡突然变细。
	float dist=abs(p.x-cut.z)/sqrt(1.+cut.w*cut.w*.65);
	float verge=dist-49.+rough*25.+wave*34.;
	vec3 earth=mix(vec3(.82,.655,.43),vec3(.72,.60,.49),min(1.,level-1.));
	earth=mix(earth,vec3(.64,.644,.676),high);
	earth+=floor((rough*.12+wave*.11+grains*.052)*26.)/26.;
	earth+=.04*(1.-smoothstep(4.,14.,abs(dist-24.)));
	terrain=mix(terrain,earth,(1.-smoothstep(-8.,13.,verge))*(1.-smoothstep(-15.,-4.,rim)));
	COLOR*=vec4(terrain,alpha);
}
