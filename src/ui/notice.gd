extends CanvasLayer
## 全局弹出提示：跨场景显示，自动堆叠与淡出。

const UIKit = preload("res://src/ui/ui_kit.gd")
const MAX_NOTICES := 6

var _stack: VBoxContainer


func _ready() -> void:
	layer = 120
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.build_theme()
	add_child(root)

	_stack = VBoxContainer.new()
	_stack.anchor_left = 0.0
	_stack.anchor_right = 1.0
	_stack.anchor_top = 0.0
	_stack.anchor_bottom = 0.0
	_stack.offset_left = 40.0
	_stack.offset_right = -40.0
	_stack.offset_top = 58.0
	_stack.offset_bottom = 300.0
	_stack.alignment = BoxContainer.ALIGNMENT_BEGIN
	_stack.add_theme_constant_override("separation", 4)
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_stack)


func push(text: String, color: Color = Color("f2d16b")) -> void:
	if text == "":
		return
	if _stack == null:
		return
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 5)
	panel.add_child(margin)

	var label := UIKit.make_label(text, 12, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(label)

	_stack.add_child(panel)
	while _stack.get_child_count() > MAX_NOTICES:
		var old = _stack.get_child(0)
		_stack.remove_child(old)
		old.queue_free()

	panel.modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(panel, "modulate:a", 1.0, 0.15)
	await get_tree().create_timer(2.8).timeout
	if not is_instance_valid(panel):
		return
	var fade_out := create_tween()
	fade_out.tween_property(panel, "modulate:a", 0.0, 0.25)
	await fade_out.finished
	if is_instance_valid(panel):
		panel.queue_free()
