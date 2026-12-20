extends SceneTree
## Headless integration checks on in-memory worlds only.
var errors := 0

func check(condition: bool,label: String) -> void:
	if not condition:
		errors+=1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func verify(room,depth: int) -> void:
	var area=room._walk(room.entry)
	check(room.gate in area,"gate unreachable")
	for t in room.tasks:
		check(t in area or (room.tasks[t]=="shard" and t+Vector2i.DOWN in area),"task unreachable")
	for t in room.guards:
		check(t in area,"guard unreachable")
	var counts := {}
	for prop in room.props.values():
		counts[prop.type]=counts.get(prop.type,0)+1
	for ore in room.ORES:
		var bounds: Array=room.ORES[ore].get(depth,[0,0])
		check(counts.get(ore,0)>=bounds[0] and counts.get(ore,0)<=bounds[1],"%s B%d"%[ore,depth])
	check(counts.rock>=room.ROCKS[depth-1][0],"rock count B%d"%depth)

func solve(w,c) -> void:
	if "dig" in c.layout.quests:
		for p in c.layout.props.keys():
			if c.layout.props[p].type=="rock":
				w.hit_prop(p.x,p.y,"pickaxe",400,4)
			if c.state.open:
				break
	for p in c.layout.tasks:
		if c.layout.tasks[p]=="shard":
			w.hit_prop(p.x,p.y,"pickaxe",400,4)
		else:
			w.player.position=w.tile_to_world_center(p)
			c.interact()
	if "hunt" in c.layout.quests:
		for mob in c.monsters.duplicate():
			mob.take_damage(500,Vector2.ZERO)
	check(c.state.open,"gate locked at B%d"%c.depth)

func run() -> void:
	var game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	var gm=root.get_node("GameManager")
	var tm=root.get_node("TimeManager")
	root.get_node("SfxManager").muted=true
	gm.reset_player_state()
	gm.in_game=true
	tm.reset_for_new_game()
	tm.paused=false
	var w=game.world
	w.show()
	w.start_world(12345,{})
	var c=w.caves
	print("Entrances ",c.entrances)
	check(c.entrances.size() in [1,2,3],"entrance count")
	for p in c.entrances:
		check(w.get_biome_at(p.x,p.y)=="rocky_mine" and w.is_circle_walkable(w.tile_to_world_center(p+Vector2i.DOWN),8.5),"entrance")
	for y in w.generator.chunk_count:
		for x in w.generator.chunk_count:
			var chunk=w.generator.generate_chunk(x,y)
			for k in chunk.props:
				var kind=chunk.props[k].type
				if kind.ends_with("_vein"):
					var parts=k.split(",")
					check(kind=="copper_vein" and chunk.biomes[int(parts[0])+16*int(parts[1])]=="rocky_mine","surface ore")
	var seen := {}
	for id in 3:
		for d in range(1,11):
			var previous := {}
			for cycle in 3:
				var room=c.Layout.new()
				room.generate(12345,id,d,cycle)
				check(room.tiles!=previous,"unchanged layout")
				previous=room.tiles
				seen[room.theme]=true
				verify(room,d)
	print("90 layouts checked, themes ",seen.size())
	var outside=w.tile_to_world_center(c.entrances[0]+Vector2i.DOWN)
	w.player.position=outside
	w.player._perform_context_interact()
	check(c.active and c.depth==1 and w.player.get_parent()==c.actors,"enter")
	var guard=c.monsters[0]
	var hp_before=gm.hp
	guard.position=w.player.position+Vector2(22,0)
	guard._physics_process(0.016)
	check(guard.charge>0 and gm.hp==hp_before,"telegraph before damage")
	guard._physics_process(0.85)
	check(gm.hp<hp_before,"guard attack")
	var rock=c.layout.props.keys()[0]
	var health=c.layout.props[rock].hp
	w.hit_prop(rock.x,rock.y,"pickaxe",5,4)
	w.spawn_dropped_item(w.player.position,"stone",3)
	c.monsters[0].take_damage(5,Vector2.ZERO)
	var saved: Dictionary=JSON.parse_string(JSON.stringify({"world":w.serialize_world_deltas(),"player":{"pos":[w.player.position.x,w.player.position.y]}}))
	var schema=load("res://systems/storage/save_schema.gd")
	check(schema._world(saved.world),"valid cave save")
	var invalid=saved.world.duplicate(true)
	invalid.caves.entrances.append_array([[1,1],[2,2],[3,3],[4,4]])
	check(not schema._world(invalid),"invalid entrance count")
	w.start_world(12345,saved)
	check(c.active and c.layout.props[rock].hp==health-5 and c.monsters[0].hp==35 and c.state.drops.size()==1,"save restore")
	for d in range(1,11):
		check(c.depth==d and not c.state.open,"start locked")
		solve(w,c)
		w.player.position=w.tile_to_world_center(c.layout.gate)
		c.interact()
	check(c.cleared[0] and c.state.claimed and c.lifts[0]==9,"chest and lift")
	c.interact()
	check(not c.active and w.player.position==outside,"return to surface")
	if c.entrances.size()>1:
		c.enter(1,1)
		check(not c.state.open and c.lifts[1]==1,"separate mines")
		c.leave()
	c.enter(0,1)
	check(c.state.open,"revisit")
	w.on_new_day(3,false,"spring")
	check(c.active,"no early reset")
	tm.day=4
	w.on_new_day(4,false,"spring")
	check(not c.active and c.states.is_empty() and c.lifts[0]==9 and c.cleared[0],"reset")
	w.player.position=outside
	c.hint()
	var ctrl=InputEventKey.new()
	ctrl.keycode=KEY_CTRL
	ctrl.pressed=true
	Input.parse_input_event(ctrl)
	Input.flush_buffered_events()
	for i in 3:
		c.interact()
	ctrl=ctrl.duplicate()
	ctrl.pressed=false
	Input.parse_input_event(ctrl)
	Input.flush_buffered_events()
	c.interact()
	check(c.depth==9,"lift to B9")
	check(not c.state.open and c.layout.quests.size()==2,"B9 reset")
	w.player.survival.trigger_respawn()
	check(not c.active and w.player.get_parent()==w.ysort_root,"respawn")
	game.queue_free()
	await process_frame
	print("Cave checks finished. Failures: ",errors)
	quit(errors)
