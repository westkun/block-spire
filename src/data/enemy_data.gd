extends RefCounted
## 敌人数据。速度在 speed_min ~ speed_max 之间随机（生成时固定）。

var id: StringName = &""
var display_name: String = ""
var max_hp: float = 10.0
var attack: float = 2.0
var speed_min: float = 100.0
var speed_max: float = 100.0

## 生成时携带护盾的概率与数值（僵尸 30% / 5 点）
var shield_chance: float = 0.0
var shield_value: float = 0.0

## 只能自爆：攻击后自身死亡（苦力怕）
var self_destruct: bool = false

## 首领标记
var is_boss: bool = false

## 首领类型：spawner / super_spider
var boss_kind: StringName = &""

## 技能名（显示在描述区）
var skill_name: String = ""

## 攻击动画类型：melee（近战扑击）/ projectile（弹射物）
var anim: StringName = &"melee"

## 弹射物贴图（anim == projectile 时用）
var projectile_art: String = ""

## 弹射物显示尺寸（像素）
var projectile_size: float = 30.0

## 兼容旧字段：是否远程（= anim == projectile）
var ranged: bool = false

## 血量随机区间（0 表示用固定 max_hp）
var hp_min: float = 0.0
var hp_max: float = 0.0

## 命中后让玩家行动条延后多少（按玩家行动值的比例）
var on_hit_delay: float = 0.0

## 死亡不掉绿宝石 / 经验
var no_drop: bool = false

## 护甲值（0~100）
var armor_value: float = 0.0

## 攻击命中时对玩家附加的中毒回合数（0 = 不附加）
var poison_turns: int = 0

## 首领召唤数量区间
var summon_min: int = 1
var summon_max: int = 3


func action_value() -> float:
	return 10000.0 / ((speed_min + speed_max) * 0.5)
