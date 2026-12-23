extends RefCounted
const Pixels := preload("res://assets/summit_art.gd")

static func arch(c: Node2D) -> void:
	c.draw_texture(Pixels.sprite("arch"),Vector2(-74,-100))

static func skyline(c: Node2D,level: int) -> void:
	c.draw_texture(Pixels.skyline(level,TimeManager.get_phase()),Vector2.ZERO)

static func tree(c: Node2D,p: Vector2i,level: int,index: int) -> void:
	var big:=index>=0
	var season := "winter" if level==3 else TimeManager.get_season()
	var tex: Texture2D=ArtDB.valley[("maple_" if big else "pine_")+season]
	var h:=posmod(hash(p),91)
	var size:=Vector2(116,158) if big else Vector2(68,103)*(0.7+h*0.005)
	c.draw_texture_rect(Pixels.sprite("shade"),Rect2(-size.x*.38,-size.x*.12,size.x*.76,size.x*.24),false)
	if not big:
		c.draw_texture_rect(tex,Rect2(Vector2(-size.x*0.5,6-size.y),size),false,Color.WHITE.lerp(Color("#c9e1ff"),0.19*level))
		return
	c.draw_texture(Pixels.sprite("tree",(level-1)*4+h%4),Vector2(-74,-158))

static func egg(c: Node2D,full: bool) -> void:
	c.draw_texture(Pixels.sprite("egg",int(full)),Vector2(-56,-78))

static func trail(c) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=c.level*41
	var verge_key: String = ["pine_floor","heather","snowbank"][c.level-1]
	var verge: Texture2D = ArtDB.expedition[verge_key]
	var rock: Texture2D = ArtDB.expedition.snowbank if c.level==3 else ArtDB.get_prop_texture("rock")
	var rock_tint := Color("#dadfc9") if c.level==1 else Color.WHITE
	for y in range(12,c.bottom.y):
		var line: Vector4=c.section(y)
		var incline:=atan(line.w)
		if y%9 in [0,1] and absf(line.w)<1.1:
			for j in 3:
				var x: float=c.center(y+j*0.33-0.5)*32+16
				c.draw_set_transform(Vector2(x,y*32+j*10),-incline*.62)
				for offset in [-35,-9,16]:
					c.draw_texture(Pixels.sprite("step",c.level-1),Vector2(offset,rng.randi_range(-1,1)))
				c.draw_set_transform(Vector2.ZERO)
		for side in [-1,1]:
			var x: float=line.x+18 if side<0 else line.y-18
			var at:=Vector2(x,y*32+16)
			var shoulder := at-Vector2(side*35,0)
			var tile: Vector2i = c.world.world_to_tile(shoulder)
			if not c.props.has(tile) and not c.world.forage.sites.has(tile) and c.on_slope(shoulder,12):
				if y%9==5 and side==(1 if (y/9)%2==0 else -1):
					c.draw_texture(ArtDB.expedition.trail_cairn,shoulder-Vector2(16,28))
				elif rng.randf()<.4:
					c.draw_texture(verge,shoulder-Vector2(verge.get_width()/2,10))
			if rng.randf()<.29 and c.on_slope(at,4):
				var w:=rng.randf_range(16,34)
				var bounds := Rect2(at-Vector2(w/2,w*.7),Vector2(w,w*.48 if c.level==3 else w))
				c.draw_texture_rect(rock,bounds,false,rock_tint)
			for i in 6:
				var v:=at+Vector2(-side*rng.randf_range(9,58),rng.randf_range(-14,14))
				if not c.on_slope(v,5):
					continue
				c.draw_texture(Pixels.sprite("sprig",c.level-1+(3 if rng.randf()<.16 else 0)),v.round()-Vector2(4,8))
	var gate: Vector2=c.world.tile_to_world_center(c.TOP)
	if c.level<3:
		c.draw_set_transform(gate)
		arch(c)
		c.draw_set_transform(Vector2.ZERO)
		if not c.cleared(c.level):
			c.draw_texture(Pixels.sprite("seal"),gate+Vector2(-50,12))
	else:
		c.draw_texture(Pixels.sprite("deck"),gate-Vector2(140,72))
	for p in [gate,c.world.tile_to_world_center(c.bottom)]:
		c.draw_texture(Pixels.sprite("guide",int(p!=gate)),p-Vector2(13,0 if p==gate else 14))
