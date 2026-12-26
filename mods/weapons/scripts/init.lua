-- ============================================================
-- 分类目录：武器 (Weapons) —— zhyTyMods 的分类容器子 mod
-- 本身不添加游戏内容，只让 Mod Content 菜单出现可折叠的「武器」分组
-- 子 mod 放置位置：mods/weapons/mods/<ModName>/（带自己的 scripts/init.lua）
-- 适合放：独立的武器 mod。小队整体包请放 mods/squads/mods/ 下。
-- ============================================================

local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local mod = {
	id = "zhyty_cat_weapons",
	name = isChinese and "武器" or "Weapons",
	description = isChinese
		and "武器类 mod 分组，展开可单独勾选各武器子 mod。"
		or "Weapon mods group. Expand to toggle individual weapon submods.",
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
