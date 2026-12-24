##westkun114514
extends RefCounted
## 战斗核心（纯逻辑，不依赖任何节点）。
##
## 设计依据：DESIGN.md 第 2 节（行动值）、第 3 节（伤害模型）、第 5 节（卡牌）、
## 第 5.5 节（洗牌补牌）、第 6 节（敌人）。
##
## 时间模型：每个单位记录「下一次行动的绝对时间」next_action_time（单位：行动值），
## 行动后 += 10000 / speed。这与「行动条 0→10000」完全等价，但不用逐帧推进。
##
## 用法：
##   var b = BattleCore.new()
##   b.setup(&"wood_sword", [&"zombie", &"zombie"], 20.0)
##   var result = b.run()

const _Card = preload("res://src/data/card_data.gd")
const Content = preload("res://src/data/content.gd")
const Enchants = preload("res://src/data/enchants.gd")
const _Combatant = preload("res://src/core/combatant.gd")

const AV_BASE := 10000.0
const HAND_LIMIT := 10
const DRAW_PER_ACTION := 5
const ENERGY_PER_ACTION := 3
const RESHUFFLE_MIN := 15
const RESHUFFLE_ADD := 5
const ENEMY_CAP := 5
## 中毒：每 50 行动值造成 1 点伤害
const POISON_AV := 50.0

## 击杀掉落经验
const XP_MIN := 1
const XP_MAX := 3
const XP_CHANCE := 1.0

## 击杀掉落绿宝石
const EMERALD_MIN := 10
const EMERALD_MAX := 20
const EMERALD_CHANCE := 1.0

## 每种状态的最高等级
const STATUS_MAX_LEVEL := {
	&"poison": 3,
	&"strength": 3,
	&"haste": 5,
	&"resistance": 4,
	&"burn": 1,
}

## 着火：每回合开始时固定造成 2 点伤害（盔甲不减免）
const BURN_DAMAGE := 2.0

## 难度倍率：怪物攻击力与生命值
var enemy_scale: float = 1.0

## 奇物增伤乘区（原伤 -> 力量 -> 魔咒 -> 奇物 -> 护甲 -> 抗性）
var curio_damage_bonus: float = 0.0
## 小猫唱片：本场是否可用（触发后置 false）/ 是否已实际触发
var curio_cat_available: bool = false
var curio_cat_used: bool = false
## 不应用难度倍率的敌人下标（流浪拴绳替换的羊驼）
var _unscaled_indices: Array = []
## 重生锚：是否有可用次数 / 本场是否已触发
var curio_respawn_anchor_available: bool = false
var curio_respawn_anchor_used: bool = false

var rng := RandomNumberGenerator.new()

## 掉落/经济专用 RNG。和战斗 RNG 分开，避免以后调整掉落时
## 把整个战斗的随机序列挤歪（模拟器的可比性靠这个保证）。
var loot_rng := RandomNumberGenerator.new()

var player = null
var enemies: Array = []

var deck: Array = []
var draw_pile: Array = []
var discard_pile: Array = []
var hand: Array = []

var energy: int = 0
var time_now: float = 0.0
var player_actions: int = 0

## LIMITED 牌本场是否已用过
var limited_used: Dictionary = {}

## 本场被消耗掉的牌（Consumable），战斗结束后要从本局牌组里永久删掉
var consumed_cards: Array = []

## 上一次敌人行动用的技能名（界面据此决定要不要播扑击动画）
var last_skill: String = ""

## 本场战斗掉落的绿宝石数量
var gems_earned: int = 0

## 本场战斗获得的经验
var xp_earned: int = 0

## 每回合抽牌数 / 能量上限（等级会加成）
var draw_count: int = DRAW_PER_ACTION
var max_energy: int = ENERGY_PER_ACTION

## 玩家身上的魔咒：{&"sharpness": 3}
var enchants: Dictionary = {}

## 统计
var stats := {
	"cards_played": 0,
	"damage_taken": 0.0,
	"summons": 0,
}

var verbose := false
var _uid_counter: int = 1

## 同名怪物的编号计数：{"僵尸": 2} 表示已经出现过 2 只
var _name_counters: Dictionary = {}


# ---------------------------------------------------------------- 初始化

func setup(
	p_weapon_id: StringName,
	enemy_ids: Array,
	p_max_hp: float = 20.0,
	extra_cards: Array = [],
	seed_value: int = 0,
	p_pre_battle_shield: float = 0.0,
	p_enchants: Dictionary = {},
	p_level: int = 0,
	p_armor: float = 0.0,
	p_enemy_scale: float = 1.0,
	p_curio_speed: float = 1.0,
	p_curio_damage: float = 0.0,
	p_unscaled_indices: Array = []
) -> void:
	enemy_scale = p_enemy_scale
	curio_damage_bonus = p_curio_damage
	_unscaled_indices = p_unscaled_indices.duplicate()
	enchants = p_enchants
	# 1 级：每次抽牌 +1；3 级：每回合 4 费
	draw_count = DRAW_PER_ACTION + (1 if p_level >= 1 else 0)
	max_energy = ENERGY_PER_ACTION + (1 if p_level >= 3 else 0)
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	loot_rng.seed = rng.seed * 7919 + 17

	player = _Combatant.new()
	player.uid = 0
	player.is_player = true
	player.display_name = "玩家"
	player.max_hp = p_max_hp
	player.hp = p_max_hp
	player.armor = clamp(p_armor, 0.0, 100.0)
	player.weapon = Content.weapon(p_weapon_id)
	# 效率：每级速度 +5%
	player.base_speed = player.weapon.speed * (1.0 + 0.05 * float(int(enchants.get(&"efficiency", 0)))) * p_curio_speed
	player.recalc_speed()
	player.next_action_time = player.action_value()
	if p_pre_battle_shield > 0.0:
		# 铁甲片：持续到你第 2 次行动开始（DESIGN.md 7.4）
		player.add_shield(p_pre_battle_shield, player.action_value() * 2.0, "pre_battle")

	enemies.clear()
	var n_enemies: int = enemy_ids.size()
	var start_slot: int = max(0, (ENEMY_CAP - n_enemies) / 2)
	var slot_i := 0
	for id in enemy_ids:
		enemies.append(_make_enemy(id, rng.randf_range(0.0, 1.0), start_slot + slot_i, not _unscaled_indices.has(slot_i)))
		slot_i += 1

	# 超级蜘蛛自带力量 1 / 迅捷 1 / 抗性提升 1，持续 99 次自身行动
	for e in enemies:
		if e.enemy_data != null and e.enemy_data.boss_kind == &"super_spider":
			apply_status(e, &"strength", 99, 1)
			apply_status(e, &"haste", 99, 1)
			apply_status(e, &"resistance", 99, 1)

	deck.clear()
	for id in Content.STARTING_DECK:
		deck.append(Content.card(id))
	for c in extra_cards:
		if c != null:
			deck.append(c)

	# 首领战：牌堆中免费加入 1 张火把
	for e in enemies:
		if e.is_boss:
			deck.append(Content.card(&"torch"))
			break

	draw_pile = deck.duplicate()
	_shuffle(draw_pile)
	discard_pile.clear()
	hand.clear()


## 找一个没被占用的站位
func _free_slot() -> int:
	var used := {}
	for e in _alive_enemies():
		used[e.slot] = true
	for i in range(ENEMY_CAP):
		if not used.has(i):
			return i
	return 0


func _make_enemy(id: StringName, roll: float, p_slot: int = -1, p_scaled: bool = true):
	# 僵尸生成：90% 普通 / 5% 铁剑僵尸 / 5% 小僵尸
	if id == &"zombie":
		var variant: float = rng.randf()
		if variant < 0.05:
			id = &"zombie_sword"
		elif variant < 0.10:
			id = &"baby_zombie"
	var data = Content.enemy(id)
	var e = _Combatant.new()
	e.uid = _uid_counter
	_uid_counter += 1
	# 同名怪物编号：僵尸1、僵尸2……刷怪笼召唤的接着往下排
	var base_name: String = data.display_name
	var n: int = int(_name_counters.get(base_name, 0)) + 1
	_name_counters[base_name] = n
	e.display_name = "%s%d" % [base_name, n]
	var base_hp: float = float(rng.randi_range(int(data.hp_min), int(data.hp_max))) if data.hp_max > 0.0 else data.max_hp
	e.max_hp = base_hp * (enemy_scale if p_scaled else 1.0)
	e.hp = e.max_hp
	e.attack_flat = data.attack * (enemy_scale if p_scaled else 1.0)
	e.base_speed = rng.randf_range(data.speed_min, data.speed_max)
	e.recalc_speed()
	e.next_action_time = e.action_value()
	e.enemy_data = data
	e.armor = clamp(data.armor_value, 0.0, 100.0)
	e.self_destruct = data.self_destruct
	e.is_boss = data.is_boss
	e.summon_min = data.summon_min
	e.summon_max = data.summon_max
	e.slot = p_slot if p_slot >= 0 else _free_slot()
	# 蜘蛛 / 洞穴蜘蛛：6% 概率随机带一个 1 级状态，持续 9 次自身行动
	if (id == &"spider" or id == &"cave_spider") and rng.randf() < 0.06:
		var pick: int = rng.randi_range(0, 2)
		apply_status(e, [&"strength", &"haste", &"resistance"][pick], 9, 1)

	if data.shield_chance > 0.0 and roll < data.shield_chance:
		e.add_shield(data.shield_value, INF, "enemy")
	return e


# ---------------------------------------------------------------- 主循环
#
# 两套驱动方式共用同一份逻辑：
#   · 模拟器     —— start() 之后反复 _ai_play() + end_player_turn()（见 run()）
#   · 战斗界面   —— start()，等到 is_player_turn() 后随意 play_card()，
#                   玩家点「结束行动」时调 end_player_turn()

enum Phase { PLAYER, ENEMY, FINISHED }

var phase: int = Phase.ENEMY

## 事件队列：表现层每帧取走并清空，用来播飘字 / 粒子
var events: Array = []


func emit(type: String, data: Dictionary = {}) -> void:
	events.append({"type": type, "data": data})


func drain_events() -> Array:
	var out := events
	events = []
	return out


## 模拟器入口：用基准 AI 一路打完
func run() -> Dictionary:
	start()
	var guard := 0
	while phase != Phase.FINISHED and guard < 20000:
		guard += 1
		if phase == Phase.PLAYER:
			_ai_play()
			end_player_turn()
		else:
			step()
	if phase != Phase.FINISHED:
		push_error("战斗循环超过上限，可能死循环")
		phase = Phase.FINISHED
	return _result(is_player_win())


func start() -> void:
	phase = Phase.ENEMY


## 推进一个单位行动。界面靠它一格一格地播，模拟器则循环调用。
## 返回 {"type": "enemy" | "enemy_then_end" | "player_turn" | "finished", "uid": int}
func step() -> Dictionary:
	if phase == Phase.FINISHED:
		return {"type": "finished"}
	if phase == Phase.PLAYER:
		return {"type": "player_turn"}

	if not player.is_alive() or _alive_enemies().is_empty():
		_check_finish()
		return {"type": "finished"}

	var actor = _next_actor()
	if actor == null:
		_check_finish()
		return {"type": "finished"}

	time_now = actor.next_action_time
	_expire(actor)
	_settle_statuses(actor)

	if actor.is_player:
		if not player.is_alive():
			_check_finish()
			return {"type": "finished"}
		_begin_player_turn()
		return {"type": "player_turn"}

	# 被毒死的怪不再行动
	if not actor.is_alive():
		_check_finish()
		if phase == Phase.FINISHED:
			return {"type": "enemy_then_end", "uid": actor.uid, "skill": last_skill}
		return {"type": "enemy", "uid": actor.uid, "skill": last_skill}

	_take_enemy_turn(actor)
	if actor.is_alive():
		_end_turn_statuses(actor)
	_check_finish()
	if phase == Phase.FINISHED:
		return {"type": "enemy_then_end", "uid": actor.uid, "skill": last_skill}
	return {"type": "enemy", "uid": actor.uid, "skill": last_skill}


func is_player_turn() -> bool:
	return phase == Phase.PLAYER


func is_finished() -> bool:
	return phase == Phase.FINISHED


func is_player_win() -> bool:
	return player.is_alive() and _alive_enemies().is_empty()


## 给界面用的公开接口
func alive_enemies() -> Array:
	return _alive_enemies()


func find_enemy(uid: int):
	for e in enemies:
		if e.uid == uid:
			return e
	return null


## 玩家点了「结束行动」——只推进时间，敌人由 step() 逐个结算
func end_player_turn() -> void:
	if phase != Phase.PLAYER:
		return
	_end_turn_statuses(player)
	player.next_action_time += player.action_value()
	phase = Phase.ENEMY


## 界面出牌入口。成功返回 true。
func play_card(card, target = null) -> bool:
	if phase != Phase.PLAYER:
		return false
	if not _is_usable(card):
		return false
	_play_card(card, target)
	_check_finish()
	return true


func _trigger_respawn_anchor() -> void:
	curio_respawn_anchor_available = false
	curio_respawn_anchor_used = true
	player.alive = true
	player.hp = max(1.0, min(player.max_hp, 1.0))
	# “视作本次战斗胜利”：清空剩余敌人并照常结算击杀奖励
	for e in enemies:
		if e.is_alive():
			e.hp = 0.0
			e.alive = false
			_on_enemy_death(e)
	emit("curio_respawn_anchor", {})


func _check_finish() -> void:
	if not player.is_alive() and curio_respawn_anchor_available and not _alive_enemies().is_empty():
		_trigger_respawn_anchor()
	if not player.is_alive() or _alive_enemies().is_empty():
		if phase != Phase.FINISHED:
			phase = Phase.FINISHED
			emit("battle_end", {"win": is_player_win()})


func _tick_start_round_statuses(unit) -> void:
	# 战斗开始时施加的正面状态：不随第一次行动结束扣层，
	# 而在之后的每个玩家回合开始时扣 1 层，从而覆盖 2 个完整的“玩家+敌方”回合。
	if unit.statuses.is_empty():
		return
	var keep: Array = []
	for s in unit.statuses:
		if not bool(s.get("start_round", false)):
			keep.append(s)
			continue
		s["turns"] = int(s["turns"]) - 1
		if int(s["turns"]) > 0:
			keep.append(s)
		else:
			emit("status_remove", {"uid": unit.uid, "id": s["id"]})
	unit.statuses = keep
	unit.recalc_speed()


func _begin_player_turn() -> void:
	player_actions += 1
	if player_actions >= 2:
		_tick_start_round_statuses(player)

	# 1. 弃掉全部手牌
	for c in hand:
		discard_pile.append(c)
	hand.clear()

	# 2. 抽 5 张（护盾过期已在 _expire 里处理）
	_draw(draw_count)

	# 3. 体力回满
	energy = max_energy

	phase = Phase.PLAYER
	emit("player_turn", {"index": player_actions})


## 预测接下来的出手顺序，给右侧行动条用
func project_turn_order(count: int) -> Array:
	var sim: Array = []
	if player.is_alive():
		var ptime: float = player.next_action_time
		if phase == Phase.PLAYER:
			ptime += player.action_value()
		sim.append({"ref": player, "time": ptime})
	for e in _alive_enemies():
		sim.append({"ref": e, "time": e.next_action_time})

	var out: Array = []
	var guard := 0
	while out.size() < count and not sim.is_empty() and guard < 200:
		guard += 1
		sim.sort_custom(func(a, b): return a["time"] < b["time"])
		var head = sim[0]
		out.append({
			"ref": head["ref"],
			"time": head["time"],
			"uid": head["ref"].uid,
			"is_player": head["ref"].is_player,
			"name": head["ref"].display_name,
		})
		head["time"] += head["ref"].action_value()
	return out


## 本回合预计要挨的伤害，给界面提示用
func projected_incoming() -> float:
	return _projected_incoming()


func _result(win: bool) -> Dictionary:
	return {
		"win": win,
		"hp": max(player.hp, 0.0),
		"max_hp": player.max_hp,
		"turns": player_actions,
		"av": time_now,
		"damage_taken": stats["damage_taken"],
		"cards_played": stats["cards_played"],
	}


func _next_actor():
	var best = null
	var best_t := INF
	if player.is_alive() and player.next_action_time < best_t:
		best = player
		best_t = player.next_action_time
	for e in enemies:
		if e.is_alive() and e.next_action_time < best_t:
			best = e
			best_t = e.next_action_time
	return best


func _alive_enemies() -> Array:
	var out: Array = []
	for e in enemies:
		if e.is_alive():
			out.append(e)
	return out


func _expire(actor) -> void:
	actor.expire_shields(time_now)
	if actor.atk_buff != 0.0 and actor.atk_buff_expiry <= time_now:
		actor.atk_buff = 0.0
		actor.atk_buff_expiry = INF


# ---------------------------------------------------------------- 抽牌

func _draw(n: int) -> void:
	for i in range(n):
		if hand.size() >= HAND_LIMIT:
			return
		if draw_pile.is_empty():
			_reshuffle()
		if draw_pile.is_empty():
			return
		hand.append(draw_pile.pop_back())


func _reshuffle() -> void:
	if discard_pile.is_empty():
		return
	for c in discard_pile:
		draw_pile.append(c)
	discard_pile.clear()
	_shuffle(draw_pile)
	# DESIGN.md 5.5：洗牌后不足 15 张，补 5 张普通牌
	if draw_pile.size() < RESHUFFLE_MIN:
		for i in range(RESHUFFLE_ADD):
			draw_pile.append(Content.random_normal_card(rng))


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


# ---------------------------------------------------------------- 出牌

func _is_usable(card) -> bool:
	if card.cost > energy:
		return false
	if card.kind == _Card.Kind.LIMITED and limited_used.has(card.id):
		return false
	return true


func _play_card(card, target = null) -> void:
	if not _is_usable(card):
		return
	energy -= card.cost
	hand.erase(card)
	stats["cards_played"] += 1

	match card.effect:
		_Card.Effect.ATTACK:
			_do_attack(card, target)
		_Card.Effect.BLOCK:
			_gain_shield(player, card.amount, time_now + player.action_value())
		_Card.Effect.DRAW:
			_draw(int(card.amount))
		_Card.Effect.HEAL:
			_heal_player(card.amount)
		_Card.Effect.ROTTEN:
			_heal_player(card.amount)
			var old_max: float = player.max_hp
			player.max_hp = max(1.0, player.max_hp - card.max_hp_cost)
			player.hp = min(player.hp, player.max_hp)
			var lost: float = old_max - player.max_hp
			if lost > 0.0:
				# 腐肉的生命上限惩罚是永久跨战斗的，交给界面同步回 RunState
				emit("permanent_max_hp_lost", {"amount": lost})
		_Card.Effect.AOE:
			# 3 号位（下标 2）播爆炸特效
			emit("tnt", {"slot": 2})
			for e in _alive_enemies():
				_deal_to_enemy(e, card.amount, false)
		_Card.Effect.DELAY:
			if target != null and target.is_alive():
				target.next_action_time += card.amount * target.action_value()
		_Card.Effect.APPLE:
			_heal_player(card.amount)
			_gain_shield(player, card.amount2, time_now + player.action_value() * 2.0)
		_Card.Effect.APPLE_ENCHANTED:
			_heal_player(card.amount)
			_gain_shield(player, card.amount2, time_now + player.action_value() * 3.0, "enchanted_apple")
			apply_status(player, &"resistance", 3, 1)
		_Card.Effect.POISON:
			if target != null and target.is_alive():
				apply_status(target, &"poison", int(card.amount), int(card.amount2))
		_Card.Effect.CLEANSE:
			player.statuses.clear()
			emit("status_cleanse", {"uid": 0})
		_Card.Effect.TORCH:
			if target != null and target.is_alive():
				if target.is_boss:
					target.next_summon_penalty += 1
					emit("torch", {"uid": target.uid, "text": "下次召唤 -1"})
				else:
					target.next_attack_mult = min(target.next_attack_mult, 0.5)
					emit("torch", {"uid": target.uid, "text": "下次攻击 -50%"})

	# 牌的归属：限定牌回弃牌堆（每场限 1 次），消耗牌永久移除
	if card.kind == _Card.Kind.LIMITED:
		limited_used[card.id] = true
		# 本场不再抽到（不进弃牌堆），下一场战斗会重新回到牌组
		deck.erase(card)
	elif card.kind == _Card.Kind.CONSUMABLE:
		deck.erase(card)
		consumed_cards.append(card.id)
	else:
		discard_pile.append(card)


func _do_attack(card, target) -> void:
	if target == null or not target.is_alive():
		target = _lowest_hp_enemy()
	if target == null:
		return

	var mult: float = card.multiplier
	if card.id == &"jump_slash":
		mult += player.weapon.jump_slash_bonus

	var dmg: float = _attack_damage(target, mult)

	# 横扫候选要在主目标挨打之前算出来——否则主目标被打死就找不到"相邻"了。
	# 判定按「存活敌人按站位排序后的左右邻居」，所以中间空了会自动跳过空气。
	var cleave_targets: Array = []
	if card.cleave and cleave_ratio() > 0.0:
		var ordered: Array = _alive_enemies()
		ordered.sort_custom(func(a, b): return a.slot < b.slot)
		var idx: int = ordered.find(target)
		if idx >= 0:
			for offset in [-1, 1]:
				var j: int = idx + offset
				if j >= 0 and j < ordered.size():
					cleave_targets.append(ordered[j])

	# 主目标扣盾前的最终伤害（含力量/魔咒/奇物、护甲、抗性），横扫按它的比例分出去
	var main_final: float = _incoming_damage(target, dmg)
	var overkill := _deal_to_enemy(target, dmg, player.weapon.ignore_shield)

	for e in cleave_targets:
		if e.is_alive():
			# 横扫伤害不吃相邻目标的护甲/抗性，但会被其护盾吸收
			_deal_to_enemy(e, main_final * cleave_ratio(), player.weapon.ignore_shield, false, false)

	# 火焰附加：攻击目标与横扫目标都挂上着火
	var fire_rank: int = int(enchants.get(&"fire_aspect", 0))
	if fire_rank > 0:
		if target.is_alive():
			apply_status(target, &"burn", fire_rank, 1)
		for e in cleave_targets:
			if e.is_alive():
				apply_status(e, &"burn", fire_rank, 1)

	# 斧头顺劈：打穿目标后，按比例把多余伤害砸向血最少的另一个敌人（只跳一次）
	var carry_ratio := float(Content.flags.get("axe_overkill", 0.0))
	if carry_ratio > 0.0 and player.weapon.chain == &"axe" and overkill > 0.0:
		var nxt = _lowest_hp_enemy()
		if nxt != null:
			_deal_to_enemy(nxt, overkill * carry_ratio, player.weapon.ignore_shield)


func _lowest_hp_enemy():
	var best = null
	for e in _alive_enemies():
		if best == null or e.hp < best.hp:
			best = e
	return best


# ---------------------------------------------------------------- 状态效果

## 施加状态。同 id 只刷新持续次数，不叠加、也不重置累积起点。
func apply_status(unit, id: StringName, turns: int, level: int = 1, additive: bool = false, battle_start: bool = false) -> void:
	# 蜘蛛系（蜘蛛 / 洞穴蜘蛛 / 超级蜘蛛）免疫中毒
	if id == &"poison" and unit.enemy_data != null and unit.enemy_data.id in Enchants.ARTHROPOD:
		return
	var max_lv: int = int(STATUS_MAX_LEVEL.get(id, 1))
	level = clampi(level, 1, max_lv)
	for s in unit.statuses:
		if s["id"] == id:
			# additive：在原有回合数上累加，而不是覆盖
			s["turns"] = int(s["turns"]) + turns if additive else turns
			# 同级或更低级的施加不会把等级顶下去
			s["level"] = maxi(int(s["level"]), level)
			# 战斗开始时施加的正面状态按“完整回合”计，覆盖/刷新时保留这个标记
			if battle_start:
				s["start_round"] = true
			unit.recalc_speed()
			emit("status_refresh", {"uid": unit.uid, "id": id})
			return
	var ns: Dictionary = {"id": id, "turns": turns, "level": level, "last_settle": time_now}
	if battle_start:
		ns["start_round"] = true
	unit.statuses.append(ns)
	unit.recalc_speed()
	emit("status_add", {"uid": unit.uid, "id": id})


## 持有者回合开始：结算持续伤害（回合数在回合结束时才扣）
func _settle_statuses(unit) -> void:
	if unit.statuses.is_empty():
		return
	for s in unit.statuses:
		var elapsed: float = time_now - float(s["last_settle"])
		if s["id"] == &"poison" and elapsed > 0.0:
			# 1 级 50 / 2 级 25 / 3 级 12.5 行动值换 1 点伤害
			var interval: float = POISON_AV / pow(2.0, float(int(s["level"]) - 1))
			_poison_damage(unit, _with_resistance(unit, elapsed / interval))
		elif s["id"] == &"burn":
			_burn_damage(unit, _with_resistance(unit, BURN_DAMAGE))
		s["last_settle"] = time_now


## 持有者回合结束：状态回合数 -1，归零则移除
func _end_turn_statuses(unit) -> void:
	if unit.statuses.is_empty():
		return
	var keep: Array = []
	for s in unit.statuses:
		if bool(s.get("start_round", false)):
			keep.append(s)
			continue
		s["turns"] = int(s["turns"]) - 1
		if int(s["turns"]) > 0:
			keep.append(s)
		else:
			emit("status_remove", {"uid": unit.uid, "id": s["id"]})
	unit.statuses = keep
	unit.recalc_speed()


func _poison_damage(unit, dmg: float) -> void:
	if dmg <= 0.0:
		return
	if unit.is_player:
		# 中毒不会把玩家打死，最低留 1 点；已经低于 1 血时不回血
		var nh: float = max(min(unit.hp, 1.0), unit.hp - dmg)
		var real: float = unit.hp - nh
		unit.hp = nh
		emit("poison_tick", {"uid": 0, "amount": real})
	else:
		var before: float = unit.hp
		unit.hp -= dmg
		unit.damage_taken += dmg
		emit("poison_tick", {"uid": unit.uid, "amount": before - max(unit.hp, 0.0)})
		if unit.hp <= 0.0:
			unit.hp = 0.0
			unit.alive = false
			_on_enemy_death(unit)


## 着火伤害：固定 2 点，盔甲不减免，但受抗性提升影响（状态直伤）
func _burn_damage(unit, dmg: float) -> void:
	if dmg <= 0.0 or not unit.is_alive():
		return
	if unit.is_player:
		var nh: float = max(0.0, unit.hp - dmg)
		var real: float = unit.hp - nh
		unit.hp = nh
		emit("burn_tick", {"uid": 0, "amount": real})
		if unit.hp <= 0.0:
			unit.hp = 0.0
			unit.alive = false
	else:
		var before: float = unit.hp
		unit.hp -= dmg
		unit.damage_taken += dmg
		emit("burn_tick", {"uid": unit.uid, "amount": before - max(unit.hp, 0.0)})
		if unit.hp <= 0.0:
			unit.hp = 0.0
			unit.alive = false
			_on_enemy_death(unit)


# ---------------------------------------------------------------- 力量 / 抗性

## 力量：每级把伤害变成「上一级 × 1.3 + 1」
func _with_strength(unit, dmg: float) -> float:
	var lv: int = unit.status_level(&"strength")
	var d: float = dmg
	for i in range(lv):
		d = d * 1.3 + 1.0
	return d


## 护甲值减伤：玩家每点 0.4%，怪物每点 0.8%，最多按 100 护甲值计算
func _armor_factor(unit) -> float:
	var a: float = clamp(unit.armor, 0.0, 100.0)
	var rate: float = 0.004 if unit.is_player else 0.008
	return clamp(1.0 - a * rate, 0.0, 1.0)


## 抗性提升：每级减伤 20%
func _with_resistance(unit, dmg: float) -> float:
	var lv: int = unit.status_level(&"resistance")
	if lv <= 0:
		return dmg
	return dmg * max(0.0, 1.0 - 0.2 * float(lv))


# ---------------------------------------------------------------- 附魔

## 魔咒对某个目标的额外伤害（锋利 / 亡灵杀手 / 节肢杀手）
func _enchant_damage(target) -> float:
	var bonus := 0.5 * float(int(enchants.get(&"sharpness", 0)))
	if target != null and target.enemy_data != null:
		var eid: StringName = target.enemy_data.id
		if eid in Enchants.UNDEAD:
			bonus += 1.00 * float(int(enchants.get(&"smite", 0)))
		if eid in Enchants.ARTHROPOD:
			bonus += 1.00 * float(int(enchants.get(&"bane", 0)))
	return bonus


## 一次攻击对某目标的伤害（玩家 buff -> 魔咒），怪物抗性在 _deal_to_enemy 里结算
func _attack_damage(target, mult: float) -> float:
	var d: float = _with_strength(player, player.weapon.damage * mult)
	d += _enchant_damage(target)
	# 奇物增伤：在力量/魔咒之后、护甲/抗性之前，单独乘区
	d *= (1.0 + curio_damage_bonus)
	return d


## 横扫倍率（含横扫之刃）
func cleave_ratio() -> float:
	var base: float = player.weapon.cleave_ratio
	if base <= 0.0:
		return 0.0
	return base + 0.15 * float(int(enchants.get(&"sweeping", 0)))


# ---------------------------------------------------------------- 伤害结算

func _gain_shield(unit, amount: float, expiry: float, kind: String = "") -> void:
	# 不同来源分别计时，由 Combatant 的护盾条目管理
	unit.add_shield(amount, expiry, kind)


## 怪物死亡的统一出口：发死亡事件 + 掷绿宝石
func _on_enemy_death(e) -> void:
	emit("enemy_died", {"uid": e.uid})
	# 羊驼这类不掉东西
	if e.enemy_data != null and e.enemy_data.no_drop:
		return
	# 每击杀一只必定掉 10~20 绿宝石
	var n: int = loot_rng.randi_range(EMERALD_MIN, EMERALD_MAX)
	gems_earned += n
	emit("emerald", {"uid": e.uid, "amount": n})
	# 每击杀一只必定掉 1~3 经验
	var xp: int = loot_rng.randi_range(XP_MIN, XP_MAX)
	xp_earned += xp
	emit("xp", {"uid": e.uid, "amount": xp})


func _heal_player(amount: float) -> void:
	var before: float = player.hp
	player.hp = min(player.max_hp, player.hp + amount)
	var real: float = player.hp - before
	if real > 0.0:
		emit("player_heal", {"amount": real})


func _incoming_damage(unit, raw: float, apply_res: bool = true, apply_armor: bool = true) -> float:
	var dmg: float = _with_resistance(unit, raw) if apply_res else raw
	if apply_armor:
		dmg *= _armor_factor(unit)
	return dmg


func _deal_to_enemy(e, raw: float, ignore_shield: bool, apply_res: bool = true, apply_armor: bool = true) -> float:
	## 返回「溢出伤害」：打穿目标 HP 之后剩余的部分（斧头顺劈用）
	if not e.is_alive():
		return 0.0
	var dmg: float = _incoming_damage(e, raw, apply_res, apply_armor)
	var absorbed: float = 0.0
	if not ignore_shield:
		absorbed = e.absorb_shield(dmg)
		dmg -= absorbed
	var overkill := 0.0
	if dmg > 0.0:
		dmg = max(1.0, dmg)
		e.hp -= dmg
		e.damage_taken += dmg
		emit("enemy_hit", {"uid": e.uid, "amount": dmg})
	elif absorbed > 0.0:
		emit("shield_hit", {"uid": e.uid, "amount": absorbed})
	if e.hp <= 0.0:
		overkill = -e.hp
		e.hp = 0.0
		e.alive = false
		_on_enemy_death(e)
	return overkill


func _deal_to_player(raw: float) -> void:
	# 抗性与护甲是两个独立的乘区
	var dmg: float = _with_resistance(player, raw) * _armor_factor(player)
	var absorbed: float = player.absorb_shield(dmg)
	dmg -= absorbed
	if dmg > 0.0:
		dmg = max(1.0, dmg)
		player.hp -= dmg
		stats["damage_taken"] += dmg
		player.damage_taken += dmg
		emit("player_hit", {"amount": dmg})
	elif absorbed > 0.0:
		emit("player_shield_hit", {"amount": absorbed})
	if player.hp <= 0.0:
		player.hp = 0.0
		player.alive = false


# ---------------------------------------------------------------- 敌人行动

func _take_enemy_turn(e) -> void:
	var skill := "攻击"
	if e.enemy_data != null:
		skill = e.enemy_data.skill_name
	if e.is_boss:
		skill = _boss_act(e)
		emit("enemy_act", {"uid": e.uid, "name": e.display_name, "skill": skill})
	elif e.self_destruct:
		emit("enemy_act", {"uid": e.uid, "name": e.display_name, "skill": skill})
		if curio_cat_available:
			# 小猫唱片先于护盾触发：本次爆炸伤害直接清零，不消耗护盾
			curio_cat_available = false
			curio_cat_used = true
			emit("curio_cat_block", {"uid": e.uid})
		else:
			_deal_to_player(e.attack_value())
		emit("explode", {"uid": e.uid})
		e.hp = 0.0
		e.alive = false
		_on_enemy_death(e)
	else:
		emit("enemy_act", {"uid": e.uid, "name": e.display_name, "skill": skill})
		_deal_to_player(_with_strength(e, e.attack_value() * e.next_attack_mult))
		e.next_attack_mult = 1.0
		# 唾沫：命中后玩家行动条延后
		if e.enemy_data != null and e.enemy_data.on_hit_delay > 0.0 and player.is_alive():
			player.next_action_time += e.enemy_data.on_hit_delay * player.action_value()
			emit("spit", {"uid": e.uid})
		if e.enemy_data != null and e.enemy_data.poison_turns > 0 and player.is_alive():
			apply_status(player, &"poison", e.enemy_data.poison_turns)

	last_skill = skill
	e.next_action_time += e.action_value()


## 按权重抽一个技能 id
func _weighted_pick(opts: Array) -> String:
	var total := 0
	for o in opts:
		total += int(o["w"])
	var roll: int = rng.randi_range(1, max(total, 1))
	var acc := 0
	for o in opts:
		acc += int(o["w"])
		if roll <= acc:
			return String(o["id"])
	return String(opts[0]["id"])


func _has_opt(opts: Array, id: String) -> bool:
	for o in opts:
		if String(o["id"]) == id:
			return true
	return false


## 首领行动，返回这次用的技能名
func _boss_act(boss) -> String:
	if boss.enemy_data != null and boss.enemy_data.boss_kind == &"super_spider":
		return _super_spider_act(boss)
	return _spawner_act(boss)


## 超级蜘蛛：四选一
func _super_spider_act(boss) -> String:
	var others := _alive_enemies()
	others.erase(boss)

	var options: Array = [{"id": "bite", "w": 3}, {"id": "web", "w": 2}]
	if others.size() <= 1:
		options.append({"id": "summon", "w": 3})
	if others.size() >= 1:
		options.append({"id": "buff", "w": 3})
	var choice: String = _weighted_pick(options)
	# 开发用：强制走某个技能，方便截动画
	if OS.get_cmdline_user_args().has("--force-bite") and _has_opt(options, "bite"):
		choice = "bite"
	elif OS.get_cmdline_user_args().has("--force-web") and _has_opt(options, "web"):
		choice = "web"
	elif OS.get_cmdline_user_args().has("--force-summon") and _has_opt(options, "summon"):
		choice = "summon"

	match choice:
		"bite":
			# 固定 2 点伤害（不吃力量），中毒等级 +1，但最高只到 2 级
			_deal_to_player(2.0)
			var lv: int = player.status_level(&"poison")
			apply_status(player, &"poison", 2, mini(lv + 1, 2))
			return "超剧毒撕咬"
		"web":
			# 玩家行动延后 40%
			player.next_action_time += 0.4 * player.action_value()
			emit("cobweb", {"uid": boss.uid})
			return "蛛网抓捕"
		"summon":
			var want: Array = [&"spider", &"cave_spider"]
			# 火把：这次召唤少 1 只（刷怪笼和超级蜘蛛都吃这个惩罚）
			if boss.next_summon_penalty > 0:
				var drop: int = mini(boss.next_summon_penalty, want.size() - 1)
				for k in range(drop):
					want.pop_back()
				boss.next_summon_penalty = 0
			for id in want:
				if _alive_enemies().size() >= ENEMY_CAP:
					break
				var z = _make_enemy(id, rng.randf_range(0.0, 1.0))
				z.next_action_time = time_now + z.action_value()
				enemies.append(z)
				stats["summons"] += 1
			return "召唤"
		"buff":
			# 每只小怪各自随机一种：没有就挂上第二种，有了就把回合数往上叠
			for o in others:
				if o.is_alive():
					var sid: StringName = [&"strength", &"haste", &"resistance"][rng.randi_range(0, 2)]
					apply_status(o, sid, 2, 1, true)
			return "随从强化"
	return "施法"


## 僵尸刷怪笼：三选一
func _spawner_act(boss) -> String:
	var others := _alive_enemies()
	others.erase(boss)

	var choice := ""
	if others.is_empty():
		choice = "summon"
	else:
		# 其他技能权重 3，召唤权重 3
		var wopts: Array = [{"id": "buff", "w": 3}, {"id": "shield", "w": 3}]
		if others.size() <= 2:
			wopts.append({"id": "summon", "w": 4})
		choice = _weighted_pick(wopts)

	if choice == "summon":
		var alive_count := _alive_enemies().size()
		if alive_count >= ENEMY_CAP:
			choice = "buff"
		else:
			var n: int = rng.randi_range(boss.summon_min, boss.summon_max)
			if boss.next_summon_penalty > 0:
				n = max(1, n - boss.next_summon_penalty)
				boss.next_summon_penalty = 0
			n = min(n, ENEMY_CAP - alive_count)
			for i in range(n):
				var z = _make_enemy(&"zombie", rng.randf_range(0.0, 1.0))
				z.next_action_time = time_now + z.action_value()
				enemies.append(z)
				stats["summons"] += 1

	if choice == "buff":
		for o in others:
			if not o.is_alive():
				continue
			# 永久增益，可叠加（每叠加一次 +20%）
			o.atk_buff += 0.2

	if choice == "shield":
		for o in others:
			if not o.is_alive():
				continue
			_gain_shield(o, 2.0, o.next_action_time + o.action_value() * 2.0)

	match choice:
		"summon": return "召唤"
		"buff": return "随从强化"
		"shield": return "庇佑"
	return "施法"


# ---------------------------------------------------------------- 基准 AI
## 这不是最终玩家体验，只是给数值模拟用的「水平尚可的玩家」。
## 它的打法偏保守（血量低于阈值会优先治疗/格挡），用来测战斗下限。

func _ai_play() -> void:
	var guard := 0
	while guard < 30 and phase == Phase.PLAYER:
		guard += 1
		var card = _ai_choose()
		if card == null:
			break
		# 走界面用的同一条公开路径，保证模拟器和真人体验一致
		if not play_card(card, _ai_target(card)):
			break


func _ai_choose():
	var usable: Array = []
	for c in hand:
		if _is_usable(c) and not (c.id == &"rotten_flesh" and player.hp > 4.0):
			usable.append(c)
	if usable.is_empty():
		return null

	var ratio: float = player.hp_ratio()
	var incoming: float = _projected_incoming()

	# 1. 濒死时的腐肉（唯一允许吃它的时机）
	if player.hp <= incoming + 1.0 and player.hp <= 4.0:
		var rot = _find(usable, &"rotten_flesh")
		if rot != null:
			return rot

	# 2. 金苹果：血量低于 45%
	if ratio < 0.45:
		var apple = _find(usable, &"golden_apple")
		if apple != null:
			return apple

	# 2.6 中毒就喝牛奶：2 级以上必喝，1 级在血线低时喝
	var poison_lv: int = player.status_level(&"poison")
	if poison_lv >= 2 or (poison_lv >= 1 and ratio < 0.6):
		var milk = _find(usable, &"milk")
		if milk != null:
			return milk

	# 3. 面包：血量低于 62%
	if ratio < 0.62:
		var bread = _find(usable, &"bread")
		if bread != null:
			return bread

	# 4. 挡不住就先挡：格挡 > 水桶
	if player.hp + player.shield < incoming + 0.5:
		var block = _find(usable, &"block")
		if block != null:
			return block
		var bucket = _find(usable, &"bucket")
		if bucket != null and _biggest_threat() != null:
			return bucket

	# 4.5 首领战优先用火把
	for e in _alive_enemies():
		if e.is_boss:
			var torch = _find(usable, &"torch")
			if torch != null:
				return torch

	# 5. 群怪优先 TNT
	if _alive_enemies().size() >= 3:
		var tnt = _find(usable, &"tnt")
		if tnt != null and energy >= 3:
			return tnt

	# 6. 输出
	var js = _find(usable, &"jump_slash")
	if js != null and energy >= 2:
		return js
	var atk = _find(usable, &"attack")
	if atk != null:
		return atk

	# 7. 手牌太差就换血
	var pick = _find(usable, &"pickaxe")
	if pick != null and hand.size() <= 3:
		return pick

	# 8. 剩余可打的小牌
	var carrot = _find(usable, &"carrot")
	if carrot != null:
		return carrot
	var rot2 = _find(usable, &"rotten_flesh")
	if rot2 != null and player.hp < player.max_hp:
		return rot2

	return null


func _find(usable: Array, id: StringName):
	for c in usable:
		if c.id == id:
			return c
	return null


func _ai_target(card):
	match card.effect:
		_Card.Effect.ATTACK:
			return _focus_target()
		_Card.Effect.DELAY:
			return _biggest_threat()
		_Card.Effect.POISON:
			return _focus_target()
		_Card.Effect.CLEANSE:
			return null
		_Card.Effect.TORCH:
			return _focus_target()
		_Card.Effect.AOE:
			return null
	return null


## 攻击目标选择。
## 关键点：有首领时优先打首领——打死首领战斗立刻结束，
## 否则会陷入"杀一只刷一只"的死循环（基准 AI 曾经就栽在这里）。
## 场上小怪超过 2 只时才退回先清小怪。
func _focus_target():
	var boss = null
	var adds := 0
	for e in _alive_enemies():
		if e.is_boss:
			boss = e
		else:
			adds += 1
	if boss != null and adds <= 2:
		return boss
	return _lowest_hp_enemy()


func _biggest_threat():
	var best = null
	var best_v := -1.0
	for e in _alive_enemies():
		if e.is_boss:
			continue
		if e.attack_value() > best_v:
			best_v = e.attack_value()
			best = e
	if best == null:
		best = _lowest_hp_enemy()
	return best


## 估算「到玩家下一次行动之前」会挨多少伤害
func _projected_incoming() -> float:
	var until: float = time_now + player.action_value()
	var total := 0.0
	for e in _alive_enemies():
		var t: float = e.next_action_time
		var guard := 0
		while t < until and guard < 10:
			guard += 1
			total += e.attack_value()
			if e.self_destruct:
				break
			t += e.action_value()
	return total
