-- ============================================================
-- 操虫线 (Control Thread) —— zhyTyMods 的武器子 mod
-- 不依赖总包或任何第三方 mod：既可放在合集分类目录里，也可单独拷到 <ITB>/mods/ 使用
-- ============================================================

-- 按游戏语言选择文本（游戏本体原生支持简体中文，无需汉化补丁）
local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local mod = {
	id = "control_thread",
	name = isChinese and "操虫线" or "Control Thread",
	description = isChinese
		and "新增科学武器“操虫线”：操控一个敌人一回合。"
		or "Adds the Science weapon Control Thread: take control of an enemy for one turn.",
	version = "0.1.0",
	modApiVersion = "2.9.7",
	-- 不手写 dependencies：放在合集内时 ModLoader 会自动注入上级分类与总包的依赖；
	-- 留空则支持把本文件夹单独拷到 <ITB>/mods/ 下独立使用。
	dependencies = {},
	icon = "img/mod_icon.png",
}

function mod:init()
	-- 一次性注册：武器、文本、掉落池（只执行一次）
	require(self.scriptPath .. "control_thread")
end

function mod:load(options, version)
	-- modApi 的钩子会在每次 load 之前被清空，所以在这里重新注册
	-- （每次 load 都执行：首次启动 / 新游戏 / 读档 / 重置回合）
	require(self.scriptPath .. "control_thread").registerHooks()
end

return mod
