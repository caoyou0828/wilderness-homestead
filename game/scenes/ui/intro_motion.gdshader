shader_type canvas_item;
// 27 幕序章微电影 2.5D 实时场景 + 角色局部骨骼 + 多帧平滑过渡着色器
// 兼容 Forward+ 与 WebGL 2 (gl_compatibility)
//
// motion_mode:
//   0 = 微风 / 雨夜呼吸    1 = 海面/溪流水波折射    2 = 帆船海浪摇晃 + 水波
//   3 = 紫汐漩涡螺旋扭曲    4 = 深海沉眠浮波流光      5 = 沙漠热浪蒸腾
//   6 = 篝火/灯塔暖光脉动   7 = 战斗气浪与能量冲击    8 = 晨光碎梦涟漪扩散
//
// hero_style:
//   0 = 无人物微动   1 = 站立呼吸/轻晃/衣发微风   2 = 战斗蓄力前倾/围巾疾飘
//   3 = 骑乘/浮木/潜泳起伏   4 = 沙滩初醒喘息起伏
//
// sec_style:
//   0 = 无次要主体   1 = 顶部悬挂风铃/灯笼摆动   2 = 巨兽/骨龙/恶魔君主展翼起伏

uniform int motion_mode = 0;
uniform float anim_time = 0.0;
uniform float intensity = 1.0;
uniform float water_line = 0.56;
uniform vec2 focal = vec2(0.5, 0.5);
uniform float clash_boost = 0.0;

uniform sampler2D next_tex : hint_default_black;
uniform float frame_mix = 0.0;

uniform vec4 hero_box = vec4(0.5, 0.9, 0.1, 0.35);
uniform int hero_style = 0;
uniform float hero_amp = 1.0;

uniform vec4 sec_box = vec4(0.7, 0.5, 0.15, 0.25);
uniform int sec_style = 0;

vec2 clamp_uv(vec2 uv) {
	return clamp(uv, vec2(0.003), vec2(0.997));
}

vec2 apply_char_rig(vec2 uv, float t, float amp) {
	if (hero_style > 0 && amp > 0.001) {
		vec2 h = vec2((uv.x - hero_box.x) / max(0.02, hero_box.z), (hero_box.y - uv.y) / max(0.02, hero_box.w));
		float in_y = smoothstep(-0.05, 0.16, h.y) * smoothstep(1.18, 0.90, h.y);
		float in_x = smoothstep(1.24, 0.66, abs(h.x));
		float mask = in_x * in_y;
		if (mask > 0.001) {
			float upper = smoothstep(0.10, 0.85, h.y);
			if (hero_style == 1) {
				// 站立呼吸、肩部微抬、发丝与衣摆随风轻拂
				float breath = sin(t * 2.2) * 0.0042 * amp;
				float sway = sin(t * 1.35) * 0.0044 * amp;
				float coat = sin(t * 5.0 + uv.y * 26.0) * 0.0024 * amp * smoothstep(0.14, 0.45, h.y) * smoothstep(0.72, 0.35, h.y);
				float hair = sin(t * 6.2 + uv.x * 34.0) * 0.0020 * amp * smoothstep(0.72, 0.96, h.y);
				uv.y += breath * upper * mask;
				uv.x -= (sway * upper + coat + hair) * mask;
			} else if (hero_style == 2) {
				// 战斗姿态：蓄力前压回弹 + 围巾/披风高速迎风翻飞
				float lunge = sin(t * 4.4) * 0.0068 * amp;
				float bob = abs(sin(t * 4.4)) * 0.0034 * amp;
				float scarf_zone = smoothstep(-0.10, -0.72, h.x) * smoothstep(0.45, 0.92, h.y);
				float scarf = sin(t * 10.8 - uv.x * 32.0) * 0.0072 * amp * scarf_zone;
				uv.x -= lunge * upper * mask;
				uv.y += (bob * upper + scarf) * mask;
			} else if (hero_style == 3) {
				// 骑乘战马/骨龙/浮木漂流：整体节奏起伏 + 披风飘荡
				float bounce = sin(t * 3.6) * 0.0072 * amp;
				float tilt = cos(t * 3.6) * 0.0038 * amp * upper;
				float cape = sin(t * 8.4 - uv.x * 24.0) * 0.0048 * amp * smoothstep(-0.05, -0.65, h.x);
				uv.y += (bounce + cape) * mask;
				uv.x -= tilt * mask;
			} else if (hero_style == 4) {
				// 沙滩初醒：胸背微喘起伏 + 抬头微动
				float heave = sin(t * 2.6) * 0.0052 * amp * upper;
				float nudge = sin(t * 1.4) * 0.0028 * amp * smoothstep(0.45, 0.95, h.y);
				uv.y += heave * mask;
				uv.x -= nudge * mask;
			}
		}
	}

	if (sec_style > 0 && amp > 0.001) {
		vec2 b = vec2((uv.x - sec_box.x) / max(0.02, sec_box.z), (sec_box.y - uv.y) / max(0.02, sec_box.w));
		if (sec_style == 1) {
			// 顶部锚定的风铃 / 幽灯轻摇
			float dy = (uv.y - sec_box.y) / max(0.02, sec_box.w);
			float m = smoothstep(1.2, 0.7, abs(b.x)) * smoothstep(0.0, 0.25, dy) * smoothstep(1.2, 0.85, dy);
			uv.x -= sin(t * 2.7 + uv.x * 16.0) * 0.0068 * amp * dy * m;
		} else if (sec_style == 2) {
			// 巨兽 / 恶魔君主 / 骨龙展翼呼吸起伏
			float in_y = smoothstep(-0.04, 0.14, b.y) * smoothstep(1.16, 0.90, b.y);
			float in_x = smoothstep(1.18, 0.70, abs(b.x));
			float m = in_x * in_y;
			if (m > 0.001) {
				float wing = smoothstep(0.42, 0.92, b.y) * smoothstep(0.16, 0.66, abs(b.x));
				float flap = sin(t * 3.2) * 0.0125 * amp * wing;
				float heave = sin(t * 3.2 + 0.5) * 0.0046 * amp * smoothstep(0.15, 0.8, b.y);
				uv.y += (heave + flap) * m;
				uv.x -= sign(b.x) * flap * 0.45 * m;
			}
		}
	}
	return uv;
}

void fragment() {
	vec2 uv = UV;
	float t = anim_time;
	vec3 tint_add = vec3(0.0);
	float mul_bright = 1.0;

	uv = apply_char_rig(uv, t, hero_amp * intensity);

	if (motion_mode == 0) {
		float sway = sin(uv.y * 14.0 + t * 1.8 + uv.x * 5.0) * 0.0011 * intensity;
		uv.x += sway * smoothstep(0.85, 0.15, uv.y);
	} else if (motion_mode == 1) {
		float wmask = smoothstep(water_line - 0.06, water_line + 0.08, uv.y);
		if (hero_style > 0) {
			vec2 hp = vec2((uv.x - hero_box.x) / max(0.02, hero_box.z * 1.08), (hero_box.y - uv.y) / max(0.02, hero_box.w * 1.08));
			float prot = smoothstep(1.05, 0.72, abs(hp.x)) * smoothstep(-0.02, 0.14, hp.y) * smoothstep(1.06, 0.84, hp.y);
			wmask *= (1.0 - prot);
		}
		float wave_x = sin(uv.y * 54.0 - t * 3.4 + uv.x * 8.0) * 0.0030 * wmask * intensity;
		float wave_y = cos(uv.x * 28.0 + t * 2.2) * 0.0013 * wmask * intensity;
		float breeze = sin(uv.y * 12.0 + t * 1.9) * 0.0010 * (1.0 - wmask) * intensity;
		uv += vec2(wave_x + breeze, wave_y);
		float glint = pow(max(0.0, sin(uv.x * 42.0 + t * 2.8) * cos(uv.y * 36.0 - t * 2.1)), 5.0);
		tint_add += vec3(0.10, 0.12, 0.10) * glint * wmask * intensity;
	} else if (motion_mode == 2) {
		float roll = sin(t * 1.15) * 0.0095 * intensity;
		float heave = sin(t * 1.65 + 0.8) * 0.0052 * intensity;
		vec2 d = uv - vec2(0.5, 0.55);
		float cs = cos(roll);
		float sn = sin(roll);
		uv = vec2(d.x * cs - d.y * sn, d.x * sn + d.y * cs) + vec2(0.5, 0.55 + heave);
		float wmask = smoothstep(water_line - 0.05, water_line + 0.07, uv.y);
		uv.x += sin(uv.y * 48.0 - t * 3.8 + uv.x * 6.0) * 0.0028 * wmask * intensity;
		float glint = pow(max(0.0, sin(uv.x * 38.0 - t * 2.6) * sin(uv.y * 44.0 - t * 3.1)), 6.0);
		tint_add += vec3(0.09, 0.11, 0.13) * glint * wmask * intensity;
	} else if (motion_mode == 3) {
		vec2 d = uv - focal;
		float dist = length(d);
		float swirl = exp(-dist * 3.8) * (sin(t * 2.4 - dist * 13.0) * 0.058 + 0.030 * sin(t * 1.5)) * intensity;
		float cs = cos(swirl);
		float sn = sin(swirl);
		uv = vec2(d.x * cs - d.y * sn, d.x * sn + d.y * cs) + focal;
		float chop = smoothstep(0.45, 0.95, uv.y) * sin(uv.y * 44.0 - t * 5.2) * 0.0024 * intensity;
		uv.x += chop;
		float core_glow = exp(-dist * 4.2) * (0.5 + 0.5 * sin(t * 4.2));
		tint_add += vec3(0.10, 0.04, 0.16) * core_glow * intensity;
	} else if (motion_mode == 4) {
		uv.x += sin(uv.y * 16.0 - t * 2.0 + sin(uv.x * 6.0)) * 0.0042 * intensity;
		uv.y += cos(uv.x * 14.0 + t * 1.6) * 0.0030 * intensity;
		float gold_rise = smoothstep(0.35, 1.0, uv.y) * (0.55 + 0.45 * sin(t * 2.3 + uv.x * 8.0));
		tint_add += vec3(0.11, 0.08, 0.02) * gold_rise * intensity;
	} else if (motion_mode == 5) {
		float haze = sin(uv.y * 46.0 + t * 5.0 + sin(uv.x * 14.0 + t)) * 0.0026 * intensity;
		float mask = smoothstep(0.92, 0.20, uv.y);
		uv.x += haze * mask;
		uv.y += cos(uv.x * 32.0 + t * 3.6) * 0.0011 * mask * intensity;
		tint_add += vec3(0.05, 0.03, 0.0) * (0.5 + 0.5 * sin(t * 2.0));
	} else if (motion_mode == 6) {
		vec2 d = uv - focal;
		float dist = length(d);
		float flick = 0.5 + 0.5 * sin(t * 6.2) * cos(t * 3.7);
		float halo = exp(-dist * 2.8) * flick * intensity;
		uv.x += sin(uv.y * 18.0 - t * 3.2) * 0.0013 * exp(-dist * 3.5);
		tint_add += vec3(0.14, 0.09, 0.02) * halo;
		mul_bright = 1.0 + 0.05 * halo;
	} else if (motion_mode == 7) {
		vec2 d = uv - focal;
		float dist = length(d);
		float wave = sin(dist * 26.0 - t * 8.5) * exp(-dist * 2.5) * (0.0028 + 0.0038 * clash_boost) * intensity;
		uv += normalize(d + vec2(0.0001)) * wave;
		uv.x += sin(uv.y * 22.0 + t * 6.0) * 0.0014 * intensity;
		float energy = exp(-dist * 3.2) * (0.4 + 0.6 * sin(t * 7.5)) * (0.5 + clash_boost);
		tint_add += vec3(0.13, 0.08, 0.06) * energy;
	} else if (motion_mode == 8) {
		vec2 d = uv - focal;
		float dist = length(d);
		float rip = sin(dist * 34.0 - t * 6.2) * exp(-dist * 1.6) * 0.0064 * intensity;
		uv += normalize(d + vec2(0.0001)) * rip;
		float bloom = (0.45 + 0.55 * sin(t * 2.8)) * smoothstep(0.95, 0.15, dist);
		tint_add += vec3(0.14, 0.12, 0.07) * bloom * intensity;
	}

	vec2 suv = clamp_uv(uv);
	vec4 tex = texture(TEXTURE, suv);
	if (frame_mix > 0.001) {
		vec4 tex2 = texture(next_tex, suv);
		tex = mix(tex, tex2, clamp(frame_mix, 0.0, 1.0));
	}
	tex.rgb = tex.rgb * mul_bright + tint_add;
	COLOR = tex * COLOR;
}
