extends Node

const Events = preload("res://src/data/events.gd")
## 单局状态（跨场景传递）：武器、材料、节点进度。

const MAX_HP_CAP := 25.0

## 难度表：节点总数 / 怪物攻击与生命倍率
const DIFFICULTY_DEFS := {
	&"easy": {"name": "简单", "nodes": 8, "max_bonus": 0.0, "desc": "原版数值，8 个节点。"},
	&"normal": {"name": "普通", "nodes": 11, "max_bonus": 0.5, "desc": "11 个节点，每过 1 节点怪物 +10%（上限 +50%）。"},
	&"hard": {"name": "困难", "nodes": 14, "max_bonus": 1.0, "desc": "14 个节点，每过 1 节点怪物 +10%（上限 +100%）。"},
}
## 本局难度
var difficulty: StringName = &"easy"
## 本局节点总数（由难度决定）
var max_node: int = 8

var weapon_id: StringName = &"wood_sword"
var node_index: int = 1
var max_hp: float = 20.0

var iron: int = 0
var diamond: int = 0
var gunpowder: int = 0
var carrot: int = 0

## 拥有的盔甲件数
var iron_armor: int = 0
var diamond_armor: int = 0
var chainmail_armor: int = 0

## 每件盔甲提供的护甲值
const ARMOR_PIECE_VALUE := {"iron_armor": 15, "diamond_armor": 25, "chainmail_armor": 8}
const MAX_ARMOR_PIECES := 4
const MAX_ARMOR_VALUE := 100

## 牌组里额外的消耗牌 id（TNT / 胡萝卜…），每场战斗开始时塞进牌堆
var extra_cards: Array = []

## 下一场战斗开局的护盾（铁甲片）
var pre_battle_shield: float = 0.0

## 绿宝石（游戏货币）
var emerald: int = 0

## 经验与等级（0 级起步，最高 3 级）
var xp: int = 0

## 每级升上去需要的经验：0->1 要 10，1->2 要 15，2->3 要 20
const XP_NEED := [10, 15, 20]

## 最近一场战斗的战利品
var last_loot: Dictionary = {}
var last_enemies: Array = []
var run_cleared: bool = false

## 存档时是否停在营地（决定「继续游戏」进哪个场景）
var at_rest: bool = true

## 开发用：直接指定敌人列表
var debug_enemies: Array = []

# ---------------------------------------------------------------- 等级

## 当前等级（0~3）
func level() -> int:
	var total: int = 0
	for i in range(XP_NEED.size()):
		total += int(XP_NEED[i])
		if xp < total:
			return i
	return XP_NEED.size()


## 当前等级已经攒了多少 / 这一级需要多少
func xp_in_level() -> int:
	var base: int = 0
	for i in range(level()):
		base += int(XP_NEED[i])
	return xp - base


func xp_need() -> int:
	var lv: int = level()
	if lv >= XP_NEED.size():
		return int(XP_NEED[XP_NEED.size() - 1])
	return int(XP_NEED[lv])


## 加经验，跨过 2 级时永久 +2 生命上限
func add_xp(n: int) -> void:
	if n <= 0:
		return
	var before: int = level()
	xp += n
	var after: int = level()
	if after >= 2 and before < 2:
		max_hp += 2.0


# ---------------------------------------------------------------- 事件
## 本次节点是否有事件选项（40% 概率）
var node_has_event: bool = false
var event_rolled_node: int = -1

## 正在进行的事件
var event_id: StringName = &""
var event_node: String = ""
var event_done: bool = false
var event_text: String = ""
## 这个事件触发了一场战斗，打完要回事件界面
var event_battle: bool = false
## 选牌：下一场战斗要带的消耗牌下标（对应 extra_cards）
var selected_idx: Array = []

## 一场战斗最多带多少张消耗牌
const MAX_CONSUMABLES := 7

## 走过事件的节点编号（地图上显示成宝箱）
var event_nodes: Array = []

## 走过附魔的节点编号（地图上显示成青金石）
var enchant_nodes: Array = []

## 商店区域所在的节点编号
var shop_nodes: Array = []

## 事件里那场战斗的特殊设定（为空则走正常配置）
var event_battle_delay: float = 0.0

## 下一场战斗开始时给玩家的状态（牧师祝福），打完清空
var next_battle_status: Dictionary = {}

# ---------------------------------------------------------------- 附魔
## 本次休整是否有附魔选项
var node_has_enchant: bool = false

## 本次休整是否有商店选项
var node_has_shop: bool = false

## 本次商店已经买了几次：{&"carrot_card": 2}
var shop_bought: Dictionary = {}

## 盔甲商本次的两个概率商品是否出现
var shop_armorer_iron_offer: bool = false
var shop_armorer_diamond_offer: bool = false

## 银行里存的钱（跨局继承，单独存一个文件）
var bank: int = 0

## 事件战斗胜利后要给的额外奖励（绿宝石）
var pending_battle_reward: int = 0

## 事件战斗里给所有敌人的开场增益
var event_battle_buff: Dictionary = {}

## 事件战斗的第二个全场增益
var event_battle_buff2: Dictionary = {}

const BANK_PATH := "user://bank.json"
## 已获得的魔咒：{&"sharpness": 3}
var enchants: Dictionary = {}
## 本次附魔里三档各用了几次
var enchant_uses: Dictionary = {1: 0, 2: 0, 3: 0}

const SAVE_PATH := "user://run_save.json"


func difficulty_name() -> String:
	return String(DIFFICULTY_DEFS.get(difficulty, DIFFICULTY_DEFS[&"easy"])["name"])


## 普通/困难：每过 1 个节点怪物攻击/生命 +10%，直到上限
func enemy_mult() -> float:
	var d: Dictionary = DIFFICULTY_DEFS.get(difficulty, DIFFICULTY_DEFS[&"easy"])
	var cap: float = float(d.get("max_bonus", 0.0))
	if cap <= 0.0:
		return 1.0
	var passed: int = max(0, node_index - 1)
	return 1.0 + min(float(passed) * 0.1, cap)


func new_run(w: StringName, diff: StringName = &"easy") -> void:
	# 开发用：命令行追加 --normal / --hard 方便测试
	var cargs := OS.get_cmdline_user_args()
	if cargs.has("--hard"):
		diff = &"hard"
	elif cargs.has("--normal"):
		diff = &"normal"
	difficulty = diff if DIFFICULTY_DEFS.has(diff) else &"easy"
	max_node = int(DIFFICULTY_DEFS[difficulty]["nodes"])
	weapon_id = w
	node_index = 1
	max_hp = 20.0
	iron = 0
	diamond = 0
	gunpowder = 0
	carrot = 0
	iron_armor = 0
	diamond_armor = 0
	chainmail_armor = 0
	extra_cards = []
	pre_battle_shield = 0.0
	emerald = 50
	xp = 0
	last_loot = {}
	last_enemies = []
	run_cleared = false
	node_has_event = false
	event_rolled_node = -1
	event_nodes = []
	selected_idx = []
	enchant_nodes = []
	shop_nodes = []
	event_battle_delay = 0.0
	event_battle_buff2 = {}
	next_battle_status = {}
	node_has_enchant = false
	node_has_shop = false
	shop_bought = {}
	shop_armorer_iron_offer = false
	shop_armorer_diamond_offer = false
	enchants = {}
	enchant_uses = {1: 0, 2: 0, 3: 0}
	clear_event()


# ---------------------------------------------------------------- 武器

func current_chain() -> StringName:
	return &"axe" if String(weapon_id).ends_with("_axe") else &"sword"


func current_tier() -> int:
	var s := String(weapon_id)
	if s.begins_with("wood"):
		return 0
	if s.begins_with("iron"):
		return 1
	return 2


# ---------------------------------------------------------------- 材料

func material(key: String) -> int:
	match key:
		"iron": return iron
		"diamond": return diamond
		"gunpowder": return gunpowder
		"carrot": return carrot
		"emerald": return emerald
	return 0


func can_pay(cost: Dictionary) -> bool:
	for k in cost.keys():
		if material(k) < int(cost[k]):
			return false
	return true


func pay(cost: Dictionary) -> void:
	for k in cost.keys():
		var n: int = int(cost[k])
		match k:
			"iron": iron -= n
			"diamond": diamond -= n
			"gunpowder": gunpowder -= n
			"carrot": carrot -= n
			"emerald": emerald -= n


func add_loot(loot: Dictionary) -> void:
	iron += int(loot.get("iron", 0))
	diamond += int(loot.get("diamond", 0))
	gunpowder += int(loot.get("gunpowder", 0))
	carrot += int(loot.get("carrot", 0))
	emerald += int(loot.get("emerald", 0))


# ---------------------------------------------------------------- 节点

func is_boss_node() -> bool:
	return node_index >= max_node


func node_label() -> String:
	if is_boss_node():
		return "最终首领"
	return "第 %d 场战斗" % node_index


func enemies_for_node() -> Array:
	if not debug_enemies.is_empty():
		return debug_enemies.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# 首领关：刷怪笼 / 超级蜘蛛 二选一
	if node_index >= max_node:
		if rng.randf() < 0.5:
			return [&"spawner", &"zombie"]
		return [&"super_spider"]
	match node_index:
		1:
			return [&"zombie", &"zombie"]
		2:
			return _pick(rng, [&"zombie", &"zombie", &"skeleton"], 2)
		3:
			return _pick(rng, [&"zombie", &"skeleton", &"spider"], 2)
		4:
			return _pick(rng, [&"zombie", &"zombie", &"skeleton", &"spider"], 3)
		5:
			return _pick(rng, [&"zombie", &"skeleton", &"creeper", &"spider", &"cave_spider"], 3)
		6:
			return _pick(rng, [&"zombie", &"skeleton", &"creeper", &"spider", &"cave_spider", &"zombie"], 4)
		7:
			return _pick(rng, [&"skeleton", &"creeper", &"spider", &"cave_spider"], 4)
		_:
			# 普通/困难模式追加的后续节点（8 以后）
			return _pick(rng, [&"skeleton", &"creeper", &"spider", &"cave_spider", &"zombie"], 4)


func _pick(rng: RandomNumberGenerator, pool: Array, n: int) -> Array:
	var copy := pool.duplicate()
	var out: Array = []
	for i in n:
		if copy.is_empty():
			break
		var idx := rng.randi_range(0, copy.size() - 1)
		out.append(copy[idx])
		copy.remove_at(idx)
	return out

# ---------------------------------------------------------------- 存档

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## 把当前战斗的怪物序列化成字符串数组（写存档用）
func _enemy_str_list() -> Array:
	var out: Array = []
	for id in last_enemies:
		out.append(String(id))
	return out


func save_run() -> void:
	var cards: Array = []
	for id in extra_cards:
		cards.append(String(id))
	var d := {
		"difficulty": String(difficulty),
		"weapon_id": String(weapon_id),
		"node_index": node_index,
		"max_hp": max_hp,
		"iron": iron,
		"diamond": diamond,
		"gunpowder": gunpowder,
		"carrot": carrot,
		"iron_armor": iron_armor,
		"diamond_armor": diamond_armor,
		"chainmail_armor": chainmail_armor,
		"extra_cards": cards,
		"pre_battle_shield": pre_battle_shield,
		"emerald": emerald,
		"xp": xp,
		"at_rest": at_rest,
		"node_has_event": node_has_event,
		"event_rolled_node": event_rolled_node,
		"event_id": String(event_id),
		"event_node": event_node,
		"event_done": event_done,
		"event_text": event_text,
		"event_battle": event_battle,
		"event_nodes": event_nodes,
		"selected_idx": selected_idx,
		"enchant_nodes": enchant_nodes,
		"shop_nodes": shop_nodes,
		"shop_armorer_iron_offer": shop_armorer_iron_offer,
		"shop_armorer_diamond_offer": shop_armorer_diamond_offer,
		"event_battle_delay": event_battle_delay,
		"next_battle_status": next_battle_status,
		"node_has_enchant": node_has_enchant,
		"node_has_shop": node_has_shop,
		"enchants": enchants,
		"enchant_uses": enchant_uses,
		"last_enemies": _enemy_str_list(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()


func load_save() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	difficulty = StringName(d.get("difficulty", "easy"))
	if not DIFFICULTY_DEFS.has(difficulty):
		difficulty = &"easy"
	max_node = int(DIFFICULTY_DEFS[difficulty]["nodes"])
	weapon_id = StringName(d.get("weapon_id", "wood_sword"))
	node_index = int(d.get("node_index", 1))
	max_hp = float(d.get("max_hp", 20.0))
	iron = int(d.get("iron", 0))
	diamond = int(d.get("diamond", 0))
	gunpowder = int(d.get("gunpowder", 0))
	carrot = int(d.get("carrot", 0))
	iron_armor = int(d.get("iron_armor", 0))
	diamond_armor = int(d.get("diamond_armor", 0))
	chainmail_armor = int(d.get("chainmail_armor", 0))
	pre_battle_shield = float(d.get("pre_battle_shield", 0.0))
	emerald = int(d.get("emerald", 0))
	xp = int(d.get("xp", 0))
	at_rest = bool(d.get("at_rest", true))
	node_has_event = bool(d.get("node_has_event", false))
	event_rolled_node = int(d.get("event_rolled_node", -1))
	event_id = StringName(d.get("event_id", ""))
	event_node = String(d.get("event_node", ""))
	event_done = bool(d.get("event_done", false))
	event_text = String(d.get("event_text", ""))
	event_battle = bool(d.get("event_battle", false))
	event_nodes = []
	for n in d.get("event_nodes", []):
		event_nodes.append(int(n))
	selected_idx = []
	for n in d.get("selected_idx", []):
		selected_idx.append(int(n))
	enchant_nodes = []
	for n in d.get("enchant_nodes", []):
		enchant_nodes.append(int(n))
	shop_nodes = []
	for n in d.get("shop_nodes", []):
		shop_nodes.append(int(n))
	shop_armorer_iron_offer = bool(d.get("shop_armorer_iron_offer", false))
	shop_armorer_diamond_offer = bool(d.get("shop_armorer_diamond_offer", false))
	event_battle_delay = float(d.get("event_battle_delay", 0.0))
	next_battle_status = d.get("next_battle_status", {})
	last_enemies = []
	for id in d.get("last_enemies", []):
		last_enemies.append(StringName(id))
	node_has_enchant = bool(d.get("node_has_enchant", false))
	node_has_shop = bool(d.get("node_has_shop", false))
	enchants = {}
	var raw_e: Dictionary = d.get("enchants", {})
	for k in raw_e.keys():
		enchants[StringName(k)] = int(raw_e[k])
	enchant_uses = {1: 0, 2: 0, 3: 0}
	var raw_u: Dictionary = d.get("enchant_uses", {})
	for k in raw_u.keys():
		enchant_uses[int(k)] = int(raw_u[k])
	extra_cards = []
	for c in d.get("extra_cards", []):
		extra_cards.append(StringName(c))
	run_cleared = false
	last_loot = {}
	return true


func clear_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


## 「继续游戏」应该进哪个场景
func continue_scene() -> String:
	if at_rest:
		return "res://src/ui/rest_scene.tscn"
	return "res://src/ui/battle_scene.tscn"
# ---------------------------------------------------------------- 事件

## 每次进入新节点时掷一次 40%
func load_bank() -> void:
	if not FileAccess.file_exists(BANK_PATH):
		bank = 0
		return
	var f := FileAccess.open(BANK_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) == TYPE_DICTIONARY:
		bank = int(d.get("bank", 0))


func save_bank() -> void:
	var f := FileAccess.open(BANK_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"bank": bank}))
	f.close()


## 默认选牌：最先获得的 7 张
func reset_selection() -> void:
	selected_idx = []
	for i in range(mini(extra_cards.size(), MAX_CONSUMABLES)):
		selected_idx.append(i)


## 这场战斗实际带入的消耗牌
func battle_consumables() -> Array:
	var out: Array = []
	for i in selected_idx:
		if int(i) >= 0 and int(i) < extra_cards.size():
			out.append(extra_cards[int(i)])
		if out.size() >= MAX_CONSUMABLES:
			break
	return out


## 获得一张消耗牌：同时更新选牌（没选满 7 张就把它加进去）
func add_extra_card(id: StringName) -> void:
	extra_cards.append(id)
	var idx: int = extra_cards.size() - 1
	if selected_idx.size() < MAX_CONSUMABLES and not selected_idx.has(idx):
		selected_idx.append(idx)


## 拥有的某类盔甲件数
func armor_count(kind: String) -> int:
	match kind:
		"iron_armor": return iron_armor
		"diamond_armor": return diamond_armor
		"chainmail_armor": return chainmail_armor
	return 0


func add_armor(kind: String, n: int = 1) -> void:
	match kind:
		"iron_armor": iron_armor += n
		"diamond_armor": diamond_armor += n
		"chainmail_armor": chainmail_armor += n


## 进入战斗时自动穿衣：挑护甲值最高的 4 件
func armor_value() -> int:
	var vals: Array = []
	for k in ARMOR_PIECE_VALUE.keys():
		for i in range(armor_count(k)):
			vals.append(int(ARMOR_PIECE_VALUE[k]))
	vals.sort()
	vals.reverse()
	var total: int = 0
	for i in range(mini(vals.size(), MAX_ARMOR_PIECES)):
		total += int(vals[i])
	return mini(total, MAX_ARMOR_VALUE)


## 当前穿上的盔甲件数
func equipped_armor_count() -> int:
	var total: int = 0
	for k in ARMOR_PIECE_VALUE.keys():
		total += armor_count(k)
	return mini(total, MAX_ARMOR_PIECES)


func ensure_node_event() -> void:
	if event_rolled_node == node_index:
		return
	event_rolled_node = node_index
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	node_has_event = false
	node_has_enchant = false
	node_has_shop = false
	enchant_uses = {1: 0, 2: 0, 3: 0}
	shop_bought = {}
	shop_armorer_iron_offer = false
	shop_armorer_diamond_offer = false

	# 第一关只能战斗
	if node_index <= 1:
		return
	# 首领关没有别的区域
	if node_index >= max_node:
		return
	# 倒数第二个节点：必定有商店，事件仍 40%，没有附魔
	if node_index == max_node - 1:
		node_has_shop = true
		shop_armorer_iron_offer = rng.randf() < 0.5
		shop_armorer_diamond_offer = rng.randf() < 0.3
		node_has_event = rng.randf() < 0.4
		return

	# 其余节点：先判事件 / 附魔（倒数第三个节点必定出附魔）
	node_has_event = rng.randf() < 0.4
	node_has_enchant = node_index == max_node - 2 or rng.randf() < 0.05
	# 只有 1~2 个选项时，才有 10% 机会补一个商店
	var count: int = 1
	if node_has_event:
		count += 1
	if node_has_enchant:
		count += 1
	if count < 3 and rng.randf() < 0.10:
		node_has_shop = true
	# 硬上限：战斗 + 事件 + 附魔 + 商店 永远不超过 3 个
	if (1 + (1 if node_has_event else 0) + (1 if node_has_enchant else 0) + (1 if node_has_shop else 0)) > 3:
		node_has_shop = false
	if node_has_shop:
		shop_armorer_iron_offer = rng.randf() < 0.5
		shop_armorer_diamond_offer = rng.randf() < 0.3


func start_event(id: StringName) -> void:
	var ev = Events.get_event(id)
	event_id = id
	event_node = String(ev.get("start", "intro"))
	event_done = false
	event_text = ""
	event_battle = false


func clear_event() -> void:
	event_id = &""
	event_node = ""
	event_done = false
	event_text = ""
	event_battle = false


func event_active() -> bool:
	return String(event_id) != ""
