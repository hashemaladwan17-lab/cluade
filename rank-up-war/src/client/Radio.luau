--!strict
-- What comes over the radio, spoken. Roblox makes only so many spoken lines a minute for a whole game, so a line that was
-- made once is kept, no line has a name in it, and when there are too many the less important ones are only text.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.War.Config)
local Options = require(script.Parent.Options)

local me = Players.LocalPlayer
local Radio = {}
type Line = { Text: string, Voice: string, Rank: number, Since: number }
local waiting: { Line } = {}
local made: { { Key: string, Voice: any } } = {} -- the last ones used at the end
local asked: { number } = {} -- when the last ones were made
local broken = 0 -- until when not to ask again: no connection, or too many already

-- a small speaker: no lows, no highs, and a little too loud
local chain = Instance.new("Folder")
chain.Name = "Radio"
local function unit(class: string, props: { [string]: any }): any
	local i: any = Instance.new(class :: any)
	for k, v in props do
		i[k] = v
	end
	i.Parent = chain
	return i
end
local function wire(from: Instance, to: Instance)
	unit("Wire", { SourceInstance = from, TargetInstance = to })
end
local low = unit("AudioFilter", { FilterType = Enum.AudioFilterType.Highpass24dB, Frequency = 420, Q = 0.8 })
local high = unit("AudioFilter", { FilterType = Enum.AudioFilterType.Lowpass24dB, Frequency = 2900, Q = 0.9 })
local drive = unit("AudioDistortion", { Level = 0.45 })
local volume = unit("AudioFader", { Volume = 0 })
wire(low, high)
wire(high, drive)
wire(drive, volume)
wire(volume, unit("AudioDeviceOutput", {}))
-- rain through that speaker is what an open channel sounds like
local hiss = unit("AudioPlayer", { Asset = Config.Sounds.Rain.Id, Looping = true, Volume = 0.25 })
wire(hiss, low)
chain.Parent = SoundService

local function make(line: Line): any
	local key = line.Voice .. line.Text
	for i, m in made do
		if m.Key == key then
			table.insert(made, table.remove(made, i) :: any)
			return m.Voice
		end
	end
	local now = os.clock()
	while asked[1] and now - asked[1] > 60 do
		table.remove(asked, 1)
	end
	if now < broken or #asked >= Config.Radio.Minute - (if line.Rank < 3 then 1 else 0) then -- one is left for what matters most
		return nil
	end
	table.insert(asked, now)
	local voice = unit("AudioTextToSpeech", { Text = line.Text, VoiceId = line.Voice, Speed = 1.12, Volume = 1.4 })
	local ok, status = pcall(voice.LoadAsync, voice)
	if not ok or status ~= Enum.AssetFetchStatus.Success then
		broken = os.clock() + 45
		voice:Destroy()
		return nil
	end
	wire(voice, low)
	table.insert(made, { Key = key, Voice = voice })
	if #made > Config.Radio.Keep then
		(table.remove(made, 1) :: any).Voice:Destroy()
	end
	return voice
end

local talking = false
local function talk()
	talking = true
	while #waiting > 0 do
		local line = table.remove(waiting, 1) :: Line
		if os.clock() - line.Since > Config.Radio.Stale then
			continue
		end
		local voice = make(line)
		if voice then
			volume.Volume = Options.get("Radio")
			hiss:Play()
			task.wait(0.16)
			voice.TimePosition = 0
			voice:Play()
			local ends = os.clock() + math.clamp(voice.TimeLength, 0.5, 14) + 0.1
			repeat
				task.wait(0.05)
			until os.clock() > ends
			task.wait(0.12)
			hiss:Stop()
			task.wait(0.35)
		end
	end
	talking = false
end

-- voice: into Config.Radio.Voices. rank: 3 what everybody has to hear, 2 news, 1 what a squadmate says.
function Radio.say(text: string, voice: string, rank: number)
	if Options.get("Radio") <= 0 then
		return
	end
	for _, l in waiting do
		if l.Text == text then
			return
		end
	end
	local line = { Text = text, Voice = Config.Radio.Voices[voice], Rank = rank, Since = os.clock() }
	local at = #waiting + 1
	while at > 1 and waiting[at - 1].Rank < rank do
		at -= 1
	end
	table.insert(waiting, at, line)
	if #waiting > 3 then
		table.remove(waiting)
	end
	if not talking then
		task.spawn(talk)
	end
end

-- Headquarters of your army.
function Radio.base(text: string, rank: number)
	local side = me:GetAttribute("Side")
	if side == "Red" or side == "Blue" then
		Radio.say(text, side, rank)
	end
end
-- A man in your army, always with the same voice.
function Radio.mate(name: string, text: string)
	local n = 0
	for i = 1, #name do
		n += name:byte(i)
	end
	Radio.say(text, "Mate" .. n % Config.Radio.Mates + 1, 1)
end

return Radio
