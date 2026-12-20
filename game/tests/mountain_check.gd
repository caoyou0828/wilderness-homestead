extends SceneTree
var errors:=0
var w
var gm
var tm
var m

func check(ok: bool,label: String) -> void:
	if not ok:
		errors+=1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func reload() -> void:
	var data=JSON.parse_string(JSON.stringify({"world":w.serialize_world_deltas(),"player":gm.serialize_player()}))
	check(load("res://systems/storage/save_schema.gd")._world(data.world),"save schema")
	w.start_world(12345,data)

func finish_warp() -> void:
	var before=m.level
	check(gm.ui_modal_open and m.magic.phase==m.magic.Phase.WARP,"warp locks controls")
	m.magic._process(.9)
	check(m.level==before and m.magic.mist.visible,"mist before travel")
	m.magic._process(.3)
	check(m.level!=before and gm.ui_modal_open,"travel covered by mist")
	m.magic._process(.8)
	check(not gm.ui_modal_open and not m.magic.mist.visible,"arrival releases controls")

func spirits() -> Array:
	return m.actors.get_children().filter(func(n): return n.is_in_group("creatures") and n.creature_id=="tree_spirit" and not n.is_queued_for_deletion())

func beasts() -> Array:
	return m.actors.get_children().filter(func(n): return n.is_in_group("creatures") and n.creature_id in ["mist_wolf","crag_tusk"] and not n.is_queued_for_deletion())

func check_slope(n: int) -> void:
	var arc:=0.0
	var old_arc:=0.0
	var previous:=22.0
	for y in range(13,m.bottom.y-3):
		arc+=Vector2(1,m.center(y)-m.center(y-1)).length()
	var end: int=m.OLD_LENGTHS[n-1]-4
	for y in range(13,end+1):
		var x: float=22+sin((y-12.0)/(end-12)*TAU*(2 if n<3 else 1))*[8,-9,5][n-1]
		old_arc+=Vector2(1,x-previous).length()
		previous=x
	print("Stage ",n," winding section ",old_arc," -> ",arc)
	check(arc>old_arc*1.45,"extended winding trail")
	for animal in m.actors.get_children():
		if not animal.has_meta("animal"):
			continue
		var orig: Vector2=animal.position
		for sign_x in [-1,1]:
			animal.position=w.tile_to_world_center(Vector2i(22,11))
			animal.home_pos=animal.position
			w.player.position=animal.position-Vector2(sign_x*25,0)
			animal._knockback_vel=Vector2(sign_x*860,0)
			for i in 110:
				animal.wild_step(0.12 if i<3 else 0.033)
				check(m.on_slope(animal.position,16) and w.is_circle_walkable(animal.position,7.5),"animal crossed cliff")
		animal.position=orig
		animal.home_pos=orig

func check_hostiles(n:int) -> void:
	var enemies:=beasts()
	check(enemies.size()==(4 if n==1 else 6),"ridge population")
	for i in enemies.size():
		var enemy=enemies[i]
		check(w.is_circle_walkable(enemy.position,8),"solid spawn")
		if i>0:
			check(enemy.max_hp>enemies[i-1].max_hp and enemy.attack>enemies[i-1].attack,"uphill strength")
	var hunter=enemies[1]
	var spawn: Vector2=hunter.position
	hunter.position=w.tile_to_world_center(Vector2i(27,11))
	var warning: Vector2=hunter._charge_line(Vector2.RIGHT)
	check(warning.length()<77 and w.is_circle_walkable(hunter.position+warning,8),"warning respects cliff")
	hunter.position=spawn
	w.player.position=hunter.position+Vector2(51,0)
	w.player.survival.invulnerable_left=0
	var before=gm.hp
	hunter._physics_process(.02)
	check(hunter.chasing and hunter.windup>0 and gm.hp==before,"proactive telegraph")
	for i in 65:
		hunter._physics_process(.016)
	check(gm.hp<before,"rush damage")
	hunter.take_damage(999,Vector2.ZERO)
	check(beasts().size()==enemies.size()-1,"defeat")

func key(code: Key) -> InputEventKey:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	return event

func run() -> void:
	var game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	gm=root.get_node("GameManager")
	tm=root.get_node("TimeManager")
	root.get_node("SfxManager").muted=true
	gm.reset_player_state()
	gm.in_game=true
	tm.reset_for_new_game()
	tm.paused=false
	w=game.world
	w.show()
	w.start_world(12345,{})
	m=w.mountain
	for p in w.generator._landforms:
		if w.generator._landforms[p]=="mountain":
			check(p.distance_to(Vector2i(192,192))<20,"outlying peak")
	w.ranch.place_nest("rocky_mine",Vector2i(99,99))
	for nest in w.ranch.nests.values():
		check(nest.id!="falcon_egg","egg outside summit")
	var outside=w.tile_to_world_center(m.trailhead+Vector2i.DOWN)
	w.player.position=outside
	w.player._perform_context_interact()
	for n in [1,2]:
		check(m.level==n and m.props.size()>25,"forested path")
		check_slope(n)
		check_hostiles(n)
		var approach=m.TOP+Vector2i.DOWN*2
		check(not m.paths.get_id_path(m.bottom,approach).is_empty(),"connected trail")
		check(w.is_tile_blocked(m.TOP.x,m.TOP.y),"sealed")
		w.player.position=w.tile_to_world_center(approach)
		var tier:=3 if n==1 else 5
		for p in m.GATES:
			var crown=w.tile_to_world_center(p)+Vector2.UP*100
			check(w.player.get_target_tile(crown)==p,"target ancient tree crown")
			check(not w.hit_prop(p.x,p.y,"axe",1000,tier-1),"lower tier rejected")
			check(not w.hit_prop(p.x,p.y,"pickaxe",1000,5),"wrong tool")
			check(w.hit_prop(p.x,p.y,"axe",500,tier),"fell elder")
		check(spirits().size()==2,"two guardians")
		spirits()[0].take_damage(999,Vector2.ZERO)
		spirits()[0].take_damage(15,Vector2.ZERO)
		var hp=spirits()[0].hp
		m.interact()
		check(m.level==n,"living guardian seals exit")
		reload()
		check(beasts().size()==(3 if n==1 else 5),"no respawn on reload")
		tm.day+=1
		m.new_day(tm.day)
		check(beasts().size()==(4 if n==1 else 6),"dawn repopulation")
		check(spirits().size()==1 and spirits()[0].hp==hp and m.level==n,"fight restored")
		var enemy=spirits()[0]
		enemy._physics_process(1.1)
		check(enemy.windup>0,"counterattack")
		enemy.take_damage(999,Vector2.ZERO)
		check(m.cleared(n) and not w.is_tile_blocked(m.TOP.x,m.TOP.y),"gate opens")
		if n==1:
			check(m.magic.pending() and m.highest_unlocked()==1,"amulet required")
			var fallen=m.magic.drop
			var bag=gm.inventory.duplicate(true)
			m.leave()
			reload()
			m.interact()
			check(m.magic.pending() and m.magic.drop==fallen,"amulet persists across exit and reload")
			w.player.position=fallen
			m.magic._process(.7)
			check(gm.inventory==bag and m.magic.phase==m.magic.Phase.CHARM,"auto pickup without inventory")
		else:
			check(m.magic.phase==m.magic.Phase.UPGRADE and m.magic.origin==enemy.position,"magic from spirit")
		m.magic._process(1.5)
		m.magic._process(.5)
		check(not gm.ui_modal_open and m.magic.caption.visible and m.magic.caption.text==(m.magic.SPEECH if n==1 else m.magic.UPGRADED),"hero speaks after absorption")
		check(m.highest_unlocked()==n+1,"travel unlocks with magic")
		m.magic.reward(enemy.position if n==2 else w.player.position)
		check(m.magic.phase==m.magic.Phase.IDLE and not m.magic.pending(),"one reward per gate")
		if n==1:
			m.leave()
			m.interact()
			check(m.routes.visible and gm.ui_modal_open and m.routes.rows[2].disabled,"summit locked")
			m.routes._input(key(KEY_3))
			check(not m.active and m.routes.visible,"cannot bypass second gate")
			m.routes._input(key(KEY_ESCAPE))
			check(not gm.ui_modal_open and not m.active,"cancel travel")
			m.interact()
			m.routes._input(key(KEY_2))
			finish_warp()
			check(m.level==2 and not gm.ui_modal_open,"direct to waist")
			reload()
			check(m.magic.rank==1 and not m.magic.pending(),"waist travel survives reload")
			Input.parse_input_event(key(KEY_SHIFT))
			Input.flush_buffered_events()
			check(Input.is_key_pressed(KEY_SHIFT) and m._near(m.bottom),"shift held at stairs")
			m.interact()
			var release=key(KEY_SHIFT)
			release.pressed=false
			Input.parse_input_event(release)
			Input.flush_buffered_events()
			finish_warp()
			check(not m.active and w.player.position==outside,"shift+E return at stairs")
			m.interact()
			m.routes._input(key(KEY_2))
			finish_warp()
			w.player.position=w.tile_to_world_center(Vector2i(roundi(m.center(52)),52))
			w.player._unhandled_input(key(KEY_X))
			finish_warp()
			check(not m.active and w.player.position==outside,"return from mid-trail")
			m.interact()
			m.routes._input(key(KEY_E))
			finish_warp()
		else:
			m.interact()
	check(m.level==3 and m.props.size()<=4,"summit")
	check_slope(3)
	check(beasts().is_empty(),"peaceful summit")
	check(not m.paths.get_id_path(m.bottom,m.NEST).is_empty(),"reachable nest")
	w.player.position=w.tile_to_world_center(m.NEST)
	m.interact()
	m.interact()
	check(gm.count_item("falcon_egg")==1,"single egg")
	reload()
	m.interact()
	check(gm.count_item("falcon_egg")==1 and m.level==3,"egg cooldown persists")
	tm.day+=5
	w.on_new_day(tm.day,false,"spring")
	m.interact()
	check(gm.count_item("falcon_egg")==2,"egg refresh")
	w.player.position=w.tile_to_world_center(m.TOP)
	m.interact()
	check(m.lookout.visible and gm.ui_modal_open,"outlook opens")
	w.player._unhandled_input(key(KEY_X))
	check(m.level==3,"outlook blocks return")
	for i in 6:
		check(m.lookout.direction==i,"view")
		m.lookout._turn(1)
	m.lookout.close()
	check(not gm.ui_modal_open,"view ends")
	for n in [3,2,1]:
		w.player.position=w.tile_to_world_center(m.bottom)
		m.interact()
		check(m.level==n-1,"descent")
	check(w.player.position==outside and w.player.get_parent()==w.ysort_root,"surface")
	reload()
	m.interact()
	check(m.routes.visible and m.routes.selected==3,"highest saved destination selected")
	m.routes._input(key(KEY_3))
	finish_warp()
	check(m.level==3 and m._near(m.NEST) and not gm.ui_modal_open,"summit shortcut")
	w.player._unhandled_input(key(KEY_X))
	finish_warp()
	check(not m.active and w.player.position==outside,"return from summit")
	m.interact()
	m.routes.rows[0].pressed.emit()
	check(m.level==1,"foot still accessible")
	w.player.survival.trigger_respawn()
	check(not m.active and m.cleared(1),"respawn")
	var broken=m.snapshot()
	broken.magic_rank=3
	check(not load("res://systems/storage/save_schema.gd")._mountain(broken),"reject invalid travel rank")
	var previous=w.serialize_world_deltas()
	previous.mountain.erase("route_version")
	previous.mountain.erase("magic_rank")
	previous.mountain.erase("charm")
	previous.mountain.level=2
	var old_position=w.tile_to_world_center(Vector2i(22,55))
	w.start_world(12345,{"world":previous,"player":{"pos":[old_position.x,old_position.y]}})
	check(m.level==2 and w.player.position.distance_to(w.tile_to_world_center(m.bottom))<=64,"old mountain save remapped")
	check(m.cleared(1) and m.cleared(2) and m.highest_unlocked()==3,"old gates and travel retained")
	m.leave()
	var legacy=w.serialize_world_deltas()
	legacy.erase("mountain")
	legacy.ranch.nests["80,80"]={"day":1,"id":"falcon_egg"}
	legacy.caves.entrances=[[193,193]]
	var old_tiles=Array(w.generator.generate_chunk(9,17).tiles)
	old_tiles[5*16+2]="mountain"
	legacy.modified_chunks["9,17"]={"tiles":old_tiles}
	var occupied=Array(w.generator.generate_chunk(12,12).tiles)
	occupied[4]="grass"
	legacy.modified_chunks["12,12"]={"tiles":occupied,"structures":{"4,0":{"id":"workbench"}}}
	w.start_world(12345,{"world":legacy})
	check(w.get_tile_type(146,277)!="mountain","legacy peak removed")
	check(w.get_tile_type(193,193)=="cave_mouth" and not w.is_tile_blocked(193,194),"legacy cave approach")
	check(not w.get_structure_info_at(196,192).is_empty() and w.get_tile_type(196,192)!="mountain","old structure")
	check(not w.ranch.nests.has("80,80"),"legacy falcon nest")
	game.queue_free()
	await process_frame
	print("Mountain checks finished. Failures: ",errors)
	quit(errors)
