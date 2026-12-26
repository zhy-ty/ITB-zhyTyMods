-- ============================================================
-- 分类目录：其他 (Misc) —— zhyTyMods 的分类容器子 mod
-- 本身不添加游戏内容，只让 Mod Content 菜单出现可折叠的「其他」分组
-- 子 mod 放置位置：mods/misc/mods/<ModName>/（带自己的 scripts/init.lua）
-- 适合放：跨多类的综合功能、机制改动或不好归入四大类的杂项 mod。
-- ============================================================

local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local mod = {
	id = "zhyty_cat_misc",
	name = isChinese and "其他" or "Misc",
	description = isChinese
		and "其他 / 综合类 mod 分组，展开可单独勾选各子 mod。"
		or "Miscellaneous and cross-category mods. Expand to toggle individual submods.",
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
