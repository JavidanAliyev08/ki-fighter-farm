-- ModuleScript: ReplicatedStorage/Shared/VisualSettings
-- Oyunçunun görüntü ayarları (yalnız client). SettingsUI.client.lua dəyişir və serverdə saxlayır (Actions.SaveSettings),
-- FighterIdle / AuraFX / SettingsUI bunu oxuyur. Bütün LocalScript-lər eyni modul nüsxəsini paylaşır.
local Players = game:GetService("Players")

local VisualSettings = {}

-- key, ad, təsvir, default
VisualSettings.List = {
	{ key = "MyFX", name = "My Fighter Effects", desc = "Auras, particles and attack effects on your own fighters", default = true },
	{ key = "FarmBattles", name = "Farm Battles", desc = "Fighters on pads fight a foe while they earn Ki", default = true },
	{ key = "ShortReveals", name = "Short Capsule Reveals", desc = "Every hatch shows only a small card", default = false },
	{ key = "OtherFighters", name = "Other Players' Fighters", desc = "Show fighters on other players' farms", default = true },
	{ key = "OtherFX", name = "Other Players' Effects", desc = "Effects on other players' fighters", default = true },
	{ key = "PlayerAuras", name = "Other Players' Auras", desc = "Aura effects on other players' characters", default = true },
	{ key = "MentorTips", name = "Mentor Tips", desc = "Roshi, Goku, Vegeta & friends share game tips now and then", default = true },
	{ key = "WorldFX", name = "World Animations", desc = "Swaying trees, falling petals, flickering lanterns, birds and NPC idles", default = true },
	{ key = "CharacterFX", name = "Character Motion & Camera", desc = "Run lean, jump and landing poses, dust and camera FOV kick", default = true },
	{ key = "Music", name = "Music", desc = "Background, boss and character theme songs", default = true },
	{ key = "SFX", name = "Sound Effects", desc = "Hits, capsules, cutscenes and interface sounds", default = true },
	{ key = "CameraShake", name = "Screen Shake", desc = "Camera shake on hits, landings and big reveals", default = true },
}
VisualSettings.ByKey = {}
for _, s in ipairs(VisualSettings.List) do VisualSettings.ByKey[s.key] = s end

local values = {}
for _, s in ipairs(VisualSettings.List) do values[s.key] = s.default end

local changed = Instance.new("BindableEvent")
VisualSettings.Changed = changed.Event -- (key, value)

function VisualSettings.Get(key: string): boolean
	local v = values[key]
	if v == nil then return true end
	return v
end

function VisualSettings.Set(key: string, value: boolean)
	if not VisualSettings.ByKey[key] or values[key] == value then return end
	values[key] = value
	changed:Fire(key, value)
end

-- Server-dən gələn cədvəl (data.Settings)
function VisualSettings.Load(t)
	if type(t) ~= "table" then return end
	for _, s in ipairs(VisualSettings.List) do
		if type(t[s.key]) == "boolean" then VisualSettings.Set(s.key, t[s.key]) end
	end
end

function VisualSettings.All(): { [string]: boolean }
	return table.clone(values)
end

-- Obyekt hansı oyunçunun farmındadır? (workspace.Plots.PlotN-in OwnerUserId / OwnerId atributu). Farmda deyilsə nil.
local plotCache = setmetatable({}, { __mode = "k" }) -- [inst] = plot | false (hər kadrda ancestor gəzməmək üçün)
function VisualSettings.OwnerOf(inst: Instance): number?
	local cur = plotCache[inst]
	if cur == nil then
		local plots = workspace:FindFirstChild("Plots")
		cur = inst
		while cur and plots and cur.Parent ~= plots do
			cur = cur.Parent
		end
		cur = (plots and cur) or false
		if inst.Parent then plotCache[inst] = cur end
	end
	if not cur then return nil end
	local id = cur:GetAttribute("OwnerUserId") or cur:GetAttribute("OwnerId")
	return (type(id) == "number" and id > 0) and id or nil
end

-- Farmda olmayan modellər (UI önizləmə, Tower, boss əsgərləri) "mənim" sayılır və həmişə göstərilir
function VisualSettings.IsMine(inst: Instance): boolean
	local owner = VisualSettings.OwnerOf(inst)
	return owner == nil or owner == Players.LocalPlayer.UserId
end

function VisualSettings.FighterVisible(inst: Instance): boolean
	return VisualSettings.IsMine(inst) or VisualSettings.Get("OtherFighters")
end

function VisualSettings.FxAllowed(inst: Instance): boolean
	if VisualSettings.IsMine(inst) then return VisualSettings.Get("MyFX") end
	return VisualSettings.Get("OtherFighters") and VisualSettings.Get("OtherFX")
end

return VisualSettings
