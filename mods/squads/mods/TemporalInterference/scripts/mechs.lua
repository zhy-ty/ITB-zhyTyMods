-- ============================================================
-- 时隙裂痕（Timeslot Rift）—— 3 台机甲 + 小队注册 + 配色方案
--
-- 机甲与初始武器：
--   TI_TemporalMech   时序扰动   Science  HP 2 / 移速 4
--     双武器：Science_TemporalAccelerate（时间加速）+ Science_TemporalSlow（时间减速）
--   TI_MimicMech      拟态干扰   Ranged   HP 3 / 移速 3
--     初始武器：Ranged_MimicDeception（拟态诱饵）
--   TI_ResonanceMech  强敌共振   Brute    HP 4 / 移速 3
--     初始武器：Brute_CounterpressureAmp（逆压增强）
--
-- 反应堆：与原版一致初始 0 反应堆核心（ReactorCosts 沿用原版 1/2 核曲线）。
--   4 把初始武器 PowerCost 均为 0，不装核心也能正常使用。
--
-- 贴图与换色：
--   每台机甲 7 张 PNG 在 img/units/player/ 下，像素严格使用 ITB 基准 8 色
--   （color_map.lua 第 1 套色）+ (2,2,1) 深描边 + (0,0,0,77) 地影，因此引擎能按
--   调色板 8 槽重映射（lights 发光槽 / main_* 主甲 4 档 / metal_* 金属 3 档）。
--   三套定制调色板在 init 中通过 modApi:addPalette 注册（必须在 finalizePalettes
--   之前），ImageOffset 用 getPaletteImageOffset 取得；调色板顺序被玩家调整时，
--   加载器 loadPaletteOrder 会自动重定向机甲的 ImageOffset。
--
-- 生命周期注意（已核对 mod_loader.lua:705 loadModContent）：
--   加载器每次 load 前都会调用 modApi:resetModContent() 清空小队列表，
--   所以 addSquad 必须在 load()（或本 mod 的 onModLoaded）里执行，不能只在 init 执行。
--   addPalette 则必须在 init() 里执行（游戏初始化完成后禁止再加调色板）。
-- ============================================================

local mod = mod_loader.mods[modApi.currentMod]
local path = mod.scriptPath
local resPath = mod.resourcePath
local L = require(path .. "texts")

-- 调色板 id（全局唯一，带本 mod 标识前缀）
local PAL_MIMIC = "temporal_interference_palette_mimic_olive"
local PAL_TEMPORAL = "temporal_interference_palette_chrono_brass"
local PAL_RESONANCE = "temporal_interference_palette_resonance_orange"

-- ------------------------------------------------------------
-- 1. 注册 7x3 = 21 张机甲贴图 + 小队图标（小队图标走文件路径直接传给 addSquad）
-- ------------------------------------------------------------
local MECH_KEYS = { "ti_mimic_mech", "ti_temporal_mech", "ti_resonance_mech" }
local FILE_SUFFIXES = { "", "a", "w", "_broken", "w_broken", "_ns", "_h" }

for _, key in ipairs(MECH_KEYS) do
	for _, suffix in ipairs(FILE_SUFFIXES) do
		local rel = "img/units/player/" .. key .. suffix .. ".png"
		modApi:appendAsset(rel, resPath .. rel)
	end
end

-- ------------------------------------------------------------
-- 2. 调色板（init 阶段注册）
-- ------------------------------------------------------------
modApi:addPalette{
	id = PAL_TEMPORAL,
	name = L.Pal_Temporal_Name,
	image = "img/units/player/ti_temporal_mech_ns.png",
	colorMap = {
		lights =         {  92, 246, 238 },
		main_highlight = { 240, 226, 182 },
		main_light =     { 198, 172, 112 },
		main_mid =       { 128, 102,  62 },
		main_dark =      {  62,  46,  30 },
		metal_dark =     {  38,  36,  42 },
		metal_mid =      {  88,  82,  98 },
		metal_light =    { 162, 164, 172 },
	},
}

modApi:addPalette{
	id = PAL_MIMIC,
	name = L.Pal_Mimic_Name,
	image = "img/units/player/ti_mimic_mech_ns.png",
	colorMap = {
		lights =         { 156, 255, 112 },
		main_highlight = { 174, 186, 136 },
		main_light =     { 116, 130,  88 },
		main_mid =       {  66,  76,  52 },
		main_dark =      {  27,  33,  24 },
		metal_dark =     {  32,  34,  34 },
		metal_mid =      {  72,  78,  74 },
		metal_light =    { 138, 146, 130 },
	},
}

modApi:addPalette{
	id = PAL_RESONANCE,
	name = L.Pal_Resonance_Name,
	image = "img/units/player/ti_resonance_mech_ns.png",
	colorMap = {
		lights =         { 255,  92,  52 },
		main_highlight = { 240, 138,  56 },
		main_light =     { 198,  90,  38 },
		main_mid =       { 128,  54,  28 },
		main_dark =      {  60,  28,  20 },
		metal_dark =     {  36,  34,  32 },
		metal_mid =      {  86,  80,  74 },
		metal_light =    { 196, 184, 156 },
	},
}

-- ------------------------------------------------------------
-- 3. 动画注册
--    帧规格：48x46，脚底基准线在 local y=39 -> PosY = 32 - 39 = -7
--    水平中心 local x=24 -> PosX = -24（屏幕中心 x=0，与原版 mech_punch 对齐）
--    注意：ANIMS 子动画键名是 <Image>a / <Image>w / <Image>_broken /
--          <Image>w_broken / <Image>_ns（与原版 MechPunch 系列一致）
-- ------------------------------------------------------------
local a = ANIMS
for _, key in ipairs(MECH_KEYS) do
	local posX, posY = -24, -7
	local img = "units/player/" .. key
	a[key] = a.MechUnit:new{ Image = img .. ".png", PosX = posX, PosY = posY }
	a[key .. "a"] = a.MechUnit:new{ Image = img .. "a.png", PosX = posX, PosY = posY, NumFrames = 4 }
	a[key .. "w"] = a.MechUnit:new{ Image = img .. "w.png", PosX = posX, PosY = posY }
	a[key .. "_broken"] = a.MechUnit:new{ Image = img .. "_broken.png", PosX = posX, PosY = posY }
	a[key .. "w_broken"] = a.MechUnit:new{ Image = img .. "w_broken.png", PosX = posX, PosY = posY }
	a[key .. "_ns"] = a.MechIcon:new{ Image = img .. "_ns.png" }
end

-- ------------------------------------------------------------
-- 4. 机甲 Pawn 定义
-- ------------------------------------------------------------
TI_TemporalMech = Pawn:new{
	Name = L.MechTemporal_Name,
	Class = "Science",
	Health = 2,
	MoveSpeed = 4,
	Image = "ti_temporal_mech",
	ImageOffset = modApi:getPaletteImageOffset(PAL_TEMPORAL),
	SkillList = { "Science_TemporalAccelerate", "Science_TemporalSlow" },
	SoundLocation = "/mech/science/science_mech/",
	DefaultTeam = TEAM_PLAYER,
	ImpactMaterial = IMPACT_METAL,
	Massive = true,
}
AddPawnName("TI_TemporalMech")

TI_MimicMech = Pawn:new{
	Name = L.MechMimic_Name,
	Class = "Ranged",
	Health = 3,
	MoveSpeed = 3,
	Image = "ti_mimic_mech",
	ImageOffset = modApi:getPaletteImageOffset(PAL_MIMIC),
	SkillList = { "Ranged_MimicDeception" },
	SoundLocation = "/mech/distance/artillery/",
	DefaultTeam = TEAM_PLAYER,
	ImpactMaterial = IMPACT_METAL,
	Massive = true,
}
AddPawnName("TI_MimicMech")

TI_ResonanceMech = Pawn:new{
	Name = L.MechResonance_Name,
	Class = "Brute",
	Health = 4,
	MoveSpeed = 3,
	Image = "ti_resonance_mech",
	ImageOffset = modApi:getPaletteImageOffset(PAL_RESONANCE),
	SkillList = { "Brute_CounterpressureAmp" },
	SoundLocation = "/mech/brute/tank/",
	DefaultTeam = TEAM_PLAYER,
	ImpactMaterial = IMPACT_METAL,
	Massive = true,
}
AddPawnName("TI_ResonanceMech")

-- ------------------------------------------------------------
-- 5. 文本与小队注册函数（供 init.lua 调用）
-- ------------------------------------------------------------
local function registerTexts()
	Pawn_Texts = Pawn_Texts or {}
	local names = {
		TI_TemporalMech = L.MechTemporal_Name,
		TI_MimicMech = L.MechMimic_Name,
		TI_ResonanceMech = L.MechResonance_Name,
	}
	for id, name in pairs(names) do
		Pawn_Texts[id] = name
		-- 同时写入 modApi 字典，覆盖 C++/sdlext GetText 查询路径
		if modApi.setText then
			modApi:setText(id, name)
		end
	end
end

local function registerSquad()
	modApi:addSquad(
		{
			id = "Timeslot_Rift",
			"Timeslot Rift",
			"TI_TemporalMech",
			"TI_MimicMech",
			"TI_ResonanceMech",
		},
		L.Squad_Name,
		L.Squad_Desc,
		resPath .. "img/squad_icon.png"
	)
	local sq = modApi.mod_squads_by_id and modApi.mod_squads_by_id["Timeslot_Rift"]
	local okText, t1 = pcall(GetText, "TI_TemporalMech")
	LOG(string.format(
		"Temporal: Squad registered Timeslot_Rift (inModSquads=%s, totalSquads=%d, label=%s, GetText(TI_TemporalMech)=%s)",
		tostring(sq ~= nil), #modApi.mod_squads, L.Squad_Name, tostring(okText and t1 or "err")
	))
end

registerTexts()

LOG(string.format(
	"Temporal: Mechs registered (TI_TemporalMech HP=%d Move=%d; TI_MimicMech HP=%d Move=%d; TI_ResonanceMech HP=%d Move=%d), palette offsets %d/%d/%d",
	TI_TemporalMech.Health, TI_TemporalMech.MoveSpeed,
	TI_MimicMech.Health, TI_MimicMech.MoveSpeed,
	TI_ResonanceMech.Health, TI_ResonanceMech.MoveSpeed,
	TI_TemporalMech.ImageOffset, TI_MimicMech.ImageOffset, TI_ResonanceMech.ImageOffset
))

return {
	registerTexts = registerTexts,
	registerSquad = registerSquad,
}
