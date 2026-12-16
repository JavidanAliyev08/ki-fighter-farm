-- ModuleScript: Shared/Cutscene/CutsceneLighting
-- Majin Vegeta "fədakarlıq" cutscene-i üçün kinematik işıq: qürub atmosferi, post-effektlər, üz işığı, preset keçidləri.
-- Yalnız client-də işlədilir. Lighting.Technology = Future skriptlə qoyula bilmir (RobloxScriptSecurity) ->
-- Studio-da əllə: Lighting > Technology = Future. Modul cutscene vaxtı LightingStyle = Realistic yandırır (pcall).
-- Atmosphere varkən Roblox Fog-u (FogStart/FogEnd) nəzərə almır: dərinliyi Atmosphere.Density/Haze verir.
--
--   local L = CutsceneLighting.new()          -- oyun işığını yadda saxlayır, effektləri yaradır
--   L:AttachFaceLights(headPart)              -- üzə SpotLight (key) + PointLight (fill/rim)
--   L:ApplyPreset("Tension", 1.2)             -- yumşaq keçid (TweenService)
--   L:Restore(0.8)                            -- DOF sönür, işıq oyun presetinə qayıdır, hamısı silinir
--   L.cc / L.bloom / L.dof / L.rays / L.atm   -- birbaşa tənzim üçün (məs. hər kadr dof.FocusDistance)
--
-- Yaranan obyektlər (Lighting altında): KFF_CineCC (ColorCorrectionEffect), KFF_CineBloom (BloomEffect),
--   KFF_CineRays (SunRaysEffect), KFF_CineDOF (DepthOfFieldEffect), KFF_CineAtmosphere (Atmosphere, yalnız oyunda yoxdursa).
-- Üzdə (headPart altında): Attachment "KFF_CineKeyAtt" + SpotLight "KFF_CineKey", Attachment "KFF_CineFillAtt" + PointLight "KFF_CineFill",
--   Attachment "KFF_CineRimAtt" + SpotLight "KFF_CineRim" (arxa kontur). Buu-da: "KFF_CineBuuAtt" + PointLight "KFF_CineBuu".
-- Presetlər: Dusk, Tension, Closeup, Farewell, Silence, PowerUp, Pride, Blast, Aftermath.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local RGB = Color3.fromRGB
local V = Vector3.new

local CutsceneLighting = {}
CutsceneLighting.__index = CutsceneLighting

-- Lighting xassələri (oyun presetinə qaytarılanlar)
local LIGHT_KEYS = {
	"ClockTime", "Brightness", "ExposureCompensation", "OutdoorAmbient", "Ambient",
	"ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
	"FogColor", "FogStart", "FogEnd", "GeographicLatitude",
}
local ATM_KEYS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }

---------------------------------------------------------------- presetlər
-- Hər preset yalnız dəyişən sahələri yazır; çatmayanlar "Dusk"-dan götürülür.
--   light = Lighting, atm = Atmosphere, cc/bloom/rays/dof = effektlər, key/fill = üz işıqları
local PRESETS = {}

-- əsas: qaranlıq qırmızı-bənövşəyi qürub
PRESETS.Dusk = {
	light = {
		ClockTime = 17.5, Brightness = 2.5, ExposureCompensation = 0.2,
		OutdoorAmbient = RGB(70, 46, 66), Ambient = RGB(40, 26, 40),
		ColorShift_Top = RGB(255, 150, 120), ColorShift_Bottom = RGB(90, 40, 90),
		EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 0.8,
		FogColor = RGB(120, 60, 80), FogStart = 30, FogEnd = 420, GeographicLatitude = 30,
	},
	atm = { Density = 0.4, Offset = 0.15, Color = RGB(214, 120, 120), Decay = RGB(92, 44, 88), Glare = 0.6, Haze = 2.6 },
	cc = { Brightness = 0, Contrast = 0.2, Saturation = 0.05, TintColor = RGB(255, 222, 214) },
	-- bloom zəif + yüksək threshold: ağ zireh / qızılı saç yanıb ağarmasın
	bloom = { Intensity = 0.55, Size = 24, Threshold = 1.6 },
	rays = { Intensity = 0.1, Spread = 0.7 },
	dof = { FarIntensity = 0.45, NearIntensity = 0.15, FocusDistance = 20, InFocusRadius = 6 },
	key = { Brightness = 1.4, Range = 14, Angle = 50, Color = RGB(255, 170, 130) },
	fill = { Brightness = 0.5, Range = 7, Color = RGB(150, 110, 220) },
	rim = { Brightness = 1.8, Range = 12, Angle = 60, Color = RGB(200, 120, 255) },
	buu = { Brightness = 1.2, Range = 12, Color = RGB(255, 140, 200) },
}
-- üz yaxın plan: güclü key, zəif fill, kontur parlaq, fon daha bulanıq
PRESETS.Closeup = {
	light = { ExposureCompensation = 0.1 },
	cc = { Contrast = 0.24 },
	bloom = { Intensity = 0.4, Threshold = 1.8 },
	dof = { FarIntensity = 0.6, NearIntensity = 0.3 },
	key = { Brightness = 1.8, Angle = 40 },
	fill = { Brightness = 0.35 },
	rim = { Brightness = 2.0 },
}
-- son baxış / sükut: soyuq, solğun, yumşaq
PRESETS.Silence = {
	light = { Brightness = 1.9, ExposureCompensation = 0, OutdoorAmbient = RGB(60, 54, 72) },
	atm = { Density = 0.42, Glare = 0.2, Color = RGB(170, 140, 160) },
	cc = { Contrast = 0.12, Saturation = -0.25, TintColor = RGB(226, 224, 240) },
	bloom = { Intensity = 0.45 },
	rays = { Intensity = 0.05 },
	dof = { FarIntensity = 0.6 },
	key = { Brightness = 1.6, Color = RGB(220, 210, 240) },
	fill = { Brightness = 0.5, Color = RGB(130, 120, 220) },
	rim = { Brightness = 1.6, Color = RGB(150, 150, 255) },
}
-- Buu ilə gərginlik: daha tünd, soyuq kölgə, sərt kontrast
PRESETS.Tension = {
	light = { Brightness = 2.1, ExposureCompensation = 0.05, OutdoorAmbient = RGB(56, 36, 60), Ambient = RGB(32, 20, 36) },
	atm = { Density = 0.44, Haze = 2.9 },
	cc = { Contrast = 0.26, Saturation = -0.05, TintColor = RGB(250, 214, 226) },
	bloom = { Intensity = 0.5 },
	key = { Brightness = 1.7, Color = RGB(255, 150, 120) },
	fill = { Brightness = 0.45, Color = RGB(130, 90, 230) },
	buu = { Brightness = 1.8 },
}
-- Trunks ilə vida: isti, yumşaq, üz daha aydın
PRESETS.Farewell = {
	light = { Brightness = 2.4, ExposureCompensation = 0.3, OutdoorAmbient = RGB(84, 58, 70) },
	atm = { Density = 0.36, Glare = 0.9, Color = RGB(230, 150, 130) },
	cc = { Contrast = 0.16, Saturation = 0, TintColor = RGB(255, 228, 206) },
	bloom = { Intensity = 0.6, Threshold = 1.5 },
	rays = { Intensity = 0.16 },
	dof = { FarIntensity = 0.55, InFocusRadius = 4 },
	key = { Brightness = 1.5, Color = RGB(255, 196, 150) },
	fill = { Brightness = 0.8, Color = RGB(200, 150, 210) },
}
-- enerji toplanması: qızılı alt işıq, güclü bloom
PRESETS.PowerUp = {
	light = { Brightness = 2.8, ExposureCompensation = 0.25, OutdoorAmbient = RGB(90, 60, 50), ColorShift_Bottom = RGB(255, 190, 70) },
	atm = { Density = 0.42, Color = RGB(240, 170, 110), Decay = RGB(110, 60, 70) },
	cc = { Contrast = 0.28, Saturation = 0.12, TintColor = RGB(255, 228, 190) },
	bloom = { Intensity = 1.0, Size = 32, Threshold = 1.25 },
	rays = { Intensity = 0.2 },
	key = { Brightness = 2.0, Color = RGB(255, 214, 110) },
	fill = { Brightness = 0.9, Color = RGB(255, 200, 80) },
	rim = { Brightness = 2.4, Color = RGB(255, 200, 90) },
}
-- "Şahzadənin qüruru" kadrı: isti, sərt manga kontrastı
PRESETS.Pride = {
	cc = { Contrast = 0.42, Saturation = 0.3, Brightness = 0.04, TintColor = RGB(255, 234, 194) },
	bloom = { Intensity = 0.9, Threshold = 1.3 },
	key = { Brightness = 2.2, Color = RGB(255, 220, 130) },
	fill = { Brightness = 1.0, Color = RGB(120, 170, 255) },
	rim = { Brightness = 2.6, Color = RGB(255, 210, 110) },
}
-- partlayış: ağ işıq
PRESETS.Blast = {
	light = { Brightness = 4, ExposureCompensation = 0.8 },
	cc = { Brightness = 0.5, Contrast = 0.35, Saturation = -0.3, TintColor = RGB(255, 246, 228) },
	bloom = { Intensity = 3, Size = 56, Threshold = 0.5 },
	rays = { Intensity = 0.3 },
	key = { Brightness = 0 },
	fill = { Brightness = 0 },
	rim = { Brightness = 0 },
	buu = { Brightness = 0 },
}
-- sükut: boz, solğun
PRESETS.Aftermath = {
	light = { Brightness = 1.8, ExposureCompensation = 0, OutdoorAmbient = RGB(80, 78, 90), ColorShift_Top = RGB(190, 190, 210) },
	atm = { Density = 0.48, Haze = 3.2, Color = RGB(150, 146, 160), Decay = RGB(70, 70, 84), Glare = 0.1 },
	cc = { Brightness = 0, Contrast = 0.06, Saturation = -0.6, TintColor = RGB(220, 226, 236) },
	bloom = { Intensity = 0.4, Size = 24, Threshold = 1.6 },
	rays = { Intensity = 0.03 },
	dof = { FarIntensity = 0.3, InFocusRadius = 10 },
	key = { Brightness = 0 },
	fill = { Brightness = 0 },
	rim = { Brightness = 0 },
	buu = { Brightness = 0 },
}
CutsceneLighting.Presets = PRESETS

local GROUPS = { "light", "atm", "cc", "bloom", "rays", "dof", "key", "fill", "rim", "buu" }

local function resolve(name: string)
	local p = PRESETS[name]
	assert(p, "[CutsceneLighting] naməlum preset: " .. tostring(name))
	local out = {}
	for _, g in GROUPS do
		local merged = table.clone(PRESETS.Dusk[g] or {})
		for k, v in p[g] or {} do merged[k] = v end
		out[g] = merged
	end
	return out
end

local function new(cls: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(cls)
	for k, v in props do (o :: any)[k] = v end
	o.Parent = parent
	return o
end

---------------------------------------------------------------- həyat dövrü
function CutsceneLighting.new()
	local self = setmetatable({}, CutsceneLighting)
	self.tweens = {}
	-- oyun presetini yadda saxla
	self.saved = {}
	for _, k in LIGHT_KEYS do
		local ok, v = pcall(function() return (Lighting :: any)[k] end)
		if ok then self.saved[k] = v end
	end
	pcall(function()
		self.savedStyle = Lighting.LightingStyle
		self.savedPrio = Lighting.PrioritizeLightingQuality
		Lighting.LightingStyle = Enum.LightingStyle.Realistic -- Future səviyyəli işıq/kölgə
		Lighting.PrioritizeLightingQuality = true
	end)
	-- oyunda olan, cutscene vaxtı söndürülən effektlər (bizimkilərlə toqquşmasın)
	self.disabled = {}
	for _, e in Lighting:GetChildren() do
		if (e:IsA("ColorCorrectionEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect")) and e.Enabled then
			e.Enabled = false
			table.insert(self.disabled, e)
		end
	end
	-- Atmosphere: varsa dəyərlərini saxla, yoxdursa öz nüsxəmizi yarat
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		self.atmSaved = {}
		for _, k in ATM_KEYS do self.atmSaved[k] = (atm :: any)[k] end
	else
		atm = new("Atmosphere", { Name = "KFF_CineAtmosphere" }, Lighting)
		self.ownAtm = true
	end
	self.atm = atm
	self.cc = new("ColorCorrectionEffect", { Name = "KFF_CineCC" }, Lighting)
	self.bloom = new("BloomEffect", { Name = "KFF_CineBloom" }, Lighting)
	self.rays = new("SunRaysEffect", { Name = "KFF_CineRays" }, Lighting)
	self.dof = new("DepthOfFieldEffect", { Name = "KFF_CineDOF" }, Lighting)
	self:ApplyPreset("Dusk", 0)
	return self
end

-- üz işıqları: qabaqdan-yuxarıdan isti SpotLight (key), arxa-yandan bənövşəyi PointLight (fill/rim)
function CutsceneLighting:AttachFaceLights(head: BasePart, scale: number?)
	local s = scale or 1
	for _, n in { "KFF_CineKeyAtt", "KFF_CineFillAtt" } do
		local old = head:FindFirstChild(n)
		if old then old:Destroy() end
	end
	-- attachment-in -Z oxu (SpotLight Face = Front) üzə baxır
	local keyPos = V(0.9, 1.2, -2.6) * s
	local keyAtt = new("Attachment", { Name = "KFF_CineKeyAtt", CFrame = CFrame.lookAt(keyPos, V(0, 0, -0.3) * s) }, head)
	self.key = new("SpotLight", { Name = "KFF_CineKey", Face = Enum.NormalId.Front, Shadows = true }, keyAtt)
	local fillAtt = new("Attachment", { Name = "KFF_CineFillAtt", Position = V(-1.6, 0.6, 1.2) * s }, head)
	self.fill = new("PointLight", { Name = "KFF_CineFill", Shadows = false }, fillAtt)
	-- arxadan-yuxarıdan kontur (rim) işığı: saç kənarı və çiyinlər fondan ayrılır
	local rimPos = V(-0.7, 1.5, 2.6) * s
	local rimAtt = new("Attachment", { Name = "KFF_CineRimAtt", CFrame = CFrame.lookAt(rimPos, V(0, 0.2, 0) * s) }, head)
	self.rim = new("SpotLight", { Name = "KFF_CineRim", Face = Enum.NormalId.Front, Shadows = false }, rimAtt)
	local p = self.current or resolve("Dusk")
	for k, v in p.key do (self.key :: any)[k] = v end
	for k, v in p.fill do (self.fill :: any)[k] = v end
	for k, v in p.rim do (self.rim :: any)[k] = v end
	self.faceAtts = { keyAtt, fillAtt, rimAtt }
end

-- Buu-nun üzünə soyuq çəhrayı işıq
function CutsceneLighting:AttachBuuLight(head: BasePart, scale: number?)
	local s = scale or 1
	local att = new("Attachment", { Name = "KFF_CineBuuAtt", Position = V(0.8, 0.8, -2.6) * s }, head)
	self.buu = new("PointLight", { Name = "KFF_CineBuu", Shadows = false }, att)
	for k, v in (self.current or resolve("Dusk")).buu do (self.buu :: any)[k] = v end
	table.insert(self.faceAtts or {}, att)
	self.buuAtt = att
end

local function stopAll(self)
	for _, t in self.tweens do t:Cancel() end
	table.clear(self.tweens)
end

local function apply(self, obj: Instance?, props: { [string]: any }?, info: TweenInfo?)
	if not obj or not obj.Parent or not props then return end
	if info then
		local t = TweenService:Create(obj, info, props)
		table.insert(self.tweens, t)
		t:Play()
	else
		for k, v in props do pcall(function() (obj :: any)[k] = v end) end
	end
end

-- planın işıq presetini yumşaq keçidlə dəyiş (duration 0 = dərhal)
function CutsceneLighting:ApplyPreset(name: string, duration: number?)
	local p = resolve(name)
	self.current, self.currentName = p, name
	stopAll(self)
	local d = duration or 1
	local info = d > 0 and TweenInfo.new(d, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) or nil
	apply(self, Lighting, p.light, info)
	apply(self, self.atm, p.atm, info)
	apply(self, self.cc, p.cc, info)
	apply(self, self.bloom, p.bloom, info)
	apply(self, self.rays, p.rays, info)
	apply(self, self.dof, p.dof, info)
	apply(self, self.key, p.key, info)
	apply(self, self.fill, p.fill, info)
	apply(self, self.rim, p.rim, info)
	apply(self, self.buu, p.buu, info)
end

-- cutscene bitdi: DOF sönür, işıq oyun presetinə qayıdır, yaradılan hər şey silinir
function CutsceneLighting:Restore(duration: number?)
	if self.restored then return end
	self.restored = true
	stopAll(self)
	if self.dof then self.dof.Enabled = false end
	local d = duration or 0
	local function finish()
		for _, o in { self.cc, self.bloom, self.rays, self.dof } do
			if o then o:Destroy() end
		end
		for _, a in self.faceAtts or {} do a:Destroy() end
		if self.buuAtt then self.buuAtt:Destroy() end
		if self.ownAtm then
			self.atm:Destroy()
		elseif self.atm.Parent then
			for k, v in self.atmSaved do (self.atm :: any)[k] = v end
		end
		for k, v in self.saved do pcall(function() (Lighting :: any)[k] = v end) end
		pcall(function()
			Lighting.LightingStyle = self.savedStyle
			Lighting.PrioritizeLightingQuality = self.savedPrio
		end)
		for _, e in self.disabled do
			if e.Parent then e.Enabled = true end
		end
	end
	if d > 0 then
		local info = TweenInfo.new(d, Enum.EasingStyle.Sine)
		apply(self, Lighting, self.saved, info)
		apply(self, self.cc, { Contrast = 0, Saturation = 0, Brightness = 0, TintColor = Color3.new(1, 1, 1) }, info)
		apply(self, self.bloom, { Intensity = 0 }, info)
		apply(self, self.rays, { Intensity = 0 }, info)
		if self.atmSaved then apply(self, self.atm, self.atmSaved, info) end
		task.delay(d, finish)
	else
		finish()
	end
end

return CutsceneLighting
