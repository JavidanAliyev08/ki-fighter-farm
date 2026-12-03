-- Capsule Market-in 8 kapsul kioskunu (Workspace...CapsuleMarket.Kiosks) ServerStorage.RetiredCapsuleKiosks-a köçürür
-- (silmir: geri qaytarmaq üçün Workspace-ə geri sürükləmək kifayətdir). Yerində Rankings/Aura (+X) və Weapon/Trait (-X)
-- shop-ları durur (həmin build-lərdəki POS). Mərkəzdəki fəvvarədəki köhnə "OpenShop" kapsul prompt-u silinir.
-- İdempotent.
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
		local storage = game:GetService("ServerStorage")
		local old = storage:FindFirstChild("RetiredCapsuleKiosks")
		if old then
			old:Destroy()
		end
		kiosks.Name = "RetiredCapsuleKiosks"
		kiosks.Parent = storage
		print("[RetireKiosks] kiosklar ServerStorage.RetiredCapsuleKiosks-a köçürüldü")
	else
		print("[RetireKiosks] kiosk yoxdur (artıq köçürülüb)")
	end

	local basin = findFountainBasin()
	if not basin then
		warn("[RetireKiosks] mərkəzdəki fəvvarə (BasinOuter) tapılmadı, kapsul prompt-u əlavə olunmadı")
		return
	end
	-- mərkəzdəki fəvvarədən (KI FIGHTER FARM yazısı) kapsul almaq ləğv edildi: köhnə prompt silinir
	for _, d in ipairs(basin:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == PROMPT_NAME then
			d:Destroy()
		end
	end
	print("[RetireKiosks] fəvvarədəki kapsul prompt-u silindi")
end
