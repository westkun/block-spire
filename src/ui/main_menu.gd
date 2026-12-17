extends Control
## 主界面：菜单（新游戏 / 继续游戏 / 退出）→ 选武器 → 开战。

const UIKit = preload("res://src/ui/ui_kit.gd")
const Content = preload("res://src/data/content.gd")

const WEAPONS := [
	{"id": &"wood_sword", "icon": "res://assets/weapons/wooden_sword.png"},
	{"id": &"wood_axe", "icon": "res://assets/weapons/wooden_axe.png"},
]

var _selected: StringName = &"wood_sword"
var _panels := {}
const VERSION := "v0.1.8"

var _menu_root: Control
var _weapon_root: Control
var _difficulty_root: Control
var _diff_panels := {}
var _difficulty: StringName = &"easy"
var _continue_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.build_theme()

	# 开发用直接跳场景
	if OS.get_cmdline_user_args().has("--battle"):
		RunState.new_run(&"wood_sword")
		RunState.at_rest = false
		RunState.save_run()
		get_tree().change_scene_to_file.call_deferred("res://src/ui/battle_scene.tscn")
		return
	# 模拟「新游戏 → 选武器 → 开始攀登」，用来确认第一站是营地
	if OS.get_cmdline_user_args().has("--fresh"):
		RunState.new_run(&"wood_sword")
		RunState.at_rest = true
		RunState.save_run()
		get_tree().change_scene_to_file.call_deferred("res://src/ui/rest_scene.tscn")
		return
	# 模拟「吃了腐肉 -> 下一场战斗」
	if OS.get_cmdline_user_args().has("--rottenflow"):
		RunState.new_run(&"wood_sword")
		RunState.node_index = 3
		var rng := RandomNumberGenerator.new()
		var opt = RunState.Events.EVENTS[&"rotten_fan"]["nodes"]["intro"]["options"][2]
		var out: Dictionary = RunState.Events.resolve(opt, RunState, rng)
		RunState.max_hp = max(1.0, RunState.max_hp + float(out["max_hp"]))
		print("AFTER_EVENT max_hp=%s" % RunState.max_hp)
		RunState.at_rest = false
		RunState.save_run()
		get_tree().change_scene_to_file.call_deferred("res://src/ui/battle_scene.tscn")
		return
	# 打两只羊驼
	if OS.get_cmdline_user_args().has("--llama"):
		RunState.new_run(&"diamond_sword")
		RunState.node_index = 3
		RunState.debug_enemies = [&"llama", &"llama"]
		get_tree().change_scene_to_file.call_deferred("res://src/ui/battle_scene.tscn")
		return
	# 模拟「蜘蛛洞事件的固定战斗」
	if OS.get_cmdline_user_args().has("--evbattle"):
		RunState.new_run(&"diamond_sword")
		RunState.node_index = 3
		RunState.event_battle = true
		RunState.last_enemies = [&"cave_spider", &"cave_spider", &"cave_spider"]
		RunState.event_battle_delay = 0.3
		if OS.get_cmdline_user_args().has("--buff"):
			RunState.event_battle_buff = {"id": "strength", "level": 1, "turns": 9}
			RunState.event_battle_buff2 = {"id": "haste", "level": 1, "turns": 9}
		get_tree().change_scene_to_file.call_deferred("res://src/ui/battle_scene.tscn")
		return
	# 直接打开选牌界面
	if OS.get_cmdline_user_args().has("--deck"):
		RunState.new_run(&"diamond_sword")
		RunState.extra_cards = [&"carrot", &"carrot", &"bread_free", &"steak", &"golden_carrot", &"tnt", &"pufferfish", &"golden_pickaxe", &"diamond_pickaxe"]
		RunState.reset_selection()
		get_tree().change_scene_to_file.call_deferred("res://src/ui/deck_scene.tscn")
		return
	# 直接打开图鉴
	if OS.get_cmdline_user_args().has("--codex"):
		get_tree().change_scene_to_file.call_deferred("res://src/ui/codex_scene.tscn")
		return
	# 直接打开商店
	if OS.get_cmdline_user_args().has("--shop"):
		RunState.new_run(&"diamond_sword")
		RunState.node_index = 7
		RunState.emerald = 300
		RunState.iron = 2
		RunState.diamond = 2
		RunState.gunpowder = 2
		RunState.carrot = 2
		RunState.node_has_shop = true
		RunState.shop_bought = {}
		RunState.shop_armorer_iron_offer = true
		RunState.shop_armorer_diamond_offer = true
		get_tree().change_scene_to_file.call_deferred("res://src/ui/shop_scene.tscn")
		return
	# 直接打开附魔区域
	if OS.get_cmdline_user_args().has("--enchant"):
		RunState.new_run(&"diamond_sword")
		RunState.node_index = 6
		RunState.emerald = 400
		RunState.node_has_enchant = true
		get_tree().change_scene_to_file.call_deferred("res://src/ui/enchant_scene.tscn")
		return
	if OS.get_cmdline_user_args().has("--rest"):
		RunState.new_run(&"wood_sword")
		RunState.iron = 4
		RunState.diamond = 3
		RunState.gunpowder = 2
		RunState.carrot = 2
		RunState.node_index = 6
		RunState.emerald = 120
		RunState.at_rest = true
		RunState.event_rolled_node = 6
		RunState.node_has_event = true
		if OS.get_cmdline_user_args().has("--events"):
			RunState.event_nodes = [2, 4]
		if OS.get_cmdline_user_args().has("--3opt"):
			RunState.node_has_enchant = true
			RunState.node_has_shop = true
			RunState.shop_nodes = [6]
		if OS.get_cmdline_user_args().has("--armor"):
			RunState.diamond_armor = 2
			RunState.iron_armor = 3
		if OS.get_cmdline_user_args().has("--enchnode"):
			RunState.enchant_nodes = [3]
		if OS.get_cmdline_user_args().has("--bought"):
			RunState.pre_battle_shield = 5.0
		get_tree().change_scene_to_file.call_deferred("res://src/ui/rest_scene.tscn")
		return

	if OS.get_cmdline_user_args().has("--event"):
		RunState.new_run(&"wood_sword")
		RunState.node_index = 3
		RunState.iron = 2
		RunState.carrot = 2
		var ev_id: StringName = &"mining"
		if OS.get_cmdline_user_args().has("--farm"):
			ev_id = &"farming"
		elif OS.get_cmdline_user_args().has("--cave"):
			ev_id = &"spider_cave"
		elif OS.get_cmdline_user_args().has("--priest"):
			ev_id = &"priest"
		elif OS.get_cmdline_user_args().has("--rotten"):
			ev_id = &"rotten_fan"
		elif OS.get_cmdline_user_args().has("--trader"):
			ev_id = &"trader"
		elif OS.get_cmdline_user_args().has("--gamble"):
			ev_id = &"gamble"
		elif OS.get_cmdline_user_args().has("--bounty"):
			ev_id = &"bounty"
		elif OS.get_cmdline_user_args().has("--irondealer"):
			ev_id = &"iron_dealer"
		elif OS.get_cmdline_user_args().has("--tntart"):
			ev_id = &"tnt_art"
		RunState.start_event(ev_id)
		get_tree().change_scene_to_file.call_deferred("res://src/ui/event_scene.tscn")
		return
	if OS.get_cmdline_user_args().has("--zoo"):
		RunState.new_run(&"wood_sword")
		if OS.get_cmdline_user_args().has("--poison"):
			RunState.debug_enemies = [&"cave_spider", &"spider"]
		elif OS.get_cmdline_user_args().has("--baby"):
			RunState.debug_enemies = [&"baby_zombie", &"baby_zombie", &"zombie", &"zombie_sword"]
		else:
			RunState.debug_enemies = [&"zombie", &"zombie_sword", &"skeleton", &"creeper", &"spider"]
		RunState.at_rest = false
		get_tree().change_scene_to_file.call_deferred("res://src/ui/battle_scene.tscn")
		return
	if OS.get_cmdline_user_args().has("--boss"):
		RunState.new_run(&"diamond_sword")
		RunState.node_index = RunState.max_node
		RunState.max_hp = 23.0
		RunState.iron = 5
		RunState.diamond = 4
		if OS.get_cmdline_user_args().has("--super"):
			RunState.debug_enemies = [&"super_spider"]
		RunState.gunpowder = 2
		RunState.carrot = 3
		RunState.extra_cards = [&"tnt"]
		RunState.at_rest = false
		get_tree().change_scene_to_file.call_deferred("res://src/ui/battle_scene.tscn")
		return
	if OS.get_cmdline_user_args().has("--victory"):
		RunState.new_run(&"iron_sword")
		RunState.node_index = RunState.max_node
		RunState.max_hp = 23.0
		RunState.iron = 5
		RunState.diamond = 4
		RunState.gunpowder = 2
		RunState.carrot = 3
		RunState.extra_cards = [&"tnt"]
		get_tree().change_scene_to_file.call_deferred("res://src/ui/victory_scene.tscn")
		return
	if OS.get_cmdline_user_args().has("--continue"):
		if RunState.load_save():
			print("CONTINUE scene=%s node=%d" % [RunState.continue_scene(), RunState.node_index])
			get_tree().change_scene_to_file.call_deferred(RunState.continue_scene())
		else:
			print("CONTINUE no save")
		return

	_build_background()
	_build_menu()
	_build_weapon_select()
	_build_difficulty_select()
	# 版本号和「更新内容」要加在最后，否则会被全屏的 _menu_root / _weapon_root 盖住
	_build_version()
	if OS.get_cmdline_user_args().has("--changelog"):
		_on_open_changelog()
	_show_menu()
	if OS.get_cmdline_user_args().has("--weapons"):
		_show_weapon()
	if OS.get_cmdline_user_args().has("--diffscreen"):
		_show_difficulty()


func _build_background() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/home.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_petals()

	var title := UIKit.make_label("区块尖塔", 12, UIKit.C_TEXT)
	title.add_theme_font_size_override("font_size", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	title.position = Vector2(0, 34)
	title.size = Vector2(640, 42)

	var sub := UIKit.make_label("B L O C K   S P I R E", 12, UIKit.C_PINK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)
	sub.position = Vector2(0, 78)
	sub.size = Vector2(640, 16)


## 飘落的樱花花瓣
func _build_petals() -> void:
	var p := CPUParticles2D.new()
	p.texture = load("res://assets/ui/petal.png")
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.amount = 40
	p.lifetime = 11.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(360, 4)
	p.position = Vector2(320, -14)
	p.direction = Vector2(0, 1)
	p.spread = 22.0
	p.gravity = Vector2(5, 11)
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 26.0
	p.angular_velocity_min = -70.0
	p.angular_velocity_max = 70.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.damping_min = 0.0
	p.damping_max = 2.0
	add_child(p)


func _make_root() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


## 右下角版本号（主菜单和选武器界面都显示）
const CHANGELOG := [
	"v0.1.8",
	"调整了普通/困难模式的怪物强度成长：每过 1 节点提高 10%，上限分别为 +50% / +100%",
]

var _log_layer: Control


func _on_open_changelog() -> void:
	if _log_layer != null and is_instance_valid(_log_layer):
		_log_layer.queue_free()
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	_log_layer = layer

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var close_btn := Button.new()
	close_btn.flat = true
	close_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	layer.add_child(close_btn)
	close_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	close_btn.pressed.connect(layer.queue_free)

	var lines: int = CHANGELOG.size()
	# 先按字数估算每行占用，长条目自动换行
	var w := 460.0
	var inner_w: float = w - 32.0
	var char_w: float = 12.0
	var per_row: int = max(1, int(floor(inner_w / char_w)))
	var rows: Array = []
	for i in range(1, lines):
		var txt: String = "· " + String(CHANGELOG[i])
		var need: int = max(1, int(ceili(float(txt.length()) / float(per_row))))
		rows.append(need)
	var total_rows: int = 0
	for n in rows:
		total_rows += int(n)
	var h: float = 74.0 + float(total_rows) * 18.0 + float(lines - 1) * 6.0
	if h > 336.0:
		h = 336.0
	var bg := UIKit.nine_slice("panel", 8)
	layer.add_child(bg)
	bg.position = Vector2((640.0 - w) / 2.0, max(8.0, (360.0 - h) / 2.0))
	bg.size = Vector2(w, h)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var title := UIKit.make_label("更新内容  %s" % VERSION, 12, UIKit.C_PINK)
	layer.add_child(title)
	title.position = bg.position + Vector2(14, 12)
	title.size = Vector2(w - 28, 18)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var y: float = 40.0
	for i in range(1, lines):
		var text: String = "· " + String(CHANGELOG[i])
		var t := UIKit.make_label(text, 12, UIKit.C_TEXT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		layer.add_child(t)
		var row_h: float = float(int(rows[i - 1])) * 18.0
		t.position = bg.position + Vector2(16, y)
		t.size = Vector2(inner_w, row_h)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		y += row_h + 6.0

	var tip := UIKit.make_label("点任意处关闭", 12, UIKit.C_DIM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(tip)
	tip.position = bg.position + Vector2(0, h - 22)
	tip.size = Vector2(w, 16)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _build_version() -> void:
	# 版本号上方：更新内容按钮
	var log_btn := Button.new()
	log_btn.text = "更新内容"
	add_child(log_btn)
	log_btn.pressed.connect(_on_open_changelog)
	log_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	log_btn.offset_left = -120
	log_btn.offset_top = -58
	log_btn.offset_right = -8
	log_btn.offset_bottom = -28
	log_btn.add_theme_font_size_override("font_size", 12)

	var v := UIKit.make_label(VERSION, 12, UIKit.C_DIM)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	v.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	v.offset_left = -120
	v.offset_top = -24
	v.offset_right = -8
	v.offset_bottom = -8


func _build_menu() -> void:
	_menu_root = _make_root()

	var labels := ["新 游 戏", "继 续 游 戏", "图 鉴", "退 出 游 戏"]
	var actions := [_on_new_game, _on_continue, _on_codex, _on_quit]
	var y := 138.0
	for i in 4:
		var b := Button.new()
		b.text = labels[i]
		_menu_root.add_child(b)
		b.position = Vector2(220, y)
		b.size = Vector2(200, 34)
		b.pressed.connect(actions[i])
		if i == 1:
			_continue_btn = b
		y += 44.0


func _on_codex() -> void:
	get_tree().change_scene_to_file.call_deferred("res://src/ui/codex_scene.tscn")


func _build_weapon_select() -> void:
	_weapon_root = _make_root()

	var tip := UIKit.make_label("选择你的武器 · 本局锁定这条升级线", 12, UIKit.C_DIM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_root.add_child(tip)
	tip.position = Vector2(0, 104)
	tip.size = Vector2(640, 16)

	var x := 158.0
	for w in WEAPONS:
		_build_weapon_panel(w, Vector2(x, 130))
		x += 168.0

	var start := Button.new()
	start.text = "开 始 攀 登"
	_weapon_root.add_child(start)
	start.position = Vector2(240, 292)
	start.size = Vector2(160, 32)
	start.pressed.connect(_on_start)

	var back := Button.new()
	back.text = "返回"
	_weapon_root.add_child(back)
	back.position = Vector2(24, 292)
	back.size = Vector2(72, 32)
	back.pressed.connect(_show_difficulty)


func _build_difficulty_select() -> void:
	_difficulty_root = _make_root()

	var tip := UIKit.make_label("选择难度 · 影响节点数与怪物强度", 12, UIKit.C_DIM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_difficulty_root.add_child(tip)
	tip.position = Vector2(0, 100)
	tip.size = Vector2(640, 16)

	var ids := [&"easy", &"normal", &"hard"]
	var x := 74.0
	for id in ids:
		_build_difficulty_panel(id, Vector2(x, 126))
		x += 168.0

	var nxt := Button.new()
	nxt.text = "下一步：选择武器"
	_difficulty_root.add_child(nxt)
	nxt.position = Vector2(230, 292)
	nxt.size = Vector2(180, 32)
	nxt.pressed.connect(_show_weapon)

	var back := Button.new()
	back.text = "返回"
	_difficulty_root.add_child(back)
	back.position = Vector2(24, 292)
	back.size = Vector2(72, 32)
	back.pressed.connect(_show_menu)


func _build_difficulty_panel(id: StringName, pos: Vector2) -> void:
	var d: Dictionary = RunState.DIFFICULTY_DEFS[id]
	var root := Control.new()
	root.position = pos
	root.size = Vector2(156, 168)
	_difficulty_root.add_child(root)
	_diff_panels[id] = root

	var frame := UIKit.nine_slice("panel", 8)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var sel_frame := UIKit.nine_slice("selected", 8)
	sel_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sel_frame)
	sel_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.set_meta("sel_frame", sel_frame)

	var btn := Button.new()
	btn.flat = true
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	root.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(_on_difficulty.bind(id))

	var nm := UIKit.make_label(String(d["name"]), 12, UIKit.C_GOLD)
	nm.add_theme_font_size_override("font_size", 20)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(nm)
	nm.position = Vector2(0, 14)
	nm.size = Vector2(156, 26)

	var cap_pct: int = int(round(float(d["max_bonus"]) * 100.0))
	var lines: Array = ["节点　%d" % int(d["nodes"])]
	if cap_pct > 0:
		lines.append("每过 1 节点 +10%")
		lines.append("上限　+%d%%" % cap_pct)
	else:
		lines.append("怪物攻/血　原版数值")
		lines.append("")
	lines.append("")
	lines.append("附魔：倒数第 3 节点")
	lines.append("交易：倒数第 2 节点")
	var y := 48.0
	for line in lines:
		var l := UIKit.make_label(String(line), 12, UIKit.C_DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(l)
		l.position = Vector2(0, y)
		l.size = Vector2(156, 16)
		y += 18.0


func _on_difficulty(id: StringName) -> void:
	_difficulty = id
	_refresh_difficulty()


func _refresh_difficulty() -> void:
	for id in _diff_panels.keys():
		var root = _diff_panels[id]
		var sel = root.get_meta("sel_frame")
		sel.modulate = Color(1, 1, 1, 1) if id == _difficulty else Color(1, 1, 1, 0)


func _build_weapon_panel(w: Dictionary, pos: Vector2) -> void:
	var root := Control.new()
	root.position = pos
	root.size = Vector2(156, 148)
	_weapon_root.add_child(root)
	_panels[w["id"]] = root

	var frame := UIKit.nine_slice("panel", 8)
	root.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var sel_frame := UIKit.nine_slice("selected", 8)
	sel_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sel_frame)
	sel_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.set_meta("sel_frame", sel_frame)

	var btn := Button.new()
	btn.flat = true
	btn.text = ""
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	root.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(_on_weapon.bind(w["id"]))

	var wd = Content.weapon(w["id"])

	var icon := TextureRect.new()
	icon.texture = load(w["icon"])
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(icon)
	icon.position = Vector2(58, 8)
	icon.size = Vector2(40, 40)

	var nm := UIKit.make_label(wd.display_name, 12, UIKit.C_TEXT)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(nm)
	nm.position = Vector2(0, 52)
	nm.size = Vector2(156, 16)

	var line1 := UIKit.make_label("伤害 %.2f · 速度 %.0f" % [wd.damage, wd.speed], 12, UIKit.C_DIM)
	line1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(line1)
	line1.position = Vector2(0, 72)
	line1.size = Vector2(156, 16)

	var line2 := UIKit.make_label("行动值 %.1f" % wd.action_value(), 12, UIKit.C_DIM)
	line2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(line2)
	line2.position = Vector2(0, 88)
	line2.size = Vector2(156, 16)

	var feat_text: String = "横扫 25% · 相邻" if wd.cleave_ratio > 0.0 else "破盾"
	var line3 := UIKit.make_label(feat_text, 12, UIKit.C_GOLD)
	line3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(line3)
	line3.position = Vector2(0, 110)
	line3.size = Vector2(156, 16)


# ---------------------------------------------------------------- 状态切换

func _show_menu() -> void:
	_menu_root.visible = true
	_weapon_root.visible = false
	_difficulty_root.visible = false
	_continue_btn.disabled = not RunState.has_save()
	_continue_btn.tooltip_text = "没有可继续的进度" if not RunState.has_save() else ""


func _show_weapon() -> void:
	_menu_root.visible = false
	_weapon_root.visible = true
	_difficulty_root.visible = false
	_refresh_selection()


func _show_difficulty() -> void:
	_menu_root.visible = false
	_weapon_root.visible = false
	_difficulty_root.visible = true
	_refresh_difficulty()


func _on_new_game() -> void:
	RunState.clear_save()
	_selected = &"wood_sword"
	_difficulty = &"easy"
	_show_difficulty()


func _on_continue() -> void:
	if not RunState.has_save():
		return
	if not RunState.load_save():
		return
	get_tree().change_scene_to_file.call_deferred(RunState.continue_scene())


func _on_quit() -> void:
	get_tree().quit()


func _on_weapon(id: StringName) -> void:
	_selected = id
	_refresh_selection()


func _refresh_selection() -> void:
	for id in _panels.keys():
		var root = _panels[id]
		var sel = root.get_meta("sel_frame")
		sel.modulate = Color(1, 1, 1, 1) if id == _selected else Color(1, 1, 1, 0)
		root.get_child(0).self_modulate = Color(1.12, 1.08, 0.92, 1) if id == _selected else Color(1, 1, 1, 1)


func _on_start() -> void:
	RunState.new_run(_selected, _difficulty)
	# 先落地营地：看一眼路线、进工作台，再点「进入战斗」打第一场
	RunState.at_rest = true
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/rest_scene.tscn")
