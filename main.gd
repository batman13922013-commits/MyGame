extends Node3D
var end_z := -9000.0
var chunks := {}
var used := {}
var mats := {}
var rain: GPUParticles3D
var moon: DirectionalLight3D
var post: ShaderMaterial
var ips: Label
var bob := 0.0
var dip := 0.0
var shake := 0.0
var air := false
var upnp_thread: Thread
var gun := 0
var extra
var chase: Camera3D
var view3 := true
var kmh := 0.0
var clock := 0.0
var bg: TextureRect
var cool := 0.0
var beat := 0.0
const PORT := 24560
var me: CharacterBody3D
var cam: Camera3D
var truck: Node3D
var ui := CanvasLayer.new()
var menu: VBoxContainer
var hud: Label
var scare: Label
var ip: LineEdit
var pw: LineEdit
var diff: OptionButton
var lang: OptionButton
var mic_on: CheckBox
var mic_sens: HSlider
var mic: AudioEffectCapture
var playing := false
var password := ""
var zombies := {}
var peers := {}
var next_id := 0
var fuel := 30.0
var truck_z := 0.0
var boss_hp := 600
var spawn_t := 3.0
var carried := 0
var ammo := 90
var hp := 100.0
var stamina := 100.0
var food := 100.0
var water := 100.0
var warned := false
var won := false
var send_t := 0.0
var msg_t := 0.0
var supplies: Array = []
var sounds := {}

func tr2(fa: String, en: String) -> String:
	return fa if lang.selected == 0 else en

func mat(c: Color, glow := 0.0, rough := 0.8) -> StandardMaterial3D:
	var key := str(c, glow, rough)
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if glow > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	else:
		m.albedo_texture = noise_tex(false)
		m.normal_enabled = true
		m.normal_texture = noise_tex(true)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.4
	mats[key] = m
	return m

func noise_tex(normal: bool) -> NoiseTexture2D:
	var t := NoiseTexture2D.new()
	t.seamless = true
	var fnl := FastNoiseLite.new()
	fnl.frequency = 0.03
	t.noise = fnl
	t.as_normal_map = normal
	if not normal:
		var g := Gradient.new()
		g.set_color(0, Color(0.45, 0.45, 0.45))
		g.set_color(1, Color(1.6, 1.5, 1.4))
		t.color_ramp = g
	return t

func shape(parent: Node, pos: Vector3, mesh: PrimitiveMesh, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mesh.material = mat(c, glow)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	return m

func ball(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	return m

func tube(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	return m

func humanoid(n: Node3D, shirt: Color, skin: Color, eyes: bool) -> Array:
	shape(n, Vector3(0, 1.15, 0), capsule(0.27, 0.85), shirt)
	shape(n, Vector3(0, 1.75, 0.03), ball(0.21), skin)
	if eyes:
		for x in [-0.08, 0.08]:
			shape(n, Vector3(x, 1.79, 0.22), ball(0.035), Color(1, 0.05, 0), 8)
		shape(n, Vector3(0, 1.66, 0.21), ball(0.07), Color(0.15, 0, 0))
	var limbs := []
	for d in [[-0.36, 1.45, 0.09], [0.36, 1.45, 0.09], [-0.15, 0.8, 0.12], [0.15, 0.8, 0.12]]:
		var pivot := Node3D.new()
		pivot.position = Vector3(d[0], d[1], 0)
		n.add_child(pivot)
		shape(pivot, Vector3(0, -0.38, 0), capsule(d[2], 0.85), skin if d[1] > 1 else shirt)
		limbs.append(pivot)
	return limbs

func box(parent: Node, pos: Vector3, size: Vector3, c: Color, solid := true, glow := 0.0) -> Node3D:
	var n: Node3D = StaticBody3D.new() if solid else Node3D.new()
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat(c, glow)
	mi.mesh = mesh
	n.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		n.add_child(cs)
	n.position = pos
	parent.add_child(n)
	return n

func play(n: String) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = sounds[n]
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func _ready() -> void:
	for k in ["shot", "growl", "scream", "ambient", "heart"]:
		sounds[k] = load("res://%s.wav" % k)
	build_world()
	add_child(ui)
	build_menu()
	extra = load("res://extra.gd").new()
	extra.name = "Extra"
	extra.m = self
	add_child(extra)
	AudioServer.add_bus()
	var b := AudioServer.bus_count - 1
	AudioServer.set_bus_name(b, "Mic")
	mic = AudioEffectCapture.new()
	AudioServer.add_bus_effect(b, mic)
	var quiet := AudioEffectAmplify.new()
	quiet.volume_db = -80
	AudioServer.add_bus_effect(b, quiet)
	var input := AudioStreamPlayer.new()
	input.stream = AudioStreamMicrophone.new()
	input.bus = "Mic"
	add_child(input)
	input.play()
	var amb := AudioStreamPlayer.new()
	amb.stream = sounds.ambient
	amb.volume_db = -12
	amb.finished.connect(amb.play)
	add_child(amb)
	amb.play()
	multiplayer.connected_to_server.connect(func(): join_request.rpc_id(1, pw.text))
	multiplayer.connection_failed.connect(func(): hud.text = "Connection failed")
	multiplayer.server_disconnected.connect(func(): get_tree().reload_current_scene())
	multiplayer.peer_disconnected.connect(drop_peer)

func build_world() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.005, 0.008, 0.02)
	sm.sky_horizon_color = Color(0.09, 0.03, 0.03)
	sm.ground_horizon_color = sm.sky_horizon_color
	sm.ground_bottom_color = Color.BLACK
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.12, 0.15, 0.25)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.03
	env.glow_enabled = true
	env.glow_bloom = 0.15
	env.ssao_enabled = true
	env.ssil_enabled = true
	env.ssr_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.15
	env.adjustment_saturation = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-35, 40, 0)
	moon.light_color = Color(0.4, 0.5, 0.85)
	moon.light_energy = 0.3
	moon.shadow_enabled = true
	add_child(moon)
	rain = GPUParticles3D.new()
	rain.amount = 3500
	rain.lifetime = 0.8
	rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 1, 18)
	pm.direction = Vector3.DOWN
	pm.spread = 2.0
	pm.initial_velocity_min = 18.0
	pm.initial_velocity_max = 24.0
	rain.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.008, 0.45, 0.008)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.6, 0.7, 0.9, 0.25)
	drop.material = dm
	rain.draw_pass_1 = drop
	add_child(rain)
	truck = Node3D.new()
	add_child(truck)
	var red := Color(0.25, 0.035, 0.02)
	var metal := Color(0.14, 0.15, 0.14)
	box(truck, Vector3(0, 1.0, 1), Vector3(3, 0.3, 5), metal)
	box(truck, Vector3(0, 1.8, -2.5), Vector3(3, 1.9, 2), red)
	box(truck, Vector3(0, 2.9, -2.35), Vector3(2.8, 0.35, 1.6), red)
	box(truck, Vector3(0, 2.25, -3.53), Vector3(2.5, 0.7, 0.05), Color(0.1, 0.25, 0.3), false, 0.4)
	box(truck, Vector3(0, 1.0, -3.65), Vector3(3.3, 0.45, 0.3), metal)
	shape(truck, Vector3(0, 1.65, 0), tube(0.7, 0.35, 1.0), Color(0.45, 0.4, 0.35))
	shape(truck, Vector3(1.3, 2.9, -1.6), tube(0.12, 0.12, 2.0), metal)
	for x in [-1.5, 1.5]:
		box(truck, Vector3(x, 1.6, 1), Vector3(0.12, 0.9, 5), metal)
		for z in [-2.6, 1.0, 2.8]:
			shape(truck, Vector3(x * 1.05, 0.6, z), tube(0.6, 0.6, 0.45), Color(0.015, 0.015, 0.015)).rotation.z = PI / 2
		shape(truck, Vector3(x * 0.7, 1.4, -3.55), ball(0.18), Color(1, 0.9, 0.65), 6)
		var head := SpotLight3D.new()
		head.position = Vector3(x * 0.7, 1.4, -3.8)
		head.spot_range = 50
		head.light_energy = 6
		head.light_volumetric_fog_energy = 3
		head.shadow_enabled = true
		truck.add_child(head)
	var tarp := Color(0.05, 0.06, 0.05)
	box(truck, Vector3(0, 3.55, 1), Vector3(3.1, 0.15, 5), tarp, false)
	for x in [-1.5, 1.5]:
		box(truck, Vector3(x, 2.85, 1), Vector3(0.08, 1.4, 5), tarp, false)
		box(truck, Vector3(x * 0.8, 1.2, 3.55), Vector3(0.35, 0.2, 0.08), Color(1, 0.02, 0), false, 5)
	update_chunks()

func update_chunks() -> void:
	var c := int(-truck_z / 50.0)
	for i in range(c - 2, c + 7):
		if not chunks.has(i):
			build_chunk(i)
	for i in chunks.keys():
		if i < c - 2 or i > c + 6:
			chunks[i].queue_free()
			chunks.erase(i)

func build_chunk(i: int) -> void:
	var n := Node3D.new()
	add_child(n)
	chunks[i] = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + i
	var z := -50.0 * i - 25
	var town := posmod(i, 20) == 3
	for x in [-5.2, 5.2]:
		box(n, Vector3(x, 0.7, z), Vector3(0.12, 0.25, 50), Color(0.2, 0.2, 0.22), false)
	var wreck := Vector3(6.8 if i % 2 == 0 else -6.8, 0.8, z + rng.randf_range(-20, 20))
	box(n, wreck, Vector3(2, 0.8, 4.2), Color(0.14, 0.09, 0.06)).rotation.y = rng.randf_range(-0.6, 0.6)
	box(n, wreck + Vector3(0, 0.7, 0), Vector3(1.8, 0.6, 2), Color(0.05, 0.05, 0.06), false)
	if posmod(i, 10) == 1:
		var sign := Label3D.new()
		sign.text = "FORBIDDEN ZONE"
		sign.font_size = 160
		sign.pixel_size = 0.01
		sign.modulate = Color(0.8, 0.1, 0.08)
		sign.position = Vector3(0, 7, z)
		n.add_child(sign)
	box(n, Vector3(0, -0.5, z), Vector3(90, 1, 50), Color(0.05, 0.05, 0.035))
	var road := box(n, Vector3(0, 0.01, z), Vector3(9, 0.02, 50), Color(0.03, 0.03, 0.035), false)
	road.get_child(0).material_override = mat(Color(0.03, 0.03, 0.035), 0.0, 0.18)
	for k in 5:
		box(n, Vector3(0, 0.03, z - 20 + k * 10), Vector3(0.18, 0.01, 4), Color(0.6, 0.5, 0.1), false)
	for k in 14:
		var side := -1.0 if k % 2 == 0 else 1.0
		var p := Vector3(side * rng.randf_range(20, 40), 0, z + rng.randf_range(-25, 25))
		var h := rng.randf_range(5, 11)
		var bark := Color(0.06, 0.045, 0.035)
		shape(n, p + Vector3(0, h / 2, 0), tube(0.08, 0.35, h), bark)
		for b in 3:
			shape(n, p + Vector3(0, h * (0.55 + 0.15 * b), 0), tube(0.02, 0.1, 2.5), bark).rotation = Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
	for side in ([-1.0, 1.0] if town else [-1.0 if i % 2 == 0 else 1.0]):
		var p := Vector3(side * 12, 0, z)
		var c := Color(0.16, 0.11, 0.08) if town else Color(0.09, 0.08, 0.075)
		box(n, p + Vector3(side * 3, 2, 0), Vector3(0.3, 4, 7), c)
		for e in [-3.5, 3.5]:
			box(n, p + Vector3(0, 2, e), Vector3(6, 4, 0.3), c)
		for e in [-2.0, 2.0]:
			box(n, p + Vector3(-side * 3, 2, e * 1.4), Vector3(0.3, 4, 1.6), c)
		var prism := PrismMesh.new()
		prism.size = Vector3(7, 2, 8)
		shape(n, p + Vector3(0, 5, 0), prism, Color(0.05, 0.025, 0.02))
		var lamp := OmniLight3D.new()
		lamp.position = p + Vector3(0, 3, 0)
		lamp.light_color = Color(1, 0.6, 0.25) if town else Color(0.7, 0.08, 0.05)
		lamp.omni_range = 10
		lamp.light_energy = 2.5
		n.add_child(lamp)
		if not used.has(i):
			var s := box(n, p + Vector3(side, 0.4, 0), Vector3(0.8, 0.8, 0.8), Color(0.2, 0.8, 0.4), false, 1.5)
			s.set_meta("chunk", i)
			supplies.append(s)

func build_menu() -> void:
	bg = full_image(load("res://menu.jpg"))
	bg.modulate = Color(0.6, 0.6, 0.65)
	menu = VBoxContainer.new()
	menu.position = Vector2(80, 160)
	menu.custom_minimum_size = Vector2(480, 0)
	menu.add_theme_constant_override("separation", 12)
	ui.add_child(menu)
	var title := Label.new()
	title.text = "منطقهٔ ممنوعه  |  FORBIDDEN ZONE"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.9, 0.1, 0.08))
	menu.add_child(title)
	lang = OptionButton.new()
	lang.add_item("فارسی")
	lang.add_item("English")
	menu.add_child(lang)
	diff = OptionButton.new()
	for d in ["آسان / Easy", "معمولی / Normal", "کابوس / Nightmare"]:
		diff.add_item(d)
	diff.selected = 1
	menu.add_child(diff)
	mic_on = CheckBox.new()
	mic_on.text = "میکروفون: زامبی‌ها می‌شنوند / Mic"
	menu.add_child(mic_on)
	mic_sens = HSlider.new()
	mic_sens.min_value = 0.02
	mic_sens.max_value = 0.5
	mic_sens.step = 0.01
	mic_sens.value = 0.12
	menu.add_child(mic_sens)
	pw = LineEdit.new()
	pw.placeholder_text = "رمز (اختیاری) / Password"
	pw.secret = true
	menu.add_child(pw)
	ip = LineEdit.new()
	ip.placeholder_text = "IP میزبان / Host IP"
	menu.add_child(ip)
	for item in [["تک‌نفره / Single", 0], ["ساخت لابی / Host", 1], ["ورود / Join", 2]]:
		var bt := Button.new()
		bt.text = item[0]
		bt.pressed.connect(start.bind(item[1]))
		menu.add_child(bt)
	var fx := ColorRect.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float hurt = 0.0; void fragment(){ float d = distance(UV, vec2(0.5)); float g = fract(sin(dot(UV + fract(TIME), vec2(12.9898, 78.233))) * 43758.5453); COLOR = vec4(hurt * d, g * 0.05, g * 0.05, smoothstep(0.3, 0.85, d) + g * 0.06); }"
	post = ShaderMaterial.new()
	post.shader = sh
	fx.material = post
	ui.add_child(fx)
	ui.move_child(fx, 0)
	ips = Label.new()
	ips.position = Vector2(620, 10)
	ips.add_theme_font_size_override("font_size", 22)
	ui.add_child(ips)
	hud = Label.new()
	hud.position = Vector2(520, 110)
	hud.add_theme_font_size_override("font_size", 22)
	ui.add_child(hud)
	scare = Label.new()
	scare.text = "◉   ◉\n▼▼▼▼▼\n▲▲▲▲▲"
	scare.add_theme_font_size_override("font_size", 180)
	scare.add_theme_color_override("font_color", Color(0.8, 0, 0))
	scare.position = Vector2(450, 100)
	scare.visible = false
	ui.add_child(scare)

func full_image(t: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.size = Vector2(1600, 900)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(r)
	return r

func start(mode: int) -> void:
	if mode > 0:
		var net := ENetMultiplayerPeer.new()
		var err := net.create_server(PORT, 5) if mode == 1 else net.create_client(ip.text.strip_edges(), PORT)
		if err != OK:
			hud.text = "Network error"
			return
		multiplayer.multiplayer_peer = net
	password = pw.text
	if mode == 1:
		var list := Array(IP.get_local_addresses()).filter(func(a): return a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."))
		upnp_thread = Thread.new()
		upnp_thread.start(open_port)
		ips.text = "IP لابی / Lobby IP:\n" + "\n".join(PackedStringArray(list))
	if mode == 2:
		hud.text = "Loading..."
	else:
		enter_game()

@rpc("any_peer", "reliable")
func join_request(given: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if given != password:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	accepted.rpc_id(id, diff.selected)

@rpc("authority", "reliable")
func accepted(level: int) -> void:
	diff.selected = level
	enter_game()

func enter_game() -> void:
	menu.visible = false
	end_z = -[6000.0, 9000.0, 15000.0][diff.selected]
	bg.visible = false
	var pic := full_image(load("res://loading.jpg"))
	var bar := ProgressBar.new()
	bar.position = Vector2(350, 815)
	bar.size = Vector2(900, 22)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.75, 0.04, 0.03)
	bar.add_theme_stylebox_override("fill", fill)
	var pct := Label.new()
	pct.position = Vector2(760, 765)
	pct.add_theme_font_size_override("font_size", 38)
	var tip := Label.new()
	tip.position = Vector2(350, 850)
	tip.add_theme_font_size_override("font_size", 24)
	tip.text = tr2("نکته: برای زنده ماندن، همیشه غذا، آب و سلامتی خود را بررسی کنید.", "Tip: always check your food, water and health.")
	for c in [bar, pct, tip]:
		ui.add_child(c)
	var tw := create_tween()
	bar.value_changed.connect(func(v): pct.text = "%d%%" % int(v))
	tw.tween_property(bar, "value", 100.0, 6.0)
	await tw.finished
	for c in [pic, bar, pct, tip]:
		c.queue_free()
	me = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = CapsuleShape3D.new()
	me.add_child(cs)
	cam = Camera3D.new()
	cam.position.y = 0.7
	me.add_child(cam)
	var torch := SpotLight3D.new()
	torch.spot_range = 35
	torch.spot_angle = 30
	torch.light_energy = 5
	torch.shadow_enabled = true
	cam.add_child(torch)
	me.position = Vector3(3, 1.2, 3)
	add_child(me)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	playing = true
	chase = Camera3D.new()
	chase.position = Vector3(0, 6.5, 12)
	chase.rotation.x = -0.3
	truck.add_child(chase)
	var overlay: Control = load("res://hud.gd").new()
	overlay.m = self
	ui.add_child(overlay)

func _input(e: InputEvent) -> void:
	if not playing:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		me.rotate_y(-e.relative.x * 0.0025 * extra.sens)
		cam.rotation.x = clamp(cam.rotation.x - e.relative.y * 0.0025 * extra.sens, -1.4, 1.4)
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if e.keycode >= KEY_1 and e.keycode <= (KEY_4 if extra.minigun else KEY_3):
			gun = e.keycode - KEY_1
		if e.keycode == KEY_V:
			view3 = not view3
		if e.keycode == KEY_E:
			use()

func use() -> void:
	supplies = supplies.filter(func(x): return is_instance_valid(x))
	for s in supplies:
		if s.visible and me.position.distance_to(s.position) < 2.5:
			s.visible = false
			used[s.get_meta("chunk")] = true
			ammo += 30
			food = 100.0
			water = 100.0
			return
	if carried > 0 and me.position.distance_to(truck.position) < 5:
		grind.rpc_id(1, carried)
		extra.scrap += carried * 8
		carried = 0
		return
	if carried < extra.capacity():
		take_corpse.rpc_id(1, me.position)

@rpc("any_peer", "call_local", "reliable")
func shoot(from: Vector3, dir: Vector3) -> void:
	if not multiplayer.is_server():
		return
	noise(from, 35.0)
	var best := -1
	var dist := 60.0
	for id in zombies:
		var z = zombies[id]
		var to: Vector3 = z.node.position + Vector3.UP - from
		var along := to.dot(dir)
		if not z.dead and along > 0 and along < dist and (to - dir * along).length() < 0.8 * z.node.scale.x:
			best = id
			dist = along
	if best < 0:
		return
	var z = zombies[best]
	if z.boss:
		boss_hp -= 20
		z.dead = boss_hp <= 0
	else:
		z.hp -= 34
		z.dead = z.hp <= 0

@rpc("any_peer", "call_local", "reliable")
func take_corpse(pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	for id in zombies:
		var z = zombies[id]
		if z.dead and not z.boss and z.node.position.distance_to(pos) < 3:
			z.node.queue_free()
			zombies.erase(id)
			got_corpse.rpc_id(multiplayer.get_remote_sender_id())
			return

@rpc("authority", "call_local", "reliable")
func got_corpse() -> void:
	carried += 1

@rpc("any_peer", "call_local", "reliable")
func grind(n: int) -> void:
	if multiplayer.is_server():
		fuel = min(fuel + n * 12.0, 100.0)

func noise(pos: Vector3, radius: float) -> void:
	for z in zombies.values():
		if z.node.position.distance_to(pos) < radius:
			z.target = pos

@rpc("any_peer", "call_local", "unreliable")
func report(pos: Vector3, yaw: float, loud: float, aboard: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id):
		var body := Node3D.new()
		add_child(body)
		if id != multiplayer.get_unique_id():
			var h := Node3D.new()
			h.position.y = -1
			h.rotation.y = PI
			body.add_child(h)
			humanoid(h, Color(0.05, 0.18, 0.4), Color(0.6, 0.4, 0.3), false)
		peers[id] = {"node": body, "aboard": false}
	peers[id].node.position = pos
	peers[id].node.rotation.y = yaw
	peers[id].aboard = aboard
	if multiplayer.is_server() and loud > 0:
		noise(pos, loud)

func drop_peer(id: int) -> void:
	if peers.has(id):
		peers[id].node.queue_free()
		peers.erase(id)

func add_zombie(id: int, pos: Vector3, boss: bool) -> void:
	var n := Node3D.new()
	var shirts := [Color(0.12, 0.04, 0.04), Color(0.05, 0.07, 0.1), Color(0.11, 0.1, 0.07)]
	var limbs := humanoid(n, shirts[id % 3], Color(0.22, 0.3, 0.18), true)
	n.position = pos
	if boss:
		n.scale = Vector3.ONE * 3.5
	var life := 100
	if not boss and id % 5 == 1:
		n.scale = Vector3(0.8, 0.8, 0.8)
		life = 34
	if not boss and id % 5 == 2:
		n.scale = Vector3(1.6, 1.4, 1.6)
		life = 300
	if not boss and id % 5 == 3:
		n.scale = Vector3(1.1, 0.55, 1.1)
	add_child(n)
	zombies[id] = {"node": n, "hp": life, "dead": false, "boss": boss, "target": pos, "limbs": limbs}

func server_tick(delta: float) -> void:
	var level: int = diff.selected
	spawn_t -= delta
	var alive := zombies.values().filter(func(z): return not z.dead).size()
	var in_town: bool = posmod(int(-truck_z / 50.0), 20) == 3
	if spawn_t <= 0 and alive < 8 + level * 5 and not in_town and not peers.is_empty():
		spawn_t = 4.0 - level
		next_id += 1
		var side := -1.0 if randf() < 0.5 else 1.0
		add_zombie(next_id, Vector3(side * randf_range(8, 25), 0, truck_z - randf_range(5, 40)), false)
	if truck_z < end_z + 50 and not zombies.has(0) and boss_hp > 0:
		add_zombie(0, Vector3(0, 0, end_z - 10), true)
	for z in zombies.values():
		if z.dead:
			continue
		var n: Node3D = z.node
		for p in peers.values():
			if n.position.distance_to(p.node.position) < (30.0 if z.boss else 5.0):
				z.target = p.node.position
		var to: Vector3 = z.target - n.position
		to.y = 0
		if to.length() > 1.0:
			n.position += to.normalized() * (1.8 + level * 0.9) * (2.0 if not z.boss and n.scale.x < 1.0 else 1.0) * delta
			n.rotation.y = atan2(to.x, to.z)
	var driving := false
	for p in peers.values():
		driving = driving or p.aboard
	if driving and fuel > 0 and truck_z > end_z and extra.can_drive():
		truck_z -= extra.speed * delta
		fuel -= (0.6 + level * 0.2) * delta
	for id in zombies.keys():
		if id != 0 and zombies[id].node.position.z > truck_z + 90:
			zombies[id].node.queue_free()
			zombies.erase(id)
	var list := []
	for id in zombies:
		var z = zombies[id]
		list.append([id, z.node.position, z.node.rotation.y, z.dead])
	snapshot.rpc(list, truck_z, fuel, boss_hp)

@rpc("authority", "unreliable_ordered")
func snapshot(list: Array, tz: float, f: float, bh: int) -> void:
	truck_z = tz
	fuel = f
	boss_hp = bh
	var seen := {}
	for d in list:
		seen[d[0]] = true
		if not zombies.has(d[0]):
			add_zombie(d[0], d[1], d[0] == 0)
		zombies[d[0]].node.position = d[1]
		zombies[d[0]].node.rotation.y = d[2]
		zombies[d[0]].dead = d[3]
	for id in zombies.keys():
		if not seen.has(id):
			zombies[id].node.queue_free()
			zombies.erase(id)

func _physics_process(delta: float) -> void:
	if not playing:
		return
	var k := func(key): return 1.0 if Input.is_physical_key_pressed(key) else 0.0
	var dir := me.basis * Vector3(k.call(KEY_D) - k.call(KEY_A), 0, k.call(KEY_S) - k.call(KEY_W))
	var run := Input.is_physical_key_pressed(KEY_SHIFT) and stamina > 1 and dir != Vector3.ZERO
	stamina = clamp(stamina + (-20.0 if run else 12.0) * delta, 0, 100)
	food = max(food - 0.3 * delta, 0)
	water = max(water - 0.5 * delta, 0)
	var speed := (8.0 if run else 4.5) * (0.6 if food <= 0 or water <= 0 else 1.0)
	var v := dir.normalized() * speed
	v.y = me.velocity.y - 16.0 * delta
	if me.is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
		v.y = 7.0
	me.velocity = v
	me.move_and_slide()
	if me.is_on_floor():
		if air:
			dip = 0.25
		bob += Vector2(me.velocity.x, me.velocity.z).length() * delta * 1.7
	air = not me.is_on_floor()
	dip = move_toward(dip, 0.0, delta)
	shake = move_toward(shake, 0.0, delta)
	cam.position.y = 0.7 + sin(bob) * 0.06 - dip
	cam.h_offset = randf_range(-shake, shake) * 0.25
	cam.v_offset = randf_range(-shake, shake) * 0.25
	cam.fov = lerp(cam.fov, 88.0 if run else 75.0, delta * 6.0)
	truck.position.z = truck_z
	update_chunks()
	rain.position = me.position + Vector3(0, 9, 0)
	post.set_shader_parameter("hurt", clamp(1.0 - hp / 70.0, 0.0, 0.8))
	moon.light_energy = lerp(moon.light_energy, 0.3, delta * 6.0)
	if randf() < delta / 20.0:
		moon.light_energy = 4.0
		play("growl")
	var local := me.position - truck.position
	var aboard := absf(local.x) < 1.5 and local.z > -1.0 and local.z < 3.8 and local.y > 1.5
	var loud := 14.0 if run else 0.0
	var frames := mic.get_frames_available()
	if frames > 0:
		var peak := 0.0
		for s in mic.get_buffer(frames):
			peak = max(peak, absf(s.x))
		if mic_on.button_pressed and peak > mic_sens.value:
			loud = 25.0
	var old_z := truck.position.z
	cool -= delta
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and cool <= 0 and ammo > 0:
		cool = [0.35, 0.9, 0.11, 0.04][gun]
		ammo -= 1
		shake = [0.08, 0.3, 0.06, 0.07][gun]
		play("shot")
		for p in [1, 7, 1, 1][gun]:
			var aim := -cam.global_transform.basis.z
			if gun == 1:
				aim = (aim + Vector3(randf_range(-0.07, 0.07), randf_range(-0.05, 0.05), randf_range(-0.07, 0.07))).normalized()
			shoot.rpc_id(1, cam.global_position, aim)
	beat -= delta
	if hp < 60 and beat <= 0:
		beat = 0.5 + hp / 100.0
		play("heart")
	report.rpc(me.position, me.rotation.y, loud, aboard)
	if multiplayer.is_server():
		server_tick(delta)
	truck.position.z = truck_z
	if aboard:
		me.position.z += truck_z - old_z
	for z in zombies.values():
		z.node.rotation.x = -PI / 2 if z.dead else 0.0
		var swing := 0.0 if z.dead else sin(Time.get_ticks_msec() * 0.008 + z.node.position.x) * 0.6
		for k in 4:
			z.limbs[k].rotation.x = (-1.4 if k < 2 else 0.0) + swing * (1.0 if k % 2 == 0 else -1.0) * (0.3 if k < 2 else 1.0)
		if not z.dead and z.node.position.distance_to(me.position - Vector3.UP) < (4.0 if z.boss else 1.4):
			hp -= (12.0 + diff.selected * 8) * delta
			if not scare.visible:
				jumpscare()
	for id in peers:
		if id != multiplayer.get_unique_id() and not warned and truck_z < old_z and not peers[id].aboard:
			warned = true
			msg_t = 4.0
			hud.text = tr2("بازیکن %d توی ماشین نیست!", "Player %d is not in the truck!") % id
			play("growl")
	if randf() < delta / 12.0:
		play("growl")
	if hp <= 0:
		hp = 100
		carried = 0
		me.position = truck.position + Vector3(3, 1.5, 0)
	won = won or boss_hp <= 0
	msg_t -= delta
	clock += delta
	kmh = lerp(kmh, (old_z - truck_z) / delta * 3.6, delta * 3.0)
	var third := view3 and aboard and kmh > 2.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	(chase if third else cam).make_current()
	if msg_t <= 0:
		hud.text = ""
	if won:
		hud.text = tr2("پیروز شدی! غول کشته شد.", "Victory! The boss is dead.")

func jumpscare() -> void:
	scare.visible = true
	scare.modulate.a = 0.0
	play("scream")
	shake = 0.6
	var face := full_image(load("res://face.jpg"))
	await get_tree().create_timer(0.45).timeout
	face.queue_free()
	await get_tree().create_timer(8.0).timeout
	scare.visible = false

func open_port() -> void:
	var u := UPNP.new()
	var ip_text := ""
	if u.discover() == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
		if u.add_port_mapping(PORT, PORT, "ForbiddenZone", "UDP") == UPNP.UPNP_RESULT_SUCCESS:
			ip_text = u.query_external_address()
	show_public.call_deferred(ip_text)

func show_public(a: String) -> void:
	upnp_thread.wait_to_finish()
	ips.text += "\n" + (("اینترنت / Internet: " + a) if a != "" else "UPnP ✗ : forward UDP %d" % PORT)
