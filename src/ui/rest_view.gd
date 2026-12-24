extends Control

const Events = preload("res://src/data/events.gd")

## 营地：三个视图——营地主页 / 工作台 / 路线图。

const UIKit = preload("res://src/ui/ui_kit.gd")
const Content = preload("res://src/data/content.gd")
const Curios = preload("res://src/data/curios.gd")

const MATS := [
	{"key": "iron", "name": "铁锭", "icon": "res://assets/items/iron_ingot.png"},
	{"key": "diamond", "name": "钻石", "icon": "res://assets/items/diamond.png"},
	{"key": "gunpowder", "name": "火药", "icon": "res://assets/items/gunpowder.png"},
	{"key": "carrot", "name": "胡萝卜", "icon": "res://assets/items/carrot.png"},
]

const RECIPES := [
	{"label": "铁剑", "cost": {"iron": 2}, "kind": "weapon", "target": &"iron_sword", "chain": &"sword", "tier": 1},
	{"label": "钻石剑", "cost": {"diamond": 2}, "kind": "weapon", "target": &"diamond_sword", "chain": &"sword", "tier": 2},
	{"label": "铁斧", "cost": {"iron": 3}, "kind": "weapon", "target": &"iron_axe", "chain": &"axe", "tier": 1},
	{"label": "钻石斧", "cost": {"diamond": 3}, "kind": "weapon", "target": &"diamond_axe", "chain": &"axe", "tier": 2},
	{"label": "淬体 · 生命上限 +1", "cost": {"diamond": 1}, "kind": "maxhp"},
	{"label": "铁甲片 · 下场开局 5 护盾", "cost": {"iron": 1}, "kind": "shield"},
	{"label": "TNT ×1 · 消耗牌", "cost": {"gunpowder": 1}, "kind": "card", "card": &"tnt"},
	{"label": "胡萝卜 ×1 · 消耗牌", "cost": {"carrot": 1}, "kind": "card", "card": &"carrot"},
	{"label": "铁盔甲 · 护甲值 +15", "cost": {"iron": 3}, "kind": "armor", "armor": &"iron_armor"},
	{"label": "钻石盔甲 · 护甲值 +25", "cost": {"diamond": 3}, "kind": "armor", "armor": &"diamond_armor"},
]

# 地图布局
const NODE_W := 52.0
const NODE_GAP := 16.0
const MAP_X0 := 56.0
const MAP_Y := 104.0

var _camp_root: Control
var _go_btn: Button
var _event_btn: Button
var _enchant_btn: Button
var _shop_btn: Button
var _chest_root: Control
var _chest_btn: Button
var _camp_gem: Label
var _camp_toast: Label
var _craft_root: Control
var _map_root: Control
var _curio_root: Control

var _list: Control
var _status: Label
var _toast: Label
var _mat_labels := {}

var _map_cards: Array = []
var _map_info_icon: TextureRect
var _map_info_name: Label
var _map_info_desc: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.build_theme()
	RunState.ensure_node_event()
	# 进入新节点：先结算唱片/五音/枕下/小菜等奇物，再判断小宝箱
	RunState.trigger_new_node_curios()
	RunState.roll_rest_chest()
	if OS.get_cmdline_user_args().has("--chest"):
		RunState.rest_chest_available = true
	# 把宝箱判定和本节点的区域配置一起持久化，避免反复读档重掷
	RunState.save_run()
	_build_common()
	_build_camp()
	_build_craft()
	_build_map()
	_build_curios()
	_show_camp()
	print("REST_READY node=%d iron=%d diamond=%d gp=%d carrot=%d wx=%s hp=%d" % [
		RunState.node_index, RunState.iron, RunState.diamond,
		RunState.gunpowder, RunState.carrot, RunState.weapon_id, int(RunState.max_hp)
	])
	if OS.get_cmdline_user_args().has("--map"):
		_show_map()
	elif OS.get_cmdline_user_args().has("--craft"):
		_show_craft()
	elif OS.get_cmdline_user_args().has("--curioview"):
		_show_curios()
	elif OS.get_cmdline_user_args().has("--chestopen"):
		await get_tree().create_timer(0.3).timeout
		_on_open_chest()
		print("CHESTTEST available=%s emerald=%d iron=%d diamond=%d gunpowder=%d carrot=%d toast=%s" % [
			RunState.rest_chest_available, RunState.emerald, RunState.iron,
			RunState.diamond, RunState.gunpowder, RunState.carrot, _camp_toast.text])
	elif OS.get_cmdline_user_args().has("--flow"):
		await get_tree().create_timer(0.4).timeout
		print("FLOW camp max_hp=%s" % RunState.max_hp)
		_on_enter_battle()
	elif OS.get_cmdline_user_args().has("--auto"):
		get_tree().quit()


# ---------------------------------------------------------------- 公共

func _build_common() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/camp.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _new_root() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _make_title(parent: Control, text: String) -> void:
	var t := UIKit.make_label(text, 12, UIKit.C_TEXT)
	t.add_theme_font_size_override("font_size", 24)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(t)
	t.position = Vector2(0, 8)
	t.size = Vector2(640, 30)


## 一个大图标按钮（带底框和名字）
func _make_icon_button(parent: Control, tex_path: String, label: String, pos: Vector2, sz: Vector2) -> Button:
	var root := Control.new()
	root.position = pos
	root.size = sz
	parent.add_child(root)

	var frame := UIKit.nine_slice("panel", 8)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var icon := TextureRect.new()
	icon.texture = load(tex_path)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(icon)
	icon.position = Vector2(10, 10)
	icon.size = sz - Vector2(20, 20)

	var btn := Button.new()
	btn.flat = true
	btn.text = ""
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	root.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cap := UIKit.make_label(label, 12, UIKit.C_TEXT)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cap)
	cap.position = Vector2(pos.x, pos.y + sz.y + 4)
	cap.size = Vector2(sz.x, 16)

	return btn


# ---------------------------------------------------------------- 营地主页

func _build_camp() -> void:
	_camp_root = _new_root()
	_make_title(_camp_root, "营地")

	var sub := UIKit.make_label("%s · %s · 你在这里休整" % [RunState.difficulty_name(), RunState.node_label()], 12, UIKit.C_PINK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_camp_root.add_child(sub)
	sub.position = Vector2(0, 40)
	sub.size = Vector2(640, 16)

	var map_btn := _make_icon_button(_camp_root, "res://assets/items/map.png", "地图", Vector2(156, 152), Vector2(64, 64))
	map_btn.pressed.connect(_show_map)

	var craft_btn := _make_icon_button(_camp_root, "res://assets/items/crafting_table.png", "合成", Vector2(244, 152), Vector2(64, 64))
	craft_btn.pressed.connect(_show_craft)

	var dk_btn := _make_icon_button(_camp_root, "res://assets/items/carrot.png", "选牌", Vector2(332, 152), Vector2(64, 64))
	dk_btn.pressed.connect(_on_enter_deck)

	var curio_btn := _make_icon_button(_camp_root, "res://assets/items/bundle.png", "奇物", Vector2(420, 152), Vector2(64, 64))
	curio_btn.pressed.connect(_show_curios)

	_camp_gem = UIKit.make_label("绿宝石 %d" % RunState.emerald, 12, Color("3ddc84"))
	_camp_gem.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_camp_root.add_child(_camp_gem)
	_camp_gem.position = Vector2(468, 14)
	_camp_gem.size = Vector2(160, 16)

	# 中间：等级与经验
	var xp_box := UIKit.nine_slice("panel", 8)
	xp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camp_root.add_child(xp_box)
	xp_box.position = Vector2(244, 82)
	xp_box.size = Vector2(152, 54)

	var xp_title := UIKit.make_label("%d 级" % RunState.level(), 12, UIKit.C_GOLD)
	xp_title.add_theme_font_size_override("font_size", 18)
	xp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_camp_root.add_child(xp_title)
	xp_title.position = Vector2(244, 88)
	xp_title.size = Vector2(152, 24)

	var xp_text: String = "经验 %d / %d" % [RunState.xp_in_level(), RunState.xp_need()]
	if RunState.level() >= RunState.XP_NEED.size():
		xp_text = "已满级"
	var xp_lbl := UIKit.make_label(xp_text, 12, UIKit.C_PINK)
	xp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_camp_root.add_child(xp_lbl)
	xp_lbl.position = Vector2(244, 115)
	xp_lbl.size = Vector2(152, 16)

	var quit := Button.new()
	quit.text = "返回主界面"
	quit.tooltip_text = "回到主界面（进度会保留，可以「继续游戏」）"
	_camp_root.add_child(quit)
	quit.position = Vector2(16, 292)
	quit.size = Vector2(104, 34)
	quit.pressed.connect(_on_back_to_menu)

	_shop_btn = Button.new()
	_shop_btn.text = "商店"
	_shop_btn.tooltip_text = "用绿宝石换消耗牌"
	_camp_root.add_child(_shop_btn)
	_shop_btn.size = Vector2(120, 34)
	_shop_btn.pressed.connect(_on_enter_shop)

	_enchant_btn = Button.new()
	_enchant_btn.text = "附魔"
	_enchant_btn.tooltip_text = "用绿宝石给武器附魔"
	_camp_root.add_child(_enchant_btn)
	_enchant_btn.position = Vector2(396, 292)
	_enchant_btn.size = Vector2(120, 34)
	_enchant_btn.pressed.connect(_on_enter_enchant)

	_event_btn = Button.new()
	_event_btn.text = "调查事件"
	_event_btn.tooltip_text = "这次区域里有可探索的事件"
	_camp_root.add_child(_event_btn)
	_event_btn.position = Vector2(324, 292)
	_event_btn.size = Vector2(140, 34)
	_event_btn.pressed.connect(_on_enter_event)

	_go_btn = Button.new()
	_go_btn.text = "进入战斗"
	_camp_root.add_child(_go_btn)
	_go_btn.position = Vector2(240, 292)
	_go_btn.size = Vector2(160, 34)
	_go_btn.pressed.connect(_on_enter_battle)

	# 宝箱结果提示
	_camp_toast = UIKit.make_label("", 12, UIKit.C_GOLD)
	_camp_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_camp_root.add_child(_camp_toast)
	_camp_toast.position = Vector2(0, 258)
	_camp_toast.size = Vector2(640, 16)

	# 右下角小宝箱：只有 roll_rest_chest() 掷出 5% 时才显示
	_chest_root = Control.new()
	_chest_root.position = Vector2(576, 274)
	_chest_root.size = Vector2(48, 64)
	_camp_root.add_child(_chest_root)

	var chest_frame := UIKit.nine_slice("panel", 8)
	chest_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_root.add_child(chest_frame)
	chest_frame.position = Vector2.ZERO
	chest_frame.size = Vector2(44, 44)

	var chest_icon := TextureRect.new()
	chest_icon.texture = load("res://assets/items/chest.png")
	chest_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chest_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chest_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chest_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_root.add_child(chest_icon)
	chest_icon.position = Vector2(6, 6)
	chest_icon.size = Vector2(32, 32)

	_chest_btn = Button.new()
	_chest_btn.flat = true
	_chest_btn.tooltip_text = "打开宝箱"
	_chest_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_chest_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	_chest_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	_chest_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_chest_root.add_child(_chest_btn)
	_chest_btn.position = Vector2.ZERO
	_chest_btn.size = Vector2(44, 44)
	_chest_btn.pressed.connect(_on_open_chest)

	var chest_cap := UIKit.make_label("宝箱", 12, UIKit.C_GOLD)
	chest_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chest_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_root.add_child(chest_cap)
	chest_cap.position = Vector2(0, 46)
	chest_cap.size = Vector2(44, 14)


# ---------------------------------------------------------------- 工作台

func _build_craft() -> void:
	_craft_root = _new_root()
	_make_title(_craft_root, "工作台")

	var sub := UIKit.make_label(RunState.node_label(), 12, UIKit.C_PINK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_craft_root.add_child(sub)
	sub.position = Vector2(0, 38)
	sub.size = Vector2(640, 16)

	_build_materials()

	var list_bg := UIKit.nine_slice("panel", 8)
	list_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_root.add_child(list_bg)
	list_bg.position = Vector2(10, 74)
	list_bg.size = Vector2(310, 226)

	_list = Control.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_root.add_child(_list)
	_list.position = Vector2(16, 80)
	_list.size = Vector2(298, 214)

	var stat_bg := UIKit.nine_slice("panel", 8)
	stat_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_root.add_child(stat_bg)
	stat_bg.position = Vector2(330, 74)
	stat_bg.size = Vector2(300, 226)

	_status = UIKit.make_label("", 12, UIKit.C_TEXT)
	_craft_root.add_child(_status)
	_status.position = Vector2(344, 86)
	_status.size = Vector2(272, 200)

	_toast = UIKit.make_label("", 12, UIKit.C_GOLD)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_craft_root.add_child(_toast)
	_toast.position = Vector2(0, 262)
	_toast.size = Vector2(640, 16)

	var back := Button.new()
	back.text = "返回营地"
	_craft_root.add_child(back)
	back.position = Vector2(16, 306)
	back.size = Vector2(100, 30)
	back.pressed.connect(_show_camp)

	var go := Button.new()
	go.text = "进入战斗"
	_craft_root.add_child(go)
	go.position = Vector2(240, 306)
	go.size = Vector2(160, 30)
	go.pressed.connect(_on_enter_battle)


func _build_materials() -> void:
	var strip := UIKit.nine_slice("panel", 8)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_root.add_child(strip)
	strip.position = Vector2(126, 56)
	strip.size = Vector2(388, 28)

	var x := 140.0
	for m in MATS:
		var icon := TextureRect.new()
		icon.texture = load(m["icon"])
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_craft_root.add_child(icon)
		icon.position = Vector2(x, 60)
		icon.size = Vector2(20, 20)

		var lbl := UIKit.make_label("0", 12, UIKit.C_TEXT)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_craft_root.add_child(lbl)
		lbl.position = Vector2(x + 22, 61)
		lbl.size = Vector2(40, 16)
		_mat_labels[m["key"]] = lbl

		x += 96.0


func _refresh() -> void:
	for k in _mat_labels.keys():
		_mat_labels[k].text = str(RunState.material(k))

	for c in _list.get_children():
		c.queue_free()

	var y := 0.0
	for r in RECIPES:
		var reason := _cannot_reason(r)
		var btn := Button.new()
		btn.text = "%s　—　%s" % [r["label"], _cost_text(r["cost"])]
		btn.disabled = reason != ""
		if reason != "":
			btn.tooltip_text = reason
		_list.add_child(btn)
		btn.position = Vector2(0, y)
		btn.size = Vector2(298, 19)
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(_on_recipe.bind(r))
		y += 20.0

	var wd = Content.weapon(RunState.weapon_id)
	var extra := ""
	if not RunState.extra_cards.is_empty():
		extra = "\n消耗牌：%s" % ", ".join(_card_names())
	var armor_txt := "无"
	if RunState.iron_armor + RunState.diamond_armor + RunState.chainmail_armor > 0:
		armor_txt = _armor_summary()
	_status.text = "武器　%s\n伤害 %.2f · 速度 %.2f · 行动值 %.1f\n特性　%s\n\n生命上限　%.2f\n下场开局护盾　%.2f\n盔甲　%s\n护甲值　%d（减伤 %.0f%%）\n牌组　13 张\n绿宝石　%d%s" % [
		wd.display_name,
		wd.damage,
		wd.speed,
		wd.action_value(),
		("横扫 25% · 只波及相邻站位" if wd.cleave_ratio > 0.0 else "破盾"),
		RunState.max_hp,
		RunState.pre_battle_shield,
		armor_txt,
		RunState.armor_value(),
		RunState.armor_value() * 0.4,
		RunState.emerald,
		extra,
	]


func _armor_name(kind: String) -> String:
	match kind:
		"iron_armor": return "铁盔甲"
		"diamond_armor": return "钻石盔甲"
		"chainmail_armor": return "锁链盔甲"
	return kind


func _armor_summary() -> String:
	var parts: Array = []
	if RunState.chainmail_armor > 0:
		parts.append("锁链×%d" % RunState.chainmail_armor)
	if RunState.iron_armor > 0:
		parts.append("铁×%d" % RunState.iron_armor)
	if RunState.diamond_armor > 0:
		parts.append("钻石×%d" % RunState.diamond_armor)
	return " · ".join(parts)


func _card_names() -> Array:
	var out: Array = []
	for id in RunState.extra_cards:
		out.append(Content.card_name(id))
	return out


func _cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for m in MATS:
		var n: int = int(cost.get(m["key"], 0))
		if n > 0:
			parts.append("%d %s" % [n, m["name"]])
	return "、".join(parts)


func _cannot_reason(r: Dictionary) -> String:
	match r["kind"]:
		"weapon":
			if RunState.current_chain() != r["chain"]:
				return "本局锁定%s线" % ("剑" if RunState.current_chain() == &"sword" else "斧")
			if RunState.current_tier() != int(r["tier"]) - 1:
				return "需要先升级到上一阶"
		"maxhp":
			if RunState.base_max_hp() >= RunState.MAX_HP_CAP:
				return "基础生命上限已达 %d" % int(RunState.MAX_HP_CAP)
		"shield":
			# 已经买过了，再买只会白花铁锭
			if RunState.pre_battle_shield >= 5.0:
				return "已购买，下场战斗开局生效"
	if not RunState.can_pay(r["cost"]):
		return "材料不足"
	return ""


func _on_recipe(r: Dictionary) -> void:
	if _cannot_reason(r) != "":
		return
	RunState.pay(r["cost"])
	match r["kind"]:
		"weapon":
			RunState.weapon_id = r["target"]
			_toast.text = "武器升级为 %s" % Content.weapon(r["target"]).display_name
		"maxhp":
			RunState.max_hp += 1.0
			_toast.text = "生命上限提升到 %.2f" % RunState.max_hp
		"shield":
			RunState.pre_battle_shield = 5.0
			_toast.text = "下场战斗开局获得 5 点护盾"
		"card":
			RunState.add_extra_card(r["card"])
			_toast.text = "牌组加入 %s" % Content.card_name(r["card"])
		"armor":
			RunState.add_armor(String(r["armor"]))
			_toast.text = "获得 %s（护甲值 %+d）" % [_armor_name(String(r["armor"])), int(RunState.ARMOR_PIECE_VALUE[String(r["armor"])])]
	_refresh()


# ---------------------------------------------------------------- 路线图

func _build_map() -> void:
	_map_root = _new_root()
	_make_title(_map_root, "路线图")

	# 节点多（普通 12 / 困难 16）时自动缩小格子，保证整条路线能放下
	var n_nodes: int = RunState.max_node
	var nw: float = NODE_W
	var gap: float = NODE_GAP
	if n_nodes > 8:
		gap = 8.0
		nw = clampf(floorf((620.0 - gap * float(n_nodes - 1)) / float(n_nodes)), 28.0, NODE_W)
	var x0: float = (640.0 - (nw * float(n_nodes) + gap * float(n_nodes - 1))) / 2.0

	var prog := UIKit.make_label("探索进度　%d / %d　·　难度 %s" % [RunState.node_index, RunState.max_node, RunState.difficulty_name()], 12, UIKit.C_PINK)
	prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_root.add_child(prog)
	prog.position = Vector2(0, 40)
	prog.size = Vector2(640, 16)

	_map_cards.clear()
	for i in range(n_nodes):
		var node_no: int = i + 1
		var x: float = x0 + i * (nw + gap)
		var is_boss: bool = node_no >= RunState.max_node

		if i < n_nodes - 1:
			var link := TextureRect.new()
			link.texture = load("res://assets/ui/map_link.png")
			link.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			link.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_map_root.add_child(link)
			link.position = Vector2(x + nw, MAP_Y + nw / 2.0 - 5)
			link.size = Vector2(gap, 10)

		var card := Control.new()
		card.position = Vector2(x, MAP_Y)
		card.size = Vector2(nw, nw)
		_map_root.add_child(card)
		_map_cards.append(card)

		var frame := UIKit.nine_slice("panel", 8)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(frame)
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var known: bool = node_no <= RunState.node_index or is_boss
		var was_event: bool = RunState.event_nodes.has(node_no)
		var icon := TextureRect.new()
		icon.texture = load(_node_icon(node_no))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(icon)
		icon.position = Vector2(6, 5)
		icon.size = Vector2(nw - 12, nw - 18)
		icon.visible = known

		var unknown := UIKit.make_label("?", 12, UIKit.C_DIM)
		unknown.add_theme_font_size_override("font_size", 20 if nw >= 46.0 else 14)
		unknown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unknown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		unknown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(unknown)
		unknown.position = Vector2(0, 4)
		unknown.size = Vector2(nw, nw - 16)
		unknown.visible = not known

		var btn := Button.new()
		btn.flat = true
		btn.text = ""
		btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		card.add_child(btn)
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.pressed.connect(_on_node_pressed.bind(node_no))

		var num := UIKit.make_label(str(node_no), 12, UIKit.C_DIM)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(num)
		num.position = Vector2(0, nw - 14)
		num.size = Vector2(nw, 13)

		if node_no < RunState.node_index:
			frame.modulate = Color(0.55, 0.8, 0.55, 1)
			icon.modulate = Color(0.6, 0.68, 0.6, 1)
		elif node_no == RunState.node_index:
			var sel := UIKit.nine_slice("selected", 8)
			sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(sel)
			sel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var mark := UIKit.make_label("当前区域", 12, UIKit.C_GOLD)
			mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_map_root.add_child(mark)
			mark.position = Vector2(x - 20, MAP_Y - 17)
			mark.size = Vector2(nw + 40, 14)
		else:
			frame.modulate = Color(0.5, 0.5, 0.55, 1)
			icon.modulate = Color(0.35, 0.37, 0.4, 1)

	var info_bg := UIKit.nine_slice("panel", 8)
	info_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_root.add_child(info_bg)
	info_bg.position = Vector2(16, 186)
	info_bg.size = Vector2(608, 74)

	_map_info_icon = TextureRect.new()
	_map_info_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map_info_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_info_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map_info_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_root.add_child(_map_info_icon)
	_map_info_icon.position = Vector2(28, 196)
	_map_info_icon.size = Vector2(52, 52)

	_map_info_name = UIKit.make_label("", 12, UIKit.C_GOLD)
	_map_root.add_child(_map_info_name)
	_map_info_name.position = Vector2(92, 194)
	_map_info_name.size = Vector2(520, 16)

	_map_info_desc = UIKit.make_label("", 12, UIKit.C_TEXT)
	_map_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_root.add_child(_map_info_desc)
	_map_info_desc.position = Vector2(92, 214)
	_map_info_desc.size = Vector2(520, 40)

	var back := Button.new()
	back.text = "返回营地"
	_map_root.add_child(back)
	back.position = Vector2(16, 286)
	back.size = Vector2(100, 30)
	back.pressed.connect(_show_camp)

	var go := Button.new()
	go.text = "进入战斗"
	_map_root.add_child(go)
	go.position = Vector2(240, 286)
	go.size = Vector2(160, 30)
	go.pressed.connect(_on_enter_battle)


## 节点图标：首领钻石剑 / 附魔青金石 / 事件宝箱 / 战斗铁剑
func _node_icon(node_no: int) -> String:
	if node_no >= RunState.max_node:
		return "res://assets/weapons/diamond_sword.png"
	if RunState.shop_nodes.has(node_no):
		return "res://assets/items/emerald.png"
	if RunState.enchant_nodes.has(node_no):
		return "res://assets/items/lapis_lazuli.png"
	if RunState.event_nodes.has(node_no):
		return "res://assets/items/chest.png"
	return "res://assets/weapons/iron_sword.png"


func _on_node_pressed(node_no: int) -> void:
	var is_boss: bool = node_no >= RunState.max_node
	var was_event: bool = RunState.event_nodes.has(node_no)
	var was_ench: bool = RunState.enchant_nodes.has(node_no)
	_map_info_icon.texture = load(_node_icon(node_no))
	_map_info_icon.modulate = Color(1, 1, 1, 1)

	var was_shop: bool = RunState.shop_nodes.has(node_no)
	var kind := "战斗"
	if is_boss:
		kind = "首领"
	elif was_shop:
		kind = "商店"
	elif was_ench:
		kind = "附魔"
	elif was_event:
		kind = "事件"
	_map_info_name.text = "%d · %s" % [node_no, kind]

	if node_no < RunState.node_index:
		if was_ench:
			_map_info_desc.text = "附魔 · 已探索。"
		elif was_event:
			_map_info_desc.text = "事件 · 已探索。"
		else:
			_map_info_desc.text = "已通过。"
	elif node_no == RunState.node_index:
		if is_boss:
			_map_info_desc.text = "最终战斗。首领是刷怪笼或超级蜘蛛中的一个。"
		elif was_ench:
			_map_info_desc.text = "附魔 · 已探索。接下来进入战斗并胜利后，可以带着战利品回营地休整。"
		elif was_event:
			_map_info_desc.text = "事件 · 已探索。接下来进入战斗并胜利后，可以带着战利品回营地休整。"
		else:
			_map_info_desc.text = "当前所在的节点。进入战斗并胜利后，可以带着战利品回营地休整。"
			if RunState.node_has_event:
				_map_info_desc.text += "\n这个区域还有一处事件可以探索（回营地选「调查事件」）。"
			if RunState.node_has_enchant:
				_map_info_desc.text += "\n这里还有一座附魔台（回营地选「附魔」）。"
			if RunState.node_has_shop:
				_map_info_desc.text += "\n这里有流浪商人（回营地选「商店」）。"
	else:
		_map_info_desc.text = "最终战斗：击败首领即可通关。" if is_boss else "未知区域。"


# ---------------------------------------------------------------- 奇物

func _build_curios() -> void:
	_curio_root = _new_root()
	_curio_root.visible = false
	_make_title(_curio_root, "奇物")
	var sub := UIKit.make_label("本局已拥有与已损毁的奇物", 12, UIKit.C_PINK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_curio_root.add_child(sub)
	sub.position = Vector2(0, 40)
	sub.size = Vector2(640, 16)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(58, 76)
	scroll.size = Vector2(524, 232)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_curio_root.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)

	var any := false
	for id in Curios.ORDER:
		var n: int = RunState.curio_count(id)
		var destroyed: bool = RunState.curios_destroyed.has(id)
		if n <= 0 and not destroyed:
			continue
		any = true
		box.add_child(_curio_row(id, n, destroyed))
	if not any:
		var empty := UIKit.make_label("还没有奇物。可以在奇物商或事件中获得。", 14, UIKit.C_TEXT)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.custom_minimum_size = Vector2(500, 80)
		box.add_child(empty)

	var back := Button.new()
	back.text = "返回营地"
	_curio_root.add_child(back)
	back.position = Vector2(250, 316)
	back.size = Vector2(140, 32)
	back.pressed.connect(_show_camp)


func _curio_row(id: StringName, n: int, destroyed: bool = false) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)

	var icon := TextureRect.new()
	icon.texture = load(Curios.icon_of(id))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(42, 42)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if destroyed:
		icon.modulate = Color(0.45, 0.45, 0.45, 1.0)
	row.add_child(icon)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	row.add_child(vb)

	var tier: int = Curios.tier_of(id)
	var title_text: String = Curios.name_of(id)
	if tier > 0:
		title_text += "  " + "★".repeat(tier)
	if n > 1:
		title_text += "  ×%d" % n
	var title := UIKit.make_label(title_text, 14, UIKit.C_DIM if destroyed else UIKit.C_GOLD)
	vb.add_child(title)

	var desc := UIKit.make_label(Curios.def(id).get("desc", ""), 11, UIKit.C_DIM if destroyed else UIKit.C_TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(444, 0)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(desc)

	if destroyed:
		var dl := UIKit.make_label("已损毁", 11, Color("ff8a8a"))
		dl.custom_minimum_size = Vector2(444, 0)
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(dl)
	else:
		var prog := _curio_progress_text(id)
		if prog != "":
			var pl := UIKit.make_label(prog, 11, Color("8ee06a"))
			pl.custom_minimum_size = Vector2(444, 0)
			pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vb.add_child(pl)
	return row


func _curio_progress_text(id: StringName) -> String:
	# 可损毁奇物统一显示剩余次数
	if bool(Curios.def(id).get("destructible", false)):
		return "剩余次数：%d" % RunState.curio_remaining_uses(id)
	match id:
		&"crafter":
			return "已累计增伤：+%d%%（%d 次消耗牌）" % [RunState.curio_counter(id, "cost") * 3, RunState.curio_counter(id, "cost")]
		&"majang":
			return "已累计生命上限：+%d（最多 +5）" % RunState.curio_counter(id, "hp")
		&"disc_fragment_5":
			return "当前唱片碎片与复制碎片总数：%d / 5" % (RunState.curio_count(&"disc_fragment_5") + RunState.curio_count(&"disc_copy"))
	return ""


# ---------------------------------------------------------------- 视图切换

func _show_camp() -> void:
	_camp_root.visible = true
	_craft_root.visible = false
	_map_root.visible = false
	_curio_root.visible = false
	if _chest_root != null:
		_chest_root.visible = RunState.rest_chest_available
	# 最多三个区域选项：战斗 / 事件 / 附魔，居中排开
	var btns: Array = [_go_btn]
	_event_btn.visible = RunState.node_has_event
	_enchant_btn.visible = RunState.node_has_enchant
	_shop_btn.visible = RunState.node_has_shop
	if RunState.node_has_event:
		btns.append(_event_btn)
	if RunState.node_has_enchant:
		btns.append(_enchant_btn)
	if RunState.node_has_shop:
		btns.append(_shop_btn)
	var n: int = btns.size()
	var bw: float = [160.0, 140.0, 120.0, 104.0][n - 1]
	var gap: int = [0, 12, 16, 10][n - 1]
	var total: float = float(n) * bw + float((n - 1) * gap)
	var x0: float = max(124.0, (640.0 - total) / 2.0)
	for i in range(n):
		var b: Button = btns[i]
		b.size = Vector2(bw, 34)
		b.position = Vector2(x0 + float(i) * (bw + float(gap)), 292)


## 打开休整界面右下角的小宝箱：一半概率 1~100 绿宝石，一半概率 1~2 个随机材料
func _on_open_chest() -> void:
	if not RunState.rest_chest_available:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var msg := ""
	if rng.randf() < 0.5:
		var gems: int = rng.randi_range(1, 100)
		RunState.emerald += gems
		msg = "宝箱：获得 %d 绿宝石" % gems
	else:
		var n: int = rng.randi_range(1, 2)
		var loot := {"iron": 0, "diamond": 0, "gunpowder": 0, "carrot": 0}
		for i in range(n):
			var m: Dictionary = MATS[rng.randi_range(0, MATS.size() - 1)]
			var k: String = String(m["key"])
			loot[k] = int(loot.get(k, 0)) + 1
		RunState.add_loot(loot)
		var parts: Array = []
		for m in MATS:
			var c: int = int(loot.get(String(m["key"]), 0))
			if c > 0:
				parts.append("%d %s" % [c, String(m["name"])])
		msg = "宝箱：获得 " + "、".join(parts)

	RunState.rest_chest_available = false
	RunState.save_run()
	if _chest_root != null:
		_chest_root.visible = false
	if _camp_gem != null:
		_camp_gem.text = "绿宝石 %d" % RunState.emerald
	if _camp_toast != null:
		_camp_toast.text = msg
	_refresh()


func _show_craft() -> void:
	_camp_root.visible = false
	_craft_root.visible = true
	_map_root.visible = false
	_curio_root.visible = false
	_refresh()


func _show_map() -> void:
	_camp_root.visible = false
	_craft_root.visible = false
	_map_root.visible = true
	_curio_root.visible = false
	_on_node_pressed(RunState.node_index)


func _show_curios() -> void:
	_camp_root.visible = false
	_craft_root.visible = false
	_map_root.visible = false
	_curio_root.visible = true


func _on_enter_deck() -> void:
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/deck_scene.tscn")


func _on_enter_shop() -> void:
	# 只有真的走进商店才记下这个节点（修复地图商店图标误显示）
	if not RunState.shop_nodes.has(RunState.node_index):
		RunState.shop_nodes.append(RunState.node_index)
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/shop_scene.tscn")


func _on_enter_enchant() -> void:
	# 记下来，地图上这个节点以后显示成青金石
	if not RunState.enchant_nodes.has(RunState.node_index):
		RunState.enchant_nodes.append(RunState.node_index)
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/enchant_scene.tscn")


func _on_enter_event() -> void:
	# 记下来，地图上这个节点以后就显示成宝箱
	if not RunState.event_nodes.has(RunState.node_index):
		RunState.event_nodes.append(RunState.node_index)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	RunState.load_bank()
	RunState.start_event(Events.pick_random_filtered(rng, RunState.bank))
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/event_scene.tscn")


func _on_back_to_menu() -> void:
	get_tree().change_scene_to_file.call_deferred("res://src/ui/main_menu.tscn")


func _on_enter_battle() -> void:
	RunState.at_rest = false
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/battle_scene.tscn")
