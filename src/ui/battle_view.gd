extends Control
## 战斗界面。整个 UI 在代码里搭，方便快速迭代布局。

const UIKit = preload("res://src/ui/ui_kit.gd")
const BattleCore = preload("res://src/core/battle_core.gd")
const CardData = preload("res://src/data/card_data.gd")
const Content = preload("res://src/data/content.gd")
const CardView = preload("res://src/ui/card_view.gd")
const EnemyView = preload("res://src/ui/enemy_view.gd")
const Enchants = preload("res://src/data/enchants.gd")
const Loot = preload("res://src/core/loot.gd")

## 每个敌人行动后停留多久（秒）——没动画，靠这个停顿让玩家看清
var enemy_pause := 2.0

const WEAPON_ART := {
	&"wood_sword": "res://assets/weapons/wooden_sword.png",
	&"iron_sword": "res://assets/weapons/iron_sword.png",
	&"diamond_sword": "res://assets/weapons/diamond_sword.png",
	&"wood_axe": "res://assets/weapons/wooden_axe.png",
	&"iron_axe": "res://assets/weapons/iron_axe.png",
	&"diamond_axe": "res://assets/weapons/diamond_axe.png",
}

const ENEMY_Y := 22.0
const ENEMY_AREA_X := 12.0
const ENEMY_AREA_W := 528.0
## 站位间距：5 × 88 + 4 × 22 = 528
const SLOT_GAP := 22.0
## 手牌区宽度（右侧留给描述区）
const HAND_AREA_W := 444.0

# 由 RunState 传入
var weapon_id: StringName = &"wood_sword"

var battle = null
var pending_card = null

var _enemy_layer: Control
var _hand_layer: Control
var _turn_bar: Control
var _player_panel: Control
var _end_button: Button
var _menu_button: Button
var _energy_icon: TextureRect
var _energy_label: Label
var _float_layer: Control
var _hint: Label
var _player_hp_bar: Control
var _player_hp_text: Label
var _player_shield_label: Label
var _player_shield_icon: TextureRect
var _weapon_label: Label
var _player_weapon_icon: TextureRect
var _player_status_row: Control
var _status_popup: Control
var _player_flash: NinePatchRect
var _hand_page: int = 0
var _page_btn: Button
var _desc_panel: Control
var _desc_title: Label
var _desc_body: Label
var _result_layer: Control
var _result_label: Label
var _loot_label: Label
var _result_button: Button
var _retry_button: Button

# 开局状态（重新战斗时要重放）：玩家护盾 / 敌人增益 / 玩家临时状态
var _start_shield: float = -1.0
var _start_enemy_buffs: Array = []
var _start_player_status: Dictionary = {}
var _start_player_delay: float = -1.0

var _enemy_views := {}
var _card_views: Array = []


func _ready() -> void:
	weapon_id = RunState.weapon_id
	if OS.get_cmdline_user_args().has("--auto"):
		enemy_pause = 0.05
	_build()
	start_battle()
	# 开发用：反复放箭，方便截到飞行中的一帧
	if OS.get_cmdline_user_args().has("--fxdemo"):
		await get_tree().create_timer(0.35).timeout
		while true:
			for uid in _enemy_views.keys():
				var vv = _enemy_views[uid]
				_play_explosion(vv.global_position + vv.size * 0.5)
				break
			_spawn_float("+3.00", _player_center() + Vector2(0, -18), Color("5ce07a"))
			_player_flash.self_modulate = Color(1, 0.2, 0.2, 1.0)
			await get_tree().create_timer(0.62).timeout
	if OS.get_cmdline_user_args().has("--arrowdemo"):
		while true:
			await get_tree().create_timer(0.12).timeout
			for uid in _enemy_views.keys():
				var vv = _enemy_views[uid]
				if vv.unit != null and vv.unit.enemy_data != null and vv.unit.enemy_data.anim == &"projectile":
					_play_projectile(vv.global_position + vv.size * 0.5, vv.unit.enemy_data.projectile_art, vv.unit.enemy_data.projectile_size)
					break
	# 开发用：打一张 TNT，看 3 号位的爆炸
	if OS.get_cmdline_user_args().has("--tntdemo"):
		await get_tree().create_timer(0.35).timeout
		while true:
			var tc = Content.card(&"tnt")
			battle.energy = 9
			battle.hand.append(tc)
			_sync_hand()
			battle.play_card(tc, null)
			_after_action()
			await get_tree().create_timer(0.7).timeout
	if OS.get_cmdline_user_args().has("--loseshot"):
		await get_tree().create_timer(0.8).timeout
		battle.player.hp = 0.0
		battle.player.alive = false
		battle.phase = battle.Phase.FINISHED
		_after_action()
		_show_result(false)
	if OS.get_cmdline_user_args().has("--handmany"):
		await get_tree().process_frame
		for i in range(3):
			battle.hand.append(Content.card(&"block"))
		_sync_hand()
	# 开发用：--buffs 直接给双方挂一堆状态，方便看图标
	if OS.get_cmdline_user_args().has("--buffs"):
		battle.apply_status(battle.player, &"strength", 9, 2)
		battle.apply_status(battle.player, &"haste", 9, 3)
		battle.apply_status(battle.player, &"resistance", 9, 2)
		battle.apply_status(battle.player, &"poison", 2, 2)
		var foes: Array = battle.alive_enemies()
		if not foes.is_empty():
			battle.apply_status(foes[0], &"strength", 9, 1)
		_after_action()
	if OS.get_cmdline_user_args().has("--buffpopup"):
		await get_tree().create_timer(1.2).timeout
		_show_status_detail(battle.player)
	if OS.get_cmdline_user_args().has("--rottencard"):
		await get_tree().create_timer(0.25).timeout
		var rc = Content.card(&"rotten_flesh")
		battle.hand.append(rc)
		battle.energy = 3
		_sync_hand()
		var before_b: float = battle.player.max_hp
		var before_r: float = RunState.max_hp
		_resolve(rc, null)
		print("ROTTENCARD battle_max %.1f->%.1f run_max %.1f->%.1f" % [
			before_b, battle.player.max_hp, before_r, RunState.max_hp])
	# 开发用：带 --auto 时自动出牌，用来验证「点击 → 结算 → 重绘」整条链路
	if OS.get_cmdline_user_args().has("--auto"):
		_auto_play()
	elif OS.get_cmdline_user_args().has("--enemyshot"):
		_demo_enemy_phase()


## 开发用：直接结束行动，用来截「怪物行动中」的画面
func _demo_enemy_phase() -> void:
	await get_tree().create_timer(1.0).timeout
	await _end_turn_async()


func _auto_play() -> void:
	var guard := 0
	while guard < 200 and not battle.is_finished():
		guard += 1
		await get_tree().process_frame
		if not battle.is_player_turn():
			continue
		if pending_card != null:
			var targets: Array = battle.alive_enemies()
			if not targets.is_empty():
				_on_enemy_pressed(targets[0].uid)
			continue
		var played := false
		for v in _card_views:
			if _card_playable(v.card):
				_on_card_pressed(v)
				played = true
				break
		if not played:
			await _end_turn_async()
		await get_tree().create_timer(0.05).timeout
	print("AUTO_DONE finished=%s" % battle.is_finished())
	await get_tree().process_frame
	if battle.is_finished() and battle.is_player_win():
		_on_result_button()
		await get_tree().process_frame
		await get_tree().process_frame
		var cs = get_tree().current_scene
		print("AUTO_NEXT scene=%s node=%d iron=%d diamond=%d" % [
			(cs.name if cs != null else "?"), RunState.node_index, RunState.iron, RunState.diamond
		])
	get_tree().quit()


# ---------------------------------------------------------------- 搭界面

func _build() -> void:
	theme = UIKit.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/cave.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.58)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_enemy_layer = _full_rect_control()

	_turn_bar = _anchored_control(1.0, 1.0, 0.0, 0.0, -84, -6, 4, 186)

	_player_panel = _anchored_control(0.0, 0.0, 1.0, 1.0, 6, 160, -184, -104)
	_build_player_panel()

	_energy_icon = TextureRect.new()
	_energy_icon.texture = UIKit.tex("icon_energy")
	_energy_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_energy_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_energy_icon)
	_energy_icon.anchor_left = 1.0
	_energy_icon.anchor_right = 1.0
	_energy_icon.anchor_top = 1.0
	_energy_icon.anchor_bottom = 1.0
	_energy_icon.offset_left = -100
	_energy_icon.offset_right = -78
	_energy_icon.offset_top = -182
	_energy_icon.offset_bottom = -158

	_energy_label = UIKit.make_label("3/3", 12, UIKit.C_GOLD)
	add_child(_energy_label)
	_energy_label.anchor_left = 1.0
	_energy_label.anchor_right = 1.0
	_energy_label.anchor_top = 1.0
	_energy_label.anchor_bottom = 1.0
	_energy_label.offset_left = -76
	_energy_label.offset_right = -6
	_energy_label.offset_top = -182
	_energy_label.offset_bottom = -158
	_energy_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# 左上角：返回主界面
	_menu_button = Button.new()
	_menu_button.text = "返回主界面"
	_menu_button.tooltip_text = "回到主界面（进度会保留，可以「继续游戏」）"
	add_child(_menu_button)
	_menu_button.position = Vector2(4, 2)
	_menu_button.size = Vector2(82, 18)
	_menu_button.add_theme_font_size_override("font_size", 12)
	_menu_button.pressed.connect(_on_back_to_menu)

	_end_button = Button.new()
	_end_button.text = "结束行动"
	add_child(_end_button)
	_end_button.anchor_left = 1.0
	_end_button.anchor_right = 1.0
	_end_button.anchor_top = 1.0
	_end_button.anchor_bottom = 1.0
	_end_button.offset_left = -100
	_end_button.offset_right = -6
	_end_button.offset_top = -152
	_end_button.offset_bottom = -120
	_end_button.pressed.connect(_on_end_turn)

	# 手牌区底衬：让卡牌从背景里"浮"出来（右侧留给描述区）
	var hand_bg := ColorRect.new()
	hand_bg.color = Color(0.02, 0.03, 0.05, 0.45)
	hand_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_bg)
	hand_bg.anchor_left = 0.0
	hand_bg.anchor_right = 0.0
	hand_bg.anchor_top = 1.0
	hand_bg.anchor_bottom = 1.0
	hand_bg.offset_left = 0
	hand_bg.offset_right = HAND_AREA_W
	hand_bg.offset_top = -104
	hand_bg.offset_bottom = 0

	_hand_layer = _anchored_control(0.0, 0.0, 1.0, 1.0, 0, HAND_AREA_W, -100, -4)

	_hint = UIKit.make_label("", 12, UIKit.C_GOLD)
	add_child(_hint)
	_hint.anchor_left = 0.0
	_hint.anchor_right = 0.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 0
	_hint.offset_right = HAND_AREA_W
	_hint.offset_top = -118
	_hint.offset_bottom = -102
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_float_layer = _full_rect_control()

	_build_desc_panel()
	_build_result_layer()


func _build_desc_panel() -> void:
	_desc_panel = _anchored_control(1.0, 1.0, 1.0, 1.0, -188, -6, -114, -8)

	var bg := UIKit.nine_slice("panel", 8)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_panel.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_desc_title = UIKit.make_label("", 12, UIKit.C_GOLD)
	_desc_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_panel.add_child(_desc_title)
	_desc_title.position = Vector2(8, 6)
	_desc_title.size = Vector2(168, 16)

	_desc_body = UIKit.make_label("", 12, UIKit.C_TEXT)
	_desc_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_panel.add_child(_desc_body)
	_desc_body.position = Vector2(8, 24)
	_desc_body.size = Vector2(166, 78)

	_set_desc("", "")


func _full_rect_control() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _anchored_control(al, ar, at, ab, ol, or_, ot, ob) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.anchor_left = al
	c.anchor_right = ar
	c.anchor_top = at
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_right = or_
	c.offset_top = ot
	c.offset_bottom = ob
	return c


func _build_player_panel() -> void:
	var frame := UIKit.nine_slice("panel", 8)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_panel.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var art := TextureRect.new()
	art.texture = load("res://assets/player/steve.png")
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_panel.add_child(art)
	art.position = Vector2(2, 2)
	art.size = Vector2(48, 44)

	_weapon_label = UIKit.make_label("", 12, UIKit.C_GOLD)
	_weapon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_panel.add_child(_weapon_label)
	_weapon_label.position = Vector2(52, 4)
	_weapon_label.size = Vector2(56, 14)

	_player_weapon_icon = TextureRect.new()
	_player_weapon_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_player_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_player_weapon_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_panel.add_child(_player_weapon_icon)
	_player_weapon_icon.position = Vector2(110, 2)
	_player_weapon_icon.size = Vector2(34, 34)

	_player_hp_bar = UIKit.make_bar(146, 12, "bar_hp")
	_player_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_panel.add_child(_player_hp_bar)
	_player_hp_bar.position = Vector2(4, 46)

	_player_hp_text = UIKit.make_label("", 12)
	_player_hp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_player_panel.add_child(_player_hp_text)
	_player_hp_text.position = Vector2(4, 44)
	_player_hp_text.size = Vector2(146, 14)

	_player_shield_icon = TextureRect.new()
	_player_shield_icon.texture = UIKit.tex("icon_shield")
	_player_shield_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_player_shield_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player_shield_icon.size = Vector2(16, 16)
	_player_shield_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_panel.add_child(_player_shield_icon)
	_player_shield_icon.position = Vector2(54, 26)

	_player_shield_label = UIKit.make_label("", 12, UIKit.C_SHIELD)
	_player_shield_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_panel.add_child(_player_shield_label)
	_player_shield_label.position = Vector2(70, 27)
	_player_shield_label.size = Vector2(60, 14)

	_player_flash = UIKit.nine_slice("selected", 8)
	_player_flash.self_modulate = Color(1, 0.2, 0.2, 0.0)
	_player_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_panel.add_child(_player_flash)
	_player_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 点武器看属性
	var wbtn := Button.new()
	wbtn.flat = true
	wbtn.tooltip_text = "点击查看武器属性"
	wbtn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	wbtn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	wbtn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	wbtn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_player_panel.add_child(wbtn)
	wbtn.position = Vector2(48, 0)
	wbtn.size = Vector2(106, 44)
	wbtn.pressed.connect(_show_weapon_detail)

	_player_status_row = Control.new()
	_player_status_row.position = Vector2(8, 60)
	_player_status_row.size = Vector2(140, 14)
	_player_status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_panel.add_child(_player_status_row)


func _build_result_layer() -> void:
	_result_layer = _anchored_control(0.5, 0.5, 0.5, 0.5, -120, 120, -70, 70)
	_result_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_layer.visible = false

	var panel := UIKit.nine_slice("panel", 8)
	_result_layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_result_label = UIKit.make_label("", 12, UIKit.C_GOLD)
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_layer.add_child(_result_label)
	_result_label.position = Vector2(0, 12)
	_result_label.size = Vector2(240, 20)

	_loot_label = UIKit.make_label("", 12, UIKit.C_TEXT)
	_loot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_layer.add_child(_loot_label)
	_loot_label.position = Vector2(10, 36)
	_loot_label.size = Vector2(220, 34)

	_result_button = Button.new()
	_result_button.text = "再来一局"
	_result_layer.add_child(_result_button)
	_result_button.position = Vector2(126, 96)
	_result_button.size = Vector2(96, 28)
	_result_button.pressed.connect(_on_result_button)

	# 战败时额外给一个「重新战斗」，原地重开这一场
	_retry_button = Button.new()
	_retry_button.text = "重新战斗"
	_retry_button.tooltip_text = "用同一批怪物重打这一场"
	_result_layer.add_child(_retry_button)
	_retry_button.position = Vector2(18, 96)
	_retry_button.size = Vector2(96, 28)
	_retry_button.visible = false
	_retry_button.pressed.connect(_on_retry)


# ---------------------------------------------------------------- 开战

func start_battle() -> void:
	# 已记录的怪物（事件战斗 / 从存档继续 / 重试）直接用；
	# 如果没有任何记录（例如事件战斗漏填敌人），兜底用当前节点的怪物，避免空战斗直接胜利
	if RunState.last_enemies.is_empty():
		RunState.last_enemies = RunState.enemies_for_node()
	# 只带入选牌界面选中的消耗牌（最多 7 张）；要在建立快照前确定，保证失败重试后仍是同一批
	if RunState.selected_idx.is_empty() and not RunState.extra_cards.is_empty():
		RunState.reset_selection()
	# 第一次进入本场战斗时建立奇物快照；重试/继续时复用
	var had_snapshot: bool = RunState.curio_battle_active and not RunState.curio_battle_snapshot.is_empty()
	RunState.prepare_battle_curios()
	var snap: Dictionary = RunState.curio_battle_snapshot
	if snap.has("selected_idx"):
		var sel: Array = []
		for i in snap["selected_idx"]:
			sel.append(int(i))
		RunState.selected_idx = sel
	if not had_snapshot:
		# 只保存首次开战时的状态；重试/继续不要用已经清零/消耗后的临场状态覆盖初始快照
		RunState.save_run()
	var extra: Array = []
	for id in RunState.battle_consumables():
		var c = Content.card(id)
		if c != null:
			extra.append(c)
	# 麻将的临时附魔金苹果：不占选牌位，每次尝试都重新加入初始牌堆
	for temp_id in snap.get("temp_cards", []):
		var tc = Content.card(StringName(temp_id))
		if tc != null:
			extra.append(tc)

	# 首次进入时记下开局状态；重新战斗沿用它（不能被清掉）
	if _start_shield < 0.0:
		_start_shield = RunState.pre_battle_shield
	if _start_enemy_buffs.is_empty():
		for buf in [RunState.event_battle_buff, RunState.event_battle_buff2]:
			if not buf.is_empty():
				_start_enemy_buffs.append(buf)
	if _start_player_status.is_empty():
		_start_player_status = RunState.next_battle_status
	if _start_player_delay < 0.0:
		_start_player_delay = RunState.event_battle_delay

	var battle_enemies: Array = RunState.last_enemies.duplicate()
	var lead_index: int = int(snap.get("lead_index", -1))
	var unscaled: Array = []
	if bool(snap.get("lead", false)) and lead_index >= 0 and lead_index < battle_enemies.size():
		battle_enemies[lead_index] = &"llama"
		unscaled.append(lead_index)
	var battle_max_hp: float = RunState.max_hp + float(int(snap.get("mahjong_gain", 0)))
	battle = BattleCore.new()
	battle.setup(
		RunState.weapon_id,
		battle_enemies,
		battle_max_hp,
		extra,
		0,
		_start_shield,
		RunState.enchants,
		RunState.level(),
		float(RunState.armor_value()),
		RunState.enemy_mult(),
		float(snap.get("speed_mult", 1.0)),
		float(snap.get("damage_bonus", 0.0)),
		unscaled
	)
	# 小猫唱片：本场是否可用（重试时重置为可用，胜利才损毁）
	battle.curio_cat_available = bool(snap.get("cat", false))
	# 重生锚：首领关无效
	battle.curio_respawn_anchor_available = bool(snap.get("respawn_anchor", false)) and not RunState.is_boss_node()
	if bool(snap.get("copper_bulb", false)):
		# 战斗开始时给的 3 回合护盾：按“3 次行动”计，从开局起覆盖前 3 次玩家行动
		battle.player.add_shield(8.0, battle.player.action_value() * 4.0, "curio_copper_bulb")
	for st in snap.get("stew", []):
		battle.apply_status(battle.player, StringName(st["id"]), int(st.get("turns", 2)), int(st.get("level", 1)), false, true)
	if bool(snap.get("flint", false)):
		for fe in battle.enemies:
			battle.apply_status(fe, &"burn", 2, 1)
	RunState.pre_battle_shield = 0.0
	var foe_names: Array = []
	for fe in battle.enemies:
		foe_names.append(String(fe.enemy_data.id) if fe.enemy_data != null else "?")
	print("BATTLE_SETUP enemies=%s delay=%.2f maxhp=%.0f playerhp=%.0f" % [str(foe_names), RunState.event_battle_delay, RunState.max_hp, battle.player.max_hp])

	# 事件战斗：玩家开场被蛛网拖慢（重试/继续时沿用同一个延迟）
	if _start_player_delay > 0.0:
		battle.player.next_action_time += _start_player_delay * battle.player.action_value()
	RunState.event_battle_delay = 0.0

	# 事件战斗的全场增益（赏金猎人：三只僵尸带力量 1 + 迅捷 1）；重新战斗也重放
	for buf in _start_enemy_buffs:
		for fe in battle.enemies:
			battle.apply_status(fe, StringName(buf["id"]),
				int(buf.get("turns", 9)), int(buf.get("level", 1)))
	RunState.event_battle_buff = {}
	RunState.event_battle_buff2 = {}

	# 牧师祝福等开局的临时状态；重新战斗也重放
	if not _start_player_status.is_empty():
		var ns: Dictionary = _start_player_status
		battle.apply_status(battle.player, StringName(ns["id"]),
			int(ns.get("turns", 2)), int(ns.get("level", 1)), false, true)
		RunState.next_battle_status = {}

	battle.start()
	pending_card = null
	for uid in _enemy_views.keys():
		_enemy_views[uid].queue_free()
	_enemy_views.clear()
	_result_layer.visible = false
	_weapon_label.text = battle.player.weapon.display_name
	var wpath: String = WEAPON_ART.get(RunState.weapon_id, "")
	_player_weapon_icon.texture = load(wpath) if wpath != "" else null
	_after_action()
	_drive()


## 逐个推进单位行动：敌人每动一次停 enemy_pause 秒，轮到玩家就交还控制权
func _drive() -> void:
	while not battle.is_finished() and not battle.is_player_turn():
		var r: Dictionary = battle.step()
		_after_action()
		var t: String = r["type"]
		if t == "enemy" or t == "enemy_then_end":
			var v = _enemy_views.get(r["uid"])
			if v != null and is_instance_valid(v):
				v.set_acting(true)
				# 普通怪每次都扑；首领只在会咬人的技能上扑
				var sk: String = String(r.get("skill", ""))
				if v.unit.enemy_data != null and v.unit.enemy_data.anim == &"projectile":
					# 弹射物动画：站着发射，不扑击
					_play_projectile(v.global_position + v.size * 0.5, v.unit.enemy_data.projectile_art, v.unit.enemy_data.projectile_size)
				elif not v.unit.is_boss or sk == "超剧毒撕咬":
					_play_attack_anim(v)
			await get_tree().create_timer(enemy_pause).timeout
			if v != null and is_instance_valid(v):
				v.set_acting(false)
		else:
			await get_tree().process_frame


## 敌人攻击动作：向前扑一下再回位（先做个占位版，比放之任之好）
func _play_attack_anim(v) -> void:
	var home: Vector2 = v.position
	var tw := create_tween()
	tw.tween_property(v, "position", home + Vector2(-34, 10), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(v, "scale", Vector2(1.12, 1.12), 0.14)
	tw.tween_property(v, "position", home, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(v, "scale", Vector2.ONE, 0.3)


## 描述区：牌名 + 说明，或怪物技能名
func _set_desc(title: String, body: String) -> void:
	if _desc_title == null:
		return
	if title == "":
		_desc_title.text = "说明"
		_desc_title.add_theme_color_override("font_color", UIKit.C_DIM)
		_desc_body.text = "把鼠标移到卡牌上查看效果。"
	else:
		_desc_title.text = title
		_desc_title.add_theme_color_override("font_color", UIKit.C_GOLD)
		_desc_body.text = body


func _on_card_hover(c) -> void:
	if battle != null and battle.is_player_turn():
		_set_desc(c.display_name, c.desc)


func _on_card_unhover() -> void:
	if pending_card != null:
		_set_desc(pending_card.display_name, pending_card.desc)
	else:
		_set_desc("", "")


func _after_action() -> void:
	_flush_events()
	_sync()


# ---------------------------------------------------------------- 同步显示

func _sync() -> void:
	if battle == null:
		return
	_sync_enemies()
	_sync_hand()
	_sync_turn_bar()
	_sync_player()
	_end_button.disabled = not battle.is_player_turn()


func _sync_enemies() -> void:
	var alive: Array = battle.alive_enemies()
	var alive_uids := {}
	for e in alive:
		alive_uids[e.uid] = true

	for uid in _enemy_views.keys():
		if not alive_uids.has(uid):
			var v = _enemy_views[uid]
			_enemy_views.erase(uid)
			v.queue_free()

	for e in alive:
		if not _enemy_views.has(e.uid):
			var v = EnemyView.new()
			v.status_more.connect(_show_status_detail)
			_enemy_layer.add_child(v)
			v.setup(e)
			_enemy_views[e.uid] = v
			v.pressed.connect(_on_enemy_pressed.bind(e.uid))

	# 站位固定：5 个槽位始终占同样的位置，死掉的怪会留下空位，
	# 这样「相邻站位」才是稳定可见的规则。
	for e in alive:
		var v = _enemy_views[e.uid]
		v.position = Vector2(ENEMY_AREA_X + e.slot * (EnemyView.SLOT_W + SLOT_GAP), ENEMY_Y)
		v.refresh(battle.time_now)
		v.set_highlight(pending_card != null)


func _card_playable(c) -> bool:
	if c.cost > battle.energy:
		return false
	if c.kind == CardData.Kind.LIMITED and battle.limited_used.has(c.id):
		return false
	return true


const HAND_PER_PAGE := 6


func _sync_hand() -> void:
	for v in _card_views:
		v.queue_free()
	_card_views.clear()
	if _page_btn != null and is_instance_valid(_page_btn):
		_page_btn.queue_free()
		_page_btn = null

	var cards: Array = battle.hand
	var n := cards.size()
	if n == 0:
		_hand_page = 0
		return

	var pages: int = int(ceil(float(n) / float(HAND_PER_PAGE)))
	_hand_page = clampi(_hand_page, 0, pages - 1)
	var from: int = _hand_page * HAND_PER_PAGE
	var to: int = mini(from + HAND_PER_PAGE, n)
	var shown: int = to - from

	var gap := 8.0
	# 需要翻页时右侧留出按钮的位置
	var reserve: float = 28.0 if pages > 1 else 0.0
	var area_w: float = _hand_layer.size.x - reserve
	var total: float = float(shown) * CardView.CARD_W + float(shown - 1) * gap
	var start: float = max(0.0, (area_w - total) / 2.0)

	for i in range(shown):
		var c = cards[from + i]
		var v = CardView.new()
		_hand_layer.add_child(v)
		v.setup(c, _card_playable(c))
		v.position = Vector2(start + float(i) * (CardView.CARD_W + gap), 4)
		v.pressed.connect(_on_card_pressed.bind(v))
		v.mouse_entered.connect(_on_card_hover.bind(c))
		v.mouse_exited.connect(_on_card_unhover)
		_card_views.append(v)

	# 超过一页：右侧翻页按钮
	if pages > 1:
		_page_btn = Button.new()
		_page_btn.text = ">"
		_page_btn.tooltip_text = "第 %d / %d 页" % [_hand_page + 1, pages]
		_hand_layer.add_child(_page_btn)
		_page_btn.position = Vector2(_hand_layer.size.x - 24, 30)
		_page_btn.size = Vector2(24, 34)
		_page_btn.add_theme_font_size_override("font_size", 16)
		_page_btn.pressed.connect(_on_page_next.bind(pages))


func _on_page_next(pages: int) -> void:
	_hand_page = (_hand_page + 1) % pages
	_sync_hand()


func _sync_turn_bar() -> void:
	for c in _turn_bar.get_children():
		c.queue_free()

	var head := UIKit.make_label("距行动", 12, UIKit.C_DIM)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_bar.add_child(head)
	head.position = Vector2(0, 0)
	head.size = Vector2(78, 14)

	var order: Array = battle.project_turn_order(6)
	var i := 0
	for item in order:
		var row := Control.new()
		row.size = Vector2(78, 24)
		row.position = Vector2(0, 16 + i * 27)
		_turn_bar.add_child(row)

		var bgp := UIKit.nine_slice("panel", 8)
		bgp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bgp)
		bgp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var is_player: bool = item["is_player"]
		var color: Color = UIKit.C_GOLD if is_player else UIKit.C_TEXT
		if i == 0:
			color = UIKit.C_PINK

		var lbl := UIKit.make_label(item["name"], 12, color)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)
		lbl.position = Vector2(4, 5)
		lbl.size = Vector2(50, 14)

		# 显示「还差多少行动值才能行动」，而不是绝对时间
		var remain: int = max(0, int(round(item["time"] - battle.time_now)))
		var av := UIKit.make_label(str(remain), 12, UIKit.C_DIM)
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(av)
		av.position = Vector2(50, 5)
		av.size = Vector2(24, 14)
		i += 1


func _sync_player() -> void:
	UIKit.set_bar_ratio(_player_hp_bar, battle.player.hp / max(battle.player.max_hp, 1.0))
	_player_hp_text.text = "%.2f/%.2f" % [battle.player.hp, battle.player.max_hp]
	var has_shield: bool = battle.player.shield > 0.0
	_player_shield_icon.visible = has_shield
	_player_shield_label.visible = has_shield
	if has_shield:
		_player_shield_label.text = "%.2f" % battle.player.shield
	_energy_label.text = "%d/%d" % [battle.energy, BattleCore.ENERGY_PER_ACTION]
	UIKit.refresh_status_row(_player_status_row, battle.player.statuses, 14, func(): _show_status_detail(battle.player))


# ---------------------------------------------------------------- 交互

func _on_card_pressed(v) -> void:
	if battle == null or not battle.is_player_turn():
		return
	var c = v.card
	if not _card_playable(c):
		return

	var needs_target: bool = c.effect == CardData.Effect.ATTACK or c.effect == CardData.Effect.DELAY or c.effect == CardData.Effect.TORCH
	if needs_target:
		var alive: Array = battle.alive_enemies()
		if alive.size() == 1:
			_resolve(c, alive[0])
		elif alive.size() == 0:
			return
		else:
			pending_card = c
			_hint.text = "选择目标"
			_sync_enemies()
	else:
		_resolve(c, null)


func _on_enemy_pressed(uid: int) -> void:
	if pending_card == null:
		return
	var e = battle.find_enemy(uid)
	if e == null:
		return
	_resolve(pending_card, e)


func _resolve(c, target) -> void:
	if not battle.play_card(c, target):
		return
	pending_card = null
	_hint.text = ""
	_after_action()


## 状态详情：列出该单位身上所有 buff
func _show_status_detail(unit) -> void:
	if unit == null:
		return
	if _status_popup != null and is_instance_valid(_status_popup):
		_status_popup.queue_free()

	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	_status_popup = layer

	var dimc := ColorRect.new()
	dimc.color = Color(0, 0, 0, 0.55)
	layer.add_child(dimc)
	dimc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var close_btn := Button.new()
	close_btn.flat = true
	close_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	layer.add_child(close_btn)
	close_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	close_btn.pressed.connect(layer.queue_free)

	var n: int = 0
	for s in unit.statuses:
		if UIKit.STATUS_ART.has(s["id"]):
			n += 1
	var h: float = 56.0 + float(n) * 26.0
	var w := 240.0
	var bg := UIKit.nine_slice("panel", 8)
	layer.add_child(bg)
	bg.position = Vector2((640.0 - w) / 2.0, (360.0 - h) / 2.0)
	bg.size = Vector2(w, h)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var title := UIKit.make_label("%s · 状态 %d 个" % [unit.display_name, n], 12, UIKit.C_PINK)
	layer.add_child(title)
	title.position = bg.position + Vector2(12, 10)
	title.size = Vector2(w - 24, 16)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var y: float = 34.0
	for s in unit.statuses:
		var path: String = UIKit.STATUS_ART.get(s["id"], "")
		if path == "":
			continue
		var icon := TextureRect.new()
		icon.texture = load(path)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2(20, 20)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(icon)
		icon.position = bg.position + Vector2(12, y)

		var nm: String = UIKit.STATUS_NAMES.get(s["id"], String(s["id"]))
		var txt := UIKit.make_label("%s　%d 级 · 剩 %d 次" % [nm, int(s["level"]), int(s["turns"])], 12, UIKit.C_TEXT)
		layer.add_child(txt)
		txt.position = bg.position + Vector2(40, y + 3)
		txt.size = Vector2(w - 52, 16)
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		y += 26.0

	var tip := UIKit.make_label("点任意处关闭", 12, UIKit.C_DIM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(tip)
	tip.position = bg.position + Vector2(0, h - 18)
	tip.size = Vector2(w, 14)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE


## 点武器：弹出武器属性 + 附魔
func _show_weapon_detail() -> void:
	if _status_popup != null and is_instance_valid(_status_popup):
		_status_popup.queue_free()
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	_status_popup = layer

	var dimc := ColorRect.new()
	dimc.color = Color(0, 0, 0, 0.55)
	layer.add_child(dimc)
	dimc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var close_btn := Button.new()
	close_btn.flat = true
	close_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	close_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	layer.add_child(close_btn)
	close_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	close_btn.pressed.connect(layer.queue_free)

	var w = battle.player.weapon
	var rows: Array = []
	rows.append(["攻击", "%.2f" % w.damage])
	rows.append(["速度", "%.0f  行动值 %.1f" % [battle.player.base_speed, battle.player.action_value()]])
	rows.append(["护甲", "%d（减伤 %.1f%%）" % [int(battle.player.armor), battle.player.armor * 0.4]])
	rows.append(["特性", ("横扫 %.0f%%" % (battle.cleave_ratio() * 100.0)) if w.cleave_ratio > 0.0 else "破盾（无视护盾）"])
	if RunState.enchants.is_empty():
		rows.append(["附魔", "无"])
	else:
		var first := true
		for id in RunState.enchants.keys():
			var nm: String = Enchants.name_of(id, int(RunState.enchants[id]))
			rows.append(["附魔" if first else "", nm])
			first = false

	var h: float = 52.0 + float(rows.size()) * 24.0
	var wd := 260.0
	var bg := UIKit.nine_slice("panel", 8)
	layer.add_child(bg)
	bg.position = Vector2((640.0 - wd) / 2.0, (360.0 - h) / 2.0)
	bg.size = Vector2(wd, h)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var title := UIKit.make_label("武器 · %s" % w.display_name, 12, UIKit.C_PINK)
	layer.add_child(title)
	title.position = bg.position + Vector2(12, 10)
	title.size = Vector2(wd - 24, 16)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var y: float = 36.0
	for r in rows:
		var k := UIKit.make_label(r[0], 12, UIKit.C_DIM)
		layer.add_child(k)
		k.position = bg.position + Vector2(14, y)
		k.size = Vector2(46, 16)
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := UIKit.make_label(r[1], 12, UIKit.C_TEXT)
		layer.add_child(v)
		v.position = bg.position + Vector2(64, y)
		v.size = Vector2(wd - 76, 16)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		y += 24.0

	var tip := UIKit.make_label("点任意处关闭", 12, UIKit.C_DIM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(tip)
	tip.position = bg.position + Vector2(0, h - 20)
	tip.size = Vector2(wd, 14)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE


## 苦力怕自爆：白闪 + 白热冲击波 + 视频抠出来的烟雾序列 + 震屏
var _boom_cache: Array = []


func _boom_frames() -> Array:
	if _boom_cache.is_empty():
		for i in range(16):
			_boom_cache.append(load("res://assets/ui/boom/f%02d.png" % i))
	return _boom_cache


func _play_explosion(at: Vector2) -> void:
	# 1) 全屏白闪
	var flash := ColorRect.new()
	flash.color = Color(1.0, 0.94, 0.8, 0.32)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_layer.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tf := create_tween()
	tf.tween_property(flash, "color:a", 0.0, 0.22)
	tf.tween_callback(flash.queue_free)

	# 2) 白热核心：快速扩张后消失（只保留前 0.18 秒的火光）
	var core := TextureRect.new()
	core.texture = load("res://assets/ui/explosion.png")
	core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	core.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	core.size = Vector2(64, 64)
	core.pivot_offset = core.size * 0.5
	core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_layer.add_child(core)
	core.global_position = at - core.size * 0.5
	core.scale = Vector2(0.4, 0.4)
	var tc := create_tween()
	tc.set_parallel(true)
	tc.tween_property(core, "scale", Vector2(1.7, 1.7), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tc.tween_property(core, "modulate:a", 0.0, 0.16)
	tc.chain().tween_callback(core.queue_free)

	# 3) 烟雾序列（视频抠帧，16 帧 0.55 秒）
	var frames: Array = _boom_frames()
	var spr := TextureRect.new()
	spr.texture = frames[0]
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.size = Vector2(158, 158)
	spr.modulate = Color(1.0, 0.95, 0.88)
	spr.pivot_offset = spr.size * 0.5
	spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_layer.add_child(spr)
	spr.global_position = at - spr.size * 0.5

	var last: float = float(frames.size() - 1)
	var ts := create_tween()
	ts.tween_method(func(v: float): spr.texture = frames[clampi(int(round(v)), 0, frames.size() - 1)],
		0.0, last, 0.55)
	ts.tween_callback(spr.queue_free)

	# 4) 震屏
	var home: Vector2 = position
	var tk := create_tween()
	tk.tween_property(self, "position", home + Vector2(7, -5), 0.05)
	tk.tween_property(self, "position", home + Vector2(-6, 4), 0.05)
	tk.tween_property(self, "position", home + Vector2(3, -2), 0.05)
	tk.tween_property(self, "position", home, 0.07)


## 远程攻击：一支箭从怪身上射到玩家身上
func _play_projectile(from: Vector2, art: String = "", size_px: float = 30.0) -> void:
	var arrow := TextureRect.new()
	arrow.texture = load(art if art != "" else "res://assets/items/arrow.png")
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow.size = Vector2(size_px, size_px)
	arrow.pivot_offset = arrow.size * 0.5
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_layer.add_child(arrow)

	var to: Vector2 = _player_panel.global_position + Vector2(_player_panel.size.x * 0.5, 40)
	arrow.global_position = from - arrow.size * 0.5
	# 让箭头朝向目标
	var dir: Vector2 = (to - from).normalized()
	arrow.rotation = dir.angle() + PI   # 素材朝左，翻 180 度

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(arrow, "global_position", to - arrow.size * 0.5, 0.45)
	tw.chain().tween_property(arrow, "modulate:a", 0.0, 0.15)
	tw.chain().tween_callback(arrow.queue_free)


## 蛛网抓捕：一张蛛网从超级蜘蛛飘到玩家身上，1 秒
func _play_cobweb(from: Vector2) -> void:
	var web := TextureRect.new()
	web.texture = load("res://assets/items/cobweb.png")
	web.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	web.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	web.size = Vector2(40, 40)
	web.mouse_filter = Control.MOUSE_FILTER_IGNORE
	web.modulate = Color(1, 1, 1, 0.0)
	_float_layer.add_child(web)
	web.global_position = from - Vector2(20, 20)

	var to: Vector2 = _player_panel.global_position + Vector2(_player_panel.size.x * 0.5, 42) - Vector2(20, 20)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(web, "global_position", to, 1.0)
	tw.tween_property(web, "modulate:a", 1.0, 0.25)
	tw.tween_property(web, "rotation", 3.14, 1.0)
	tw.chain().tween_property(web, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(web.queue_free)


func _on_back_to_menu() -> void:
	get_tree().change_scene_to_file.call_deferred("res://src/ui/main_menu.tscn")


func _on_end_turn() -> void:
	_end_turn_async()


func _end_turn_async() -> void:
	if battle == null or not battle.is_player_turn():
		return
	pending_card = null
	_hint.text = ""
	battle.end_player_turn()
	_after_action()
	await _drive()


# ---------------------------------------------------------------- 事件 → 表现

func _flush_events() -> void:
	if battle == null:
		return
	for ev in battle.drain_events():
		_handle_event(ev)


func _handle_event(ev: Dictionary) -> void:
	var t: String = ev["type"]
	var d: Dictionary = ev["data"]
	match t:
		"enemy_hit":
			var v = _enemy_views.get(d["uid"])
			if v != null:
				_spawn_float("-%.2f" % d["amount"], v.position + Vector2(v.size.x / 2.0, 40), UIKit.C_GOLD)
				v.flash_damage()
		"shield_hit":
			var v2 = _enemy_views.get(d["uid"])
			if v2 != null:
				_spawn_float("挡", v2.position + Vector2(v2.size.x / 2.0, 46), UIKit.C_SHIELD)
		"xp":
			var xv = _enemy_views.get(d["uid"])
			if xv != null:
				_spawn_float("+%d 经验" % int(d["amount"]),
					xv.position + Vector2(xv.size.x * 0.5, 50), Color("b48cff"))
		"emerald":
			var gv = _enemy_views.get(d["uid"])
			RunState.emerald += int(d["amount"])
			if gv != null:
				_spawn_float("+%d 绿宝石" % int(d["amount"]),
					gv.position + Vector2(gv.size.x * 0.5, 66), Color("3ddc84"))
		"cobweb":
			var cv = _enemy_views.get(d["uid"])
			if cv != null:
				_play_cobweb(cv.global_position + cv.size * 0.5)
		"tnt":
			# 第 3 号位（槽位下标 2）中间放爆炸
			var slot_i: int = int(d.get("slot", 2))
			var cx: float = ENEMY_AREA_X + float(slot_i) * (EnemyView.SLOT_W + SLOT_GAP) + EnemyView.SLOT_W * 0.5
			_play_explosion(Vector2(cx, ENEMY_Y + 80.0))
		"explode":
			var xv2 = _enemy_views.get(d["uid"])
			if xv2 != null:
				_play_explosion(xv2.global_position + xv2.size * 0.5)
		"curio_cat_block":
			_spawn_float("小猫唱片挡住爆炸", _player_center() + Vector2(0, -42), UIKit.C_SHIELD)
		"curio_respawn_anchor":
			_spawn_float("重生锚触发", _player_center() + Vector2(0, -42), UIKit.C_GOLD)
			RunState.destroy_curio(&"respawn_anchor")
		"permanent_max_hp_lost":
			RunState.max_hp = max(1.0, RunState.max_hp - float(d.get("amount", 0.0)))
			RunState.save_run()
			_spawn_float("上限 -%.2f" % float(d["amount"]), _player_center() + Vector2(0, 4), Color("ff8a8a"))
		"player_heal":
			_spawn_float("+%.2f" % d["amount"], _player_center() + Vector2(0, -18), Color("5ce07a"))
			if _player_flash != null:
				_player_flash.self_modulate = Color(0.3, 1.0, 0.4, 0.9)
				var hw := create_tween()
				hw.tween_property(_player_flash, "self_modulate:a", 0.0, 0.32)
		"spit":
			var sv = _enemy_views.get(d["uid"])
			if sv != null:
				_spawn_float("唾沫", sv.position + Vector2(sv.size.x * 0.5, 64), Color("a8e05a"))
		"poison_tick":
			var pv = _enemy_views.get(d["uid"])
			var at: Vector2 = _player_center() + Vector2(0, -6) if int(d["uid"]) == 0 else (pv.position + Vector2(pv.size.x / 2.0, 52) if pv != null else Vector2.ZERO)
			_spawn_float("毒 -%.2f" % d["amount"], at, Color("8ee06a"))
		"burn_tick":
			var bv = _enemy_views.get(d["uid"])
			var bat: Vector2 = _player_center() + Vector2(0, -6) if int(d["uid"]) == 0 else (bv.position + Vector2(bv.size.x / 2.0, 52) if bv != null else Vector2.ZERO)
			_spawn_float("火 -%.2f" % d["amount"], bat, Color("ff9b3d"))
		"player_hit":
			_spawn_float("-%.2f" % d["amount"], _player_center() + Vector2(0, -18), UIKit.C_DANGER)
			if _player_flash != null:
				_player_flash.self_modulate = Color(1, 0.2, 0.2, 1.0)
				var hf := create_tween()
				hf.tween_property(_player_flash, "self_modulate:a", 0.0, 0.32)
		"torch":
			var vt = _enemy_views.get(d["uid"])
			if vt != null:
				_spawn_float(String(d.get("text", "火把")), vt.position + Vector2(vt.size.x / 2.0, 60), UIKit.C_GOLD)
		"enemy_act":
			_set_desc(String(d.get("skill", "行动")), "")
		"player_turn":
			_set_desc("", "")
		"player_shield_hit":
			_spawn_float("挡", _player_center() + Vector2(0, -18), UIKit.C_SHIELD)
		"battle_end":
			_show_result(d["win"])


func _player_center() -> Vector2:
	return _player_panel.global_position + Vector2(_player_panel.size.x / 2.0, 20)


func _spawn_float(text: String, at: Vector2, color: Color) -> void:
	var l := UIKit.make_label(text, 12, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_layer.add_child(l)
	l.position = at
	l.size = Vector2(60, 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position", at + Vector2(0, -22), 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(l.queue_free)


func _show_result(win: bool) -> void:
	_result_layer.visible = true
	if win:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var loot = Loot.roll(RunState.last_enemies, battle.player.hp, battle.player.max_hp, rng)
		RunState.add_loot(loot)
		RunState.last_loot = loot
		# 消耗牌打出后从本局牌组永久移除，需要再回营地合成
		for id in battle.consumed_cards:
			var idx: int = RunState.extra_cards.find(id)
			if idx >= 0:
				RunState.extra_cards.remove_at(idx)
		# 战斗内的奇物成长/消耗/损毁只在胜利时正式提交
		RunState.commit_battle_curios(battle.consumed_cards.size(), battle.curio_cat_used)
		_retry_button.visible = false
		_result_label.text = "胜利！"
		_result_label.add_theme_color_override("font_color", UIKit.C_GOLD)
		var extra := ""
		if battle.player.hp >= battle.player.max_hp - 0.001:
			extra = "\n（满血通关，额外奖励）"
		var gem_line: String = "\n绿宝石 +%d（共 %d）" % [battle.gems_earned, RunState.emerald] if battle.gems_earned > 0 else ""
		if battle.xp_earned > 0:
			var lv_before: int = RunState.level()
			RunState.add_xp(battle.xp_earned)
			gem_line += "\n经验 +%d（%d 级，%d/%d）" % [
				battle.xp_earned, RunState.level(), RunState.xp_in_level(), RunState.xp_need()]
			if RunState.level() > lv_before:
				gem_line += "\n升级！当前 %d 级" % RunState.level()
		_loot_label.text = "战利品：" + Loot.describe(loot) + gem_line + extra
		_result_button.text = "返回营地"
		# 一场打完，选牌内容按最新牌组重置
		RunState.reset_selection()
	else:
		_result_label.text = "你倒下了……"
		_result_label.add_theme_color_override("font_color", UIKit.C_DANGER)
		_loot_label.text = ""
		_retry_button.visible = true
		RunState.reset_selection()
		_result_button.text = "返回主界面"
		if OS.get_cmdline_user_args().has("--retrytest"):
			print("RETRY_TEST lose, roster=%s" % str(RunState.last_enemies))
			await get_tree().create_timer(0.1).timeout
			_on_retry()
			var ids: Array = []
			for fe in battle.enemies:
				ids.append(String(fe.enemy_data.id))
			var buffs: Array = []
			for fe in battle.enemies:
				var d: Array = []
				for st in fe.statuses:
					d.append("%s %d级 %d回合" % [String(st["id"]), int(st["level"]), int(st["turns"])])
				buffs.append(d)
			print("RETRY_TEST after retry, enemies=%s hp=%.0f/%.0f buffs=%s" % [
				str(ids), battle.player.hp, battle.player.max_hp, str(buffs)])
			get_tree().quit()
	print("BATTLE_END win=%s hp=%.1f turns=%d gems=%d totalGem=%d xp=%d lv=%d" % [win, battle.player.hp, battle.player_actions, battle.gems_earned, RunState.emerald, battle.xp_earned, RunState.level()])


## 战败后原地重开这一场（怪物阵容沿用 RunState.last_enemies）
func _on_retry() -> void:
	_result_layer.visible = false
	start_battle()


func _on_result_button() -> void:
	if not battle.is_player_win():
		RunState.clear_save()
		get_tree().change_scene_to_file.call_deferred("res://src/ui/main_menu.tscn")
		return
	# 事件里触发的战斗：打完回事件界面，节点推进由事件负责
	if RunState.event_battle:
		RunState.event_battle = false
		RunState.event_done = true
		RunState.event_text = "你击退了怪物。"
		RunState.last_enemies = []
		if RunState.pending_battle_reward > 0:
			RunState.emerald += RunState.pending_battle_reward
			RunState.event_text = "你击退了怪物，获得 %d 绿宝石。" % RunState.pending_battle_reward
			RunState.pending_battle_reward = 0
		RunState.save_run()
		get_tree().change_scene_to_file.call_deferred("res://src/ui/event_scene.tscn")
		return

	# 这场打完了，下场重新抽怪
	RunState.last_enemies = []

	if RunState.node_index >= RunState.max_node:
		RunState.run_cleared = true
		RunState.clear_save()
		get_tree().change_scene_to_file.call_deferred("res://src/ui/victory_scene.tscn")
	else:
		RunState.node_index += 1
		RunState.at_rest = true
		RunState.save_run()
		get_tree().change_scene_to_file.call_deferred("res://src/ui/rest_scene.tscn")
