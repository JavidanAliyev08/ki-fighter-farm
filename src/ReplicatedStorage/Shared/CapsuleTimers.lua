-- src-managed: Kapsulun pad-da açılma müddəti (dəqiqə). Nadirliyə görə 0.5–22 dəqiqə (əvvəl 1–45).
-- Açar = GameConfig.Capsules id-si.
local CapsuleTimers = {}

CapsuleTimers.Minutes = {
	Meadow = 0.5,
	Forest = 0.8,
	Stone = 1.2,
	Warrior = 2,
	Ruby = 3,
	Emerald = 4,
	Sapphire = 5,
	Circuit = 7,
	Galaxy = 8.5,
	Chaos = 10,
	Titan = 12,
	DivineKi = 14,
	Nova = 16,
	Arena = 18,
	Eternal = 20,
	Multiverse = 22,
}

function CapsuleTimers.Seconds(capsuleId: string): number
	return (CapsuleTimers.Minutes[capsuleId] or 1) * 60
end

return CapsuleTimers
