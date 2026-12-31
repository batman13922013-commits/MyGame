extends Control
var m

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1600, 900)

func _process(_d):
	queue_redraw()

func text(p, s, sz = 22, c = Color.WHITE):
	draw_string(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

func gauge(p, r, v, c):
	draw_circle(p, r, Color(0, 0, 0, 0.65))
	draw_arc(p, r - 6, PI * 0.75, PI * 2.25, 48, Color(0.35, 0.35, 0.35), 4)
	var a = PI * (0.75 + 1.5 * clamp(v, 0.0, 1.0))
	draw_line(p, p + Vector2(cos(a), sin(a)) * (r - 12), c, 4)

func _draw():
	if not m.playing:
		return
	var mp = Vector2(130, 120)
	draw_circle(mp, 90, Color(0, 0, 0, 0.6))
	draw_line(mp + Vector2(0, -90), mp + Vector2(0, 90), Color(0.6, 0.5, 0.3), 8)
	for z in m.zombies.values():
		var o = Vector2(z.node.position.x, z.node.position.z - m.me.position.z) * 2.0
		if not z.dead and o.length() < 85:
			draw_circle(mp + o, 4, Color.RED)
	draw_circle(mp + Vector2(m.me.position.x * 2.0, 0), 6, Color.WHITE)
	var bars = [["سلامتی", "Health", m.hp, Color(0.85, 0.1, 0.15)], ["گرسنگی", "Food", m.food, Color(0.9, 0.5, 0.1)], ["تشنگی", "Water", m.water, Color(0.1, 0.55, 0.9)], ["خستگی", "Stamina", m.stamina, Color(0.55, 0.15, 0.8)]]
	for i in 4:
		var y = 400 + i * 48
		text(Vector2(30, y), m.tr2(bars[i][0], bars[i][1]))
		draw_rect(Rect2(30, y + 8, 180, 7), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(30, y + 8, 1.8 * bars[i][2], 7), bars[i][3])
	gauge(Vector2(130, 770), 95, abs(m.kmh) / 80.0, Color.RED)
	text(Vector2(100, 820), "%d km/h" % abs(m.kmh), 24)
	gauge(Vector2(300, 805), 58, m.fuel / 100.0, Color.ORANGE)
	text(Vector2(280, 848), "FUEL", 16)
	draw_rect(Rect2(1220, 20, 360, 125), Color(0, 0, 0, 0.55))
	text(Vector2(1240, 55), m.tr2("مقصد: آخرین پایگاه امن", "Goal: last safe base"))
	text(Vector2(1240, 92), m.tr2("مسافت باقی‌مانده: %.1f km", "Distance left: %.1f km") % ((m.truck_z - m.end_z) / 1000.0))
	var t = int(m.clock)
	text(Vector2(1240, 129), "%02d:%02d:%02d" % [t / 3600, t / 60 % 60, t % 60])
	draw_rect(Rect2(1270, 730, 310, 150), Color(0, 0, 0, 0.55))
	text(Vector2(1290, 775), ["Pistol", "Shotgun", "Rifle", "Minigun"][m.gun] + "  |  %d" % m.ammo, 32)
	text(Vector2(1290, 815), "TNT %d   Scrap %d" % [m.extra.tnt, m.extra.scrap])
	text(Vector2(1290, 855), "Truck %d%%   Corpses %d" % [m.extra.truck_hp, m.carried])
	if get_viewport().get_camera_3d() == m.cam:
		draw_circle(Vector2(800, 450), 3, Color(1, 1, 1, 0.8))
