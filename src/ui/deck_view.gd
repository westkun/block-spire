extends Control
## 选牌：挑下一场战斗要带入的消耗牌（最多 7 张）。

const UIKit = preload("res://src/ui/ui_kit.gd")
const Content = preload("res://src/data/content.gd")

var _list: Control
var _count_lbl: Label
var _rows: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.build_theme()
	_bg()
	_build()
	_refresh()
	if OS.get_cmdline_user_args().has("--auto"):
		get_tree().quit()


func _bg() -> void:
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


func _build() -> void:
	var title := UIKit.make_label("选牌", 12, UIKit.C_TEXT)
	title.add_theme_font_size_override("font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	title.position = Vector2(0, 8)
	title.size = Vector2(640, 30)

	_count_lbl = UIKit.make_label("", 12, UIKit.C_PINK)
	_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_count_lbl)
	_count_lbl.position = Vector2(0, 42)
	_count_lbl.size = Vector2(640, 16)

	var panel := UIKit.nine_slice("panel", 8)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.position = Vector2(60, 64)
	panel.size = Vector2(520, 232)

	_list = Control.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list)
	_list.position = Vector2(70, 72)
	_list.size = Vector2(500, 216)

	var back := Button.new()
	back.text = "返回营地"
	add_child(back)
	back.position = Vector2(16, 306)
	back.size = Vector2(104, 30)
	back.pressed.connect(_on_back)


func _clear() -> void:
	for c in _list.get_children():
		c.queue_free()
	_rows.clear()


func _refresh() -> void:
	if RunState.selected_idx.is_empty() and not RunState.extra_cards.is_empty():
		RunState.reset_selection()
	_count_lbl.text = "已选 %d / %d（牌组共 %d 张消耗牌）" % [
		RunState.selected_idx.size(), RunState.MAX_CONSUMABLES, RunState.extra_cards.size()]
	_clear()

	var total: int = RunState.extra_cards.size()
	if total == 0:
		var empty := UIKit.make_label("你现在还没有消耗牌。\n去工作台合成，或者找商人买一点吧。", 12, UIKit.C_DIM)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(empty)
		empty.position = Vector2(0, 70)
		empty.size = Vector2(500, 60)
		return

	# 两列
	var col_w := 246.0
	for i in range(total):
		var col: int = i % 2
		var row_i: int = i / 2
		var c = Content.card(RunState.extra_cards[i])
		var nm: String = c.display_name if c != null else String(RunState.extra_cards[i])
		var picked: bool = RunState.selected_idx.has(i)

		var row := Control.new()
		row.position = Vector2(col * (col_w + 8.0), row_i * 42.0)
		row.size = Vector2(col_w, 38)
		_list.add_child(row)

		var bg := UIKit.nine_slice("panel", 8)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.modulate = Color(1, 1, 1, 1) if picked else Color(0.62, 0.64, 0.68, 1)
		row.add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var icon := TextureRect.new()
		icon.texture = load(CardViewScript_art(RunState.extra_cards[i]))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		icon.position = Vector2(6, 5)
		icon.size = Vector2(30, 30)

		var lbl := UIKit.make_label(nm, 12, UIKit.C_TEXT if picked else UIKit.C_DIM)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)
		lbl.position = Vector2(46, 12)
		lbl.size = Vector2(130, 16)

		var mark := UIKit.make_label("✓ 已选" if picked else "未选", 12, UIKit.C_GOLD if picked else UIKit.C_DIM)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(mark)
		mark.position = Vector2(170, 12)
		mark.size = Vector2(70, 16)

		var btn := Button.new()
		btn.flat = true
		btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		row.add_child(btn)
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.pressed.connect(_toggle.bind(i))


func CardViewScript_art(id: StringName) -> String:
	var cv = load("res://src/ui/card_view.gd")
	var art: Dictionary = cv.CARD_ART
	return art.get(id, "res://assets/ui/card_frame.png")


func _toggle(i: int) -> void:
	var at: int = RunState.selected_idx.find(i)
	if at >= 0:
		RunState.selected_idx.remove_at(at)
	elif RunState.selected_idx.size() < RunState.MAX_CONSUMABLES:
		RunState.selected_idx.append(i)
	RunState.selected_idx.sort()
	RunState.save_run()
	_refresh()


func _on_back() -> void:
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/rest_scene.tscn")
