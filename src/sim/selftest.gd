extends SceneTree
## 小型自检：验证「消耗牌打出后会被记录」以及「存档能存能读」。

const Content = preload("res://src/data/content.gd")
const BattleCore = preload("res://src/core/battle_core.gd")
const EventsE = preload("res://src/data/events.gd")
const EnchantsD = preload("res://src/data/enchants.gd")


func _initialize() -> void:
	var fails := 0

	# --- 1. 消耗牌记录 ---
	var b = BattleCore.new()
	b.setup(&"wood_sword", [&"zombie"], 20.0, [Content.card(&"tnt"), Content.card(&"carrot")], 7)
	b.start()
	while not b.is_player_turn() and not b.is_finished():
		b.step()

	var tnt = Content.card(&"tnt")
	b.energy = 3
	b.hand.append(tnt)
	var ok: bool = b.play_card(tnt, b.alive_enemies()[0])
	print("TNT played=%s consumed=%s" % [ok, b.consumed_cards])
	if not ok or b.consumed_cards.size() != 1 or String(b.consumed_cards[0]) != "tnt":
		fails += 1

	var carrot = Content.card(&"carrot")
	b.energy = 3
	b.hand.append(carrot)
	b.play_card(carrot, null)
	print("carrot consumed=%s" % [b.consumed_cards])
	if b.consumed_cards.size() != 2:
		fails += 1

	# --- 1.5 火把牌进首领战 + 效果 ---
	var bb = BattleCore.new()
	bb.setup(&"wood_sword", [&"spawner", &"zombie"], 20.0, [], 3)
	var has_torch := false
	for c in bb.deck:
		if c.id == &"torch":
			has_torch = true
	print("boss deck has torch=%s" % has_torch)
	if not has_torch:
		fails += 1

	bb.start()
	while not bb.is_player_turn() and not bb.is_finished():
		bb.step()
	var boss = null
	var minion = null
	for e in bb.alive_enemies():
		if e.is_boss:
			boss = e
		else:
			minion = e
	var torch = Content.card(&"torch")
	bb.energy = 3
	bb.hand.append(torch)
	var t1: bool = bb.play_card(torch, boss)
	print("torch on boss=%s penalty=%d" % [t1, boss.next_summon_penalty])
	if not t1 or boss.next_summon_penalty != 1:
		fails += 1

	var torch2 = Content.card(&"torch")
	bb.energy = 3
	bb.hand.append(torch2)
	bb.play_card(torch2, minion)
	print("torch on minion mult=%.2f" % minion.next_attack_mult)
	if minion.next_attack_mult > 0.51:
		fails += 1

	# --- 1.6 护盾过期（旧版这里 shield_expiry 会被 INF 卡住，永不过期）---
	var sb = BattleCore.new()
	sb.setup(&"wood_sword", [&"skeleton"], 20.0, [], 5)
	sb.start()
	while not sb.is_player_turn() and not sb.is_finished():
		sb.step()
	var blk = Content.card(&"block")
	sb.energy = 3
	sb.hand.append(blk)
	sb.play_card(blk, null)
	print("block shield=%.2f expiry=%.1f finite=%s" % [sb.player.shield, sb.player.shield_expiry, is_finite(sb.player.shield_expiry)])
	if not is_finite(sb.player.shield_expiry):
		fails += 1
	sb.end_player_turn()
	while not sb.is_player_turn() and not sb.is_finished():
		sb.step()
	print("block shield after a window=%.2f (should be 0)" % sb.player.shield)
	if sb.player.shield != 0.0:
		fails += 1

	var ab = BattleCore.new()
	ab.setup(&"wood_sword", [&"skeleton"], 20.0, [], 6)
	ab.start()
	while not ab.is_player_turn() and not ab.is_finished():
		ab.step()
	var apple = Content.card(&"golden_apple")
	ab.energy = 3
	ab.hand.append(apple)
	ab.play_card(apple, null)
	var s1: float = ab.player.shield
	ab.end_player_turn()
	while not ab.is_player_turn() and not ab.is_finished():
		ab.step()
	print("apple shield %.2f -> %.2f (should stay > 0)" % [s1, ab.player.shield])
	if ab.player.shield <= 0.0:
		fails += 1

	# --- 1.7 横扫只打相邻站位 ---
	var cb = BattleCore.new()
	cb.setup(&"wood_sword", [&"zombie", &"zombie", &"zombie", &"zombie"], 20.0, [], 9)
	cb.start()
	while not cb.is_player_turn() and not cb.is_finished():
		cb.step()
	var alive0: Array = cb.alive_enemies()
	for e in alive0:
		e.clear_shield()
	var target = null
	for e in alive0:
		if e.slot == 1:
			target = e
	var atk = Content.card(&"attack")
	cb.energy = 3
	cb.hand.append(atk)
	cb.play_card(atk, target)
	var line := ""
	for e in alive0:
		line += "[slot%d hp%.2f] " % [e.slot, e.hp]
	print("cleave: ", line)
	for e in alive0:
		if e.slot == 3 and e.hp != 20.0:
			fails += 1

	# --- 1.8 横扫无视空气：站位 1 空着时，0 和 2 互为相邻 ---
	var gb = BattleCore.new()
	gb.setup(&"wood_sword", [&"zombie", &"zombie", &"zombie", &"zombie"], 20.0, [], 11)
	gb.start()
	while not gb.is_player_turn() and not gb.is_finished():
		gb.step()
	var aliveg: Array = gb.alive_enemies()
	for e in aliveg:
		e.clear_shield()
	var middle = null
	for e in aliveg:
		if e.slot == 2:
			middle = e
	# 先秒掉站位 1 的怪，制造空洞
	var gone = null
	for e in aliveg:
		if e.slot == 1:
			gone = e
	if gone != null:
		gone.hp = 0.0
		gone.alive = false
	var atk2 = Content.card(&"attack")
	gb.energy = 3
	gb.hand.append(atk2)
	gb.play_card(atk2, middle)
	var line2 := ""
	for e in aliveg:
		if e.is_alive():
			line2 += "[slot%d hp%.2f] " % [e.slot, e.hp]
	print("cleave over gap: ", line2)
	var slot0_hp := -1.0
	var slot3_hp := -1.0
	for e in aliveg:
		if e.slot == 0:
			slot0_hp = e.hp
		if e.slot == 3:
			slot3_hp = e.hp
	if abs(slot0_hp - 19.0) > 0.01 or abs(slot3_hp - 19.0) > 0.01:
		fails += 1

	# --- 1.9 起手牌有 12 张，包含水桶和金苹果 ---
	var deck_ids: Array = []
	for id in Content.STARTING_DECK:
		deck_ids.append(String(id))
	print("starting deck size=%d has_bucket=%s has_apple=%s has_milk=%s" % [
		deck_ids.size(), deck_ids.has("bucket"), deck_ids.has("golden_apple"), deck_ids.has("milk")
	])
	if deck_ids.size() != 13 or not deck_ids.has("bucket") or not deck_ids.has("golden_apple") or not deck_ids.has("milk"):
		fails += 1

	# --- 1.95 小麦面包有卡面图 ---
	var cv = load("res://src/ui/card_view.gd")
	var art: Dictionary = cv.CARD_ART
	print("bread_free art=%s" % art.get(&"bread_free", "MISSING"))
	if not art.has(&"bread_free"):
		fails += 1

	# --- 1.97 中毒 ---
	var pb = BattleCore.new()
	pb.setup(&"wood_sword", [&"zombie"], 20.0, [], 21)
	pb.start()
	pb.time_now = 100.0
	pb.apply_status(pb.player, &"poison", 2)
	var hp0: float = pb.player.hp
	pb.time_now = 140.0
	pb._settle_statuses(pb.player)
	var d1: float = hp0 - pb.player.hp
	var left1: int = int(pb.player.statuses[0]["turns"]) if pb.player.statuses.size() > 0 else -1
	print("poison after 40AV: %.2f (expect 0.80) turns=%d (回合结束才 -1)" % [d1, left1])
	if abs(d1 - 0.8) > 0.011 or left1 != 2:
		fails += 1
	pb._end_turn_statuses(pb.player)
	var left_mid: int = int(pb.player.statuses[0]["turns"]) if pb.player.statuses.size() > 0 else -1
	if left_mid != 1:
		print("poison end-turn turns=%d (expect 1)" % left_mid)
		fails += 1
	var hp1: float = pb.player.hp
	pb.time_now = 240.0
	pb._settle_statuses(pb.player)
	var d2: float = hp1 - pb.player.hp
	var left2: int = pb.player.statuses.size()
	pb._end_turn_statuses(pb.player)
	print("poison after 100AV: %.2f (expect 2.00) during=%d after_end=%d" % [d2, left2, pb.player.statuses.size()])
	if abs(d2 - 2.0) > 0.011 or left2 != 1 or pb.player.statuses.size() != 0:
		fails += 1

	# 刷新不叠加
	pb.apply_status(pb.player, &"poison", 2)
	pb.apply_status(pb.player, &"poison", 2)
	print("poison refresh entries=%d" % pb.player.statuses.size())
	if pb.player.statuses.size() != 1:
		fails += 1

	# 最低降到 1
	pb.player.hp = 1.5
	pb.apply_status(pb.player, &"poison", 1)
	pb.time_now += 500.0
	pb._settle_statuses(pb.player)
	print("poison floor hp=%.2f (expect 1.00)" % pb.player.hp)
	if abs(pb.player.hp - 1.0) > 0.011:
		fails += 1

	# 洞穴蜘蛛数据
	var cs = Content.enemy(&"cave_spider")
	print("cave_spider hp=%.0f atk=%.0f spd=%.0f poison=%d" % [cs.max_hp, cs.attack, cs.speed_min, cs.poison_turns])
	if cs.max_hp != 12.0 or cs.attack != 2.0 or cs.speed_min != 135.0 or cs.poison_turns != 2:
		fails += 1

	# --- 1.96 力量 / 迅捷 / 抗性 ---
	var xb = BattleCore.new()
	xb.setup(&"wood_sword", [&"zombie"], 20.0, [], 41)
	xb.apply_status(xb.player, &"strength", 9, 1)
	var s1d: float = xb._with_strength(xb.player, 10.0)
	xb.apply_status(xb.player, &"strength", 9, 2)
	var s2d: float = xb._with_strength(xb.player, 10.0)
	xb.apply_status(xb.player, &"strength", 9, 3)
	var s3d: float = xb._with_strength(xb.player, 10.0)
	print("strength 10 -> %.2f / %.2f / %.2f (expect 14 / 19.20 / 25.96)" % [s1d, s2d, s3d])
	if abs(s1d - 14.0) > 0.01 or abs(s2d - 19.2) > 0.01 or abs(s3d - 25.96) > 0.01:
		fails += 1
	if xb.player.status_level(&"strength") != 3:
		fails += 1

	xb.apply_status(xb.player, &"haste", 9, 5)
	print("haste5 speed=%.1f (base %.1f, expect x2)" % [xb.player.speed, xb.player.base_speed])
	if abs(xb.player.speed - xb.player.base_speed * 2.0) > 0.01:
		fails += 1

	xb.apply_status(xb.player, &"resistance", 9, 4)
	var r4: float = xb._with_resistance(xb.player, 10.0)
	print("resistance4 10 -> %.2f (expect 2.00)" % r4)
	if abs(r4 - 2.0) > 0.01:
		fails += 1

	# 中毒等级：3 级每 12.5 行动值 1 伤
	var lb2 = BattleCore.new()
	lb2.setup(&"wood_sword", [&"zombie"], 20.0, [], 43)
	lb2.time_now = 0.0
	lb2.apply_status(lb2.player, &"poison", 2, 3)
	var php: float = lb2.player.hp
	lb2.time_now = 50.0
	lb2._settle_statuses(lb2.player)
	print("poison L3 50AV -> %.2f (expect 4.00)" % [php - lb2.player.hp])
	if abs((php - lb2.player.hp) - 4.0) > 0.01:
		fails += 1

	# 限定牌用过后本场不再被抽出
	var qb = BattleCore.new()
	qb.setup(&"wood_sword", [&"zombie", &"zombie"], 20.0, [], 44)
	qb.start()
	while not qb.is_player_turn() and not qb.is_finished():
		qb.step()
	var bucket = Content.card(&"bucket")
	qb.energy = 3
	qb.hand.append(bucket)
	qb.play_card(bucket, qb.alive_enemies()[0])
	var still := false
	for c in qb.draw_pile:
		if c.id == &"bucket":
			still = true
	for c in qb.discard_pile:
		if c.id == &"bucket":
			still = true
	print("bucket still drawable=%s" % still)
	if still:
		fails += 1

	# --- 1.98 怪物编号 ---
	var nb = BattleCore.new()
	nb.setup(&"wood_sword", [&"zombie", &"zombie", &"skeleton"], 20.0, [], 31)
	var names: Array = []
	for e in nb.enemies:
		names.append(e.display_name)
	print("names=", names)
	if names.size() != 3 or names[0] != "僵尸1" or names[1] != "僵尸2" or names[2] != "小白1":
		fails += 1

	# --- 1.99 牛奶清除状态 ---
	var mb = BattleCore.new()
	mb.setup(&"wood_sword", [&"zombie"], 20.0, [], 32)
	mb.start()
	while not mb.is_player_turn() and not mb.is_finished():
		mb.step()
	mb.apply_status(mb.player, &"poison", 2)
	var milk = Content.card(&"milk")
	mb.energy = 3
	mb.hand.append(milk)
	var mok: bool = mb.play_card(milk, null)
	print("milk played=%s statuses=%d cost=%d" % [mok, mb.player.statuses.size(), milk.cost])
	if not mok or mb.player.statuses.size() != 0 or milk.cost != 1:
		fails += 1

	# 首领关随机
	var sp_count := 0
	var rrs = load("res://src/core/run_state.gd").new()
	for i in range(200):
		rrs.node_index = 8
		var es: Array = rrs.enemies_for_node()
		if es.has(&"super_spider"):
			sp_count += 1
	print("boss roll: super_spider %d / 200" % sp_count)
	if sp_count < 60 or sp_count > 140:
		fails += 1

	# --- 超级蜘蛛咬击：中毒最高 2 级 ---
	var ssb = BattleCore.new()
	ssb.setup(&"wood_sword", [&"super_spider"], 20.0, [], 51)
	ssb.start()
	var ssb_boss = ssb.alive_enemies()[0]
	var maxlv := 0
	for i in range(80):
		ssb.player.hp = 20.0
		ssb._super_spider_act(ssb_boss)
		maxlv = max(maxlv, ssb.player.status_level(&"poison"))
	print("super spider poison max level=%d (expect 2)" % maxlv)
	if maxlv != 2:
		fails += 1

	# --- 区域 1 不出事件 ---
	var n1 = load("res://src/core/run_state.gd").new()
	var ev1 := false
	for i in range(50):
		n1.node_index = 1
		n1.event_rolled_node = -1
		n1.ensure_node_event()
		if n1.node_has_event:
			ev1 = true
	print("node1 has_event=%s (expect false)" % ev1)
	if ev1:
		fails += 1

	# --- 新事件字段 ---
	var rng2 := RandomNumberGenerator.new()
	var rn = load("res://src/core/run_state.gd").new()
	var rotten = EventsE.EVENTS[&"rotten_fan"]["nodes"]["intro"]["options"][2]
	var ro = EventsE.resolve(rotten, rn, rng2)
	print("rotten max_hp=%d reward=%s (expect -2, iron2 carrot2)" % [ro["max_hp"], ro["reward"]])
	if ro["max_hp"] != -2 or int(ro["reward"].get("iron", 0)) != 2:
		fails += 1

	var pr = EventsE.EVENTS[&"priest"]["nodes"]["a"]["options"][0]
	var po = EventsE.resolve(pr, rn, rng2)
	print("priest next_status=%s (expect strength 2 turns lv2)" % str(po["next_status"]))
	if po["next_status"].get("id", "") != "strength" or int(po["next_status"].get("level", 0)) != 2:
		fails += 1

	var sc = EventsE.EVENTS[&"spider_cave"]["nodes"]["a"]["options"][0]
	var so = EventsE.resolve(sc, rn, rng2)
	print("spider cave battle=%s enemies=%d delay=%.2f" % [
		so["battle"], so["battle_enemies"].size(), so["battle_delay"]])
	if not so["battle"] or so["battle_enemies"].size() != 3 or abs(so["battle_delay"] - 0.3) > 0.01:
		fails += 1

	# --- 绿宝石掉落 ---
	var gmb = BattleCore.new()
	gmb.setup(&"diamond_sword", [&"zombie"], 20.0, [], 61)
	var drops := 0
	var tot := 0
	for i in range(1000):
		gmb.gems_earned = 0
		gmb._on_enemy_death(gmb.enemies[0])
		if gmb.gems_earned > 0:
			drops += 1
			tot += gmb.gems_earned
	print("emerald drop=%.2f avg=%d (expect 1.00 / 15)" % [drops / 1000.0, tot / max(drops, 1)])
	if drops != 1000 or (tot / max(drops, 1)) < 10 or (tot / max(drops, 1)) > 20:
		fails += 1

	# --- 附魔：级别映射 ---
	print("sharpness T1=%s T2=%s T3=%s (expect [1,2] [2,3,4] [4,5])" % [
		str(EnchantsD.ranks_in_tier(&"sharpness", 1)),
		str(EnchantsD.ranks_in_tier(&"sharpness", 2)),
		str(EnchantsD.ranks_in_tier(&"sharpness", 3))])
	if EnchantsD.ranks_in_tier(&"sharpness", 1) != [1, 2] \
			or EnchantsD.ranks_in_tier(&"sharpness", 2) != [2, 3, 4] \
			or EnchantsD.ranks_in_tier(&"sharpness", 3) != [4, 5]:
		fails += 1
	print("sweeping T1=%s T2=%s T3=%s (expect [1] [2] [3])" % [
		str(EnchantsD.ranks_in_tier(&"sweeping", 1)),
		str(EnchantsD.ranks_in_tier(&"sweeping", 2)),
		str(EnchantsD.ranks_in_tier(&"sweeping", 3))])
	if EnchantsD.ranks_in_tier(&"sweeping", 1) != [1] \
			or EnchantsD.ranks_in_tier(&"sweeping", 3) != [3]:
		fails += 1

	# 互斥与武器线
	var spool: Array = EnchantsD.candidates(1, &"sword", {&"sharpness": 3})
	var sids: Array = []
	for o in spool:
		sids.append(String(o["id"]))
	print("sword pool ids with sharpness=%s" % str(sids))
	if sids.has("smite") or sids.has("bane"):
		fails += 1
	var apool: Array = EnchantsD.candidates(1, &"axe", {})
	var aids: Array = []
	for o in apool:
		aids.append(String(o["id"]))
	print("axe pool ids=%s (expect sharpness+efficiency)" % str(aids))
	if not aids.has("sharpness") or not aids.has("efficiency"):
		fails += 1
	for a in aids:
		if a != "sharpness" and a != "efficiency":
			fails += 1

	# 伤害结算顺序：基础 -> 魔咒
	var eb = BattleCore.new()
	eb.setup(&"diamond_sword", [&"zombie", &"spider"], 20.0, [], 71, 0.0, {&"sharpness": 2, &"bane": 3})
	var ez = eb.enemies[0]
	var es = eb.enemies[1]
	var base_d: float = Content.weapon(&"diamond_sword").damage
	var want_z: float = base_d + 0.5 * 2.0
	var want_s: float = base_d + 0.5 * 2.0 + 1.0 * 3.0
	print("dmg zombie=%.2f (expect %.2f) spider=%.2f (expect %.2f)" % [
		eb._attack_damage(ez, 1.0), want_z, eb._attack_damage(es, 1.0), want_s])
	if abs(eb._attack_damage(ez, 1.0) - want_z) > 0.01 or abs(eb._attack_damage(es, 1.0) - want_s) > 0.01:
		fails += 1

	# 横扫之刃：25% + 2 级 = 55%
	var cb2 = BattleCore.new()
	cb2.setup(&"diamond_sword", [&"zombie"], 20.0, [], 72, 0.0, {&"sweeping": 2})
	print("cleave ratio=%.2f (expect 0.55)" % cb2.cleave_ratio())
	if abs(cb2.cleave_ratio() - 0.55) > 0.001:
		fails += 1

	# 效率：钻石斧 80 速 + 3 级 = 99.2
	var fb = BattleCore.new()
	fb.setup(&"diamond_axe", [&"zombie"], 20.0, [], 73, 0.0, {&"efficiency": 3})
	var want_spd: float = Content.weapon(&"diamond_axe").speed * 1.15
	print("efficiency L3 speed=%.1f (expect %.1f)" % [fb.player.speed, want_spd])
	if abs(fb.player.speed - want_spd) > 0.05:
		fails += 1

	# 横扫只看主目标最终伤害：溅射目标自己的抗性不再打折
	var wb = BattleCore.new()
	wb.setup(&"diamond_sword", [&"zombie", &"zombie"], 20.0, [], 81)
	var wmain = wb.enemies[0]
	var wside = wb.enemies[1]
	wb.apply_status(wside, &"resistance", 9, 4)
	var wdmg: float = wb._attack_damage(wmain, 1.0)
	var wfinal: float = wb._with_resistance(wmain, wdmg)
	var wbefore: float = wside.hp
	wb._deal_to_enemy(wside, wfinal * wb.cleave_ratio(), false, false)
	var wcleave: float = wbefore - wside.hp
	print("cleave vs resist target=%.2f (expect 1.75, 旧逻辑会是 1.00)" % wcleave)
	if abs(wcleave - wdmg * 0.25) > 0.02:
		fails += 1

	# 初始绿宝石 + 第 6 节点必有附魔
	var fr = load("res://src/core/run_state.gd").new()
	fr.new_run(&"wood_sword")
	print("new run emerald=%d (expect 50)" % fr.emerald)
	if fr.emerald != 50:
		fails += 1
	fr.node_index = 6
	fr.event_rolled_node = -1
	fr.ensure_node_event()
	print("node6 enchant=%s (expect true)" % fr.node_has_enchant)
	if not fr.node_has_enchant:
		fails += 1
	var any_ench := false
	for i in range(40):
		fr.node_index = 7
		fr.event_rolled_node = -1
		fr.ensure_node_event()
		if fr.node_has_enchant:
			any_ench = true
	print("node7 enchant ever=%s (每节点 5%%，出现属正常)" % any_ench)

	# 附魔只能升不能降
	var own3 := {&"sharpness": 3}
	var p1: Array = EnchantsD.candidates(1, &"sword", own3)
	var p3: Array = EnchantsD.candidates(3, &"sword", own3)
	var p1_has := false
	var p3_ranks: Array = []
	for o in p1:
		if o["id"] == &"sharpness":
			p1_has = true
	for o in p3:
		if o["id"] == &"sharpness":
			p3_ranks.append(int(o["rank"]))
	print("own sharp3: T1 has sharpness=%s (expect false)  T3 sharpness ranks=%s (expect [4,5])" % [p1_has, str(p3_ranks)])
	if p1_has or p3_ranks != [4, 5]:
		fails += 1

	# 满级后不再出现
	var own5 := {&"sharpness": 5}
	var maxed := false
	for tier in [1, 2, 3]:
		for o in EnchantsD.candidates(tier, &"sword", own5):
			if o["id"] == &"sharpness":
				maxed = true
	print("own sharp5: sharpness still offered=%s (expect false)" % maxed)
	if maxed:
		fails += 1

	# 经验与等级
	var xr = load("res://src/core/run_state.gd").new()
	xr.new_run(&"wood_sword")
	var pts := [0, 9, 10, 24, 25, 44, 45]
	var want := [0, 0, 1, 1, 2, 2, 3]
	var got: Array = []
	for i in range(pts.size()):
		xr.xp = int(pts[i])
		got.append(xr.level())
	print("level by xp%s = %s (expect %s)" % [str(pts), str(got), str(want)])
	if got != want:
		fails += 1

	xr.new_run(&"wood_sword")
	var hp0x: float = xr.max_hp
	xr.add_xp(10)
	var after1: float = xr.max_hp
	xr.add_xp(15)
	var after2: float = xr.max_hp
	print("maxhp 20 -> after L1 %.0f -> after L2 %.0f (expect 20 / 22)" % [after1, after2])
	if abs(after1 - hp0x) > 0.01 or abs(after2 - (hp0x + 2.0)) > 0.01:
		fails += 1

	# 1 级抽牌 +1，3 级 4 费
	var b0 = BattleCore.new()
	b0.setup(&"wood_sword", [&"zombie"], 20.0, [], 91, 0.0, {}, 0)
	var b1 = BattleCore.new()
	b1.setup(&"wood_sword", [&"zombie"], 20.0, [], 92, 0.0, {}, 1)
	var b3 = BattleCore.new()
	b3.setup(&"wood_sword", [&"zombie"], 20.0, [], 93, 0.0, {}, 3)
	print("draw L0=%d L1=%d / energy L0=%d L3=%d (expect 5/6, 3/4)" % [
		b0.draw_count, b1.draw_count, b0.max_energy, b3.max_energy])
	if b1.draw_count != 6 or b0.draw_count != 5 or b0.max_energy != 3 or b3.max_energy != 4:
		fails += 1

	# 铁剑僵尸的实际概率
	var zb = BattleCore.new()
	zb.setup(&"wood_sword", [&"zombie"], 20.0, [], 1)
	var sw := 0
	var baby := 0
	var tot2 := 20000
	for i in range(tot2):
		var ze = zb._make_enemy(&"zombie", 0.5)
		var zeid := String(ze.enemy_data.id)
		if zeid == "zombie_sword":
			sw += 1
		elif zeid == "baby_zombie":
			baby += 1
	var rate: float = float(sw) / float(tot2)
	var baby_rate: float = float(baby) / float(tot2)
	print("zombie variant sword=%.4f baby=%.4f (expect ~0.05 / ~0.05)" % [rate, baby_rate])
	if abs(rate - 0.05) > 0.01 or abs(baby_rate - 0.05) > 0.01:
		fails += 1

	# 着火：回合开始 2 点，盔甲不减免；回合结束才扣回合
	var burnb = BattleCore.new()
	burnb.setup(&"wood_sword", [&"zombie"], 20.0, [], 51, 0.0, {}, 0, 100.0)
	burnb.apply_status(burnb.player, &"burn", 2, 1)
	var fhp0: float = burnb.player.hp
	burnb._settle_statuses(burnb.player)
	var fturns: int = int(burnb.player.statuses[0]["turns"]) if burnb.player.statuses.size() > 0 else -1
	print("burn tick loss=%.2f turns=%d (expect 2.00 / 2)" % [fhp0 - burnb.player.hp, fturns])
	if abs((fhp0 - burnb.player.hp) - 2.0) > 0.01 or fturns != 2:
		fails += 1
	burnb._end_turn_statuses(burnb.player)

	# 火焰附加：剑攻击挂燃烧，横扫目标也挂
	var fab = BattleCore.new()
	fab.setup(&"diamond_sword", [&"zombie", &"zombie", &"zombie"], 20.0, [], 52, 0.0, {&"fire_aspect": 2}, 0, 0.0)
	fab.start()
	while not fab.is_player_turn() and not fab.is_finished():
		fab.step()
	for e in fab.alive_enemies():
		e.clear_shield()
	fab.energy = 3
	var fatk = Content.card(&"attack")
	fab.hand.append(fatk)
	var mid = fab.alive_enemies()[1]
	var okf: bool = fab.play_card(fatk, mid)
	var burned := 0
	for e in fab.alive_enemies():
		if e.status_level(&"burn") > 0:
			burned += 1
	var mturns: int = -1
	for st in mid.statuses:
		if st["id"] == &"burn":
			mturns = int(st["turns"])
	print("fire_aspect play=%s burned=%d mid_burn_turns=%d (expect true / 3 / 2)" % [okf, burned, mturns])
	if not okf or burned < 2 or mturns != 2:
		fails += 1

	# 腐肉牌：战斗内生命上限 -1，并发出“永久生命上限变化”事件
	var rotb = BattleCore.new()
	rotb.setup(&"wood_sword", [&"zombie"], 20.0, [], 53)
	rotb.start()
	while not rotb.is_player_turn() and not rotb.is_finished():
		rotb.step()
	rotb.energy = 3
	var rotcard = Content.card(&"rotten_flesh")
	rotb.hand.append(rotcard)
	rotb.play_card(rotcard, null)
	var rotlost := 0.0
	for rev in rotb.drain_events():
		if rev["type"] == "permanent_max_hp_lost":
			rotlost += float(rev["data"].get("amount", 0.0))
	print("rotten card max=%.1f lost_event=%.1f (expect 19.0 / 1.0)" % [rotb.player.max_hp, rotlost])
	if abs(rotb.player.max_hp - 19.0) > 0.01 or abs(rotlost - 1.0) > 0.01:
		fails += 1

	# 难度：简单 8 / 普通 12 / 困难 16；怪物强度随节点 +10%/节点，封顶 +50% / +100%
	var dr = load("res://src/core/run_state.gd").new()
	dr.new_run(&"wood_sword", &"normal")
	var dn: int = dr.max_node
	var m1: float = dr.enemy_mult()
	dr.node_index = 6
	var m6: float = dr.enemy_mult()
	dr.new_run(&"wood_sword", &"hard")
	var hn: int = dr.max_node
	dr.node_index = 11
	var h11: float = dr.enemy_mult()
	print("difficulty normal=%d n1 x%.2f n6 x%.2f hard=%d n11 x%.2f (expect 12 1.00 1.50 16 2.00)" % [dn, m1, m6, hn, h11])
	if dn != 12 or abs(m1 - 1.0) > 0.001 or abs(m6 - 1.5) > 0.001 or hn != 16 or abs(h11 - 2.0) > 0.001:
		fails += 1

	# --- 2. 存档往返 ---
	var rs = load("res://src/core/run_state.gd").new()
	rs.new_run(&"wood_axe")
	rs.node_index = 5
	rs.iron = 3
	rs.diamond = 2
	rs.gunpowder = 1
	rs.carrot = 4
	rs.max_hp = 23.0
	rs.pre_battle_shield = 5.0
	rs.emerald = 42
	rs.extra_cards = [&"tnt", &"carrot", &"carrot"]
	rs.at_rest = true
	rs.event_nodes = [2, 4]
	rs.node_has_event = true
	rs.rest_chest_rolled_node = 5
	rs.rest_chest_available = true
	rs.save_run()

	var rs2 = load("res://src/core/run_state.gd").new()
	var loaded: bool = rs2.load_save()
	print("save loaded=%s node=%d wx=%s iron=%d hp=%.0f cards=%s at_rest=%s" % [
		loaded, rs2.node_index, rs2.weapon_id, rs2.iron, rs2.max_hp, rs2.extra_cards, rs2.at_rest
	])
	if rs2.emerald != 42:
		fails += 1
		print("emerald NOT persisted: ", rs2.emerald)
	if rs2.event_nodes.size() != 2 or not rs2.node_has_event:
		fails += 1
		print("event_nodes NOT persisted: ", rs2.event_nodes, " has_event=", rs2.node_has_event)
	if rs2.rest_chest_rolled_node != 5 or not rs2.rest_chest_available:
		fails += 1
		print("rest chest NOT persisted: ", rs2.rest_chest_rolled_node, " avail=", rs2.rest_chest_available)
	if not loaded or rs2.node_index != 5 or String(rs2.weapon_id) != "wood_axe" \
			or rs2.iron != 3 or rs2.extra_cards.size() != 3 or not rs2.at_rest:
		fails += 1
	if rs2.continue_scene() != "res://src/ui/rest_scene.tscn":
		fails += 1

	rs2.clear_save()
	print("cleared has_save=%s" % rs2.has_save())
	if rs2.has_save():
		fails += 1

	print("SELFTEST fails=%d" % fails)
	quit(0 if fails == 0 else 1)
