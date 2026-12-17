extends RefCounted

const Content = preload("res://src/data/content.gd")
## 事件数据。每个事件是一棵对话树。
##
## 节点：  {"text": "正文", "options": [选项...]}
## 选项：  {"label": "文字",
##          "need": {"carrot": 1},      # 只检查有没有，不消耗
##          "cost": {"carrot": 1},      # 消耗
##          "goto": "节点名",            # 直接跳转（无随机）
##          "end": true,                # 直接结束
##          "outcomes": [               # 加权随机结果
##              {"w": 权重, "reward": {"iron": 1}, "cards": ["carrot"],
##               "text": "结果文案", "goto": "节点", "end": true, "battle": true}
##          ]}

const EVENTS := {
	&"mining": {
		"title": "挖矿",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "作为「矿石工艺」最核心的玩法，挖矿历经十余年而不衰，也是长期生存存档发育必备的一环。今天你如往常般下矿，你决定去多深的地方挖矿？",
				"options": [
					{"label": "在 Y=30 处挖矿", "goto": "a"},
					{"label": "在 Y=0 处挖矿", "goto": "b"},
					{"label": "在 Y=-30 处挖矿", "goto": "c"},
				],
			},
			"a": {
				"text": "到了矿洞里，火把的光照着岩壁。你决定：",
				"options": [
					{"label": "挖几个方块", "outcomes": [
						{"w": 50, "reward": {"iron": 1}},
						{"w": 50, "text": "挖了半天，只有一堆圆石。"},
					]},
					{"label": "多挖一些", "outcomes": [
						{"w": 80, "reward": {"iron": 1}},
						{"w": 20, "goto": "d"},
					]},
				],
			},
			"b": {
				"text": "更深的岩层，空气开始变冷。你决定：",
				"options": [
					{"label": "挖几个方块", "outcomes": [
						{"w": 50, "reward": {"diamond": 1}},
						{"w": 50, "text": "挖了半天，只有一堆圆石。"},
					]},
					{"label": "多挖一些", "outcomes": [
						{"w": 80, "reward": {"diamond": 1}},
						{"w": 20, "goto": "d"},
					]},
				],
			},
			"c": {
				"text": "深板岩层，钻石就在眼前。你决定：",
				"options": [
					{"label": "挖几个方块", "outcomes": [
						{"w": 50, "reward": {"iron": 1, "diamond": 1}},
						{"w": 50, "text": "挖了半天，只有一堆圆石。"},
					]},
					{"label": "多挖一些", "outcomes": [
						{"w": 80, "reward": {"iron": 1, "diamond": 1}},
						{"w": 20, "goto": "d"},
					]},
				],
			},
			"d": {
				"text": "很不幸，挖掉面前的方块后，几只怪物冲向了你。你不得不应对：",
				"options": [
					{"label": "进入战斗", "battle": true},
				],
			},
		},
	},
	&"farming": {
		"title": "农业",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "农耕同样是生存发展的必备。你今天也如往常般种地，你决定：",
				"options": [
					{"label": "种点小麦", "end": true, "cards": ["bread_free"]},
					{"label": "种点胡萝卜", "cost": {"carrot": 1}, "end": true,
						"cards": ["carrot", "carrot"]},
				],
			},
		},
	},
	&"spider_cave": {
		"title": "蜘蛛洞",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "这一天你正在探索废弃矿井，但越往前走蜘蛛网越多，已经干扰到了你的行动，你甚至还听到了蜘蛛的嘶嘶声。面对这一状况，你决定：",
				"options": [
					{"label": "前方不宜探索", "end": true, "text": "你退了回去，改天再来。"},
					{"label": "没什么好怕的", "outcomes": [
						{"w": 50, "reward": {"diamond": 2}},
						{"w": 50, "goto": "a"},
					]},
				],
			},
			"a": {
				"text": "很不幸，才往前走了几步，你就被几只洞穴蜘蛛团团围住，你的手脚也被蛛网黏住：",
				"options": [
					{"label": "咬牙战斗", "battle": true,
						"battle_enemies": [&"cave_spider", &"cave_spider", &"cave_spider"],
						"battle_delay": 0.3},
				],
			},
		},
	},
	&"priest": {
		"title": "牧师",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "你在探索一个村庄时，村民们都在种地，你觉得无趣，往前走了一段路。你突然看到了一座教堂，正观望时，一道声音从面前传来。你放下视线，那是一位牧师村民。「朋友，有兴趣同我聊聊吗？」",
				"options": [
					{"label": "我很忙的", "end": true, "text": "你摆了摆手，继续赶路。"},
					{"label": "来聊聊吧", "goto": "a"},
				],
			},
			"a": {
				"text": "牧师同你谈天说地，探讨哲理，你们聊得很愉快。「朋友，我们很合得来。离别之际，请让我代表主为你送上祝福。那么，你渴望什么呢？」",
				"options": [
					{"label": "我渴望力量", "end": true,
						"next_status": {"id": "strength", "turns": 2, "level": 2}},
					{"label": "我渴望自由", "end": true,
						"next_status": {"id": "haste", "turns": 2, "level": 2}},
					{"label": "我渴望健康", "end": true,
						"next_status": {"id": "resistance", "turns": 2, "level": 2}},
				],
			},
		},
	},
	&"rotten_fan": {
		"title": "腐肉爱好者",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "你在矿洞里挖了几天的矿，食物耗尽，已经饿得眼冒金星。这时有个浑身脏乱不堪的玩家走向了你，他伸出手，递出一些腐肉。「要来点吗，很好吃的。」你决定：",
				"options": [
					{"label": "这玩意我不吃", "end": true, "text": "你婉拒了，继续饿着。"},
					{"label": "小吃几口", "end": true, "max_hp": -1,
						"reward": {"iron": 1, "carrot": 1}},
					{"label": "狂吃腐肉", "end": true, "max_hp": -2,
						"reward": {"iron": 2, "carrot": 2}},
				],
			},
		},
	},
	&"trader": {
		"title": "流浪商人",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "你在路上看到一个不知从何处冒出来的蓝衣村民。你倒吸了一口凉气，脑袋里满是疑问：「它是怎么来到这里的？它为何试图与我交易？为什么村民会出现在村庄以外的地方？」\n「冷静点，朋友！你只是碰巧遇见了 Minecraft 中最老道的推销员——流浪商人！」他牵着两只羊驼，「想做点交易吗？」",
				"options": [
					{"label": "想买点东西", "goto": "a"},
					{"label": "周围又没人，我直接抢！", "goto": "b"},
					{"label": "没什么想买的", "end": true, "text": "你摆摆手离开了。"},
				],
			},
			"a": {
				"text": "「来看看吧朋友，这些都是好东西。」",
				"options": [
					{"label": "30 绿宝石买火药", "cost": {"emerald": 30}, "end": true,
						"reward": {"gunpowder": 1}},
					{"label": "60 绿宝石买镐子", "cost": {"emerald": 60}, "end": true,
						"random_cards": [[&"golden_pickaxe"], [&"diamond_pickaxe"]]},
					{"label": "90 绿宝石买「小鱼」", "cost": {"emerald": 90}, "end": true,
						"cards": ["pufferfish"], "show_chance": 0.25},
					{"label": "没什么想买的（离开）", "end": true, "text": "你摆摆手离开了。"},
				],
			},
			"b": {
				"text": "「看来生意是做不成咯。」商人挥了挥手，两只羊驼走向了你。",
				"options": [
					{"label": "看我把你们打趴下", "battle": true,
						"battle_enemies": [&"llama", &"llama"],
						"battle_reward_range": [40, 80]},
				],
			},
		},
	},
	&"gamble": {
		"title": "赌局",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "你看到一群村民围在一起，激动地大喊。走近一看，他们在掷骰子赌绿宝石。「朋友，要来一手吗？」",
				"options": [
					{"label": "小赌一手（50 绿宝石）", "cost": {"emerald": 50},
						"outcomes": [
							{"w": 50, "reward": {"emerald": 100}, "goto": "w1"},
							{"w": 50, "goto": "l0"},
						]},
					{"label": "赌狗都没有好下场", "end": true, "text": "你转身离开。"},
				],
			},
			"w1": {
				"text": "骰子落下，数字和你猜的相差无几，你赚了一笔（已赢 1 次）。要继续吗？",
				"options": [
					{"label": "运气正好，继续！", "cost": {"emerald": 50},
						"outcomes": [
							{"w": 50, "reward": {"emerald": 100}, "goto": "w2"},
							{"w": 50, "goto": "l1"},
						]},
					{"label": "见好就收", "end": true, "text": "你揣着绿宝石走了。"},
				],
			},
			"w2": {
				"text": "又赢了（已赢 2 次）。周围的人都开始盯着你看。要继续吗？",
				"options": [
					{"label": "运气正好，继续！", "cost": {"emerald": 50},
						"outcomes": [
							{"w": 50, "reward": {"emerald": 100}, "goto": "w3"},
							{"w": 50, "goto": "l2"},
						]},
					{"label": "见好就收", "end": true, "text": "你揣着绿宝石走了。"},
				],
			},
			"w3": {
				"text": "你已经连赢三把，笑得合不拢嘴。村民们交换了一下眼神。",
				"options": [
					{"label": "再来最后一次！", "goto": "c"},
					{"label": "见好就收", "end": true, "text": "你揣着绿宝石走了。"},
				],
			},
			"l0": {
				"text": "骰子落下，数字和你猜的天差地别，你亏了一笔（已赢 0 次）。要继续吗？",
				"options": [
					{"label": "该转运了吧（50 绿宝石）", "cost": {"emerald": 50},
						"outcomes": [
							{"w": 50, "reward": {"emerald": 100}, "goto": "w1"},
							{"w": 50, "goto": "l0"},
						]},
					{"label": "及时止损", "end": true, "text": "你愤愤地走了。"},
				],
			},
			"l1": {
				"text": "又输了（已赢 1 次）。周围传来一阵哄笑。要继续吗？",
				"options": [
					{"label": "该转运了吧（50 绿宝石）", "cost": {"emerald": 50},
						"outcomes": [
							{"w": 50, "reward": {"emerald": 100}, "goto": "w2"},
							{"w": 50, "goto": "l1"},
						]},
					{"label": "及时止损", "end": true, "text": "你愤愤地走了。"},
				],
			},
			"l2": {
				"text": "又输了（已赢 2 次）。你已经红了眼。要继续吗？",
				"options": [
					{"label": "该转运了吧（50 绿宝石）", "cost": {"emerald": 50},
						"outcomes": [
							{"w": 50, "reward": {"emerald": 100}, "goto": "w3"},
							{"w": 50, "goto": "l2"},
						]},
					{"label": "及时止损", "end": true, "text": "你头也不回地走了。"},
				],
			},
			"c": {
				"text": "你赢了几次，正高兴时，几个村民走向了你：「朋友，运气不错，不过咱们这没什么钱，该散场了。」你看着他们手里的家伙，立刻明白了他们的意思。",
				"options": [
					{"label": "你不想惹事，灰溜溜地离开了", "end": true},
				],
			},
		},
	},
	&"bank_in": {
		"title": "银行",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "家里的箱子快装不下绿宝石了，你也担心遭贼，于是拿上一些绿宝石来到了附近最大的银行。「欢迎光临，请问您需要什么服务？」前台的脸上挂着礼貌的微笑。「我要存点钱。」",
				"options": [
					{"label": "存入 25，下次取 50", "cost": {"emerald": 25}, "end": true,
						"bank_deposit": 50},
					{"label": "存入 40，下次取 100", "cost": {"emerald": 40}, "end": true,
						"bank_deposit": 100},
					{"label": "存入 75，下次取 200", "cost": {"emerald": 75}, "end": true,
						"bank_deposit": 200},
					{"label": "现在还不想存钱", "end": true},
				],
			},
		},
	},
	&"bank_out": {
		"title": "银行",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "你今天急需用钱，想起之前存过钱，立刻前往银行。前台依然微笑着问你需要什么服务。得知你要取钱后，前台找来工作人员核验，便将一箱绿宝石交给了你：「这是您存入的钱以及利息，请收好。」",
				"options": [
					{"label": "收下", "end": true, "text": "你抱着一箱绿宝石走了出来。",
						"bank_withdraw": true},
					{"label": "不急，下次再说吧", "end": true},
				],
			},
		},
	},
	&"iron_dealer": {
		"title": "铁贩",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "由于玩家们大规模的矿洞开发，多处矿物资源宣告枯竭，矿物的价格日渐上涨。你需要铁去建造机器，但是周边商店的铁锭都已售罄。你正懊恼时，一个衣着可疑的人在小巷中向你招手，你鬼使神差地走过去。「朋友，要铁吗，我这有点存货。」",
				"options": [
					{"label": "我需要铁", "goto": "a"},
					{"label": "我不需要（离开）", "end": true, "text": "你摆摆手离开了。"},
					{"label": "都来看看啊，这里有人私售铁锭！",
						"outcomes": [
							{"w": 50, "goto": "b"},
							{"w": 50, "goto": "c"},
						]},
				],
			},
			"a": {
				"text": "「你需要多少，价格绝对公道。」铁贩小声问。",
				"options": [
					{"label": "花费 30 绿宝石购买 1 铁锭", "cost": {"emerald": 30}, "end": true,
						"reward": {"iron": 1}},
					{"label": "花费 54 绿宝石购买 2 铁锭", "cost": {"emerald": 54}, "end": true,
						"reward": {"iron": 2}},
					{"label": "花费 72 绿宝石购买 3 铁锭", "cost": {"emerald": 72}, "end": true,
						"reward": {"iron": 3}},
					{"label": "怎么这么贵（离开）", "end": true, "text": "你摇摇头走了。"},
				],
			},
			"b": {
				"text": "铁贩见你揭发他，吓了一跳，骂骂咧咧地逃了。",
				"options": [
					{"label": "再去找其他正规店铺买吧（离开）", "end": true, "text": "你只好去别处碰运气。"},
				],
			},
			"c": {
				"text": "铁贩迅速捂住了你的嘴，他的脸上满是慌乱：「别啊，朋友。这样，我送你一点，就当交个朋友。」",
				"options": [
					{"label": "收下", "end": true, "reward_range": {"iron": [1, 3]}},
				],
			},
		},
	},
	&"tnt_art": {
		"title": "艺术就是爆炸",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "你举着武器，同怪物搏斗了一晚上，已经累得动不了了。一个僵尸嘶吼着冲向了你，你抬起手闭上双眼，但下一秒，爆炸的轰鸣和火光取代了预想中的疼痛。你睁开眼，看到一个满脸兴奋的玩家。「艺术就是爆炸，你赞同吗朋友。」",
				"options": [
					{"label": "我也这么觉得！", "end": true,
						"cards": [&"tnt", &"tnt", &"tnt"]},
					{"label": "你是不是动漫看多了？", "end": true, "text": "你转身离开了。"},
				],
			},
		},
	},
	&"bounty": {
		"title": "赏金猎人",
		"start": "intro",
		"nodes": {
			"intro": {
				"text": "你来到一家酒馆。走路时不小心踩到一个壮汉的鞋子，醉酒的壮汉勃然大怒，扑上来动手，却三两下就被你撂倒。一位牛仔打扮的人找来，拍了拍手：「好身手，朋友。我这有些怪物的悬赏，有兴趣吗？」",
				"options": [
					{"label": "接下一单，追击普通的敌人", "battle": true, "battle_reward": 50},
					{"label": "接下一单，追击危险的敌人", "battle": true,
						"battle_enemies": [&"zombie", &"zombie", &"zombie"],
						"battle_buff": {"id": "strength", "level": 1, "turns": 9},
						"battle_buff2": {"id": "haste", "level": 1, "turns": 9},
						"battle_reward": 100},
					{"label": "我没兴趣", "end": true},
				],
			},
		},
	},
}

const ORDER := [&"mining", &"farming", &"spider_cave", &"priest", &"rotten_fan",
	&"trader", &"gamble", &"bank_in", &"bank_out", &"bounty",
	&"iron_dealer", &"tnt_art"]

## 银行状态会影响能抽到哪个银行事件
static func pick_random_filtered(rng: RandomNumberGenerator, bank: int) -> StringName:
	var pool: Array = []
	for id in ORDER:
		if id == &"bank_in" and bank > 0:
			continue
		if id == &"bank_out" and bank <= 0:
			continue
		pool.append(id)
	return pool[rng.randi_range(0, pool.size() - 1)]


static func pick_random(rng: RandomNumberGenerator) -> StringName:
	return ORDER[rng.randi_range(0, ORDER.size() - 1)]


static func get_event(id: StringName) -> Dictionary:
	return EVENTS.get(id, {})


static func get_node(id: StringName, node_id: String) -> Dictionary:
	var ev: Dictionary = get_event(id)
	if ev.is_empty():
		return {}
	return ev.get("nodes", {}).get(node_id, {})


## 选项是否可用，返回空串表示可用
static func option_block_reason(opt: Dictionary, rs) -> String:
	var need: Dictionary = opt.get("need", {})
	for k in need.keys():
		if rs.material(k) < int(need[k]):
			return "需要 %d %s" % [int(need[k]), _mat_name(k)]
	var cost: Dictionary = opt.get("cost", {})
	for k in cost.keys():
		if rs.material(k) < int(cost[k]):
			return "需要 %d %s" % [int(cost[k]), _mat_name(k)]
	return ""


static func _mat_name(key: String) -> String:
	match key:
		"emerald": return "绿宝石"
		"iron": return "铁锭"
		"diamond": return "钻石"
		"gunpowder": return "火药"
		"carrot": return "胡萝卜"
	return key


## 把选项描述成一句"结果预告"，显示在选项右边
static func describe_reward(reward: Dictionary, cards: Array) -> String:
	var parts: Array = []
	for k in ["emerald", "iron", "diamond", "gunpowder", "carrot"]:
		if int(reward.get(k, 0)) > 0:
			parts.append("%d %s" % [int(reward[k]), _mat_name(k)])
	# 同名卡牌合并计数
	var counts := {}
	for c in cards:
		counts[c] = int(counts.get(c, 0)) + 1
	for c in counts.keys():
		var nm: String = "小麦面包" if c == &"bread_free" else Content.card_name(c)
		parts.append("%d 张%s" % [int(counts[c]), nm])
	if parts.is_empty():
		return ""
	return "获得 " + "、".join(parts)


static func describe_reward_range(rr: Dictionary) -> String:
	var parts: Array = []
	for k in ["emerald", "iron", "diamond", "gunpowder", "carrot"]:
		if rr.has(k):
			var b: Array = rr[k]
			parts.append("%d~%d %s" % [int(b[0]), int(b[1]), _mat_name(k)])
	if parts.is_empty():
		return ""
	return "获得 " + "、".join(parts)


static func describe_cost(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost.keys():
		if int(cost[k]) > 0:
			parts.append("%d %s" % [int(cost[k]), _mat_name(k)])
	if parts.is_empty():
		return ""
	return "消耗 " + "、".join(parts)



## 结算一个选项，返回结果字典：
## {"text": 文案, "goto": 节点, "end": bool, "battle": bool, "reward": {}, "cards": []}
static func resolve(opt: Dictionary, rs, rng: RandomNumberGenerator) -> Dictionary:
	# 先扣消耗
	var cost: Dictionary = opt.get("cost", {})
	if not cost.is_empty():
		rs.pay(cost)

	var out := {"text": "", "goto": "", "end": false, "battle": false,
		"reward": {}, "cards": []}

	var outcomes: Array = opt.get("outcomes", [])
	var picked: Dictionary = opt
	if not outcomes.is_empty():
		var total := 0
		for o in outcomes:
			total += int(o.get("w", 1))
		var roll := rng.randi_range(1, max(total, 1))
		var acc := 0
		picked = outcomes[0]
		for o in outcomes:
			acc += int(o.get("w", 1))
			if roll <= acc:
				picked = o
				break
		out["text"] = String(picked.get("text", ""))
		out["goto"] = String(picked.get("goto", ""))
		out["end"] = bool(picked.get("end", false))
		out["battle"] = bool(picked.get("battle", false))
		out["reward"] = picked.get("reward", {})
		out["cards"] = picked.get("cards", [])
	else:
		out["text"] = String(opt.get("text", ""))
		out["goto"] = String(opt.get("goto", ""))
		out["end"] = bool(opt.get("end", false))
		out["battle"] = bool(opt.get("battle", false))
		out["reward"] = opt.get("reward", {})
		out["cards"] = opt.get("cards", [])

	# 透传拓展字段（只有对应选项写了才有值）
	var src: Dictionary = picked if not outcomes.is_empty() else opt
	out["max_hp"] = int(src.get("max_hp", 0))
	out["next_status"] = src.get("next_status", {})
	out["battle_enemies"] = src.get("battle_enemies", [])
	out["battle_delay"] = float(src.get("battle_delay", 0.0))
	out["battle_buff"] = src.get("battle_buff", {})
	out["battle_buff2"] = src.get("battle_buff2", {})
	var rrg: Array = src.get("battle_reward_range", [])
	if rrg.size() >= 2:
		out["battle_reward"] = rng.randi_range(int(rrg[0]), int(rrg[1]))
	else:
		out["battle_reward"] = int(src.get("battle_reward", 0))
	# 随机奖励区间：{"iron": [1, 3]}
	var rrg2: Dictionary = src.get("reward_range", {})
	if not rrg2.is_empty():
		var rwd: Dictionary = out["reward"].duplicate()
		for k in rrg2.keys():
			var bounds: Array = rrg2[k]
			rwd[k] = int(rwd.get(k, 0)) + rng.randi_range(int(bounds[0]), int(bounds[1]))
		out["reward"] = rwd
	out["bank_deposit"] = int(src.get("bank_deposit", 0))
	out["bank_withdraw"] = bool(src.get("bank_withdraw", false))
	out["show_chance"] = float(src.get("show_chance", 1.0))

	# 没有 goto / end 的普通结果默认结束
	if out["goto"] == "" and not out["end"] and not out["battle"]:
		out["end"] = true

	return out
