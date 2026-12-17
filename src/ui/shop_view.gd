extends Control
## 商店：售出资源 / 购买消耗牌（农民） / 购买盔甲（盔甲商）。

const UIKit = preload("res://src/ui/ui_kit.gd")
const Content = preload("res://src/data/content.gd")

# 售出：{key, 名称, 图标, 单价}
const SELL := [
	{"key": "iron", "name": "铁锭", "icon": "res://assets/items/iron_ingot.png", "price": 20},
	{"key": "gunpowder", "name": "火药", "icon": "res://assets/items/gunpowder.png", "price": 20},
	{"key": "diamond", "name": "钻石", "icon": "res://assets/items/diamond.png", "price": 60},
	{"key": "carrot", "name": "胡萝卜", "icon": "res://assets/items/carrot.png", "price": 10},
]

# 农民（消耗牌）
const BUY := [
	{"key": "carrot_card", "kind": "card", "card": &"carrot", "name": "胡萝卜", "icon": "res://assets/items/carrot.png", "price": 20, "limit": 3},
	{"key": "bread_card", "kind": "card", "card": &"bread_free", "name": "小麦面包", "icon": "res://assets/items/bread.png", "price": 30, "limit": 2},
	{"key": "steak_card", "kind": "card", "card": &"steak", "name": "牛排", "icon": "res://assets/items/beef.png", "price": 30, "limit": 2},
	{"key": "gcarrot_card", "kind": "card", "card": &"golden_carrot", "name": "金胡萝卜", "icon": "res://assets/items/golden_carrot.png", "price": 50, "limit": 1},
]

# 盔甲商
const ARMORER_BUY := [
	{"key": "armorer_chainmail", "kind": "armor", "armor": "chainmail_armor", "name": "锁链盔甲（护甲值 +8）",
		"icon": "res://assets/items/chainmail_armor.png", "price": 30, "limit": 4},
	{"key": "armorer_iron", "kind": "armor", "armor": "iron_armor", "name": "铁盔甲（护甲值 +15）",
		"icon": "res://assets/items/iron_armor.png", "price": 72, "limit": 4},
	{"key": "armorer_diamond", "kind": "armor", "armor": "diamond_armor", "name": "钻石盔甲（护甲值 +25）",
		"icon": "res://assets/items/diamond_armor.png", "price": 216, "limit": 4},
	{"key": "armorer_iron_ingot", "kind": "mat", "mat": "iron", "offer": "iron", "name": "铁锭",
		"icon": "res://assets/items/iron_ingot.png", "price": 24, "limit": 3},
	{"key": "armorer_diamond_gem", "kind": "mat", "mat": "diamond", "offer": "diamond", "name": "钻石",
		"icon": "res://assets/items/diamond.png", "price": 72, "limit": 3},
]

var _hub_root: Control
var _buy_root: Control
var _trade_root: Control
var _list_root: Control
var _title: Label
var _say: Label
var _portrait: TextureRect
var _gem_labels: Array = []
var _toast: Label
var _mode := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.build_theme()
	_bg()
	_build_hub()
	_build_buy_menu()
	_build_trade()
	_show_hub()
	print("SHOP_READY node=%d gem=%d" % [RunState.node_index, RunState.emerald])
	if OS.get_cmdline_user_args().has("--auto"):
		get_tree().quit()
	if OS.get_cmdline_user_args().has("--shopsell"):
		_open("sell")
	elif OS.get_cmdline_user_args().has("--shopfarmer"):
		_open("farmer")
	elif OS.get_cmdline_user_args().has("--shoparmorer"):
		_open("armorer")
	elif OS.get_cmdline_user_args().has("--shopbuy"):
		_show_buy_menu()


func _bg() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/trade.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.05, 0.42)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _new_root() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _title_label(parent: Control, text: String) -> void:
	var t := UIKit.make_label(text, 12, UIKit.C_TEXT)
	t.add_theme_font_size_override("font_size", 24)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(t)
	t.position = Vector2(0, 10)
	t.size = Vector2(640, 30)


func _gems(parent: Control) -> void:
	var l := UIKit.make_label("绿宝石 %d" % RunState.emerald, 12, Color("3ddc84"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	parent.add_child(l)
	l.position = Vector2(440, 16)
	l.size = Vector2(184, 16)
	_gem_labels.append(l)


func _refresh_gems() -> void:
	for l in _gem_labels:
		if l != null and is_instance_valid(l):
			l.text = "绿宝石 %d" % RunState.emerald


# ---------------------------------------------------------------- 主界面

func _build_hub() -> void:
	_hub_root = _new_root()
	_title_label(_hub_root, "流浪商人")
	_gems(_hub_root)

	var sub := UIKit.make_label("「朋友，想换点什么吗？」", 12, UIKit.C_PINK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hub_root.add_child(sub)
	sub.position = Vector2(0, 44)
	sub.size = Vector2(640, 16)

	_make_big_button(_hub_root, "售出", Vector2(150, 150), "sell")
	_make_big_button(_hub_root, "购买", Vector2(350, 150), "buy_menu")

	var leave := Button.new()
	leave.text = "离开区域"
	_hub_root.add_child(leave)
	leave.position = Vector2(240, 300)
	leave.size = Vector2(160, 34)
	leave.pressed.connect(_on_leave)


func _build_buy_menu() -> void:
	_buy_root = _new_root()
	_title_label(_buy_root, "购买")
	_gems(_buy_root)

	var sub := UIKit.make_label("「想找谁做买卖？」", 12, UIKit.C_PINK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_buy_root.add_child(sub)
	sub.position = Vector2(0, 44)
	sub.size = Vector2(640, 16)

	_make_big_button(_buy_root, "农民", Vector2(150, 150), "farmer")
	_make_big_button(_buy_root, "盔甲商", Vector2(350, 150), "armorer")

	var back := Button.new()
	back.text = "返回"
	_buy_root.add_child(back)
	back.position = Vector2(16, 316)
	back.size = Vector2(90, 30)
	back.pressed.connect(_show_hub)


func _make_big_button(parent: Control, text: String, pos: Vector2, mode: String) -> void:
	var box := Control.new()
	box.position = pos
	box.size = Vector2(140, 88)
	parent.add_child(box)

	var frame := UIKit.nine_slice("panel", 8)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var lbl := UIKit.make_label(text, 12, UIKit.C_GOLD)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lbl)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var btn := Button.new()
	btn.flat = true
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	box.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if mode == "buy_menu":
		btn.pressed.connect(_show_buy_menu)
	else:
		btn.pressed.connect(_open.bind(mode))


# ---------------------------------------------------------------- 买卖面板

func _build_trade() -> void:
	_trade_root = _new_root()
	_title = UIKit.make_label("售出", 12, UIKit.C_TEXT)
	_title.add_theme_font_size_override("font_size", 24)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trade_root.add_child(_title)
	_title.position = Vector2(0, 10)
	_title.size = Vector2(640, 30)
	_gems(_trade_root)

	# 左侧列表底框
	var lbg := UIKit.nine_slice("panel", 8)
	lbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trade_root.add_child(lbg)
	lbg.position = Vector2(16, 52)
	lbg.size = Vector2(320, 240)

	_list_root = Control.new()
	_list_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trade_root.add_child(_list_root)
	_list_root.position = Vector2(24, 60)
	_list_root.size = Vector2(304, 226)

	# 右侧：商人立绘
	var fbg := UIKit.nine_slice("panel", 8)
	fbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trade_root.add_child(fbg)
	fbg.position = Vector2(348, 52)
	fbg.size = Vector2(276, 240)

	_portrait = TextureRect.new()
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trade_root.add_child(_portrait)
	_portrait.position = Vector2(460, 60)
	_portrait.size = Vector2(56, 96)

	_say = UIKit.make_label("", 12, UIKit.C_TEXT)
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trade_root.add_child(_say)
	_say.position = Vector2(360, 166)
	_say.size = Vector2(252, 96)

	_toast = UIKit.make_label("", 12, UIKit.C_GOLD)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trade_root.add_child(_toast)
	_toast.position = Vector2(0, 294)
	_toast.size = Vector2(640, 16)

	var back := Button.new()
	back.text = "返回"
	_trade_root.add_child(back)
	back.position = Vector2(16, 316)
	back.size = Vector2(90, 30)
	back.pressed.connect(_on_back)

	var leave := Button.new()
	leave.text = "离开区域"
	_trade_root.add_child(leave)
	leave.position = Vector2(240, 316)
	leave.size = Vector2(160, 30)
	leave.pressed.connect(_on_leave)


func _clear_list() -> void:
	for c in _list_root.get_children():
		c.queue_free()


func _refresh() -> void:
	_refresh_gems()
	match _mode:
		"sell":
			_title.text = "售出"
			_say.text = "「把用不上的东西卖给我吧，\n我出价很公道的。」"
			_portrait.texture = load("res://assets/ui/villager.png")
			_build_sell_rows()
		"farmer":
			_title.text = "购买"
			_say.text = "「都是好东西，\n看看有没有用得上的。」"
			_portrait.texture = load("res://assets/ui/farmer.png")
			_build_buy_rows()
		"armorer":
			_title.text = "购买 · 盔甲商"
			_say.text = "「盔甲是保命的家伙，\n我的价钱对得起手艺。」"
			_portrait.texture = load("res://assets/ui/armorer.png")
			_build_armorer_rows()


func _build_sell_rows() -> void:
	_clear_list()
	var y := 0.0
	for item in SELL:
		var have: int = _mat(String(item["key"]))
		var row := _make_row(y, StringName(item["icon"]), String(item["name"]),
			"持有 %d　售价 %d" % [have, int(item["price"])], 50.0)
		var btn: Button = row.get_meta("btn")
		btn.disabled = have <= 0
		btn.pressed.connect(_on_sell.bind(item))
		y += 56.0


func _build_buy_rows() -> void:
	_clear_list()
	var y := 0.0
	for item in BUY:
		var bought: int = int(RunState.shop_bought.get(StringName(item["key"]), 0))
		var limit: int = int(item["limit"])
		var row := _make_row(y, StringName(item["icon"]), String(item["name"]),
			"%d 绿宝石　剩余 %d / %d" % [int(item["price"]), limit - bought, limit], 50.0)
		var btn: Button = row.get_meta("btn")
		btn.disabled = bought >= limit or RunState.emerald < int(item["price"])
		btn.pressed.connect(_on_buy.bind(item))
		y += 56.0


func _armorer_items() -> Array:
	var out: Array = []
	for item in ARMORER_BUY:
		if item.get("offer", "") == "iron" and not RunState.shop_armorer_iron_offer:
			continue
		if item.get("offer", "") == "diamond" and not RunState.shop_armorer_diamond_offer:
			continue
		out.append(item)
	return out


func _build_armorer_rows() -> void:
	_clear_list()
	var y := 0.0
	for item in _armorer_items():
		var bought: int = int(RunState.shop_bought.get(StringName(item["key"]), 0))
		var limit: int = int(item["limit"])
		var row := _make_row(y, StringName(item["icon"]), String(item["name"]),
			"%d 绿宝石　剩余 %d / %d" % [int(item["price"]), limit - bought, limit], 44.0)
		var btn: Button = row.get_meta("btn")
		btn.disabled = bought >= limit or RunState.emerald < int(item["price"])
		btn.pressed.connect(_on_buy.bind(item))
		y += 44.0


func _make_row(y: float, icon_path: StringName, title: String, sub: String, row_h: float = 50.0) -> Control:
	var row := Control.new()
	row.position = Vector2(0, y)
	row.size = Vector2(304, row_h)
	_list_root.add_child(row)

	var bg := UIKit.nine_slice("panel", 8)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var icon := TextureRect.new()
	icon.texture = load(String(icon_path))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	icon.position = Vector2(6, (row_h - 30.0) / 2.0)
	icon.size = Vector2(30, 30)

	var t := UIKit.make_label(title, 12, UIKit.C_TEXT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(t)
	t.position = Vector2(42, row_h / 2.0 - 17.0)
	t.size = Vector2(252, 16)

	var s := UIKit.make_label(sub, 12, UIKit.C_DIM)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(s)
	s.position = Vector2(42, t.position.y + 16.0)
	s.size = Vector2(252, 16)

	var btn := Button.new()
	btn.flat = true
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	row.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	row.set_meta("btn", btn)
	return row


# ---------------------------------------------------------------- 交易

func _mat(key: String) -> int:
	return RunState.material(key)


func _on_sell(item: Dictionary) -> void:
	var key: String = item["key"]
	if _mat(key) <= 0:
		_toast.text = "没有%s可卖" % item["name"]
		return
	RunState.pay({key: 1})
	RunState.emerald += int(item["price"])
	_toast.text = "卖出 %s，+%d 绿宝石" % [item["name"], int(item["price"])]
	_refresh()
	RunState.save_run()


func _on_buy(item: Dictionary) -> void:
	var key: StringName = StringName(item["key"])
	var bought: int = int(RunState.shop_bought.get(key, 0))
	if bought >= int(item["limit"]):
		_toast.text = "%s 已经买满了" % item["name"]
		return
	if RunState.emerald < int(item["price"]):
		_toast.text = "绿宝石不够"
		return
	RunState.emerald -= int(item["price"])
	RunState.shop_bought[key] = bought + 1
	match String(item.get("kind", "card")):
		"card":
			RunState.add_extra_card(StringName(item["card"]))
			_toast.text = "买到 %s（牌组 +1）" % item["name"]
		"armor":
			RunState.add_armor(String(item["armor"]))
			_toast.text = "买到 %s" % item["name"]
		"mat":
			RunState.add_loot({String(item["mat"]): 1})
			_toast.text = "买到 %s" % item["name"]
	_refresh()
	RunState.save_run()


# ---------------------------------------------------------------- 切换

func _show_hub() -> void:
	_hub_root.visible = true
	_buy_root.visible = false
	_trade_root.visible = false


func _show_buy_menu() -> void:
	_hub_root.visible = false
	_buy_root.visible = true
	_trade_root.visible = false
	_refresh_gems()


func _open(mode: String) -> void:
	_mode = mode
	_hub_root.visible = false
	_buy_root.visible = false
	_trade_root.visible = true
	_toast.text = ""
	_refresh()


func _on_back() -> void:
	if _mode == "sell":
		_show_hub()
	else:
		_show_buy_menu()


func _on_leave() -> void:
	RunState.node_index += 1
	RunState.node_has_shop = false
	RunState.shop_bought = {}
	RunState.shop_armorer_iron_offer = false
	RunState.shop_armorer_diamond_offer = false
	RunState.at_rest = true
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/rest_scene.tscn")
