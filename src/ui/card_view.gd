extends Button
## 一张手牌。点击时发 card_pressed(self)。

const UIKit = preload("res://src/ui/ui_kit.gd")

const CARD_W := 60
const CARD_H := 88

## 卡面插图：暂时用已有的物品/武器图标顶上（P2 有真插画后替换这里即可）
const CARD_ART := {
	&"attack": "res://assets/weapons/wooden_sword.png",
	&"jump_slash": "res://assets/weapons/iron_sword.png",
	&"block": "res://assets/ui/icon_shield_32.png",
	&"pickaxe": "res://assets/items/iron_pickaxe.png",
	&"bread": "res://assets/items/bread.png",
	&"bread_free": "res://assets/items/bread.png",
	&"milk": "res://assets/items/milk.png",
	&"steak": "res://assets/items/beef.png",
	&"golden_carrot": "res://assets/items/golden_carrot.png",
	&"golden_pickaxe": "res://assets/items/golden_pickaxe.png",
	&"diamond_pickaxe": "res://assets/items/diamond_pickaxe.png",
	&"pufferfish": "res://assets/items/pufferfish.png",
	&"rotten_flesh": "res://assets/items/rotten_flesh.png",
	&"carrot": "res://assets/items/carrot.png",
	&"tnt": "res://assets/items/tnt.png",
	&"bucket": "res://assets/items/water_bucket.png",
	&"golden_apple": "res://assets/items/golden_apple.png",
	&"enchanted_apple": "res://assets/items/enchanted_apple.png",
	&"torch": "res://assets/items/torch.png",
}

var card = null
var affordable := true

var _icon: TextureRect
var _name_label: Label
var _cost_label: Label
var _kind_label: Label


func setup(c, can_afford: bool) -> void:
	card = c
	affordable = can_afford
	if _icon == null:
		_build()
	refresh()


func _build() -> void:
	custom_minimum_size = Vector2(CARD_W, CARD_H)
	size = Vector2(CARD_W, CARD_H)
	flat = false
	text = ""
	focus_mode = Control.FOCUS_NONE

	add_theme_stylebox_override("normal", UIKit.stylebox("card_normal", 5))
	add_theme_stylebox_override("hover", UIKit.stylebox("card_hover", 5))
	add_theme_stylebox_override("pressed", UIKit.stylebox("card_hover", 5))
	add_theme_stylebox_override("disabled", UIKit.stylebox("card_disabled", 5))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	_icon = TextureRect.new()
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size = Vector2(34, 34)
	_icon.position = Vector2((CARD_W - 34) / 2.0, 10)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

	_name_label = UIKit.make_label("", 12)
	_name_label.size = Vector2(CARD_W - 6, 16)
	_name_label.position = Vector2(3, CARD_H - 40)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_label)

	_kind_label = UIKit.make_label("", 12, UIKit.C_DIM)
	_kind_label.size = Vector2(CARD_W - 6, 12)
	_kind_label.position = Vector2(3, CARD_H - 24)
	_kind_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kind_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kind_label)

	# 左上角费用宝石
	var gem := TextureRect.new()
	gem.texture = UIKit.tex("gem")
	gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem.size = Vector2(16, 16)
	gem.position = Vector2(1, 1)
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gem)

	_cost_label = UIKit.make_label("0", 12, Color("2a2010"))
	_cost_label.size = Vector2(16, 16)
	_cost_label.position = Vector2(1, 1)
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cost_label)


func refresh() -> void:
	if card == null:
		return
	_cost_label.text = str(card.cost)
	_name_label.text = card.display_name

	var kind_text := "普通"
	match card.kind:
		1: kind_text = "限定"
		2: kind_text = "消耗"
	_kind_label.text = kind_text

	var icon_path: String = CARD_ART.get(card.id, "")
	_icon.texture = load(icon_path) if icon_path != "" else null

	disabled = not affordable
	modulate = Color(1, 1, 1, 1) if affordable else Color(0.62, 0.62, 0.66, 1)
