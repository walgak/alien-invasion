extends RefCounted
## Two review batches: authored layouts and equipment, never generated filler.
## Times are gameplay seconds; positions use the space between the HUD and ship.
static func scout(t: float, x: float, speed: float, shooter: bool = false, y: float = -0.12) -> Dictionary:
	return {"at":t,"kind":"enemy","x":x,"y":y,"speed":speed,"shooter":shooter}
static func rock(t: float, x: float, speed: float, radius: float = 20.0, y: float = -0.12) -> Dictionary:
	return {"at":t,"kind":"rock","x":x,"y":y,"speed":speed,"radius":radius}
## Puzzle mirrors have a readable, stationary face. Ambient rocks still tumble.
static func mirror(t: float, x: float, y: float, target_x: float, target_y: float) -> Dictionary:
	var event := rock(t,x,0.0,50.0,y)
	event.merge({"profile_seed":15,"reflect_toward":{"x":target_x,"y":target_y},"spin":0.0})
	return event
static func comet(t: float, x: float, speed: float, radius: float = 20.0, y: float = -0.12) -> Dictionary:
	return {"at":t,"kind":"comet","x":x,"y":y,"speed":speed,"radius":radius}
static func pickup(t: float, x: float, kind: String, y: float = 0.70) -> Dictionary:
	return {"at":t,"kind":"pickup","x":x,"y":y,"pickup":kind}
static func entries() -> Array:
	return [
		{"id":"first-contact","title":"First contact","pace":"Gentle","goal":"Intercept the three-scout formation.","hint":"Follow the formation across the screen. Nothing is random on a retry.","skill":"Finish without using a cannon.","skill_key":"no_cannons","guns":0,"missiles":2,"events":[scout(1,0.50,65),scout(4,0.32,65),scout(7,0.68,65)]},
		{"id":"priority-lanes","title":"Priority lanes","pace":"Tactical","goal":"Stop both flanks. Let no scout pass.","hint":"The nearer scout is usually the urgent one. You have one targeted cannon for a difficult crossing.","skill":"Save your targeted cannon.","skill_key":"no_cannons","guns":0,"missiles":1,"events":[scout(1,0.26,70),scout(2.5,0.74,105),scout(6,0.72,65),scout(7,0.28,105),scout(11,0.50,80)]},
		{"id":"covering-fire","title":"Covering fire","pace":"Pressure","goal":"Intercept the scouts and their two shooters.","hint":"Amber ships fire aimed shots. Move after they shoot, while keeping the escaping scouts in sight.","skill":"Clear the encounter with at least one cannon left.","skill_key":"cannon_saved","guns":1,"missiles":2,"events":[scout(1,0.30,55,true),scout(2,0.70,90),scout(5,0.48,80),scout(8,0.70,55,true),scout(9,0.28,95),scout(12,0.50,85)]},
		{"id":"read-the-current","title":"Read the current","pace":"Breather","goal":"Cross the debris lane and reach clear space.","hint":"Wide gaps alternate sides. Destroy a rock if it opens a better route, or steer through the gaps.","skill":"Pass without destroying an asteroid.","skill_key":"no_rock_kills","guns":1,"missiles":0,"events":[rock(1,0.24,115,31),rock(1,0.46,115),rock(4,0.65,130,31),rock(4,0.84,130),rock(7,0.22,125),rock(7,0.43,125,31),rock(10,0.61,140),rock(10,0.83,140,31)]},
		{"id":"return-address","title":"Return address","pace":"Discovery","goal":"Clear the waiting alien.","hint":"Collect the shield, line up below the falling rock, then release to stop shooting. The shield can return the rock into the alien.","skill":"Destroy the alien with a shield-returned asteroid.","skill_key":"shield_rock_kill","guns":0,"missiles":0,"events":[pickup(0.3,0.50,"shield",0.88),scout(0.5,0.50,0,false,0.22),rock(1,0.50,100,20,0.64)]},
		{"id":"bank-shot","title":"Bank shot","pace":"Precision","goal":"Clear the two sentries.","hint":"The stationary rock redirects the laser. Aim at its sloping right face to reach the upper-right sentry. Brief bursts keep the mirror from drifting away.","skill":"Destroy a sentry with a reflected laser.","skill_key":"reflected_laser_kill","guns":0,"missiles":0,"laser":1,"events":[mirror(0.5,0.50,0.54,0.76,0.30),scout(0.5,0.76,0,false,0.30),scout(0.5,0.25,0,false,0.24)]},
		{"id":"moving-ammunition","title":"Moving ammunition","pace":"Discovery","goal":"Clear the two alien positions.","hint":"One laser charge, two useful rocks. Aim through a rock’s center, push it upward, then release and let it coast into the alien. Other solutions still clear the level.","skill":"Destroy an alien with a laser-pushed asteroid.","skill_key":"laser_rock_kill","guns":0,"missiles":0,"laser":1,"events":[scout(0.5,0.34,0,false,0.24),scout(0.5,0.67,0,false,0.24),rock(0.5,0.34,0,20,0.60),rock(0.5,0.67,0,20,0.72)]},
		{"id":"center-of-attention","title":"Center of attention","pace":"Tactical","goal":"Intercept the winding line.","hint":"Place one of your two gravity shots ahead of the line. Your own field also pulls you: tap to resist, or collect the shield first.","skill":"Swallow at least three aliens with your gravity field.","skill_key":"gravity_kill","skill_target":3,"guns":1,"missiles":0,"gravity":20.0,"events":[pickup(0.3,0.50,"shield",0.88),scout(1,0.42,38,false,0.44),scout(1,0.44,38,false,0.33),scout(1,0.50,38,false,0.22),scout(1,0.56,38,false,0.11),scout(1,0.58,38,false,0.00)]},
		{"id":"choose-your-route","title":"Choose your route","pace":"Pressure","goal":"Intercept both waves through moving debris.","hint":"Two cannons and one laser charge. Spend them where they save the most movement; the supplied shield is another route through the second wave.","skill":"Clear both waves with a cannon still in reserve.","skill_key":"cannon_saved","guns":1,"missiles":2,"laser":1,"events":[rock(0.5,0.50,70,31),scout(1,0.25,90),scout(2,0.74,85,true),scout(4,0.46,105),pickup(9,0.32,"shield",0.65),rock(10,0.70,110),scout(10,0.27,100,true),scout(12,0.75,110),scout(14,0.50,100)]},
		{"id":"first-rift","title":"The first rift","pace":"Boss milestone","goal":"Break the guards, defeat the boss, and survive its final field.","hint":"Guards protect the hull. Save your support weapons for an opening. The fight is not over when the hull breaks.","skill":"Finish with at least one targeted cannon left.","skill_key":"cannon_saved","guns":2,"missiles":6,"laser":1,"boss":true,"events":[scout(1,0.32,0,true,0.18),scout(1,0.68,0,true,0.18),{"at":2.0,"kind":"boss"}]},
		{
			"id":"crosswind","title":"Crosswind","pace":"Breather · Meteor shower",
			"goal":"Cross the meteor shower and reach clear space.",
			"hint":"The open lane alternates sides. Watch the next wave while the current wave passes. Releasing your finger stops firing; move between the gaps to leave the rocks intact.",
			"skill":"Pass without destroying an asteroid.","skill_key":"no_rock_kills","guns":1,"missiles":0,
			"events":[rock(1,0.17,125,31),rock(1,0.34,125),rock(1,0.50,125,31),rock(4,0.50,145,31),rock(4,0.66,145),rock(4,0.85,145,31),rock(7,0.16,135),rock(7,0.34,135,31),rock(7,0.50,135,31),rock(10,0.50,155,31),rock(10,0.66,155,31),rock(10,0.86,155),rock(13,0.17,150,31),rock(13,0.34,150),rock(13,0.50,150,31)]
		},
		{
			"id":"volatile-cargo","title":"Volatile cargo","pace":"Discovery · Comets",
			"goal":"Clear the two sentries beside the comet.",
			"hint":"A comet bursts when destroyed, taking nearby aliens with it. Fire from a safe distance: the same blast costs you a life without a shield. Its fragments also explode, including the smallest pieces.",
			"skill":"Destroy both sentries with comet explosions.","skill_key":"comet_kill","skill_target":2,"guns":0,"missiles":0,
			"events":[scout(0.5,0.42,0,false,0.30),scout(0.5,0.58,0,false,0.30),comet(0.5,0.50,0,31,0.44)]
		},
		{
			"id":"shower-windows","title":"Shower windows","pace":"Timing · Comet shower",
			"goal":"Survive the comet shower and its remaining fragments.",
			"hint":"Keep away from a comet before firing at it. The gaps are wide enough to cross without detonating anything. Your shield offers one safer crossing, but does not remove the next shower.",
			"skill":"Cross without detonating a comet.","skill_key":"no_comet_kills","guns":1,"missiles":0,
			"events":[pickup(0.3,0.50,"shield",0.88),comet(1,0.17,105),comet(1,0.34,105),comet(1,0.50,105),comet(4,0.50,120),comet(4,0.66,120),comet(4,0.85,120),comet(7,0.16,115,31),comet(7,0.34,115),comet(7,0.50,115),comet(10,0.50,130),comet(10,0.66,130),comet(10,0.85,130,31),comet(13,0.17,145,31),comet(13,0.34,145),comet(13,0.50,145)]
		},
		{
			"id":"return-fire","title":"Return fire","pace":"Discovery · Shield and comet",
			"goal":"Clear the sentry beyond the falling comet.",
			"hint":"Collect the shield, move under the comet and release your fire. The shield can send it back toward the sentry. Exploding it near the sentry is another solution. A blast beside you is dangerous after your shield expires.",
			"skill":"Destroy the sentry with a comet explosion.","skill_key":"comet_kill","guns":0,"missiles":0,
			"events":[pickup(0.3,0.50,"shield",0.88),scout(0.5,0.50,0,false,0.22),comet(1,0.50,105,20,0.62),rock(4,0.19,135),rock(4,0.81,135)]
		},
		{
			"id":"mixed-signals","title":"Mixed signals","pace":"Pressure · Mixed shower",
			"goal":"Intercept the scouts through the mixed shower.",
			"hint":"Rocks can block or reflect your laser. Comets are explosive ammunition. Follow the lowest scout while keeping your escape route clear; a targeted cannon can reach around an awkward rock.",
			"skill":"Keep one targeted cannon for the exit.","skill_key":"cannon_saved","guns":1,"missiles":3,"laser":1,
			"events":[rock(0.5,0.45,90,31),scout(1,0.24,65),comet(2,0.78,85),scout(4,0.72,70,true),rock(5,0.23,110),pickup(6,0.55,"shield",0.65),comet(7,0.50,105,31),scout(8,0.32,75),scout(10,0.77,80,true),rock(11,0.68,125),comet(13,0.20,115)]
		},
		{
			"id":"cold-calculus","title":"Cold calculus","pace":"Precision · Blast timing",
			"goal":"Clear the three sentries around the large comet.",
			"hint":"The large comet starts beside the sentries and drifts away. Prime it with a few shots, then finish it while the sentries are still inside its blast. Its children stay dangerous after the first explosion. Ordinary shots can still finish the mission.",
			"skill":"Catch all three sentries in comet explosions.","skill_key":"comet_kill","skill_target":3,"guns":1,"missiles":0,
			"events":[scout(0.5,0.30,0,false,0.23),scout(0.5,0.50,0,false,0.23),scout(0.5,0.70,0,false,0.23),comet(0.5,0.50,18,43,0.35)]
		},
		{
			"id":"two-anchors","title":"Two anchors","pace":"Tactical · Gravity reserves",
			"goal":"Intercept both descending lines.",
			"hint":"You have two independent gravity shots. Put a field ahead of the first line and save the other for the far lane. Your own fields still pull the ship; resist with taps when the supplied shield ends.",
			"skill":"Swallow at least four scouts with gravity.","skill_key":"gravity_kill","skill_target":4,"guns":1,"missiles":1,"gravity":20.0,
			"events":[pickup(0.3,0.50,"shield",0.88),scout(1,0.24,36,false,0.30),scout(1,0.28,36,false,0.20),scout(1,0.32,36,false,0.10),scout(9,0.76,36,false,0.30),scout(9,0.72,36,false,0.20),scout(9,0.68,36,false,0.10)]
		},
		{
			"id":"open-a-corridor","title":"Open a corridor","pace":"Ingenuity · Reflections",
			"goal":"Clear both sentries while the flanks fill with debris.",
			"hint":"The two stationary rocks have outward-facing slopes. Aim at each outer face to bank your laser toward its sentry. Bursts preserve laser time and keep the mirrors from drifting away. The arriving comets leave the middle lane clear.",
			"skill":"Destroy both sentries with reflected laser fire.","skill_key":"reflected_laser_kill","skill_target":2,"guns":0,"missiles":0,"laser":2,
			"events":[mirror(0.5,0.37,0.54,0.10,0.30),mirror(0.5,0.63,0.54,0.90,0.30),scout(0.5,0.10,0,false,0.30),scout(0.5,0.90,0,false,0.30),comet(7,0.13,100),comet(10,0.87,110),rock(13,0.16,120),rock(16,0.84,120)]
		},
		{
			"id":"storm-seam","title":"Storm seam","pace":"Pressure · Mixed shower",
			"goal":"Stop both scout lines and survive the mixed shower.",
			"hint":"Use the explosive comets to open space, the shield to cross a dangerous lane, and an electron shot if several threats converge. The lowest scout still comes first. Save some equipment for the second line.",
			"skill":"Finish with a targeted cannon in reserve.","skill_key":"cannon_saved","guns":2,"missiles":3,"laser":1,"gravity":10.0,
			"events":[rock(0.5,0.47,90,31),scout(1,0.27,70,true),scout(2,0.32,75),comet(3,0.72,100,31),scout(4,0.37,80),rock(6,0.17,120),pickup(7,0.55,"shield",0.65),scout(10,0.76,75,true),scout(11,0.70,80),comet(12,0.30,110,31),scout(13,0.64,85),rock(15,0.84,135),comet(17,0.50,115)]
		},
		{
			"id":"comet-forge","title":"The comet forge","pace":"Boss milestone · Precision",
			"goal":"Turn the forge's own comets against it, then survive the final blast.",
			"hint":"Its shield never drops. Ordinary weapons cannot damage it. Shoot a comet while its center is still inside the shield and its outer edge has emerged. That comet's explosion reaches the hull. Each comet family can hurt the forge once: wait for the next throw rather than chasing its fragments.",
			"skill":"Defeat the forge without losing a hull life.","skill_key":"no_hull_hits","guns":2,"missiles":0,"laser":1,"boss":true,
			"events":[pickup(0.3,0.50,"shield",0.88),{"at":1.5,"kind":"boss","boss_kind":"comet"}]
		}
	]
