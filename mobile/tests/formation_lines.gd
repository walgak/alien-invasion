extends SceneTree
var game: Node2D
var failed:=false
var count:=0
func _initialize(): run.call_deferred()
func check(ok:bool,note:String):
	count+=1
	failed=failed or not ok
	print("PASS: " if ok else "FAIL: ",note)
func run():
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/formation-lines-record.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.vibration_enabled=false
	game.sound.enabled=false
	for path in range(game.formations.PATHS.size()):
		game.start_run()
		var actors:Array=[]
		for i in range(8): actors.append(game.spawn_enemy(Vector2.ZERO,Vector2.ZERO))
		game.formations.create(actors)
		var group:Dictionary=game.formations.groups[0]
		group.seed=path%4
		group.path=path
		var single_file := true
		for i in range(1,8):
			single_file = single_file and is_equal_approx(actors[i].position.y,actors[0].position.y)
			single_file = single_file and absf(actors[i].position.distance_to(actors[i-1].position)-game.formations.SPACING)<0.01
		check(single_file,"Every arrival starts as a separated birdlike line")
		var close_approach:=false
		var pulled_out:=false
		var no_ram:=true
		var off_left:=false
		var off_right:=false
		var movement_bounded:=true
		var prior:Vector2=actors[0].position
		for frame in range(60*29):
			game.formations.step(1.0/60.0)
			for actor in actors:
				game.formations.advance(actor,1.0/60.0)
			movement_bounded=movement_bounded and prior.distance_to(actors[0].position)<(10.4 if group.age>=group.departure else 6.8)
			prior=actors[0].position
			close_approach=close_approach or prior.y>game.ship.position.y-180.0
			pulled_out=pulled_out or (close_approach and prior.y<game.ship.position.y-300.0)
			no_ram=no_ram and prior.distance_to(game.ship.position)>100.0
			off_left=off_left or prior.x<0
			off_right=off_right or prior.x>game.arena.x
		check(close_approach and pulled_out and no_ram,"Pattern %d feints then turns safely before contact"%path)
		check(off_left and off_right and movement_bounded,"Pattern %d weaves through both sides with continuous movement"%path)
		check(group.trail.size()<=game.formations.TRAIL_LIMIT,"Trail memory stays bounded")
		check(group.age>=group.departure,"Only three circuits before final downward run")
		# Every slot is a different distance along one trail, not a translated block.
		var first:Vector2=game.formations.point_on_trail(group,0)
		var last:Vector2=game.formations.point_on_trail(group,7*game.formations.SPACING)
		check(first.distance_to(last)>100.0,"All members follow different distances on one long trail")
	# Continuous joins avoid teleports or spikes on the second and third circuits.
	for path in range(game.formations.PATHS.size()):
		var route:Dictionary=game.formations.groups[0].duplicate(true)
		route.path=path
		var smooth := true
		for boundary in [9.0,18.0,27.0]:
			var before:Vector2=game.formations.orbit_at(route,boundary-0.0001)
			var after:Vector2=game.formations.orbit_at(route,boundary+0.0001)
			smooth=smooth and before.distance_to(after)<0.2
		check(smooth,"%s joins circuits continuously"%game.formations.PATHS[path])
	var deck:Array[int]=[]
	var seen:Dictionary={}
	for i in range(game.formations.PATHS.size()): seen[game.formations.next_design(deck,game.formations.PATHS.size())]=true
	check(seen.size()==game.formations.PATHS.size(),"Path deck uses every design before repeating")
	# Tight paths must still permit the tail to reach the bottom at all common frame rates.
	for hz in [30,60,120]:
		game.start_run()
		var members:Array=[]
		for i in range(8): members.append(game.spawn_enemy(Vector2.ZERO,Vector2.ZERO))
		game.formations.create(members)
		game.formations.groups[0].path=7
		game.formations.groups[0].seed=0
		var lowest := 0.0
		var highest := 0.0
		var smooth_depth := true
		for frame in range(hz*40):
			game.formations.step(1.0/hz)
			for actor in members:
				var prior_depth: float = actor.formation_depth
				game.formations.advance(actor,1.0/hz)
				lowest = minf(lowest,actor.formation_depth)
				highest = maxf(highest,actor.formation_depth)
				smooth_depth = smooth_depth and absf(actor.formation_depth-prior_depth)<0.06
				smooth_depth = smooth_depth and actor.scale==Vector2.ONE and actor.HIT_RADIUS==24.0
		check(members.all(func(actor):return actor.position.y>game.arena.y),"Entire line finishes its departure at %d Hz"%hz)
		check(lowest<-0.7 and highest>0.7 and smooth_depth,"Altitude crosses above and below fog smoothly without changing hitboxes at %d Hz"%hz)
	print("FORMATION LINES: ",count," checks; failed=",failed)
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
