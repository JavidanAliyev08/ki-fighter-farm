-- ModuleScript: ReplicatedStorage/Shared/CapsuleStock
-- Kapsul stoku. Meadow / Forest / Stone / Warrior / Ruby / Emerald həmişə stokdadır. Qalan kapsullar hər 5 dəqiqədə yenilənən stokla satılır.
-- Stok seed-lə (pəncərə nömrəsi) hesablanır: bütün serverlərdə eyni. Hər oyunçunun pəncərədə aldığı say ayrıca saxlanır
-- (data.CapStock), eyni WeaponShop kimi.
local CapsuleStock = {}

CapsuleStock.RefreshSeconds = 300

-- həmişə stokda olanlar
CapsuleStock.Unlimited = { Meadow = true, Forest = true, Stone = true, Warrior = true, Ruby = true, Emerald = true }

-- stok ilə satılanlar: hər pəncərədə görünmə ehtimalı (nadir kapsul daha az görünür)
local LIMITED_ORDER = { "Sapphire", "Circuit", "Galaxy", "Chaos", "Titan", "DivineKi", "Nova", "Arena", "Eternal", "Multiverse" }
local APPEAR = { Sapphire = 0.5, Circuit = 0.6, Galaxy = 0.5, Chaos = 0.45, Titan = 0.35, DivineKi = 0.3, Nova = 0.25, Arena = 0.2, Eternal = 0.15, Multiverse = 0.12 }

function CapsuleStock.IsLimited(capsuleId: string): boolean
	return not CapsuleStock.Unlimited[capsuleId]
end

function CapsuleStock.Window(t: number): number
	return math.floor(t / CapsuleStock.RefreshSeconds)
end

function CapsuleStock.WindowEnds(window: number): number
	return (window + 1) * CapsuleStock.RefreshSeconds
end

-- Pəncərənin stoku: { [capsuleId] = say }. Yalnız stokda olan məhdud kapsullar.
function CapsuleStock.Stock(window: number): { [string]: number }
	local rng = Random.new(window * 6151 + 977)
	local out = {}
	for _, id in ipairs(LIMITED_ORDER) do
		local appear = rng:NextNumber() < (APPEAR[id] or 0)
		local q = rng:NextNumber()
		if appear then
			out[id] = q < 0.6 and 1 or (q < 0.9 and 2 or 3)
		end
	end
	return out
end

return CapsuleStock
