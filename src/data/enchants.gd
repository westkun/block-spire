extends RefCounted
## 附魔数据与掉落规则。
##
## 每种魔咒有「等级」（I~V）和「级别」（tier 用来筛选的那个数）。
## 级别由「最高等级」决定：
##   最高1 -> [3]
##   最高2 -> [2, 4]
##   最高3 -> [1, 3, 5]
##   最高4 -> [1, 2, 3, 4]
##   最高5 -> [1, 2, 3, 4, 5]

const TIER_RANGES := {
	1: [1, 2],
	2: [2, 4],
	3: [4, 5],
}

const TIER_COST := {
	1: 60,
	2: 120,
	3: 180,
}

const MAX_USES := 2

## group：锋利 / 亡灵杀手 / 节肢杀手 互斥，同组只能有一个
const ENCHANTS := {
	&"sharpness": {
		"name": "锋利", "max": 5, "group": &"damage",
		"chains": [&"sword", &"axe"],
		"desc": "每级伤害 +0.5",
	},
	&"smite": {
		"name": "亡灵杀手", "max": 5, "group": &"damage",
		"chains": [&"sword"],
		"desc": "每级对亡灵生物伤害 +1.0",
	},
	&"bane": {
		"name": "节肢杀手", "max": 5, "group": &"damage",
		"chains": [&"sword"],
		"desc": "每级对节肢生物伤害 +1.0",
	},
	&"sweeping": {
		"name": "横扫之刃", "max": 3, "group": &"",
		"chains": [&"sword"],
		"desc": "每级普攻横扫倍率 +15%",
	},
	&"efficiency": {
		"name": "效率", "max": 5, "group": &"",
		"chains": [&"axe"],
		"desc": "每级速度 +5%",
	},
	&"fire_aspect": {
		"name": "火焰附加", "max": 2, "group": &"",
		"chains": [&"sword"],
		"desc": "攻击使目标着火 1/2 回合（横扫也生效）",
	},
}

const ROMAN := ["", "I", "II", "III", "IV", "V"]

## 亡灵生物
const UNDEAD := [&"zombie", &"zombie_sword", &"baby_zombie", &"skeleton"]
## 节肢生物
const ARTHROPOD := [&"spider", &"cave_spider", &"super_spider"]


static func _tier_of_rank(max_level: int, rank: int) -> int:
	match max_level:
		1: return 3
		2: return [2, 4][rank - 1]
		3: return [1, 3, 5][rank - 1]
		4: return [1, 2, 3, 4][rank - 1]
	return rank


## 某个魔咒在指定级别段里能出哪些等级（1-based rank）
static func ranks_in_tier(id: StringName, tier: int) -> Array:
	var d: Dictionary = ENCHANTS[id]
	var rng_range: Array = TIER_RANGES[tier]
	var out: Array = []
	for r in range(1, int(d["max"]) + 1):
		var lv: int = _tier_of_rank(int(d["max"]), r)
		if lv >= int(rng_range[0]) and lv <= int(rng_range[1]):
			out.append(r)
	return out


static func name_of(id: StringName, rank: int) -> String:
	var d: Dictionary = ENCHANTS.get(id, {})
	if d.is_empty():
		return String(id)
	return "%s %s" % [d["name"], ROMAN[clampi(rank, 1, 5)]]


static func roman(rank: int) -> String:
	return ROMAN[clampi(rank, 1, 5)]


## 某一档能出现的候选（返回 {id, rank} 组合）：
## 武器线匹配、没被互斥挡住、且等级必须比已有的更高（只能升不能降 / 满级后不再出现）
static func candidates(tier: int, chain: StringName, owned: Dictionary) -> Array:
	var out: Array = []
	for id in ENCHANTS.keys():
		var d: Dictionary = ENCHANTS[id]
		if not (chain in d["chains"]):
			continue
		if not _group_ok(d, owned, id):
			continue
		var have: int = int(owned.get(id, 0))
		for rank in ranks_in_tier(id, tier):
			if int(rank) > have:
				out.append({"id": id, "rank": int(rank)})
	return out


static func pool_has(pool: Array, id: StringName, rank: int) -> bool:
	for o in pool:
		if o["id"] == id and int(o["rank"]) == rank:
			return true
	return false


static func _group_ok(d: Dictionary, owned: Dictionary, id: StringName) -> bool:
	var grp: StringName = d.get("group", &"")
	if String(grp) == "":
		return true
	for other in ENCHANTS.keys():
		if other == id:
			continue
		if ENCHANTS[other].get("group", &"") != grp:
			continue
		if int(owned.get(other, 0)) > 0:
			return false
	return true


## 掷一个「档位 -> (魔咒, 等级)」的 offer，掷不出来返回 {}
static func roll(tier: int, chain: StringName, owned: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = candidates(tier, chain, owned)
	if pool.is_empty():
		return {}
	var pick: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	return {"id": pick["id"], "rank": int(pick["rank"])}


## 玩家身上现有的魔咒加成（rank 总和按魔咒分别取）
static func bonus(owned: Dictionary, id: StringName) -> float:
	return float(int(owned.get(id, 0)))
