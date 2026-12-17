extends Control
## 图鉴：武器 / 怪物。

const UIKit = preload("res://src/ui/ui_kit.gd")
const Content = preload("res://src/data/content.gd")
const Enchants = preload("res://src/data/enchants.gd")

const WEAPON_IDS := [&"wood_sword", &"iron_sword", &"diamond_sword",
	&"wood_axe", &"iron_axe", &"diamond_axe"]
const WEAPON_ART := {
	&"wood_sword": "res://assets/weapons/wooden_sword.png",
	&"iron_sword": "res://assets/weapons/iron_sword.png",
	&"diamond_sword": "res://assets/weapons/diamond_sword.png",
	&"wood_axe": "res://assets/weapons/wooden_axe.png",
	&"iron_axe": "res://assets/weapons/iron_axe.png",
	&"diamond_axe": "res://assets/weapons/diamond_axe.png",
}

const ENEMY_IDS := [&"zombie", &"zombie_sword", &"baby_zombie", &"skeleton", &"creeper",
	&"spider", &"cave_spider", &"super_spider", &"llama", &"spawner"]
const ENEMY_ART := {
	&"zombie": "res://assets/enemies/zombie.png",
	&"zombie_sword": "res://assets/enemies/zombie_iron_sword.png",
	&"baby_zombie": "res://assets/enemies/baby_zombie.png",
	&"skeleton": "res://assets/enemies/skeleton.png",
	&"creeper": "res://assets/enemies/creeper.png",
	&"spider": "res://assets/enemies/spider.png",
	&"cave_spider": "res://assets/enemies/cave_spider.png",
	&"super_spider": "res://assets/enemies/super_spider.png",
	&"llama": "res://assets/enemies/llama.png",
	&"spawner": "res://assets/enemies/spawner.png",
}
const ENEMY_SKILL_DESC := {
	&"zombie": "近战攻击，有概率举盾。",
	&"zombie_sword": "近战攻击，持铁剑时伤害更高。",
	&"baby_zombie": "近战攻击，移动速度极快。",
	&"skeleton": "远程射击，用箭矢攻击。",
	&"creeper": "蓄力后自爆，造成高额伤害。",
	&"spider": "近战撕咬。",
	&"cave_spider": "近战撕咬，命中使玩家中毒。",
	&"super_spider": "剧毒撕咬，会召唤蜘蛛、结网拖慢玩家。",
	&"llama": "唾沫：命中后玩家行动延后 15%。",
	&"spawner": "不断召唤怪物，自己不掉血。",
}
const ENEMY_NICK := {
	&"zombie_sword": "僵尸（铁剑）",
}

var _tab_weapon: Button
var _tab_enemy: Button
var _list: Control
var _detail: Control
var _mode := "weapon"
var _selected: StringName = &"wood_sword"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.build_theme()
	_bg()
	_build()
	_show("weapon")
	print("CODEX_READY")
	if OS.get_cmdline_user_args().has("--auto"):
		get_tree().quit()
	if OS.get_cmdline_user_args().has("--codex-enemy"):
		_show("enemy")
		if OS.get_cmdline_user_args().has("--codex-baby"):
			_select(&"baby_zombie")


func _bg() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/home.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build() -> void:
	var title := UIKit.make_label("图 鉴", 12, UIKit.C_TEXT)
	title.add_theme_font_size_override("font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	title.position = Vector2(0, 8)
	title.size = Vector2(640, 30)

	_tab_weapon = Button.new()
	_tab_weapon.text = "武器"
	add_child(_tab_weapon)
	_tab_weapon.position = Vector2(16, 44)
	_tab_weapon.size = Vector2(90, 28)
	_tab_weapon.pressed.connect(_show.bind("weapon"))

	_tab_enemy = Button.new()
	_tab_enemy.text = "怪物"
	add_child(_tab_enemy)
	_tab_enemy.position = Vector2(114, 44)
	_tab_enemy.size = Vector2(90, 28)
	_tab_enemy.pressed.connect(_show.bind("enemy"))

	# 左侧列表
	var lpanel := UIKit.nine_slice("panel", 8)
	lpanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lpanel)
	lpanel.position = Vector2(16, 80)
	lpanel.size = Vector2(190, 244)

	_list = Control.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list)
	_list.position = Vector2(22, 86)
	_list.size = Vector2(178, 232)

	# 右侧详情
	var dpanel := UIKit.nine_slice("panel", 8)
	dpanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dpanel)
	dpanel.position = Vector2(216, 80)
	dpanel.size = Vector2(408, 244)

	_detail = Control.new()
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_detail)
	_detail.position = Vector2(228, 90)
	_detail.size = Vector2(384, 226)

	var back := Button.new()
	back.text = "返回主界面"
	add_child(back)
	back.position = Vector2(16, 332)
	back.size = Vector2(110, 22)
	back.pressed.connect(_on_back)


func _show(mode: String) -> void:
	_mode = mode
	_tab_weapon.disabled = mode == "weapon"
	_tab_enemy.disabled = mode == "enemy"
	if mode == "weapon":
		_selected = &"wood_sword"
	else:
		_selected = &"zombie"
	_build_list()
	_build_detail()


func _build_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	var ids: Array = WEAPON_IDS if _mode == "weapon" else ENEMY_IDS
	var y := 0.0
	for id in ids:
		var b := Button.new()
		b.text = _label_of(id)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 12)
		_list.add_child(b)
		b.position = Vector2(0, y)
		b.size = Vector2(178, 20)
		b.pressed.connect(_select.bind(id))
		if id == _selected:
			b.modulate = Color(1.0, 0.86, 0.42)
		y += 21.0


func _label_of(id: StringName) -> String:
	if _mode == "weapon":
		return String(Content.weapon(id).display_name)
	var e = Content.enemy(id)
	if ENEMY_NICK.has(id):
		return String(ENEMY_NICK[id])
	return String(e.display_name)


func _select(id: StringName) -> void:
	_selected = id
	_build_list()
	_build_detail()


func _clear_detail() -> void:
	for c in _detail.get_children():
		c.queue_free()


func _build_detail() -> void:
	_clear_detail()
	if _mode == "weapon":
		_detail_weapon(_selected)
	else:
		_detail_enemy(_selected)


func _detail_weapon(id: StringName) -> void:
	var w = Content.weapon(id)
	var art := TextureRect.new()
	art.texture = load(String(WEAPON_ART.get(id, "")))
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail.add_child(art)
	art.position = Vector2(0, 2)
	art.size = Vector2(64, 64)

	var name_lbl := UIKit.make_label(w.display_name, 12, UIKit.C_GOLD)
	name_lbl.add_theme_font_size_override("font_size", 18)
	_detail.add_child(name_lbl)
	name_lbl.position = Vector2(76, 4)
	name_lbl.size = Vector2(280, 24)

	var line1 := UIKit.make_label("攻击  %.1f" % w.damage, 12, UIKit.C_TEXT)
	_detail.add_child(line1)
	line1.position = Vector2(76, 28)
	line1.size = Vector2(140, 18)

	var line2 := UIKit.make_label("速度  %.0f" % w.speed, 12, UIKit.C_TEXT)
	_detail.add_child(line2)
	line2.position = Vector2(76, 48)
	line2.size = Vector2(140, 18)

	# 特性
	var tstr := ""
	if w.cleave_ratio > 0.0:
		tstr = "横扫 %.0f%%" % (w.cleave_ratio * 100.0)
	elif w.ignore_shield:
		tstr = "破盾：无视护盾"
	var line3 := UIKit.make_label("特性  %s" % tstr, 12, UIKit.C_DIM)
	_detail.add_child(line3)
	line3.position = Vector2(180, 28)
	line3.size = Vector2(200, 18)

	# 可用魔咒
	var hdr := UIKit.make_label("可用魔咒", 12, UIKit.C_PINK)
	_detail.add_child(hdr)
	hdr.position = Vector2(0, 74)
	hdr.size = Vector2(200, 18)

	# 每张魔咒一行：名称（等级上限）+ 效果说明
	var y := 96.0
	for eid in Enchants.ENCHANTS.keys():
		var e: Dictionary = Enchants.ENCHANTS[eid]
		var chains: Array = e.get("chains", [])
		if not chains.has(w.chain):
			continue
		var head := UIKit.make_label("%s（最高 %d 级）" % [String(e["name"]), int(e["max"])], 12, UIKit.C_TEXT)
		_detail.add_child(head)
		head.position = Vector2(0, y)
		head.size = Vector2(170, 18)
		var ds := UIKit.make_label(String(e.get("desc", "")), 12, UIKit.C_DIM)
		_detail.add_child(ds)
		ds.position = Vector2(174, y)
		ds.size = Vector2(210, 18)
		y += 26.0


func _detail_enemy(id: StringName) -> void:
	var e = Content.enemy(id)
	var art := TextureRect.new()
	art.texture = load(String(ENEMY_ART.get(id, "")))
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail.add_child(art)
	art.position = Vector2(0, 0)
	art.size = Vector2(84, 116)

	var name_lbl := UIKit.make_label(_label_of(id), 12, UIKit.C_GOLD)
	name_lbl.add_theme_font_size_override("font_size", 18)
	_detail.add_child(name_lbl)
	name_lbl.position = Vector2(96, 4)
	name_lbl.size = Vector2(260, 24)

	var atk := UIKit.make_label("攻击  %.1f" % e.attack, 12, UIKit.C_TEXT)
	_detail.add_child(atk)
	atk.position = Vector2(96, 32)
	atk.size = Vector2(120, 18)

	var hp := UIKit.make_label("血量  %s" % _hp_text(e), 12, UIKit.C_TEXT)
	_detail.add_child(hp)
	hp.position = Vector2(96, 52)
	hp.size = Vector2(160, 18)

	var sp := UIKit.make_label("速度  %s" % _speed_text(e), 12, UIKit.C_TEXT)
	_detail.add_child(sp)
	sp.position = Vector2(96, 72)
	sp.size = Vector2(200, 18)

	var sk := UIKit.make_label("技能  %s" % String(e.skill_name), 12, UIKit.C_PINK)
	_detail.add_child(sk)
	sk.position = Vector2(96, 92)
	sk.size = Vector2(280, 18)

	var sd := UIKit.make_label(String(ENEMY_SKILL_DESC.get(id, "")), 12, UIKit.C_DIM)
	sd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(sd)
	sd.position = Vector2(96, 114)
	sd.size = Vector2(282, 44)

	# 额外属性
	var extra: Array = []
	if e.shield_chance > 0.0:
		extra.append("有 %.0f%% 概率举盾 %d" % [e.shield_chance * 100.0, int(e.shield_value)])
	if e.self_destruct:
		extra.append("会自爆")
	if e.no_drop:
		extra.append("击杀不掉绿宝石和经验")
	if id in Enchants.ARTHROPOD:
		extra.append("免疫中毒")
	if id in Enchants.UNDEAD:
		extra.append("亡灵生物")
	if not extra.is_empty():
		var ex := UIKit.make_label("· " + "　· ".join(extra), 12, UIKit.C_DIM)
		ex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(ex)
		ex.position = Vector2(0, 164)
		ex.size = Vector2(380, 56)


func _hp_text(e) -> String:
	if e.hp_max > 0.0:
		return "%d~%d" % [int(e.hp_min), int(e.hp_max)]
	return "%.0f" % e.max_hp


func _speed_text(e) -> String:
	if e.speed_min != e.speed_max:
		return "%.0f~%.0f" % [e.speed_min, e.speed_max]
	return "%.0f" % e.speed_min


func _on_back() -> void:
	get_tree().change_scene_to_file.call_deferred("res://src/ui/main_menu.tscn")
