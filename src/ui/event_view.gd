extends Control
## 事件界面：一棵对话树，选项决定结果。

const UIKit = preload("res://src/ui/ui_kit.gd")
const Events = preload("res://src/data/events.gd")
const Content = preload("res://src/data/content.gd")

const PANEL_X := 36.0
const PANEL_Y := 16.0
const PANEL_W := 568.0
const PANEL_H := 328.0
const PAD := 12.0
const OPT_H := 30.0
const OPT_GAP := 4.0

var _rng := RandomNumberGenerator.new()
var _shown_node := ""
var _shown := {}

var _tag: Label
var _title: Label
var _star: TextureRect
var _body: Label
var _outcome: Label
var _options_root: Control
var _end_button: Button
var _gem_label: Label


func _ready() -> void:
	_rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.build_theme()
	_build()

	# 带 --event 进来时给点材料，方便看选项可用性
	if OS.get_cmdline_user_args().has("--event") and not RunState.event_active():
		RunState.carrot = 2
		RunState.start_event(&"mining")

	if not RunState.event_active():
		RunState.load_bank()
		RunState.start_event(Events.pick_random_filtered(_rng, RunState.bank))
		RunState.save_run()

	_render()
	print("EVENT_READY id=%s node=%s done=%s" % [RunState.event_id, RunState.event_node, RunState.event_done])
	if OS.get_cmdline_user_args().has("--flow"):
		await get_tree().create_timer(0.3).timeout
		var opt = Events.EVENTS[&"rotten_fan"]["nodes"]["intro"]["options"][2]
		_on_option(opt)
		print("FLOW after_option max_hp=%s" % RunState.max_hp)
		await get_tree().create_timer(0.3).timeout
		_on_end_event()
	if OS.get_cmdline_user_args().has("--autobattle"):
		await get_tree().create_timer(0.25).timeout
		var anode: Dictionary = Events.get_node(RunState.event_id, RunState.event_node)
		var aopts: Array = anode.get("options", [])
		if not aopts.is_empty():
			_on_option(aopts[0])
	if OS.get_cmdline_user_args().has("--gemtest"):
		await get_tree().create_timer(0.25).timeout
		var gnode: Dictionary = Events.get_node(RunState.event_id, RunState.event_node)
		var gopts: Array = gnode.get("options", [])
		if not gopts.is_empty():
			_on_option(gopts[0])
			print("GEMTEST emerald=%d label=%s event_node=%s" % [RunState.emerald, _gem_label.text, RunState.event_node])
	if OS.get_cmdline_user_args().has("--auto"):
		get_tree().quit()


func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/event.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.modulate = Color(1.25, 1.2, 1.15, 1)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.3)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 主面板
	var panel := UIKit.nine_slice("panel", 8)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.position = Vector2(PANEL_X, PANEL_Y)
	panel.size = Vector2(PANEL_W, PANEL_H)

	var inner_x: float = PANEL_X + PAD
	var inner_w: float = PANEL_W - PAD * 2.0

	# 左上角小标签
	var tag_bg := UIKit.nine_slice("intent", 8)
	tag_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tag_bg)
	tag_bg.position = Vector2(inner_x, PANEL_Y + 10)
	tag_bg.size = Vector2(52, 20)

	_tag = UIKit.make_label("事件", 12, UIKit.C_PINK)
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_tag)
	_tag.position = Vector2(inner_x, PANEL_Y + 10)
	_tag.size = Vector2(52, 20)

	# 标题（四角星 + 事件名）
	_star = TextureRect.new()
	_star.texture = load("res://assets/ui/icon_star.png")
	_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_star)
	_star.position = Vector2(inner_x, PANEL_Y + 41)
	_star.size = Vector2(18, 18)

	_title = UIKit.make_label("", 12, UIKit.C_GOLD)
	_title.add_theme_font_size_override("font_size", 18)
	add_child(_title)
	_title.position = Vector2(inner_x + 24, PANEL_Y + 38)
	_title.size = Vector2(inner_w - 20, 24)

	# 正文
	_body = UIKit.make_label("", 12, UIKit.C_TEXT)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(_body)
	_body.position = Vector2(inner_x, PANEL_Y + 68)
	_body.size = Vector2(inner_w, 84)

	# 结果提示
	_outcome = UIKit.make_label("", 12, UIKit.C_HP)
	_outcome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_outcome)
	_outcome.position = Vector2(inner_x, PANEL_Y + 152)
	_outcome.size = Vector2(inner_w, 18)

	# 分隔线
	var div := UIKit.nine_slice("divider", 0)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(div)
	div.position = Vector2(inner_x, PANEL_Y + 174)
	div.size = Vector2(inner_w, 4)

	_options_root = Control.new()
	_options_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_options_root)
	_options_root.position = Vector2(inner_x, PANEL_Y + 184)
	_options_root.size = Vector2(inner_w, OPT_H * 3.0 + OPT_GAP * 2.0)

	_gem_label = UIKit.make_label("绿宝石 %d" % RunState.emerald, 12, Color("3ddc84"))
	_gem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_gem_label)
	_gem_label.position = Vector2(436, 14)
	_gem_label.size = Vector2(188, 16)

	_end_button = Button.new()
	_end_button.text = "结束事件"
	add_child(_end_button)
	_end_button.position = Vector2(PANEL_X + PANEL_W - PAD - 110, PANEL_Y + PANEL_H - 40)
	_end_button.size = Vector2(110, 30)
	_end_button.pressed.connect(_on_end_event)


# ---------------------------------------------------------------- 渲染

func _render() -> void:
	if _gem_label != null:
		_gem_label.text = "绿宝石 %d" % RunState.emerald
	var ev: Dictionary = Events.get_event(RunState.event_id)
	_title.text = String(ev.get("title", "事件"))
	_tag.text = "事件"

	var node: Dictionary = Events.get_node(RunState.event_id, RunState.event_node)
	_body.text = String(node.get("text", ""))

	_outcome.text = RunState.event_text
	_outcome.add_theme_color_override("font_color", UIKit.C_HP if not RunState.event_done else UIKit.C_GOLD)

	for c in _options_root.get_children():
		c.queue_free()

	_end_button.disabled = not RunState.event_done

	if RunState.event_done:
		_end_button.text = "结束事件"
		return

	# show_chance：进节点时掷一次，同一节点内保持稳定
	if _shown_node != RunState.event_node:
		_shown_node = RunState.event_node
		_shown = {}
		var raw_opts: Array = node.get("options", [])
		for i in range(raw_opts.size()):
			var chance: float = float(raw_opts[i].get("show_chance", 1.0))
			_shown[i] = chance >= 1.0 or _rng.randf() < chance

	var opts: Array = node.get("options", [])
	var y := 0.0
	var idx := 0
	for i in range(opts.size()):
		if not _shown.get(i, true):
			idx += 1
			continue
		_build_option(opts[i], idx, y)
		y += OPT_H + OPT_GAP
		idx += 1


func _build_option(opt: Dictionary, idx: int, y: float) -> void:
	var w: float = PANEL_W - PAD * 2.0
	var root := Control.new()
	root.position = Vector2(0, y)
	root.size = Vector2(w, OPT_H)
	_options_root.add_child(root)

	var frame := UIKit.nine_slice("panel", 8)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var arrow := TextureRect.new()
	arrow.texture = load("res://assets/ui/icon_arrow.png")
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.size = Vector2(12, 12)
	arrow.position = Vector2(10, (OPT_H - 12) / 2.0)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(arrow)

	var reason: String = Events.option_block_reason(opt, RunState)
	var usable: bool = reason == ""

	var label := UIKit.make_label(String(opt.get("label", "选项")), 12,
		UIKit.C_TEXT if usable else Color(0.45, 0.48, 0.5))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)
	label.position = Vector2(30, 7)
	label.size = Vector2(w - 270, 16)

	# 右侧预告：能得到什么
	var preview: String = ""
	var outs: Array = opt.get("outcomes", [])
	if outs.size() == 1:
		preview = Events.describe_reward(outs[0].get("reward", {}), outs[0].get("cards", []))
	elif outs.is_empty():
		preview = Events.describe_reward(opt.get("reward", {}), opt.get("cards", []))
		if preview == "" and opt.has("reward_range"):
			preview = Events.describe_reward_range(opt.get("reward_range", {}))
	if int(opt.get("max_hp", 0)) != 0:
		var hp_txt := "生命上限 %+d" % int(opt["max_hp"])
		preview = (hp_txt + " · " + preview) if preview != "" else hp_txt

	var cost_txt: String = Events.describe_cost(opt.get("cost", {}))
	if cost_txt != "":
		preview = (cost_txt + " → " + preview) if preview != "" else cost_txt
	if not usable:
		preview = reason
	if preview != "":
		var pv := UIKit.make_label(preview, 12, UIKit.C_GOLD if usable else UIKit.C_DANGER)
		pv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(pv)
		pv.position = Vector2(w - 258, 7)
		pv.size = Vector2(244, 16)

	var btn := Button.new()
	btn.flat = true
	btn.text = ""
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	root.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.disabled = not usable
	if not usable:
		btn.tooltip_text = reason
	else:
		btn.pressed.connect(_on_option.bind(opt))

	if not usable:
		root.modulate = Color(0.7, 0.7, 0.72, 1)


# ---------------------------------------------------------------- 交互

func _on_option(opt: Dictionary) -> void:
	if Events.option_block_reason(opt, RunState) != "":
		return

	var out: Dictionary = Events.resolve(opt, RunState, _rng)
	var bits: Array = []

	# 发奖
	var reward: Dictionary = out.get("reward", {})
	if not reward.is_empty():
		RunState.add_loot(reward)
	for c in out.get("cards", []):
		RunState.add_extra_card(StringName(c))
	# 随机牌组：抽一组发
	var pools: Array = opt.get("random_cards", [])
	if not pools.is_empty():
		var pick: Array = pools[_rng.randi_range(0, pools.size() - 1)]
		for c in pick:
			RunState.add_extra_card(StringName(c))
		bits.append("获得 1 张%s" % Content.card_name(StringName(pick[0])))

	# 银行
	var dep: int = int(out.get("bank_deposit", 0))
	if dep > 0:
		RunState.bank = dep
		RunState.save_bank()
		bits.append("银行记下了 %d 绿宝石" % dep)
	if bool(out.get("bank_withdraw", false)) and RunState.bank > 0:
		var got: int = RunState.bank
		RunState.emerald += got
		RunState.bank = 0
		RunState.save_bank()
		bits.append("取出 %d 绿宝石" % got)

	var desc: String = Events.describe_reward(reward, out.get("cards", []))
	if desc != "":
		bits.append(desc)
	if String(out.get("text", "")) != "":
		bits.append(String(out["text"]))
	RunState.event_text = " ".join(bits)

	# 生命上限永久变化（腐肉）
	var dh: int = int(out.get("max_hp", 0))
	if dh != 0:
		RunState.max_hp = max(1.0, RunState.max_hp + float(dh))
		bits.append("生命上限 %+d" % dh)

	# 牧师祝福：下一场战斗开局带状态
	var ns: Dictionary = out.get("next_status", {})
	if not ns.is_empty():
		RunState.next_battle_status = ns
		bits.append("下一次战斗开局获得「%s %d」" % [
			UIKit.STATUS_NAMES.get(StringName(ns["id"]), ns["id"]), int(ns.get("level", 1))])
	RunState.event_text = " ".join(bits)

	if bool(out.get("battle", false)):
		RunState.event_battle = true
		RunState.pending_battle_reward = int(out.get("battle_reward", 0))
		RunState.event_battle_buff = out.get("battle_buff", {})
		RunState.event_battle_buff2 = out.get("battle_buff2", {})
		var battle_enemies: Array = out.get("battle_enemies", [])
		if battle_enemies.is_empty():
			# 事件没有写死敌人时，兜底用当前节点的怪物，绝对不能进空战斗
			battle_enemies = RunState.enemies_for_node()
		RunState.last_enemies = battle_enemies
		RunState.event_battle_delay = float(out.get("battle_delay", 0.0))
		RunState.event_text = "你击退了怪物。"
		RunState.save_run()
		get_tree().change_scene_to_file.call_deferred("res://src/ui/battle_scene.tscn")
		return

	var goto: String = String(out.get("goto", ""))
	if goto != "":
		RunState.event_node = goto
		RunState.event_done = false
	elif bool(out.get("end", false)):
		RunState.event_done = true

	RunState.save_run()
	_render()


func _on_end_event() -> void:
	if not RunState.event_done:
		return
	RunState.node_index += 1
	RunState.clear_event()
	RunState.at_rest = true
	RunState.save_run()
	get_tree().change_scene_to_file.call_deferred("res://src/ui/rest_scene.tscn")
