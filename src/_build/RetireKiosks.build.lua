-- Capsule Market-in 8 kapsul kioskunu (Workspace...CapsuleMarket.Kiosks) xəritədən tamamilə SİLİR
-- (əvvəl ServerStorage.RetiredCapsuleKiosks-a köçürülürdü; o da silinir). Yerində Rankings/Aura (+X) və Weapon/Trait (-X)
-- shop-ları durur (həmin build-lərdəki POS). Mərkəzdəki fəvvarədəki köhnə "OpenShop" kapsul prompt-u silinir.
-- Oyun zamanı da RemoveKiosks.server.lua eyni kioskları silir (build işləməsə belə). İdempotent.
local PROMPT_NAME = "OpenShop"
local FOUNTAIN_POS = Vector3.new(0, 0, 146)

local function findFountainBasin(): BasePart?
	for _, d in ipairs(workspace:GetDescendants()) do
		if d.Name == "BasinOuter" and d:IsA("BasePart") then
			local p = d.Position
			if math.abs(p.X - FOUNTAIN_POS.X) < 3 and math.abs(p.Z - FOUNTAIN_POS.Z) < 3 then
				return d
			end
		end
	end
	return nil
end

return function()
	local market = workspace:FindFirstChild("CapsuleMarket", true)
	local kiosks = market and market:FindFirstChild("Kiosks")
	if kiosks then
		local count = #kiosks:GetChildren()
		kiosks:Destroy()
		print(("[RetireKiosks] %d kapsul kiosku xəritədən silindi"):format(count))
	else
		print("[RetireKiosks] kiosk yoxdur (artıq silinib)")
	end
	local retired = game:GetService("ServerStorage"):FindFirstChild("RetiredCapsuleKiosks")
	if retired then
		retired:Destroy()
		print("[RetireKiosks] ServerStorage.RetiredCapsuleKiosks silindi")
	end

	-- mərkəzdəki fəvvarədən (KI FIGHTER FARM yazısı) kapsul almaq ləğv edildi: köhnə prompt silinir
	local basin = findFountainBasin()
	if not basin then
		warn("[RetireKiosks] mərkəzdəki fəvvarə (BasinOuter) tapılmadı, köhnə kapsul prompt-u yoxlanmadı")
		return
	end
	local removed = 0
	for _, d in ipairs(basin:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == PROMPT_NAME then
			d:Destroy()
			removed += 1
		end
	end
	print(("[RetireKiosks] fəvvarədən %d köhnə kapsul prompt-u silindi"):format(removed))
end
