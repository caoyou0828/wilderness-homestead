class_name IntroCards
extends Control
## 开局 27 幕「预知大梦 × 绿洲梦醒」有声动态序章微电影播放器：
## 1. 实时 2.5D 场景着色器（海浪波光、船体摇晃、紫汐漩涡螺旋、深海浮波、沙漠热浪、篝火脉动、战斗气浪震屏、碎梦涟漪）
## 2. 5 首情绪递进专属章节配乐平滑交叉淡入淡出（支持 assets/bgm/intro_*.{ogg,mp3,wav} 覆盖，旁白播报时自动轻压背景音）
## 3. 中 / 英双语神经网络旁白配音 + 双语字幕一键切换（快捷键 L，持久化保存），按真实配音时长声画精准同步
## 4. 自动连播微电影模式（P 键暂停/继续）+ 6 章节快捷跳转 + 27 格进度条 + 懒加载控显存 + Esc 随时跳过

signal finished()

const MOTION_SHADER := preload("res://scenes/ui/intro_motion.gdshader")

const CHAPTERS := [
	{"idx": 0, "name_zh": "一·海难", "name_en": "I. Shipwreck", "start": 0},
	{"idx": 1, "name_zh": "二·安家", "name_en": "II. Homestead", "start": 5},
	{"idx": 2, "name_zh": "三·群岛战", "name_en": "III. Isles", "start": 9},
	{"idx": 3, "name_zh": "四·亡灵岛", "name_en": "IV. Undead", "start": 16},
	{"idx": 4, "name_zh": "五·梦醒", "name_en": "V. Awakening", "start": 23},
	{"idx": 5, "name_zh": "六·启程", "name_en": "VI. Journey", "start": 25},
]

const SHOTS := [
	# 第一章 · 离港与海难（现实起点）
	{
		"id": 1, "chapter_idx": 0, "bgm": "intro_voyage",
		"chapter_zh": "第一章 · 离港与海难", "title_zh": "霓虹倦夜",
		"chapter_en": "Chapter I · Departure & Shipwreck", "title_en": "Weary Night Under Neon",
		"image": "res://assets/intro/shot_01.png",
		"bg": Color("#111826"), "accent": Color("#90caf9"), "fx": "rain", "sfx": "intro_turn",
		"motion": 0, "water_line": 0.70, "focal": Vector2(0.58, 0.56), "shake": 0.0,
		"dur": 4.2, "dur_zh": 6.36, "dur_en": 6.34,
		"pan_from": Vector2(-12.0, 0.0), "pan_to": Vector2(12.0, -5.0),
		"text_zh": "城市从不肯熄灯。雨夜里，我买下了一张没有归期的船票。",
		"text_en": "The city never slept. On a rain-drenched night, I bought a ticket with no return."
	},
	{
		"id": 2, "chapter_idx": 0, "bgm": "intro_voyage",
		"chapter_zh": "第一章 · 离港与海难", "title_zh": "驶离海港",
		"chapter_en": "Chapter I · Departure & Shipwreck", "title_en": "Leaving the Harbor",
		"image": "res://assets/intro/shot_02.png",
		"bg": Color("#141b29"), "accent": Color("#90caf9"), "fx": "harbor", "sfx": "intro_turn",
		"motion": 2, "water_line": 0.50, "focal": Vector2(0.45, 0.62), "shake": 0.0,
		"dur": 4.0, "dur_zh": 7.18, "dur_en": 6.29,
		"pan_from": Vector2(12.0, 0.0), "pan_to": Vector2(-14.0, -4.0),
		"text_zh": "客船缓缓离岸。身后喧嚣的霓虹，终于缩成天际一点微光。",
		"text_en": "The liner slipped from the harbor, until the neon clamor shrank to a single ember on the horizon."
	},
	{
		"id": 3, "chapter_idx": 0, "bgm": "intro_voyage",
		"chapter_zh": "第一章 · 离港与海难", "title_zh": "无风死海",
		"chapter_en": "Chapter I · Departure & Shipwreck", "title_en": "Windless Night",
		"image": "res://assets/intro/shot_03.png",
		"bg": Color("#161029"), "accent": Color("#ce93d8"), "fx": "violet_mist", "sfx": "intro_ominous",
		"motion": 2, "water_line": 0.42, "focal": Vector2(0.45, 0.52), "shake": 0.0,
		"dur": 4.2, "dur_zh": 8.23, "dur_en": 8.23,
		"pan_from": Vector2(-8.0, 4.0), "pan_to": Vector2(11.0, -5.0),
		"text_zh": "第三夜，风停了。暗紫海雾悄然漫上甲板，罗盘在我掌心失控打转。",
		"text_en": "On the third night, the wind died. Violet mist crept over the deck, and the compass spun wild in my palm."
	},
	{
		"id": 4, "chapter_idx": 0, "bgm": "intro_storm",
		"chapter_zh": "第一章 · 离港与海难", "title_zh": "紫汐漩涡",
		"chapter_en": "Chapter I · Departure & Shipwreck", "title_en": "The Violet Vortex",
		"image": "res://assets/intro/shot_04.png",
		"bg": Color("#170c26"), "accent": Color("#e0a3ff"), "fx": "vortex", "sfx": "intro_storm",
		"motion": 3, "water_line": 0.44, "focal": Vector2(0.49, 0.62), "shake": 5.5,
		"dur": 4.2, "dur_zh": 6.58, "dur_en": 6.79,
		"pan_from": Vector2(10.0, 5.0), "pan_to": Vector2(-12.0, -6.0),
		"text_zh": "海面骤然裂开无名漩涡——船体折断，我紧抱浮木坠入惊涛。",
		"text_en": "The sea tore open into an uncharted vortex—the hull snapped, and I clung to driftwood in the storm."
	},
	{
		"id": 5, "chapter_idx": 0, "bgm": "intro_storm",
		"chapter_zh": "第一章 · 离港与海难", "title_zh": "坠入深眠",
		"chapter_en": "Chapter I · Departure & Shipwreck", "title_en": "Sinking into the Dream",
		"image": "res://assets/intro/shot_05.png",
		"bg": Color("#121029"), "accent": Color("#ffd580"), "fx": "dream_sink", "sfx": "intro_dawn",
		"motion": 4, "water_line": 0.0, "focal": Vector2(0.50, 0.82), "shake": 0.0,
		"dur": 4.4, "dur_zh": 7.49, "dur_en": 6.89,
		"pan_from": Vector2(0.0, -9.0), "pan_to": Vector2(0.0, 9.0),
		"text_zh": "寒潮没过呼吸，深海之下却浮起暖金微光。我坠入了一场漫长的梦。",
		"text_en": "Cold tides claimed my breath, yet a warm golden light rose from the deep—and drew me into a dream."
	},
	# 第二章 · 梦中荒岛安家
	{
		"id": 6, "chapter_idx": 1, "bgm": "intro_oasis",
		"chapter_zh": "第二章 · 梦中荒岛安家", "title_zh": "梦中绿洲",
		"chapter_en": "Chapter II · Homestead in the Dream", "title_en": "Emerald Shore & Violet Stall",
		"image": "res://assets/intro/shot_06.png",
		"bg": Color("#211926"), "accent": Color("#d8b4fe"), "fx": "dawn", "sfx": "intro_chime",
		"motion": 1, "water_line": 0.48, "focal": Vector2(0.70, 0.50), "shake": 0.0,
		"dur": 4.4, "dur_zh": 9.46, "dur_en": 6.24,
		"pan_from": Vector2(-13.0, 3.0), "pan_to": Vector2(13.0, -4.0),
		"text_zh": "潮水将我托上翠绿海岸。岸坡尽头，紫雾轻绕，一座挂着风铃的无人商亭静候来客。",
		"text_en": "The tide bore me to an emerald shore, where a mist-wreathed violet stall chimed softly in the dawn."
	},
	{
		"id": 7, "chapter_idx": 1, "bgm": "intro_oasis",
		"chapter_zh": "第二章 · 梦中荒岛安家", "title_zh": "耕作与炊烟",
		"chapter_en": "Chapter II · Homestead in the Dream", "title_en": "Harvest & Hearth",
		"image": "res://assets/intro/shot_07.png",
		"bg": Color("#242214"), "accent": Color("#ffe082"), "fx": "dawn", "sfx": "intro_turn",
		"motion": 0, "water_line": 0.65, "focal": Vector2(0.65, 0.55), "shake": 0.0,
		"dur": 3.8, "dur_zh": 8.09, "dur_en": 6.24,
		"pan_from": Vector2(11.0, 3.0), "pan_to": Vector2(-11.0, -3.0),
		"text_zh": "翻土、播种、候雨收成。一锅热腾腾的灶火炊烟，安顿了我漂泊的身心。",
		"text_en": "I tilled the soil and reaped the seasons—finding quiet peace in the steam of a warm hearth pot."
	},
	{
		"id": 8, "chapter_idx": 1, "bgm": "intro_oasis",
		"chapter_zh": "第二章 · 梦中荒岛安家", "title_zh": "牧场与炉火",
		"chapter_en": "Chapter II · Homestead in the Dream", "title_en": "Cabin, Pasture & Campfire",
		"image": "res://assets/intro/shot_08.png",
		"bg": Color("#1c1521"), "accent": Color("#ffbe6b"), "fx": "embers", "sfx": "intro_dawn",
		"motion": 6, "water_line": 0.75, "focal": Vector2(0.63, 0.74), "shake": 0.0,
		"dur": 4.0, "dur_zh": 8.76, "dur_en": 6.58,
		"pan_from": Vector2(-10.0, 3.0), "pan_to": Vector2(10.0, -3.0),
		"text_zh": "暖灯亮起，牛羊入栏。庭院的篝火彻夜未熄，将林外紫雾挡在梦境之外。",
		"text_en": "Lanterns warmed the cabin, herds filled the yard, and my campfire kept the purple night-mist at bay."
	},
	{
		"id": 9, "chapter_idx": 1, "bgm": "intro_oasis",
		"chapter_zh": "第二章 · 梦中荒岛安家", "title_zh": "修船出海",
		"chapter_en": "Chapter II · Homestead in the Dream", "title_en": "Setting Sail for Home",
		"image": "res://assets/intro/shot_09.png",
		"bg": Color("#152530"), "accent": Color("#80deea"), "fx": "horizon", "sfx": "intro_dawn",
		"motion": 2, "water_line": 0.42, "focal": Vector2(0.66, 0.56), "shake": 0.0,
		"dur": 4.0, "dur_zh": 6.70, "dur_en": 7.68,
		"pan_from": Vector2(-11.0, 2.0), "pan_to": Vector2(13.0, -3.0),
		"text_zh": "可思念终究漫过海岸。我修好旧船，升起白帆——我想回家。",
		"text_en": "Yet longing still called from beyond the shore. I mended an old boat and raised its sail—I wanted home."
	},
	# 第三章 · 梦中群岛激战与远域奇观
	{
		"id": 10, "chapter_idx": 2, "bgm": "intro_oasis",
		"chapter_zh": "第三章 · 梦中群岛激战", "title_zh": "冲破雾墙",
		"chapter_en": "Chapter III · Trials of the Archipelago", "title_en": "Beyond the Mist Wall",
		"image": "res://assets/intro/shot_10.png",
		"bg": Color("#122633"), "accent": Color("#a5d6a7"), "fx": "horizon", "sfx": "intro_triumph",
		"motion": 2, "water_line": 0.44, "focal": Vector2(0.54, 0.50), "shake": 0.0,
		"dur": 4.4, "dur_zh": 7.80, "dur_en": 7.25,
		"pan_from": Vector2(0.0, 6.0), "pan_to": Vector2(0.0, -8.0),
		"text_zh": "劈开雾墙的刹那，群岛铺展天际——极远处，火山与云端浮岛若隐若现。",
		"text_en": "Beyond the mist wall lay a boundless archipelago—with a distant volcano and a sky isle adrift in the clouds."
	},
	{
		"id": 11, "chapter_idx": 2, "bgm": "intro_battle",
		"chapter_zh": "第三章 · 梦中群岛激战", "title_zh": "炽沙遗屿",
		"chapter_en": "Chapter III · Trials of the Archipelago", "title_en": "Scorching Sands Isle",
		"image": "res://assets/intro/shot_11.png",
		"bg": Color("#2b1e12"), "accent": Color("#ffcc80"), "fx": "sand", "sfx": "intro_turn",
		"motion": 5, "water_line": 0.45, "focal": Vector2(0.72, 0.34), "shake": 0.0,
		"dur": 3.8, "dur_zh": 8.16, "dur_en": 6.48,
		"pan_from": Vector2(-12.0, 3.0), "pan_to": Vector2(12.0, -3.0),
		"text_zh": "南方的风卷着滚烫黄沙。残破神庙之外，熔岩火山正吐出赤红烟柱。",
		"text_en": "Southward, hot winds swept sunken temples, while a crimson volcano smoldered across the sea."
	},
	{
		"id": 12, "chapter_idx": 2, "bgm": "intro_battle",
		"chapter_zh": "第三章 · 梦中群岛激战", "title_zh": "沙海交锋",
		"chapter_en": "Chapter III · Trials of the Archipelago", "title_en": "Clash in the Dunes",
		"image": "res://assets/intro/shot_12.png",
		"bg": Color("#2e1c0e"), "accent": Color("#ffd54f"), "fx": "battle_gold", "sfx": "intro_clash",
		"motion": 7, "water_line": 0.80, "focal": Vector2(0.46, 0.62), "shake": 5.0,
		"dur": 3.6, "dur_zh": 7.15, "dur_en": 7.06,
		"pan_from": Vector2(-14.0, 0.0), "pan_to": Vector2(14.0, -3.0),
		"text_zh": "沙岩魔像苏醒，巨蝎伏沙而起。我孤身挥剑，斩开漫天黄沙！",
		"text_en": "Sandstone golem and giant scorpion stirred from the dunes—I drew my blade and cleft the desert storm."
	},
	{
		"id": 13, "chapter_idx": 2, "bgm": "intro_battle",
		"chapter_zh": "第三章 · 梦中群岛激战", "title_zh": "霜冠雪岭",
		"chapter_en": "Chapter III · Trials of the Archipelago", "title_en": "Frostcrown Peaks",
		"image": "res://assets/intro/shot_13.png",
		"bg": Color("#111b2b"), "accent": Color("#80d8ff"), "fx": "snow", "sfx": "intro_chime",
		"motion": 0, "water_line": 0.65, "focal": Vector2(0.48, 0.25), "shake": 0.0,
		"dur": 3.8, "dur_zh": 7.25, "dur_en": 6.46,
		"pan_from": Vector2(11.0, 4.0), "pan_to": Vector2(-11.0, -5.0),
		"text_zh": "北境极光垂落冰峰。漫天飞雪之上，一座天空浮岛静悬云端。",
		"text_en": "Northward, auroras draped the frost-crowned peaks, and a silent sky island hovered above the snow."
	},
	{
		"id": 14, "chapter_idx": 2, "bgm": "intro_battle",
		"chapter_zh": "第三章 · 梦中群岛激战", "title_zh": "冰崖死斗",
		"chapter_en": "Chapter III · Trials of the Archipelago", "title_en": "Duel on the Frozen Cliff",
		"image": "res://assets/intro/shot_14.png",
		"bg": Color("#0e1a29"), "accent": Color("#84ffff"), "fx": "snow", "sfx": "intro_clash",
		"motion": 7, "water_line": 0.80, "focal": Vector2(0.56, 0.72), "shake": 5.5,
		"dur": 3.6, "dur_zh": 7.46, "dur_en": 6.60,
		"pan_from": Vector2(13.0, 0.0), "pan_to": Vector2(-13.0, -3.0),
		"text_zh": "暴雪绝壁间，冰拳砸裂寒岩。我迎风闪身，与严寒正面相锋。",
		"text_en": "On blizzard cliffs, frost fists shattered stone—yet I stood my ground against the howling cold."
	},
	{
		"id": 15, "chapter_idx": 2, "bgm": "intro_battle",
		"chapter_zh": "第三章 · 梦中群岛激战", "title_zh": "沉船泽国",
		"chapter_en": "Chapter III · Trials of the Archipelago", "title_en": "Shipwreck Marsh",
		"image": "res://assets/intro/shot_15.png",
		"bg": Color("#0e211c"), "accent": Color("#64ffda"), "fx": "spores", "sfx": "intro_ominous",
		"motion": 1, "water_line": 0.58, "focal": Vector2(0.68, 0.74), "shake": 0.0,
		"dur": 3.8, "dur_zh": 6.62, "dur_en": 6.48,
		"pan_from": Vector2(-10.0, 4.0), "pan_to": Vector2(10.0, -4.0),
		"text_zh": "东方雾泽堆满失事巨船。我提着一盏孤灯，照开幽绿毒瘴。",
		"text_en": "Eastward lay a glowing marsh of sunken hulls, where my lone warm lantern parted the emerald miasma."
	},
	{
		"id": 16, "chapter_idx": 2, "bgm": "intro_battle",
		"chapter_zh": "第三章 · 梦中群岛激战", "title_zh": "泽国突围",
		"chapter_en": "Chapter III · Trials of the Archipelago", "title_en": "Breakout at the Wreck",
		"image": "res://assets/intro/shot_16.png",
		"bg": Color("#0f241a"), "accent": Color("#ffb74d"), "fx": "battle_gold", "sfx": "intro_clash",
		"motion": 7, "water_line": 0.75, "focal": Vector2(0.48, 0.50), "shake": 5.0,
		"dur": 3.6, "dur_zh": 7.66, "dur_en": 6.77,
		"pan_from": Vector2(-13.0, 2.0), "pan_to": Vector2(13.0, -3.0),
		"text_zh": "腐朽甲板上，烈焰剑芒斩断海怪触须——最后一片归乡海图，终于入手！",
		"text_en": "On a rotting deck, my flame-lit blade severed the kraken's grasp—and claimed the final piece of the chart."
	},
	# 第四章 · 亡灵之园与终局决战
	{
		"id": 17, "chapter_idx": 3, "bgm": "intro_battle",
		"chapter_zh": "第四章 · 亡灵之园与终局决战", "title_zh": "亡灵之园·海岸全景",
		"chapter_en": "Chapter IV · The Undead Realm", "title_en": "Shores of the Undead Island",
		"image": "res://assets/intro/shot_17.png",
		"bg": Color("#180f26"), "accent": Color("#ce93d8"), "fx": "violet_mist", "sfx": "intro_ominous",
		"motion": 2, "water_line": 0.68, "focal": Vector2(0.64, 0.30), "shake": 0.0,
		"dur": 4.2, "dur_zh": 10.39, "dur_en": 7.08,
		"pan_from": Vector2(-11.0, 4.0), "pan_to": Vector2(11.0, -5.0),
		"text_zh": "航路尽头，是辽阔的亡灵之园。幽灵游荡，骷髅与僵兵列阵，黑塔在远海火山与天岛间矗立。",
		"text_en": "At journey's end rose the vast Undead Isle—ghosts drifting over skeletal ranks beneath a dark lighthouse."
	},
	{
		"id": 18, "chapter_idx": 3, "bgm": "intro_battle",
		"chapter_zh": "第四章 · 亡灵之园与终局决战", "title_zh": "驰骋亡灵荒原",
		"chapter_en": "Chapter IV · The Undead Realm", "title_en": "Riding the Undead Warhorse",
		"image": "res://assets/intro/shot_18.png",
		"bg": Color("#1a0e29"), "accent": Color("#80d8ff"), "fx": "battle_violet", "sfx": "intro_clash",
		"motion": 7, "water_line": 0.85, "focal": Vector2(0.46, 0.50), "shake": 6.0,
		"dur": 4.0, "dur_zh": 7.97, "dur_en": 8.50,
		"pan_from": Vector2(-15.0, 1.0), "pan_to": Vector2(15.0, -1.0),
		"text_zh": "幽蓝魂火在蹄下燃起。我跨上亡灵战马，纵剑冲破战象与骸骨大军！",
		"text_en": "Blue soul-fire blazed beneath the hooves—astride an undead warhorse, I charged straight through war elephants and bone legions."
	},
	{
		"id": 19, "chapter_idx": 3, "bgm": "intro_battle",
		"chapter_zh": "第四章 · 亡灵之园与终局决战", "title_zh": "幽灵古堡与巨魔",
		"chapter_en": "Chapter IV · The Undead Realm", "title_en": "Ghost Citadel & Undead Troll",
		"image": "res://assets/intro/shot_19.png",
		"bg": Color("#171126"), "accent": Color("#ffb74d"), "fx": "battle_gold", "sfx": "intro_clash",
		"motion": 7, "water_line": 0.85, "focal": Vector2(0.46, 0.72), "shake": 6.5,
		"dur": 3.8, "dur_zh": 7.51, "dur_en": 6.79,
		"pan_from": Vector2(13.0, 3.0), "pan_to": Vector2(-13.0, -3.0),
		"text_zh": "苍白古堡幽影盘旋，亡灵巨魔挥柱砸落——我在碎石火光中灵巧反斩！",
		"text_en": "Through the ghost-haunted citadel, stone pillars crashed—and I answered the undead troll with a flash of fire."
	},
	{
		"id": 20, "chapter_idx": 3, "bgm": "intro_battle",
		"chapter_zh": "第四章 · 亡灵之园与终局决战", "title_zh": "驾驭紫云骨龙",
		"chapter_en": "Chapter IV · The Undead Realm", "title_en": "Soaring on the Bone Dragon",
		"image": "res://assets/intro/shot_20.png",
		"bg": Color("#160d2b"), "accent": Color("#b388ff"), "fx": "vortex", "sfx": "intro_storm",
		"motion": 3, "water_line": 0.78, "focal": Vector2(0.52, 0.48), "shake": 5.0,
		"dur": 4.2, "dur_zh": 7.97, "dur_en": 6.91,
		"pan_from": Vector2(-14.0, 5.0), "pan_to": Vector2(14.0, -5.0),
		"text_zh": "雷云翻涌，星翼蔽空。我驾驭远古骨龙破云直上，扑向大灯塔之巅！",
		"text_en": "Through violet thunderclouds I rode an ancient bone dragon, soaring straight toward the Great Lighthouse peak."
	},
	{
		"id": 21, "chapter_idx": 3, "bgm": "intro_battle",
		"chapter_zh": "第四章 · 亡灵之园与终局决战", "title_zh": "亡灵君主·恶魔形态",
		"chapter_en": "Chapter IV · The Undead Realm", "title_en": "The Undead Lord (Demon Form)",
		"image": "res://assets/intro/shot_21.png",
		"bg": Color("#1a0a24"), "accent": Color("#ffab40"), "fx": "boss_clash", "sfx": "intro_boss",
		"motion": 7, "water_line": 0.90, "focal": Vector2(0.46, 0.62), "shake": 8.0,
		"dur": 4.6, "dur_zh": 8.71, "dur_en": 7.39,
		"pan_from": Vector2(-8.0, 3.0), "pan_to": Vector2(10.0, -3.0),
		"text_zh": "王座之上，黑翼遮天，紫雷贯地。而我举起的，是一缕不肯熄灭的人间烟火！",
		"text_en": "On the throne plaza, demon wings blotted the sky—and I met his dark lightning with a blade of living hearth-fire."
	},
	{
		"id": 22, "chapter_idx": 3, "bgm": "intro_awaken",
		"chapter_zh": "第四章 · 亡灵之园与终局决战", "title_zh": "重燃归乡灯塔",
		"chapter_en": "Chapter IV · The Undead Realm", "title_en": "Relighting the Great Lighthouse",
		"image": "res://assets/intro/shot_22.png",
		"bg": Color("#1b1626"), "accent": Color("#ffe082"), "fx": "dawn", "sfx": "intro_triumph",
		"motion": 6, "water_line": 0.72, "focal": Vector2(0.27, 0.22), "shake": 0.0,
		"dur": 4.2, "dur_zh": 7.85, "dur_en": 7.82,
		"pan_from": Vector2(6.0, 5.0), "pan_to": Vector2(-8.0, -5.0),
		"text_zh": "魔影化作漫天温柔紫星。百年灯塔重燃金光，一举劈开无尽风暴！",
		"text_en": "The demon lord dissolved into gentle violet stars, and the ancient beacon blazed anew, splitting the century-old storm."
	},
	{
		"id": 23, "chapter_idx": 3, "bgm": "intro_awaken",
		"chapter_zh": "第四章 · 亡灵之园与终局决战", "title_zh": "乘风归乡",
		"chapter_en": "Chapter IV · The Undead Realm", "title_en": "Sailing Home",
		"image": "res://assets/intro/shot_23.png",
		"bg": Color("#261d17"), "accent": Color("#ffcc80"), "fx": "dawn", "sfx": "intro_dawn",
		"motion": 2, "water_line": 0.48, "focal": Vector2(0.58, 0.45), "shake": 0.0,
		"dur": 4.2, "dur_zh": 7.20, "dur_en": 7.87,
		"pan_from": Vector2(-10.0, 2.0), "pan_to": Vector2(11.0, -3.0),
		"text_zh": "夕阳铺满海面，帆船驶向熟悉的灯火港湾。“终于……回家了。”",
		"text_en": "Golden sunset warmed the sea as my sail glided toward a familiar harbor. \"At long last... home.\""
	},
	# 第五章 · 梦醒反转
	{
		"id": 24, "chapter_idx": 4, "bgm": "intro_awaken",
		"chapter_zh": "第五章 · 梦醒时刻", "title_zh": "晨光碎梦",
		"chapter_en": "Chapter V · The Awakening", "title_en": "Dream Shattered by Dawn",
		"image": "res://assets/intro/shot_24.png",
		"bg": Color("#2b271e"), "accent": Color("#fff59d"), "fx": "shatter", "sfx": "intro_shatter",
		"motion": 8, "water_line": 0.42, "focal": Vector2(0.50, 0.48), "shake": 0.0,
		"dur": 4.4, "dur_zh": 7.63, "dur_en": 6.46,
		"pan_from": Vector2(0.0, 0.0), "pan_to": Vector2(0.0, -6.0),
		"text_zh": "然而，港湾的温暖灯火却在晨光中悄然碎裂，化作耳畔轻柔的潮声……",
		"text_en": "Yet the harbor's warm lights rippled and shattered in the morning sun, fading into the hush of real waves..."
	},
	{
		"id": 25, "chapter_idx": 4, "bgm": "intro_awaken",
		"chapter_zh": "第五章 · 梦醒时刻", "title_zh": "海边沙滩初醒",
		"chapter_en": "Chapter V · The Awakening", "title_en": "Waking on the Shore",
		"image": "res://assets/intro/shot_25.png",
		"bg": Color("#1a2422"), "accent": Color("#ffe082"), "fx": "horizon", "sfx": "intro_turn",
		"motion": 1, "water_line": 0.44, "focal": Vector2(0.66, 0.34), "shake": 0.0,
		"dur": 4.4, "dur_zh": 9.10, "dur_en": 8.54,
		"pan_from": Vector2(-10.0, 3.0), "pan_to": Vector2(10.0, -3.0),
		"text_zh": "潮水漫过脚踝，冰冷而真实。我湿透着撑起身子——原来千帆历尽，不过南柯一梦。",
		"text_en": "Cold tide lapped at my boots. Soaked on a quiet beach, I rose—every voyage, every battle, had been a dream."
	},
	# 第六章 · 真正的探险开始
	{
		"id": 26, "chapter_idx": 5, "bgm": "intro_awaken",
		"chapter_zh": "第六章 · 真正的探险开始", "title_zh": "似曾相识的孤岛",
		"chapter_en": "Chapter VI · The True Adventure", "title_en": "The Familiar Shore",
		"image": "res://assets/intro/shot_26.png",
		"bg": Color("#1e1a26"), "accent": Color("#d8b4fe"), "fx": "dawn", "sfx": "intro_chime",
		"motion": 1, "water_line": 0.42, "focal": Vector2(0.74, 0.38), "shake": 0.0,
		"dur": 4.6, "dur_zh": 8.04, "dur_en": 7.03,
		"pan_from": Vector2(-11.0, 3.0), "pan_to": Vector2(11.0, -3.0),
		"text_zh": "可当我顺着海岸抬起头——溪坡旁那座紫雾萦绕的风铃商亭，竟与梦里一模一样。",
		"text_en": "Yet when I looked along the sunlit shore—that same mist-wreathed violet wind-chime stall stood before my eyes."
	},
	{
		"id": 27, "chapter_idx": 5, "bgm": "intro_awaken",
		"chapter_zh": "第六章 · 真正的探险开始", "title_zh": "真正的启程",
		"chapter_en": "Chapter VI · The True Adventure", "title_en": "The True Adventure Begins",
		"image": "res://assets/intro/shot_27.png",
		"bg": Color("#14242e"), "accent": Color("#ffe082"), "fx": "horizon", "sfx": "intro_triumph",
		"motion": 1, "water_line": 0.38, "focal": Vector2(0.68, 0.40), "shake": 0.0,
		"dur": 5.0, "dur_zh": 8.33, "dur_en": 9.38,
		"pan_from": Vector2(0.0, 5.0), "pan_to": Vector2(0.0, -7.0),
		"text_zh": "旧码头仍在，雾海未散。我握紧行囊——既然梦已指路，那就亲自走一遭吧！",
		"text_en": "The broken pier waited; the mist sea shimmered beyond. I gripped my pack—if the dream was real, my true journey begins now."
	},
]

const ART_W := 800.0
const ART_H := 450.0
const CROSSFADE_SEC := 0.62
const BGM_FADE_SEC := 1.4
const VO_POST_PAUSE := 0.68

# 局部人物/巨兽骨骼锚点 + 8 幕核心主角特写 6 帧递进动画配置
# hero: Vector4(cx, feetY, halfW, height), hs: 1=站立微风 2=战斗蓄力 3=骑乘/浮木 4=沙滩初醒
# sec:  Vector4(cx, pivotY, halfW, height), ss: 1=风铃摆动 2=巨兽/骨龙/恶魔翼起伏
const HERO_RIGS := {
	1:  {"hero": Vector4(0.26, 0.99, 0.16, 0.74), "hs": 1},
	4:  {"anim": 6, "hero": Vector4(0.26, 0.94, 0.12, 0.28), "hs": 3},
	5:  {"hero": Vector4(0.50, 0.68, 0.16, 0.42), "hs": 3},
	6:  {"anim": 6, "hero": Vector4(0.268, 0.945, 0.10, 0.48), "hs": 1, "sec": Vector4(0.68, 0.42, 0.12, 0.17), "ss": 1},
	7:  {"hero": Vector4(0.30, 0.92, 0.11, 0.46), "hs": 1},
	8:  {"hero": Vector4(0.53, 0.94, 0.065, 0.27), "hs": 1},
	11: {"hero": Vector4(0.28, 0.92, 0.09, 0.34), "hs": 1},
	12: {"anim": 6, "hero": Vector4(0.25, 0.92, 0.17, 0.44), "hs": 2, "sec": Vector4(0.66, 0.68, 0.18, 0.56), "ss": 2},
	13: {"hero": Vector4(0.28, 0.92, 0.09, 0.34), "hs": 1},
	14: {"hero": Vector4(0.25, 0.94, 0.16, 0.48), "hs": 2, "sec": Vector4(0.71, 0.78, 0.24, 0.65), "ss": 2},
	15: {"hero": Vector4(0.32, 0.90, 0.10, 0.36), "hs": 1},
	16: {"hero": Vector4(0.34, 0.78, 0.15, 0.44), "hs": 2, "sec": Vector4(0.73, 0.85, 0.24, 0.62), "ss": 2},
	18: {"anim": 6, "hero": Vector4(0.30, 0.94, 0.21, 0.68), "hs": 3, "sec": Vector4(0.72, 0.74, 0.22, 0.68), "ss": 2},
	19: {"hero": Vector4(0.66, 0.94, 0.14, 0.40), "hs": 2, "sec": Vector4(0.49, 0.82, 0.14, 0.55), "ss": 2},
	20: {"anim": 6, "hero": Vector4(0.45, 0.88, 0.34, 0.84), "hs": 3, "sec": Vector4(0.42, 0.55, 0.40, 0.54), "ss": 2},
	21: {"anim": 6, "hero": Vector4(0.31, 0.90, 0.145, 0.36), "hs": 2, "sec": Vector4(0.71, 0.88, 0.25, 0.76), "ss": 2},
	25: {"anim": 6, "hero": Vector4(0.34, 0.91, 0.17, 0.42), "hs": 4},
	26: {"hero": Vector4(0.40, 0.95, 0.085, 0.49), "hs": 1, "sec": Vector4(0.69, 0.27, 0.12, 0.16), "ss": 1},
	27: {"anim": 6, "hero": Vector4(0.30, 0.90, 0.12, 0.54), "hs": 1},
}

var _active: bool = false
var _closing: bool = false
var _replay_mode: bool = false
var _auto_play: bool = true
var _voice_lang: String = "zh" # "zh" | "en" | "off"
var _on_complete: Callable
var _is_headless: bool = false

var _index: int = 0
var _card_elapsed: float = 0.0
var _prev_elapsed: float = 0.0
var _fade_in: float = 0.0
var _close_timer: float = 0.0
var _close_dur: float = 0.55
var _reveal_chars: float = 0.0
var _full_text: String = ""
var _shot_target_dur: float = 4.2
var _vo_done_elapsed: float = -1.0

var _textures: Dictionary = {} # int idx -> Texture2D
var _anim_textures: Dictionary = {} # int idx -> Array[Texture2D] (6 帧递进动画)
var _bgm_cache: Dictionary = {} # String track -> AudioStream
var _particles: Array = []

var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_weights: Array[float] = [0.0, 0.0]
var _bgm_active_idx: int = 0
var _bgm_current_key: String = ""
var _voice_player: AudioStreamPlayer

var _backdrop: ColorRect
var _target_bg: Color = Color("#111826")
var _frame_panel: PanelContainer
var _chapter_label: Label
var _counter_label: Label
var _lang_btn: Button
var _auto_btn: Button
var _replay_btn: Button
var _skip_btn: Button
var _ch_buttons: Array[Button] = []
var _art_clip: Control
var _art_prev: TextureRect
var _art_curr: TextureRect
var _mat_prev: ShaderMaterial
var _mat_curr: ShaderMaterial
var _art_fx: Control
var _body_label: Label
var _prev_btn: Button
var _next_btn: Button
var _timeline_canvas: Control
var _curtain: ColorRect

func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_voice_lang = Preferences.intro_voice_lang
	_build_audio_nodes()
	_build_ui()

func _build_audio_nodes() -> void:
	for _i in range(2):
		var bp := AudioStreamPlayer.new()
		bp.volume_db = -80.0
		add_child(bp)
		_bgm_players.append(bp)
	_voice_player = AudioStreamPlayer.new()
	_voice_player.volume_db = -2.0
	add_child(_voice_player)

func is_active() -> bool:
	return _active

func play(on_complete: Callable = Callable(), is_replay: bool = false) -> void:
	_on_complete = on_complete
	_replay_mode = is_replay
	_voice_lang = Preferences.intro_voice_lang
	_active = true
	_closing = false
	_auto_play = true
	_close_timer = 0.0
	_index = 0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.color = Color(0.05, 0.06, 0.09, 0.0)
	_curtain.visible = false
	_frame_panel.modulate.a = 1.0
	_art_prev.texture = null
	_art_prev.modulate.a = 0.0
	_backdrop.color = SHOTS[0]["bg"]
	SfxManager.bgm_suppressed = true
	_bgm_current_key = ""
	_refresh_lang_ui()
	_refresh_auto_button()
	_show_card(0, true)

func _get_texture(idx: int) -> Texture2D:
	if idx < 0 or idx >= SHOTS.size():
		return null
	if _textures.has(idx):
		return _textures[idx]
	var path: String = SHOTS[idx]["image"]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var loaded = load(path)
		if loaded is Texture2D:
			tex = loaded
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_textures[idx] = tex
	return tex

func _load_tex_path(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var loaded = load(path)
		if loaded is Texture2D:
			return loaded
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

func _get_anim_frames(idx: int) -> Array:
	if idx < 0 or idx >= SHOTS.size():
		return []
	if _anim_textures.has(idx):
		return _anim_textures[idx]
	var shot_id := int(SHOTS[idx]["id"])
	var rig: Dictionary = HERO_RIGS.get(shot_id, {})
	var count := int(rig.get("anim", 1))
	var base := _get_texture(idx)
	if count <= 1 or base == null:
		return []
	var frames: Array = [base]
	for f in range(2, count + 1):
		var t: Texture2D = null
		for ext in ["jpg", "png", "webp"]:
			var p := "res://assets/intro/anim/shot_%02d_f%d.%s" % [shot_id, f, ext]
			t = _load_tex_path(p)
			if t != null:
				break
		if t != null:
			frames.append(t)
	if frames.size() > 1:
		_anim_textures[idx] = frames
		return frames
	return []

func _load_intro_bgm(key: String) -> AudioStream:
	if _bgm_cache.has(key):
		return _bgm_cache[key]
	# 支持外置 .ogg / .mp3 覆盖默认 .wav 章节配乐
	for ext in ["ogg", "mp3", "wav"]:
		var path := "res://assets/bgm/%s.%s" % [key, ext]
		if ResourceLoader.exists(path):
			var stream = load(path)
			if stream is AudioStream:
				if stream is AudioStreamWAV:
					stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
					stream.loop_begin = 0
					stream.loop_end = stream.data.size() / 2
				elif stream is AudioStreamOggVorbis:
					stream.loop = true
				elif stream is AudioStreamMP3:
					stream.loop = true
				_bgm_cache[key] = stream
				return stream
	return null

func _load_voice_stream(shot_id: int, lang: String) -> AudioStream:
	if lang != "zh" and lang != "en":
		return null
	for ext in ["mp3", "ogg", "wav"]:
		var path := "res://assets/intro/voice/%s/shot_%02d.%s" % [lang, shot_id, ext]
		if ResourceLoader.exists(path):
			var stream = load(path)
			if stream is AudioStream:
				return stream
	return null

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color("#111826")
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_frame_panel = PanelContainer.new()
	_frame_panel.custom_minimum_size = Vector2(944, 658)
	var frame_style := UIHelper.make_panel_style(Color(0.18, 0.11, 0.10, 0.96), Color("#e8b25d"), 8)
	frame_style.set_content_margin_all(14)
	_frame_panel.add_theme_stylebox_override("panel", frame_style)
	center.add_child(_frame_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	_frame_panel.add_child(vbox)

	# 顶部栏：章节与镜头名 + 编号 + 中英旁白切换 + 自动连播 + 重播 + 跳过
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	_chapter_label = Label.new()
	_chapter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapter_label.clip_text = true
	_chapter_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_chapter_label.add_theme_font_size_override("font_size", 14)
	_chapter_label.add_theme_color_override("font_color", Color("#ffe082"))
	header.add_child(_chapter_label)

	_counter_label = Label.new()
	_counter_label.add_theme_font_size_override("font_size", 12)
	_counter_label.add_theme_color_override("font_color", Color("#d9c3a3"))
	header.add_child(_counter_label)

	_lang_btn = Button.new()
	_lang_btn.focus_mode = Control.FOCUS_NONE
	_lang_btn.custom_minimum_size = Vector2(98, 27)
	_lang_btn.add_theme_font_size_override("font_size", 12)
	_lang_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		cycle_voice_lang()
	)
	header.add_child(_lang_btn)

	_auto_btn = Button.new()
	_auto_btn.focus_mode = Control.FOCUS_NONE
	_auto_btn.custom_minimum_size = Vector2(94, 27)
	_auto_btn.add_theme_font_size_override("font_size", 12)
	_auto_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		toggle_auto_play()
	)
	header.add_child(_auto_btn)

	_replay_btn = Button.new()
	_replay_btn.focus_mode = Control.FOCUS_NONE
	_replay_btn.custom_minimum_size = Vector2(68, 27)
	_replay_btn.add_theme_font_size_override("font_size", 12)
	UIHelper.style_button(_replay_btn, Color("#3a2b25"), Color("#543d33"))
	_replay_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		_show_card(0, true)
	)
	header.add_child(_replay_btn)

	_skip_btn = Button.new()
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.custom_minimum_size = Vector2(82, 27)
	_skip_btn.add_theme_font_size_override("font_size", 12)
	UIHelper.style_button(_skip_btn, Color("#3a2b25"), Color("#543d33"))
	_skip_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		_begin_finish()
	)
	header.add_child(_skip_btn)

	# 6 章节快捷跳转栏
	var ch_row := HBoxContainer.new()
	ch_row.add_theme_constant_override("separation", 5)
	vbox.add_child(ch_row)
	_ch_buttons.clear()
	for ch in CHAPTERS:
		var start_idx: int = int(ch["start"])
		var cb := Button.new()
		cb.focus_mode = Control.FOCUS_NONE
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 24)
		cb.add_theme_font_size_override("font_size", 12)
		cb.pressed.connect(func():
			if not _closing:
				SfxManager.play("ui_click")
				_show_card(start_idx, true)
		)
		ch_row.add_child(cb)
		_ch_buttons.append(cb)

	# 16:9 双图层实时 2.5D Shader 像素绘本视口
	var art_holder := CenterContainer.new()
	vbox.add_child(art_holder)

	_art_clip = Control.new()
	_art_clip.custom_minimum_size = Vector2(ART_W, ART_H)
	_art_clip.clip_contents = true
	_art_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	_art_clip.gui_input.connect(_on_card_clicked)
	art_holder.add_child(_art_clip)

	_mat_prev = ShaderMaterial.new()
	_mat_prev.shader = MOTION_SHADER
	_mat_curr = ShaderMaterial.new()
	_mat_curr.shader = MOTION_SHADER

	_art_prev = TextureRect.new()
	_art_prev.material = _mat_prev
	_art_prev.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_art_prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_prev.size = Vector2(ART_W, ART_H)
	_art_prev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_clip.add_child(_art_prev)

	_art_curr = TextureRect.new()
	_art_curr.material = _mat_curr
	_art_curr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_art_curr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_curr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_curr.size = Vector2(ART_W, ART_H)
	_art_curr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_clip.add_child(_art_curr)

	_art_fx = Control.new()
	_art_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_fx.draw.connect(_draw_art_fx)
	_art_clip.add_child(_art_fx)

	# 底部双语字幕区
	var text_box := PanelContainer.new()
	text_box.custom_minimum_size = Vector2(ART_W, 64)
	var text_style := UIHelper.make_panel_style(Color(0.11, 0.08, 0.07, 0.92), Color("#a87442"), 6)
	text_style.content_margin_left = 16
	text_style.content_margin_right = 16
	text_style.content_margin_top = 8
	text_style.content_margin_bottom = 8
	text_box.add_theme_stylebox_override("panel", text_style)
	text_box.gui_input.connect(_on_card_clicked)
	vbox.add_child(text_box)

	_body_label = Label.new()
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 15)
	_body_label.add_theme_color_override("font_color", Color("#fff4db"))
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_body_label)

	# 底部导航：上一幕 / 27 格可点击进度条 / 下一幕
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	vbox.add_child(footer)

	_prev_btn = Button.new()
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.custom_minimum_size = Vector2(104, 34)
	UIHelper.style_button(_prev_btn, Color("#3a2b25"), Color("#543d33"))
	_prev_btn.pressed.connect(func():
		if _index > 0 and not _closing:
			SfxManager.play("ui_click")
			_show_card(_index - 1, false)
	)
	footer.add_child(_prev_btn)

	_timeline_canvas = Control.new()
	_timeline_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeline_canvas.custom_minimum_size = Vector2(200, 34)
	_timeline_canvas.draw.connect(_draw_timeline)
	_timeline_canvas.gui_input.connect(_on_timeline_clicked)
	footer.add_child(_timeline_canvas)

	_next_btn = Button.new()
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.custom_minimum_size = Vector2(198, 34)
	_next_btn.pressed.connect(func(): _advance_or_reveal(true))
	footer.add_child(_next_btn)

	# 退出淡出幕布
	_curtain = ColorRect.new()
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color(0.05, 0.06, 0.09, 0.0)
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)

func _is_en() -> bool:
	return _voice_lang == "en"

func cycle_voice_lang() -> void:
	match _voice_lang:
		"zh":
			set_voice_lang("en")
		"en":
			set_voice_lang("off")
		_:
			set_voice_lang("zh")

func set_voice_lang(lang: String) -> void:
	if not (lang in ["zh", "en", "off"]):
		return
	_voice_lang = lang
	Preferences.set_intro_voice_lang(lang)
	_refresh_lang_ui()
	if _active and not _closing:
		_apply_shot_text_and_voice(SHOTS[_index], true)

func _refresh_lang_ui() -> void:
	var en := _is_en()
	match _voice_lang:
		"zh":
			_lang_btn.text = "旁白：中文 [L]"
			UIHelper.style_button(_lang_btn, Color("#3a4e68"), Color("#4d698c"))
		"en":
			_lang_btn.text = "Voice: EN [L]"
			UIHelper.style_button(_lang_btn, Color("#4c3c6e"), Color("#644f91"))
		_:
			_lang_btn.text = "旁白：关 [L]"
			UIHelper.style_button(_lang_btn, Color("#3a2b25"), Color("#543d33"))

	_replay_btn.text = "Replay [R]" if en else "重播 [R]"
	_skip_btn.text = "Skip [Esc]" if en else "跳过 [Esc]"
	_prev_btn.text = "← Prev" if en else "← 上一幕"
	for i in range(mini(_ch_buttons.size(), CHAPTERS.size())):
		_ch_buttons[i].text = String(CHAPTERS[i]["name_en" if en else "name_zh"])
	_refresh_auto_button()
	_refresh_next_button()

func toggle_auto_play() -> void:
	_auto_play = not _auto_play
	if _voice_player != null:
		_voice_player.stream_paused = not _auto_play
	_refresh_auto_button()
	_art_fx.queue_redraw()

func _refresh_auto_button() -> void:
	var en := _is_en()
	if _auto_play:
		_auto_btn.text = "Auto: ON [P]" if en else "连播：开 [P]"
		UIHelper.style_button(_auto_btn, Color("#2f6848"), Color("#438961"))
	else:
		_auto_btn.text = "Paused [P]" if en else "已暂停 [P]"
		UIHelper.style_button(_auto_btn, Color("#5c3a25"), Color("#7d4f32"))

func _apply_shader_params(mat: ShaderMaterial, shot: Dictionary, t: float, clash: float) -> void:
	if mat == null:
		return
	var shot_id := int(shot["id"])
	var rig: Dictionary = HERO_RIGS.get(shot_id, {})
	var has_anim := int(rig.get("anim", 1)) > 1
	mat.set_shader_parameter("motion_mode", int(shot.get("motion", 0)))
	mat.set_shader_parameter("anim_time", t)
	mat.set_shader_parameter("intensity", 1.0)
	mat.set_shader_parameter("water_line", float(shot.get("water_line", 0.56)))
	mat.set_shader_parameter("focal", shot.get("focal", Vector2(0.5, 0.5)))
	mat.set_shader_parameter("clash_boost", clash)
	mat.set_shader_parameter("hero_box", rig.get("hero", Vector4(0.5, 0.9, 0.1, 0.35)))
	mat.set_shader_parameter("hero_style", int(rig.get("hs", 0)))
	mat.set_shader_parameter("hero_amp", 0.55 if has_anim else 1.0)
	mat.set_shader_parameter("sec_box", rig.get("sec", Vector4(0.7, 0.5, 0.15, 0.25)))
	mat.set_shader_parameter("sec_style", int(rig.get("ss", 0)))

func _apply_anim_sequence(idx: int, elapsed: float) -> void:
	var frames := _get_anim_frames(idx)
	if frames.size() <= 1:
		_mat_curr.set_shader_parameter("frame_mix", 0.0)
		return
	# 单向匹配该幕实际旁白时长（播完前绝不重复循环），尾帧由 60fps 着色器自然呼吸收尾
	var span := maxf(2.4, (_shot_target_dur - (VO_POST_PAUSE if _voice_lang != "off" else 0.0)) * 0.96)
	var prog := clampf(elapsed / span, 0.0, 1.0) * float(frames.size() - 1)
	var f0 := mini(int(floor(prog)), frames.size() - 1)
	var f1 := mini(f0 + 1, frames.size() - 1)
	var frac := prog - float(f0)
	# 每节拍前 85% 保持清晰像素画，最后 15% 干脆柔化切入下一连续动作（避免长重影）
	var mix_val := smoothstep(0.85, 1.0, frac) if f1 > f0 else 0.0
	if _art_curr.texture != frames[f0]:
		_art_curr.texture = frames[f0]
	_mat_curr.set_shader_parameter("next_tex", frames[f1])
	_mat_curr.set_shader_parameter("frame_mix", mix_val)

func _show_card(idx: int, play_sfx: bool = true) -> void:
	# 保留上一幕画面及动态着色器参数做平滑交叉淡入淡出
	if _art_curr.texture != null:
		_art_prev.texture = _art_curr.texture
		_art_prev.size = _art_curr.size
		_art_prev.position = _art_curr.position
		_art_prev.modulate.a = _art_curr.modulate.a
		_prev_elapsed = _card_elapsed
		_apply_shader_params(_mat_prev, SHOTS[_index], _prev_elapsed, 0.0)
		_mat_prev.set_shader_parameter("frame_mix", 0.0)

	_index = clampi(idx, 0, SHOTS.size() - 1)
	var shot: Dictionary = SHOTS[_index]
	_card_elapsed = 0.0
	_fade_in = 0.0
	_vo_done_elapsed = -1.0
	_target_bg = shot["bg"]

	_art_curr.texture = _get_texture(_index)
	_art_curr.modulate.a = 0.0
	_apply_shader_params(_mat_curr, shot, 0.0, 0.0)
	_mat_curr.set_shader_parameter("frame_mix", 0.0)
	_update_art_transform()

	# 预加载当前幕与下一幕的多帧动画并清理远端纹理缓存，控制显存占用
	_get_anim_frames(_index)
	if _index + 1 < SHOTS.size():
		_get_texture(_index + 1)
		_get_anim_frames(_index + 1)
	for cached_idx in _textures.keys():
		if abs(int(cached_idx) - _index) > 3:
			_textures.erase(cached_idx)
	for cached_idx in _anim_textures.keys():
		if abs(int(cached_idx) - _index) > 2:
			_anim_textures.erase(cached_idx)

	_prev_btn.disabled = (_index == 0)
	_prev_btn.modulate.a = 0.45 if _index == 0 else 1.0
	_refresh_next_button()
	_refresh_chapter_pills(int(shot["chapter_idx"]))
	_seed_particles(String(shot["fx"]))
	_apply_shot_text_and_voice(shot, true)
	_switch_intro_bgm(String(shot.get("bgm", "intro_voyage")))
	_timeline_canvas.queue_redraw()
	_art_fx.queue_redraw()

	if play_sfx:
		SfxManager.play(String(shot.get("sfx", "ui_click")), 0.03, -4.5)

func _apply_shot_text_and_voice(shot: Dictionary, restart_voice: bool) -> void:
	var en := _is_en()
	var ch_str := String(shot["chapter_en" if en else "chapter_zh"])
	var ti_str := String(shot["title_en" if en else "title_zh"])
	_chapter_label.text = "%s  ·  %s" % [ch_str, ti_str]
	_chapter_label.add_theme_color_override("font_color", shot["accent"])
	_counter_label.text = ("%02d / %d" if en else "镜头 %02d / %d") % [int(shot["id"]), SHOTS.size()]

	_full_text = String(shot["text_en" if en else "text_zh"])
	_body_label.text = _full_text
	_body_label.visible_characters = 0
	_reveal_chars = 0.0
	_vo_done_elapsed = -1.0

	if _voice_lang == "zh":
		_shot_target_dur = float(shot.get("dur_zh", 7.0)) + VO_POST_PAUSE
	elif _voice_lang == "en":
		_shot_target_dur = float(shot.get("dur_en", 7.0)) + VO_POST_PAUSE
	else:
		_shot_target_dur = float(shot.get("dur", 4.2))

	if not restart_voice:
		return
	_voice_player.stop()
	_voice_player.stream = null
	_voice_player.stream_paused = false
	if _is_headless or SfxManager.muted or _voice_lang == "off":
		return
	var vstream := _load_voice_stream(int(shot["id"]), _voice_lang)
	if vstream != null:
		_voice_player.stream = vstream
		var vgain := SfxManager.master_volume * maxf(0.55, SfxManager.sfx_volume)
		_voice_player.volume_db = -80.0 if vgain <= 0.005 else (-1.5 + linear_to_db(clampf(vgain, 0.005, 1.0)))
		_voice_player.play()
		_voice_player.stream_paused = not _auto_play

func _switch_intro_bgm(key: String) -> void:
	if _is_headless or SfxManager.muted or key.is_empty():
		return
	if key == _bgm_current_key and _bgm_players[_bgm_active_idx].playing:
		return
	var stream := _load_intro_bgm(key)
	if stream == null:
		return
	var next_idx := 1 - _bgm_active_idx
	_bgm_active_idx = next_idx
	_bgm_current_key = key
	var bp := _bgm_players[next_idx]
	bp.stream = stream
	_bgm_weights[next_idx] = 0.02
	bp.play()

func _tick_intro_bgm(delta: float) -> void:
	if _is_headless:
		return
	var bgm_gain := SfxManager.master_volume * SfxManager.bgm_volume
	var vo_speaking := _voice_player.playing and not _voice_player.stream_paused
	var duck := 0.52 if vo_speaking else 0.90
	if _closing:
		duck *= maxf(0.0, 1.0 - _close_timer / _close_dur)
	var step := delta / BGM_FADE_SEC
	for i in range(2):
		if i == _bgm_active_idx and not SfxManager.muted and bgm_gain > 0.005:
			_bgm_weights[i] = minf(1.0, _bgm_weights[i] + step)
		else:
			_bgm_weights[i] = maxf(0.0, _bgm_weights[i] - step)
			if _bgm_weights[i] <= 0.004 and _bgm_players[i].playing:
				_bgm_players[i].stop()
		var w := _bgm_weights[i]
		if SfxManager.muted or bgm_gain <= 0.005 or w <= 0.004:
			_bgm_players[i].volume_db = -80.0
		else:
			_bgm_players[i].volume_db = -10.0 + linear_to_db(clampf(bgm_gain * duck * w, 0.005, 1.0))

func _stop_all_intro_audio() -> void:
	if _voice_player != null:
		_voice_player.stop()
		_voice_player.stream = null
		_voice_player.stream_paused = false
	for i in range(_bgm_players.size()):
		_bgm_players[i].stop()
		_bgm_players[i].stream = null
		_bgm_weights[i] = 0.0
	_bgm_current_key = ""

func _refresh_chapter_pills(active_ch: int) -> void:
	for i in range(_ch_buttons.size()):
		var b := _ch_buttons[i]
		if i == active_ch:
			UIHelper.style_button(b, Color("#6b472b"), Color("#855936"))
			b.add_theme_color_override("font_color", Color("#ffe082"))
		else:
			UIHelper.style_button(b, Color("#35241e"), Color("#4d352c"))
			b.add_theme_color_override("font_color", Color("#cbb499"))

func _refresh_next_button() -> void:
	var en := _is_en()
	var is_last := (_index >= SHOTS.size() - 1)
	if is_last:
		if _replay_mode:
			_next_btn.text = "Return [Space]" if en else "返回画面 [空格]"
		else:
			_next_btn.text = "Begin Journey [Space]" if en else "踏上翠汐初岛 [空格]"
		UIHelper.style_button(_next_btn, Color("#2f6848"), Color("#438961"))
	else:
		_next_btn.text = "Next [Space / Click] →" if en else "下一幕 [空格 / 点击] →"
		UIHelper.style_button(_next_btn, Color("#5c3a25"), Color("#7d4f32"))

func _seed_particles(fx_kind: String) -> void:
	_particles.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4200 + _index * 97
	var dense := fx_kind in ["rain", "snow", "sand", "vortex", "boss_clash"]
	var count := 30 if dense else 18
	for _i in range(count):
		var vx := rng.randf_range(-14.0, 18.0)
		var vy := rng.randf_range(-12.0, 8.0)
		if fx_kind == "rain":
			vx = -28.0
			vy = rng.randf_range(240.0, 340.0)
		elif fx_kind == "snow":
			vx = rng.randf_range(-24.0, 10.0)
			vy = rng.randf_range(38.0, 68.0)
		elif fx_kind == "sand":
			vx = rng.randf_range(95.0, 160.0)
			vy = rng.randf_range(-12.0, 16.0)
		elif fx_kind in ["embers", "dream_sink"]:
			vy = rng.randf_range(-38.0, -14.0)
		_particles.append({
			"x": rng.randf_range(0.0, ART_W),
			"y": rng.randf_range(0.0, ART_H),
			"vx": vx,
			"vy": vy,
			"size": rng.randf_range(1.6, 3.8),
			"phase": rng.randf_range(0.0, TAU)
		})

func _on_card_clicked(ev: InputEvent) -> void:
	if not _active or _closing:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_advance_or_reveal(true)

func _on_timeline_clicked(ev: InputEvent) -> void:
	if not _active or _closing:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var w := maxf(1.0, _timeline_canvas.size.x)
		var target := clampi(int((ev.position.x / w) * float(SHOTS.size())), 0, SHOTS.size() - 1)
		SfxManager.play("ui_click")
		_show_card(target, true)

func _input(event: InputEvent) -> void:
	if not _active:
		return
	if _closing:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT, KEY_D:
				_advance_or_reveal(true)
				get_viewport().set_input_as_handled()
			KEY_LEFT, KEY_A:
				if _index > 0:
					SfxManager.play("ui_click")
					_show_card(_index - 1, false)
				get_viewport().set_input_as_handled()
			KEY_P:
				SfxManager.play("ui_click")
				toggle_auto_play()
				get_viewport().set_input_as_handled()
			KEY_L:
				SfxManager.play("ui_click")
				cycle_voice_lang()
				get_viewport().set_input_as_handled()
			KEY_R:
				SfxManager.play("ui_click")
				_show_card(0, true)
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				SfxManager.play("ui_click")
				_begin_finish()
				get_viewport().set_input_as_handled()

func _advance_or_reveal(manual: bool = true) -> void:
	if not _active or _closing:
		return
	if manual and _body_label.visible_characters >= 0 and _body_label.visible_characters < _full_text.length():
		_reveal_chars = float(_full_text.length())
		_body_label.visible_characters = -1
		SfxManager.play("ui_click", 0.04, -5.0)
		return
	if _index < SHOTS.size() - 1:
		_show_card(_index + 1, true)
	else:
		if manual:
			SfxManager.play("ui_click")
		_begin_finish()

func _begin_finish() -> void:
	if _closing:
		return
	_closing = true
	_close_timer = 0.0
	if _voice_player != null:
		_voice_player.stop()
	_curtain.visible = true
	var warm_exit := (not _replay_mode and _index == SHOTS.size() - 1)
	_curtain.color = Color(0.98, 0.94, 0.82, 0.0) if warm_exit else Color(0.05, 0.06, 0.09, 0.0)

func _process(delta: float) -> void:
	if not _active:
		return

	_backdrop.color = _backdrop.color.lerp(_target_bg, minf(1.0, delta * 3.5))
	_tick_intro_bgm(delta)

	if _closing:
		_close_timer += delta
		var t := clampf(_close_timer / _close_dur, 0.0, 1.0)
		_curtain.color.a = smoothstep(0.0, 1.0, t)
		_frame_panel.modulate.a = 1.0 - smoothstep(0.0, 0.85, t)
		if t >= 1.0:
			_active = false
			_closing = false
			visible = false
			mouse_filter = Control.MOUSE_FILTER_IGNORE
			_stop_all_intro_audio()
			SfxManager.bgm_suppressed = false
			_art_prev.texture = null
			_art_curr.texture = null
			_textures.clear()
			_anim_textures.clear()
			finished.emit()
			if _on_complete.is_valid():
				var cb := _on_complete
				_on_complete = Callable()
				cb.call()
		return

	var step_dt := delta if _auto_play else delta * 0.22
	_card_elapsed += step_dt
	_prev_elapsed += step_dt
	_fade_in = minf(1.0, _fade_in + delta / CROSSFADE_SEC)
	var alpha_in := smoothstep(0.0, 1.0, _fade_in)
	_art_curr.modulate.a = alpha_in
	if _art_prev.texture != null:
		_art_prev.modulate.a = 1.0 - alpha_in
		_mat_prev.set_shader_parameter("anim_time", _prev_elapsed)

	# 字幕打字机与旁白节奏匹配：在旁白完成前约 72% 时间内自然打完
	if _body_label.visible_characters >= 0:
		var type_span := maxf(1.4, (_shot_target_dur - VO_POST_PAUSE) * 0.72)
		var rate := maxf(12.0, float(_full_text.length()) / type_span)
		_reveal_chars += delta * rate
		var vis := int(_reveal_chars)
		if vis >= _full_text.length():
			_body_label.visible_characters = -1
		else:
			_body_label.visible_characters = vis

	var shot: Dictionary = SHOTS[_index]
	var clash := 0.0
	if int(shot.get("motion", 0)) == 7 and _card_elapsed > 0.25 and _card_elapsed < 1.15:
		clash = sin((_card_elapsed - 0.25) / 0.90 * PI)
	_apply_shader_params(_mat_curr, shot, _card_elapsed, clash)
	_apply_anim_sequence(_index, _card_elapsed)

	_update_art_transform()
	_tick_particles(delta)
	_art_fx.queue_redraw()

	if _auto_play:
		var ready_to_advance := false
		if _voice_lang != "off" and not _is_headless and not SfxManager.muted and _voice_player.stream != null:
			if not _voice_player.playing and _card_elapsed >= 1.2:
				if _vo_done_elapsed < 0.0:
					_vo_done_elapsed = _card_elapsed
				if _card_elapsed - _vo_done_elapsed >= VO_POST_PAUSE:
					ready_to_advance = true
			elif _card_elapsed >= _shot_target_dur + 1.8:
				ready_to_advance = true
		else:
			if _card_elapsed >= _shot_target_dur:
				ready_to_advance = true
		if ready_to_advance:
			_advance_or_reveal(false)

func _update_art_transform() -> void:
	var shot: Dictionary = SHOTS[_index]
	var dur: float = maxf(4.0, _shot_target_dur * 1.15)
	var progress := clampf(_card_elapsed / dur, 0.0, 1.0)
	var zoom := lerpf(1.045, 1.12, progress)
	# 战斗镜头开场短暂冲击放大 + 震屏
	var shake_mag: float = float(shot.get("shake", 0.0))
	var shake_off := Vector2.ZERO
	if shake_mag > 0.0 and _card_elapsed < 1.05:
		var decay := 1.0 - _card_elapsed / 1.05
		shake_off = Vector2(
			sin(_card_elapsed * 58.0) * shake_mag * decay,
			cos(_card_elapsed * 47.0 + 0.9) * shake_mag * 0.72 * decay
		)
		zoom += 0.025 * decay

	var p0: Vector2 = shot["pan_from"]
	var p1: Vector2 = shot["pan_to"]
	var pan := p0.lerp(p1, progress) + shake_off
	var scaled := Vector2(ART_W, ART_H) * zoom
	_art_curr.size = scaled
	_art_curr.position = (Vector2(ART_W, ART_H) - scaled) * 0.5 + pan

func _tick_particles(delta: float) -> void:
	var fx_kind: String = String(SHOTS[_index]["fx"])
	for p in _particles:
		if fx_kind == "vortex":
			var dx: float = float(p["x"]) - ART_W * 0.48
			var dy: float = float(p["y"]) - ART_H * 0.52
			var ang := atan2(dy, dx) + delta * 0.42
			var dist := maxf(18.0, Vector2(dx, dy).length() - delta * 11.0)
			p["x"] = ART_W * 0.48 + cos(ang) * dist
			p["y"] = ART_H * 0.52 + sin(ang) * dist
			if dist <= 22.0:
				p["x"] = fmod(float(p["x"]) + ART_W * 0.37, ART_W)
				p["y"] = fmod(float(p["y"]) + ART_H * 0.41, ART_H)
		else:
			p["x"] = wrapf(float(p["x"]) + float(p["vx"]) * delta, -8.0, ART_W + 8.0)
			p["y"] = wrapf(float(p["y"]) + float(p["vy"]) * delta, -8.0, ART_H + 8.0)

func _draw_art_fx() -> void:
	var shot: Dictionary = SHOTS[_index]
	var fx_kind: String = String(shot["fx"])

	# 1. 晨光 / 绿洲流动体积光束（God Rays）
	if fx_kind == "dawn":
		for r in range(3):
			var shift := sin(_card_elapsed * 0.55 + float(r) * 1.9) * 32.0
			var x0 := 110.0 + float(r) * 185.0 + shift
			var ray_a := 0.055 + 0.03 * sin(_card_elapsed * 1.1 + float(r))
			var pts := PackedVector2Array([
				Vector2(x0, 0.0), Vector2(x0 + 54.0, 0.0),
				Vector2(x0 + 185.0, ART_H), Vector2(x0 + 100.0, ART_H)
			])
			_art_fx.draw_colored_polygon(pts, Color(1.0, 0.95, 0.72, ray_a))

	# 2. 环境微粒
	for p in _particles:
		var pulse := 0.42 + 0.58 * sin(_card_elapsed * 2.8 + float(p["phase"]))
		var pos := Vector2(float(p["x"]), float(p["y"]))
		var sz := float(p["size"])
		if fx_kind == "rain":
			_art_fx.draw_line(pos, pos + Vector2(-3.5, 13.0), Color(0.70, 0.86, 1.0, 0.38 * pulse), 1.3)
			continue
		var col := Color(1.0, 0.95, 0.82, 0.38 * pulse)
		match fx_kind:
			"harbor":
				col = Color(0.72, 0.86, 1.0, 0.28 * pulse)
			"vortex", "violet_mist", "battle_violet":
				col = Color(0.84, 0.58, 1.0, 0.62 * pulse)
			"boss_clash":
				col = Color(1.0, 0.76, 0.36, 0.68 * pulse) if float(p["phase"]) > PI else Color(0.82, 0.50, 1.0, 0.68 * pulse)
			"battle_gold", "embers":
				col = Color(1.0, 0.78, 0.35, 0.62 * pulse)
			"spores":
				col = Color(0.45, 1.0, 0.86, 0.58 * pulse)
			"sand":
				col = Color(1.0, 0.88, 0.58, 0.46 * pulse)
			"snow":
				col = Color(0.92, 0.97, 1.0, 0.76 * pulse)
			"shatter", "dream_sink":
				col = Color(1.0, 0.96, 0.76, 0.60 * pulse)
		_art_fx.draw_circle(pos, sz * 0.75, col)

	# 3. 战斗斩击光弧与冲击环
	if int(shot.get("motion", 0)) == 7 and _card_elapsed > 0.22 and _card_elapsed < 1.10:
		var prog := (_card_elapsed - 0.22) / 0.88
		var fpos: Vector2 = shot.get("focal", Vector2(0.5, 0.5)) * Vector2(ART_W, ART_H)
		var ring_r := lerpf(16.0, 165.0, prog)
		var ring_a := (1.0 - prog) * 0.52
		var ring_col := Color(0.78, 0.52, 1.0, ring_a) if fx_kind == "battle_violet" else Color(1.0, 0.84, 0.42, ring_a)
		_art_fx.draw_arc(fpos, ring_r, 0.0, TAU, 36, ring_col, 2.5)
		if prog < 0.55:
			var sp := prog / 0.55
			var s_a := sin(sp * PI) * 0.72
			var p_start := fpos + Vector2(-95.0, 62.0)
			var p_end := p_start.lerp(fpos + Vector2(95.0, -68.0), sp)
			_art_fx.draw_line(p_start, p_end, Color(1.0, 0.96, 0.80, s_a), 4.0)

	# 4. 紫电与恶魔对决爆闪
	if fx_kind in ["vortex", "boss_clash"]:
		var flash := 0.0
		if _card_elapsed > 0.26 and _card_elapsed < 0.62:
			flash = sin((_card_elapsed - 0.26) / 0.36 * PI) * 0.26
		elif _card_elapsed > 3.6 and _card_elapsed < 3.92:
			flash = sin((_card_elapsed - 3.6) / 0.32 * PI) * 0.14
		if flash > 0.005:
			var fcol := Color(1.0, 0.86, 0.62, flash) if fx_kind == "boss_clash" else Color(0.82, 0.56, 1.0, flash)
			_art_fx.draw_rect(Rect2(Vector2.ZERO, Vector2(ART_W, ART_H)), fcol)

	# 5. 第 24 幕晨光碎梦白光扩散
	if fx_kind == "shatter" and _card_elapsed < 1.1:
		var sf := (1.0 - _card_elapsed / 1.1) * 0.56
		_art_fx.draw_rect(Rect2(Vector2.ZERO, Vector2(ART_W, ART_H)), Color(1.0, 0.98, 0.90, sf))

	# 6. 远空滑翔海鸥
	if fx_kind == "horizon":
		for b in range(3):
			var bx := wrapf(120.0 + float(b) * 195.0 + _card_elapsed * (16.0 + float(b) * 3.0), -24.0, ART_W + 24.0)
			var by := 62.0 + float(b) * 18.0 + sin(_card_elapsed * 1.8 + float(b)) * 4.0
			var wing := 3.2 + sin(_card_elapsed * 5.2 + float(b) * 1.7) * 2.0
			var bcol := Color(1.0, 0.99, 0.94, 0.78)
			_art_fx.draw_line(Vector2(bx - 5.5, by - wing), Vector2(bx, by), bcol, 1.5)
			_art_fx.draw_line(Vector2(bx, by), Vector2(bx + 5.5, by - wing), bcol, 1.5)

	# 7. 底部自动连播进度条 / 暂停角标
	if _auto_play:
		var pct := clampf(_card_elapsed / maxf(0.1, _shot_target_dur), 0.0, 1.0)
		_art_fx.draw_rect(Rect2(Vector2(0.0, ART_H - 4.0), Vector2(ART_W, 4.0)), Color(0.04, 0.03, 0.04, 0.55))
		_art_fx.draw_rect(Rect2(Vector2(0.0, ART_H - 4.0), Vector2(ART_W * pct, 4.0)), Color("#ffe082"))
	else:
		var badge := Rect2(Vector2(10.0, 10.0), Vector2(188.0, 24.0))
		_art_fx.draw_rect(badge, Color(0.08, 0.06, 0.07, 0.78))
		_art_fx.draw_rect(badge, Color("#e8b25d"), false, 1.0)
		var ptxt := "Paused [Press P]" if _is_en() else "已暂停 [按 P 继续连播]"
		_art_fx.draw_string(ThemeDB.fallback_font, Vector2(20.0, 26.0), ptxt, HORIZONTAL_ALIGNMENT_LEFT, 174, 12, Color("#ffe082"))

	# 画框细金内描边
	_art_fx.draw_rect(Rect2(Vector2(1.0, 1.0), Vector2(ART_W - 2.0, ART_H - 2.0)), Color(0.95, 0.78, 0.45, 0.58), false, 2.0)

func _draw_timeline() -> void:
	var sz := _timeline_canvas.size
	var count := SHOTS.size()
	if count <= 0 or sz.x <= 4.0:
		return
	var seg_w := sz.x / float(count)
	var cy := sz.y * 0.5
	for i in range(count):
		var x0 := float(i) * seg_w + 1.0
		var w := maxf(2.0, seg_w - 2.5)
		if i == _index:
			_timeline_canvas.draw_rect(Rect2(Vector2(x0, cy - 5.0), Vector2(w, 10.0)), Color("#ffe082"))
		elif i < _index:
			_timeline_canvas.draw_rect(Rect2(Vector2(x0, cy - 3.0), Vector2(w, 6.0)), Color("#b8894a"))
		else:
			_timeline_canvas.draw_rect(Rect2(Vector2(x0, cy - 3.0), Vector2(w, 6.0)), Color("#594137"))
