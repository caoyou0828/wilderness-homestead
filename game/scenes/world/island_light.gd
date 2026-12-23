extends CanvasLayer
## 2D 世界统一调色。水面倒影已经使用过屏幕纹理，必须重新截取包含人物、雨雪和灯火的一帧。
var screen:=ColorRect.new()
var mat:=ShaderMaterial.new()
var _profile:=""
var _level:=-1

func _ready() -> void:
	layer=1
	name="IslandLight"
	var copy:=BackBufferCopy.new()
	copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mat.shader=preload("res://scenes/world/island_light.gdshader")
	screen.material=mat
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func refresh(world) -> void:
	visible=Preferences.soft_light and GameManager.in_game and world.is_visible_in_tree()
	if not visible:
		return
	var night:=TimeManager.night_weight()
	var now:=TimeManager.time_of_day
	var gold:=maxf(1-smoothstep(.0,.09,now),smoothstep(.46,.56,now)*(1.0-night))
	var name_key:="coast"
	if world.caves.active:
		name_key="cavern"
	elif world.in_interior:
		name_key="home"
	elif world.mountain.active and world.mountain.level==3:
		name_key="summit"
	elif TimeManager.is_wet_weather():
		name_key="rain"
	var level:=roundi(night*90.0)+roundi(gold*90.0)*100
	if name_key==_profile and level==_level:
		return
	_profile=name_key
	_level=level
	var balance:=Vector3.ONE.lerp(Vector3(1.066,1.014,.945),gold).lerp(Vector3(1.018,.981,1.079),night)
	var shadows:=Vector3(.018,-.005,.039)*night
	var gain:=.054+night*.107+gold*.029
	var edge:=.047+night*.052
	match name_key:
		"cavern":
			balance=Vector3(.962,1.05,1.077)
			shadows=Vector3(-.003,.017,.028)
			gain=.18
			edge=.11
		"home":
			balance=Vector3(1.032,1.008,.984)
			shadows=Vector3(.025,.009,.008)
			edge=.072
			gain=.091
		"summit":
			balance=Vector3(.965,1.014,1.045)
			shadows=Vector3(.005,.013,.024)
			gain=.056
		"rain":
			balance=balance.lerp(Vector3(.972,1.018,1.025),.7)
	mat.set_shader_parameter("balance",balance)
	mat.set_shader_parameter("shadows",shadows)
	mat.set_shader_parameter("intensity",gain)
	mat.set_shader_parameter("vignette",edge)
