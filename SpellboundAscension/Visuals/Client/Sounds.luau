--!strict
-- Sound effects and zone music. Effect ids come from SOLD!, where they were checked in Studio.
-- Music is from Roblox's licensed Creator Store catalogue (APM and DistroKid official uploads).

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sounds = {}

local SFX: { [string]: { id: string, volume: number, pitch: number? } } = {
	Click = { id = "rbxasset://sounds/clickfast.wav", volume = 0.4 },
	Error = { id = "rbxasset://sounds/bass.wav", volume = 0.3, pitch = 1.6 },
	Train = { id = "rbxassetid://9126073001", volume = 0.22, pitch = 1.3 },
	Cast = { id = "rbxasset://sounds/swoosh.wav", volume = 0.5, pitch = 1.1 },
	CastFusion = { id = "rbxasset://sounds/swoosh.wav", volume = 0.7, pitch = 0.7 },
	Hit = { id = "rbxasset://sounds/bass.wav", volume = 0.3, pitch = 1.3 },
	Boom = { id = "rbxasset://sounds/bass.wav", volume = 0.7, pitch = 0.5 },
	Death = { id = "rbxassetid://9126073011", volume = 0.35, pitch = 0.8 },
	Slash = { id = "rbxasset://sounds/swordslash.wav", volume = 0.45, pitch = 0.8 },
	Heavy = { id = "rbxasset://sounds/swordlunge.wav", volume = 0.6, pitch = 0.7 },
	Cut = { id = "rbxasset://sounds/unsheath.wav", volume = 0.7, pitch = 1.2 },
	Hurt = { id = "rbxasset://sounds/bass.wav", volume = 0.5, pitch = 0.9 },
	Roar = { id = "rbxassetid://9126073011", volume = 0.8, pitch = 0.45 },
	Reveal = { id = "rbxassetid://1840076509", volume = 0.7 },
	Victory = { id = "rbxassetid://1839881844", volume = 0.7 },
}
local MUSIC: { [string]: { id: string, volume: number } } = {
	Hub = { id = "rbxassetid://1841593944", volume = 0.25 }, -- "Enchanted Kingdom a"
	Arena = { id = "rbxassetid://98662458200229", volume = 0.2 }, -- "Cinematic Orchestral JRPG Battle"
	Boss = { id = "rbxassetid://89392587443822", volume = 0.26 }, -- "Climactic Boss Fight"
}

local tracks: { [string]: Sound } = {}
local current = ""

function Sounds.play(name: string)
	local def = SFX[name]
	if not def then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = def.id
	s.Volume = def.volume
	s.PlaybackSpeed = (def.pitch or 1) * (0.94 + math.random() * 0.12) -- slight variation, so repeats don't grate
	s.Parent = SoundService
	s:Play()
	task.delay(6, s.Destroy, s)
end

function Sounds.music(name: string)
	if name == current then
		return
	end
	current = name
	if not tracks[name] then
		local s = Instance.new("Sound")
		s.Name = "Music" .. name
		s.SoundId = MUSIC[name].id
		s.Looped = true
		s.Volume = 0
		s.Parent = SoundService
		tracks[name] = s
	end
	for key, track in tracks do
		if key == name then
			track:Play()
		end
		TweenService:Create(track, TweenInfo.new(1.5), { Volume = if key == name then MUSIC[key].volume else 0 }):Play()
	end
	task.delay(1.6, function()
		for key, track in tracks do
			if key ~= current then
				track:Stop()
			end
		end
	end)
end

return Sounds
