-- ============================================================
-- 时隙裂痕（Timeslot Rift）—— 文本
-- 按游戏语言切换（游戏本体原生支持简体中文，不依赖任何汉化补丁）
-- ============================================================

local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local L = isChinese and {
	ModName = "时隙裂痕",
	ModDesc = "新增小队“时隙裂痕”：时序扰动（科学）、拟态干扰（远程）、强敌共振（野蛮），以及 4 把新武器：时间加速、时间减速、逆压增强、拟态诱饵。",

	-- 时间加速
	Accel_Name = "时间加速",
	Accel_Desc = "指定 5x5 范围内、视线未被阻挡的一个本回合已行动过的友方单位，使其额外获得一次行动机会（可再次移动与攻击）。",
	Accel_Upgrade1 = "无视阻挡",
	Accel_Upgrade2 = "时间护盾",
	Accel_A_Desc = "可以指定被单位或障碍物遮挡的友方单位。",
	Accel_B_Desc = "目标额外获得 1 点护盾。",
	Accel_AB_Desc = "无视阻挡，且目标额外获得 1 点护盾。",

	-- 时间减速
	Slow_Name = "时间减速",
	Slow_Desc = "选择 5x5 范围内、视线未被阻挡且本回合有攻击计划的敌人，把它的行动位挪到敌方行动队列的最后执行。",
	Slow_Upgrade1 = "伤害 +1",
	Slow_Upgrade2 = "伤害 +3",
	Slow_A_Desc = "对目标造成 1 点伤害。",
	Slow_B_Desc = "对目标造成 3 点伤害。",
	Slow_AB_Desc = "对目标造成 4 点伤害。",

	-- 逆压增强
	Amp_Name = "逆压增强",
	Amp_Desc = "选择 4 个方向直线上的格子造成伤害，最远格数 = 伤害总量。伤害总量 = 场上敌方单位总数（每个敌方单位计 1，包含拟态体）；命中格数平分，余数给靠机甲的格子。",
	Amp_Upgrade1 = "基础伤害 +2",
	Amp_Upgrade2 = "基础伤害 +2",
	Amp_A_Desc = "基础伤害 +2。",
	Amp_B_Desc = "基础伤害再 +2（合计 +4）。",
	Amp_AB_Desc = "基础伤害 +4。",

	-- 拟态诱饵
	Mimic_Name = "拟态诱饵",
	Mimic_Desc = "向直线 2-4 格内的合法空格投掷一个拟态体（敌方单位，0 移速，计入场上敌人总数）。场上最多同时存在 2 个拟态体；投掷第 3 个时，最早生成的那个会死亡。",
	Mimic_Upgrade1 = "拟态冲击",
	Mimic_Upgrade2 = "拟态干扰",
	Mimic_A_Desc = "改为投掷 A 型拟态体：敌方回合对周围 3x3 的其他敌方单位造成 2 点伤害。",
	Mimic_B_Desc = "改为投掷 B 型拟态体：敌方回合对周围 3x3 的其他敌方单位施加酸液。",
	Mimic_AB_Desc = "改为投掷 AB 型拟态体：先对周围 3x3 的其他敌方单位造成 2 点伤害，再对存活者施加酸液。",

	-- 拟态体单位名
	MimicBase_Name = "拟态体",
	MimicA_Name = "拟态体·冲击",
	MimicB_Name = "拟态体·干扰",
	MimicAB_Name = "拟态体·冲击干扰",

	-- 拟态体技能
	MimicAtkA_Name = "拟态冲击",
	MimicAtkA_Desc = "对周围 3x3 的其他敌方单位造成 2 点伤害。",
	MimicAtkB_Name = "拟态干扰",
	MimicAtkB_Desc = "对周围 3x3 的其他敌方单位施加酸液。",
	MimicAtkAB_Name = "拟态冲击·干扰",
	MimicAtkAB_Desc = "对周围 3x3 的其他敌方单位造成 2 点伤害，再对存活者施加酸液。",

	-- 小队与机甲
	Squad_Name = "时隙裂痕",
	Squad_Desc = "以时间加速、拟态诱饵与群体共振扰乱战场的小队。时序扰动（科学）可让已行动的友方再次行动，并把敌方攻击推迟到最后；拟态干扰（远程）投掷攻击敌人的拟态诱饵；强敌共振（野蛮）按场上敌人数挥出直线平分重拳。",
	MechTemporal_Name = "时序扰动",
	MechMimic_Name = "拟态干扰",
	MechResonance_Name = "强敌共振",
	Pal_Temporal_Name = "时序黄铜",
	Pal_Mimic_Name = "拟态苔绿",
	Pal_Resonance_Name = "强敌赤橙",
} or {
	ModName = "Timeslot Rift",
	ModDesc = "Adds the squad Timeslot Rift: Chrono Mech (Science), Mimic Mech (Ranged), Resonance Mech (Brute), and 4 new weapons: Temporal Acceleration, Time Slow, Counterpressure Amplification, Mimic Deception.",

	-- Temporal Acceleration
	Accel_Name = "Temporal Acceleration",
	Accel_Desc = "Choose a friendly unit within 5x5 with line of sight that has already acted this turn. It gains an extra action (it can move and attack again).",
	Accel_Upgrade1 = "Ignore Blocking",
	Accel_Upgrade2 = "Time Shield",
	Accel_A_Desc = "Can target friendly units blocked by units or obstacles.",
	Accel_B_Desc = "The target also gains 1 Shield.",
	Accel_AB_Desc = "Ignores blocking, and the target also gains 1 Shield.",

	-- Time Slow
	Slow_Name = "Time Slow",
	Slow_Desc = "Choose an enemy within 5x5 with line of sight that has an attack queued this turn. Move its action to the end of the enemy action order.",
	Slow_Upgrade1 = "+1 Damage",
	Slow_Upgrade2 = "+3 Damage",
	Slow_A_Desc = "Deal 1 damage to the target.",
	Slow_B_Desc = "Deal 3 damage to the target.",
	Slow_AB_Desc = "Deal 4 damage to the target.",

	-- Counterpressure Amplification
	Amp_Name = "Counterpressure Amplification",
	Amp_Desc = "Choose a tile in a straight line (up to a number of tiles equal to the total damage). Total damage equals the number of enemy units on the field (each enemy unit counts as 1, including mimics). Damage is split evenly across the hit tiles, with the remainder going to the tiles closest to the mech.",
	Amp_Upgrade1 = "+2 Base Damage",
	Amp_Upgrade2 = "+2 Base Damage",
	Amp_A_Desc = "+2 base damage.",
	Amp_B_Desc = "+2 more base damage (+4 total).",
	Amp_AB_Desc = "+4 base damage.",

	-- Mimic Deception
	Mimic_Name = "Mimic Deception",
	Mimic_Desc = "Throw a mimic onto a valid empty tile 2-4 tiles away in a straight line (an enemy unit with 0 move; counts toward the total number of enemies). At most 2 mimics can exist at once; when a 3rd is thrown, the oldest one dies.",
	Mimic_Upgrade1 = "Mimic Strike",
	Mimic_Upgrade2 = "Mimic Disruption",
	Mimic_A_Desc = "Throw a Type-A mimic instead: on the enemy turn it deals 2 damage to other enemy units in the surrounding 3x3.",
	Mimic_B_Desc = "Throw a Type-B mimic instead: on the enemy turn it applies Acid to other enemy units in the surrounding 3x3.",
	Mimic_AB_Desc = "Throw a Type-AB mimic instead: on the enemy turn it deals 2 damage to other enemy units in the surrounding 3x3, then applies Acid to the survivors.",

	-- Mimic pawn names
	MimicBase_Name = "Mimic",
	MimicA_Name = "Mimic (Strike)",
	MimicB_Name = "Mimic (Disruption)",
	MimicAB_Name = "Mimic (Strike & Disruption)",

	-- Mimic skills
	MimicAtkA_Name = "Mimic Strike",
	MimicAtkA_Desc = "Deal 2 damage to other enemy units in the surrounding 3x3.",
	MimicAtkB_Name = "Mimic Disruption",
	MimicAtkB_Desc = "Apply Acid to other enemy units in the surrounding 3x3.",
	MimicAtkAB_Name = "Mimic Strike & Disruption",
	MimicAtkAB_Desc = "Deal 2 damage to other enemy units in the surrounding 3x3, then apply Acid to the survivors.",

	-- Squad & mechs
	Squad_Name = "Timeslot Rift",
	Squad_Desc = "A squad that disrupts the battlefield with time acceleration, mimic decoys, and crowd-driven resonance. Chrono Mech (Science, dual weapons) grants an extra action to a friendly unit that already acted and pushes an enemy's attack to the end of the order; Mimic Mech (Ranged) throws decoys that attack other enemies; Resonance Mech (Brute) punches in a straight line whose damage equals the number of enemies on the field, split across the chosen tiles.",
	MechTemporal_Name = "Chrono Mech",
	MechMimic_Name = "Mimic Mech",
	MechResonance_Name = "Resonance Mech",
	Pal_Temporal_Name = "Chrono Brass",
	Pal_Mimic_Name = "Mimic Olive",
	Pal_Resonance_Name = "Resonance Orange",
}

return L
