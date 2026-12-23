shader_type canvas_item;
render_mode unshaded;

// 使用世界层末尾的拷贝，界面、字体和背包物品不参与取色。
uniform sampler2D scene: hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 balance=vec3(1.);
uniform vec3 shadows=vec3(0.);
uniform float intensity=.12;
uniform float vignette=.035;

vec3 glow(vec2 p){
	vec3 light=texture(scene,p).rgb;
	float peak=max(light.r,max(light.g,light.b));
	return light*smoothstep(.67,.98,peak)*smoothstep(.41,.82,dot(light,vec3(.31,.51,.18)));
}

void fragment(){
	vec2 uv=SCREEN_UV;
	vec3 rgb=texture(scene,uv).rgb;
	vec2 r=SCREEN_PIXEL_SIZE*vec2(2.2,1.4);
	vec3 halo=(glow(uv+r)+glow(uv-r)+glow(uv+vec2(-r.y,r.x))+glow(uv+vec2(r.y,-r.x)))*.25;
	float key=dot(rgb,vec3(.30,.59,.11));
	vec3 graded=rgb*mix(balance,vec3(1.),smoothstep(.78,1.,key));
	graded+=shadows*(1.-smoothstep(.12,.66,key))*smoothstep(0.,.18,key);
	vec2 q=uv-.5;
	graded*=1.-vignette*smoothstep(.12,.50,dot(q,q));
	COLOR=vec4(graded+(1.-graded)*halo*intensity,1.);
}
