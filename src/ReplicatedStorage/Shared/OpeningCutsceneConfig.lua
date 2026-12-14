-- Opening cutscene "The Prince's Sacrifice" (Kaizar) - bütün tənzimləmə burada.
-- Kamera planları: Workspace.CutsceneShots.Shot01..Shot16 (Part, attribute-lar: Duration/Hold/FOV/FOVEnd/Ease/Orbit, uşaq Part "End").
-- Burada: hər plan üçün altyazı, event-lər, aktyor hərəkəti, animasiya və səs id-ləri.
-- ID = 0 -> o asset yoxdur (kod onu ötür). Səslər YALNIZ lisenziyalı olsun (Creator Store / öz yüklədiyin).

local C = {}

C.Title = "KI FIGHTER FARM"
C.Subtitle = "Every legend begins with a sacrifice..."
C.TitleHold = 2.2 -- loqo ekranında ən az qalma (san)
C.SkipDelay = 0.8 -- SKIP düyməsi neçə san sonra görünür
C.ShotsWait = 25 -- CutsceneShots-u gözləmə limiti (san)
C.Failsafe = 120 -- nə olursa olsun bu müddətdən sonra bağlanır

-- Danışanların rəngi (altyazıda ad)
C.Speakers = {
	KAIZAR = Color3.fromRGB(120, 170, 255),
	RION = Color3.fromRGB(190, 150, 255),
	GORRUM = Color3.fromRGB(255, 120, 200),
}

-- Musiqi / səs (rbxassetid nömrəsi, 0 = yoxdur)
C.Audio = {
	MusicTension = { id = 0, volume = 0.45 }, -- plan 1-3: alçaq drone
	MusicPiano = { id = 0, volume = 0.5 }, -- plan 4-9: tək piano + simlər
	MusicEpic = { id = 0, volume = 0.6 }, -- plan 10-13: baraban
	MusicSting = { id = 0, volume = 0.7 }, -- plan 16: loqo
	Wind = { id = 0, volume = 0.35 },
	Laugh = { id = 0, volume = 0.8 },
	Ting = { id = 0, volume = 0.6 },
	Whoosh = { id = 0, volume = 0.7 },
	ChargeHum = { id = 0, volume = 0.6 },
	Thunder = { id = 0, volume = 0.6 },
	Boom = { id = 0, volume = 1 },
}

-- Animasiyalar (R15). Hər aktyorun hər plan üçün klipi. Marker adları -> C.MarkerEvents.
C.Animations = {
	Kaizar = { Stand = 0, Regret = 0, Kneel = 0, Touch = 0, LookUp = 0, Turn = 0, Charge = 0, Release = 0 },
	Rion = { Plead = 0, Sleep = 0 },
	Gorrum = { Laugh = 0, Fear = 0 },
}
-- animasiya marker-i -> FX event (param marker-in Value-su, məs. "2")
C.MarkerEvents = { "Charge", "Explosion", "Shake", "Sleep", "Tear", "Mark" }

-- Mobil / zəif cihaz: partikl və ildırım sayı bu əmsalla azalır
C.LowQualityScale = 0.45

-- Aktyorların yerləri (OpeningSet.Origin-ə nisbətən). Kaizar -Z-yə (Gorruma) baxır.
local function at(x, z, faceX, faceZ)
	return CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(faceX, 0, faceZ))
end
C.Spots = {
	KaizarStart = at(0, 0, 0, -28),
	KaizarKneel = at(5, 3, 8, 6),
	KaizarLookUp = at(5, 3, 8, 6),
	Rion = at(8, 6, 5, 3),
	Gorrum = at(0, -28, 0, 0),
}

-- Planlar. key = Shot part adı. t = plan başlanğıcından saniyə.
-- sub = { t, who, text, dur }  events = { t, name, arg, anim = "Aktyor" (həmin aktyorun klipi varsa event marker-dən gəlir) }
-- moves = { Aktyor = { spot = "Ad" | yOffset, t, dur } }  anims = { Aktyor = "KlipAdı" }  audio = { t, key, stop? }
C.Shots = {
	Shot01 = {
		audio = { { t = 0, key = "MusicTension", loop = true }, { t = 0, key = "Wind", loop = true } },
		events = { { t = 0, name = "Dust" } },
	},
	Shot02 = {
		anims = { Gorrum = "Laugh" },
		audio = { { t = 0.3, key = "Laugh" } },
		sub = { { t = 0.4, who = "GORRUM", text = "More... I want MORE!", dur = 2.8 } },
	},
	Shot03 = {
		anims = { Kaizar = "Stand" },
		events = { { t = 0.5, name = "Mark", arg = 1, anim = "Kaizar" } },
		sub = { { t = 0.6, who = "KAIZAR", text = "You go no further.", dur = 2.6 } },
	},
	Shot04 = {
		anims = { Kaizar = "Regret" },
		audio = { { t = 0, key = "MusicTension", stop = true }, { t = 0, key = "MusicPiano", loop = true } },
		events = { { t = 1.2, name = "Mark", arg = 0, anim = "Kaizar" } },
		sub = { { t = 0.3, who = "KAIZAR", text = "I traded my pride for power... and look where it led.", dur = 3.1 } },
	},
	Shot05 = {
		anims = { Rion = "Plead", Kaizar = "Kneel" },
		moves = { Kaizar = { spot = "KaizarKneel", t = 0, dur = 1.6 } },
		sub = { { t = 1.5, who = "RION", text = "Dad, let's beat him together!", dur = 2 } },
	},
	Shot06 = {
		sub = { { t = 0.8, who = "KAIZAR", text = "Rion. Watch over your mother.", dur = 3.4 } },
	},
	Shot07 = {
		anims = { Kaizar = "Touch", Rion = "Sleep" },
		audio = { { t = 1.0, key = "Ting" } },
		events = { { t = 1.0, name = "Sleep", anim = "Kaizar" } },
		sub = { { t = 0.2, who = "KAIZAR", text = "Forgive me. This fight is mine.", dur = 3.1 } },
	},
	Shot08 = {
		audio = { { t = 0.2, key = "Whoosh" } },
		events = { { t = 0, name = "Bubble" } },
		moves = { Rion = { y = 48, t = 0.3, dur = 2.6 } },
	},
	Shot09 = {
		anims = { Kaizar = "LookUp" },
		moves = { Kaizar = { spot = "KaizarLookUp", t = 0, dur = 0.01 } },
		events = { { t = 1.8, name = "Tear", anim = "Kaizar" } },
		sub = { { t = 0.4, who = "KAIZAR", text = "You made a stubborn father proud.", dur = 3 } },
	},
	Shot10 = {
		anims = { Kaizar = "Turn" },
		moves = { Kaizar = { spot = "KaizarStart", t = 0, dur = 0.01 } },
		audio = { { t = 0, key = "MusicPiano", stop = true }, { t = 0, key = "MusicEpic", loop = true }, { t = 0.4, key = "ChargeHum", loop = true } },
		events = { { t = 0.4, name = "Charge", arg = 1, anim = "Kaizar" } },
		sub = { { t = 0.6, who = "KAIZAR", text = "Selia. Rion. Even you, rival... goodbye.", dur = 2.9 } },
	},
	Shot11 = {
		anims = { Kaizar = "Charge" },
		audio = { { t = 0.5, key = "Thunder" }, { t = 2.0, key = "Thunder" } },
		events = { { t = 0, name = "Charge", arg = 2, anim = "Kaizar" }, { t = 0.2, name = "Shake", arg = 0.35 }, { t = 1.8, name = "Shake", arg = 0.6 } },
	},
	Shot12 = {
		anims = { Gorrum = "Fear" },
		events = { { t = 0, name = "Shake", arg = 0.4 } },
		sub = { { t = 0.3, who = "GORRUM", text = "W-what are you doing?!", dur = 2 } },
	},
	Shot13 = {
		anims = { Kaizar = "Release" },
		audio = { { t = 0, key = "MusicEpic", stop = true }, { t = 0, key = "ChargeHum", stop = true } },
		events = { { t = 0, name = "Charge", arg = 3, anim = "Kaizar" } },
		sub = { { t = 0.3, who = "KAIZAR", text = "Ending this.", dur = 1.8 } },
	},
	Shot14 = {
		audio = { { t = 0.2, key = "Boom" }, { t = 0, key = "Wind", stop = true } },
		events = { { t = 0.2, name = "Explosion", anim = "Kaizar" }, { t = 0.25, name = "Shake", arg = 2.2 } },
	},
	Shot15 = {
		audio = { { t = 0.5, key = "Wind", loop = true } },
		events = { { t = 0, name = "Aftermath" } },
	},
	Shot16 = {
		audio = { { t = 0, key = "Wind", stop = true }, { t = 0.2, key = "MusicSting" } },
		events = { { t = 0, name = "Logo" } },
	},
}

return C
