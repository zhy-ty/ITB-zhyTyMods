-- ============================================================
-- 拟态体（Mimic）—— 4 种真实的敌方单位
--
-- 设计（v0.2 定稿）：
--   基础型 TI_Mimic_Base ：无攻击技能，纯占场假敌人（计 1 个敌方单位、阻止任务结束、影响增援/击杀统计）
--   A  型 TI_Mimic_A    ：敌方回合对周围 3×3（不含自身）的其他敌方单位造成 2 点伤害
--   B  型 TI_Mimic_B    ：敌方回合对周围 3×3（不含自身）的其他敌方单位施加酸液
--   AB 型 TI_Mimic_AB   ：先造成 2 点伤害，再对存活者施加酸液
--
-- 实现要点：
--   1. 拟态体是真实 TEAM_ENEMY 单位：0 移速、1 血、正常敌方逻辑（AI 会规划行动）
--   2. 攻击技能继承 SelfTarget（目标只选自己所在格）+ GetTargetScore 返回高值，
--      保证 AI 每回合都给它排攻击（原版 BlobAtk1 同款写法）
--   3. GetSkillEffect 只对 TEAM_ENEMY 的格子生成效果 → 打自己的友方，不伤玩家单位/建筑
-- ============================================================

local mod = mod_loader.mods[modApi.currentMod]
local path = mod.scriptPath
local resPath = mod.resourcePath
local L = require(path .. "texts")

-- ------------------------------------------------------------
-- 稻草人诱饵贴图与图标
--   4 种拟态体都是「原版敌人贴图 + 木桩/横杆/稻草 + 单色重着色」，一眼能看出是诱饵：
--     base 白 = 跳虫 Leaper   a 绿 = 甲虫 Beetle
--     b    蓝 = 蝎子 Scorpion ab 红 = 弹跳虫首领 Bouncer（Boss）
--   帧规格沿用原版（帧宽高、帧数、PosX/PosY），整张表为单行（Height = 1）
--   待机 1 帧 / 攻击 4 帧 / 死亡 8 帧；sPawn 投掷生成的单位不需要 emerge 动画
--   技能图标 60x40；投掷物贴图在 weapons.lua 注册
-- ------------------------------------------------------------
local DECOYS = {
	-- key = { 待机{帧数, PosX, PosY}, 攻击{帧数, PosX, PosY}, 死亡{帧数, PosX, PosY} }
	base = { { 1, -29, -13 }, { 4, -29, -13 }, { 8, -38, -13 } },
	a    = { { 1, -28, -9  }, { 4, -28, -10 }, { 8, -27, -3  } },
	b    = { { 1, -23, -12 }, { 4, -22, -12 }, { 8, -25, -15 } },
	ab   = { { 1, -30, -6  }, { 4, -30, -6  }, { 8, -31, -5  } },
}
local DECOY_KEYS = { "base", "a", "b", "ab" }

for _, key in ipairs(DECOY_KEYS) do
	modApi:appendAsset("img/units/aliens/ti_decoy_" .. key .. ".png",
		resPath .. "img/units/aliens/ti_decoy_" .. key .. ".png")
	modApi:appendAsset("img/units/aliens/ti_decoy_" .. key .. "a.png",
		resPath .. "img/units/aliens/ti_decoy_" .. key .. "a.png")
	modApi:appendAsset("img/units/aliens/ti_decoy_" .. key .. "_death.png",
		resPath .. "img/units/aliens/ti_decoy_" .. key .. "_death.png")
end

for _, key in ipairs({ "a", "b", "ab" }) do
	modApi:appendAsset("img/weapons/ti_decoy_atk_" .. key .. ".png",
		resPath .. "img/weapons/ti_decoy_atk_" .. key .. ".png")
end

local a = ANIMS
for _, key in ipairs(DECOY_KEYS) do
	local spec = DECOYS[key]
	local base = a.EnemyUnit:new{
		Image = "units/aliens/ti_decoy_" .. key .. ".png",
		PosX = spec[1][2],
		PosY = spec[1][3],
		NumFrames = spec[1][1],
		Height = 1,
	}
	a["ti_decoy_" .. key] = base
	a["ti_decoy_" .. key .. "a"] = base:new{
		Image = "units/aliens/ti_decoy_" .. key .. "a.png",
		PosX = spec[2][2],
		PosY = spec[2][3],
		NumFrames = spec[2][1],
	}
	a["ti_decoy_" .. key .. "d"] = base:new{
		Image = "units/aliens/ti_decoy_" .. key .. "_death.png",
		PosX = spec[3][2],
		PosY = spec[3][3],
		NumFrames = spec[3][1],
		Time = 0.14,
		Loop = false,
	}
end

-- 遍历 p1 周围 3×3（不含 p1 自身）里的敌方单位
local function ForEachEnemyAround(p1, fn)
	for dx = -1, 1 do
		for dy = -1, 1 do
			if dx ~= 0 or dy ~= 0 then
				local loc = Point(p1.x + dx, p1.y + dy)
				if Board:IsValid(loc) and Board:IsPawnSpace(loc) then
					local pawn = Board:GetPawn(loc)
					if pawn and pawn:GetTeam() == TEAM_ENEMY then
						fn(loc, pawn)
					end
				end
			end
		end
	end
end

-- 给 SpaceDamage 固定挂酸液（2026-12-26 用户决定：不再随机 4 种状态）
-- 附带 sAnimation，避免 0 伤害的状态效果被结算器跳过
local function ApplyAcid(d)
	d.iAcid = EFFECT_CREATE
	d.sAnimation = "ExploAir1"
	return "Acid"
end

-- ------------------------------------------------------------
-- 拟态冲击（A 型）
-- ------------------------------------------------------------
TI_MimicStrike = SelfTarget:new{
	Name = L.MimicAtkA_Name,
	Description = L.MimicAtkA_Desc,
	Class = "Enemy",
	Icon = "weapons/ti_decoy_atk_a.png",
	Damage = 2,
	Explosion = "",
	TipImage = {
		Unit = Point(2,2),
		Enemy = Point(2,1),
		Enemy2 = Point(3,1),
		Enemy3 = Point(1,1),
		Target = Point(2,2),
		CustomPawn = "TI_Mimic_A",
	},
}

function TI_MimicStrike:GetTargetScore(p1, p2)
	return 100
end

function TI_MimicStrike:GetSkillEffect(p1, p2)
	local ret = SkillEffect()
	ForEachEnemyAround(p1, function(loc, pawn)
		ret:AddQueuedDamage(SpaceDamage(loc, self.Damage))
	end)
	return ret
end

-- ------------------------------------------------------------
-- 拟态干扰（B 型）
-- ------------------------------------------------------------
TI_MimicDisrupt = SelfTarget:new{
	Name = L.MimicAtkB_Name,
	Description = L.MimicAtkB_Desc,
	Class = "Enemy",
	Icon = "weapons/ti_decoy_atk_b.png",
	Damage = 0,
	Explosion = "",
	TipImage = {
		Unit = Point(2,2),
		Enemy = Point(2,1),
		Enemy2 = Point(3,1),
		Enemy3 = Point(1,1),
		Target = Point(2,2),
		CustomPawn = "TI_Mimic_B",
	},
}

function TI_MimicDisrupt:GetTargetScore(p1, p2)
	return 100
end

function TI_MimicDisrupt:GetSkillEffect(p1, p2)
	local ret = SkillEffect()
	local logs = {}
	ForEachEnemyAround(p1, function(loc, pawn)
		local d = SpaceDamage(loc, 0)
		local status = ApplyAcid(d)
		-- 用 AddDamage（即时效果队列）而非 AddQueuedDamage，0 伤害 + 状态才稳定生效
		ret:AddDamage(d)
		if not Board:IsTipImage() then
			logs[#logs + 1] = string.format("(%d,%d):%s#%d", loc.x, loc.y, status, pawn:GetId())
		end
	end)
	if not Board:IsTipImage() then
		LOG("Temporal: MimicDisrupt p1=(" .. p1.x .. "," .. p1.y .. ") targets=" .. #logs .. " [" .. table.concat(logs, " ") .. "]")
	end
	return ret
end

-- ------------------------------------------------------------
-- 拟态冲击·干扰（AB 型）
-- 先 2 点伤害，再在伤害结算后对 3×3 内存活的敌方单位施加酸液
-- ------------------------------------------------------------
TI_MimicStrikeDisrupt = SelfTarget:new{
	Name = L.MimicAtkAB_Name,
	Description = L.MimicAtkAB_Desc,
	Class = "Enemy",
	Icon = "weapons/ti_decoy_atk_ab.png",
	Damage = 2,
	Explosion = "",
	TipImage = {
		Unit = Point(2,2),
		Enemy = Point(2,1),
		Enemy2 = Point(3,1),
		Enemy3 = Point(1,1),
		Target = Point(2,2),
		CustomPawn = "TI_Mimic_AB",
	},
}

function TI_MimicStrikeDisrupt:GetTargetScore(p1, p2)
	return 100
end

function TI_MimicStrikeDisrupt:GetSkillEffect(p1, p2)
	local ret = SkillEffect()
	ForEachEnemyAround(p1, function(loc, pawn)
		ret:AddQueuedDamage(SpaceDamage(loc, self.Damage))
	end)
	-- 伤害结算完后再扫描 3×3 存活敌方单位施加酸液
	-- 双包装：等当前攻击效果结束、棋盘空闲时再 Board:AddEffect（直接调用在忙碌状态下不生效）
	ret:AddQueuedScript(string.format([[
		local fx = SkillEffect();
		fx:AddScript("TI_MimicApplyStatus(%s)");
		Board:AddEffect(fx);
	]], p1:GetString()))
	return ret
end

-- 由 AB 型技能的 AddQueuedScript 调用：对 p1 周围 3×3 存活的敌方单位施加酸液
function TI_MimicApplyStatus(p1)
	if not Board or not p1 then
		return
	end
	local fx = SkillEffect()
	local logs = {}
	ForEachEnemyAround(p1, function(loc, pawn)
		local d = SpaceDamage(loc, 0)
		local status = ApplyAcid(d)
		fx:AddDamage(d)
		if not Board:IsTipImage() then
			logs[#logs + 1] = string.format("(%d,%d):%s#%d", loc.x, loc.y, status, pawn:GetId())
		end
	end)
	if not Board:IsTipImage() then
		LOG("Temporal: MimicApplyStatus p1=(" .. p1.x .. "," .. p1.y .. ") targets=" .. #logs .. " [" .. table.concat(logs, " ") .. "]")
	end
	Board:AddEffect(fx)
end

-- ------------------------------------------------------------
-- 旧存档兼容：旧版技能 id 带 _A/_B/_AB 后缀，旧存档里已生成的拟态体武器字段仍指向这些 id
-- （改名后如果不保留别名，读旧档时引擎查 _G["TI_MimicAtk_AB"] 会报错并卡黑屏）
-- ------------------------------------------------------------
TI_MimicAtk = TI_MimicStrikeDisrupt      -- 兜底基 id（引擎去掉升级后缀时的查找目标）
TI_MimicAtk_A = TI_MimicStrike
TI_MimicAtk_B = TI_MimicDisrupt
TI_MimicAtk_AB = TI_MimicStrikeDisrupt

-- ------------------------------------------------------------
-- 4 种拟态体单位（稻草人诱饵贴图：ti_decoy_base / a / b / ab）
-- ------------------------------------------------------------
TI_Mimic_Base = Pawn:new{
	Name = L.MimicBase_Name,
	Health = 1,
	MoveSpeed = 0,
	Image = "ti_decoy_base",
	ImageOffset = 0,
	Portrait = "enemy/LeaperB",
	SkillList = {},
	SoundLocation = "/enemy/blob_1/",
	DefaultTeam = TEAM_ENEMY,
	ImpactMaterial = IMPACT_BLOB,
	Corpse = false,
}
AddPawn("TI_Mimic_Base")

TI_Mimic_A = Pawn:new{
	Name = L.MimicA_Name,
	Health = 1,
	MoveSpeed = 0,
	Image = "ti_decoy_a",
	ImageOffset = 0,
	Portrait = "enemy/BeetleB",
	SkillList = { "TI_MimicStrike" },
	SoundLocation = "/enemy/blob_2/",
	DefaultTeam = TEAM_ENEMY,
	ImpactMaterial = IMPACT_BLOB,
	Corpse = false,
}
AddPawn("TI_Mimic_A")

TI_Mimic_B = Pawn:new{
	Name = L.MimicB_Name,
	Health = 1,
	MoveSpeed = 0,
	Image = "ti_decoy_b",
	ImageOffset = 0,
	Portrait = "enemy/ScorpionB",
	SkillList = { "TI_MimicDisrupt" },
	SoundLocation = "/enemy/spiderling_1/",
	DefaultTeam = TEAM_ENEMY,
	ImpactMaterial = IMPACT_FLESH,
	Corpse = false,
}
AddPawn("TI_Mimic_B")

TI_Mimic_AB = Pawn:new{
	Name = L.MimicAB_Name,
	Health = 1,
	MoveSpeed = 0,
	Image = "ti_decoy_ab",
	ImageOffset = 0,
	Portrait = "enemy/BouncerB",
	SkillList = { "TI_MimicStrikeDisrupt" },
	SoundLocation = "/enemy/spiderling_2/",
	DefaultTeam = TEAM_ENEMY,
	ImpactMaterial = IMPACT_FLESH,
	Corpse = false,
}
AddPawn("TI_Mimic_AB")

-- ------------------------------------------------------------
-- 文本注册（单位名 / 技能名与描述 / 技能提示）
-- ------------------------------------------------------------
if Pawn_Texts then
	Pawn_Texts["TI_Mimic_Base"] = L.MimicBase_Name
	Pawn_Texts["TI_Mimic_A"] = L.MimicA_Name
	Pawn_Texts["TI_Mimic_B"] = L.MimicB_Name
	Pawn_Texts["TI_Mimic_AB"] = L.MimicAB_Name
end

modApi:addWeapon_Texts{
	TI_MimicStrike_Name = L.MimicAtkA_Name,
	TI_MimicStrike_Description = L.MimicAtkA_Desc,
	TI_MimicDisrupt_Name = L.MimicAtkB_Name,
	TI_MimicDisrupt_Description = L.MimicAtkB_Desc,
	TI_MimicStrikeDisrupt_Name = L.MimicAtkAB_Name,
	TI_MimicStrikeDisrupt_Description = L.MimicAtkAB_Desc,
}

return {
	MimicTypes = { "TI_Mimic_Base", "TI_Mimic_A", "TI_Mimic_B", "TI_Mimic_AB" },
}
