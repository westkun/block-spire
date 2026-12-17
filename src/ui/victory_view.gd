extends Control
## 通关结算界面。

const UIKit = preload("res://src/ui/ui_kit.gd")
const Content = preload("res://src/data/content.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.build_theme()

	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/home.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := UIKit.nine_slice("panel", 8)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.position = Vector2(140, 44)
	panel.size = Vector2(360, 270)

	var title := UIKit.make_label("登 顶 成 功", 12, UIKit.C_GOLD)
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	title.position = Vector2(140, 58)
	title.size = Vector2(360, 38)

	var sub := UIKit.make_label("你击败了最终首领，从区块尖塔走了出来。", 12, UIKit.C_PINK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)
	sub.position = Vector2(140, 100)
	sub.size = Vector2(360, 16)

	var wd = Content.weapon(RunState.weapon_id)
	var extra := ""
	if not RunState.extra_cards.is_empty():
		extra = "\n牌组中的消耗牌　%d 张" % RunState.extra_cards.size()

	var stats := UIKit.make_label(
		"通过节点　%d / %d\n最终武器　%s（伤害 %.2f）\n生命上限　%.2f%s\n\n剩余材料\n铁锭 %d　钻石 %d　火药 %d　胡萝卜 %d" % [
			RunState.max_node, RunState.max_node,
			wd.display_name, wd.damage,
			RunState.max_hp, extra,
			RunState.iron, RunState.diamond, RunState.gunpowder, RunState.carrot,
		],
		12, UIKit.C_TEXT)
	add_child(stats)
	stats.position = Vector2(164, 126)
	stats.size = Vector2(312, 126)

	var back := Button.new()
	back.text = "返回主菜单"
	add_child(back)
	back.position = Vector2(250, 264)
	back.size = Vector2(140, 30)
	back.pressed.connect(_on_back)

	print("VICTORY_READY wx=%s hp=%.2f iron=%d diamond=%d" % [
		RunState.weapon_id, RunState.max_hp, RunState.iron, RunState.diamond
	])
	if OS.get_cmdline_user_args().has("--auto"):
		get_tree().quit()


func _on_back() -> void:
	RunState.run_cleared = true
	RunState.clear_save()
	if OS.get_cmdline_user_args().has("--shot") or OS.get_cmdline_user_args().has("--auto"):
		get_tree().quit()
		return
	get_tree().change_scene_to_file.call_deferred("res://src/ui/main_menu.tscn")
