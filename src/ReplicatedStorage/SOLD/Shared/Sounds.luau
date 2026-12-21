--!strict
-- Every sound SOLD! plays: ids, volumes and which SoundGroup they belong to.
-- All rbxassetid entries were verified to load in Studio (ContentProvider:PreloadAsync,
-- IsLoaded + TimeLength > 0). Roblox-licensed libraries (APM Music, Pro Sound Effects,
-- DistroKid official) are preferred; community uploads carry a built-in `Fallback` in case
-- the asset is ever blocked for this experience. `Len` is the verified length in seconds.

export type Sound = {
	Id: string,
	Volume: number,
	Fallback: string?, -- swapped in by the client Audio module if `Id` fails to load
	Pitch: number?,
	MaxDuration: number?, -- fade out after this many seconds (trims long files)
	Len: number,
}

local function id(n: string): string
	return "rbxassetid://" .. n
end
local function builtin(n: string): string
	return "rbxasset://sounds/" .. n .. ".wav"
end

local Sfx: { [string]: Sound } = {
	-- UI
	Click = { Id = builtin("clickfast"), Volume = 0.5, Len = 0.29 },
	Hover = { Id = builtin("switch"), Volume = 0.25, Pitch = 1.4, Len = 0.24 },
	Tick = { Id = builtin("button"), Volume = 0.45, Pitch = 1.3, Len = 0.58 },
	Error = { Id = builtin("bass"), Volume = 0.35, Pitch = 1.6, Len = 1.01 },
	Toast = { Id = builtin("electronicpingshort"), Volume = 0.3, Pitch = 1.2, Len = 0.72 },

	-- auction
	Bid = { Id = id("9126073001"), Volume = 0.55, Pitch = 1.15, Len = 1.16 }, -- PSE synth sparkle ding
	Outbid = { Id = builtin("bass"), Volume = 0.55, Pitch = 0.9, Len = 1.01 },
	GoingOnce = { Id = id("9114556826"), Volume = 0.7, Len = 1.82 }, -- PSE gas-pump bell ding
	GoingTwice = { Id = id("9114556826"), Volume = 0.8, Pitch = 1.25, Len = 1.82 },
	Sold = { Id = id("9125574353"), Volume = 0.9, Len = 1.35 }, -- PSE gavel triple knock
	Gavel = { Id = id("9125573849"), Volume = 0.8, Len = 0.5 }, -- PSE gavel single knock
	Passed = { Id = builtin("swoosh"), Volume = 0.6, Pitch = 0.8, Len = 0.43 },
	PhaseStart = { Id = id("9126073011"), Volume = 0.4, Len = 2.5 }, -- PSE sparkle bell tone

	-- world (3D)
	DoorUp = { Id = id("117109460511300"), Volume = 0.9, Fallback = id("9125689476"), Len = 4.44 }, -- garage door roll-up (Zelgraz); fallback PSE metal rattle 2.85 s
	DoorDown = { Id = id("98761099805810"), Volume = 0.9, Fallback = id("9125689476"), Len = 4.39 }, -- garage door (Zelgraz)
	BoxOpen = { Id = id("9114054266"), Volume = 0.9, Len = 1.38 }, -- PSE department-store box lid
	CrateOpen = { Id = id("9113578876"), Volume = 0.9, Pitch = 0.85, Len = 0.94 }, -- PSE cardboard/box slide, pitched down

	-- reveals, rising excitement
	RevealCommon = { Id = builtin("Kerplunk"), Volume = 0.6, Pitch = 1.3, Len = 0.37 }, -- pop
	RevealUncommon = { Id = id("9126073001"), Volume = 0.6, Len = 1.16 }, -- PSE sparkle ding
	RevealRare = { Id = id("9126073011"), Volume = 0.75, Len = 2.5 }, -- PSE sparkle chime
	RevealEpic = { Id = id("1840076509"), Volume = 0.8, Len = 2.25 }, -- APM "Through the Roof (sting)"
	RevealLegendary = { Id = id("1839881844"), Volume = 0.9, Len = 5.42 }, -- APM "Spinning Around (b)" fanfare
	RevealMythic = { Id = id("1839881844"), Volume = 1, Pitch = 0.9, Len = 5.42 }, -- APM fanfare, lower and bigger
	RevealSecret = { Id = id("1840076509"), Volume = 1, Pitch = 0.6, Len = 2.25 }, -- APM sting slowed right down: eerie
	Boom = { Id = builtin("bass"), Volume = 0.9, Pitch = 0.45, Len = 1.01 }, -- low hit under Mythic/Secret
	Cheer = { Id = id("9112766176"), Volume = 0.55, MaxDuration = 5, Len = 41.49 }, -- PSE crowd cheer + applause (trimmed)

	-- money
	CashRegister = { Id = id("101396758527961"), Volume = 0.6, Fallback = id("9113728042"), Len = 4.11 }, -- "cha-ching" (community); fallback PSE register drawer 2.11 s
	ProfitSting = { Id = id("9046893107"), Volume = 0.7, Len = 4.34 }, -- APM "Cheerful Chore - Sting 1"
	LossSting = { Id = builtin("bass"), Volume = 0.4, Pitch = 0.7, Len = 1.01 },

	-- v3 shop / showroom (ids reused from the verified ones above)
	Buy = { Id = id("9113728042"), Volume = 0.6, Len = 2.11 }, -- PSE register drawer
	Sell = { Id = builtin("swoosh"), Volume = 0.5, Pitch = 1.3, Len = 0.43 }, -- cash-up register plays from the HUD
	Display = { Id = id("9126073011"), Volume = 0.6, Pitch = 1.2, Len = 2.5 }, -- PSE sparkle chime
	-- v4 vault / retention (ids reused from the verified ones above)
	VaultDoor = { Id = id("9125689476"), Volume = 0.9, Pitch = 0.6, Len = 2.85 }, -- PSE metal rattle, slowed: heavy door
	CardFlip = { Id = builtin("swoosh"), Volume = 0.5, Pitch = 1.6, Len = 0.43 },
	Reward = { Id = id("9046893107"), Volume = 0.7, Len = 4.34 }, -- APM "Cheerful Chore - Sting 1"
	Gadget = { Id = id("9126073001"), Volume = 0.55, Pitch = 0.85, Len = 1.16 }, -- PSE sparkle ding, lower
}

-- Background music: light, sunny, low volume, crossfaded playlist.
local Music: { Sound } = {
	{ Id = id("1841067510"), Volume = 0.22, Len = 158.31 }, -- APM "Sunshine People" (funky)
	{ Id = id("88260182872349"), Volume = 0.22, Len = 106.88 }, -- DistroKid "Happy Whistle Ukulele"
	{ Id = id("1839740427"), Volume = 0.22, Len = 80.36 }, -- APM "Fun Whistle"
	{ Id = id("121626073601812"), Volume = 0.2, Len = 248.24 }, -- DistroKid "Sunshine Strum" (ukulele)
	{ Id = id("1839815792"), Volume = 0.22, Len = 141.0 }, -- APM "Jaunty Whistle"
}

-- Outdoor bed: birds + light breeze, looped.
local Ambience: Sound = { Id = id("9112748214"), Volume = 0.3, Len = 36.01 } -- PSE "Birds Exterior Ambience 1", loopable

return table.freeze({
	Sfx = table.freeze(Sfx),
	Music = table.freeze(Music),
	Ambience = Ambience,
	GroupVolume = table.freeze({ Music = 1, Sfx = 1, Ambience = 1 }),
})
