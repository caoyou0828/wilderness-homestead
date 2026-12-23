extends Node2D
## 云海后的鸟群与山路前的风迹分层绘制，风只影响粒子，不改变落脚点。
const COLORS := [Color("#f5da71"), Color("#f1b4de"), Color("#e5fbff")]
var mountain
var _time := 0.0
var _next_frame := 0.0
var birds := Node2D.new()
var _prints := Node2D.new()
var _tracks: Array[Dictionary] = []

func _ready() -> void:
	z_index = 10
	mountain.sky.add_child(birds)
	birds.draw.connect(_draw_birds)
	_prints.z_index = -9
	add_child(_prints)
	_prints.draw.connect(_draw_tracks)

func add_track(at: Vector2, dir: Vector2, side: int) -> void:
	if _tracks.size()>=48:
		_tracks.pop_front()
	_tracks.append({"pos":at+dir.orthogonal()*side*2.5, "angle":dir.angle()+PI*.5, "time":_time})

func clear_tracks() -> void:
	_tracks.clear()
	_prints.queue_redraw()

func _draw_tracks() -> void:
	for mark in _tracks:
		_prints.draw_set_transform(mark.pos,mark.angle)
		_prints.draw_texture(ArtDB.valley.track,Vector2(-3,-4),Color(1,1,1,1.0-smoothstep(1,6,_time-mark.time)))
	_prints.draw_set_transform(Vector2.ZERO)

func advance(dt: float) -> void:
	if TimeManager.paused or GameManager.ui_modal_open or not GameManager.in_game:
		return
	_time += dt
	if _time >= _next_frame or dt == 0.0:
		_next_frame = _time + 1.0/20.0
		queue_redraw()
		birds.queue_redraw()
		if not _tracks.is_empty():
			while not _tracks.is_empty() and _time-_tracks[0].time>=6.0:
				_tracks.pop_front()
			_prints.queue_redraw()

func _draw_birds() -> void:
	if not mountain.active or TimeManager.is_night():
		return
	var x := fposmod(_time*14.0+160.0,780.0)-75.0
	for i in 5:
		var at := Vector2(x-i*13.0,51.0+sin(_time*0.55-i*.3)*6.0+i*4.0)
		var wing := sin(_time*4.2+i)*2.1-1.6
		birds.draw_polyline(PackedVector2Array([at+Vector2(-5,wing),at,at+Vector2(4,wing)]),Color("#334369"),1.2)

func _draw() -> void:
	if not mountain.active:
		return
	var level: int = mountain.level
	var tint: Color = COLORS[level-1]
	var snow := level == 3 or TimeManager.get_season()=="winter"
	if snow:
		tint = COLORS[2]
	# 粒子在世界空间漂移，相机急转时仍跟随原来的风向。
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var wind := 23.0+level*12.0
	for i in range(48 if snow else 21):
		var phase := i*13.3 + _time*(1.0+i%5*0.14)
		var x := i*193.0+_time*(wind+i%4*5.0)+12.0*sin(phase)
		var y := i*77.0+_time*(24.0 if snow else 9.0)+10.0*cos(phase)
		var at := Vector2(wrapf(x,view.position.x-4,view.end.x+4),wrapf(y,view.position.y-4,view.end.y+4))
		var radius := 1.4+0.8*sin(phase*1.32)
		if snow:
			draw_rect(Rect2(at.round(),Vector2.ONE*radius),Color(tint,0.50+0.32*sin(phase)))
		else:
			draw_line(at,at+Vector2(radius*1.8,2.1*cos(phase*2.0)),Color(tint,0.78),1.55)
	for i in 4:
		var u := fposmod(_time*.43+i*.25,1.0)
		if u>.33:
			continue
		var progress := u/.33
		var origin := view.position+view.size*Vector2(0.09+0.17*i,0.22+0.19*((i+2)%4))
		var points := PackedVector2Array()
		for j in 10:
			var along := (progress*184-j*8.0)
			points.append(origin+Vector2(along,9.0*sin(along*.032+i)-along*.13))
		draw_polyline(points,Color(0.9,1,1,sin(progress*PI)*.32),1.0)
	# 封门古木的脉动与金色拱门相呼应，方便从普通树中辨认目标。
	if level==3:
		return
	for p in mountain.GATES:
		if not mountain.props.has(p) or mountain.props[p].index<0:
			continue
		var crest: Vector2 = mountain.world.tile_to_world_center(p)-Vector2(0,26)
		if not view.grow(60).has_point(crest):
			continue
		var strength := 0.25 + 0.1 * sin(_time*3.1)
		draw_texture_rect(ArtDB.get_glow(),Rect2(crest-Vector2.ONE*24,Vector2.ONE*48),false,Color(1,.84,.36,strength))
		for j in 6:
			var k := fposmod(_time*.28+j/6.0,1.0)
			var point := crest+Vector2(28*sin(k*TAU+_time*0.78+j),18-84*k)
			draw_rect(Rect2(point.round(),Vector2(2,2)),Color(1,.85,.65,sin(PI*k)))
