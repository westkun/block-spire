extends RefCounted
## 武器数据。
##
## 玩家最终伤害直接存在 damage 里（= 基础攻击 1 + 武器攻击力），
## 伤害取整规则：设计文档里全部是整数，这里保留 float 以便后续调参。
##
## 平衡不变式：伤害 × 速度 ≈ 常数。改数值前先看 DESIGN.md 第 3.3 节。

var id: StringName = &""
var display_name: String = ""

## 单次攻击的基础伤害（已含基础攻击 1）
var damage: float = 1.0

## 速度，决定行动值 = 10000 / speed
var speed: float = 100.0

## 横扫：普通攻击对其他目标的伤害比例（剑 0.25，斧 0）
var cleave_ratio: float = 0.0

## 破盾：无视目标护盾（斧）
var ignore_shield: bool = false

## 跳劈额外倍率（钻石斧 0.5 → 跳劈 250% + 50% = 300%）
var jump_slash_bonus: float = 0.0

## 升级线：&"sword" / &"axe"，初始选定后锁定
var chain: StringName = &""

## 品阶：0 木 / 1 铁 / 2 钻石
var tier: int = 0


func action_value() -> float:
	return 10000.0 / speed


func describe() -> String:
	return "%s（伤害 %.0f / 速度 %.0f / 行动值 %.1f）" % [
		display_name, damage, speed, action_value()
	]
