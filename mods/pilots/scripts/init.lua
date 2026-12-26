-- ============================================================
-- 分类目录：驾驶员 (Pilots) —— zhyTyMods 的分类容器子 mod
-- 本身不添加游戏内容，只让 Mod Content 菜单出现可折叠的「驾驶员」分组
-- 子 mod 放置位置：mods/pilots/mods/<ModName>/（带自己的 scripts/init.lua）
-- 适合放：驾驶员 / 驾驶员技能相关 mod。
-- ============================================================

local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local mod = {
	id = "zhyty_cat_pilots",
	name = isChinese and "驾驶员" or "Pilots",
	description = isChinese
		and "驾驶员类 mod 分组，展开可单独勾选各驾驶员子 mod。"
		or "Pilot mods group. Expand to toggle individual pilot submods.",
	version = "1.0.0",
	modApiVersion = "2.9.7",
	-- 依赖父级总包 zhyty_mods 由 ModLoader 根据目录层级自动注入，无需手写
	icon = "img/icon.png",
	submodFolders = { "mods/" },
}

function mod:init()
end

function mod:load(options, version)
end

return mod
