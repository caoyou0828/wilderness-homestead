extends RefCounted
## 短暂的栖地动作只读蜂巢和河道。不会替玩家采集、扣血或生成掉落。
var meal:=""
var age:=0.0
var stalking:=false
var sprint:=0.0
var rest:=0.0
var search:=0.0
var target:=Vector2.ZERO

func update(mob,dt:float) -> void:
	search=maxf(0.0,search-dt)
	rest=maxf(0.0,rest-dt)
	if sprint>0.0:
		sprint=maxf(0.0,sprint-dt)
		if sprint<=0:
			rest=randf_range(4.0,6.5)
			mob._state_timer=0.0
	if mob.state not in ["idle","wander"] or mob._provoked or mob._nap_timer>0:
		meal=""
		stalking=false
		search=0
		sprint=0
	elif meal!="":
		age+=dt
		if age>=2.4:
			meal=""
			mob._state_timer=0

func look(mob,world) -> void:
	if mob.creature_id=="bear":
		var found:Dictionary=world.find_nearest_prop_pos(mob.global_position,"wild_hive",166.0)
		if not found.is_empty() and mob.home_pos.distance_to(found.pos)<185:
			target=found.pos
			search=6
	elif mob.creature_id=="egret" and not mob.habits.in_water:
		var best:=104
		for angle in 8:
			var dir:=Vector2.RIGHT.rotated(angle*TAU/8.0)
			for r in range(12,104,12):
				if r>=best:
					break
				var p:Vector2=mob.global_position+dir*r
				if world.rivers.contact(p,0.0)>0:
					var tile:Vector2i=world.world_to_tile(p)
					if world.get_biome_at(tile.x,tile.y)!="ocean":
						best=r
						target=p
						search=4
					break

func check_hive(mob,world) -> void:
	if mob.creature_id=="bear" and (search>0.0 or meal=="honey"):
		var t:Vector2i=world.world_to_tile(target)
		if world.get_prop_at(t.x,t.y).get("type","")!="wild_hive":
			meal=""
			search=0.0

func feed(mob) -> Vector2:
	if meal!="":
		mob.state="idle"
		return Vector2.ZERO
	var direction:Vector2=target-mob.global_position
	var shore:bool=mob.creature_id=="egret"
	if direction.length()>(23.0 if shore else 39.0):
		mob.state="wander"
		mob._wander_dir=direction.normalized()
		return mob._wander_dir*0.34
	mob.mirror=direction.x<0
	mob.state="idle"
	mob._state_timer=2.4
	mob._graze_timer=0.0
	age=0.0
	meal="fry" if shore else "honey"
	search=0
	return Vector2.ZERO

func trail(mob,prey:Vector2) -> Vector2:
	mob.state="wander"
	mob._wander_dir=mob.global_position.direction_to(prey)
	if mob.creature_id in ["fox","wolf"]:
		if sprint<=0.0 and mob.global_position.distance_to(prey)<88.0:
			sprint=0.7
		stalking=sprint<=0.0
		return mob._wander_dir*(0.26 if stalking else 0.98)
	return mob._wander_dir*0.71

func draw_meal(mob,size:float,tint:Color) -> bool:
	if meal=="":
		return false
	var sign_x:float=-1.0 if mob.mirror else 1.0
	mob.draw_set_transform(Vector2.ZERO,0,Vector2(sign_x,1)*size)
	if meal=="fry":
		var down:=age>=0.62 and age<1.03
		mob.draw_texture(ArtDB.animals.egret2 if down else ArtDB.animals.egret0,Vector2(-24,-36),tint)
		if age>=1.03 and age<2.0:
			var wiggle:=int(age*12)%2
			mob.draw_texture(ArtDB.animals["fry/"+str(wiggle)],Vector2(11,-28+wiggle),tint)
		var f:=(age-0.79)/0.68
		if f>=0.0 and f<1.0:
			for i in 6:
				var p:=Vector2(20+(i-2.5)*f*6.0,-sin(f*PI)*(6+i%3*4))
				mob.draw_rect(Rect2(p.round(),Vector2(2,2)),Color(0.82,1,1,1-f))
	else:
		# 抬掌、拍落蜜滴、低头舔爪。
		var frame:=clampi(floori(age*5.8),0,8)
		if age<1.53:
			mob.draw_texture(ArtDB.animals["strike/bear/"+str(frame)],Vector2(-36,-54),tint)
		else:
			mob.draw_texture(ArtDB.animals.bear2,Vector2(-24,-36),tint)
		for i in 4:
			var f:=(age-0.84-i*0.12)/0.92
			if f<0 or f>=1:
				continue
			var p:=Vector2(17+i*2,-24+20*f*f).round()
			mob.draw_rect(Rect2(p,Vector2(3,4)),Color("#9f4a26"))
			mob.draw_rect(Rect2(p,Vector2(2,3)),Color("#ffc342"))
			mob.draw_rect(Rect2(p,Vector2.ONE),Color("#fff5af"))
	mob.draw_set_transform(Vector2.ZERO)
	return true
