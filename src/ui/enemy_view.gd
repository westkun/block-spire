extends Button

## 「+」被点击，请求查看本单位全部状态
signal status_more(unit)
## 一个敌人的显示：立绘 + 名字 + 血条 + 护盾 + 意图 + 行动进度。

const UIKit = preload("res://src/ui/ui_kit.gd")

const ENEMY_ART := {
	&"zombie": "res://assets/enemies/zombie.png",
	&"skeleton": "res://assets/enemies/skeleton.png",
	&"creeper": "res://assets/enemies/creeper.png",
	&"spawner": "res://assets/enemies/spawner.png",
	&"spider": "res://assets/enemies/spider.png",
	&"cave_spider": "res://assets/enemies/cave_spider.png",
	&"super_spider": "res://assets/enemies/super_spider.png",
	&"llama": "res://assets/enemies/llama.png",
	&"zombie_sword": "res://assets/enemies/zombie_iron_sword.png",
	&"baby_zombie": "res://assets/enemies/baby_zombie.png",
}

const SLOT_W := 88
const SLOT_H := 152
const ART_H := 92

var unit = null

var _art: TextureRect
var _name_label: Label
var _hp_bar: Control
var _hp_text: Label
var _shield_icon: TextureRect
var _shield_text: Label
var _intent_label: Label
var _dmg_flash: NinePatchRect
var _action_bar: Control
var _status_row: Control
var _frame: NinePatchRect
var _act_frame: NinePatchRect
var _built := false


func setup(u) -> void:
	unit = u
	if not _built:
		_build()
	refresh(0.0)


func _build() -> void:
	_built = true
	size = Vector2(SLOT_W, SLOT_H)
	custom_minimum_size = Vector2(SLOT_W, SLOT_H)
	flat = true
	text = ""
	focus_mode = Control.FOCUS_NONE
	pivot_offset = Vector2(SLOT_W, SLOT_H) * 0.5
	add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	# 受击：边框闪红
	_dmg_flash = UIKit.nine_slice("selected", 8)
	_dmg_flash.size = Vector2(SLOT_W, SLOT_H)
	_dmg_flash.self_modulate = Color(1, 0.2, 0.2, 0.0)
	_dmg_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dmg_flash)

	# 选中目标时的高亮框
	_frame = UIKit.nine_slice("intent", 8)
	_frame.size = Vector2(SLOT_W, SLOT_H)
	_frame.modulate = Color(1, 0.85, 0.4, 0.0)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)

	# 行动中的白色高亮框
	_act_frame = UIKit.nine_slice("intent", 8)
	_act_frame.size = Vector2(SLOT_W, SLOT_H)
	_act_frame.modulate = Color(1, 1, 1, 0)
	_act_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_act_frame)

	_art = TextureRect.new()
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.size = Vector2(SLOT_W, ART_H)
	_art.position = Vector2(0, 12)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)

	_intent_label = UIKit.make_label("", 12, UIKit.C_DANGER)
	_intent_label.size = Vector2(SLOT_W, 14)
	_intent_label.position = Vector2(0, 0)
	_intent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intent_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_intent_label)

	_name_label = UIKit.make_label("", 12, UIKit.C_DIM)
	_name_label.size = Vector2(SLOT_W, 14)
	_name_label.position = Vector2(0, 104)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_label)

	_hp_bar = UIKit.make_bar(SLOT_W - 6, 10, "bar_hp")
	_hp_bar.position = Vector2(3, 118)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_bar)

	_hp_text = UIKit.make_label("", 12)
	_hp_text.size = Vector2(SLOT_W - 6, 10)
	_hp_text.position = Vector2(3, 117)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_text)

	_shield_icon = TextureRect.new()
	_shield_icon.texture = UIKit.tex("icon_shield")
	_shield_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shield_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shield_icon.size = Vector2(14, 14)
	_shield_icon.position = Vector2(4, 130)
	_shield_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shield_icon)

	_shield_text = UIKit.make_label("", 12, UIKit.C_SHIELD)
	_shield_text.size = Vector2(20, 14)
	_shield_text.position = Vector2(19, 131)
	_shield_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shield_text)

	_action_bar = UIKit.make_bar(SLOT_W - 6, 6, "bar_action")
	_status_row = Control.new()
	_status_row.position = Vector2(2, 130)
	_status_row.size = Vector2(SLOT_W - 12, 14)
	_status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_row)

	# 受击红框必须盖在所有子节点之上
	move_child(_dmg_flash, get_child_count() - 1)

	_action_bar.position = Vector2(3, 146)
	_action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_action_bar)


func refresh(now: float) -> void:
	if unit == null:
		return
	visible = true

	var art_path: String = ENEMY_ART.get(unit.enemy_data.id, "") if unit.enemy_data != null else ""
	_art.texture = load(art_path) if art_path != "" else null

	_name_label.text = unit.display_name
	_hp_text.text = "%.2f/%.2f" % [unit.hp, unit.max_hp]
	UIKit.set_bar_ratio(_hp_bar, unit.hp / max(unit.max_hp, 1.0))
	_art.modulate = Color(1, 1, 1, 1) if unit.is_alive() else Color(0.4, 0.4, 0.45, 0.5)
	_intent_label.visible = unit.is_alive()

	var has_shield: bool = unit.shield > 0.0
	_shield_icon.visible = has_shield
	_shield_text.visible = has_shield
	if has_shield:
		_shield_text.text = str(ceili(unit.shield))

	_intent_label.text = _intent_text()

	if unit.is_alive():
		var av: float = unit.action_value()
		var remain: float = max(0.0, unit.next_action_time - now)
		UIKit.set_bar_ratio(_action_bar, 1.0 - clamp(remain / max(av, 0.01), 0.0, 1.0))
	else:
		UIKit.set_bar_ratio(_action_bar, 0.0)

	# 有护盾时把状态行让开，没护盾就占满整个槽位宽度
	_status_row.position.x = 2.0 if unit.shield <= 0.0 else 42.0
	UIKit.refresh_status_row(_status_row, unit.statuses, 11, func(): status_more.emit(unit))

	disabled = not unit.is_alive()


## 头顶只显示这一下的伤害数字，技能名放到右下角描述区
func _intent_text() -> String:
	if unit.enemy_data == null:
		return ""
	# 首领会放技能，只有本身有攻击力的才显示数值（超级蜘蛛 2，刷怪笼 0 就不显示）
	if unit.is_boss and unit.attack_value() <= 0.0:
		return ""
	return "-%.2f" % unit.attack_value()


## 受击闪一下红
func flash_damage() -> void:
	if _dmg_flash == null:
		return
	_dmg_flash.self_modulate = Color(1, 0.2, 0.2, 1.0)
	var tw := create_tween()
	tw.tween_property(_dmg_flash, "self_modulate:a", 0.0, 0.32)


## 这个敌人正在行动：白色边框
func set_acting(on: bool) -> void:
	if _act_frame == null:
		return
	_act_frame.modulate = Color(1, 1, 1, 0.95) if on else Color(1, 1, 1, 0)


func set_highlight(on: bool) -> void:
	if _frame == null:
		return
	_frame.modulate = Color(1, 0.85, 0.4, 0.9) if on else Color(1, 0.85, 0.4, 0.0)
