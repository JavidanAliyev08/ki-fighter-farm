local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

function Format.Number(n: number): string
	n = math.floor(n)
	if n < 1000 then
		return tostring(n)
	end
	local i, v = 1, n
	while v >= 1000 and i < #SUFFIXES do
		v /= 1000
		i += 1
	end
	local s = string.format(v >= 100 and "%.0f%s" or "%.1f%s", v, SUFFIXES[i])
	return (s:gsub("%.0(%a)", "%1"))
end

function Format.Luck(x: number): string
	return string.format("%.2fx", x)
end

return Format
