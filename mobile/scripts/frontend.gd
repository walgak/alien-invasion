extends Control
const Bubble = preload("res://scripts/menu_glass.gd")
const Blur = preload("res://shaders/menu_blur.gdshader")
const Manual = preload("res://scripts/flight_manual.gd")
const Deck = preload("res://scripts/ui_theme.gd")
const RESULT_METRICS := ["Time flown", "Bosses defeated", "Furthest boss", "Scouts intercepted", "Scouts escaped"]
const FEAT_METRICS := ["Clean formations", "Boss hits with returned rocks", "Reflected laser kills", "Comet Forge overloads"]
const DIFFICULTY_DESCRIPTIONS := {
	"extreme_easy": "Gentler flight with live tips",
	"easy": "Fewer hazards and more shields",
	"normal": "Standard enemy pressure",
	"hard": "Faster attacks and fewer shields",
	"extreme": "The most intense encounters",
}
var game: Node2D
var page := "home"
var return_page := "home"
var blur_amount := 0.0
var blur := ColorRect.new()
var blur_finish := ShaderMaterial.new()
var content := Control.new()
var title := Label.new()
var subtitle := Label.new()
var buttons: Array[Button] = []
var scroll := ScrollContainer.new()
var reading := RichTextLabel.new()
var tribute := Label.new()
var overline := Label.new()
var footer := Label.new()
var last_key := ""
var reward_action := ""
var difficulty_mode := "endless"
var difficulty_return := "settings"
var preview_message := ""
var abandon_destination := ""
var abandon_origin := ""
var abandon_boss := ""
var pilot_log_return := "home"
var result_score := Label.new()
var result_record := Label.new()
var result_card := PanelContainer.new()
var result_values: Array[Label] = []
var feat_card := PanelContainer.new()
var feat_values: Array[Label] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Deck.make()
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur_finish.shader = Blur
	blur.material = blur_finish
	add_child(blur)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	for label in [title,subtitle,tribute,overline,footer,result_score,result_record]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(label)
	title.add_theme_font_size_override("font_size",34)
	title.add_theme_font_override("font",Deck.DISPLAY)
	title.add_theme_color_override("font_color",Deck.INK)
	subtitle.add_theme_font_size_override("font_size",16)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_color_override("font_color",Deck.MUTED)
	overline.add_theme_font_override("font",Deck.DISPLAY)
	overline.add_theme_font_size_override("font_size",14)
	overline.add_theme_color_override("font_color",Deck.ACCENT)
	footer.add_theme_font_size_override("font_size",14)
	footer.add_theme_color_override("font_color",Deck.MUTED)
	tribute.text = "developed with Godot Engine"
	tribute.add_theme_font_size_override("font_size",12)
	tribute.add_theme_color_override("font_color",Color("657b8c"))
	content.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	reading.bbcode_enabled = true
	reading.fit_content = true
	reading.scroll_active = false
	reading.add_theme_font_size_override("normal_font_size",17)
	reading.add_theme_font_size_override("bold_font_size",18)
	scroll.add_child(reading)
	result_score.accessibility_name = "Final score"
	result_score.add_theme_font_override("font",Deck.DISPLAY)
	result_score.add_theme_font_size_override("font_size",68)
	result_record.add_theme_font_size_override("font_size",18)
	build_stat_card(result_card, RESULT_METRICS, result_values)
	build_stat_card(feat_card, FEAT_METRICS, feat_values)
	for i in range(16):
		var button := Bubble.new()
		content.add_child(button)
		buttons.append(button)
		button.pressed.connect(func(): activate(i))
	refresh()

func build_stat_card(card: PanelContainer, metrics: Array, values: Array[Label]) -> void:
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color(0.02,0.065,0.10,0.88)
	surface.border_color = Color(0.38,0.67,0.76,0.42)
	surface.set_corner_radius_all(24)
	surface.set_border_width_all(1)
	surface.content_margin_left = 22.0
	surface.content_margin_right = 22.0
	surface.content_margin_top = 13.0
	surface.content_margin_bottom = 13.0
	card.add_theme_stylebox_override("panel",surface)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(card)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",1)
	card.add_child(grid)
	for metric in metrics:
		var caption := Label.new()
		caption.text = metric
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_theme_font_size_override("font_size",16)
		caption.add_theme_color_override("font_color",Color("b6c8d2"))
		grid.add_child(caption)
		var value := Label.new()
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.add_theme_font_override("font",Deck.DISPLAY)
		value.add_theme_font_size_override("font_size",20)
		value.add_theme_color_override("font_color",Deck.INK)
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		grid.add_child(value)
		values.append(value)

func effective_page() -> String:
	if game.encounter == "practice" and game.state in [game.State.WON, game.State.LOST]:
		return "practice_report"
	if game.state == game.State.PAUSED and page == "home": return "paused"
	if game.state == game.State.LOST and page != "difficulty": return "lost"
	return page

func open_page(next: String) -> void:
	# Retired routes can remain in an old caller or save without exposing a
	# removed campaign screen or interrupting the infinite-flight menu.
	page = "home" if next in ["levels","mission_brief","mission_complete","difficulty_conflict"] else next
	preview_message = ""
	refresh()

func home() -> void:
	page = "home"
	game.show_title()
	refresh()

func ask_to_abandon(destination: String, kind: String = "") -> void:
	abandon_origin = page
	abandon_destination = destination
	abandon_boss = kind
	open_page("abandon")

func show_reward(action: String) -> void:
	reward_action = action
	game.pause_run()
	open_page("reward")

func presentation_busy() -> bool:
	return game.state == game.State.LOST and (game.death_time > 0.0 or not game.gravity_fields.exits.is_empty() or not game.gravity_fields.shockwaves.is_empty() or not game.gravity_fields.collapses.is_empty())

func _process(delta: float) -> void:
	var report: bool = game.state == game.State.LOST or (game.state == game.State.WON and game.encounter == "practice")
	var next := 1.0 if (game.state == game.State.MENU and page != "home") or game.state == game.State.PAUSED or report else 0.0
	blur_amount = 0.0 if presentation_busy() else lerpf(blur_amount,next,1.0-exp(-delta*16.0))
	blur.visible = blur_amount > 0.001
	blur.size = game.view_size
	blur_finish.set_shader_parameter("amount",blur_amount)
	content.modulate.a = smoothstep(0.0,0.8,blur_amount) if report else 1.0
	if effective_page()=="home":
		buttons[0].modulate.a = 0.72+sin(game.visual_time*1.8)*0.14
	queue_redraw()
	var key := "%d:%s:%s:%s:%s:%s" % [game.state,page,str(game.view_size),str(game.progress.difficulty_for("endless")),str(presentation_busy()),str(game.progress.light_controls())]
	if key != last_key:
		last_key = key
		refresh()

func put(index: int, text: String, y: float, width: float = -1.0, x: float = -1.0, height: float = 56.0) -> void:
	var button := buttons[index]
	button.text = text
	button.visible = true
	button.disabled = false
	button.size = Vector2(size.x-80.0 if width < 0.0 else width,height)
	button.position = Vector2((size.x-button.size.x)*0.5 if x < 0.0 else x,y)
	button.accent = index == 0

func refresh() -> void:
	if not is_inside_tree(): return
	size = game.view_size
	content.size = size
	title.add_theme_font_size_override("font_size",34)
	subtitle.add_theme_font_size_override("font_size",16)
	for button in buttons:
		button.hide()
		button.icon_kind = ""
		button.card_index = -1
		button.medals = 0
		button.accent = false
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.tooltip_text = ""
		button.accessibility_name = ""
		button.light_mode = game.progress.light_controls()
		button.add_theme_font_size_override("font_size",18)
		button.add_theme_font_override("font",Deck.BODY)
	scroll.hide()
	tribute.hide()
	overline.hide()
	footer.hide()
	result_score.hide()
	result_record.hide()
	result_card.hide()
	feat_card.hide()
	title.hide()
	subtitle.hide()
	var practice_complete: bool = game.state == game.State.WON and game.encounter == "practice"
	content.visible = (game.state in [game.State.MENU,game.State.PAUSED,game.State.LOST] or practice_complete) and not presentation_busy()
	if not content.visible: return
	var current := effective_page()
	var top: float = game.top_inset+55.0
	var bottom: float = size.y-game.bottom_inset
	overline.position = Vector2(32,top-20)
	overline.size = Vector2(size.x-64,22)
	overline.text = "MATTIT STUDIO  /  FLIGHT OPERATIONS"
	overline.show()
	title.show()
	subtitle.show()
	title.position = Vector2(24,top)
	title.size = Vector2(size.x-48,52)
	subtitle.position = Vector2(35,top+62)
	subtitle.size = Vector2(size.x-70,68)
	match current:
		"home":
			overline.text = "M A T T I T   S T U D I O"
			overline.position.y = top+8
			title.text = "SPACE WARP"
			title.position = Vector2(20,top+37)
			title.size = Vector2(size.x-40,100)
			title.add_theme_font_size_override("font_size",78 if size.x>=500 else 65)
			subtitle.text = "E N D L E S S   F R O N T I E R"
			subtitle.position.y = top+143
			subtitle.add_theme_font_size_override("font_size",12)
			put(0,"TAP TO BEGIN INFINITE FLIGHT",bottom-248,-1,-1,50)
			buttons[0].add_theme_font_override("font",Deck.DISPLAY)
			buttons[0].add_theme_font_size_override("font_size",20)
			buttons[0].lens.hide()
			var row_width := minf(size.x-80.0,380.0)
			var gap := 16.0
			var width := (row_width-gap)*0.5
			var left := (size.x-row_width)*0.5
			put(2,"Pilot Log",bottom-166,width,left,68)
			put(1,"Settings",bottom-166,width,left+width+gap,68)
			var difficulty: String = game.progress.difficulty_for("endless")
			footer.text = "%s BEST    %06d" % [game.Difficulty.label(difficulty).to_upper(),game.progress.best_for(game.flight_record_key(difficulty))]
			footer.position = Vector2(30,bottom-76)
			footer.size = Vector2(size.x-60,24)
			footer.show()
			tribute.show()
			tribute.position = Vector2(30,bottom-44)
			tribute.size = Vector2(size.x-60,30)

		"settings":
			show_settings(top,bottom)
		"pilot_log":
			show_pilot_log(top,bottom)
		"help":
			title.text = "How to play"
			subtitle.text = "Your complete flight manual"
			scroll.show()
			scroll.position = Vector2(35,top+130)
			scroll.size = Vector2(size.x-70,bottom-top-215)
			reading.custom_minimum_size = Vector2(scroll.size.x-18,0)
			reading.text = Manual.TEXT
			put(15,"Back to settings",bottom-70)
		"difficulty_first", "difficulty":
			title.text = "Choose your difficulty" if current=="difficulty_first" else "Difficulty"
			title.add_theme_font_size_override("font_size",28)
			subtitle.text = "You can change this later in Settings." if current=="difficulty_first" else "Applies to the next flight."
			if not preview_message.is_empty():
				subtitle.text += "\n"+preview_message
			subtitle.size.y = 90
			var chosen: String = game.progress.difficulty_for("endless")
			for i in range(game.Difficulty.ORDER.size()):
				var key: String = game.Difficulty.ORDER[i]
				var choice: String = game.Difficulty.label(key)+(" · Selected" if key==chosen else "")
				put(i,"%s\n%s" % [choice,DIFFICULTY_DESCRIPTIONS[key]],top+159+i*69,-1,-1,62)
				buttons[i].add_theme_font_size_override("font_size",16)
				buttons[i].accent = key==chosen
			if current=="difficulty":
				put(15,"Back",bottom-70)
		"paused":
			overline.hide()
			title.hide()
			subtitle.hide()
			put(1,"",size.y*0.48,76,size.x*0.5-100,76)
			put(2,"",size.y*0.48,76,size.x*0.5+24,76)
			put(0,"Tap anywhere to continue",size.y*0.48+88,minf(size.x-80,320),-1,48)
			buttons[0].lens.hide()
			buttons[0].add_theme_font_size_override("font_size",16)
			buttons[1].icon_kind = "settings"
			buttons[1].tooltip_text = "Settings"
			buttons[1].accessibility_name = "Settings"
			buttons[2].icon_kind = "home"
			buttons[2].tooltip_text = "Home"
			buttons[2].accessibility_name = "End flight and go Home"
		"abandon":
			var in_practice: bool = game.tutorial.active or game.encounter == "practice"
			title.text = "Leave practice?" if in_practice else "End this flight?"
			subtitle.text = "Your current practice will end." if in_practice else "Your current run will end. Your personal best is saved."
			var y := size.y * 0.48
			put(0,"Stay paused",y)
			match abandon_destination:
				"tutorial": put(1,"Start tutorial",y+76)
				"practice": put(1,"Practice "+boss_title(abandon_boss),y+76)
				_: put(1,"Back to Home",y+76)
		"tutorial_complete":
			var learned_essentials: bool = game.tutorial.route == game.tutorial.ESSENTIALS
			title.text = "Ready to fly"
			subtitle.text = "You’ve learned the basics. The full tutorial covers shields, lasers, and more." if learned_essentials else "Training complete. Take flight, practice again or return home."
			put(0,"Infinite run",size.y*0.40)
			put(1,"Full tutorial" if learned_essentials else "Try tutorial again",size.y*0.40+72)
			put(15,"Back to Home",size.y*0.40+158)
		"reward":
			title.text = "Resupply"
			subtitle.text = preview_message if not preview_message.is_empty() else "Your %s supply is empty. Flight is paused." % reward_action
			put(0,"Watch an ad",size.y*0.42)
			put(1,"Purchase ammunition",size.y*0.42+76)
			put(15,"Back to pause",size.y*0.42+166)
		"lost":
			show_flight_result(top,bottom)
		"practice_report":
			show_practice_result(top,bottom)
	for button in buttons:
		if button != buttons[0] or current not in ["home","paused"]: button.lens.show()
		button.modulate.a = 1.0
	queue_redraw()

func show_settings(top: float, bottom: float) -> void:
	title.text = "Settings"
	var reduced: bool = game.progress.reduced_effects
	subtitle.text = "Reduced effects softens flashes and distortion and turns off screen shake."
	subtitle.visible = reduced
	var row := clampf((bottom-top-255.0)/7.0,40.0,54.0)
	var y := top+126.0
	var width := (size.x-92.0)*0.5
	var right := 52.0+width
	put(8,"Difficulty",y,-1,-1,row)
	y += row+21.0
	put(9,"Music · "+("On" if game.progress.music_enabled else "Off"),y,width,40,row)
	put(0,"Effects · "+("On" if game.progress.sound_enabled else "Off"),y,width,right,row)
	y += row+9.0
	put(1,"Vibration · "+("On" if game.progress.vibration_enabled else "Off"),y,width,40,row)
	var shake := "On" if game.progress.screen_shake_enabled and not reduced else "Off"
	put(2,"Screen shake · "+shake,y,width,right,row)
	buttons[2].disabled = reduced
	y += row+21.0
	put(7,"Appearance · "+game.progress.appearance.capitalize(),y,width,40,row)
	put(10,"Reduced effects · "+("On" if reduced else "Off"),y,width,right,row)
	y += row+9.0
	var laser := "Reduced" if reduced else ("Full" if game.progress.laser_brightness>0.7 else "Soft")
	var distortion := "Reduced" if reduced else ("Full" if game.progress.distortion_strength>0.7 else "Soft")
	put(3,"Laser · "+laser,y,width,40,row)
	put(4,"Distortion · "+distortion,y,width,right,row)
	buttons[3].disabled = reduced
	buttons[4].disabled = reduced
	y += row+21.0
	put(5,"How to play",y,width,40,row)
	put(6,"Tutorial",y,width,right,row)
	if game.state == game.State.PAUSED:
		put(11,"Pilot Log",y+row+9.0,-1,-1,row)
	for slot in range(12):
		buttons[slot].add_theme_font_size_override("font_size",16)
	put(15,"Back to Home" if game.state == game.State.MENU else "Back to pause",bottom-70)

func boss_title(kind: String) -> String:
	var name: String = game.interface.BOSS_NAMES.get(kind, "")
	return "Leviathan" if kind == "colossus" else name.capitalize()

func show_pilot_log(top: float, bottom: float) -> void:
	title.text = "Pilot Log"
	subtitle.text = "Reach a boss in infinite flight to unlock practice."
	var kinds: Array = game.progress.BOSS_LOG_KINDS
	var y := top+125.0
	var row := clampf((bottom-y-226.0)/float(kinds.size())-10.0,42.0,57.0)
	for i in range(kinds.size()):
		var kind: String = kinds[i]
		var unlocked: bool = game.progress.boss_unlocked(kind)
		var name := boss_title(kind)
		var details := "Locked"
		if unlocked:
			var entry: Dictionary = game.progress.boss_log[kind]
			details = "Flight wins %d · Practice clears %d" % [entry.victories,entry.practice_victories]
			name = "Practice " + name
		put(i,name+"\n"+details,y,-1,-1,row)
		buttons[i].add_theme_font_size_override("font_size",16)
		buttons[i].disabled = not unlocked
		buttons[i].accent = false
		y += row+10.0

	for i in range(feat_values.size()):
		feat_values[i].text = str(game.progress.pilot_feats.get(game.progress.PILOT_FEAT_KEYS[i],0))
	feat_card.position = Vector2(40,y+12.0)
	feat_card.size = Vector2(size.x-80,0)
	feat_card.show()
	var back := "Back to settings" if pilot_log_return == "settings" else "Back to Home"
	put(15,back,bottom-70)

func show_practice_result(top: float, bottom: float) -> void:
	var won: bool = game.state == game.State.WON
	var seconds := maxi(0,floori(game.elapsed))
	top += minf(86.0,maxf(0.0,(bottom-top-600.0)*0.28))
	overline.text = "%s  /  BOSS PRACTICE" % game.Difficulty.label(game.run_difficulty).to_upper()
	overline.position.y = top-20
	title.text = "Practice cleared" if won else "Practice ended"
	title.position.y = top
	var details := "%s\n%d:%02d flown" % [boss_title(game.practice_kind),seconds / 60,seconds % 60]
	subtitle.text = details if won else details+"\n"+game.loss_reason
	subtitle.position.y = top+62
	subtitle.size.y = 118.0
	var y := maxf(top+205.0,bottom-246.0)
	put(0,"Retry practice",y)
	put(15,"Back to Pilot Log",y+72.0)

func show_flight_result(top: float, bottom: float) -> void:
	var extra_height := maxf(0.0,bottom-top-660.0)
	top += minf(86.0,extra_height*0.28)
	overline.text = "%s  /  INFINITE FLIGHT" % game.Difficulty.label(game.run_difficulty).to_upper()
	overline.position.y = top-20
	title.text = "Flight report"
	title.position.y = top
	result_score.text = "%06d" % game.score
	result_score.position = Vector2(32,top+53)
	result_score.size = Vector2(size.x-64,76)
	result_score.show()

	var delta: int = game.score - game.best_at_start
	var personal_best := delta > 0
	result_score.add_theme_color_override("font_color",Deck.ACCENT if personal_best else Deck.INK)
	if personal_best:
		result_record.text = "NEW PERSONAL BEST" if game.best_at_start == 0 else "NEW PERSONAL BEST  ·  +%d" % delta
	elif game.best_at_start == 0:
		result_record.text = "No personal best yet"
	elif delta == 0:
		result_record.text = "PERSONAL BEST MATCHED"
	else:
		result_record.text = "%d points below your best" % -delta
	result_record.add_theme_color_override("font_color",Deck.ACCENT if personal_best else Color("b6c8d2"))
	result_record.position = Vector2(32,top+127)
	result_record.size = Vector2(size.x-64,28)
	result_record.show()

	var seconds := maxi(0,floori(game.elapsed))
	var boss_name := boss_title(game.last_boss_reached)
	if boss_name.is_empty():
		boss_name = "Before the first boss"
	var values := [
		"%d:%02d" % [seconds / 60,seconds % 60],
		str(game.bosses_defeated + game.colossi_defeated),
		boss_name,
		str(game.run_events.get("enemy_destroyed",0)),
		str(game.run_events.get("alien_escaped",0)),
	]
	for i in range(result_values.size()):
		result_values[i].text = values[i]
	result_card.position = Vector2(40,top+169)
	result_card.size = Vector2(size.x-80,0)
	result_card.show()

	subtitle.text = game.loss_reason+"\n"+game.loss_quip
	if game.suggest_difficulty:
		subtitle.text += "\nEasy with Hints gives you more time to react."
	subtitle.position = Vector2(40,top+348)
	subtitle.size = Vector2(size.x-80,88)
	var y := maxf(top+442,bottom-232-minf(84.0,extra_height*0.22))
	put(0,"Try again",y)
	var difficulty := "Adjust difficulty" if game.suggest_difficulty else "Difficulty"
	if game.progress.boss_unlocked(game.last_boss_reached):
		put(3,"Practice "+boss_name,y+72)
		var width := (size.x-92.0)*0.5
		put(2,difficulty,y+144,width,40)
		put(1,"Back to Home",y+144,width,52+width)
	else:
		put(2,difficulty,y+72)
		put(1,"Back to Home",y+144)

func _draw() -> void:
	if not content.visible: return
	var current := effective_page()
	var ink := Color(0.48,0.72,0.79,0.22)
	# Thin datum rules frame the ship without competing with the flight scene.
	if current == "home":
		var mid := size.x*0.5
		var y: float = game.top_inset+248.0
		draw_line(Vector2(36,y),Vector2(mid-18,y),ink,1,true)
		draw_line(Vector2(mid+18,y),Vector2(size.x-36,y),ink,1,true)
		draw_circle(Vector2(mid,y),2,Deck.ACCENT)
	elif current not in ["paused","lost","practice_report"]:
		var y: float = game.top_inset+180.0
		draw_line(Vector2(36,y),Vector2(size.x-36,y),ink,1,true)

func activate(index: int) -> void:
	if index < 0 or index >= buttons.size() or not buttons[index].visible or buttons[index].disabled or presentation_busy():
		return
	var current := effective_page()
	match current:
		"home":
			if index == 0: game.begin_launch()
			elif index == 1:
				return_page = "home"
				open_page("settings")
			elif index == 2:
				pilot_log_return = "home"
				open_page("pilot_log")
		"settings":
			match index:
				0: game.toggle_sound()
				1: game.toggle_vibration()
				2: game.toggle_screen_shake()
				3: game.toggle_laser_brightness()
				4: game.toggle_distortion()
				5: open_page("help")
				6:
					if game.state==game.State.PAUSED: ask_to_abandon("tutorial")
					else: game.begin_launch(-1,true)
				7: game.progress.cycle_appearance()
				8:
					difficulty_mode = "endless"
					difficulty_return = "settings"
					open_page("difficulty")
				9: game.toggle_music()
				10: game.toggle_reduced_effects()
				11:
					pilot_log_return = "settings"
					open_page("pilot_log")
				15: open_page(return_page)
			refresh()
		"pilot_log":
			if index == 15:
				open_page(pilot_log_return)
			elif index < game.progress.BOSS_LOG_KINDS.size():
				var kind: String = game.progress.BOSS_LOG_KINDS[index]
				if game.state == game.State.PAUSED: ask_to_abandon("practice",kind)
				else: game.begin_boss_practice(kind)
		"help": open_page("settings")
		"difficulty_first", "difficulty":
			if index<game.Difficulty.ORDER.size():
				var old: String = game.progress.difficulty_for("endless")
				var chosen: String = game.Difficulty.ORDER[index]
				game.progress.set_difficulty(chosen,"endless")
				game.difficulty_ack_mode = "endless"
				if current=="difficulty_first":
					if not game.progress.onboarding_seen: game.begin_launch(-1,true,false,true)
					else: home()
				else:
					preview_message = game.Difficulty.response(old,chosen)
					refresh()
			else: open_page(difficulty_return)
		"paused":
			if index == 0:
				page = "home"
				game.resume_run(true)
			elif index == 1:
				return_page = "home"
				open_page("settings")
			elif index == 2: ask_to_abandon("home")
		"abandon":
			if index == 0:
				open_page(abandon_origin)
			elif index == 1:
				match abandon_destination:
					"tutorial": game.begin_launch(-1,true)
					"practice": game.begin_boss_practice(abandon_boss)
					_: home()
		"reward":
			if index == 15: open_page("home")
			else:
				preview_message = "Ads are not connected yet. No reward has been claimed." if index == 0 else "Purchases are not connected yet. Nothing has been charged."
				refresh()
		"tutorial_complete":
			if index == 0: game.begin_launch()
			elif index == 1: game.begin_launch(-1,true)
			else: home()
		"lost":
			if index == 0: game.begin_launch()
			elif index == 3: game.begin_boss_practice(game.last_boss_reached)
			elif index==2:
				difficulty_mode = "endless"
				difficulty_return = "lost"
				open_page("difficulty")
			elif index == 1: home()
		"practice_report":
			if index == 0: game.begin_boss_practice(game.practice_kind)
			elif index == 15:
				home()
				pilot_log_return = "home"
				open_page("pilot_log")
