extends RefCounted
## 掉落结算。依据 DESIGN.md 7.1（基础掉落）与 7.2（完整度奖励）。


## 返回 {"iron": n, "diamond": n, "gunpowder": n, "carrot": n}
static func roll(enemy_ids: Array, hp: float, max_hp: float, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"iron": 0, "diamond": 0, "gunpowder": 0, "carrot": 0}
	var ratio: float = hp / max(max_hp, 1.0)
	var rare_blocked := ratio < 0.5

	for id in enemy_ids:
		match id:
			&"zombie", &"zombie_sword", &"baby_zombie":
				if rng.randf() < 0.5:
					out["iron"] += 1
				if rng.randf() < 0.3:
					out["carrot"] += 1
			&"skeleton":
				if rng.randf() < 0.4:
					out["iron"] += 1
				if rng.randf() < 0.2 and not rare_blocked:
					out["diamond"] += 1
			&"creeper":
				out["gunpowder"] += 1
				if rng.randf() < 0.2:
					out["iron"] += 1
			&"spawner":
				out["diamond"] += 2
				out["iron"] += 3
				out["gunpowder"] += 1

	# 完整度奖励
	if ratio >= 1.0:
		if not rare_blocked:
			out["diamond"] += 1
	elif ratio >= 0.75:
		out["iron"] += 1

	return out


static func describe(loot: Dictionary) -> String:
	var parts: Array = []
	if int(loot.get("iron", 0)) > 0:
		parts.append("%d 铁锭" % int(loot["iron"]))
	if int(loot.get("diamond", 0)) > 0:
		parts.append("%d 钻石" % int(loot["diamond"]))
	if int(loot.get("gunpowder", 0)) > 0:
		parts.append("%d 火药" % int(loot["gunpowder"]))
	if int(loot.get("carrot", 0)) > 0:
		parts.append("%d 胡萝卜" % int(loot["carrot"]))
	if parts.is_empty():
		return "没有掉落"
	return "、".join(parts)
