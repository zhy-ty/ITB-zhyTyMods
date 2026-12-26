-- ============================================================
-- 分类目录：敌方单位 (Enemy Units) —— zhyTyMods 的分类容器子 mod
-- 本身不添加游戏内容，只让 Mod Content 菜单出现可折叠的「敌方单位」分组
-- 子 mod 放置位置：mods/enemies/mods/<ModName>/（带自己的 scripts/init.lua）
-- 适合放：独立的敌人 / Boss / 敌方阵营 mod。小队专属敌人随小队包放一起。
-- ============================================================

local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local mod = {
	id = "zhyty_cat_enemies",
	name = isChinese and "敌方单位" or "Enemy Units",
	description = isChinese
		and "敌方单位类 mod 分组，展开可单独勾选各敌人子 mod。"
		or "Enemy unit mods group. Expand to toggle individual enemy submods.",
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
