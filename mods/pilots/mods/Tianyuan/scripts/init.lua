-- ============================================================
-- 天元（Tianyuan）—— zhyTyMods 的驾驶员子 mod
-- 不依赖总包或任何第三方 mod：可放合集分类目录里，也可单独拷到 <ITB>/mods/ 使用
--
-- 内容：
--   驾驶员「天元」（Pilot_Tianyuan）
--   技能「不死之身」：机甲被摧毁后立刻满血复活，没有次数限制
-- ============================================================

-- 按游戏语言选择文本（游戏本体原生支持简体中文，无需汉化补丁）
local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local mod = {
	id = "tianyuan_pilot",
	name = isChinese and "天元" or "Tianyuan",
	description = isChinese
		and "新增驾驶员“天元”：机甲被摧毁后满血复活，没有次数限制。"
		or "Adds the pilot Tianyuan: when the Mech is destroyed, it revives at full HP. Unlimited.",
	version = "0.1.0",
	modApiVersion = "2.9.7",
	-- 不手写 dependencies：放在合集内时 ModLoader 会自动注入上级分类与总包的依赖；
	-- 留空则支持把本文件夹单独拷到 <ITB>/mods/ 下独立使用。
	dependencies = {},
	icon = "img/mod_icon.png",
}

local pilotMod = nil

function mod:init()
	-- 一次性注册：驾驶员、头像贴图、技能 tooltip、性格对话（只执行一次）
	pilotMod = require(self.scriptPath .. "pilot")
end

function mod:load(options, version)
	-- modApi 的钩子会在每次 load 之前被清空，所以在这里重新注册
	-- （每次 load 都执行：首次启动 / 新游戏 / 读档 / 重置回合）
	if pilotMod then
		pilotMod.registerHooks()
	end
end

return mod
