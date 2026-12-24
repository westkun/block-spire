extends RefCounted
## 内容数据库：卡牌 / 武器 / 敌人的唯一数据源。
##
## M1 阶段用代码内字典定义（改数值不用开编辑器，迭代最快）。
## 后续转 .tres 时，只需要把这里换成读取 Resource，调用方不用改。

const _Card = preload("res://src/data/card_data.gd")
const _Weapon = preload("res://src/data/weapon_data.gd")
const _Enemy = preload("res://src/data/enemy_data.gd")

const KIND_NORMAL := 0
const KIND_LIMITED := 1
const KIND_CONSUMABLE := 2

const FX_ATTACK := 0
const FX_BLOCK := 1
const FX_DRAW := 2
const FX_HEAL := 3
const FX_ROTTEN := 4
const FX_AOE := 5
const FX_DELAY := 6
const FX_APPLE := 7
const FX_TORCH := 8
const FX_CLEANSE := 9
const FX_POISON := 10
const FX_APPLE_ENCHANTED := 11

## 起始牌组（DESIGN.md 5.3）
const STARTING_DECK := [
	&"attack", &"attack", &"attack", &"attack", &"attack",
	&"jump_slash",
	&"block", &"block",
	&"pickaxe",
	&"bread",
	&"bucket",
	&"golden_apple",
	&"milk",
]

## 洗牌补牌用的普通牌池（DESIGN.md 5.5）
const NORMAL_POOL := [
	&"attack", &"jump_slash", &"block", &"pickaxe", &"bread", &"rotten_flesh",
]


static var _card_defs := {
	&"attack": {
		"name": "普通攻击", "cost": 1, "kind": KIND_NORMAL, "effect": FX_ATTACK,
		"desc": "造成 100% 武器伤害。持剑时对相邻站位的敌人额外造成 25%。",
		"mult": 1.0, "cleave": true,
	},
	&"jump_slash": {
		"name": "跳劈", "cost": 2, "kind": KIND_NORMAL, "effect": FX_ATTACK,
		"desc": "造成 250% 武器伤害（钻石斧 300%），单体，不受站位限制。",
		"mult": 2.5,
	},
	&"block": {
		"name": "格挡", "cost": 1, "kind": KIND_NORMAL, "effect": FX_BLOCK,
		"desc": "获得 4 点护盾，持续到你下一次行动开始。",
		"amount": 4.0,
	},
	&"pickaxe": {
		"name": "铁镐", "cost": 1, "kind": KIND_NORMAL, "effect": FX_DRAW,
		"desc": "立即抽 2 张牌。",
		"amount": 2.0,
	},
	&"bread": {
		"name": "面包", "cost": 1, "kind": KIND_NORMAL, "effect": FX_HEAL,
		"desc": "回复 3 点生命。",
		"amount": 3.0,
	},
	&"rotten_flesh": {
		"name": "腐肉", "cost": 0, "kind": KIND_NORMAL, "effect": FX_ROTTEN,
		"desc": "回复 3 点生命，但生命上限永久 -1。",
		"amount": 3.0, "max_hp_cost": 1,
	},
	&"carrot": {
		"name": "胡萝卜", "cost": 0, "kind": KIND_CONSUMABLE, "effect": FX_HEAL,
		"desc": "回复 2 点生命。打出后从牌组永久移除。",
		"amount": 2.0,
	},
	&"tnt": {
		"name": "TNT", "cost": 3, "kind": KIND_CONSUMABLE, "effect": FX_AOE,
		"desc": "对所有敌人造成 15 点伤害。打出后从牌组永久移除。",
		"amount": 15.0,
	},
	&"bucket": {
		"name": "水桶", "cost": 1, "kind": KIND_LIMITED, "effect": FX_DELAY,
		"desc": "目标行动条 -60%（下次行动延后）。每场限 1 次。",
		"amount": 0.6,
	},
	&"golden_apple": {
		"name": "金苹果", "cost": 3, "kind": KIND_LIMITED, "effect": FX_APPLE,
		"desc": "回复 6 点生命，获得 8 点护盾。每场限 1 次。",
		"amount": 6.0, "amount2": 8.0,
	},
	&"torch": {
		"name": "火把", "cost": 0, "kind": KIND_CONSUMABLE, "effect": FX_TORCH,
		"desc": "对 boss：下次召唤 -1。对其他怪：下次攻击 -50%。",
	},
	&"milk": {
		"name": "牛奶", "cost": 1, "kind": KIND_NORMAL, "effect": FX_CLEANSE,
		"desc": "清除自身的所有状态效果。",
	},
	&"bread_free": {
		"name": "小麦面包", "cost": 0, "kind": KIND_CONSUMABLE, "effect": FX_HEAL,
		"amount": 3.0, "desc": "回复 3 点生命。0 费，打出后消耗。",
	},
	&"steak": {
		"name": "牛排", "cost": 1, "kind": KIND_CONSUMABLE, "effect": FX_HEAL,
		"amount": 5.0, "desc": "回复 5 点生命。打出后消耗。",
	},
	&"golden_carrot": {
		"name": "金胡萝卜", "cost": 2, "kind": KIND_CONSUMABLE, "effect": FX_HEAL,
		"amount": 8.0, "desc": "回复 8 点生命。打出后消耗。",
	},
	&"golden_pickaxe": {
		"name": "金镐", "cost": 0, "kind": KIND_CONSUMABLE, "effect": FX_DRAW,
		"amount": 2.0, "desc": "抽 2 张牌。0 费，打出后消耗。",
	},
	&"diamond_pickaxe": {
		"name": "钻石镐", "cost": 1, "kind": KIND_CONSUMABLE, "effect": FX_DRAW,
		"amount": 3.0, "desc": "抽 3 张牌。打出后消耗。",
	},
	&"enchanted_apple": {
		"name": "附魔金苹果", "cost": 2, "kind": KIND_CONSUMABLE, "effect": FX_APPLE_ENCHANTED,
		"desc": "回复 6 点生命，获得 16 点护盾（持续 3 回合）和抗性提升 1（持续 3 回合）。临时消耗牌，不占选牌位。",
		"amount": 6.0, "amount2": 16.0,
	},
	&"pufferfish": {
		"name": "河豚", "cost": 0, "kind": KIND_CONSUMABLE, "effect": FX_POISON,
		"amount": 2.0, "amount2": 3.0, "desc": "指定敌人：中毒 3 级，持续 2 次行动。蜘蛛类免疫。",
	},
}

## 武器（DESIGN.md 第 4 节）。数值由作者指定，不要擅自调整。
static var _weapon_defs := {
	&"wood_sword": {
		"name": "木剑", "damage": 3.0, "speed": 160.0, "cleave": 0.25,
		"chain": &"sword", "tier": 0,
	},
	&"iron_sword": {
		"name": "铁剑", "damage": 5.0, "speed": 160.0, "cleave": 0.25,
		"chain": &"sword", "tier": 1,
	},
	&"diamond_sword": {
		"name": "钻石剑", "damage": 7.0, "speed": 160.0, "cleave": 0.25,
		"chain": &"sword", "tier": 2,
	},
	&"wood_axe": {
		"name": "木斧", "damage": 8.0, "speed": 80.0, "ignore_shield": true,
		"chain": &"axe", "tier": 0,
	},
	&"iron_axe": {
		"name": "铁斧", "damage": 10.0, "speed": 90.0, "ignore_shield": true,
		"chain": &"axe", "tier": 1,
	},
	&"diamond_axe": {
		"name": "钻石斧", "damage": 11.0, "speed": 100.0, "ignore_shield": true,
		"jump_bonus": 0.5, "chain": &"axe", "tier": 2,
	},
}

## 敌人（DESIGN.md 6.1）。数值由作者指定，不要擅自调整。
static var _enemy_defs := {
	&"zombie": {
		"name": "僵尸", "hp": 20.0, "attack": 2.0, "skill": "近战攻击",
		"speed_min": 90.0, "speed_max": 120.0,
		"shield_chance": 0.3, "shield_value": 5.0,
	},
	&"skeleton": {
		"name": "小白", "hp": 20.0, "attack": 4.0, "skill": "骷髅箭",
		"anim": "projectile", "projectile": "res://assets/items/arrow.png",
		"speed_min": 60.0, "speed_max": 75.0,
	},
	&"creeper": {
		"name": "苦力怕", "hp": 20.0, "attack": 10.0, "skill": "自爆",
		"speed_min": 32.0, "speed_max": 40.0,
		"self_destruct": true,
	},
	&"spider": {
		"name": "蜘蛛", "hp": 16.0, "attack": 3.0, "skill": "撕咬",
		"speed_min": 135.0, "speed_max": 135.0,
	},
	&"llama": {
		"name": "羊驼", "hp": 20.0, "attack": 2.0, "skill": "唾沫",
		"speed_min": 100.0, "speed_max": 100.0,
		"hp_min": 15.0, "hp_max": 30.0,
		"on_hit_delay": 0.15, "no_drop": true,
		"anim": "projectile", "projectile": "res://assets/items/llama_spit.png",
		"projectile_size": 15.0,
	},
	&"baby_zombie": {
		"name": "小僵尸", "hp": 20.0, "attack": 2.0, "skill": "近战攻击",
		"speed_min": 135.0, "speed_max": 180.0,
	},
	&"cave_spider": {
		"name": "洞穴蜘蛛", "hp": 12.0, "attack": 2.0, "skill": "剧毒撕咬",
		"speed_min": 135.0, "speed_max": 135.0, "poison": 2,
	},
	## 8% 的僵尸会带着铁剑出生（见 battle_core._make_enemy）
	&"zombie_sword": {
		"name": "僵尸", "hp": 20.0, "attack": 6.0, "skill": "近战攻击",
		"speed_min": 90.0, "speed_max": 120.0,
		"shield_chance": 0.3, "shield_value": 5.0,
	},
	&"super_spider": {
		"name": "超级蜘蛛", "hp": 90.0, "attack": 2.0, "skill": "超剧毒撕咬",
		"speed_min": 135.0, "speed_max": 135.0,
		"is_boss": true, "boss_kind": "super_spider",
	},
	&"spawner": {
		"name": "僵尸刷怪笼", "hp": 150.0, "attack": 0.0, "skill": "召唤",
		"speed_min": 90.0, "speed_max": 90.0,
		"is_boss": true, "boss_kind": "spawner", "summon_min": 1, "summon_max": 3,
	},
}


## 调参覆盖层：允许模拟器在不改默认值的前提下试不同数值配置
static var overrides := {}

## 行为开关（不是数值，是机制）。"axe_overkill" = 斧头击杀后把溢出伤害的多少传给下一个敌人。
## 作者反馈"斧头对小怪溢出太多"，所以默认关闭；想试的话把 0.0 改成 0.5。
static var flags := {"axe_overkill": 0.0}


static func apply_variant(p_overrides: Dictionary, p_flags: Dictionary) -> void:
	overrides = p_overrides
	flags = p_flags


static func reset_variant() -> void:
	overrides = {}
	flags = {"axe_overkill": 0.0}


static func _merged(table: Dictionary, id: StringName) -> Dictionary:
	var base = table.get(id)
	if base == null:
		return {}
	var ov = overrides.get(id)
	if ov == null:
		return base
	var m: Dictionary = base.duplicate()
	for k in ov.keys():
		m[k] = ov[k]
	return m


static func card(id: StringName):
	var def := _merged(_card_defs, id)
	if def.is_empty():
		push_error("未知卡牌: %s" % id)
		return null
	var c = _Card.new()
	c.id = id
	c.display_name = def["name"]
	c.cost = int(def["cost"])
	c.kind = int(def["kind"])
	c.effect = int(def["effect"])
	c.amount = float(def.get("amount", 0.0))
	c.amount2 = float(def.get("amount2", 0.0))
	c.multiplier = float(def.get("mult", 1.0))
	c.cleave = bool(def.get("cleave", false))
	c.max_hp_cost = int(def.get("max_hp_cost", 0))
	c.desc = String(def.get("desc", ""))
	return c


static func weapon(id: StringName):
	var def := _merged(_weapon_defs, id)
	if def.is_empty():
		push_error("未知武器: %s" % id)
		return null
	var w = _Weapon.new()
	w.id = id
	w.display_name = def["name"]
	w.damage = float(def["damage"])
	w.speed = float(def["speed"])
	w.cleave_ratio = float(def.get("cleave", 0.0))
	w.ignore_shield = bool(def.get("ignore_shield", false))
	w.jump_slash_bonus = float(def.get("jump_bonus", 0.0))
	w.chain = def.get("chain", &"")
	w.tier = int(def.get("tier", 0))
	return w


static func enemy(id: StringName):
	var def := _merged(_enemy_defs, id)
	if def.is_empty():
		push_error("未知敌人: %s" % id)
		return null
	var e = _Enemy.new()
	e.id = id
	e.display_name = def["name"]
	e.max_hp = float(def["hp"])
	e.attack = float(def["attack"])
	e.speed_min = float(def["speed_min"])
	e.speed_max = float(def["speed_max"])
	e.shield_chance = float(def.get("shield_chance", 0.0))
	e.shield_value = float(def.get("shield_value", 0.0))
	e.self_destruct = bool(def.get("self_destruct", false))
	e.is_boss = bool(def.get("is_boss", false))
	e.boss_kind = StringName(def.get("boss_kind", ""))
	e.anim = StringName(def.get("anim", "melee"))
	e.projectile_art = String(def.get("projectile", ""))
	e.projectile_size = float(def.get("projectile_size", 30.0))
	e.ranged = e.anim == &"projectile"
	e.hp_min = float(def.get("hp_min", 0.0))
	e.hp_max = float(def.get("hp_max", 0.0))
	e.on_hit_delay = float(def.get("on_hit_delay", 0.0))
	e.no_drop = bool(def.get("no_drop", false))
	e.armor_value = float(def.get("armor", 0.0))
	e.skill_name = String(def.get("skill", ""))
	e.summon_min = int(def.get("summon_min", 1))
	e.summon_max = int(def.get("summon_max", 3))
	e.poison_turns = int(def.get("poison", 0))
	return e


## 洗牌补牌用：随机一张普通牌
static func random_normal_card(rng: RandomNumberGenerator):
	var id: StringName = NORMAL_POOL[rng.randi_range(0, NORMAL_POOL.size() - 1)]
	return card(id)


static func card_name(id: StringName) -> String:
	var def = _card_defs.get(id)
	return def["name"] if def != null else String(id)
