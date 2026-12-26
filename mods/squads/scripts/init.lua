-- ============================================================
-- 分类目录：机甲战队 (Mech Squads) —— zhyTyMods 的分类容器子 mod
-- 本身不添加游戏内容，只让 Mod Content 菜单出现可折叠的「机甲战队」分组
-- 子 mod 放置位置：mods/squads/mods/<ModName>/（带自己的 scripts/init.lua）
-- 适合放：完整小队 mod。小队的专属机甲、专属武器、配套单位随小队放同一文件夹。
-- ============================================================

local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local mod = {
	id = "zhyty_cat_squads",
	name = isChinese and "机甲战队" or "Mech Squads",
	description = isChinese
		and "机甲战队（小队）类 mod 分组，展开可单独勾选各小队子 mod。"
		or "Mech squad mods group. Expand to toggle individual squad submods.",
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
