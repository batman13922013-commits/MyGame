extends Node
var m
var scrap = 60
var bag = false
var minigun = false
var phone = false
var tnt = 1
var truck_hp = 100.0
var armor = 1.0
var speed = 5.0
var people = {}
var sub: Label
var box_ui: VBoxContainer
var sub_t = 0.0
var help_t = 0.0
var sens = 1.0
var intro = false

func _ready():
	sub = Label.new()
	sub.position = Vector2(300, 780)
	sub.custom_minimum_size = Vector2(1000, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	m.ui.add_child(sub)
	m.lang.item_selected.connect(translate)

func translate(_i):
	for c in m.menu.get_children():
		if c is Button and not c is OptionButton and not c is CheckBox:
			if not c.has_meta("t"):
				c.set_meta("t", c.text.split(" / "))
			c.text = c.get_meta("t")[m.lang.selected]
	m.mic_on.text = m.tr2("میکروفون: زامبی‌ها می‌شنوند", "Microphone: zombies hear you")
	m.pw.placeholder_text = m.tr2("رمز (اختیاری)", "Password (optional)")
	m.ip.placeholder_text = m.tr2("IP میزبان", "Host IP")
	for i in 3:
		m.diff.set_item_text(i, m.tr2(["آسان", "معمولی", "کابوس"][i], ["Easy", "Normal", "Nightmare"][i]))

func say(fa, en):
	sub.text = m.tr2(fa, en)
	sub_t = 5.0
	var voices = DisplayServer.tts_get_voices_for_language("en")
	if voices.size() > 0:
		DisplayServer.tts_stop()
		DisplayServer.tts_speak(en, voices[0], int(db_to_linear(AudioServer.get_bus_volume_db(0)) * 100))

func capacity():
	return 8 if bag else 3

func can_drive():
	if truck_hp <= 0:
		return false
	for p in people.values():
		if p.state == 1:
			return false
	return true

func close():
	if box_ui:
		box_ui.queue_free()
		box_ui = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func panel(title, items):
	close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	box_ui = VBoxContainer.new()
	box_ui.position = Vector2(560, 160)
	box_ui.custom_minimum_size = Vector2(480, 0)
	m.ui.add_child(box_ui)
	var l = Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 30)
	box_ui.add_child(l)
	for it in items:
		var b = Button.new()
		b.text = it[0]
		b.pressed.connect(it[1])
		box_ui.add_child(b)
	var x = Button.new()
	x.text = m.tr2("بستن", "Close")
	x.pressed.connect(close)
	box_ui.add_child(x)
	return box_ui

func buy(cost, what):
	if scrap < cost:
		say("فروشنده: اسکرپت کافی نیست رفیق.", "Dealer: Not enough scrap, friend.")
		return
	scrap -= cost
	match what:
		"ammo": m.ammo += 60
		"tnt": tnt += 1
		"bag": bag = true
		"mini": minigun = true
		"phone": phone = true
		"food":
			m.food = 100.0
			m.water = 100.0
		_: upgrade.rpc_id(1, what)
	say("فروشنده: معامله‌ی خوبی بود. زنده بمون.", "Dealer: Good deal. Stay alive.")

func shop():
	var items = []
	for d in [["۶۰ تیر", "60 ammo", 20, "ammo"], ["دینامیت", "Dynamite", 25, "tnt"], ["آب و غذا", "Food and water", 10, "food"], ["کوله‌پشتی", "Backpack", 40, "bag"], ["مینی‌گان (کلید ۴)", "Minigun (key 4)", 150, "mini"], ["کافی‌نت: سفارش گوشی", "Net cafe: order a phone", 30, "phone"], ["تعمیر کامیون", "Repair truck", 15, "repair"], ["زره کامیون", "Truck armor", 60, "armor"], ["موتور قوی‌تر", "Better engine", 80, "engine"]]:
		items.append([m.tr2(d[0], d[1]) + "  (%d)" % d[2], buy.bind(d[2], d[3])])
	panel(m.tr2("فروشنده: چی می‌خوای؟  اسکرپ: %d", "Dealer: What do you need?  Scrap: %d") % scrap, items)

func settings():
	var p = panel(m.tr2("تنظیمات", "Settings"), [
		[m.tr2("تمام‌صفحه", "Fullscreen"), toggle_full],
		[m.tr2("کیفیت بالا / سبک", "High / low quality"), toggle_quality]])
	for d in [[m.tr2("صدا", "Volume"), 0.0, 1.0, db_to_linear(AudioServer.get_bus_volume_db(0)), func(v): AudioServer.set_bus_volume_db(0, linear_to_db(v))], [m.tr2("حساسیت موس", "Mouse sensitivity"), 0.3, 2.5, sens, func(v): sens = v]]:
		var l = Label.new()
		l.text = d[0]
		p.add_child(l)
		var s = HSlider.new()
		s.min_value = d[1]
		s.max_value = d[2]
		s.step = 0.05
		s.value = d[3]
		s.value_changed.connect(d[4])
		p.add_child(s)

func _input(e):
	if not m.playing or not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_ESCAPE: settings()
		KEY_B:
			if posmod(int(-m.me.position.z / 50.0), 20) == 3:
				shop()
			else:
				say("فروشگاه فقط در شهر امن است.", "Shops are only in safe towns.")
		KEY_G:
			if tnt > 0:
				tnt -= 1
				boom.rpc(m.me.position)
		KEY_R:
			if m.me.position.distance_to(m.truck.position) < 6:
				buy(15, "repair")
		KEY_P:
			if phone:
				call_friend.rpc(int(m.me.position.distance_to(m.truck.position)))
			else:
				say("گوشی نداری. از کافی‌نت سفارش بده.", "No phone. Order one at the net cafe.")

@rpc("any_peer", "call_local", "reliable")
func call_friend(dist):
	say("📞 بازیکن %d: من %d متری کامیونم!" % [multiplayer.get_remote_sender_id(), dist], "📞 Player %d: I am %d m from the truck!" % [multiplayer.get_remote_sender_id(), dist])
	m.play("heart")

@rpc("any_peer", "call_local", "reliable")
func upgrade(what):
	if not multiplayer.is_server():
		return
	if what == "repair": truck_hp = 100.0
	if what == "armor": armor = max(armor * 0.6, 0.2)
	if what == "engine": speed = min(speed + 1.5, 9.5)

@rpc("any_peer", "call_local", "reliable")
func boom(pos):
	m.play("shot")
	m.shake = 1.0
	var l = OmniLight3D.new()
	l.position = pos + Vector3(0, 2, 0)
	l.light_color = Color(1, 0.5, 0.1)
	l.light_energy = 16
	l.omni_range = 25
	m.add_child(l)
	get_tree().create_timer(0.3).timeout.connect(l.queue_free)
	if not multiplayer.is_server():
		return
	m.noise(pos, 60.0)
	for p in people.values():
		if p.state == 0 and p.node.position.distance_to(pos) < 7:
			p.state = 1
	for z in m.zombies.values():
		if not z.boss and z.node.position.distance_to(pos) < 9:
			z.dead = true

@rpc("authority", "unreliable_ordered")
func sync(hp, list):
	truck_hp = hp
	for d in list:
		if people.has(d[0]):
			people[d[0]].node.position = d[1]
			people[d[0]].state = d[2]

func _physics_process(delta):
	if not m.playing:
		return
	sub_t -= delta
	if not intro:
		intro = true
		say("اینجا منطقهٔ ممنوعه است. کامیون را به آخر جاده برسان و ساکت بمان.", "This is the forbidden zone. Get the truck to the end of the road, and stay quiet.")
	if sub_t <= 0:
		sub.text = ""
	for k in 5:
		var i = 7 + 12 * k
		if m.chunks.has(i) and not people.has(i):
			var n = Node3D.new()
			m.add_child(n)
			n.position = Vector3(12, 0, -50.0 * i - 25)
			m.humanoid(n, Color(0.6, 0.45, 0.1), Color(0.65, 0.45, 0.35), false)
			var wall = m.box(m, Vector3(9, 2, n.position.z), Vector3(0.3, 4, 4), Color(0.3, 0.18, 0.08))
			people[i] = {"node": n, "wall": wall, "state": 0}
	for p in people.values():
		if p.state > 0 and is_instance_valid(p.wall):
			p.wall.queue_free()
			say("نجات‌یافته: ممنون! صبر کن تا سوار شوم.", "Survivor: Thank you! Wait for me to get on.")
		if p.state == 0 and p.node.position.distance_to(m.me.position) < 12 and sub_t <= 0:
			say("کمک! با دینامیت (G) راه را باز کن!", "Help! Blast the barricade with dynamite (G)!")
	if not multiplayer.is_server():
		return
	help_t -= delta
	var seat = 0
	var list = []
	for id in people:
		var p = people[id]
		if p.state == 1:
			var goal = m.truck.position + Vector3(0, 0, 3)
			p.node.position = p.node.position.move_toward(goal, 4.0 * delta)
			if p.node.position.distance_to(goal) < 1.0:
				p.state = 2
		if p.state == 2:
			p.node.position = m.truck.position + Vector3(-0.9 if seat % 2 == 0 else 0.9, 1.15, 1.0 + seat * 0.6)
			seat += 1
			if help_t <= 0:
				for z in m.zombies.values():
					if not z.dead and not z.boss and z.node.position.distance_to(p.node.position) < 18:
						z.dead = true
						break
		list.append([id, p.node.position, p.state])
	if help_t <= 0:
		help_t = 4.0
	for z in m.zombies.values():
		if not z.dead and z.node.position.distance_to(m.truck.position) < 4:
			truck_hp = max(truck_hp - 1.5 * armor * delta, 0)
	sync.rpc(truck_hp, list)

func toggle_full():
	var full = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func toggle_quality():
	var e = m.get_viewport().world_3d.environment
	e.volumetric_fog_enabled = not e.volumetric_fog_enabled
	e.ssr_enabled = e.volumetric_fog_enabled
	e.ssil_enabled = e.volumetric_fog_enabled
