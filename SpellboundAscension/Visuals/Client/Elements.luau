--!strict
-- The six elements and their colours. Ids are shared with the gameplay code, so do not rename them.

export type Element = { main: Color3, light: Color3, dark: Color3 }

local rgb = Color3.fromRGB

local Elements = {}

Elements.ORDER = { "Ember", "Tide", "Gale", "Stone", "Radiance", "Void" }

local TABLE: { [string]: Element } = {
	Ember = { main = rgb(255, 96, 48), light = rgb(255, 196, 110), dark = rgb(120, 28, 20) },
	Tide = { main = rgb(48, 146, 255), light = rgb(160, 226, 255), dark = rgb(16, 48, 120) },
	Gale = { main = rgb(72, 214, 150), light = rgb(200, 255, 220), dark = rgb(14, 84, 66) },
	Stone = { main = rgb(196, 140, 84), light = rgb(240, 208, 160), dark = rgb(84, 54, 32) },
	Radiance = { main = rgb(255, 214, 82), light = rgb(255, 248, 206), dark = rgb(130, 92, 14) },
	Void = { main = rgb(158, 76, 255), light = rgb(222, 184, 255), dark = rgb(48, 16, 92) },
}

function Elements.get(id: string): Element
	return TABLE[id] or TABLE.Void
end

return Elements
