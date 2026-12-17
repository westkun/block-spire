extends RefCounted
## UI 工具箱：统一字体、配色、九宫格样式。
## 所有界面元素都从这里取样式，改一处全改。

const FONT_PATH := "res://assets/fonts/fusion-pixel-12px-proportional-zh_hans.ttf"

const TEX := {
	"panel": "res://assets/ui/panel.png",
	"btn_normal": "res://assets/ui/button_normal.png",
	"btn_hover": "res://assets/ui/button_hover.png",
	"btn_pressed": "res://assets/ui/button_pressed.png",
	"btn_disabled": "res://assets/ui/button_disabled.png",
	"bar_frame": "res://assets/ui/bar_frame.png",
	"bar_hp": "res://assets/ui/bar_fill_hp.png",
	"bar_shield": "res://assets/ui/bar_fill_shield.png",
	"bar_action": "res://assets/ui/bar_fill_action.png",
	"bar_armor": "res://assets/ui/bar_fill_armor.png",
	"icon_energy": "res://assets/ui/icon_energy.png",
	"icon_shield": "res://assets/ui/icon_shield.png",
	"icon_hp": "res://assets/ui/icon_hp.png",
	"card_normal": "res://assets/ui/card_frame_normal.png",
	"card_hover": "res://assets/ui/card_frame_hover.png",
	"card_disabled": "res://assets/ui/card_frame_disabled.png",
	"gem": "res://assets/ui/card_cost_gem.png",
	"divider": "res://assets/ui/divider.png",
	"intent": "res://assets/ui/intent_box.png",
	"selected": "res://assets/ui/frame_selected.png",
	"poison": "res://assets/effect/poison.png",
}

## 配色（取自主界面那张樱花房子）
const C_TEXT := Color("e6edf1")
const C_DIM := Color("93a3ac")
const C_GOLD := Color("f2d16b")
const C_HP := Color("6fbf4a")
const C_SHIELD := Color("7fb2e8")
const C_DANGER := Color("d05454")
const C_PINK := Color("e8a8c8")


static func tex(key: String) -> Texture2D:
	return load(TEX[key])


static func nine_slice(key: String, margin: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = tex(key)
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.patch_margin_left = margin
	n.patch_margin_top = margin
	n.patch_margin_right = margin
	n.patch_margin_bottom = margin
	return n


static func stylebox(key: String, margin: int) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex(key)
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	sb.set_content_margin_all(0)
	return sb


static func build_theme() -> Theme:
	var t := Theme.new()
	var f: FontFile = load(FONT_PATH)
	if f != null:
		t.default_font = f
	t.default_font_size = 12

	t.set_stylebox("panel", "PanelContainer", stylebox("panel", 8))
	t.set_stylebox("panel", "Panel", stylebox("panel", 8))

	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var key := "btn_normal"
		match state:
			"hover": key = "btn_hover"
			"pressed": key = "btn_pressed"
			"disabled": key = "btn_disabled"
		t.set_stylebox(state, "Button", stylebox(key, 8))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())

	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", C_GOLD)
	t.set_color("font_pressed_color", "Button", C_DIM)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.5, 0.53))

	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_color", "RichTextLabel", C_TEXT)
	return t


## 状态图标表
const STATUS_ART := {
	&"poison": "res://assets/effect/poison.png",
	&"strength": "res://assets/effect/strength.png",
	&"haste": "res://assets/effect/speed.png",
	&"resistance": "res://assets/effect/resistance.png",
	&"burn": "res://assets/effect/fire.png",
}

const STATUS_NAMES := {
	&"poison": "中毒",
	&"strength": "力量",
	&"haste": "迅捷",
	&"resistance": "抗性提升",
	&"burn": "着火",
}


## 把状态列表画成一行：图标 + 等级 + 剩余次数
## 最多显示 3 个，超出的用右侧的「+」按钮点击查看
static func refresh_status_row(row: Control, statuses: Array, icon_size: int = 14, on_more: Callable = Callable()) -> void:
	for c in row.get_children():
		c.queue_free()
	if statuses == null or statuses.is_empty():
		return

	# 只统计有图的
	var shown: Array = []
	for s in statuses:
		if STATUS_ART.has(s["id"]):
			shown.append(s)
	if shown.is_empty():
		return

	var max_shown := 3
	var overflow: bool = shown.size() > max_shown
	var x := 0.0
	for i in range(min(shown.size(), max_shown)):
		var s: Dictionary = shown[i]
		var path: String = STATUS_ART[s["id"]]
		var nm: String = STATUS_NAMES.get(s["id"], String(s["id"]))
		var lv: int = int(s["level"])
		var turns: int = int(s["turns"])

		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(icon_size, icon_size)
		tr.position = Vector2(x, 0)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.tooltip_text = "%s %d 级 · 剩 %d 次" % [nm, lv, turns]
		row.add_child(tr)

		var lvl := make_label(str(lv), 12, C_GOLD)
		lvl.position = Vector2(x + icon_size - 3, 1)
		lvl.size = Vector2(8, icon_size)
		lvl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lvl)

		var tl := make_label(str(turns) if turns < 10 else "", 12, C_DIM)
		tl.position = Vector2(x + icon_size + 5, 2)
		tl.size = Vector2(10, icon_size)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tl)

		x += icon_size + 16

	# 超过 3 个：第三种右边挂一个同尺寸的「+」
	if overflow:
		var box := nine_slice("intent", 8)
		box.position = Vector2(x, 0)
		box.size = Vector2(icon_size, icon_size)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(box)

		# 用两个小方块拼「+」，比文字更稳（文字基线会偏）
		var cx: float = x + icon_size * 0.5
		var cy: float = icon_size * 0.5
		var hbar := ColorRect.new()
		hbar.color = C_GOLD
		hbar.position = Vector2(cx - 4, cy - 1)
		hbar.size = Vector2(8, 2)
		hbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(hbar)
		var vbar := ColorRect.new()
		vbar.color = C_GOLD
		vbar.position = Vector2(cx - 1, cy - 4)
		vbar.size = Vector2(2, 8)
		vbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(vbar)

		var plus := Button.new()
		plus.flat = true
		plus.text = ""
		plus.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		plus.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		plus.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		plus.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		plus.position = Vector2(x, 0)
		plus.size = Vector2(icon_size, icon_size)
		plus.tooltip_text = "查看全部 %d 个状态" % shown.size()
		if on_more.is_valid():
			plus.pressed.connect(on_more)
		row.add_child(plus)


## 一个带底框的进度条控件（血 / 护盾 / 行动条通用）
static func make_bar(width: int, height: int, fill_key: String) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(width, height)
	root.size = Vector2(width, height)

	var clip := Control.new()
	clip.name = "Clip"
	clip.clip_contents = true
	clip.position = Vector2(2, 2)
	clip.size = Vector2(width - 4, height - 4)
	root.add_child(clip)

	var fill := NinePatchRect.new()
	fill.name = "Fill"
	fill.texture = tex(fill_key)
	fill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fill.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	fill.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	fill.patch_margin_left = 1
	fill.patch_margin_top = 1
	fill.patch_margin_right = 1
	fill.patch_margin_bottom = 1
	fill.size = Vector2(width - 4, height - 4)
	clip.add_child(fill)

	var frame := nine_slice("bar_frame", 5)
	frame.size = Vector2(width, height)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	return root


static func set_bar_ratio(bar: Control, ratio: float) -> void:
	var clip: Control = bar.get_node_or_null("Clip")
	if clip == null:
		return
	var full: float = bar.size.x - 4.0
	clip.size = Vector2(max(0.0, full * clamp(ratio, 0.0, 1.0)), clip.size.y)


## 带描边的数字/文字标签
static func make_label(text: String, size: int = 12, color: Color = C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l
