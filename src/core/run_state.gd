extends Node

const Events = preload("res://src/data/events.gd")
const Curios = preload("res://src/data/curios.gd")
const Content = preload("res://src/data/content.gd")
const Enchants = preload("res://src/data/enchants.gd")
## 单局状态（跨场景传递）：武器、材料、节点进度。

const MAX_HP_CAP := 25.0

## 难度表：节点总数 / 怪物攻击与生命倍率
const DIFFICULTY_DEFS := {
	&"easy": {"name": "简单", "nodes": 8, "max_bonus": 0.0, "desc": "原版数值，8 个节点。"},
	&"normal": {"name": "普通", "nodes": 12, "max_bonus": 0.5, "desc": "12 个节点，每过 1 节点怪物 +10%（上限 +50%）。"},
	&"hard": {"name": "困难", "nodes": 16, "max_bonus": 1.0, "desc": "16 个节点，每过 1 节点怪物 +10%（上限 +100%）。"},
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

## 休整界面随机宝箱：每个节点只判定一次
var rest_chest_rolled_node: int = -1
var rest_chest_available: bool = false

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

# ---------------------------------------------------------------- 奇物
## 当前拥有的奇物 id（复制碎片会重复出现）
var curios: Array = []
## 本局已经损毁的奇物 id：不可再获取
var curios_destroyed: Array = []
## 奇物计数：{ "crafter": {"cost": 3}, "majang": {"hp": 2}, ... }
var curio_state: Dictionary = {}
## 麻将额外提供的生命上限（在常规 25 上限之外）
var curio_max_hp_bonus: float = 0.0
## 本节点是否已经结算过“进入新节点”奇物效果
var curio_node_triggered: int = -1
## 战斗奇物快照（只在一场战斗期间有效，失败重试/继续时复用）
var curio_battle_active: bool = false
var curio_battle_snapshot: Dictionary = {}
## 当前商店区域的奇物商库存/限购/宝石返利累计
var curio_shop_node: int = -1
var curio_shop_offer: Array = []
var curio_shop_bought: Array = []
var curio_shop_spend: int = 0
var curio_shop_refunded: bool = false
## 村庄英雄当前商店区域的免单结果
var curio_village_shop_node: int = -1
var curio_village_triggered: bool = false
var curio_village_farmer: String = ""
var curio_village_armorer: String = ""
## 最近的提示记录（仅用于自检；不写入存档）
var notice_log: Array = []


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
	rest_chest_rolled_node = -1
	rest_chest_available = false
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
	curios = []
	curios_destroyed = []
	curio_state = {}
	curio_max_hp_bonus = 0.0
	curio_node_triggered = -1
	curio_battle_active = false
	curio_battle_snapshot = {}
	curio_shop_node = -1
	curio_shop_offer = []
	curio_shop_bought = []
	curio_shop_spend = 0
	curio_shop_refunded = false
	curio_village_shop_node = -1
	curio_village_triggered = false
	curio_village_farmer = ""
	curio_village_armorer = ""
	notice_log = []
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


func _str_list(arr: Array) -> Array:
	var out: Array = []
	for v in arr:
		out.append(String(v))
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
		"rest_chest_rolled_node": rest_chest_rolled_node,
		"rest_chest_available": rest_chest_available,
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
		"curios": _str_list(curios),
		"curios_destroyed": _str_list(curios_destroyed),
		"curio_state": curio_state,
		"curio_max_hp_bonus": curio_max_hp_bonus,
		"curio_node_triggered": curio_node_triggered,
		"curio_battle_active": curio_battle_active,
		"curio_battle_snapshot": curio_battle_snapshot,
		"curio_shop_node": curio_shop_node,
		"curio_shop_offer": _str_list(curio_shop_offer),
		"curio_shop_bought": _str_list(curio_shop_bought),
		"curio_shop_spend": curio_shop_spend,
		"curio_shop_refunded": curio_shop_refunded,
		"curio_village_shop_node": curio_village_shop_node,
		"curio_village_triggered": curio_village_triggered,
		"curio_village_farmer": curio_village_farmer,
		"curio_village_armorer": curio_village_armorer,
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
	rest_chest_rolled_node = int(d.get("rest_chest_rolled_node", -1))
	rest_chest_available = bool(d.get("rest_chest_available", false))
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
	curios = []
	for id in d.get("curios", []):
		curios.append(StringName(id))
	curios_destroyed = []
	for id in d.get("curios_destroyed", []):
		curios_destroyed.append(StringName(id))
	curio_state = {}
	var raw_cs = d.get("curio_state", {})
	if typeof(raw_cs) == TYPE_DICTIONARY:
		for k in raw_cs.keys():
			curio_state[String(k)] = raw_cs[k]
	curio_max_hp_bonus = float(d.get("curio_max_hp_bonus", 0.0))
	curio_node_triggered = int(d.get("curio_node_triggered", -1))
	curio_battle_active = bool(d.get("curio_battle_active", false))
	var raw_bs = d.get("curio_battle_snapshot", {})
	curio_battle_snapshot = raw_bs if typeof(raw_bs) == TYPE_DICTIONARY else {}
	curio_shop_node = int(d.get("curio_shop_node", -1))
	curio_shop_offer = []
	for id in d.get("curio_shop_offer", []):
		curio_shop_offer.append(StringName(id))
	curio_shop_bought = []
	for id in d.get("curio_shop_bought", []):
		curio_shop_bought.append(StringName(id))
	curio_shop_spend = int(d.get("curio_shop_spend", 0))
	curio_shop_refunded = bool(d.get("curio_shop_refunded", false))
	curio_village_shop_node = int(d.get("curio_village_shop_node", -1))
	curio_village_triggered = bool(d.get("curio_village_triggered", false))
	curio_village_farmer = String(d.get("curio_village_farmer", ""))
	curio_village_armorer = String(d.get("curio_village_armorer", ""))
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


## 每次到达新的休整节点时判定一次：5% 出现小宝箱
func roll_rest_chest() -> void:
	if rest_chest_rolled_node == node_index:
		return
	rest_chest_rolled_node = node_index
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	rest_chest_available = rng.randf() < curio_chest_chance()


# ---------------------------------------------------------------- 奇物逻辑

const FARMER_KEYS := ["carrot_card", "bread_card", "steak_card", "gcarrot_card"]
const ARMORER_KEYS := ["armorer_chainmail", "armorer_iron", "armorer_diamond", "armorer_iron_ingot", "armorer_diamond_gem"]


func has_curio(id: StringName) -> bool:
	return curios.has(id)


func curio_count(id: StringName) -> int:
	var n: int = 0
	for c in curios:
		if c == id:
			n += 1
	return n


func curio_is_destroyed(id: StringName) -> bool:
	return curios_destroyed.has(id)


func curio_counter(id: StringName, key: String) -> int:
	var k: String = String(id)
	if not curio_state.has(k):
		return 0
	return int(curio_state[k].get(key, 0))


func curio_set_counter(id: StringName, key: String, value: int) -> void:
	var k: String = String(id)
	if not curio_state.has(k):
		curio_state[k] = {}
	curio_state[k][key] = value


func curio_add_counter(id: StringName, key: String, delta: int) -> int:
	var n: int = curio_counter(id, key) + delta
	curio_set_counter(id, key, n)
	return n


func base_max_hp() -> float:
	return max(1.0, max_hp - curio_max_hp_bonus)


func curio_enchant_cost(base: int) -> int:
	return int(ceil(float(base) * curio_enchant_price_multiplier()))


func curio_pool_available() -> Array:
	return Curios.available_ids(curios, curios_destroyed, has_curio(&"music_disc_5"))


func curio_pick_random(rng: RandomNumberGenerator) -> StringName:
	return Curios.pick_random(rng, curio_pool_available())


func curio_damage_bonus() -> float:
	var bonus: float = 0.0
	if has_curio(&"emerald_bed"):
		bonus += float(int(floor(float(emerald) / 100.0))) * 0.15
	if has_curio(&"crafter"):
		bonus += float(curio_counter(&"crafter", "cost")) * 0.03
	return bonus


func curio_speed_multiplier() -> float:
	return 1.10 if has_curio(&"copper_boots") else 1.0


func curio_chest_chance() -> float:
	return 0.20 if has_curio(&"buried_treasure_map") else 0.05


func curio_shop_price_multiplier() -> float:
	return 0.75 if has_curio(&"villager_badge_master") else 1.0


func curio_enchant_price_multiplier() -> float:
	return 0.75 if has_curio(&"bookshelf") else 1.0


func curio_regular_consumable_pool() -> Array:
	return Curios.REGULAR_CONSUMABLES.duplicate()


func add_random_regular_consumable(rng: RandomNumberGenerator) -> StringName:
	var id: StringName = Curios.REGULAR_CONSUMABLES[rng.randi_range(0, Curios.REGULAR_CONSUMABLES.size() - 1)]
	add_extra_card(id)
	return id


func notify(text: String, color: Color = Color("ffe07a")) -> void:
	if text == "":
		return
	notice_log.append(text)
	if is_inside_tree():
		var n = get_node_or_null("/root/Notice")
		if n != null and n.has_method("push"):
			n.push(text, color)


func material_display_name(key: String) -> String:
	match key:
		"iron": return "铁锭"
		"diamond": return "钻石"
		"gunpowder": return "火药"
		"carrot": return "胡萝卜"
	return key


func curio_remaining_uses(id: StringName) -> int:
	var d: Dictionary = Curios.def(id)
	if not bool(d.get("destructible", false)):
		return -1
	if curios_destroyed.has(id):
		return 0
	var total: int = int(d.get("uses", 1))
	match id:
		&"piece_of_cake":
			return max(0, total - curio_counter(id, "success"))
		&"copper_bulb", &"lead":
			return max(0, total - curio_counter(id, "battles"))
	return total


func curio_pick_offers(count: int = 3) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var avail: Array = curio_pool_available()
	var out: Array = []
	for i in range(count):
		var id: StringName = Curios.pick_random(rng, avail)
		if id == &"":
			break
		out.append(id)
		avail.erase(id)
	return out


func _curio_random_material(rng: RandomNumberGenerator) -> String:
	var keys: Array = ["iron", "diamond", "gunpowder", "carrot"]
	var k: String = keys[rng.randi_range(0, keys.size() - 1)]
	match k:
		"iron": iron += 1
		"diamond": diamond += 1
		"gunpowder": gunpowder += 1
		"carrot": carrot += 1
	return k


func _curio_remove_extra_at(idx: int) -> void:
	if idx < 0 or idx >= extra_cards.size():
		return
	extra_cards.remove_at(idx)
	var ns: Array = []
	for s in selected_idx:
		var i: int = int(s)
		if i < idx:
			ns.append(i)
		elif i > idx:
			ns.append(i - 1)
	selected_idx = ns


func _curio_remove_effects(id: StringName) -> void:
	var sid: String = String(id)
	match sid:
		"majang":
			var bonus: int = curio_counter(&"majang", "hp")
			if bonus > 0:
				max_hp = max(1.0, max_hp - float(bonus))
				curio_max_hp_bonus = max(0.0, curio_max_hp_bonus - float(bonus))
		"block_of_emerald":
			curio_shop_spend = 0
		"village_hero":
			curio_village_farmer = ""
			curio_village_armorer = ""
	curio_state.erase(sid)


## 失去一个奇物（可以重新获取）；会移除它的持续效果和计数
func lose_curio(id: StringName) -> void:
	var idx: int = curios.find(id)
	if idx < 0:
		return
	curios.remove_at(idx)
	_curio_remove_effects(id)
	notify("失去奇物：%s" % Curios.name_of(id), Color("ff8a8a"))


## 损毁一个奇物（本局不可再获取）；会移除它的持续效果和计数
func destroy_curio(id: StringName) -> void:
	var idx: int = curios.find(id)
	if idx < 0:
		return
	curios.remove_at(idx)
	_curio_remove_effects(id)
	if not curios_destroyed.has(id):
		curios_destroyed.append(id)
	notify("奇物损毁：%s" % Curios.name_of(id), Color("ff8a8a"))


func _curio_trigger_emerald_bed() -> void:
	var got: int = int(ceil(float(emerald) * 0.05))
	emerald += got


func _curio_trigger_cake() -> void:
	if not has_curio(&"piece_of_cake"):
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if rng.randf() < 0.5:
		emerald += 40
		var n: int = curio_add_counter(&"piece_of_cake", "success", 1)
		if n >= 7:
			destroy_curio(&"piece_of_cake")


func _curio_weighted_increment(rng: RandomNumberGenerator) -> int:
	# +1/+2/+3/+4/+5 权重 5/4/3/2/1
	var weights: Array = [5, 4, 3, 2, 1]
	var total: int = 15
	var r: int = rng.randi_range(1, total)
	var acc: int = 0
	for i in range(weights.size()):
		acc += int(weights[i])
		if r <= acc:
			return i + 1
	return 1


func _curio_new_enchant_ids() -> Array:
	var out: Array = []
	var chain: StringName = current_chain()
	for id in Enchants.ENCHANTS.keys():
		var d: Dictionary = Enchants.ENCHANTS[id]
		if not d["chains"].has(chain):
			continue
		if enchants.has(id):
			continue
		var grp: StringName = d.get("group", &"")
		if grp != &"":
			var conflict: bool = false
			for owned in enchants.keys():
				if StringName(owned) != id and Enchants.ENCHANTS[owned].get("group", &"") == grp:
					conflict = true
					break
			if conflict:
				continue
		out.append(id)
	return out


func _curio_upgrade_enchant_ids() -> Array:
	var out: Array = []
	for id in enchants.keys():
		var d: Dictionary = Enchants.ENCHANTS.get(id, {})
		if d.is_empty():
			continue
		if int(enchants[id]) < int(d["max"]):
			out.append(id)
	return out


## 铁砧 / 五音的魔咒奖励。kind = &"anvil" 时随机 +1~+5；kind = &"five" 时新魔咒 1 级 / 已有 +1。
func _curio_grant_enchant(kind: StringName) -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var news: Array = _curio_new_enchant_ids()
	if not news.is_empty():
		var id: StringName = news[rng.randi_range(0, news.size() - 1)]
		var mx: int = int(Enchants.ENCHANTS[id]["max"])
		var inc: int = _curio_weighted_increment(rng) if kind == &"anvil" else 1
		enchants[id] = mini(inc, mx)
		return Enchants.name_of(id, int(enchants[id]))
	var ups: Array = _curio_upgrade_enchant_ids()
	if ups.is_empty():
		return ""
	var uid: StringName = ups[rng.randi_range(0, ups.size() - 1)]
	var mx2: int = int(Enchants.ENCHANTS[uid]["max"])
	var add: int = _curio_weighted_increment(rng) if kind == &"anvil" else 1
	enchants[uid] = mini(int(enchants[uid]) + add, mx2)
	return Enchants.name_of(uid, int(enchants[uid]))


func _curio_trigger_five_rewards(ctx: Dictionary = {}) -> void:
	# 结算顺序：绿宝石 -> 掉落物 -> 消耗牌 -> 魔咒 -> 奇物
	emerald += 100
	notify("五音：获得 100 绿宝石")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var drop_key: String = _curio_random_material(rng)
	notify("五音：获得掉落物：%s" % material_display_name(drop_key))
	var card_id: StringName = add_random_regular_consumable(rng)
	notify("五音：获得消耗牌：%s" % Content.card_name(card_id))
	var enchant_text: String = _curio_grant_enchant(&"five")
	if enchant_text != "":
		notify("五音：获得魔咒：%s" % enchant_text)
	else:
		notify("五音：魔咒已满，无效果", Color("93a3ac"))
	var cid: StringName = Curios.pick_random(rng, curio_pool_available())
	if cid != &"":
		acquire_curio(cid, ctx)
	else:
		notify("五音：没有可获得的奇物", Color("93a3ac"))


func _curio_loss_resource() -> bool:
	var cats: Array = []
	if not curios.is_empty():
		cats.append("curio")
	if iron > 0 or diamond > 0 or gunpowder > 0 or carrot > 0:
		cats.append("drop")
	if emerald > 0:
		cats.append("emerald")
	if not extra_cards.is_empty():
		cats.append("consumable")
	if not enchants.is_empty():
		cats.append("enchant")
	if cats.is_empty():
		notify("唱片碎片：没有可失去的资源", Color("93a3ac"))
		return false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cat: String = cats[rng.randi_range(0, cats.size() - 1)]
	match cat:
		"curio":
			var ci: int = rng.randi_range(0, curios.size() - 1)
			lose_curio(curios[ci])
		"drop":
			var ks: Array = []
			if iron > 0: ks.append("iron")
			if diamond > 0: ks.append("diamond")
			if gunpowder > 0: ks.append("gunpowder")
			if carrot > 0: ks.append("carrot")
			var k: String = ks[rng.randi_range(0, ks.size() - 1)]
			match k:
				"iron": iron -= 1
				"diamond": diamond -= 1
				"gunpowder": gunpowder -= 1
				"carrot": carrot -= 1
			notify("唱片碎片：失去 %s" % material_display_name(k), Color("ff8a8a"))
		"emerald":
			var lost: int = min(50, emerald)
			emerald = max(0, emerald - 50)
			notify("唱片碎片：失去 %d 绿宝石" % lost, Color("ff8a8a"))
		"consumable":
			var ci2: int = rng.randi_range(0, extra_cards.size() - 1)
			var lost_card: StringName = StringName(extra_cards[ci2])
			_curio_remove_extra_at(ci2)
			notify("唱片碎片：失去消耗牌：%s" % Content.card_name(lost_card), Color("ff8a8a"))
		"enchant":
			var ekeys: Array = enchants.keys()
			var eid = ekeys[rng.randi_range(0, ekeys.size() - 1)]
			var old_lv: int = int(enchants[eid])
			enchants[eid] = old_lv - 1
			if int(enchants[eid]) <= 0:
				enchants.erase(eid)
			notify("唱片碎片：失去魔咒 %s（等级 -1）" % Enchants.name_of(eid, old_lv), Color("ff8a8a"))
	return true


func _curio_total_fragments() -> int:
	return curio_count(&"disc_fragment_5") + curio_count(&"disc_copy")


## 唱片碎片结算：随机失去 → 50% 复制碎片 → 检查 5 个 → 五音
func _curio_trigger_disc_fragment(ctx: Dictionary = {}) -> void:
	if not has_curio(&"disc_fragment_5"):
		return
	_curio_loss_resource()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if rng.randf() < 0.5:
		acquire_curio(&"disc_copy")
	if _curio_total_fragments() >= 5:
		# 失去所有唱片碎片与复制碎片
		var lost_orig: int = curio_count(&"disc_fragment_5")
		var lost_copy: int = curio_count(&"disc_copy")
		var parts: Array = []
		if lost_orig > 0:
			parts.append("唱片碎片×%d" % lost_orig)
		if lost_copy > 0:
			parts.append("复制碎片×%d" % lost_copy)
		notify("失去所有：%s" % "、".join(parts), Color("ff8a8a"))
		var keep: Array = []
		for c in curios:
			if c != &"disc_fragment_5" and c != &"disc_copy":
				keep.append(c)
		curios = keep
		# 五音是正常“获得”，会触发五音效果
		acquire_curio(&"music_disc_5", ctx)
		curio_state.erase("disc_fragment_5")


func _curio_after_acquire(id: StringName, ctx: Dictionary = {}) -> void:
	match String(id):
		"emerald_bed":
			_curio_trigger_emerald_bed()
		"crafter":
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			for i in range(3):
				add_random_regular_consumable(rng)
		"majang":
			if not curio_state.has("majang"):
				curio_state["majang"] = {"hp": 0}
		"creeper_cape":
			diamond += 8
		"music_disc_5":
			_curio_trigger_five_rewards(ctx)
		"ruby":
			emerald += emerald
		"anvil":
			var enchant_text: String = _curio_grant_enchant(&"anvil")
			if enchant_text != "":
				notify("获得魔咒：%s" % enchant_text)
		"piece_of_cake":
			_curio_trigger_cake()
		"block_of_emerald":
			curio_shop_spend = 0
		"bottle_enchanting":
			add_xp(8)
		"hay_bale":
			for i in range(3):
				add_extra_card(&"bread_free")
		"disc_fragment_5":
			_curio_trigger_disc_fragment(ctx)
		"village_hero":
			if bool(ctx.get("in_shop", false)):
				trigger_village_hero_shop()


## 获得一个奇物；返回是否成功。ctx 可带 {"in_shop": true}
func acquire_curio(id: StringName, ctx: Dictionary = {}) -> bool:
	if not Curios.has_def(id):
		return false
	if id == &"disc_copy":
		curios.append(id)
		notify("获得奇物：%s" % Curios.name_of(id))
		return true
	if id == &"disc_fragment_5" and has_curio(&"music_disc_5"):
		return false
	if has_curio(id) or curios_destroyed.has(id):
		return false
	curios.append(id)
	notify("获得奇物：%s" % Curios.name_of(id))
	_curio_after_acquire(id, ctx)
	return true


## 每进入一个新节点只结算一次“进入新节点”奇物效果。新获得的奇物同一节点不会再次触发。
func trigger_new_node_curios() -> void:
	if curio_node_triggered == node_index:
		return
	curio_node_triggered = node_index
	var list: Array = curios.duplicate()
	for id in list:
		if not has_curio(id):
			continue
		match id:
			&"emerald_bed":
				_curio_trigger_emerald_bed()
			&"piece_of_cake":
				_curio_trigger_cake()
			&"disc_fragment_5":
				_curio_trigger_disc_fragment()
			&"music_disc_5":
				_curio_trigger_five_rewards()


# ---------------------------------------------------------------- 商店奇物

func _roll_curio_shop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var avail: Array = curio_pool_available()
	var counts: Dictionary = {}
	var r: float = rng.randf()
	if r < 0.10:
		counts = {3: 1, 2: 2, 1: 3}
	elif r < 0.40:
		counts = {3: 0, 2: 2, 1: 3}
	else:
		counts = {3: 0, 2: 2, 1: 2}
	curio_shop_offer = []
	for tier in [3, 2, 1]:
		var n: int = int(counts.get(tier, 0))
		if n <= 0:
			continue
		curio_shop_offer.append_array(Curios.pick_random_tier(rng, avail, tier, n))


func trigger_village_hero_shop() -> void:
	if not has_curio(&"village_hero"):
		return
	if curio_village_shop_node != node_index:
		curio_village_shop_node = node_index
		curio_village_triggered = false
		curio_village_farmer = ""
		curio_village_armorer = ""
	if curio_village_triggered:
		return
	curio_village_triggered = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	curio_village_farmer = String(FARMER_KEYS[rng.randi_range(0, FARMER_KEYS.size() - 1)])
	curio_village_armorer = String(ARMORER_KEYS[rng.randi_range(0, ARMORER_KEYS.size() - 1)])


func begin_shop_curios() -> void:
	if curio_shop_node != node_index:
		curio_shop_node = node_index
		curio_shop_offer = []
		curio_shop_bought = []
		curio_shop_spend = 0
		curio_shop_refunded = false
		curio_village_shop_node = node_index
		curio_village_triggered = false
		curio_village_farmer = ""
		curio_village_armorer = ""
		_roll_curio_shop()
	elif curio_shop_offer.is_empty():
		_roll_curio_shop()
	if has_curio(&"village_hero"):
		trigger_village_hero_shop()


## 记录本商店区域内、获得宝石返利之后的实际消费；返回是否触发了返利
func curio_shop_add_spend(amount: int) -> bool:
	if amount <= 0:
		return false
	curio_shop_spend += amount
	if has_curio(&"block_of_emerald") and not curio_shop_refunded and curio_shop_spend >= 400:
		emerald += 200
		curio_shop_refunded = true
		return true
	return false


# ---------------------------------------------------------------- 战斗奇物快照

func _curio_lead_target_index(rng: RandomNumberGenerator) -> int:
	var cand: Array = []
	for i in range(last_enemies.size()):
		var eid: StringName = StringName(last_enemies[i])
		if eid == &"llama":
			continue
		var data = Content.enemy(eid)
		if data != null and not data.is_boss:
			cand.append(i)
	if cand.is_empty():
		return -1
	return int(cand[rng.randi_range(0, cand.size() - 1)])


## 进入战斗时建立奇物快照。失败重试或返回主菜单继续时复用这个快照。
func prepare_battle_curios() -> void:
	if curio_battle_active and not curio_battle_snapshot.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var snap: Dictionary = {}
	snap["mahjong_gain"] = 1 if (has_curio(&"majang") and curio_counter(&"majang", "hp") < 5) else 0
	snap["temp_cards"] = ["enchanted_apple"] if has_curio(&"majang") else []
	snap["stew"] = []
	if has_curio(&"suspicious_stew"):
		var pos: Array = [&"strength", &"haste", &"resistance"]
		var a: int = rng.randi_range(0, pos.size() - 1)
		var b: int = rng.randi_range(0, pos.size() - 2)
		if b >= a:
			b += 1
		snap["stew"] = [
			{"id": String(pos[a]), "level": 1, "turns": 2},
			{"id": String(pos[b]), "level": 1, "turns": 2},
		]
	snap["copper_bulb"] = has_curio(&"copper_bulb")
	snap["flint"] = has_curio(&"flint_and_steel")
	snap["cat"] = has_curio(&"music_disc_cat")
	snap["lead"] = has_curio(&"lead")
	snap["lead_index"] = _curio_lead_target_index(rng) if snap["lead"] else -1
	snap["speed_mult"] = curio_speed_multiplier()
	snap["damage_bonus"] = curio_damage_bonus()
	snap["crafter"] = has_curio(&"crafter")
	snap["respawn_anchor"] = has_curio(&"respawn_anchor")
	snap["selected_idx"] = selected_idx.duplicate()
	curio_battle_snapshot = snap
	curio_battle_active = true
	save_run()


func clear_battle_curio_snapshot() -> void:
	curio_battle_active = false
	curio_battle_snapshot = {}


## 战斗胜利时提交战斗内奇物的成长/消耗/损毁。cost 为本场打出的消耗牌数；cat_used 为小猫唱片是否实际生效。
func commit_battle_curios(cost: int, cat_used: bool) -> void:
	if not curio_battle_active:
		return
	var snap: Dictionary = curio_battle_snapshot
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# 牛爷爷：增伤累计 + 补充常规消耗牌
	if bool(snap.get("crafter", false)) and has_curio(&"crafter"):
		curio_add_counter(&"crafter", "cost", cost)
		for i in range(mini(3, cost)):
			add_random_regular_consumable(rng)
	# 麻将：生命上限成长
	if int(snap.get("mahjong_gain", 0)) > 0 and has_curio(&"majang"):
		var gain: int = int(snap["mahjong_gain"])
		max_hp += float(gain)
		curio_max_hp_bonus += float(gain)
		curio_add_counter(&"majang", "hp", gain)
	# 铜光焕发：计数、损毁
	if bool(snap.get("copper_bulb", false)) and has_curio(&"copper_bulb"):
		var cb: int = curio_add_counter(&"copper_bulb", "battles", 1)
		if cb >= 3:
			destroy_curio(&"copper_bulb")
	# 谜之炖菜：触发即损毁
	if not Array(snap.get("stew", [])).is_empty() and has_curio(&"suspicious_stew"):
		destroy_curio(&"suspicious_stew")
	# 流浪拴绳：每次胜利计 1 次
	if bool(snap.get("lead", false)) and has_curio(&"lead"):
		var lc: int = curio_add_counter(&"lead", "battles", 1)
		if lc >= 2:
			destroy_curio(&"lead")
	# 小猫唱片：本场实际挡过一次爆炸
	if bool(snap.get("cat", false)) and cat_used and has_curio(&"music_disc_cat"):
		destroy_curio(&"music_disc_cat")
	clear_battle_curio_snapshot()


## 新开局三选一奖励：emerald / materials / curio
## 奖励在起始节点内获得；因此起始节点的“进入新节点”奇物效果不再重复触发。
func grant_start_reward(kind: StringName, chosen_curio: StringName = &"") -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	match String(kind):
		"emerald":
			emerald += 100
			notify("开局奖励：获得 100 绿宝石")
		"materials":
			var before: Dictionary = {"iron": iron, "diamond": diamond, "gunpowder": gunpowder, "carrot": carrot}
			for i in range(3):
				_curio_random_material(rng)
			var parts: Array = []
			if iron > int(before["iron"]):
				parts.append("%d 铁锭" % (iron - int(before["iron"])))
			if diamond > int(before["diamond"]):
				parts.append("%d 钻石" % (diamond - int(before["diamond"])))
			if gunpowder > int(before["gunpowder"]):
				parts.append("%d 火药" % (gunpowder - int(before["gunpowder"])))
			if carrot > int(before["carrot"]):
				parts.append("%d 胡萝卜" % (carrot - int(before["carrot"])))
			notify("开局奖励：获得 " + "、".join(parts))
		"curio":
			var cid: StringName = chosen_curio
			if cid == &"" or not curio_pool_available().has(cid):
				cid = curio_pick_random(rng)
			if cid != &"":
				acquire_curio(cid)
			else:
				notify("开局奖励：没有可获得的奇物", Color("93a3ac"))
	# 起始节点视为已经进入；开局奇物只触发“获得时”效果，不再触发一次“进入新节点”
	curio_node_triggered = node_index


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
