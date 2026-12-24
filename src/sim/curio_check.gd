extends SceneTree

const RunStateScript = preload("res://src/core/run_state.gd")
const BattleCore = preload("res://src/core/battle_core.gd")
const Content = preload("res://src/data/content.gd")
const Curios = preload("res://src/data/curios.gd")
const Combatant = preload("res://src/core/combatant.gd")

func _initialize() -> void:
	var fails := 0
	var rs = RunStateScript.new()
	rs.new_run(&"wood_sword")
	rs.emerald = 1000
	rs.iron = 3
	rs.diamond = 3
	rs.gunpowder = 3
	rs.carrot = 3

	# 逐项尝试获取，检查不报错与主要副作用
	for id in Curios.ORDER:
		if id == &"music_disc_5" or id == &"disc_copy":
			continue
		var t = RunStateScript.new()
		t.new_run(&"wood_sword")
		t.emerald = 1000
		t.iron = 3
		t.diamond = 3
		t.gunpowder = 3
		t.carrot = 3
		var ok: bool = t.acquire_curio(id)
		print("ACQ %s ok=%s owned=%s emerald=%d hp=%.0f cards=%d ench=%s" % [id, ok, t.has_curio(id), t.emerald, t.max_hp, t.extra_cards.size(), str(t.enchants)])
		if not ok:
			fails += 1

	# 四碎片 + 原片 -> 五音
	var t2 = RunStateScript.new()
	t2.new_run(&"wood_sword")
	t2.emerald = 1000
	# 6 个碎片：随机失去 1 个后仍至少有 5 个，能稳定触发五音
	t2.curios = [&"disc_fragment_5", &"disc_copy", &"disc_copy", &"disc_copy", &"disc_copy", &"disc_copy"]
	t2._curio_trigger_disc_fragment()
	print("DISC5 music=%s total_frag=%d emerald=%d notices=%d" % [t2.has_curio(&"music_disc_5"), t2.curio_count(&"disc_fragment_5") + t2.curio_count(&"disc_copy"), t2.emerald, t2.notice_log.size()])
	if not t2.has_curio(&"music_disc_5"):
		fails += 1
	var has_five_gem_notice := false
	for msg in t2.notice_log:
		if String(msg).contains("五音：获得 100 绿宝石"):
			has_five_gem_notice = true
	if not has_five_gem_notice:
		fails += 1

	# 商店奇物库存
	var t3 = RunStateScript.new()
	t3.new_run(&"wood_sword")
	t3.node_index = 4
	t3.node_has_shop = true
	t3.begin_shop_curios()
	print("SHOP curio_offer=%s node=%d" % [str(t3.curio_shop_offer), t3.curio_shop_node])
	if t3.curio_shop_offer.is_empty():
		fails += 1

	# 护盾多来源：一个 1 行动到期，一个 3 行动到期
	var c = Combatant.new()
	c.is_player = true
	c.add_shield(5.0, 100.0, "a")
	c.add_shield(16.0, 300.0, "b")
	c.expire_shields(100.0)
	print("SHIELD after expire total=%.0f entries=%d" % [c.shield, c.shield_entries.size()])
	if abs(c.shield - 16.0) > 0.01:
		fails += 1
	var absorbed: float = c.absorb_shield(6.0)
	print("SHIELD absorbed=%.0f remain=%.0f" % [absorbed, c.shield])
	if abs(c.shield - 10.0) > 0.01:
		fails += 1

	# 战斗快照
	var t4 = RunStateScript.new()
	t4.new_run(&"wood_sword")
	t4.curios = [&"majang", &"copper_bulb", &"suspicious_stew", &"lead", &"music_disc_cat", &"flint_and_steel", &"copper_boots", &"crafter", &"emerald_bed"]
	t4.emerald = 350
	t4.last_enemies = [&"zombie", &"zombie"]
	t4.node_index = 2
	t4.max_node = 8
	t4.prepare_battle_curios()
	print("SNAP %s active=%s" % [str(t4.curio_battle_snapshot), t4.curio_battle_active])
	if not t4.curio_battle_active or int(t4.curio_battle_snapshot.get("mahjong_gain", 0)) != 1:
		fails += 1
	if str(t4.curio_battle_snapshot.get("lead_index", -1)) == "-1":
		fails += 1

	# 牛爷爷胜利提交 + 麻将上限
	var t5 = RunStateScript.new()
	t5.new_run(&"wood_sword")
	t5.curios = [&"crafter", &"majang"]
	t5.last_enemies = [&"zombie"]
	t5.node_index = 2
	t5.max_node = 8
	t5.prepare_battle_curios()
	t5.commit_battle_curios(4, false)
	print("COMMIT crafter_cost=%d maxhp=%.0f mahjong=%.0f extra=%d active=%s" % [
		t5.curio_counter(&"crafter", "cost"), t5.max_hp, t5.curio_max_hp_bonus, t5.extra_cards.size(), t5.curio_battle_active])
	if t5.curio_counter(&"crafter", "cost") != 4 or t5.extra_cards.size() != 3 or t5.curio_max_hp_bonus != 1.0:
		fails += 1

	# 失去牛爷爷 / 麻将
	t5.lose_curio(&"crafter")
	t5.lose_curio(&"majang")
	print("LOSE crafter=%s mahjong=%s maxhp=%.0f bonus=%.0f" % [t5.has_curio(&"crafter"), t5.has_curio(&"majang"), t5.max_hp, t5.curio_max_hp_bonus])
	if t5.has_curio(&"crafter") or t5.has_curio(&"majang") or abs(t5.max_hp - 20.0) > 0.01:
		fails += 1

	# 重生锚
	var b = BattleCore.new()
	b.setup(&"wood_sword", [&"zombie"], 20.0, [], 0)
	b.start()
	b.curio_respawn_anchor_available = true
	for e in b.enemies:
		e.armor = 0.0
	b.player.hp = 0.0
	b.player.alive = false
	b._check_finish()
	print("ANCHOR win=%s used=%s" % [b.is_player_win(), b.curio_respawn_anchor_used])
	if not b.is_player_win() or not b.curio_respawn_anchor_used:
		fails += 1

	# 五音之后池子移除唱片碎片
	if t2.curio_pool_available().has(&"disc_fragment_5"):
		fails += 1

	# 小猫唱片胜利提交后损毁；铜光/流浪达到次数后损毁
	var t9 = RunStateScript.new()
	t9.new_run(&"wood_sword")
	t9.curios = [&"music_disc_cat", &"copper_bulb", &"lead"]
	t9.curio_state = {"copper_bulb": {"battles": 2}, "lead": {"battles": 1}}
	t9.last_enemies = [&"zombie"]
	t9.node_index = 2
	t9.max_node = 8
	t9.prepare_battle_curios()
	t9.commit_battle_curios(0, true)
	print("DESTROY cat=%s copper=%s lead=%s destroyed=%s" % [
		t9.has_curio(&"music_disc_cat"), t9.has_curio(&"copper_bulb"), t9.has_curio(&"lead"), str(t9.curios_destroyed)])
	if t9.has_curio(&"music_disc_cat") or t9.has_curio(&"copper_bulb") or t9.has_curio(&"lead"):
		fails += 1
	if not t9.curios_destroyed.has(&"music_disc_cat") or not t9.curios_destroyed.has(&"copper_bulb") or not t9.curios_destroyed.has(&"lead"):
		fails += 1
	t9.clear_battle_curio_snapshot()

	# 战斗开始时的 2 回合正面状态：覆盖 2 个完整回合
	var b2 = BattleCore.new()
	b2.setup(&"wood_sword", [&"zombie"], 20.0, [], 0)
	b2.apply_status(b2.player, &"resistance", 2, 1, false, true)
	b2._begin_player_turn()
	var r1: int = _turns_of(b2.player, &"resistance")
	b2.end_player_turn()
	var r2: int = _turns_of(b2.player, &"resistance")
	b2._begin_player_turn()
	var r3: int = _turns_of(b2.player, &"resistance")
	b2.end_player_turn()
	b2._begin_player_turn()
	var r4: int = _turns_of(b2.player, &"resistance")
	print("BATTLE_START_STATUS t1=%d after_end=%d t2=%d t3=%d" % [r1, r2, r3, r4])
	if r1 != 2 or r2 != 2 or r3 != 1 or r4 != 0:
		fails += 1

	# 小猫先于护盾触发；第二次苦力怕正常伤害
	var b3 = BattleCore.new()
	b3.setup(&"wood_sword", [&"creeper", &"creeper"], 20.0, [], 0)
	b3.start()
	b3.curio_cat_available = true
	b3.player.add_shield(5.0, INF, "test")
	var c1 = b3.enemies[0]
	var c2 = b3.enemies[1]
	var hp_before: float = b3.player.hp
	b3._take_enemy_turn(c1)
	var hp1: float = b3.player.hp
	var sh1: float = b3.player.shield
	var used1: bool = b3.curio_cat_used
	b3._take_enemy_turn(c2)
	var hp2: float = b3.player.hp
	print("CAT hp %.0f->%.0f shield_after_first=%.0f used=%s second_hp=%.0f" % [hp_before, hp1, sh1, used1, hp2])
	if abs(hp1 - hp_before) > 0.01 or abs(sh1 - 5.0) > 0.01 or not used1 or hp2 >= hp1:
		fails += 1

	# TNT 不再无视护盾，且不吃奇物增伤（仍吃护甲/抗性）
	var b4 = BattleCore.new()
	b4.setup(&"wood_sword", [&"zombie"], 20.0, [Content.card(&"tnt")], 0)
	b4.start()
	while not b4.is_player_turn() and not b4.is_finished():
		b4.step()
	var ez = b4.enemies[0]
	ez.clear_shield()
	ez.add_shield(10.0, INF, "test")
	ez.armor = 50.0
	ez.hp = 100.0
	ez.max_hp = 100.0
	b4.curio_damage_bonus = 0.5
	var tnt = Content.card(&"tnt")
	b4.energy = 3
	b4.hand.append(tnt)
	var tntok: bool = b4.play_card(tnt, null)
	print("TNT ok=%s shield=%.2f hp=%.2f" % [tntok, ez.shield, ez.hp])
	if not tntok or abs(ez.shield - 1.0) > 0.01 or abs(ez.hp - 100.0) > 0.01:
		fails += 1

	# 横扫：主目标扣盾前最终伤害，相邻目标只受护盾影响
	var b5 = BattleCore.new()
	b5.setup(&"wood_sword", [&"zombie", &"zombie", &"zombie"], 20.0, [], 0)
	b5.start()
	while not b5.is_player_turn() and not b5.is_finished():
		b5.step()
	var mid = b5.enemies[1]
	for e in b5.enemies:
		e.clear_shield()
		e.armor = 0.0
		e.hp = 100.0
		e.max_hp = 100.0
	var left = b5.enemies[0]
	var right = b5.enemies[2]
	mid.add_shield(10.0, INF, "test")
	left.add_shield(10.0, INF, "test")
	right.add_shield(10.0, INF, "test")
	b5._do_attack(Content.card(&"attack"), mid)
	print("SWEEP mid_shield=%.2f left=%.2f right=%.2f mid_hp=%.2f" % [mid.shield, left.shield, right.shield, mid.hp])
	if abs(left.shield - 9.25) > 0.01 or abs(right.shield - 9.25) > 0.01 or abs(mid.shield - 7.0) > 0.01:
		fails += 1

	# 五音新节点触发，不应报错
	var t6 = RunStateScript.new()
	t6.new_run(&"wood_sword")
	t6.emerald = 100
	t6.node_index = 4
	t6.curios = [&"music_disc_5"]
	t6.curio_node_triggered = -1
	t6.trigger_new_node_curios()
	print("FIVE_NODE emerald=%d owned=%s node_done=%d" % [t6.emerald, t6.curios, t6.curio_node_triggered])
	if t6.emerald < 200 or t6.curio_node_triggered != 4:
		fails += 1

	# 新节点：枕下/小菜不应重复触发（同一节点再调用一次）
	var before: int = t6.emerald
	t6.trigger_new_node_curios()
	if t6.emerald != before:
		fails += 1

	# 村庄英雄：进入商店触发一次，两个免单项都在
	var t7 = RunStateScript.new()
	t7.new_run(&"wood_sword")
	t7.node_index = 3
	t7.node_has_shop = true
	t7.curios = [&"village_hero"]
	t7.begin_shop_curios()
	print("VILLAGE triggered=%s farmer=%s armorer=%s" % [t7.curio_village_triggered, t7.curio_village_farmer, t7.curio_village_armorer])
	if not t7.curio_village_triggered or t7.curio_village_farmer == "" or t7.curio_village_armorer == "":
		fails += 1

	# 宝石返利：400 触发一次，返还 200
	var t8 = RunStateScript.new()
	t8.new_run(&"wood_sword")
	t8.curios = [&"block_of_emerald"]
	t8.emerald = 0
	var triggered1: bool = t8.curio_shop_add_spend(399)
	var triggered2: bool = t8.curio_shop_add_spend(1)
	var triggered3: bool = t8.curio_shop_add_spend(400)
	print("REBATE one=%s two=%s three=%s emerald=%d" % [triggered1, triggered2, triggered3, t8.emerald])
	if triggered1 or not triggered2 or triggered3 or t8.emerald != 200:
		fails += 1

	# 麻将快照经存档/读档后仍正确提交
	var t12 = RunStateScript.new()
	t12.new_run(&"wood_sword")
	t12.curios = [&"majang"]
	t12.curio_state = {"majang": {"hp": 0}}
	t12.max_hp = 20.0
	t12.last_enemies = [&"zombie"]
	t12.node_index = 2
	t12.max_node = 8
	t12.prepare_battle_curios()
	t12.save_run()
	var t13 = RunStateScript.new()
	var okload: bool = t13.load_save()
	var before_hp: float = t13.max_hp
	t13.commit_battle_curios(0, false)
	print("MAHJONG_LOAD loaded=%s before=%.0f after=%.0f bonus=%.0f active=%s" % [okload, before_hp, t13.max_hp, t13.curio_max_hp_bonus, t13.curio_battle_active])
	if not okload or abs(t13.max_hp - 21.0) > 0.01:
		fails += 1

	# 开局三选一：绿宝石 / 3 随机掉落物 / 3 个奇物中选 1 个，且起始节点不再重复触发进入新节点
	var s1 = RunStateScript.new()
	s1.new_run(&"wood_sword")
	s1.grant_start_reward(&"emerald")
	var s2 = RunStateScript.new()
	s2.new_run(&"wood_sword")
	s2.grant_start_reward(&"materials")
	var mat_total: int = s2.iron + s2.diamond + s2.gunpowder + s2.carrot
	var s3 = RunStateScript.new()
	s3.new_run(&"wood_sword")
	var offers: Array = s3.curio_pick_offers(3)
	var offer_unique := {}
	for oid in offers:
		offer_unique[oid] = true
	var chosen: StringName = offers[0] if not offers.is_empty() else &""
	s3.grant_start_reward(&"curio", chosen)
	print("START_REWARD emerald=%d notices=%d materials=%d offers=%d unique=%d chosen=%s owned=%s node_done=%d" % [
		s1.emerald, s1.notice_log.size(), mat_total, offers.size(), offer_unique.size(), chosen, s3.has_curio(chosen), s3.curio_node_triggered])
	if s1.emerald != 150 or s1.curio_node_triggered != 1 or mat_total != 3 or s2.curio_node_triggered != 1:
		fails += 1
	if offers.size() != 3 or offer_unique.size() != 3 or chosen == &"" or not s3.has_curio(chosen):
		fails += 1

	print("CURIO_CHECK fails=%d" % fails)
	quit(0)


func _turns_of(unit, id: StringName) -> int:
	for st in unit.statuses:
		if st["id"] == id:
			return int(st["turns"])
	return 0
