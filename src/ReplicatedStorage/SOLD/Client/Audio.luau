--!strict
-- Client audio: SoundGroups (Music / Sfx / Ambience), a crossfading music playlist, an outdoor
-- ambience loop, 2D one-shots, positional 3D one-shots and music ducking during reveals.
-- Ids live in Shared/Sounds.luau.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sounds = require(ReplicatedStorage:WaitForChild("SOLD"):WaitForChild("Shared"):WaitForChild("Sounds"))

local Audio = {}

local root: Folder
local groups: { [string]: SoundGroup } = {}
local templates: { [string]: Sound } = {}
local started = false

local musicMuted = false
local duckUntil = 0
local MuteChanged = Instance.new("BindableEvent")
Audio.MuteChanged = MuteChanged.Event

local function group(name: string): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = "SOLD_" .. name
	g.Volume = (Sounds.GroupVolume :: any)[name] or 1
	g.Parent = SoundService
	groups[name] = g
	return g
end

local function makeSound(def: Sounds.Sound, g: SoundGroup, parent: Instance): Sound
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = def.Volume
	s.PlaybackSpeed = def.Pitch or 1
	s.SoundGroup = g
	s.Parent = parent
	return s
end

-- Preload; swap to the fallback id when the primary refuses to load.
local function preload(list: { Sound }, defs: { Sounds.Sound })
	task.spawn(function()
		local byId: { [string]: { number } } = {}
		for i, d in defs do
			byId[d.Id] = byId[d.Id] or {}
			table.insert(byId[d.Id], i)
		end
		pcall(function()
			ContentProvider:PreloadAsync(list, function(content: string, status: Enum.AssetFetchStatus)
				if status ~= Enum.AssetFetchStatus.Success then
					for _, i in byId[content] or {} do
						local fb = defs[i].Fallback
						if fb then
							list[i].SoundId = fb
						end
					end
				end
			end)
		end)
	end)
end

function Audio.start()
	if started then
		return
	end
	started = true
	root = Instance.new("Folder")
	root.Name = "SOLD_Audio"
	root.Parent = SoundService
	local sfxG, musicG, ambG = group("Sfx"), group("Music"), group("Ambience")

	-- one template per sfx; plays clone it
	local list, defs = {}, {}
	for name, def in Sounds.Sfx do
		local s = makeSound(def, sfxG, root)
		s.Name = name
		templates[name] = s
		table.insert(list, s)
		table.insert(defs, def)
	end
	preload(list, defs)

	-- ambience
	local amb = makeSound(Sounds.Ambience, ambG, root)
	amb.Name = "Ambience"
	amb.Looped = true
	amb:Play()

	-- music: two decks, crossfade between tracks
	local tracks = Sounds.Music
	local decks = { makeSound(tracks[1], musicG, root), makeSound(tracks[1], musicG, root) }
	decks[1].Name, decks[2].Name = "MusicA", "MusicB"
	local idx = math.random(1, #tracks)
	local cur = 1
	local FADE = 3

	local function startTrack(deck: Sound, def: Sounds.Sound)
		deck.SoundId = def.Id
		deck.Volume = 0
		deck.TimePosition = 0
		deck:Play()
		TweenService:Create(deck, TweenInfo.new(FADE), { Volume = def.Volume }):Play()
	end
	startTrack(decks[cur], tracks[idx])

	task.spawn(function()
		local trackStart = os.clock()
		while true do
			task.wait(0.25)
			-- music group volume: muted > ducked > normal
			local target = if musicMuted then 0 elseif os.clock() < duckUntil then 0.3 else 1
			if math.abs(musicG.Volume - target) > 0.01 then
				musicG.Volume += (target - musicG.Volume) * 0.35
			end
			-- crossfade near the end (or if a track never loaded within 10 s)
			local d = decks[cur]
			local len = d.TimeLength
			local stuck = not d.IsLoaded and os.clock() - trackStart > 10
			if stuck or (len > 0 and len - d.TimePosition < FADE) then
				local old = d
				TweenService:Create(old, TweenInfo.new(FADE), { Volume = 0 }):Play()
				task.delay(FADE, function()
					if old ~= decks[cur] then
						old:Stop()
					end
				end)
				cur = 3 - cur
				idx = idx % #tracks + 1
				startTrack(decks[cur], tracks[idx])
				trackStart = os.clock()
			end
		end
	end)
end

local function cloneOf(name: string): (Sound?, Sounds.Sound?)
	local t = templates[name]
	if not t then
		return nil, nil
	end
	return t:Clone(), Sounds.Sfx[name]
end

local function finish(s: Sound, def: Sounds.Sound, holder: Instance?)
	local life = def.MaxDuration or (def.Len / (def.Pitch or 1)) + 0.5
	if def.MaxDuration then
		task.delay(def.MaxDuration - 0.8, function()
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(0.8), { Volume = 0 }):Play()
			end
		end)
	end
	task.delay(math.max(life, 1), function()
		(holder or s):Destroy()
	end)
end

export type PlayOpts = { pitch: number?, volume: number? }

-- 2D one-shot.
function Audio.play(name: string, opts: PlayOpts?)
	if not started then
		return
	end
	local s, def = cloneOf(name)
	if not s or not def then
		return
	end
	if opts then
		s.PlaybackSpeed *= opts.pitch or 1
		s.Volume *= opts.volume or 1
	end
	s.Parent = root
	s:Play()
	finish(s, def)
end

-- Positional one-shot at a world position or on a part.
function Audio.playAt(name: string, where: Vector3 | BasePart, opts: PlayOpts?)
	if not started then
		return
	end
	local s, def = cloneOf(name)
	if not s or not def then
		return
	end
	if opts then
		s.PlaybackSpeed *= opts.pitch or 1
		s.Volume *= opts.volume or 1
	end
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 220
	local att = Instance.new("Attachment")
	att.Name = "SOLD_Sfx_" .. name
	if typeof(where) == "Vector3" then
		att.WorldPosition = where :: Vector3
		att.Parent = workspace.Terrain
	else
		att.Parent = where :: BasePart
	end
	s.Parent = att
	s:Play()
	finish(s, def, att)
end

-- Lower the music for `seconds` (overlapping calls extend it).
function Audio.duck(seconds: number)
	duckUntil = math.max(duckUntil, os.clock() + seconds)
end

function Audio.setMusicMuted(muted: boolean)
	musicMuted = muted
	MuteChanged:Fire(muted)
end

function Audio.toggleMusic(): boolean
	Audio.setMusicMuted(not musicMuted)
	return musicMuted
end

function Audio.isMusicMuted(): boolean
	return musicMuted
end

return Audio
