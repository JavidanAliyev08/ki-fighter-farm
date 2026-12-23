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

-- Dialoq: Roblox-un öz danışıq səsi (AudioTextToSpeech). length və LINES-dəki saniyələr bu mətnə görə ölçülüb:
-- mətn / voice / speed / pitch dəyişsə, yenidən ölç (GetWaveformAsync).
C.Voices = {
	VegetaA = { order = 2, speaker = "VEGETA", voice = "3", speed = 0.95, length = 8.441, volume = 2,
		text = "Trunks... I was never good at saying it. Look after your mother... \n This ends here, monster... \n I sold my pride for this power... and it cost me everything." },
	VegetaB = { order = 4, speaker = "VEGETA", voice = "3", speed = 0.95, length = 8.835, volume = 2,
		text = "Forgive me. This fight is mine alone... \n Take him far away from here, Piccolo... \n You made a stubborn father proud... \n Bulma. Trunks. And even you, Kakarot... \n Goodbye." },
	VegetaC = { order = 5, speaker = "VEGETA", voice = "3", speed = 1.05, length = 6.177, volume = 2.4,
		text = "You wanted more power, Boo? \n For Bulma! For Trunks! And my Saiyan pride! \n Witness the final pride of a prince! \n Ending this!" },
	Trunks = { order = 3, speaker = "TRUNKS", voice = "6", speed = 1.05, pitch = 3, length = 2.241, volume = 2,
		text = "Dad! Let's beat him together!" },
	Buu = { order = 1, speaker = "MAJIN BUU", voice = "7", pitch = -4, playback = 0.92, length = 3.072, volume = 1.5,
		text = "More! Give me more! \n Wait! What are you doing?!" },
}

-- Musiqi / səs (rbxassetid nömrəsi, 0 = yoxdur). layers = üst-üstə düşən qatlar (hərəsi canlı yazı, Pro Sound Effects).
C.Audio = {
	MusicTension = { id = 1837463124, start = 52, volume = 0.45 }, -- 0-11: alçaq drone
	MusicPiano = { id = 1838611838, start = 12, volume = 0.5 }, -- 11-32.5: kədərli piano + simlər
	MusicEpic = { id = 1836104040, start = 1, volume = 0.6 }, -- 33.2-42.6: baraban / xor
	Wind = { id = 9120698415, volume = 0.35 },
	-- Buu: canlı kişi gülüşü, yavaş (böyük bədən), Buu-nun səs zəncirindən keçir
	Laugh = { voice = "MAJIN BUU", layers = { { id = 9125650555, start = 0.45, speed = 0.88, length = 1.9, volume = 2.2 } } },
	Gasp = { voice = "MAJIN BUU", layers = { { id = 9125572450, start = 0.05, speed = 0.8, volume = 1.8 } } },
	-- Vegeta: real qışqırıqlar
	Scream = { voice = "VEGETA", layers = { { id = 9125651083, start = 0.08, speed = 0.8, volume = 1.5 } } },
	LastScream = { voice = "VEGETA", layers = { { id = 9125651408, start = 0.08, speed = 0.74, volume = 1.2 } } },
	Chop = { layers = { { id = 9113566123, speed = 1.1, volume = 0.45 } } },
	Kneel = { layers = { { id = 9113469292, start = 0.15, volume = 0.5 } } },
	Land = { layers = { { id = 9114157694, start = 0.05, volume = 1.4 }, { id = 9113469292, start = 0.15, delay = 0.1, volume = 0.4 } } },
	FlyOff = { layers = { { id = 9120769331, start = 0.18, speed = 1.15, volume = 0.45 } } },
	Vanish = { layers = { { id = 9120728815, start = 0.05, speed = 1.3, volume = 0.9 } } }, -- ani yerdəyişmə
	-- aura: gurlayan alov + yer titrəyişi, sonra elektrik
	Ignite = { layers = { { id = 9114428748, start = 0.55, volume = 0.8 }, { id = 9125484743, volume = 0.6 } } },
	Aura = { layers = {
		{ id = 9114428742, start = 0.2, region = NumberRange.new(0.2, 2.8), speed = 0.8, volume = 0.45 },
		{ id = 9113221683, start = 0.6, region = NumberRange.new(0.6, 6.8), volume = 0.9 },
	} },
	Sparks = { layers = { { id = 9119992534, volume = 0.35 } } },
	Pulse = { layers = { { id = 9126009589, length = 0.35, volume = 0.9 } } }, -- enerji impulsları (33.6-43.2)
	Burst = { layers = { -- 38.2: SSJ partlayışı
		{ id = 9116282875, start = 1.15, volume = 0.6 }, { id = 9117876774, start = 0.4, volume = 0.6 }, { id = 9125484511, volume = 0.7 },
	} },
	Zap = { layers = { { id = 9116282875, start = 1.4, volume = 0.45 } } },
	Clench = { layers = { { id = 9113566123, speed = 0.8, volume = 0.9 }, { id = 9125484743, volume = 0.6 } } },
	Surge = { layers = { { id = 9117876706, start = 0.05, volume = 0.6 }, { id = 9116327919, start = 1.0, delay = 0.3, volume = 0.6 } } },
	Freeze = { layers = { { id = 9120769331, start = 0.18, speed = 0.85, volume = 0.6 } } },
	Boom = { layers = { -- 44.6: zərbə + partlayış + uzun gurultu + yağan daşlar
		{ id = 9120769331, start = 0.18, speed = 0.7, volume = 0.6 }, { id = 9114224354, volume = 0.9 },
		{ id = 9117876774, start = 0.4, speed = 0.8, volume = 0.7 },
		{ id = 9113221683, start = 0.6, delay = 1.2, volume = 1.4 }, { id = 9116327919, start = 1.0, delay = 2.4, volume = 0.7 },
	} },
	Impact = { id = 9125484743, volume = 0.85 }, -- loqo
}

return C
