local ConveyorConfig = {}

ConveyorConfig.MaxLevel = 25
ConveyorConfig.StartingCash = 2500

-- Crate-lər tək-tək gəlir: maşından çıxır, lentin ortasında dayanır.
-- Yeni ROLL köhnə crate-i lentin sonuna itələyib yox edir.
ConveyorConfig.RollCooldown = 1.2    -- saniyə
ConveyorConfig.TravelTime = 2.2      -- maşından mərkəzə gəlmə müddəti
ConveyorConfig.LeaveTime = 1.0       -- mərkəzdən çıxıb yox olma müddəti
ConveyorConfig.CapsuleLifetime = 45  -- alınmasa mərkəzdə neçə saniyə qalır
ConveyorConfig.CrateSize = 5         -- crate kubunun ölçüsü (stud)

-- Konveyer səviyyəsinin verdiyi luck
function ConveyorConfig.LuckForLevel(level: number): number
	return 1 + (level - 1) * 0.25
end

-- level -> level+1 keçid qiyməti
function ConveyorConfig.UpgradeCost(level: number): number
	return math.floor(300 * 1.7 ^ (level - 1))
end

return ConveyorConfig
