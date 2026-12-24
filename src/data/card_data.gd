extends RefCounted
## 卡牌扎啤数据。
## 三种类型（DESIGN.md 5.1）：
##   NORMAL     普通牌，本场可反复抽到打出
##   LIMITED    限定牌，每场战斗限用 1 次，牌不消失，下场仍可抽到
##   CONSUMABLE 消耗牌，打出后从本局牌组永久移除，需休整时合成补充

enum Kind { NORMAL, LIMITED, CONSUMABLE }

enum Effect {
	ATTACK,   ## 按 multiplier 造成武器伤害（amount / multiplier 二选一，ATTACK 用 multiplier）
	BLOCK,    ## 获得 amount 点护盾
	DRAW,     ## 抽 int(amount) 张牌
	HEAL,     ## 回复 amount 点生命
	ROTTEN,   ## 回复 amount 点生命，同时生命上限 - max_hp_cost
	AOE,      ## 对所有敌人造成 amount 点伤害
	DELAY,    ## 目标行动条 - amount（比例，0.6 = 延后 60% 的填充量）
	APPLE,    ## 回复 amount 点生命 + 获得 amount2 点护盾（持续到你下 2 次行动开始）
	TORCH,    ## 首领战专用，M1 未实现
	CLEANSE,  ## 清除自身所有状态效果具体效果
	POISON,   ## 给指定敌方目标挂中毒（amount2 = 等级）
	APPLE_ENCHANTED, ## 回复生命 + 护盾 + 抗性提升
}

var id: StringName = &""
var display_name: String = ""
var desc: String = ""
var cost: int = 0
var kind: int = Kind.NORMAL
var effect: int = Effect.ATTACK

## 通用数值位（治疗量 / 护盾量 / 抽牌数 / AOE 伤害 / 推迟比例）
var amount: float = 0.0

## 第二个数值位（金苹果的护盾量）
var amount2: float = 0.0

## ATTACK 专用：武器伤害倍率
var multiplier: float = 1.0

## 是否吃武器横扫（只有「普通攻击」为 true）
var cleave: bool = false

## ROTTEN 专用：生命上限惩罚
var max_hp_cost: int = 0


func describe() -> String:
	var k: String = ["普通", "限定", "消耗"][kind]
	return "%s [%s] %d费" % [display_name, k, cost]
