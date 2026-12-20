--!strict
-- Text formatting shared by server displays and client UI.
local Format = {}

function Format.money(n: number): string
	local neg = n < 0
	local s = tostring(math.floor(math.abs(n) + 0.5))
	s = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (if neg then "-$" else "$") .. s
end

-- "+$1,200" / "-$300" for profit readouts
function Format.signed(n: number): string
	return (if n >= 0 then "+" else "") .. Format.money(n)
end

function Format.clock(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%02d:%02d", seconds // 60, seconds % 60)
end

return table.freeze(Format)
