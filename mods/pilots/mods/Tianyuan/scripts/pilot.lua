-- ============================================================
-- 驾驶员：天元（Pilot_Tianyuan）
-- 技能「不死之身」：机甲被摧毁后立刻满血复活，没有次数限制。
--
-- 实现思路：
--   1. 注册（只执行一次，init 中 require 本文件时完成）：
--        CreatePilot + 3 张头像（常态 / 战斗版 / 眨眼序列）+ 技能 tooltip + 性格对话。
--   2. 钩子（每次 mod:load 时调用 registerHooks）：
--        modApi 的钩子在每次 load 前会被清空，所以钩子必须在 load 里重新注册。
--   3. 技能逻辑（每帧 addMissionUpdateHook，棋盘空闲时检查）：
--        遍历我方机甲（id 0/1/2），带「天元」技能的机甲血量 <= 0（被摧毁）时，
--        立刻 SetHealth(最大生命值) 满血复活；不做次数统计，可无限次触发。
--      驾驶员阵亡与否在任务结束时按机甲是否存活结算，
--      只要机甲在任务结束前被救回来，驾驶员就不会阵亡。
--   4. 若机甲阵亡在必死地形（水 / 岩浆 / 深渊）且不会飞，
--      复活时顺移到最近的空安全格，避免原地反复阵亡。
-- ============================================================

local path = mod_loader.mods[modApi.currentMod].resourcePath

local tooltips = require(path .. "scripts/libs/tooltip")
local personalities = require(path .. "scripts/libs/personality")
local dialog = require(path .. "scripts/dialog")

local SKILL_ID = "tianyuan_revive"

local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local L = isChinese and {
	PilotName = "天元",
	SkillName = "不死之身",
	SkillDesc = "机甲被摧毁后立刻满血复活，没有次数限制。",
} or {
	PilotName = "Tianyuan",
	SkillName = "Undying",
	SkillDesc = "When this Mech is destroyed, it revives at full HP.\nUnlimited times.",
}

-- ------------------------------------------------------------
-- 驾驶员注册（只执行一次）
-- ------------------------------------------------------------
local pilot = {
	Id = "Pilot_Tianyuan",                 -- 全局唯一；决定头像文件名，入存档后不要再改
	Personality = "tianyuan_personality",  -- 对应下方 Personality 表的键
	Name = L.PilotName,
	Rarity = 1,                            -- 非 0：CreatePilot 会自动加入时间舱掉落池
	Voice = "/voice/isaac",                -- 原版语音路径
	Skill = SKILL_ID,                      -- 自定义技能 id，下面注册 tooltip
}

CreatePilot(pilot)
LOG("Tianyuan: pilot registered Pilot_Tianyuan (skill=" .. SKILL_ID .. ")")

-- 头像：三张图路径 / 命名必须与 pilot.Id 完全对应
modApi:appendAsset("img/portraits/pilots/Pilot_Tianyuan.png", path .. "img/portraits/Pilot_Tianyuan.png")
modApi:appendAsset("img/portraits/pilots/Pilot_Tianyuan_2.png", path .. "img/portraits/Pilot_Tianyuan_2.png")
modApi:appendAsset("img/portraits/pilots/Pilot_Tianyuan_blink.png", path .. "img/portraits/Pilot_Tianyuan_blink.png")

-- 技能 tooltip（id 必须与 pilot.Skill 一致）
tooltips.Add(SKILL_ID, PilotSkill(L.SkillName, L.SkillDesc))

-- 性格与对话
local personality = personalities:new{ Label = "Tianyuan" }
personality:AddDialog(dialog)
Personality["tianyuan_personality"] = personality

-- ------------------------------------------------------------
-- 技能「不死之身」：满血复活（无限次）
-- ------------------------------------------------------------

-- 本局任务中确认由「天元」驾驶的我方机甲 id
local blessed = {}
-- 驾驶员存档表备份（万一机甲阵亡瞬间驾驶员数据被清掉，复活后用备份还原）
local pilotBackup = {}

local function Log(fmt, ...)
	LOG("Tianyuan: " .. string.format(fmt, ...))
end

local function LocStr(loc)
	if not loc then
		return "nil"
	end
	return "(" .. tostring(loc.x) .. "," .. tostring(loc.y) .. ")"
end

-- 取机甲最大生命值：优先存档表 max_health（含驾驶员/升级加成），逐级回退
local function GetMaxHealth(pawn)
	local ok, hp = pcall(function()
		local ptable = pawn:GetPawnTable()
		return ptable and ptable.max_health
	end)
	if ok and type(hp) == "number" and hp > 0 then
		return hp
	end

	if type(pawn.GetMaxHealth) == "function" then
		local ok2, hp2 = pcall(pawn.GetMaxHealth, pawn)
		if ok2 and type(hp2) == "number" and hp2 > 0 then
			return hp2
		end
	end

	local pawnType = _G[pawn:GetType()]
	if pawnType and type(pawnType.Health) == "number" then
		return pawnType.Health
	end

	return 999
end

-- 必死地形：非飞行单位站在水 / 岩浆 / 深渊上会再次阵亡
local function IsDeadlyTerrain(loc, pawn)
	if not loc then
		return false
	end
	if pawn:IsFlying() then
		return false
	end
	local terrain = Board:GetTerrain(loc)
	return terrain == TERRAIN_WATER or terrain == TERRAIN_LAVA or terrain == TERRAIN_HOLE
end

local function IsSafeTile(loc)
	if not Board:IsValid(loc) then
		return false
	end
	if Board:IsPawnSpace(loc) then
		return false
	end
	if Board:IsPod(loc) then
		return false
	end
	local terrain = Board:GetTerrain(loc)
	if terrain == TERRAIN_WATER or terrain == TERRAIN_LAVA or terrain == TERRAIN_HOLE then
		return false
	end
	if terrain == TERRAIN_MOUNTAIN or terrain == TERRAIN_BUILDING then
		return false
	end
	return true
end

-- 从 origin 向外 BFS 找最近的空安全格
local function FindNearestSafeTile(origin)
	local size = Board:GetSize()
	local seen = {}
	seen[origin.x .. "," .. origin.y] = true
	local queue = { { x = origin.x, y = origin.y } }
	local head = 1
	while head <= #queue do
		local cur = queue[head]
		head = head + 1
		if not (cur.x == origin.x and cur.y == origin.y) then
			local loc = Point(cur.x, cur.y)
			if IsSafeTile(loc) then
				return loc
			end
		end
		for dx = -1, 1 do
			for dy = -1, 1 do
				if dx ~= 0 or dy ~= 0 then
					local nx, ny = cur.x + dx, cur.y + dy
					local key = nx .. "," .. ny
					if not seen[key] and nx >= 0 and ny >= 0 and nx < size.x and ny < size.y then
						seen[key] = true
						queue[#queue + 1] = { x = nx, y = ny }
					end
				end
			end
		end
	end
	return nil
end

local function RevivePawn(pawn, id)
	local maxHp = GetMaxHealth(pawn)
	local ok = pcall(function() pawn:SetHealth(maxHp) end)
	if not ok then
		Log("revive failed pawn %d", id)
		return
	end

	-- 若阵亡在必死地形上，移到最近的安全格
	local loc = pawn:GetSpace()
	if IsDeadlyTerrain(loc, pawn) then
		local safe = FindNearestSafeTile(loc)
		if safe then
			pcall(function() pawn:SetSpace(safe) end)
			Log("pawn %d revived on deadly terrain %s -> moved to %s", id, LocStr(loc), LocStr(safe))
		else
			Log("pawn %d revived on deadly terrain %s (no safe tile found)", id, LocStr(loc))
		end
	end

	if Game and Game.TriggerSound then
		pcall(function() Game:TriggerSound("/ui/map/repair_mech") end)
	end

	Log("pawn %d revived at %d HP", id, maxHp)
end

-- 每帧检查（addMissionUpdateHook）
local function GetPawnTableSafe(pawn)
	local ok, ptable = pcall(function() return pawn:GetPawnTable() end)
	if ok and type(ptable) == "table" then
		return ptable
	end
	return nil
end

local function OnMissionUpdate(mission)
	if not Board or Board:IsTipImage() then
		return
	end
	-- 等棋盘动作结算完再救，避免打断正在执行的技能效果
	if Board:IsBusy() then
		return
	end

	for id = 0, 2 do
		local pawn = Board:GetPawn(id)
		if pawn then
			local hasSkill = false
			if type(pawn.IsPilotSkill) == "function" then
				hasSkill = pawn:IsPilotSkill(SKILL_ID)
			elseif type(pawn.IsAbility) == "function" then
				hasSkill = pawn:IsAbility(SKILL_ID)
			end
			if hasSkill then
				blessed[id] = true
				local ptable = GetPawnTableSafe(pawn)
				if ptable and ptable.pilot and not pilotBackup[id] then
					pilotBackup[id] = copy_table(ptable.pilot)
				end
			end

			if blessed[id] and (pawn:IsDead() or pawn:GetHealth() <= 0) then
				RevivePawn(pawn, id)
				-- 若复活后驾驶员表已被清空，用备份还原
				local ptable = GetPawnTableSafe(pawn)
				if ptable and ptable.pilot == nil and pilotBackup[id] then
					ptable.pilot = copy_table(pilotBackup[id])
					Log("pawn %d pilot table restored", id)
				end
			end
		end
	end
end

-- ------------------------------------------------------------
-- 钩子注册（每次 mod:load 时调用）
-- ------------------------------------------------------------
local function ClearState()
	blessed = {}
	pilotBackup = {}
end

local function RegisterHooks()
	modApi:addMissionStartHook(function(mission)
		ClearState()
	end)

	modApi:addMissionEndHook(function(mission)
		ClearState()
	end)

	-- 读档 / 重置回合后清空记录，下一帧会根据机甲当前驾驶员重新标记
	modApi:addPostLoadGameHook(function()
		ClearState()
	end)

	modApi:addMissionUpdateHook(function(mission)
		OnMissionUpdate(mission)
	end)
end

return {
	registerHooks = RegisterHooks,
}
