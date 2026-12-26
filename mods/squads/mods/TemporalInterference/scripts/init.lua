-- ============================================================
-- 时隙裂痕（Timeslot Rift）—— zhyTyMods 的小队子 mod
-- 不依赖总包或任何第三方 mod（包括中文补丁）：可放合集内，也可单独拷到 <ITB>/mods/ 使用
--
-- 内容：
--   小队「时隙裂痕」：时序扰动（科学，双武器）/ 拟态干扰（远程）/ 强敌共振（野蛮）
--   4 把武器：时间加速 / 时间减速 / 逆压增强 / 拟态诱饵
--   4 种拟态体敌方单位：TI_Mimic_Base / TI_Mimic_A / TI_Mimic_B / TI_Mimic_AB
-- ============================================================

-- 按游戏语言选择文本（游戏本体原生支持简体中文，无需汉化补丁）
local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local mod = {
	id = "temporal_interference",
	name = isChinese and "时隙裂痕" or "Timeslot Rift",
	description = isChinese
		and "新增小队“时隙裂痕”（时序扰动 / 拟态干扰 / 强敌共振）与 4 把武器、4 种拟态体敌方单位。"
		or "Adds the Timeslot Rift squad (Chrono Mech, Mimic Mech, Resonance Mech), 4 weapons and 4 mimic enemy units.",
	version = "0.2.0",
	modApiVersion = "2.9.7",
	-- 不手写 dependencies：放在合集内时 ModLoader 会自动注入上级分类与总包的依赖；
	-- 留空则支持把本文件夹单独拷到 <ITB>/mods/ 下独立使用。
	dependencies = {},
	icon = "img/mod_icon.png",
}

local weaponsMod = nil
local mechsMod = nil

function mod:init()
	-- 一次性注册：拟态体单位与技能、武器、文本、掉落池、调色板与机甲（只执行一次）
	-- 顺序：拟态体与武器先注册，机甲 SkillList 引用其时已是完整武器表
	require(self.scriptPath .. "mimics")
	weaponsMod = require(self.scriptPath .. "weapons")
	mechsMod = require(self.scriptPath .. "mechs")
end

function mod:load(options, version)
	-- modApi 的钩子会在每次 load 之前被清空，所以在这里重新注册
	-- （每次 load 都执行：首次启动 / 新游戏 / 读档 / 重置回合）
	if weaponsMod then
		weaponsMod.registerHooks()
	end
	-- 小队列表也会被 resetModContent 重置，故 addSquad 必须放 load 里；
	-- 机甲名称文本同步重设，防止切换语言/读档后回退
	if mechsMod then
		mechsMod.registerTexts()
		mechsMod.registerSquad()
	end
end

return mod
