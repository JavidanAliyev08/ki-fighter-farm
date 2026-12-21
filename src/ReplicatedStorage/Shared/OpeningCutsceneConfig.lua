-- Opening cutscene "The Prince's Sacrifice" (Majin Kaizar) - tənzimləmə.
-- Zaman xətti, pozalar, kamera və altyazılar: Shared/Cutscene/OpeningCutscene.lua. Modellər: Shared/Cutscene/SacrificeModels.lua.
-- Səs ID = 0 -> o səs yoxdur. Səslər YALNIZ lisenziyalı olsun (Creator Store / öz yüklədiyin), DBZ OST / səsləri OLMAZ.

local C = {}

C.Title = "KI FIGHTER FARM"
C.Subtitle = "Every legend begins with a sacrifice..."
C.TitleHold = 2.4 -- loqo ekranında ən az qalma (san)
C.SkipDelay = 0.8 -- SKIP düyməsi neçə san sonra görünür
C.Failsafe = 120 -- nə olursa olsun bu müddətdən sonra bağlanır
C.LowQualityScale = 0.45 -- mobil / zəif qrafika: partikl, ildırım, daş sayı

-- danışanın adının rəngi
C.Speakers = {
	VEGETA = Color3.fromRGB(120, 170, 255),
	TRUNKS = Color3.fromRGB(190, 150, 255),
	["MAJIN BUU"] = Color3.fromRGB(255, 120, 200),
}

-- Musiqi / səs (rbxassetid nömrəsi, 0 = yoxdur)
C.Audio = {
	MusicTension = { id = 0, volume = 0.45 }, -- 0-11: alçaq drone
	MusicPiano = { id = 0, volume = 0.5 }, -- 11-32.5: kədərli piano + simlər
	MusicEpic = { id = 0, volume = 0.6 }, -- 33.2-42.6: baraban / xor
	MusicSting = { id = 0, volume = 0.7 }, -- loqo
	Wind = { id = 0, volume = 0.35 },
	Laugh = { id = 0, volume = 0.8 },
	Ting = { id = 0, volume = 0.6 },
	Whoosh = { id = 0, volume = 0.7 },
	ChargeHum = { id = 0, volume = 0.6 },
	Thunder = { id = 0, volume = 0.6 },
	Boom = { id = 0, volume = 1 },
	Crackle = { id = 0, volume = 0.5 }, -- "qürur" kadrı: elektrik cızıltısı (loop)
	Impact = { id = 0, volume = 0.85 }, -- yumruq sıxılması / donmuş kadr zərbəsi
	Heartbeat = { id = 0, volume = 0.7 }, -- enerji toplanması: getdikcə sıxlaşan ürək döyüntüsü (33.6-43.2)
}

return C
