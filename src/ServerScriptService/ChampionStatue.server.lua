-- Script: ServerScriptService/ChampionStatue.server.lua
-- Bütün oyunçuların bazalarındakı (CollectionService "KFF_UpgradePanel") yerləşdirilmiş fighter-ləri skan edir,
-- Power Level və Ki/s-i ən yüksək olan XARAKTERİ seçir və workspace.ChampionStatue atributlarını + ön lövhəni yeniləyir.
-- GameServer-ə heç toxunmur (sıfır konflikt).
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local TowerConfig = require(Shared:WaitForChild("TowerConfig"))

local REFRESH_EVERY = 3

local function getStatue(): Model?
	local m = workspace:FindFirstChild("ChampionStatue")
	if m and m:IsA("Model") then return m end
	return nil
end

local function ownerStats(ownerId: number): (string, number, number)
	local p = ownerId > 0 and Players:GetPlayerByUserId(ownerId) or nil
	if not p then return "", 0, 0 end
	local tp = math.max(0, tonumber(p:GetAttribute("PowerLevel")) or 0)
	local ls = p:FindFirstChild("leaderstats")
	local kpsVal = ls and ls:FindFirstChild("Ki/s")
	local kps = (kpsVal and kpsVal:IsA("ValueBase")) and (tonumber(kpsVal.Value) or 0) / Config.KiMult(p) or 0
	return p.DisplayName, tp, math.max(0, kps)
end

local function pickStrongestFighter()
	local best = nil
	for _, panel in ipairs(CollectionService:GetTagged("KFF_UpgradePanel")) do
		if not panel:IsDescendantOf(workspace) then continue end
		local fid = tostring(panel:GetAttribute("FighterId") or "")
		if fid == "" then continue end
		local def = Config.FighterById[fid]
		if not def then continue end

		local level = math.max(1, tonumber(panel:GetAttribute("Level")) or 1)
		local variant = tostring(panel:GetAttribute("Variant") or "Normal")
		local ownerId = tonumber(panel:GetAttribute("OwnerUserId")) or 0
		local holder = panel.Parent
		local kiRate = holder and (tonumber(holder:GetAttribute("KiRate")) or 0) or 0
		if kiRate <= 0 then
			local okInc, inc = pcall(Config.GetIncome, fid, level, variant)
			kiRate = (okInc and type(inc) == "number") and math.floor(inc) or 0
		end
		local item = {
			id = fid, level = level, variant = variant,
			rank = panel:GetAttribute("Rank"), zk = panel:GetAttribute("Zk"), weapon = panel:GetAttribute("Weapon"),
			trait = panel:GetAttribute("Trait"), mut = panel:GetAttribute("Mut"),
			kiId = panel:GetAttribute("KiId"), kiMult = panel:GetAttribute("KiMult"), evoP = panel:GetAttribute("EvoP"),
		}
		local power = TowerConfig.ItemPower(item)

		local better = false
		if not best then
			better = true
		elseif power ~= best.power then
			better = power > best.power
		elseif kiRate ~= best.kiRate then
			better = kiRate > best.kiRate
		elseif level ~= best.level then
			better = level > best.level
		end

		if better then
			best = {
				id = fid,
				name = def.name or fid,
				level = level,
				variant = variant,
				power = power,
				kiRate = kiRate,
				ownerId = ownerId,
				item = item,
			}
		end
	end
	return best
end

-- heykəl atributu -> item sahəsi (client heykəli pad-dakı kimi qurur: rank aurası, trait, silah, mutasiya)
local EXTRA = {
	FighterRank = "rank", FighterZk = "zk", FighterWeapon = "weapon", FighterTrait = "trait", FighterMut = "mut",
	FighterKiId = "kiId", FighterKiMult = "kiMult", FighterEvoP = "evoP",
}

local function setAttrIfChanged(inst: Instance, key: string, value: any)
	if inst:GetAttribute(key) ~= value then
		inst:SetAttribute(key, value)
	end
end

local function updatePlaque(statue: Model, best, ownerName: string, teamPower: number, totalKiPS: number)
	local plaque = statue:FindFirstChild("Plaque")
	local gui = plaque and plaque:FindFirstChild("PlaqueGui")
	local bg = gui and gui:FindFirstChild("Bg")
	if not bg then return end

	local nameLbl = bg:FindFirstChild("ChampionName")
	local ownerLbl = bg:FindFirstChild("OwnerName")
	local powerLbl = bg:FindFirstChild("PowerStat")
	local kiLbl = bg:FindFirstChild("KiStat")

	if not best then
		if nameLbl and nameLbl:IsA("TextLabel") then nameLbl.Text = "Place a Fighter in Your Base!" end
		if ownerLbl and ownerLbl:IsA("TextLabel") then ownerLbl.Text = "" end
		if powerLbl and powerLbl:IsA("TextLabel") then powerLbl.Text = "⚡ Power: ---" end
		if kiLbl and kiLbl:IsA("TextLabel") then kiLbl.Text = "💰 Ki/s: ---" end
		return
	end

	local varTag = (best.variant ~= "" and best.variant ~= "Normal") and ("[" .. best.variant .. "] ") or ""
	if best.item.rank then varTag = "[" .. best.item.rank .. "] " .. varTag end
	if nameLbl and nameLbl:IsA("TextLabel") then
		nameLbl.Text = varTag .. best.name .. "  (Lv." .. best.level .. ")"
	end
	if ownerLbl and ownerLbl:IsA("TextLabel") then
		ownerLbl.Text = ownerName ~= "" and ("Owner: " .. ownerName) or ""
	end
	if powerLbl and powerLbl:IsA("TextLabel") then
		local tpStr = teamPower > 0 and ("  •  Team: " .. Config.FormatNumber(math.floor(teamPower))) or ""
		powerLbl.Text = "⚡ Power: " .. Config.FormatNumber(math.floor(best.power)) .. tpStr
	end
	if kiLbl and kiLbl:IsA("TextLabel") then
		local owner = Players:GetPlayerByUserId(best.ownerId) -- rəqəmlər sahibin Ki səviyyəsi ilə
		local totStr = totalKiPS > 0 and ("  •  Base: " .. Config.FormatKi(math.floor(totalKiPS), owner) .. " Ki/s") or ""
		kiLbl.Text = "💰 " .. Config.FormatKi(math.floor(best.kiRate), owner) .. " Ki/s" .. totStr
	end
end

local dirty = false
local function refresh()
	local statue = getStatue()
	if not statue then return end

	local best = pickStrongestFighter()
	if best then
		local oName, tp, totKi = ownerStats(best.ownerId)
		setAttrIfChanged(statue, "FighterId", best.id)
		setAttrIfChanged(statue, "FighterName", best.name)
		setAttrIfChanged(statue, "FighterLevel", best.level)
		setAttrIfChanged(statue, "FighterVariant", best.variant)
		for key, field in EXTRA do setAttrIfChanged(statue, key, best.item[field]) end
		setAttrIfChanged(statue, "FighterPower", best.power)
		setAttrIfChanged(statue, "FighterKiPS", best.kiRate)
		setAttrIfChanged(statue, "OwnerUserId", best.ownerId)
		setAttrIfChanged(statue, "KiTierMult", Config.KiMult(Players:GetPlayerByUserId(best.ownerId))) -- sahibin Ki səviyyəsi (klient Config.FormatKi(n, statue))
		setAttrIfChanged(statue, "OwnerName", oName)
		setAttrIfChanged(statue, "TeamPower", tp)
		setAttrIfChanged(statue, "TotalKiPS", totKi)
		updatePlaque(statue, best, oName, tp, totKi)
	else
		setAttrIfChanged(statue, "FighterId", "")
		setAttrIfChanged(statue, "FighterName", "")
		setAttrIfChanged(statue, "FighterLevel", 1)
		setAttrIfChanged(statue, "FighterVariant", "Normal")
		for key in EXTRA do setAttrIfChanged(statue, key, nil) end
		setAttrIfChanged(statue, "FighterPower", 0)
		setAttrIfChanged(statue, "FighterKiPS", 0)
		setAttrIfChanged(statue, "OwnerUserId", 0)
		setAttrIfChanged(statue, "OwnerName", "")
		setAttrIfChanged(statue, "TeamPower", 0)
		setAttrIfChanged(statue, "TotalKiPS", 0)
		updatePlaque(statue, nil, "", 0, 0)
	end
end

local function markDirty()
	if dirty then return end
	dirty = true
	task.delay(0.5, function()
		dirty = false
		pcall(refresh)
	end)
end

CollectionService:GetInstanceAddedSignal("KFF_UpgradePanel"):Connect(markDirty)
CollectionService:GetInstanceRemovedSignal("KFF_UpgradePanel"):Connect(markDirty)
Players.PlayerRemoving:Connect(markDirty)

task.spawn(function()
	while true do
		pcall(refresh)
		task.wait(REFRESH_EVERY)
	end
end)
