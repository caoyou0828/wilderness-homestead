class_name IntroCards
extends Control
## 开局 27 幕「预知大梦 × 绿洲梦醒」序章微电影播放器：
## 1. 新建存档开场自动连播，标题界面「序章预览」与暂停菜单「重温序章」随时可重看
## 2. 双图层交叉淡入淡出 + 缓慢推镜（Ken Burns）+ 15 种分幕前景粒子/雷光/海鸥特效
## 3. 自动连播微电影模式（P 键暂停/继续）+ 6 章节快捷跳转 + 27 幕进度条 + 懒加载控显存
## 4. 点击画框/按空格立即补全本幕字幕或切下一幕，随时按 Esc 跳过序章直入翠汐初岛

signal finished()

const CHAPTERS := [
	{"idx": 0, "name": "一·海难", "start": 0},
	{"idx": 1, "name": "二·安家", "start": 5},
	{"idx": 2, "name": "三·群岛战", "start": 9},
	{"idx": 3, "name": "四·亡灵岛", "start": 16},
	{"idx": 4, "name": "五·梦醒", "start": 23},
	{"idx": 5, "name": "六·启程", "start": 25},
]

const SHOTS := [
	# 第一章 · 离港与海难（现实起点）
	{
		"id": 1, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "霓虹倦夜",
		"image": "res://assets/intro/shot_01.png",
		"bg": Color("#111826"), "accent": Color("#90caf9"), "fx": "rain", "sfx": "intro_turn", "dur": 4.2,
		"pan_from": Vector2(-12.0, 0.0), "pan_to": Vector2(12.0, -5.0),
		"text": "厌倦了永不熄灯的城市，你在雨夜里买下一张去往远海的单程船票。"
	},
	{
		"id": 2, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "驶离海港",
		"image": "res://assets/intro/shot_02.png",
		"bg": Color("#141b29"), "accent": Color("#90caf9"), "fx": "harbor", "sfx": "intro_turn", "dur": 3.8,
		"pan_from": Vector2(12.0, 0.0), "pan_to": Vector2(-14.0, -4.0),
		"text": "黄昏的客船缓缓驶离海港，喧嚣的霓虹终于缩成天际一点微光。"
	},
	{
		"id": 3, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "无风死海",
		"image": "res://assets/intro/shot_03.png",
		"bg": Color("#161029"), "accent": Color("#ce93d8"), "fx": "violet_mist", "sfx": "intro_ominous", "dur": 4.2,
		"pan_from": Vector2(-8.0, 4.0), "pan_to": Vector2(11.0, -5.0),
		"text": "第三夜，风忽然停了。暗紫色的海雾漫上甲板，手中罗盘疯狂打转。"
	},
	{
		"id": 4, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "紫汐漩涡",
		"image": "res://assets/intro/shot_04.png",
		"bg": Color("#170c26"), "accent": Color("#e0a3ff"), "fx": "vortex", "sfx": "intro_storm", "dur": 4.0,
		"pan_from": Vector2(10.0, 5.0), "pan_to": Vector2(-12.0, -6.0),
		"text": "海面骤然裂开不属于任何海图的紫雾漩涡——船体折断，你紧抱浮木坠入惊涛。"
	},
	{
		"id": 5, "chapter_idx": 0, "chapter": "第一章 · 离港与海难", "title": "坠入深眠",
		"image": "res://assets/intro/shot_05.png",
		"bg": Color("#121029"), "accent": Color("#ffd580"), "fx": "dream_sink", "sfx": "intro_dawn", "dur": 4.4,
		"pan_from": Vector2(0.0, -9.0), "pan_to": Vector2(0.0, 9.0),
		"text": "冰冷的海水淹没了意识，可深海之下却涌起暖金色的微光——你坠入了一场漫长的梦。"
	},
	# 第二章 · 梦中荒岛安家
	{
		"id": 6, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "梦中绿洲",
		"image": "res://assets/intro/shot_06.png",
		"bg": Color("#211926"), "accent": Color("#d8b4fe"), "fx": "dawn", "sfx": "intro_chime", "dur": 4.2,
		"pan_from": Vector2(-13.0, 3.0), "pan_to": Vector2(13.0, -4.0),
		"text": "梦里，潮水把你送上了一座翠绿海岸——岸坡边竟立着一座紫雾萦绕、挂着风铃与幽灯的奇异无人商亭。"
	},
	{
		"id": 7, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "耕作与炊烟",
		"image": "res://assets/intro/shot_07.png",
		"bg": Color("#242214"), "accent": Color("#ffe082"), "fx": "dawn", "sfx": "intro_turn", "dur": 3.6,
		"pan_from": Vector2(11.0, 3.0), "pan_to": Vector2(-11.0, -3.0),
		"text": "你学会了开垦播种、灌溉丰收，在石灶铁锅的热气里，用一饭一蔬安顿身心。"
	},
	{
		"id": 8, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "牧场与炉火",
		"image": "res://assets/intro/shot_08.png",
		"bg": Color("#1c1521"), "accent": Color("#ffbe6b"), "fx": "embers", "sfx": "intro_dawn", "dur": 3.8,
		"pan_from": Vector2(-10.0, 3.0), "pan_to": Vector2(10.0, -3.0),
		"text": "木屋亮起暖灯，牧场牛羊成群；庭院的篝火温柔守夜，将紫雾暗影挡在林外。"
	},
	{
		"id": 9, "chapter_idx": 1, "chapter": "第二章 · 梦中荒岛安家", "title": "修船出海",
		"image": "res://assets/intro/shot_09.png",
		"bg": Color("#152530"), "accent": Color("#80deea"), "fx": "horizon", "sfx": "intro_dawn", "dur": 3.8,
		"pan_from": Vector2(-11.0, 2.0), "pan_to": Vector2(13.0, -3.0),
		"text": "直到你亲手修好了海边码头与帆船，升起白帆冲向迷雾——你想回家。"
	},
	# 第三章 · 梦中群岛激战与火山/天岛远景彩蛋
	{
		"id": 10, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "冲破雾墙",
		"image": "res://assets/intro/shot_10.png",
		"bg": Color("#122633"), "accent": Color("#a5d6a7"), "fx": "horizon", "sfx": "intro_triumph", "dur": 4.4,
		"pan_from": Vector2(0.0, 6.0), "pan_to": Vector2(0.0, -8.0),
		"text": "劈开雾墙的瞬间，一整片奇幻群岛铺展眼前——极远处，甚至浮着火山与云端天岛的剪影！"
	},
	{
		"id": 11, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "炽沙遗屿",
		"image": "res://assets/intro/shot_11.png",
		"bg": Color("#2b1e12"), "accent": Color("#ffcc80"), "fx": "sand", "sfx": "intro_turn", "dur": 3.4,
		"pan_from": Vector2(-12.0, 3.0), "pan_to": Vector2(12.0, -3.0),
		"text": "向南踏入炽热沙海与古老神庙，远海那座冒烟的熔岩火山在热浪中若隐若现。"
	},
	{
		"id": 12, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "沙海交锋",
		"image": "res://assets/intro/shot_12.png",
		"bg": Color("#2e1c0e"), "accent": Color("#ffd54f"), "fx": "battle_gold", "sfx": "intro_clash", "dur": 3.2,
		"pan_from": Vector2(-14.0, 0.0), "pan_to": Vector2(14.0, -3.0),
		"text": "面对苏醒的沙岩魔像与巨蝎，你孤身挥剑，劈开漫天黄沙！"
	},
	{
		"id": 13, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "霜冠雪岭",
		"image": "res://assets/intro/shot_13.png",
		"bg": Color("#111b2b"), "accent": Color("#80d8ff"), "fx": "snow", "sfx": "intro_chime", "dur": 3.6,
		"pan_from": Vector2(11.0, 4.0), "pan_to": Vector2(-11.0, -5.0),
		"text": "向北破冰登峰，极光与温泉之间，高空云端静静悬着一座神秘的天空浮岛。"
	},
	{
		"id": 14, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "冰崖死斗",
		"image": "res://assets/intro/shot_14.png",
		"bg": Color("#0e1a29"), "accent": Color("#84ffff"), "fx": "snow", "sfx": "intro_clash", "dur": 3.2,
		"pan_from": Vector2(13.0, 0.0), "pan_to": Vector2(-13.0, -3.0),
		"text": "绝壁暴雪之中，你闪身避开霜甲巨兽的冰拳重击，孤身迎战严寒。"
	},
	{
		"id": 15, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "沉船泽国",
		"image": "res://assets/intro/shot_15.png",
		"bg": Color("#0e211c"), "accent": Color("#64ffda"), "fx": "spores", "sfx": "intro_ominous", "dur": 3.4,
		"pan_from": Vector2(-10.0, 4.0), "pan_to": Vector2(10.0, -4.0),
		"text": "向东潜入无数失事巨船堆积而成的荧光泽国，一盏暖灯照开毒瘴。"
	},
	{
		"id": 16, "chapter_idx": 2, "chapter": "第三章 · 梦中群岛激战", "title": "泽国突围",
		"image": "res://assets/intro/shot_16.png",
		"bg": Color("#0f241a"), "accent": Color("#ffb74d"), "fx": "battle_gold", "sfx": "intro_clash", "dur": 3.2,
		"pan_from": Vector2(-13.0, 2.0), "pan_to": Vector2(13.0, -3.0),
		"text": "沉船甲板之上，你以烈焰剑芒斩断沼泽海怪的触须，拼齐通往终点的海图！"
	},
	# 第四章 · 亡灵之园与终局决战
	{
		"id": 17, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "亡灵之园·海岸全景",
		"image": "res://assets/intro/shot_17.png",
		"bg": Color("#180f26"), "accent": Color("#ce93d8"), "fx": "violet_mist", "sfx": "intro_ominous", "dur": 4.2,
		"pan_from": Vector2(-11.0, 4.0), "pan_to": Vector2(11.0, -5.0),
		"text": "航路的尽头，是疆域庞大的亡灵之园——幽灵飘荡、骷髅与僵兵列阵，远海映着火山与天岛微光。"
	},
	{
		"id": 18, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "驰骋亡灵荒原",
		"image": "res://assets/intro/shot_18.png",
		"bg": Color("#1a0e29"), "accent": Color("#80d8ff"), "fx": "battle_violet", "sfx": "intro_clash", "dur": 3.8,
		"pan_from": Vector2(-15.0, 1.0), "pan_to": Vector2(15.0, -1.0),
		"text": "你驯服并跨上燃着幽蓝魂火的亡灵战马，孤身纵剑冲破亡灵战象、骷髅骑士与僵兵大军！"
	},
	{
		"id": 19, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "幽灵古堡与巨魔",
		"image": "res://assets/intro/shot_19.png",
		"bg": Color("#171126"), "accent": Color("#ffb74d"), "fx": "battle_gold", "sfx": "intro_clash", "dur": 3.4,
		"pan_from": Vector2(13.0, 3.0), "pan_to": Vector2(-13.0, -3.0),
		"text": "杀入幽灵盘旋的苍白古堡，在亡灵巨魔崩碎石柱的重击下灵巧反击！"
	},
	{
		"id": 20, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "驾驭紫云骨龙",
		"image": "res://assets/intro/shot_20.png",
		"bg": Color("#160d2b"), "accent": Color("#b388ff"), "fx": "vortex", "sfx": "intro_storm", "dur": 4.0,
		"pan_from": Vector2(-14.0, 5.0), "pan_to": Vector2(14.0, -5.0),
		"text": "高空雷云之间，你驾驭翼展遮天的远古骨龙乘风破浪，直扑归乡大灯塔之巅！"
	},
	{
		"id": 21, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "亡灵君主·恶魔形态",
		"image": "res://assets/intro/shot_21.png",
		"bg": Color("#1a0a24"), "accent": Color("#ffab40"), "fx": "boss_clash", "sfx": "intro_boss", "dur": 4.6,
		"pan_from": Vector2(-8.0, 3.0), "pan_to": Vector2(10.0, -3.0),
		"text": "王座广场上，化作恶魔之姿的亡灵君主展开蔽天黑翼——你燃起人间烟火的剑芒，与之一战定乾坤！"
	},
	{
		"id": 22, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "重燃归乡灯塔",
		"image": "res://assets/intro/shot_22.png",
		"bg": Color("#1b1626"), "accent": Color("#ffe082"), "fx": "dawn", "sfx": "intro_triumph", "dur": 4.2,
		"pan_from": Vector2(6.0, 5.0), "pan_to": Vector2(-8.0, -5.0),
		"text": "恶魔君主碎作漫天温柔紫星，百年大灯塔重燃金光，一举劈开紫雾风暴！"
	},
	{
		"id": 23, "chapter_idx": 3, "chapter": "第四章 · 亡灵之园与终局决战", "title": "乘风归乡",
		"image": "res://assets/intro/shot_23.png",
		"bg": Color("#261d17"), "accent": Color("#ffcc80"), "fx": "dawn", "sfx": "intro_dawn", "dur": 4.2,
		"pan_from": Vector2(-10.0, 2.0), "pan_to": Vector2(11.0, -3.0),
		"text": "历经千帆，帆船沐浴夕阳驶向熟悉的灯火港湾——“终于……回家了。”"
	},
	# 第五章 · 梦醒反转
	{
		"id": 24, "chapter_idx": 4, "chapter": "第五章 · 梦醒时刻", "title": "晨光碎梦",
		"image": "res://assets/intro/shot_24.png",
		"bg": Color("#2b271e"), "accent": Color("#fff59d"), "fx": "shatter", "sfx": "intro_shatter", "dur": 4.2,
		"pan_from": Vector2(0.0, 0.0), "pan_to": Vector2(0.0, -6.0),
		"text": "然而，港湾的温暖灯火却在刺眼的晨光中缓缓碎裂，化作耳畔轻柔的拍岸潮声……"
	},
	{
		"id": 25, "chapter_idx": 4, "chapter": "第五章 · 梦醒时刻", "title": "海边沙滩初醒",
		"image": "res://assets/intro/shot_25.png",
		"bg": Color("#1a2422"), "accent": Color("#ffe082"), "fx": "horizon", "sfx": "intro_turn", "dur": 4.4,
		"pan_from": Vector2(-10.0, 3.0), "pan_to": Vector2(10.0, -3.0),
		"text": "只有海浪轻拍脚踝。你在陌生海滩上浑身湿透地撑起身子——原来，那全是一场梦。"
	},
	# 第六章 · 真正的探险开始
	{
		"id": 26, "chapter_idx": 5, "chapter": "第六章 · 真正的探险开始", "title": "似曾相识的孤岛",
		"image": "res://assets/intro/shot_26.png",
		"bg": Color("#1e1a26"), "accent": Color("#d8b4fe"), "fx": "dawn", "sfx": "intro_chime", "dur": 4.6,
		"pan_from": Vector2(-11.0, 3.0), "pan_to": Vector2(11.0, -3.0),
		"text": "可当你顺着海岸抬起头，溪流草坡旁那座萦绕着暗紫雾气的风铃商亭……竟与梦里一模一样！"
	},
	{
		"id": 27, "chapter_idx": 5, "chapter": "第六章 · 真正的探险开始", "title": "真正的启程",
		"image": "res://assets/intro/shot_27.png",
		"bg": Color("#14242e"), "accent": Color("#ffe082"), "fx": "horizon", "sfx": "intro_triumph", "dur": 5.0,
		"pan_from": Vector2(0.0, 5.0), "pan_to": Vector2(0.0, -7.0),
		"text": "望着岸边破败的旧码头与深不见底的雾海，你握紧行囊——如果梦是真的，那就亲手开启真正的探险吧！"
	},
]

const ART_W := 768.0
const ART_H := 432.0
const CHARS_PER_SEC := 32.0
const CROSSFADE_SEC := 0.58

var _active: bool = false
var _closing: bool = false
var _replay_mode: bool = false
var _auto_play: bool = true
var _on_complete: Callable

var _index: int = 0
var _card_elapsed: float = 0.0
var _fade_in: float = 0.0
var _close_timer: float = 0.0
var _close_dur: float = 0.55
var _reveal_chars: float = 0.0
var _full_text: String = ""
var _textures: Dictionary = {} # int idx -> Texture2D (lazy loaded, cleared on finish)
var _particles: Array = []

var _backdrop: ColorRect
var _target_bg: Color = Color("#111826")
var _frame_panel: PanelContainer
var _chapter_label: Label
var _counter_label: Label
var _auto_btn: Button
var _skip_btn: Button
var _ch_buttons: Array[Button] = []
var _art_clip: Control
var _art_prev: TextureRect
var _art_curr: TextureRect
var _art_fx: Control
var _body_label: Label
var _prev_btn: Button
var _next_btn: Button
var _timeline_canvas: Control
var _curtain: ColorRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()

func is_active() -> bool:
	return _active

func play(on_complete: Callable = Callable(), is_replay: bool = false) -> void:
	_on_complete = on_complete
	_replay_mode = is_replay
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

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color("#111826")
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_frame_panel = PanelContainer.new()
	_frame_panel.custom_minimum_size = Vector2(820, 646)
	var frame_style := UIHelper.make_panel_style(Color(0.18, 0.11, 0.10, 0.96), Color("#e8b25d"), 8)
	frame_style.set_content_margin_all(14)
	_frame_panel.add_theme_stylebox_override("panel", frame_style)
	center.add_child(_frame_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_frame_panel.add_child(vbox)

	# 顶部栏：章节与镜头名 + 编号 + 自动连播开关 + 重播 + 跳过
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	_chapter_label = Label.new()
	_chapter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapter_label.add_theme_font_size_override("font_size", 16)
	_chapter_label.add_theme_color_override("font_color", Color("#ffe082"))
	header.add_child(_chapter_label)

	_counter_label = Label.new()
	_counter_label.add_theme_font_size_override("font_size", 12)
	_counter_label.add_theme_color_override("font_color", Color("#d9c3a3"))
	header.add_child(_counter_label)

	_auto_btn = Button.new()
	_auto_btn.focus_mode = Control.FOCUS_NONE
	_auto_btn.custom_minimum_size = Vector2(130, 28)
	_auto_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		toggle_auto_play()
	)
	header.add_child(_auto_btn)

	var replay_btn := Button.new()
	replay_btn.text = "重播 [R]"
	replay_btn.focus_mode = Control.FOCUS_NONE
	replay_btn.custom_minimum_size = Vector2(76, 28)
	UIHelper.style_button(replay_btn, Color("#3a2b25"), Color("#543d33"))
	replay_btn.pressed.connect(func():
		SfxManager.play("ui_click")
		_show_card(0, true)
	)
	header.add_child(replay_btn)

	_skip_btn = Button.new()
	_skip_btn.text = "跳过序章 [Esc]"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.custom_minimum_size = Vector2(118, 28)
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
		cb.text = String(ch["name"])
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

	# 16:9 双图层交叉淡入淡出像素绘本视口
	var art_holder := CenterContainer.new()
	vbox.add_child(art_holder)

	_art_clip = Control.new()
	_art_clip.custom_minimum_size = Vector2(ART_W, ART_H)
	_art_clip.clip_contents = true
	_art_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	_art_clip.gui_input.connect(_on_card_clicked)
	art_holder.add_child(_art_clip)

	_art_prev = TextureRect.new()
	_art_prev.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_art_prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_prev.size = Vector2(ART_W, ART_H)
	_art_prev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_clip.add_child(_art_prev)

	_art_curr = TextureRect.new()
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

	# 底部字幕区
	var text_box := PanelContainer.new()
	text_box.custom_minimum_size = Vector2(ART_W, 66)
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
	_prev_btn.text = "← 上一幕"
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.custom_minimum_size = Vector2(102, 34)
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
	_next_btn.custom_minimum_size = Vector2(194, 34)
	_next_btn.pressed.connect(func(): _advance_or_reveal(true))
	footer.add_child(_next_btn)

	# 退出淡出幕布
	_curtain = ColorRect.new()
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color(0.05, 0.06, 0.09, 0.0)
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)

func toggle_auto_play() -> void:
	_auto_play = not _auto_play
	_refresh_auto_button()
	_art_fx.queue_redraw()

func _refresh_auto_button() -> void:
	if _auto_play:
		_auto_btn.text = "自动连播：开 [P]"
		UIHelper.style_button(_auto_btn, Color("#2f6848"), Color("#438961"))
	else:
		_auto_btn.text = "自动连播：停 [P]"
		UIHelper.style_button(_auto_btn, Color("#5c3a25"), Color("#7d4f32"))

func _show_card(idx: int, play_sfx: bool = true) -> void:
	# 保留当前画作到 _art_prev 做平滑交叉淡入淡出
	if _art_curr.texture != null:
		_art_prev.texture = _art_curr.texture
		_art_prev.size = _art_curr.size
		_art_prev.position = _art_curr.position
		_art_prev.modulate.a = _art_curr.modulate.a

	_index = clampi(idx, 0, SHOTS.size() - 1)
	var shot: Dictionary = SHOTS[_index]
	_card_elapsed = 0.0
	_fade_in = 0.0
	_target_bg = shot["bg"]
	_full_text = String(shot["text"])
	_reveal_chars = 0.0

	_chapter_label.text = "%s  ·  %s" % [String(shot["chapter"]), String(shot["title"])]
	_chapter_label.add_theme_color_override("font_color", shot["accent"])
	_counter_label.text = "镜头 %02d / %d" % [int(shot["id"]), SHOTS.size()]
	_body_label.text = _full_text
	_body_label.visible_characters = 0

	_art_curr.texture = _get_texture(_index)
	_art_curr.modulate.a = 0.0
	_update_art_transform()
	# 预加载下一幕并及时清理较远幕的纹理缓存，避免常驻显存过高
	if _index + 1 < SHOTS.size():
		_get_texture(_index + 1)
	for cached_idx in _textures.keys():
		if abs(int(cached_idx) - _index) > 3:
			_textures.erase(cached_idx)

	_prev_btn.disabled = (_index == 0)
	_prev_btn.modulate.a = 0.45 if _index == 0 else 1.0
	_refresh_next_button()
	_refresh_chapter_pills(int(shot["chapter_idx"]))
	_seed_particles(String(shot["fx"]))
	_timeline_canvas.queue_redraw()
	_art_fx.queue_redraw()

	# 音乐调度：海难(0-4)、梦中群岛与亡灵决战(10-20)、梦醒前(23-24)静默衬托音效，
	# 梦中绿洲安家(5-9)、重燃灯塔归乡(21-22)、现实绿洲启程(25-26)让柔和轻音乐自然渐入
	var want_bgm := (_index >= 5 and _index <= 9) or (_index == 21 or _index == 22) or (_index >= 25)
	SfxManager.bgm_suppressed = not want_bgm

	if play_sfx:
		SfxManager.play(String(shot.get("sfx", "ui_click")), 0.03, -2.5)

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
	var is_last := (_index >= SHOTS.size() - 1)
	if is_last:
		_next_btn.text = ("返回画面 [空格]" if _replay_mode else "踏上翠汐初岛 [空格]")
		UIHelper.style_button(_next_btn, Color("#2f6848"), Color("#438961"))
	else:
		_next_btn.text = "下一幕 [空格 / 点击] →"
		UIHelper.style_button(_next_btn, Color("#5c3a25"), Color("#7d4f32"))

func _seed_particles(fx_kind: String) -> void:
	_particles.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4200 + _index * 97
	var dense := fx_kind in ["rain", "snow", "sand", "vortex", "boss_clash"]
	var count := 28 if dense else 16
	for _i in range(count):
		var vx := rng.randf_range(-14.0, 18.0)
		var vy := rng.randf_range(-12.0, 8.0)
		if fx_kind == "rain":
			vx = -26.0
			vy = rng.randf_range(220.0, 320.0)
		elif fx_kind == "snow":
			vx = rng.randf_range(-20.0, 8.0)
			vy = rng.randf_range(34.0, 62.0)
		elif fx_kind == "sand":
			vx = rng.randf_range(80.0, 140.0)
			vy = rng.randf_range(-10.0, 14.0)
		elif fx_kind in ["embers", "dream_sink"]:
			vy = rng.randf_range(-34.0, -14.0)
		_particles.append({
			"x": rng.randf_range(0.0, ART_W),
			"y": rng.randf_range(0.0, ART_H),
			"vx": vx,
			"vy": vy,
			"size": rng.randf_range(1.6, 3.6),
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
	_curtain.visible = true
	var warm_exit := (not _replay_mode and _index == SHOTS.size() - 1)
	_curtain.color = Color(0.98, 0.94, 0.82, 0.0) if warm_exit else Color(0.05, 0.06, 0.09, 0.0)

func _process(delta: float) -> void:
	if not _active:
		return

	_backdrop.color = _backdrop.color.lerp(_target_bg, minf(1.0, delta * 3.5))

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
			SfxManager.bgm_suppressed = false
			_art_prev.texture = null
			_art_curr.texture = null
			_textures.clear()
			finished.emit()
			if _on_complete.is_valid():
				var cb := _on_complete
				_on_complete = Callable()
				cb.call()
		return

	var step_dt := delta if _auto_play else delta * 0.22
	_card_elapsed += step_dt
	_fade_in = minf(1.0, _fade_in + delta / CROSSFADE_SEC)
	var alpha_in := smoothstep(0.0, 1.0, _fade_in)
	_art_curr.modulate.a = alpha_in
	if _art_prev.texture != null:
		_art_prev.modulate.a = 1.0 - alpha_in

	if _body_label.visible_characters >= 0:
		_reveal_chars += delta * CHARS_PER_SEC
		var vis := int(_reveal_chars)
		if vis >= _full_text.length():
			_body_label.visible_characters = -1
		else:
			_body_label.visible_characters = vis

	_update_art_transform()
	_tick_particles(delta)
	_art_fx.queue_redraw()

	if _auto_play:
		var dur: float = float(SHOTS[_index]["dur"])
		if _card_elapsed >= dur:
			_advance_or_reveal(false)

func _update_art_transform() -> void:
	var shot: Dictionary = SHOTS[_index]
	var dur: float = maxf(3.6, float(shot["dur"]) * 1.35)
	var progress := clampf(_card_elapsed / dur, 0.0, 1.0)
	var zoom := lerpf(1.04, 1.11, progress)
	var p0: Vector2 = shot["pan_from"]
	var p1: Vector2 = shot["pan_to"]
	var pan := p0.lerp(p1, progress)
	var scaled := Vector2(ART_W, ART_H) * zoom
	_art_curr.size = scaled
	_art_curr.position = (Vector2(ART_W, ART_H) - scaled) * 0.5 + pan

func _tick_particles(delta: float) -> void:
	var fx_kind: String = String(SHOTS[_index]["fx"])
	for p in _particles:
		if fx_kind == "vortex":
			var dx: float = float(p["x"]) - ART_W * 0.48
			var dy: float = float(p["y"]) - ART_H * 0.52
			var ang := atan2(dy, dx) + delta * 0.35
			var dist := maxf(18.0, Vector2(dx, dy).length() - delta * 9.0)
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

	for p in _particles:
		var pulse := 0.42 + 0.58 * sin(_card_elapsed * 2.8 + float(p["phase"]))
		var pos := Vector2(float(p["x"]), float(p["y"]))
		var sz := float(p["size"])
		if fx_kind == "rain":
			_art_fx.draw_line(pos, pos + Vector2(-3.0, 11.0), Color(0.68, 0.84, 0.98, 0.36 * pulse), 1.2)
			continue
		var col := Color(1.0, 0.95, 0.82, 0.38 * pulse)
		match fx_kind:
			"harbor":
				col = Color(0.72, 0.86, 1.0, 0.28 * pulse)
			"vortex", "violet_mist", "battle_violet":
				col = Color(0.84, 0.58, 1.0, 0.58 * pulse)
			"boss_clash":
				col = Color(1.0, 0.76, 0.36, 0.62 * pulse) if float(p["phase"]) > PI else Color(0.82, 0.50, 1.0, 0.62 * pulse)
			"battle_gold", "embers":
				col = Color(1.0, 0.78, 0.35, 0.58 * pulse)
			"spores":
				col = Color(0.45, 1.0, 0.86, 0.56 * pulse)
			"sand":
				col = Color(1.0, 0.88, 0.58, 0.42 * pulse)
			"snow":
				col = Color(0.92, 0.97, 1.0, 0.72 * pulse)
			"shatter", "dream_sink":
				col = Color(1.0, 0.96, 0.76, 0.58 * pulse)
		_art_fx.draw_circle(pos, sz * 0.75, col)

	if fx_kind in ["vortex", "boss_clash"]:
		var flash := 0.0
		if _card_elapsed > 0.28 and _card_elapsed < 0.62:
			flash = sin((_card_elapsed - 0.28) / 0.34 * PI) * 0.24
		if flash > 0.005:
			var fcol := Color(1.0, 0.86, 0.62, flash) if fx_kind == "boss_clash" else Color(0.82, 0.56, 1.0, flash)
			_art_fx.draw_rect(Rect2(Vector2.ZERO, Vector2(ART_W, ART_H)), fcol)

	if fx_kind == "shatter" and _card_elapsed < 0.85:
		var sf := (1.0 - _card_elapsed / 0.85) * 0.52
		_art_fx.draw_rect(Rect2(Vector2.ZERO, Vector2(ART_W, ART_H)), Color(1.0, 0.98, 0.90, sf))

	if fx_kind == "horizon":
		for b in range(3):
			var bx := wrapf(120.0 + float(b) * 195.0 + _card_elapsed * (16.0 + float(b) * 3.0), -24.0, ART_W + 24.0)
			var by := 62.0 + float(b) * 18.0 + sin(_card_elapsed * 1.8 + float(b)) * 4.0
			var wing := 3.2 + sin(_card_elapsed * 5.2 + float(b) * 1.7) * 2.0
			var bcol := Color(1.0, 0.99, 0.94, 0.78)
			_art_fx.draw_line(Vector2(bx - 5.5, by - wing), Vector2(bx, by), bcol, 1.5)
			_art_fx.draw_line(Vector2(bx, by), Vector2(bx + 5.5, by - wing), bcol, 1.5)

	# 底部自动连播进度条 / 暂停角标
	if _auto_play:
		var pct := clampf(_card_elapsed / float(shot["dur"]), 0.0, 1.0)
		_art_fx.draw_rect(Rect2(Vector2(0.0, ART_H - 4.0), Vector2(ART_W, 4.0)), Color(0.04, 0.03, 0.04, 0.55))
		_art_fx.draw_rect(Rect2(Vector2(0.0, ART_H - 4.0), Vector2(ART_W * pct, 4.0)), Color("#ffe082"))
	else:
		var badge := Rect2(Vector2(10.0, 10.0), Vector2(182.0, 24.0))
		_art_fx.draw_rect(badge, Color(0.08, 0.06, 0.07, 0.78))
		_art_fx.draw_rect(badge, Color("#e8b25d"), false, 1.0)
		_art_fx.draw_string(ThemeDB.fallback_font, Vector2(20.0, 26.0), "已暂停 [按 P 继续连播]", HORIZONTAL_ALIGNMENT_LEFT, 168, 12, Color("#ffe082"))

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
