extends Control
## 附魔区域：先进区域（青金石），点开进附魔台。

const UIKit = preload("res://src/ui/ui_kit.gd")
const Enchants = preload("res://src/data/enchants.gd")

const ROW_Y := [44.0, 128.0, 212.0]

var _area_root: Control
var _table_root: Control

var _offers := {1: {}, 2: {}}
var _rng := RandomNumberGenerator.new()
var _toast: Label
var _rows: Array = []
var _area_gem: Label
var _table_gem: Label
var _refresh_btns := {}


func _ready() -> void:
	_rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.build_theme()
	_bg()
	_build_area()
	_build_table()
	_show_area()
	if OS.get_cmdline_user_args().has("--enchantshot"):
		_show_table()
	print("ENCHANT_READY node=%d gem=%d" % [RunState.node_index, RunState.emerald])
	if OS.get_cmdline_user_args().has("--auto"):
		get_tree().quit()


func _bg() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/enchant.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.modulate = Color(1.15, 1.1, 1.2, 1)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.35)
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
	t.position = Vector2(0, 10)
	t.size = Vector2(640, 30)


func _gem_label(parent: Control) -> Label:
	var l := UIKit.make_label("绿宝石 %d" % RunState.emerald, 12, Color("3ddc84"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	parent.add_child(l)
	l.position = Vector2(440, 16)
	l.size = Vector2(184, 16)
	if parent == _table_root:
		_table_gem = l
	else:
		_area_gem = l
	return l


# ---------------------------------------------------------------- 区域

func _build_area() -> void:
	_area_root = _new_root()
	_make_title(_area_root, "附魔台")
	_gem_label(_area_root)

	var sub := UIKit.make_label("空气里有股旧书页的味道", 12, UIKit.C_PINK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_area_root.add_child(sub)
	sub.position = Vector2(0, 42)
	sub.size = Vector2(640, 16)

	# 中央青金石
	var box := Control.new()
	box.position = Vector2(278, 96)
	box.size = Vector2(84, 84)
	_area_root.add_child(box)

	var frame := UIKit.nine_slice("panel", 8)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var icon := TextureRect.new()
	icon.texture = load("res://assets/items/lapis_lazuli.png")
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)
	icon.position = Vector2(12, 12)
	icon.size = Vector2(60, 60)

	var btn := Button.new()
	btn.flat = true
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	box.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(_show_table)

	var cap := UIKit.make_label("青金石", 12, UIKit.C_GOLD)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_area_root.add_child(cap)
	cap.position = Vector2(278, 184)
	cap.size = Vector2(84, 16)

	var tip := UIKit.make_label("点击青金石，打开附魔台", 12, UIKit.C_DIM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_area_root.add_child(tip)
	tip.position = Vector2(0, 206)
	tip.size = Vector2(640, 16)

	var leave := Button.new()
	leave.text = "离开区域"
	_area_root.add_child(leave)
	leave.position = Vector2(240, 292)
	leave.size = Vector2(160, 34)
	leave.pressed.connect(_on_leave)


# ---------------------------------------------------------------- 附魔台

func _build_table() -> void:
	_table_root = _new_root()
	_make_title(_table_root, "附魔")
	_gem_label(_table_root)

	var panel := UIKit.nine_slice("panel", 8)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table_root.add_child(panel)
	panel.position = Vector2(40, 36)
	panel.size = Vector2(560, 262)

	# 左侧：附魔台图标
	var tb := UIKit.nine_slice("panel", 8)
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table_root.add_child(tb)
	tb.position = Vector2(58, 58)
	tb.size = Vector2(96, 96)

	var ticon := TextureRect.new()
	ticon.texture = load("res://assets/items/lapis_lazuli.png")
	ticon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ticon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ticon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ticon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table_root.add_child(ticon)
	ticon.position = Vector2(70, 70)
	ticon.size = Vector2(72, 72)

	var cap := UIKit.make_label("青金石", 12, UIKit.C_GOLD)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_table_root.add_child(cap)
	cap.position = Vector2(58, 158)
	cap.size = Vector2(96, 16)

	# 左下有已获得的魔咒
	var owned := UIKit.make_label("", 12, UIKit.C_PINK)
	owned.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_table_root.add_child(owned)
	owned.position = Vector2(52, 182)
	owned.size = Vector2(112, 100)
	_rows.append(owned)

	# 右侧三档
	for tier in [1, 2, 3]:
		_build_tier_row(tier)

	_toast = UIKit.make_label("", 12, UIKit.C_GOLD)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_table_root.add_child(_toast)
	_toast.position = Vector2(0, 300)
	_toast.size = Vector2(640, 16)

	var back := Button.new()
	back.text = "返回区域"
	_table_root.add_child(back)
	back.position = Vector2(40, 318)
	back.size = Vector2(110, 30)
	back.pressed.connect(_show_area)

	var leave := Button.new()
	leave.text = "离开区域"
	_table_root.add_child(leave)
	leave.position = Vector2(490, 318)
	leave.size = Vector2(110, 30)
	leave.pressed.connect(_on_leave)


func _build_tier_row(tier: int) -> void:
	var y: float = ROW_Y[tier - 1]
	var row := Control.new()
	row.position = Vector2(172, y)
	row.size = Vector2(320, 76)
	_table_root.add_child(row)

	var bg := UIKit.nine_slice("panel", 8)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 价格
	var gem := TextureRect.new()
	gem.texture = load("res://assets/items/emerald.png")
	gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gem)
	gem.position = Vector2(10, 8)
	gem.size = Vector2(18, 18)

	var price := UIKit.make_label(str(RunState.curio_enchant_cost(int(Enchants.TIER_COST[tier]))), 12, Color("3ddc84"))
	row.add_child(price)
	price.position = Vector2(32, 9)
	price.size = Vector2(60, 16)

	# 左列：档位名 + 剩余次数
	var head := UIKit.make_label("%d 级附魔" % tier, 12, UIKit.C_DIM)
	row.add_child(head)
	head.position = Vector2(10, 32)
	head.size = Vector2(78, 16)

	var uses := UIKit.make_label("", 12, UIKit.C_DIM)
	row.add_child(uses)
	uses.position = Vector2(10, 52)
	uses.size = Vector2(78, 16)

	# 右列：结果（花费前可见）
	var offer := UIKit.make_label("", 12, UIKit.C_GOLD)
	row.add_child(offer)
	offer.position = Vector2(92, 10)
	offer.size = Vector2(220, 16)

	var desc := UIKit.make_label("", 12, UIKit.C_TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(desc)
	desc.position = Vector2(92, 30)
	desc.size = Vector2(220, 40)

	row.set_meta("tier", tier)
	row.set_meta("uses", uses)
	row.set_meta("offer", offer)
	row.set_meta("desc", desc)

	var btn := Button.new()
	btn.flat = true
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	row.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(_on_buy.bind(tier))

	# 刷新按钮放在横条外侧右边
	var rf := Button.new()
	rf.text = "刷新 10"
	rf.tooltip_text = "花 10 绿宝石换一个魔咒"
	_table_root.add_child(rf)
	rf.position = Vector2(502, y + 24)
	rf.size = Vector2(64, 28)
	rf.pressed.connect(_on_refresh.bind(tier))
	_refresh_btns[tier] = rf

	_rows.append(row)


# ---------------------------------------------------------------- 刷新

func _refresh() -> void:
	# 直接改文字，不要再新建 label（否则新旧两个会重叠）
	if _table_gem != null:
		_table_gem.text = "绿宝石 %d" % RunState.emerald
	if _area_gem != null:
		_area_gem.text = "绿宝石 %d" % RunState.emerald

	for tier in _refresh_btns.keys():
		var rb: Button = _refresh_btns[tier]
		rb.disabled = (int(RunState.enchant_uses.get(tier, 0)) >= Enchants.MAX_USES
			or (RunState.emerald < 10 and false)
			or (_offers.get(tier, {}) as Dictionary).is_empty())

	var owned_txt := "已附魔：\n"
	if RunState.enchants.is_empty():
		owned_txt += "（无）"
	else:
		var lines: Array = []
		for id in RunState.enchants.keys():
			lines.append(Enchants.name_of(id, int(RunState.enchants[id])))
		owned_txt += "\n".join(lines)
	(_rows[0] as Label).text = owned_txt

	for i in range(1, _rows.size()):
		var row: Control = _rows[i]
		var tier: int = int(row.get_meta("tier"))
		var used: int = int(RunState.enchant_uses.get(tier, 0))
		(row.get_meta("uses") as Label).text = "%d / %d" % [used, Enchants.MAX_USES]

		var offer: Label = row.get_meta("offer")
		var desc: Label = row.get_meta("desc")
		var ok_price: bool = RunState.emerald >= RunState.curio_enchant_cost(int(Enchants.TIER_COST[tier]))
		var left: bool = used < Enchants.MAX_USES

		var o: Dictionary = _offers.get(tier, {})
		if o.is_empty():
			# 没有候选（互斥挡光 / 次数用完）
			offer.text = "已无可用魔咒" if left else "次数已用完"
			offer.add_theme_color_override("font_color", UIKit.C_DIM)
			desc.text = ""
			row.modulate = Color(0.65, 0.65, 0.68, 1)
			continue

		offer.text = Enchants.name_of(o["id"], int(o["rank"]))
		offer.add_theme_color_override("font_color", UIKit.C_GOLD if left and ok_price else UIKit.C_DANGER)
		desc.text = Enchants.ENCHANTS[o["id"]]["desc"]
		if not left:
			desc.text += "（本档次数已用完）"
		elif not ok_price:
			desc.text += "（绿宝石不够）"
		row.modulate = Color(1, 1, 1, 1) if (left and ok_price) else Color(0.65, 0.65, 0.68, 1)


## 给没买过的档位重新掷 offer（已经能买的保持不变，保证「花钱前就看得到」）
func _roll_offers() -> void:
	var chain: StringName = RunState.current_chain()
	for tier in [1, 2, 3]:
		var used: int = int(RunState.enchant_uses.get(tier, 0))
		if used >= Enchants.MAX_USES:
			_offers[tier] = {}
			continue
		var cur: Dictionary = _offers.get(tier, {})
		# 现有的还合法就留着（等级必须仍然高于已有的）
		if not cur.is_empty():
			var pool: Array = Enchants.candidates(tier, chain, RunState.enchants)
			if Enchants.pool_has(pool, cur["id"], int(cur["rank"])):
				continue
		_offers[tier] = Enchants.roll(tier, chain, RunState.enchants, _rng)


func _on_refresh(tier: int) -> void:
	var cost: int = RunState.curio_enchant_cost(10)
	if RunState.emerald < cost:
		_toast.text = "绿宝石不够（刷新需要 %d）" % cost
		return
	var used: int = int(RunState.enchant_uses.get(tier, 0))
	if used >= Enchants.MAX_USES:
		_toast.text = "%d 级附魔次数已用完" % tier
		return
	if (_offers.get(tier, {}) as Dictionary).is_empty():
		_toast.text = "没有可刷新的魔咒"
		return
	RunState.emerald -= cost
	_offers[tier] = {}
	_roll_offers()
	if (_offers.get(tier, {}) as Dictionary).is_empty():
		_toast.text = "已没有别的魔咒可出了"
	else:
		var o: Dictionary = _offers[tier]
		_toast.text = "刷新为：%s" % Enchants.name_of(o["id"], int(o["rank"]))
	_refresh()
	RunState.save_run()


func _on_buy(tier: int) -> void:
	var o: Dictionary = _offers.get(tier, {})
	if o.is_empty():
		return
	var used: int = int(RunState.enchant_uses.get(tier, 0))
	if used >= Enchants.MAX_USES:
		_toast.text = "这一档已经用满 %d 次了" % Enchants.MAX_USES
		return
	var cost: int = RunState.curio_enchant_cost(int(Enchants.TIER_COST[tier]))
	if RunState.emerald < cost:
		_toast.text = "绿宝石不够（需要 %d）" % cost
		return

	RunState.emerald -= cost
	RunState.enchant_uses[tier] = used + 1
	var id: StringName = o["id"]
	var rank: int = int(o["rank"])
	# 同组互斥：买新的会顶掉旧的
	var grp: StringName = Enchants.ENCHANTS[id].get("group", &"")
	if String(grp) != "":
		for other in Enchants.ENCHANTS.keys():
			if other != id and Enchants.ENCHANTS[other].get("group", &"") == grp:
				RunState.enchants.erase(other)
	RunState.enchants[id] = rank
	_toast.text = "获得附魔：%s" % Enchants.name_of(id, rank)

	_offers[tier] = {}
	_roll_offers()
	_refresh()
	RunState.save_run()


# ---------------------------------------------------------------- 切换

func _show_area() -> void:
	_area_root.visible = true
	_table_root.visible = false


func _show_table() -> void:
	_area_root.visible = false
	_table_root.visible = true
	_roll_offers()
	_refresh()


func _on_leave() -> void:
	RunState.node_index += 1
	RunState.node_has_enchant = false
	RunState.enchant_uses = {1: 0, 2: 0, 3: 0}
	RunState.at_rest = true
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/rest_scene.tscn")
