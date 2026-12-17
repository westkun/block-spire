extends RefCounted
## M1 数值模拟器。
##
## 用法：跑多个「数值变体」× 多个战斗场景，输出胜率 / 剩余血量 / 行动次数 / 时长。
## 目的：用重复模拟代替手感，验证 DESIGN.md 的数值假设，并做 A/B 对比。

const Content = preload("res://src/data/content.gd")
const Battle = preload("res://src/core/battle_core.gd")

const RUNS := 1500

## 原作者数值（当前默认值），保留一份副本便于对照
const AUTHOR_BASELINE := {
	&"iron_sword": {"damage": 5.0},
	&"diamond_sword": {"damage": 7.0},
	&"wood_axe": {"damage": 8.0},
	&"iron_axe": {"damage": 10.0},
	&"diamond_axe": {"damage": 11.0},
	&"zombie": {"hp": 20.0, "attack": 2.0},
	&"skeleton": {"hp": 20.0, "attack": 3.0},
	&"creeper": {"hp": 20.0, "attack": 10.0},
	&"spawner": {"summon_max": 3},
}

const SCENARIOS := [
	# --- 前 5 关：附魔台在节点 6，所以这里没有魔咒 ---
	{"label": "节点1 僵尸x2", "weapon": &"wood_sword", "enemies": [&"zombie", &"zombie"], "hp": 20.0, "level": 0},
	{"label": "节点1 僵尸x2", "weapon": &"wood_axe", "enemies": [&"zombie", &"zombie"], "hp": 20.0, "level": 0},
	{"label": "节点4 僵尸x3", "weapon": &"iron_sword", "enemies": [&"zombie", &"zombie", &"zombie"], "hp": 20.0, "level": 1},
	{"label": "节点4 僵尸x3", "weapon": &"iron_axe", "enemies": [&"zombie", &"zombie", &"zombie"], "hp": 20.0, "level": 1},
	{"label": "节点5 小白x2+僵尸", "weapon": &"iron_sword", "enemies": [&"skeleton", &"skeleton", &"zombie"], "hp": 20.0, "level": 1},
	{"label": "节点5 小白x2+僵尸", "weapon": &"iron_axe", "enemies": [&"skeleton", &"skeleton", &"zombie"], "hp": 20.0, "level": 1},

	# --- 节点 7：已经过了附魔台，按「3~4 次附魔」的常规投入 ---
	{"label": "节点7 混合x4 常附", "weapon": &"diamond_sword", "enemies": [&"zombie", &"zombie", &"skeleton", &"creeper"], "hp": 20.0, "level": 2, "enchants": {&"sharpness": 3, &"sweeping": 2}},
	{"label": "节点7 混合x4 常附", "weapon": &"diamond_axe", "enemies": [&"zombie", &"zombie", &"skeleton", &"creeper"], "hp": 20.0, "level": 2, "enchants": {&"sharpness": 3, &"efficiency": 3}},
	{"label": "节点7 混合x4 裸装", "weapon": &"diamond_sword", "enemies": [&"zombie", &"zombie", &"skeleton", &"creeper"], "hp": 20.0, "level": 0},
	{"label": "节点7 洞穴蜘蛛x3 常附", "weapon": &"iron_sword", "enemies": [&"cave_spider", &"cave_spider", &"cave_spider"], "hp": 20.0, "level": 2, "enchants": {&"sharpness": 2}},
	{"label": "节点7 洞穴蜘蛛x3 常附", "weapon": &"iron_axe", "enemies": [&"cave_spider", &"cave_spider", &"cave_spider"], "hp": 20.0, "level": 2, "enchants": {&"sharpness": 2, &"efficiency": 2}},

	# --- 首领 超级蜘蛛：裸装 / 常规 / 满配 三档 ---
	{"label": "首领 超级蜘蛛 裸装", "weapon": &"diamond_sword", "enemies": [&"super_spider"], "hp": 23.0, "level": 0},
	{"label": "首领 超级蜘蛛 常规", "weapon": &"diamond_sword", "enemies": [&"super_spider"], "hp": 23.0, "level": 2, "enchants": {&"sharpness": 3, &"sweeping": 2}},
	{"label": "首领 超级蜘蛛 满配", "weapon": &"diamond_sword", "enemies": [&"super_spider"], "hp": 23.0, "level": 3, "enchants": {&"sharpness": 5, &"bane": 5}},
	{"label": "首领 超级蜘蛛 裸装", "weapon": &"diamond_axe", "enemies": [&"super_spider"], "hp": 23.0, "level": 0},
	{"label": "首领 超级蜘蛛 常规", "weapon": &"diamond_axe", "enemies": [&"super_spider"], "hp": 23.0, "level": 2, "enchants": {&"sharpness": 3, &"efficiency": 3}},
	{"label": "首领 超级蜘蛛 满配", "weapon": &"diamond_axe", "enemies": [&"super_spider"], "hp": 23.0, "level": 3, "enchants": {&"sharpness": 5, &"efficiency": 5}},
	{"label": "首领 超级蜘蛛 裸装", "weapon": &"iron_axe", "enemies": [&"super_spider"], "hp": 20.0, "level": 0},

	# --- 首领 刷怪笼 ---
	{"label": "首领 刷怪笼 裸装", "weapon": &"diamond_sword", "enemies": [&"spawner", &"zombie"], "hp": 20.0, "level": 0},
	{"label": "首领 刷怪笼 常规", "weapon": &"diamond_sword", "enemies": [&"spawner", &"zombie"], "hp": 20.0, "level": 2, "enchants": {&"sharpness": 3, &"sweeping": 2}},
	{"label": "首领 刷怪笼 常规", "weapon": &"diamond_axe", "enemies": [&"spawner", &"zombie"], "hp": 22.0, "level": 2, "enchants": {&"sharpness": 3, &"efficiency": 3}},
	{"label": "首领 刷怪笼 裸装", "weapon": &"iron_axe", "enemies": [&"spawner", &"zombie"], "hp": 20.0, "level": 0},
]


class Config:
	var name: String
	var overrides: Dictionary
	var flags: Dictionary

	func _init(n: String, o: Dictionary, f: Dictionary) -> void:
		name = n
		overrides = o
		flags = f


func variants() -> Array:
	return [
		Config.new("作者数值（顺劈关闭）", {}, {"axe_overkill": 0.0}),
		Config.new("对照 顺劈50%", {}, {"axe_overkill": 0.5}),
		Config.new("对照 顺劈100%", {}, {"axe_overkill": 1.0}),
	]


func run_all() -> void:
	print("")
	print("==================================================================")
	print("  BLOCK SPIRE  ·  M1 战斗数值模拟   每场景 %d 场" % RUNS)
	print("  玩家由基准 AI 代打（偏保守，结果应视为玩家水平的下限）")
	print("==================================================================")

	print_weapon_table()

	for v in variants():
		print("")
		print("---- %s ----" % v.name)
		Content.apply_variant(v.overrides, v.flags)
		print("场景                   武器      胜率     剩余HP    行动   时长   牌数")
		print("-----------------------------------------------------------------------")
		for s in SCENARIOS:
			run_scenario(s)

	Content.reset_variant()
	print("")


func print_weapon_table() -> void:
	print("")
	print("[ 武器校验 ]  平衡不变式：伤害 × 速度 ≈ 常数")
	print("武器      伤害  速度   行动值   单次/行动值   每行动(3费)/行动值   横扫   破盾")
	print("---------------------------------------------------------------------------")
	for id in [&"wood_sword", &"iron_sword", &"diamond_sword",
			&"wood_axe", &"iron_axe", &"diamond_axe"]:
		var w = Content.weapon(id)
		print("%-8s  %3.0f   %4.0f   %6.1f      %7.3f           %7.3f        %-4s  %s" % [
			w.display_name, w.damage, w.speed, w.action_value(),
			w.damage * w.speed / 10000.0,
			w.damage * 3.0 * w.speed / 10000.0,
			("是" if w.cleave_ratio > 0.0 else "否"),
			("是" if w.ignore_shield else "否"),
		])


func run_scenario(s: Dictionary) -> void:
	var wins := 0
	var sum_hp_win := 0.0
	var sum_turns := 0.0
	var sum_av := 0.0
	var sum_dmg := 0.0
	var sum_cards := 0.0

	for i in range(RUNS):
		var b = Battle.new()
		b.setup(s["weapon"], s["enemies"], s["hp"], [], i + 1, 0.0,
			s["enchants"] if s.has("enchants") else {},
			s["level"] if s.has("level") else 0)
		var r = b.run()
		if r["win"]:
			wins += 1
			sum_hp_win += r["hp"]
		sum_turns += r["turns"]
		sum_av += r["av"]
		sum_dmg += r["damage_taken"]
		sum_cards += r["cards_played"]

	var win_rate := float(wins) / float(RUNS) * 100.0
	var avg_hp := (sum_hp_win / float(wins)) if wins > 0 else 0.0
	var w = Content.weapon(s["weapon"])
	print("%-20s %-8s %6.1f%%   %5.1f/%-3.0f  %5.2f  %5.0f  %5.1f" % [
		s["label"], w.display_name, win_rate, avg_hp, float(s["hp"]),
		sum_turns / float(RUNS), sum_av / float(RUNS), sum_cards / float(RUNS),
	])
