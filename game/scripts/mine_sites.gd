extends RefCounted
## 从家园洪泛，沿途收集矿区内的候选点，避免洞口落在离岛或被山壁包围。
static func choose(w: MainWorld) -> Array:
	var g := w.generator
	var n := g.size
	var seen := PackedByteArray()
	seen.resize(n*n)
	var queue := [g.home]
	var head := 0
	var sites := []
	var rng := RandomNumberGenerator.new()
	rng.seed = g.seed_value ^ 79837
	var count := rng.randi_range(1,3)
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q: Vector2i = p+d
			var idx := q.y*n+q.x
			if q.x<1 or q.y<1 or q.x>=n-1 or q.y>=n-1 or seen[idx]:
				continue
			seen[idx]=1
			var biome := g.get_biome_at_tile(q.x,q.y)
			if biome=="ocean" or g._landforms.get(q,"bridge")!="bridge" or g._is_home_pond(q.x,q.y):
				continue
			queue.append(q)
			if biome=="rocky_mine" and (g._landforms.get(q+Vector2i.UP*2) in ["cliff","mountain"] or rng.randf()<0.045):
				sites.append(q)
	var result := []
	while not sites.is_empty() and result.size()<count:
		var i := rng.randi_range(0,sites.size()-1)
		var p: Vector2i = sites[i]
		sites[i]=sites.back()
		sites.pop_back()
		if result.any(func(other): return p.distance_to(other)<64):
			continue
		var clear := true
		for x in range(-1,2):
			for y in range(-1,3):
				var q := p+Vector2i(x,y)
				if w.get_outdoor_tile_type(q.x,q.y)!="rock_ground" or not w.get_structure_info_at(q.x,q.y).is_empty() or not w.get_crop_at(q.x,q.y).is_empty():
					clear=false
		if clear:
			result.append(p)
	return result

static func reserve(w: MainWorld,p: Vector2i) -> void:
	for x in range(-1,2):
		for y in range(-1,3):
			var sp := w.split_tile(p.x+x,p.y+y)
			var chunk := w.chunk_stream.ensure_chunk(sp[0],sp[1])
			chunk.props.erase("%d,%d" % [sp[2],sp[3]])
