extends RefCounted
## 战斗中的一个单位。玩家和敌人共用。

var uid: int = 0
var display_name: String = ""
var is_player: bool = false

## 站位：0~4，决定横排位置和横扫的相邻判定
var slot: int = 0

var max_hp: float = 1.0
var hp: float = 1.0

var speed: float = 100.0

## 初始速度（迅捷加成以它为基准，不做乘算叠加）
var base_speed: float = 100.0

## 护甲值（0~100）：按百分比减伤，怪物每点 0.8%，玩家每点 0.4%，
## 与抗性提升是不同的乘区，且不减免中毒伤害
var armor: float = 0.0

## 护盾：数值池，在 shield_expiry 之前吸收伤害
var shield: float = 0.0
var shield_expiry: float = INF

## 下一次行动的时间点（单位：行动值）
var next_action_time: float = 0.0

var alive: bool = true

## 玩家专用
var weapon = null

## 敌人专用
var enemy_data = null
var attack_flat: float = 0.0

## 攻击力增益（首领"强化"），比例
var atk_buff: float = 0.0
var atk_buff_expiry: float = INF

## 自爆型（苦力怕）：攻击后自身死亡
var self_destruct: bool = false
var is_boss: bool = false

## 首领召唤数量区间
var summon_min: int = 1
var summon_max: int = 3

## 按 id 取状态等级，没有则 0
func status_level(id: StringName) -> int:
	for s in statuses:
		if s["id"] == id:
			return int(s["level"])
	return 0


## 迅捷：每级 +20% 初始速度（加法，不是翻倍）
func recalc_speed() -> void:
	speed = base_speed * (1.0 + 0.2 * float(status_level(&"haste")))


## 状态效果（buff/debuff）。
## 每项：{"id": StringName, "turns": int, "last_settle": float}
##   turns       —— 还会在持有者行动时结算几次
##   last_settle —— 上次结算的行动值，用来算这段时间累积的伤害
var statuses: Array = []

## 火把：下一次召唤少几只（刷怪笼）
var next_summon_penalty: int = 0

## 火把：下一次攻击的倍率（其他怪）
var next_attack_mult: float = 1.0

## 本场战斗中承受的总伤害（统计用）
var damage_taken: float = 0.0


func action_value() -> float:
	return 10000.0 / max(speed, 1.0)


func attack_value() -> float:
	if is_player:
		return weapon.damage if weapon != null else 1.0
	return attack_flat * (1.0 + atk_buff)


func hp_ratio() -> float:
	return hp / max(max_hp, 1.0)


func is_alive() -> bool:
	return alive and hp > 0.0
