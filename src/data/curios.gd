extends RefCounted
## 奇物数据定义（v0.1.9）。
## 星级：3 / 2 / 1；常规获取权重 1 / 3 / 6。

const D = {
	&"emerald_bed": {
		"name": "枕下存款", "tier": 3, "icon": "res://assets/curios/emerald_bed.png",
		"desc": "获得该奇物及每进入新节点时，获得当前绿宝石 5% 的绿宝石。每拥有 100 绿宝石，进入战斗后造成的伤害提高 15%。",
	},
	&"crafter": {
		"name": "牛爷爷", "tier": 3, "icon": "res://assets/curios/crafter.png",
		"desc": "获得该奇物时立刻获得 3 张随机消耗牌。每打出 1 张消耗牌，使玩家进入战斗后造成的伤害提高 3%，并在战斗结束后获得 1 张消耗牌，每场战斗最多获得 3 张消耗牌。",
	},
	&"majang": {
		"name": "麻将", "tier": 3, "icon": "res://assets/curios/majang.png",
		"desc": "每场战斗开始前，将 1 张临时附魔金苹果消耗牌加入牌堆。每触发 1 次，胜利后生命上限提高 1，最多提高 5。",
	},
	&"creeper_cape": {
		"name": "周年之礼", "tier": 3, "icon": "res://assets/curios/creeper_cape.png",
		"desc": "获得该奇物时立刻获得 8 颗钻石。",
	},
	&"music_disc_5": {
		"name": "五音", "tier": 3, "icon": "res://assets/curios/music_disc_5.png", "obtainable": false,
		"desc": "获得该奇物及每次进入新节点时，获得 100 绿宝石、1 个随机掉落物、1 张随机消耗牌、1级 魔咒奖励、1 个随机奇物。",
	},
	&"villager_badge_master": {
		"name": "大师徽章", "tier": 2, "icon": "res://assets/curios/villager_badge_master.png",
		"desc": "在商店购买商品时，使所有商品价格降低 25%。",
	},
	&"ruby": {
		"name": "红宝石", "tier": 2, "icon": "res://assets/curios/ruby.png",
		"desc": "获得该奇物时立刻获得 100% 已拥有的绿宝石。",
	},
	&"anvil": {
		"name": "铁砧", "tier": 2, "icon": "res://assets/curios/anvil.png",
		"desc": "获得该奇物时，获得一个随机魔咒或者使已拥有的随机魔咒等级提高。",
	},
	&"buried_treasure_map": {
		"name": "藏宝图", "tier": 2, "icon": "res://assets/curios/buried_treasure_map.png",
		"desc": "使休整界面宝箱的出现概率提高。",
	},
	&"bookshelf": {
		"name": "书架", "tier": 2, "icon": "res://assets/curios/bookshelf.png",
		"desc": "附魔区域的价格降低 25%。",
	},
	&"piece_of_cake": {
		"name": "小菜一碟", "tier": 2, "icon": "res://assets/curios/piece_of_cake.png",
		"desc": "获得该奇物及每次进入新节点时，有 50% 概率获得 40 绿宝石。触发该效果 7 次后，该奇物损毁。",
		"destructible": true, "uses": 7,
	},
	&"copper_bulb": {
		"name": "铜光焕发", "tier": 2, "icon": "res://assets/curios/copper_bulb.png",
		"desc": "每场战斗开始时获得 8 点护盾，持续 3 回合。触发该效果 3 次后，该奇物损毁。",
		"destructible": true, "uses": 3,
	},
	&"block_of_emerald": {
		"name": "宝石返利", "tier": 2, "icon": "res://assets/curios/block_of_emerald.png",
		"desc": "获得该奇物后，在商店区域累计消费 400 绿宝石后立即返还 200 绿宝石。每个商店区域最多触发 1 次。",
	},
	&"copper_boots": {
		"name": "健步如飞", "tier": 1, "icon": "res://assets/curios/copper_boots.png",
		"desc": "进入战斗时，玩家速度提高 10%。",
	},
	&"bottle_enchanting": {
		"name": "附魔之瓶", "tier": 1, "icon": "res://assets/curios/bottle_enchanting.png",
		"desc": "立刻获得 8 点经验值。",
	},
	&"suspicious_stew": {
		"name": "谜之炖菜", "tier": 1, "icon": "res://assets/curios/suspicious_stew.png",
		"desc": "进入战斗时，随机获得 2 种不同的等级为 1 的正面状态效果，持续 2 回合；触发该效果 1 次后，该奇物损毁。",
		"destructible": true, "uses": 1,
	},
	&"hay_bale": {
		"name": "干草捆", "tier": 1, "icon": "res://assets/curios/hay_bale.png",
		"desc": "立刻获得 3 张小麦面包消耗牌。",
	},
	&"music_disc_cat": {
		"name": "小猫唱片", "tier": 1, "icon": "res://assets/curios/music_disc_cat.png",
		"desc": "进入战斗后，使苦力怕无法对玩家造成伤害。触发该效果 1 次后，该奇物损毁。",
		"destructible": true, "uses": 1,
	},
	&"disc_fragment_5": {
		"name": "唱片碎片", "tier": 1, "icon": "res://assets/curios/disc_fragment_5.png",
		"desc": "获得该奇物及每次进入新节点时，随机触发下列效果中的一种：失去 1 随机奇物、失去 1 随机掉落物、失去 50 绿宝石、失去 1 随机消耗牌、使 1 种已有
				 的魔咒降级。触发该效果后，有 50% 概率获得 1 个复制碎片。当持有 5 个该奇物时，将触发碎片共鸣。",
	},
	&"lead": {
		"name": "流浪拴绳", "tier": 1, "icon": "res://assets/curios/lead.png",
		"desc": "每次进入战斗时，将 1 个随机非首领怪物替换为羊驼，被替换的羊驼不受难度加成，即使没有可替换目标也会计入 1 次触发。触发该效果 2 次后，该奇物损毁。",
		"destructible": true, "uses": 2,
	},
	&"village_hero": {
		"name": "村庄英雄", "tier": 1, "icon": "res://assets/curios/village_hero.png",
		"desc": "进入商店时，使农民和盔甲商的随机 1 件商品免费。每个商店区域仅触发 1 次。",
	},
	&"respawn_anchor": {
		"name": "重生锚", "tier": 1, "icon": "res://assets/curios/respawn_anchor.png",
		"desc": "在非首领战斗中失败时，本局不会终止，该场战斗视为胜利。触发该效果 1 次后，该奇物损毁。",
		"destructible": true, "uses": 1,
	},
	&"flint_and_steel": {
		"name": "打上花火", "tier": 1, "icon": "res://assets/curios/flint_and_steel.png",
		"desc": "进入战斗时，为所有怪物附加 2 回合着火效果。",
	},
	&"disc_copy": {
		"name": "复制碎片", "tier": 0, "icon": "res://assets/curios/disc_fragment_5.png", "obtainable": false,
		"desc": "无效果。该奇物会被视为唱片碎片。",
	},
}

## 常规消耗牌池：除火把、河豚、附魔金苹果（以及所有临时牌）外的消耗牌。
const REGULAR_CONSUMABLES := [
	&"carrot", &"bread_free", &"steak", &"golden_carrot",
	&"tnt", &"golden_pickaxe", &"diamond_pickaxe",
]

const TIER_WEIGHT := {3: 1, 2: 3, 1: 6}
const ORDER := [
	&"emerald_bed", &"crafter", &"majang", &"creeper_cape", &"music_disc_5",
	&"villager_badge_master", &"ruby", &"anvil", &"buried_treasure_map",
	&"bookshelf", &"piece_of_cake", &"copper_bulb", &"block_of_emerald",
	&"copper_boots", &"bottle_enchanting", &"suspicious_stew", &"hay_bale",
	&"music_disc_cat", &"disc_fragment_5", &"lead", &"village_hero",
	&"respawn_anchor", &"flint_and_steel", &"disc_copy",
]


static func has_def(id: StringName) -> bool:
	return D.has(id)


static func def(id: StringName) -> Dictionary:
	return D.get(id, {})


static func name_of(id: StringName) -> String:
	return String(D.get(id, {}).get("name", String(id)))


static func icon_of(id: StringName) -> String:
	return String(D.get(id, {}).get("icon", ""))


static func tier_of(id: StringName) -> int:
	return int(D.get(id, {}).get("tier", 0))


static func is_obtainable(id: StringName) -> bool:
	var d: Dictionary = D.get(id, {})
	return not d.is_empty() and bool(d.get("obtainable", true))


static func is_regular_consumable(id: StringName) -> bool:
	return REGULAR_CONSUMABLES.has(id)


## 可从常规奇物池抽出的候选
static func available_ids(owned: Array, destroyed: Array, has_music: bool) -> Array:
	var out: Array = []
	for id in ORDER:
		if not is_obtainable(id):
			continue
		if owned.has(id) or destroyed.has(id):
			continue
		if id == &"disc_fragment_5" and has_music:
			continue
		out.append(id)
	return out


static func weight_sum_of_available(avail: Array) -> int:
	var out: int = 0
	for id in avail:
		out += int(TIER_WEIGHT.get(tier_of(id), 0))
	return out


## 按 3/2/1 星权重 1/3/6 抽一个未拥有奇物；若某些星级没有候选则忽略该星级。
static func pick_random(rng: RandomNumberGenerator, avail: Array) -> StringName:
	if avail.is_empty():
		return &""
	var total: int = 0
	var tiers: Array = []
	for id in avail:
		var t: int = tier_of(id)
		if not tiers.has(t):
			tiers.append(t)
	for t in tiers:
		total += int(TIER_WEIGHT.get(t, 0))
	var r: int = rng.randi_range(1, max(total, 1))
	var acc: int = 0
	for t in tiers:
		acc += int(TIER_WEIGHT.get(t, 0))
		if r <= acc:
			var bucket: Array = []
			for id in avail:
				if tier_of(id) == t:
					bucket.append(id)
			return bucket[rng.randi_range(0, bucket.size() - 1)]
	return avail[0]


static func pick_random_tier(rng: RandomNumberGenerator, avail: Array, tier: int, count: int) -> Array:
	var bucket: Array = []
	for id in avail:
		if tier_of(id) == tier:
			bucket.append(id)
	var out: Array = []
	for i in range(count):
		if bucket.is_empty():
			break
		var idx: int = rng.randi_range(0, bucket.size() - 1)
		out.append(bucket[idx])
		bucket.remove_at(idx)
	return out
