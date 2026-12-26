-- ============================================================
-- 时隙裂痕（Timeslot Rift）—— 4 把武器
--
--   Science_TemporalAccelerate   时间加速（时序扰动 · 主武器）
--   Science_TemporalSlow         时间减速（时序扰动 · 副武器）
--   Brute_CounterpressureAmp     逆压增强（强敌共振）
--   Ranged_MimicDeception        拟态诱饵（拟态干扰）
--
-- 设计文档：docs/时隙裂痕-设计.md（v0.5）
-- ============================================================

local mod = mod_loader.mods[modApi.currentMod]
local path = mod.scriptPath
local resPath = mod.resourcePath
local L = require(path .. "texts")

-- ------------------------------------------------------------
-- 注册自定义贴图（游戏从 img/ 下找资源，Icon / Projectile 字段写去掉 "img/" 的路径）
-- 注意：资源路径用 resourcePath（指向 mod 根目录），脚本 require 用 scriptPath
-- ------------------------------------------------------------
modApi:appendAsset("img/weapons/temporal_accelerate.png", resPath .. "img/weapons/temporal_accelerate.png")
modApi:appendAsset("img/weapons/temporal_slow.png", resPath .. "img/weapons/temporal_slow.png")
modApi:appendAsset("img/weapons/counterpressure_amp.png", resPath .. "img/weapons/counterpressure_amp.png")
modApi:appendAsset("img/weapons/mimic_deception.png", resPath .. "img/weapons/mimic_deception.png")

-- 拟态欺诈的投掷物贴图（4 个变体各一张，24x20 单帧，取自对应诱饵的待机帧）
for _, key in ipairs({ "base", "a", "b", "ab" }) do
	modApi:appendAsset("img/effects/shotup_ti_decoy_" .. key .. ".png",
		resPath .. "img/effects/shotup_ti_decoy_" .. key .. ".png")
end

-- ------------------------------------------------------------
-- 通用工具
-- ------------------------------------------------------------
local function LocStr(loc)
	if not loc then
		return "nil"
	end
	return "(" .. tostring(loc.x) .. "," .. tostring(loc.y) .. ")"
end

local function IsEnemyAt(loc)
	if not Board:IsPawnSpace(loc) then
		return false
	end
	local pawn = Board:GetPawn(loc)
	return pawn ~= nil and pawn:GetTeam() == TEAM_ENEMY
end

-- 取 p1 到 p2 连线上（不含两端）经过的所有格子
local function GetLineCells(p1, p2)
	local cells, seen = {}, {}
	local dx, dy = p2.x - p1.x, p2.y - p1.y
	local steps = 64
	for i = 1, steps - 1 do
		local t = i / steps
		local x = math.floor(p1.x + dx * t + 0.5)
		local y = math.floor(p1.y + dy * t + 0.5)
		if not (x == p1.x and y == p1.y) and not (x == p2.x and y == p2.y) then
			local key = x .. "," .. y
			if not seen[key] then
				seen[key] = true
				cells[#cells + 1] = Point(x, y)
			end
		end
	end
	return cells
end

-- 视线不能被阻挡：连线上任一中间格被单位 / 建筑 / 山体挡住就返回 false
local function HasLineOfSight(p1, p2)
	local cells = GetLineCells(p1, p2)
	for _, c in ipairs(cells) do
		if Board:IsBlocked(c, PATH_PROJECTILE) then
			return false
		end
	end
	return true
end

-- memedit 是否已校准：校准后它的 GetQueued 覆写会让 iQueuedSkill 变成"当前选中武器"，不能当技能下标用
local function IsMemeditActive()
	if memedit and type(memedit.get) == "function" then
		local ok, v = pcall(function() return memedit:get() end)
		return ok and v ~= nil
	end
	return false
end

-- 读取敌人本回合已计划的攻击；没有攻击计划（含冰冻 / 烟雾 / 仅移动）时返回 nil
local function GetQueuedAttack(pawn)
	if not pawn or pawn:GetTeam() ~= TEAM_ENEMY then
		return nil
	end
	local ok, queued = pcall(function() return pawn:GetQueued() end)
	if not ok or type(queued) ~= "table" then
		return nil
	end
	local skillIndex = queued.iQueuedSkill
	if not IsMemeditActive() then
		-- 原版：iQueuedSkill = -1 无行动 / 0 仅移动 / >0 技能下标
		if type(skillIndex) ~= "number" or skillIndex <= 0 then
			return nil
		end
	end
	local origin = queued.piOrigin
	local target = queued.piTarget or queued.piQueuedShot
	if not origin or not target then
		return nil
	end
	if not Board:IsValid(origin) or not Board:IsValid(target) then
		return nil
	end

	-- 取技能 id：优先 SkillList[下标]，其次 GetQueuedWeapon()，单技能敌人直接取 SkillList[1]
	local pawnDef = _G[pawn:GetType()]
	local skills = pawnDef and pawnDef.SkillList or {}
	local weaponId = nil
	if type(skillIndex) == "number" and skills[skillIndex] then
		weaponId = skills[skillIndex]
	end
	if not weaponId then
		local okW, w = pcall(function() return pawn:GetQueuedWeapon() end)
		if okW and type(w) == "string" and w ~= "" then
			weaponId = w
		end
	end
	if not weaponId and #skills == 1 then
		weaponId = skills[1]
	end
	if not weaponId then
		return nil
	end
	local weapon = _G[weaponId]
	if type(weapon) ~= "table" or type(weapon.GetSkillEffect) ~= "function" then
		return nil
	end

	return { weaponId = weaponId, weapon = weapon, origin = origin, target = target, skillIndex = skillIndex }
end

-- 时间减速的目标格：5×5 内、视线未被阻挡、有攻击计划的敌人
local function BuildTimeWeaponTargets(p)
	local ret = PointList()
	for dx = -2, 2 do
		for dy = -2, 2 do
			if dx ~= 0 or dy ~= 0 then
				local loc = Point(p.x + dx, p.y + dy)
				if Board:IsValid(loc) and IsEnemyAt(loc) and HasLineOfSight(p, loc) then
					if GetQueuedAttack(Board:GetPawn(loc)) then
						ret:push_back(loc)
					end
				end
			end
		end
	end
	return ret
end

-- 时间加速的目标格：5×5 内、视线未被阻挡（升级 A 可无视）、本回合已经行动过的友方单位（不含自己、不含被冰冻的）
local function BuildAccelTargets(p, ignoreBlock)
	local ret = PointList()
	local caster = Board:GetPawn(p)
	local casterId = caster and caster:GetId() or -1
	for dx = -2, 2 do
		for dy = -2, 2 do
			if dx ~= 0 or dy ~= 0 then
				local loc = Point(p.x + dx, p.y + dy)
				if Board:IsValid(loc) and Board:IsPawnSpace(loc) then
					local pawn = Board:GetPawn(loc)
					if pawn
						and pawn:GetTeam() == TEAM_PLAYER
						and pawn:GetId() ~= casterId
						and not pawn:IsDead()
						and not pawn:IsFrozen()
						and not pawn:IsActive()
						and (ignoreBlock or HasLineOfSight(p, loc)) then
						ret:push_back(loc)
					end
				end
			end
		end
	end
	return ret
end

-- 逆压增幅伤害：场上敌方单位总数 + 升级加成（2026-12-26 用户决定去掉 -1）
-- 不用 Board:GetPawnCount(TEAM_ENEMY)：逐个遍历敌方 pawn，排除已死 / 尚未出土（spawning）的单位
local function CountEnemiesOnField()
	local n = 0
	local list = Board:GetPawns(TEAM_ENEMY)
	for i = 1, list:size() do
		local id = list:index(i)
		local pawn = Board:GetPawn(id)
		if pawn and pawn:GetTeam() == TEAM_ENEMY and not pawn:IsDead() then
			local loc = pawn:GetSpace()
			if loc and Board:IsValid(loc) and not Board:IsSpawning(loc) then
				n = n + 1
			end
		end
	end
	return n
end

local function GetAmpDamage(bonus, count)
	count = count or CountEnemiesOnField()
	return count + (bonus or 0)
end

-- 调试用：列出棋盘上所有敌方 pawn（含被过滤掉的）及状态
local function DescribeEnemyPawns()
	local list = Board:GetPawns(TEAM_ENEMY)
	local parts = {}
	for i = 1, list:size() do
		local id = list:index(i)
		local pawn = Board:GetPawn(id)
		if pawn then
			local loc = pawn:GetSpace()
			local tag = ""
			if pawn:IsDead() then
				tag = tag .. "(dead)"
			end
			if loc and Board:IsValid(loc) and Board:IsSpawning(loc) then
				tag = tag .. "(spawning)"
			end
			parts[#parts + 1] = string.format("%d:%s@%s%s", id, tostring(pawn:GetType()), LocStr(loc), tag)
		end
	end
	return table.concat(parts, ",")
end

-- 逆压增幅命中后的调试日志（由 AddScript 在执行时调用）
function Temporal_AmpAfter(loc)
	if not Board or not loc then
		return
	end
	local pawn = Board:IsPawnSpace(loc) and Board:GetPawn(loc) or nil
	if pawn then
		LOG(string.format(
			"Temporal: Amp after hit loc=%s pawn=%s#%d hp=%d dead=%s",
			LocStr(loc), tostring(pawn:GetType()), pawn:GetId(), pawn:GetHealth(), tostring(pawn:IsDead())
		))
	else
		LOG(string.format("Temporal: Amp after hit loc=%s no pawn at tile (killed/removed)", LocStr(loc)))
	end
end

-- 拟态体类型判断 / 计数
local MIMIC_TYPES = {
	TI_Mimic_Base = true,
	TI_Mimic_A = true,
	TI_Mimic_B = true,
	TI_Mimic_AB = true,
}

local function IsMimicType(pawnType)
	return MIMIC_TYPES[pawnType] == true
end

-- ------------------------------------------------------------
-- 效果执行函数（由 SkillEffect 的 AddScript 调用，必须是全局函数）
-- ------------------------------------------------------------

-- 时间加速（2026-12-26 改版）：指定一个已行动过的友方单位，让它额外获得一次行动机会
-- 调用时机：由 GetSkillEffect 的双包装脚本触发（棋盘空闲时）
function Temporal_Accelerate(pawnId, grantShield)
	if not Board or not pawnId or pawnId < 0 then
		return
	end
	if not Board:IsPawnAlive(pawnId) then
		return
	end
	local pawn = Board:GetPawn(pawnId)
	if not pawn or pawn:GetTeam() ~= TEAM_PLAYER then
		return
	end

	local loc = pawn:GetSpace()
	local wasActive = pawn:IsActive()

	-- 刷新行动状态：SetActive(true) = 当作本回合还没行动过（可再移动 + 再攻击）
	pawn:SetActive(true)
	-- 兜底：如果环境里可用（memedit 已校准），把"已移动"标记也清掉
	pcall(function()
		pawn:SetMovementSpent(false)
	end)

	-- 视觉反馈
	pcall(function()
		Board:Ping(loc, GL_Color(100, 255, 100))
	end)

	LOG(string.format(
		"Temporal: Accelerate friendly pawn %d (%s) at %s wasActive=%s nowActive=%s shield=%s",
		pawnId, tostring(pawn:GetType()), LocStr(loc), tostring(wasActive), tostring(pawn:IsActive()), tostring(grantShield)
	))

	-- 升级 B：额外给目标 1 点护盾
	if grantShield then
		local fx = SkillEffect()
		local d = SpaceDamage(loc, 0)
		d.iShield = EFFECT_CREATE
		fx:AddDamage(d)
		Board:AddEffect(fx)
	end
end

-- 时间减速：把目标挪到敌方行动队列末尾（RemovePawn + AddPawn 同一对象，排到列表最后）
local function MoveToEndOfOrder(pawn)
	local loc = pawn:GetSpace()
	if not Board:IsValid(loc) then
		return
	end
	local id = pawn:GetId()
	pawn:SetInvisible(true)
	Board:RemovePawn(pawn)
	Board:AddPawn(pawn, loc)
	modApi:runLater(function()
		if Board and Board:IsPawnAlive(id) then
			local p = Board:GetPawn(id)
			if p then
				p:SetInvisible(false)
			end
		end
	end)
end

-- 时间减速：把目标行动位挪到最后，再结算升级伤害
function Temporal_Slow(pawnId, bonus)
	if not Board or not pawnId or pawnId < 0 then
		return
	end
	if not Board:IsPawnAlive(pawnId) then
		return
	end
	local pawn = Board:GetPawn(pawnId)
	if not pawn or pawn:GetTeam() ~= TEAM_ENEMY then
		return
	end
	local loc = pawn:GetSpace()

	MoveToEndOfOrder(pawn)

	LOG(string.format("Temporal: Slow pawn %d (%s) at %s bonus=%d", pawnId, tostring(pawn:GetType()), LocStr(loc), bonus or 0))

	if bonus and bonus > 0 then
		local fx = SkillEffect()
		fx:AddSafeDamage(SpaceDamage(loc, bonus))
		Board:AddEffect(fx)
	end
end

-- 拟态体数量上限：场上超过 2 个时，最早生成的（pawn id 最小）拟态体死亡
-- 由拟态欺诈的 AddScript 在投掷物落地后调用：先双包装等棋盘空闲，再延后一帧等新拟态体生成完
function Temporal_TrimMimics()
	local fx = SkillEffect()
	fx:AddScript("Temporal_TrimMimicsNow()")
	Board:AddEffect(fx)
end

function Temporal_TrimMimicsNow()
	modApi:runLater(function()
		if not Board then
			return
		end
		local list = Board:GetPawns(TEAM_ENEMY)
		local mimics = {}
		for i = 1, list:size() do
			local id = list:index(i)
			local pawn = Board:GetPawn(id)
			if pawn and IsMimicType(pawn:GetType()) then
				mimics[#mimics + 1] = { id = id, pawn = pawn, loc = pawn:GetSpace() }
			end
		end
		if #mimics <= 2 then
			return
		end
		table.sort(mimics, function(a, b) return a.id < b.id end)
		local excess = #mimics - 2
		local fx = SkillEffect()
		for i = 1, excess do
			local m = mimics[i]
			fx:AddSafeDamage(SpaceDamage(m.loc, 99))
			LOG(string.format("Temporal: TrimMimics kill oldest mimic id=%d at %s (total=%d)", m.id, LocStr(m.loc), #mimics))
		end
		Board:AddEffect(fx)
	end)
end

-- ------------------------------------------------------------
-- 武器 1：时间加速（Science_TemporalAccelerate）
-- ------------------------------------------------------------
Science_TemporalAccelerate = Skill:new{
	Name = L.Accel_Name,
	Description = L.Accel_Desc,
	Icon = "weapons/temporal_accelerate.png",
	Class = "Science",
	Rarity = 3,
	PowerCost = 0,
	Upgrades = 2,
	UpgradeCost = { 1, 2 },
	UpgradeList = { L.Accel_Upgrade1, L.Accel_Upgrade2 },
	IgnoreBlock = false,   -- 升级 A：无视视线阻挡
	GrantShield = false,   -- 升级 B：目标额外获得 1 点护盾
	TipImage = {
		Unit = Point(2,3),
		Friendly = Point(2,2),
		Target = Point(2,2),
	},
}

Science_TemporalAccelerate_A = Science_TemporalAccelerate:new{ IgnoreBlock = true }
Science_TemporalAccelerate_B = Science_TemporalAccelerate:new{ GrantShield = true }
Science_TemporalAccelerate_AB = Science_TemporalAccelerate:new{ IgnoreBlock = true, GrantShield = true }

function Science_TemporalAccelerate:GetTargetArea(p)
	return BuildAccelTargets(p, self.IgnoreBlock)
end

function Science_TemporalAccelerate:GetSkillEffect(p1, p2)
	local ret = SkillEffect()
	local pawn = Board:IsPawnSpace(p2) and Board:GetPawn(p2) or nil
	local pawnId = pawn and pawn:GetId() or -1
	-- 双包装：等当前效果结束、棋盘空闲时再刷新目标行动状态（社区 mod 的通用做法）
	ret:AddScript(string.format([[
		local fx = SkillEffect();
		fx:AddScript("Temporal_Accelerate(%d, %s)");
		Board:AddEffect(fx);
	]], pawnId, self.GrantShield and "true" or "false"))
	return ret
end

-- ------------------------------------------------------------
-- 武器 2：时间减速（Science_TemporalSlow）
-- ------------------------------------------------------------
Science_TemporalSlow = Skill:new{
	Name = L.Slow_Name,
	Description = L.Slow_Desc,
	Icon = "weapons/temporal_slow.png",
	Class = "Science",
	Rarity = 3,
	PowerCost = 0,
	Upgrades = 2,
	UpgradeCost = { 1, 2 },
	UpgradeList = { L.Slow_Upgrade1, L.Slow_Upgrade2 },
	BonusDamage = 0,
	TipImage = {
		Unit = Point(2,3),
		Enemy = Point(2,1),
		Target = Point(2,1),
	},
}

Science_TemporalSlow_A = Science_TemporalSlow:new{ BonusDamage = 1 }
Science_TemporalSlow_B = Science_TemporalSlow:new{ BonusDamage = 3 }
Science_TemporalSlow_AB = Science_TemporalSlow:new{ BonusDamage = 4 }

function Science_TemporalSlow:GetTargetArea(p)
	return BuildTimeWeaponTargets(p)
end

function Science_TemporalSlow:GetSkillEffect(p1, p2)
	local ret = SkillEffect()
	local pawn = Board:IsPawnSpace(p2) and Board:GetPawn(p2) or nil
	local pawnId = pawn and pawn:GetId() or -1
	-- 双包装：等当前效果结束、棋盘空闲后再执行（原因同时间加速）
	ret:AddScript(string.format([[
		local fx = SkillEffect();
		fx:AddScript("Temporal_Slow(%d, %d)");
		Board:AddEffect(fx);
	]], pawnId, self.BonusDamage or 0))
	return ret
end

-- ------------------------------------------------------------
-- 武器 3：逆压增强（Brute_CounterpressureAmp）
-- 2026-12-26 改版：不再局限相邻 1 格，可选 4 方向直线 1..（伤害总量）格（最大格数 = 伤害数）；
-- 总伤害（场上敌方单位总数 + 升级加成）按命中格数平分，余数给靠机甲的格子
-- ------------------------------------------------------------
Brute_CounterpressureAmp = Skill:new{
	Name = L.Amp_Name,
	Description = L.Amp_Desc,
	Icon = "weapons/counterpressure_amp.png",
	Class = "Brute",
	Rarity = 2,
	PowerCost = 0,
	Upgrades = 2,
	UpgradeCost = { 1, 2 },
	UpgradeList = { L.Amp_Upgrade1, L.Amp_Upgrade2 },
	BonusDamage = 0,
	Explosion = "",
	LaunchSound = "/weapons/titan_fist",
	TipImage = StandardTips.Melee,
}

Brute_CounterpressureAmp_A = Brute_CounterpressureAmp:new{ BonusDamage = 2 }
Brute_CounterpressureAmp_B = Brute_CounterpressureAmp:new{ BonusDamage = 2 }
Brute_CounterpressureAmp_AB = Brute_CounterpressureAmp:new{ BonusDamage = 4 }

-- 取 p1 到 p2 的直线格（从相邻格开始、含 p2）；不在 4 方向直线上或超距返回 nil
local function GetAmpLine(p1, p2, maxRange)
	for dir = DIR_START, DIR_END do
		for i = 1, maxRange do
			local loc = p1 + DIR_VECTORS[dir] * i
			if loc.x == p2.x and loc.y == p2.y then
				local line = {}
				for k = 1, i do
					line[#line + 1] = p1 + DIR_VECTORS[dir] * k
				end
				return line, dir
			end
		end
	end
	return nil, nil
end

-- 总伤害 total 平分给 n 格，余数依次给靠机甲的格子（如 5 分 2 格 → 3、2）
local function SplitAmpDamage(total, n)
	local base = math.floor(total / n)
	local rem = total - base * n
	local shares = {}
	for i = 1, n do
		shares[i] = base + ((i <= rem) and 1 or 0)
	end
	return shares
end

-- 目标格：4 方向直线 1..伤害总量 格内的任意合法格（最大格数 = 当前伤害数；不再要求有敌人）
-- 命中从相邻格到所选格的整条直线
function Brute_CounterpressureAmp:GetTargetArea(p)
	local ret = PointList()
	local maxRange = GetAmpDamage(self.BonusDamage, CountEnemiesOnField())
	for dir = DIR_START, DIR_END do
		for i = 1, maxRange do
			local loc = p + DIR_VECTORS[dir] * i
			if not Board:IsValid(loc) then
				break
			end
			ret:push_back(loc)
		end
	end
	return ret
end

function Brute_CounterpressureAmp:GetSkillEffect(p1, p2)
	local ret = SkillEffect()
	local count = CountEnemiesOnField()
	local engineCount = Board:GetPawnCount(TEAM_ENEMY)
	local total = GetAmpDamage(self.BonusDamage, count)

	local line, dir = GetAmpLine(p1, p2, total)
	if not line then
		line = { p2 }
		dir = GetDirection(p2 - p1)
	end
	local shares = SplitAmpDamage(total, #line)

	for i, loc in ipairs(line) do
		local damage = SpaceDamage(loc, shares[i])
		damage.sAnimation = "explopunch1_" .. dir
		if i == 1 then
			ret:AddMelee(p1, damage)
		else
			ret:AddDamage(damage)
		end
	end

	-- 调试日志：只在真正出手时执行（悬停预览不会执行 AddScript）
	if not Board:IsTipImage() then
		local parts = {}
		for i, loc in ipairs(line) do
			parts[#parts + 1] = LocStr(loc) .. "=" .. tostring(shares[i])
		end
		ret:AddScript(string.format(
			"LOG('Temporal: Amp total=%d count=%d engineCount=%d bonus=%d tiles=%d hits=[%s] enemies=[%s]')",
			total, count, engineCount, self.BonusDamage or 0, #line, table.concat(parts, " "), DescribeEnemyPawns()
		))
		for _, loc in ipairs(line) do
			ret:AddScript(string.format("Temporal_AmpAfter(%s)", loc:GetString()))
		end
	end
	return ret
end

-- ------------------------------------------------------------
-- 武器 4：拟态欺诈（Ranged_MimicDeception）
-- 继承 Deployable（LineArtillery 系）：4 方向直线、距离 2..ArtillerySize、只选合法空格
-- ------------------------------------------------------------
Ranged_MimicDeception = Deployable:new{
	Name = L.Mimic_Name,
	Description = L.Mimic_Desc,
	Icon = "weapons/mimic_deception.png",
	Class = "Ranged",
	Rarity = 3,
	PowerCost = 0,
	Limited = 0,   -- Deployable 默认 Limited = 1（每场 1 次），改成 0 = 不限次数
	Upgrades = 2,
	UpgradeCost = { 1, 2 },
	UpgradeList = { L.Mimic_Upgrade1, L.Mimic_Upgrade2 },
	Deployed = "TI_Mimic_Base",
	MinRange = 2,
	MaxRange = 4,
	ArtillerySize = 4,
	Projectile = "effects/shotup_ti_decoy_base.png",
	LaunchSound = "/weapons/bombling_throw",
	ImpactSound = "/impact/generic/bombling_land",
	TipImage = {
		Unit = Point(2,4),
		Enemy = Point(3,2),
		Target = Point(2,2),
	},
}

Ranged_MimicDeception_A = Ranged_MimicDeception:new{ Deployed = "TI_Mimic_A", Projectile = "effects/shotup_ti_decoy_a.png" }
Ranged_MimicDeception_B = Ranged_MimicDeception:new{ Deployed = "TI_Mimic_B", Projectile = "effects/shotup_ti_decoy_b.png" }
Ranged_MimicDeception_AB = Ranged_MimicDeception:new{ Deployed = "TI_Mimic_AB", Projectile = "effects/shotup_ti_decoy_ab.png" }

function Ranged_MimicDeception:GetTargetArea(point)
	local ret = PointList()
	for dir = DIR_START, DIR_END do
		for i = self.MinRange, self.MaxRange do
			local curr = Point(point + DIR_VECTORS[dir] * i)
			if not Board:IsValid(curr) then
				break
			end
			if not Board:IsBlocked(curr, PATH_GROUND) and not Board:IsPawnSpace(curr) then
				ret:push_back(curr)
			end
		end
	end
	return ret
end

function Ranged_MimicDeception:GetSkillEffect(p1, p2)
	local ret = SkillEffect()
	local damage = SpaceDamage(p2, 0)
	damage.sPawn = self.Deployed
	damage.sAnimation = ""
	ret:AddBounce(p1, 1)
	ret:AddArtillery(damage, self.Projectile)
	ret:AddBounce(p2, 1)
	-- 落地后检查上限：场上超过 2 个拟态体时，最早生成的那个死亡
	ret:AddDelay(0.1)
	ret:AddScript("Temporal_TrimMimics()")
	return ret
end

-- ------------------------------------------------------------
-- 升级文本（UpgradeList 名称 + 各变体升级描述）
-- ------------------------------------------------------------
modApi:addWeapon_Texts{
	Science_TemporalAccelerate_Upgrade1 = L.Accel_Upgrade1,
	Science_TemporalAccelerate_Upgrade2 = L.Accel_Upgrade2,
	Science_TemporalAccelerate_A_UpgradeDescription = L.Accel_A_Desc,
	Science_TemporalAccelerate_B_UpgradeDescription = L.Accel_B_Desc,
	Science_TemporalAccelerate_AB_UpgradeDescription = L.Accel_AB_Desc,

	Science_TemporalSlow_Upgrade1 = L.Slow_Upgrade1,
	Science_TemporalSlow_Upgrade2 = L.Slow_Upgrade2,
	Science_TemporalSlow_A_UpgradeDescription = L.Slow_A_Desc,
	Science_TemporalSlow_B_UpgradeDescription = L.Slow_B_Desc,
	Science_TemporalSlow_AB_UpgradeDescription = L.Slow_AB_Desc,

	Brute_CounterpressureAmp_Upgrade1 = L.Amp_Upgrade1,
	Brute_CounterpressureAmp_Upgrade2 = L.Amp_Upgrade2,
	Brute_CounterpressureAmp_A_UpgradeDescription = L.Amp_A_Desc,
	Brute_CounterpressureAmp_B_UpgradeDescription = L.Amp_B_Desc,
	Brute_CounterpressureAmp_AB_UpgradeDescription = L.Amp_AB_Desc,

	Ranged_MimicDeception_Upgrade1 = L.Mimic_Upgrade1,
	Ranged_MimicDeception_Upgrade2 = L.Mimic_Upgrade2,
	Ranged_MimicDeception_A_UpgradeDescription = L.Mimic_A_Desc,
	Ranged_MimicDeception_B_UpgradeDescription = L.Mimic_B_Desc,
	Ranged_MimicDeception_AB_UpgradeDescription = L.Mimic_AB_Desc,
}

-- ------------------------------------------------------------
-- 加入掉落池
-- ------------------------------------------------------------
modApi:addWeaponDrop("Science_TemporalAccelerate")
modApi:addWeaponDrop("Science_TemporalSlow")
modApi:addWeaponDrop("Brute_CounterpressureAmp")
modApi:addWeaponDrop("Ranged_MimicDeception")

return {
	registerHooks = function()
		-- 当前 4 把武器都不需要持久钩子（效果全部走 AddScript / 原版敌方 AI）
	end,
}
