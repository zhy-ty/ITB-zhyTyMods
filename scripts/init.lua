-- ============================================================
-- zhyTyMods 总包入口
-- 整个文件夹 = 一个 mod 包：<ITB>/mods/zhyTyMods/
-- mods/ 下只放「分类目录 mod」（weapons / enemies / pilots / squads / misc），
-- 具体子 mod 放在对应分类目录的 mods/<ModName>/ 下，由各级 submodFolders 逐层自动扫描。
-- ============================================================

-- 按游戏语言选择文本（游戏本体原生支持简体中文，无需汉化补丁）
local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local mod = {
	id = "zhyty_mods",
	name = isChinese and "zhyTy 的 Mod 合集" or "zhyTy's Mods",
	description = isChinese
		and "zhyTy 制作的 Into the Breach mod 合集。"
		or "A collection of Into the Breach mods by zhyTy.",
	version = "0.2.0",
	modApiVersion = "2.9.7",
	gameVersion = "1.2.93",
	icon = "img/icon.png",
	submodFolders = { "mods/" },
	requirements = {},
}

-- 公共库（以后有多个子 mod 共用代码时放 scripts/libs/，在这里 require 后挂到 self.libs）
local libs = {
	-- "exampleLib",
}

function mod:init()
	self.libs = {}
	for _, libId in ipairs(libs) do
		self.libs[libId] = require(self.scriptPath .. "libs/" .. libId)
	end
end

function mod:load(options, version)
end

return mod
