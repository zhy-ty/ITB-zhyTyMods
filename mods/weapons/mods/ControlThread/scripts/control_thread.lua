-- ============================================================
-- 操虫线 (Control Thread)
-- 科学武器：操控 5×5 范围内一个未被阻挡的敌人一回合
--
-- 设计：
--   基础版    ：5×5 范围内、与机甲之间无阻挡的敌人，被操控后本回合只能「移动」或「攻击」二选一
--   升级 A(1核)：无视阻挡（连线上有单位/建筑/山体也能操控）
--   升级 B(2核)：被操控的敌人可以先移动再攻击（和正常机甲一样）
--
-- 实现思路：
--   1. GetTargetArea 只返回可被操控的敌人所在格
--   2. GetSkillEffect 里通过 AddScript 在效果执行时调用 ControlThread_Capture
--      （GetSkillEffect 在悬停预览时会被反复调用，不能直接在里面改棋盘状态）
--   3. Capture：ClearQueued 取消敌人已预告的攻击；把该单位移到敌方行动队列末尾
--      （RemovePawn + AddPawn 同一 Pawn 对象，排到单位列表最后）；再 SetTeam(TEAM_PLAYER)
--      + SetNeutral(false) + SetActive(true) 交给玩家控制
--   4. Release（操作完即解除，改回 TEAM_ENEMY）：
--        - 被操控单位攻击结束（modApiExt 的 skillEnd 钩子，skillId 不是 "Move"）→ 立刻改回 TEAM_ENEMY
--        - 基础版：被操控单位一移动（skillEnd 钩子 skillId == "Move" 或 missionUpdate 每帧检查位置）→ 立刻改回 TEAM_ENEMY
--        - 升级 B：移动结束不收回控制权（只把「已移动」标记打开防止再移动），等它攻击完再收回
--        - 玩家结束回合（nextTurnHook 进入敌方回合）→ 未行动完的也改回 TEAM_ENEMY
--      （如果 modApiExt 不可用，就只在回合切换时收回）
-- ============================================================

local path = mod_loader.mods[modApi.currentMod].resourcePath

-- 注册自定义武器图标（游戏从 img/ 下找资源，Icon 字段写 "weapons/..."）
modApi:appendAsset("img/weapons/control_thread.png", path .. "img/weapons/control_thread.png")

-- 按游戏语言选择文本（游戏本体原生支持简体中文，不需要任何汉化补丁）
local function IsChinese()
	local ok, langId = pcall(function() return modApi:getLanguageId() end)
	return ok and langId == "Chinese_Simplified"
end

local isChinese = IsChinese()

local L = isChinese and {
	WeaponName = "操虫线",
	WeaponDesc = "操控 5x5 范围内一个未被阻挡的敌人一回合，令其可以移动或攻击。",
	Upgrade1 = "无视阻挡",
	Upgrade2 = "移动并攻击",
	UpgradeA_Desc = "可以操控被单位或障碍物遮挡的敌人。",
	UpgradeB_Desc = "被操控的敌人可以同时移动和攻击。",
	UpgradeAB_Desc = "无视阻挡，且被操控的敌人可以同时移动和攻击。",
} or {
	WeaponName = "Control Thread",
	WeaponDesc = "Take control of an unblocked enemy within 5x5 for one turn. It can either move or attack.",
	Upgrade1 = "Ignore Blocking",
	Upgrade2 = "Move & Attack",
	UpgradeA_Desc = "Can control enemies blocked by units or obstacles.",
	UpgradeB_Desc = "The controlled enemy can both move and attack.",
	UpgradeAB_Desc = "Ignores blocking, and the controlled enemy can both move and attack.",
}

-- ------------------------------------------------------------
-- 文本（升级名称 + 升级描述）
-- 武器本身的 Name / Description 直接写在武器表里
-- ------------------------------------------------------------
modApi:addWeapon_Texts{
	Science_ControlThread_Upgrade1 = L.Upgrade1,
	Science_ControlThread_Upgrade2 = L.Upgrade2,
	Science_ControlThread_A_UpgradeDescription = L.UpgradeA_Desc,
	Science_ControlThread_B_UpgradeDescription = L.UpgradeB_Desc,
	Science_ControlThread_AB_UpgradeDescription = L.UpgradeAB_Desc,
}

-- ------------------------------------------------------------
-- 武器定义
-- ------------------------------------------------------------
Science_ControlThread = Skill:new{
	Name = L.WeaponName,
	Description = L.WeaponDesc,
	Icon = "weapons/control_thread.png",   -- 自定义图标
	Class = "Science",
	Rarity = 3,
	PowerCost = 0,
	Upgrades = 2,
	UpgradeCost = { 1, 2 },
	UpgradeList = { L.Upgrade1, L.Upgrade2 },
	IgnoreBlock = false,   -- 升级 A：无视阻挡
	FullControl = false,   -- 升级 B：可移动 + 攻击
	TipImage = {
		Unit = Point(2,3),
		Enemy = Point(2,1),
		Target = Point(2,1),
	},
}

-- 升级变体：数量必须与 Upgrades = 2 对应（_A / _B / _AB）
Science_ControlThread_A = Science_ControlThread:new{
	IgnoreBlock = true,
}

Science_ControlThread_B = Science_ControlThread:new{
	FullControl = true,
}

Science_ControlThread_AB = Science_ControlThread:new{
	IgnoreBlock = true,
	FullControl = true,
}

-- ------------------------------------------------------------
-- 目标判定
-- ------------------------------------------------------------

-- 该格是否有敌人
local function IsEnemyAt(loc)
	if not Board:IsPawnSpace(loc) then
		return false
	end
	local pawn = Board:GetPawn(loc)
	return pawn ~= nil and pawn:GetTeam() == TEAM_ENEMY
end

-- 取 p1 到 p2 连线上（不含两端）经过的所有格子
-- 做法：沿线段均匀采样并四舍五入到格子中心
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

-- 直线视线：连线上至少有一个中间格不被阻挡，才算没被挡住
-- PATH_PROJECTILE 与游戏内弹道判定一致：单位、建筑、山体会阻挡
local function HasLineOfSight(p1, p2)
	local cells = GetLineCells(p1, p2)
	if #cells == 0 then
		return true   -- 相邻格，无中间格
	end
	for _, c in ipairs(cells) do
		if not Board:IsBlocked(c, PATH_PROJECTILE) then
			return true
		end
	end
	return false
end

-- 返回可点击的目标格（5×5 范围内、无阻挡的敌人）
function Science_ControlThread:GetTargetArea(p)
	local ret = PointList()
	for dx = -2, 2 do
		for dy = -2, 2 do
			if dx ~= 0 or dy ~= 0 then
				local loc = Point(p.x + dx, p.y + dy)
				if Board:IsValid(loc)
					and IsEnemyAt(loc)
					and (self.IgnoreBlock or HasLineOfSight(p, loc)) then
					ret:push_back(loc)
				end
			end
		end
	end
	return ret
end

-- ------------------------------------------------------------
-- 技能效果
-- 注意：这里只构建效果，不做任何实际修改（悬停预览也会调用本函数）
-- ------------------------------------------------------------
function Science_ControlThread:GetSkillEffect(p1, p2)
	local ret = SkillEffect()

	local pawnId = -1
	if Board:IsPawnSpace(p2) then
		local pawn = Board:GetPawn(p2)
		if pawn then
			pawnId = pawn:GetId()
		end
	end

	-- 真正的操控逻辑在效果执行时运行（预览阶段不会执行 AddScript）
	local script = string.format(
		"ControlThread_Capture(%d, %s)",
		pawnId,
		self.FullControl and "true" or "false"
	)
	ret:AddScript(script)

	return ret
end

-- ------------------------------------------------------------
-- 操控状态管理
-- ------------------------------------------------------------
ControlThread = ControlThread or {}
ControlThread.controlled = ControlThread.controlled or {}

-- 把单位移到单位列表末尾（即敌方行动队列末尾）
-- 做法：从棋盘移除同一个 Pawn 对象再放回原位，ID 和状态都不变，只是排到列表最后
local function MoveToEndOfOrder(pawn)
	local loc = pawn:GetSpace()
	if not Board:IsValid(loc) then
		return
	end
	local id = pawn:GetId()

	local function listOrder()
		local list = Board:GetPawns(TEAM_ANY)
		local t = {}
		for i = 1, list:size() do
			t[#t + 1] = tostring(list:index(i))
		end
		return table.concat(t, ",")
	end

	local before = listOrder()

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

	LOG("ControlThread: move pawn " .. tostring(id) .. " to end, order before=[" .. before .. "] after=[" .. listOrder() .. "]")
end

-- 把 Point 转成可打印的字符串（Point 没有 tostring 元方法，直接 tostring 会报错）
local function LocStr(loc)
	if not loc then
		return "nil"
	end
	return "(" .. tostring(loc.x) .. "," .. tostring(loc.y) .. ")"
end

-- 设置 / 读取「本回合是否已移动」（游戏 / memedit 提供的引擎标记）
-- 没有该接口时返回 false，调用方退回其它手段
local function TrySetMovementSpent(pawn, spent)
	local ok = pcall(function() pawn:SetMovementSpent(spent) end)
	return ok
end

local function TryGetMovementSpent(pawn)
	local ok, v = pcall(function() return pawn:IsMovementSpent() end)
	if ok then
		return v == true
	end
	return nil
end

-- 取得控制权（由 SkillEffect 的 AddScript 在效果执行时调用）
function ControlThread_Capture(pawnId, fullControl)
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

	-- 取消敌人已预告的攻击：让它这一回合不会再攻击
	pawn:ClearQueued()

	local wasActive = pawn:IsActive()
	local moveSpeed = pawn:GetMoveSpeed()
	local space = pawn:GetSpace()

	ControlThread.controlled[pawnId] = {
		origNeutral = pawn:IsNeutral() == true,
		fullControl = fullControl,
		space = space,
		sx = space.x,
		sy = space.y,
		moveSpeed = moveSpeed,
		movementSpent = TryGetMovementSpent(pawn),
		moved = false,
	}

	-- 只要控制了敌人，就把它移到敌方行动队列末尾（不管之后是否操作它）
	MoveToEndOfOrder(pawn)

	-- 交给玩家控制
	pawn:SetTeam(TEAM_PLAYER)
	pawn:SetNeutral(false)
	-- 关键：敌人此时处于「本回合已行动」的状态，必须重置为可行动
	pawn:SetActive(true)

	LOG(string.format(
		"ControlThread: captured pawn %d (%s) full=%s wasActive=%s active=%s move=%d",
		pawnId, tostring(pawn:GetType()), tostring(fullControl), tostring(wasActive), tostring(pawn:IsActive()), moveSpeed
	))
end

-- 收回控制权，把单位还回敌方
function ControlThread.Release(pawnId)
	local info = ControlThread.controlled[pawnId]
	if not info then
		return
	end
	ControlThread.controlled[pawnId] = nil

	if not Board or not Board:IsPawnAlive(pawnId) then
		return
	end

	local pawn = Board:GetPawn(pawnId)
	if not pawn then
		return
	end

	if pawn:GetTeam() == TEAM_PLAYER then
		if info.moved then
			-- 恢复移动状态：优先恢复引擎的「已移动」标记，其次恢复被临时清零的移动力
			if not TrySetMovementSpent(pawn, info.movementSpent) then
				pawn:SetMoveSpeed(info.moveSpeed)
			end
		end
		pawn:SetTeam(TEAM_ENEMY)
		pawn:SetNeutral(info.origNeutral)
		LOG("ControlThread: released pawn " .. tostring(pawnId))
	end
end

function ControlThread.ReleaseAll()
	for id in pairs(ControlThread.controlled) do
		ControlThread.Release(id)
	end
end

-- 每帧检查（modApi:addMissionUpdateHook）
function ControlThread.Update(mission)
	for id, info in pairs(ControlThread.controlled) do
		if not Board:IsPawnAlive(id) then
			-- 被操控的敌人死了
			ControlThread.controlled[id] = nil
		else
			local pawn = Board:GetPawn(id)
			if not pawn or pawn:GetTeam() ~= TEAM_PLAYER then
				-- 已经被其它效果改回 / 重置回合等
				ControlThread.controlled[id] = nil
			else
				local space = pawn:GetSpace()
				local movedNow = space ~= nil and (space.x ~= info.sx or space.y ~= info.sy)
				if movedNow then
					-- 被操控单位移动过了
					if not info.fullControl then
						-- 基础版：一旦移动，立刻收回控制权，不能再攻击（移动或攻击二选一）
						ControlThread.Release(id)
					elseif not info.moved then
						-- 升级 B：移动后保留控制权；打开引擎的「已移动」标记防止再次移动，行动状态保持可用以便继续攻击
						info.moved = true
						info.sx, info.sy = space.x, space.y
						local spentOk = TrySetMovementSpent(pawn, true)
						if not spentOk then
							-- 没有 SetMovementSpent 时退回：把移动力临时清零
							pawn:SetMoveSpeed(0)
						end
						if not pawn:IsActive() then
							pawn:SetActive(true)
						end
						LOG(string.format(
							"ControlThread: fullControl pawn %d moved -> space=%s active=%s move=%d spent=%s",
							id, LocStr(space), tostring(pawn:IsActive()), pawn:GetMoveSpeed(), tostring(TryGetMovementSpent(pawn))
						))
					end
				end
			end
		end
	end
end

-- ------------------------------------------------------------
-- 钩子注册（每次 mod:load 时调用）
-- ------------------------------------------------------------
local function RegisterHooks()
	modApi:addMissionUpdateHook(function(mission)
		ControlThread.Update(mission)
	end)

	-- 回合切换：玩家结束回合（进入敌方回合）或新回合开始时，收回所有还没收回的控制权
	modApi:addNextTurnHook(function(mission)
		local turn = Game:GetTeamTurn()
		if turn == TEAM_ENEMY or turn == TEAM_PLAYER then
			ControlThread.ReleaseAll()
		end
	end)

	-- 若加载器自带的 modApiExt 扩展可用：被操控单位的技能结束时判断是否收回控制权
	-- 注意：移动本身也是一个技能（skillId == "Move"），不能一看到技能结束就收回
	if modapiext and modapiext.addSkillEndHook then
		modapiext:addSkillEndHook(function(mission, pawn, skillId, p1, p2)
			if not pawn then
				return
			end
			local id = pawn:GetId()
			local info = ControlThread.controlled[id]
			if not info then
				return
			end
			LOG(string.format(
				"ControlThread: skillEnd pawn %d skill=%s full=%s moved=%s",
				id, tostring(skillId), tostring(info.fullControl), tostring(info.moved)
			))
			if skillId == "Move" then
				-- 移动结束：基础版立刻收回控制权；升级 B 保留控制权，等它攻击完再收回
				if not info.fullControl then
					modApi:runLater(function()
						ControlThread.Release(id)
					end)
				end
			else
				-- 攻击（或其它技能）结束：操作完就解除控制
				-- 延后到下一帧执行，避免在技能效果结算中途改队伍
				modApi:runLater(function()
					ControlThread.Release(id)
				end)
			end
		end)
	end

	modApi:addMissionStartHook(function(mission)
		ControlThread.controlled = {}
	end)

	-- 读档 / 重置回合后清空记录（棋盘状态由存档还原）
	modApi:addPostLoadGameHook(function()
		ControlThread.controlled = {}
	end)
end

-- ------------------------------------------------------------
-- 其他注册：加入掉落池
-- ------------------------------------------------------------
modApi:addWeaponDrop("Science_ControlThread")

return {
	registerHooks = RegisterHooks,
}
