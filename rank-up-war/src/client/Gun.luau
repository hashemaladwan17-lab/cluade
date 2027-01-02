--!strict
-- The gun in your hands: arms, sights, recoil, reloads, and the trigger.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Arms = require(ReplicatedStorage.War.Arms)
local Config = require(ReplicatedStorage.War.Config)
local Gait = require(ReplicatedStorage.War.Gait)
local Guns = require(ReplicatedStorage.War.Guns)
local Hands = require(ReplicatedStorage.War.Hands)
local Pose = require(ReplicatedStorage.War.Pose)
local Rules = require(ReplicatedStorage.War.Rules)
local Options = require(script.Parent.Options)
local Touch = require(script.Parent.Touch)
local World = require(script.Parent.World)

local me = Players.LocalPlayer
local field = workspace:WaitForChild("Soldiers")
local combat = ReplicatedStorage:WaitForChild("WarNet"):WaitForChild("Combat") :: RemoteEvent
local V, CF, rad = Vector3.new, CFrame.new, math.rad

local Gun = {
	Alive = false,
	Slot = 1,
	Slots = {} :: { { Id: string, Code: string, Mag: number, Spare: number } }, -- Code: see Rules.weapon
	Frags = 0,
	Bandages = 0,
	Gadget = 0,
	Flying = nil :: string?, -- "Drone" or a kind of vehicle: the camera and controls are there, not here
	Quiet = true, -- nothing fired or thrown since deploying: spawn protection still holds
	Fighter = "Rifle",
	Kit = "Drone", -- the gadget, into Config.Gadgets
	Choosing = false, -- the wheel of calls is open: the mouse picks there
	Reading = false, -- a page of the menu is open over the field: no key does anything else
	mark = nil :: ((boolean) -> ())?, -- what the mark key does, see Squad
	more = (function() end) :: (boolean) -> (), -- opens the wheel with what a gamepad or touch screen has no key for, see Squad
	settings = (function() end) :: () -> (), -- opens that page, see Menu
	hit = (function() end) :: (RaycastResult) -> (), -- told of everything your own rounds hit, see Base
	Stamina = 1,
	Aim = 0, -- 0 hip .. 1 sights
	Scoped = false,
	Dot = false, -- looking through a sight with a lit dot: the Hud draws it
	Beam = nil :: { From: Vector3, Dir: Vector3 }?, -- of your laser, while it is on
	Busy = nil :: { Kind: string, From: number, To: number, Empty: boolean?, Shells: number?, Heard: number? }?,
}
local held = { Fire = false, Aim = false, Sprint = false, Left = false, Right = false }
local moving = math.huge -- when you last moved, once sprinting was switched on by a press; it ends when you stop
local stance, stanceAt, leaning = "Stand", 0, 0 -- into Pose.Kinds, since when, and -1 left .. 1 right
local told = "" -- the last posture the server heard of
local rails: { [string]: boolean } = { Laser = true, Light = false } -- what is on, where the gun has one
local single: { [string]: boolean } = {} -- automatic guns switched to one round at a time
local nextShot, shotId, shotsFired, lastShot = 0, 0, 0, 0
local character: Model? = nil
local humanoid: Humanoid? = nil

----------------------------------------------------------------------------------------------------
-- Viewmodel: the gun plus this soldier's own two arms, placed by hand every frame
----------------------------------------------------------------------------------------------------
type Arm = { Upper: BasePart, Lower: BasePart, Hand: BasePart, Cuff: BasePart, More: { BasePart }, L1: number, L2: number, Sign: number }
type View = { Model: Model, Gun: Model, Grip: CFrame, Hold: CFrame, Fore: CFrame, Sight: CFrame, Optic: boolean, Muzzle: Attachment?, Arms: { Arm }, Mag: BasePart?, MagAt: CFrame, Works: Hands.Gun, Moves: { { Part: BasePart, At: CFrame } }, Shell: BasePart?, Lamp: Light?, Laser: Attachment? }
local view: View? = nil

local function pointOf(model: Model, name: string): CFrame?
	local a = model:FindFirstChild(name, true)
	return if a and a:IsA("Attachment") then model:GetPivot():ToObjectSpace(CF(a.WorldPosition) * model:GetPivot().Rotation) else nil
end

local function joint(part: BasePart, name: string, fallback: number): Vector3
	local a = part:FindFirstChild(name)
	return if a and a:IsA("Attachment") then a.Position else V(0, part.Size.Y / 2 * fallback, 0)
end

local function dropView()
	if view then
		view.Model:Destroy()
		view = nil
	end
end

local function buildView()
	dropView()
	local slot, body = Gun.Slots[Gun.Slot], character
	local source = slot and Guns.model(slot.Code)
	if not (body and source) then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = "View"
	local gun = source:Clone()
	gun.Name = "Gun"
	local skin = Config.Skins[(me:GetAttribute("Skin") :: string?) or "Standard"]
	for _, p in gun:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			if skin and skin.Price ~= 0 then
				p.Color = p.Color:Lerp(skin.Tint, 0.55)
			end
		elseif p:IsA("JointInstance") or p:IsA("Constraint") or p:IsA("WeldConstraint") then
			p:Destroy()
		end
	end
	gun.Parent = holder

	-- sleeves: a Humanoid in the model is what makes shirts show on the arms
	local arms: { Arm } = {}
	local h = Instance.new("Humanoid")
	h.EvaluateStateMachine = false
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.Parent = holder
	for _, c in body:GetChildren() do
		if c:IsA("Shirt") or c:IsA("BodyColors") then
			c:Clone().Parent = holder
		end
	end
	for _, side in { "Right", "Left" } do
		local parts: { BasePart } = {}
		local whole = Instance.new("Model")
		for _, name in { "UpperArm", "LowerArm", "Hand" } do
			local p = body:FindFirstChild(side .. name)
			if p and p:IsA("BasePart") then
				local copy = p:Clone()
				for _, d in copy:GetDescendants() do
					if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") then
						d:Destroy()
					end
				end
				copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow = true, false, false, false, false
				copy.LocalTransparencyModifier = 0
				local cloth = copy:FindFirstChildWhichIsA("SurfaceAppearance")
				if name == "Hand" then -- dark gloves
					if cloth then
						cloth:Destroy()
					end
					copy.Color, copy.Material = (body:GetAttribute("Gloves") :: Color3?) or Color3.fromRGB(46, 43, 38), Enum.Material.SmoothPlastic
				elseif cloth then
					cloth.Color = cloth.Color:Lerp(Color3.new(), 0.53) -- darker this close to the eye
				end
				copy.Parent = whole
				table.insert(parts, copy)
			end
		end
		-- this close to the eye an arm looks swollen; all of it shrinks alike, so that the glove still fits the cuff
		whole:ScaleTo(0.86)
		for _, p in parts do
			p.Parent = holder
		end
		whole:Destroy()
		if #parts == 3 then
			local up, low = parts[1], parts[2]
			local more: { BasePart } = {}
			for _ = 1, if side == "Left" then 2 else 1 do -- a hand far out is beyond an arm's reach: more sleeve, so that its open end stays off the screen
				local sleeve = up:Clone()
				sleeve.Name = "Sleeve"
				sleeve.Parent = holder
				table.insert(more, sleeve)
			end
			local cuff = Instance.new("Part") -- of the glove: a bent wrist would open a gap between it and the sleeve
			cuff.Shape = Enum.PartType.Ball
			cuff.Size = Vector3.one * math.min(low.Size.X, low.Size.Z) * 0.96
			cuff.Anchored, cuff.CanCollide, cuff.CanQuery, cuff.CanTouch, cuff.CastShadow = true, false, false, false, false
			cuff.Color, cuff.Material = parts[3].Color, parts[3].Material
			cuff.Parent = holder
			table.insert(arms, {
				Upper = up,
				Lower = low,
				Hand = parts[3],
				Cuff = cuff,
				More = more,
				L1 = (joint(up, side .. "ShoulderRigAttachment", 0.8) - joint(up, side .. "ElbowRigAttachment", -1)).Magnitude,
				L2 = (joint(low, side .. "ElbowRigAttachment", 1) - joint(low, side .. "WristRigAttachment", -1)).Magnitude,
				Sign = if side == "Right" then 1 else -1,
			})
		end
	end
	local grip = pointOf(gun, "Grip") or CFrame.identity
	local muzzle = gun:FindFirstChild("Muzzle", true)
	local mag = gun:FindFirstChild("Mag", true)
	local magAt = if mag and mag:IsA("BasePart") then gun:GetPivot():ToObjectSpace(mag.CFrame) else CFrame.identity
	local fore = pointOf(gun, "Foregrip") or grip * CF(-0.1, 0.1, -1)
	local action = Config.Action[slot.Id]
	local moves = {}
	for _, p in gun:GetDescendants() do
		if p:IsA("BasePart") and table.find(action.Moves, p.Name) then
			table.insert(moves, { Part = p, At = gun:GetPivot():ToObjectSpace(p.CFrame) })
		end
	end
	local shell: Part? = nil
	if action.Shells then
		local s = Instance.new("Part")
		s.Name, s.Shape, s.Size, s.Color, s.Material = "Shell", Enum.PartType.Cylinder, V(0.24, 0.08, 0.08), Color3.fromRGB(122, 30, 24), Enum.Material.SmoothPlastic
		s.Anchored, s.CanCollide, s.CanQuery, s.CanTouch, s.CastShadow = true, false, false, false, false
		s.Transparency = 1
		s.Parent = holder
		shell = s
	end
	view = {
		Model = holder,
		Gun = gun,
		Grip = grip,
		Hold = if slot.Id == "Shotgun" then grip * CF(0.03, -0.1, 0.02) else grip, -- under the neck of its stock
		Fore = fore,
		Sight = pointOf(gun, "Sight") or grip * CF(0, 0.6, 0),
		Optic = Gun.weapon().Parts.Optic == "RedDot" or Gun.weapon().Parts.Optic == "Holo",
		Muzzle = if muzzle and muzzle:IsA("Attachment") then muzzle else nil,
		Arms = arms,
		Mag = if mag and mag:IsA("BasePart") then mag else nil,
		MagAt = magAt,
		Works = Hands.gun(action, fore.Position, if mag then magAt.Position else nil),
		Moves = moves,
		Shell = shell,
		Lamp = gun:FindFirstChild("Lamp", true) :: Light?,
		Laser = gun:FindFirstChild("LaserPoint", true) :: Attachment?,
	}
	holder.Parent = workspace.CurrentCamera
	Gun.rails()
end

-- What one of your hands says at the moment, see Pose.Signs, and how far it is up for it.
local saying, raised = "", 0

-- clasp: how the left hand closes: "Pistol" round the right one, "Grip" round an upright grip; else it carries the
-- fore-end from below. over: 0 to 1, how much it lies on top of what it holds, as on a bolt
local function bendArm(arm: Arm, shoulder: Vector3, hold: Vector3, aim: CFrame, cam: CFrame, clasp: string?, over: number)
	local right = arm.Sign > 0
	local side = if right then "Right" else "Left"
	local pole = cam:VectorToWorldSpace(V(arm.Sign * 0.75, -1, 0.1))
	local wrist = joint(arm.Hand, side .. "WristRigAttachment", 1)
	-- the right hand gives way toward the forearm, or the back of the glove stands off the wrist
	local point = if right then (aim.LookVector + (hold - shoulder).Unit * 1.5).Unit else aim:VectorToWorldSpace(V(0.3, 0.3, -1)).Unit
	-- the palm, not the wrist, belongs on the hold
	local hand = hold - point * wrist.Magnitude * 0.85 - aim:VectorToWorldSpace(if right then V(-0.05, 0.06, 0) elseif clasp == "Pistol" then V(arm.Hand.Size.X * 0.4, 0.1, 0.06) elseif clasp then V(0.05, 0.06, 0) else V(0, arm.Hand.Size.Z * 0.35, 0))
	local back = if right or clasp then -aim.UpVector else aim.RightVector -- right palm inward, left palm up
	if over > 0.01 then
		hand += aim:VectorToWorldSpace(if right then V(0.03, 0.05, 0) else V(-0.08, arm.Hand.Size.Z * 0.35, 0)) * over
		back = back:Lerp(aim:VectorToWorldSpace(if right then V(0.6, -0.5, 0) else V(-0.3, -1, 0)), over).Unit
	end
	local sign = Pose.Signs[saying]
	if sign and sign.Arm == side and raised > 0.01 then -- from the gun to a sign, or back, as World has it for everybody else
		local at = os.clock() * 7
		hand = hand:Lerp(cam * (sign.Own + V(math.cos(at), 0, math.sin(at)) * sign.Round), raised)
		point, back = point:Lerp(cam:VectorToWorldSpace(sign.Way), raised).Unit, back:Lerp(cam:VectorToWorldSpace(sign.Edge), raised).Unit
		pole = pole:Lerp(cam:VectorToWorldSpace(sign.Elbow - V(0, 0.6, 0)), raised)
	end
	local elbow, from = Arms.bend(shoulder, hand, arm.L1, arm.L2, pole)
	local fore = (hand - elbow).Unit
	local top, bottom, along = joint(arm.Upper, side .. "ShoulderRigAttachment", 0.8), joint(arm.Upper, side .. "ElbowRigAttachment", -1), (elbow - from).Unit
	arm.Upper.CFrame = Arms.lay(top, bottom, from, along, pole)
	for i, sleeve in arm.More do
		sleeve.CFrame = Arms.lay(top, bottom, from - along * arm.L1 * 0.85 * i, along, pole)
	end
	arm.Lower.CFrame = Arms.lay(joint(arm.Lower, side .. "ElbowRigAttachment", 1), joint(arm.Lower, side .. "WristRigAttachment", -1), elbow, fore, back)
	arm.Hand.CFrame = Arms.lay(wrist, Vector3.zero, hand, point, back)
	arm.Cuff.CFrame = CF(hand)
end

----------------------------------------------------------------------------------------------------
-- Trigger, reload, swap, kit
----------------------------------------------------------------------------------------------------
local push, debt = Vector2.zero, Vector2.zero -- recoil still to apply / to settle back
local kick, kickVel = 0, 0 -- the gun shoving into the shoulder

local function busy(kind: string, seconds: number)
	Gun.Busy = { Kind = kind, From = os.clock(), To = os.clock() + seconds }
end
function Gun.weapon(): any
	local slot = Gun.Slots[Gun.Slot]
	return slot and Rules.weapon(Config, slot.Code)
end

function Gun.body(): Model?
	return character
end
function Gun.auto(): boolean
	local slot, w = Gun.Slots[Gun.Slot], Gun.weapon()
	return w ~= nil and w.Auto and not single[slot.Id]
end
local function stand(kind: string)
	if kind ~= stance then
		if (kind == "Prone" or stance == "Prone") and not Gun.Busy then
			busy("Stance", 0.55) -- both hands are needed to get down or up
		end
		stance, stanceAt = kind, os.clock()
	end
end

-- The wounded teammate a medic is looking at, close enough to treat.
function Gun.patient(): Model?
	local cam, slot = workspace.CurrentCamera, Gun.Slots[1]
	if not (Gun.Alive and cam and slot and Config.Fighters[Gun.Fighter].Heals and Gun.Bandages > 0) then
		return nil
	end
	for _, m in field:GetChildren() do
		local h, torso = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("UpperTorso") :: BasePart?
		if m ~= character and m:GetAttribute("Team") == World.side() and h and torso and h.Health > 0 and h.Health < Config.Health.Max - 5 then
			local to = torso.Position - cam.CFrame.Position
			if to.Magnitude < Config.Treat.Reach and to.Unit:Dot(cam.CFrame.LookVector) > 0.85 then
				return m :: Model
			end
		end
	end
	return nil
end

local function reload()
	local slot, w = Gun.Slots[Gun.Slot], Gun.weapon()
	if not (Gun.Alive and slot) or Gun.Busy or slot.Mag >= w.Mag or slot.Spare <= 0 then
		return
	end
	busy("Reload", w.Reload)
	combat:FireServer("Reload")
	if Config.Sounds.MagOut.Id == "" then
		World.sound("Reload", nil, 1)
	end
	local index, b = Gun.Slot, Gun.Busy :: any
	b.Empty, b.Shells, b.Heard = slot.Mag == 0, math.min(w.Mag - slot.Mag, slot.Spare), 0
	task.delay(w.Reload, function()
		if Gun.Alive and Gun.Slot == index and Gun.Busy == b then
			local take = math.min(w.Mag - slot.Mag, slot.Spare)
			slot.Mag += take
			slot.Spare -= take
			Gun.Busy = nil
		end
	end)
end

local function swap(index: number)
	if not Gun.Alive or Gun.Flying or index == Gun.Slot or not Gun.Slots[index] then
		return
	end
	Gun.Slot, lastShot = index, 0
	busy("Swap", 0.45)
	combat:FireServer("Swap", index)
	buildView()
end

-- With a bipod and lying still the ground takes most of the recoil.
local function rested(w: any, speed: number): number
	return if w.Parts.Grip == "Bipod" and stance == "Prone" and speed < 1 then Config.Parts.Bipod.Steady else 1
end

local function shoot()
	local cam, w, slot = workspace.CurrentCamera, Gun.weapon(), Gun.Slots[Gun.Slot]
	local body, root = character, humanoid and humanoid.RootPart
	if not (cam and w and body and root) then
		return
	end
	slot.Mag -= 1
	Gun.Quiet = false
	shotId += 1
	shotsFired += 1
	lastShot = os.clock()
	local speed = Vector2.new(root.AssemblyLinearVelocity.X, root.AssemblyLinearVelocity.Z).Magnitude
	local hip = if w.Parts.Laser == "Laser" and not rails.Laser then w.Spread / Config.Parts.Laser.Spread else w.Spread
	local cone = (hip + (w.AimSpread - hip) * Gun.Aim) * (1 + speed / 30) * Pose.Kinds[stance].Steady * (1 + 0.35 * World.Pressed)
	local origin = cam.CFrame.Position
	local dirs = {}
	for i = 1, w.Pellets do
		local r, a = rad(cone / 2) * math.sqrt(math.random()), math.random() * math.pi * 2
		dirs[i] = (cam.CFrame.Rotation * CFrame.Angles(r * math.sin(a), r * math.cos(a), 0)).LookVector.Unit
	end
	combat:FireServer("Fire", shotId, origin, dirs)
	local muzzle = view and view.Muzzle
	-- the flash and smoke stay at the muzzle, below the line of sight; a scope hides the gun, so there it is a guess
	local from = if muzzle and not Gun.Scoped then muzzle.WorldPosition else origin + cam.CFrame.LookVector * 3 - cam.CFrame.UpVector * 0.9
	World.report(w)
	World.flash(from, cam.CFrame.LookVector, true, w.Flash)
	local id = shotId
	for i, d in dirs do
		World.round(origin, d, w, body, from, shotsFired % 4 == 0, function(hit)
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			while model and model:GetAttribute("Team") == nil do
				model = model:FindFirstAncestorOfClass("Model")
			end
			if model and model:GetAttribute("Team") ~= World.side() then
				combat:FireServer("Hit", id, i, { Part = hit.Instance, At = hit.Position })
			end
			Gun.hit(hit)
		end)
	end
	local steady = (1 - Config.Aim.Steady * Gun.Aim) * Pose.Kinds[stance].Steady * rested(w, speed)
	push += Vector2.new((math.random() - 0.5) * 2 * w.Drift, w.Kick) * steady
	kickVel += 3.4 + w.Kick
end

local function tryFire()
	local slot, w = Gun.Slots[Gun.Slot], Gun.weapon()
	if not (Gun.Alive and slot) or Gun.Busy or os.clock() < nextShot then
		return
	end
	if slot.Mag <= 0 then
		held.Fire = false
		World.sound("Click", nil, 0.8)
		reload()
		return
	end
	nextShot = math.max(nextShot + 60 / w.Rpm, os.clock() - 0.02 + 60 / w.Rpm)
	shoot()
	if not Gun.auto() then
		held.Fire = false
	end
end

local controls: { [string]: (boolean, InputObject?) -> () } = {
	Fire = function(down)
		held.Fire = down
		if down then
			tryFire()
		end
	end,
	Aim = function(down, input)
		if not Options.presses("AimKey", input) then
			held.Aim = down
		elseif down then
			held.Aim = not held.Aim
		end
	end,
	Sprint = function(down, input)
		if not Options.presses("RunKey", input) then
			held.Sprint, moving = down, math.huge
		elseif down then
			held.Sprint, moving = not held.Sprint, os.clock()
			held.Aim = held.Aim and not held.Sprint
		end
	end,
	Crouch = function(down, input)
		if down and Gun.Alive then
			-- without a keyboard this one button goes all the way down and up again
			local cycles = input ~= nil and input.UserInputType ~= Enum.UserInputType.Keyboard
			stand(if stance == "Stand" then "Crouch" elseif stance == "Crouch" then (if cycles then "Prone" else "Stand") else (if cycles then "Stand" else "Crouch"))
		end
	end,
	Prone = function(down)
		if down and Gun.Alive then
			stand(if stance == "Prone" then "Stand" else "Prone")
		end
	end,
	LeanLeft = function(down)
		held.Left = down
	end,
	LeanRight = function(down)
		held.Right = down
	end,
	Mode = function(down)
		local w = Gun.weapon()
		if down and Gun.Alive and w and w.Auto and not Gun.Busy then
			local id = Gun.Slots[Gun.Slot].Id
			single[id] = not single[id]
			held.Fire = false
			World.sound("Switch", nil, 1)
		end
	end,
	Inspect = function(down)
		if down and Gun.Alive and not Gun.Busy and Gun.Aim == 0 then
			busy("Inspect", 3.6)
			World.sound("Handling", nil, 1)
		end
	end,
	Reload = function(down)
		if down then
			reload()
		end
	end,
	Swap = function(down)
		if down then
			swap(3 - Gun.Slot)
		end
	end,
	Frag = function(down)
		local cam = workspace.CurrentCamera
		if down and cam and Gun.Alive and Gun.Frags > 0 and not Gun.Busy then
			Gun.Frags -= 1
			Gun.Quiet = false
			busy("Frag", 0.8)
			combat:FireServer("Frag", cam.CFrame.LookVector.Unit)
		end
	end,
	Bandage = function(down)
		local mate = if down and not Gun.Busy then Gun.patient() else nil
		if down and Gun.Alive and humanoid and Gun.Bandages > 0 and (mate or humanoid.Health < Config.Health.Max) and not Gun.Busy then
			local time = if mate then Config.Treat.Time else Config.Health.BandageTime
			busy("Bandage", time)
			combat:FireServer("Bandage", mate)
			local b = Gun.Busy
			task.delay(time, function()
				if Gun.Alive and Gun.Busy == b then
					Gun.Bandages -= 1
				end
			end)
		end
	end,
}
function controls.Gadget(down)
	local cam, slot = workspace.CurrentCamera, Gun.Slots[1]
	if down and cam and slot and Gun.Alive and not Gun.Busy and Gun.Gadget > 0 then
		Gun.Quiet = false
		combat:FireServer("Gadget", cam.CFrame.LookVector.Unit)
	end
end
function controls.Mark(down)
	if Gun.mark then
		Gun.mark(down)
	end
end
function controls.More(down)
	Gun.more(down)
end
function controls.Salute(down)
	if down and not Gun.Busy and Gun.Aim == 0 then
		combat:FireServer("Sign", "Salute")
	end
end
local K = Enum.KeyCode
local KEYS: { [string]: { any } } = {
	Fire = { Enum.UserInputType.MouseButton1, K.ButtonR2 },
	Aim = { Enum.UserInputType.MouseButton2, K.ButtonL2 },
	Sprint = { K.LeftShift, K.ButtonL3 },
	Crouch = { K.C, K.LeftControl, K.ButtonB },
	Prone = { K.Z },
	LeanLeft = { K.Q },
	LeanRight = { K.E },
	Mode = { K.B },
	Inspect = { K.I },
	Reload = { K.R, K.ButtonX },
	Swap = { K.X, K.ButtonY },
	Frag = { K.G, K.ButtonR1 },
	Bandage = { K.H, K.DPadUp },
	Gadget = { K.T, K.DPadLeft },
	Mark = { K.V, K.DPadRight, Enum.UserInputType.MouseButton3 },
	Salute = { K.N },
	More = { K.ButtonL1 },
}
local function use(name: string, down: boolean, input: InputObject)
	if down and Gun.Busy and Gun.Busy.Kind == "Inspect" then
		Gun.Busy = nil -- never in the way of anything that matters
	end
	if not (down and (Gun.Reading or Gun.Choosing and (name == "Fire" or name == "Aim"))) then
		controls[name](down, input)
	end
end
local function left(text: string, n: number): (string, string?) -- what a button says that uses something up
	return text .. "\n" .. n, if n <= 0 then "none" else nil
end
local THUMB: { Touch.Button } = {}
for name, b in {
	Fire = { At = "Fire", Text = "FIRE" },
	Aim = { At = "Aim", Text = "AIM", Now = function()
		return "AIM", if held.Aim then "on" else nil
	end },
	Sprint = { At = "Run", Text = "RUN", Now = function()
		return "RUN", if held.Sprint then "on" else nil
	end },
	Crouch = { At = "Crouch", Text = "CROUCH", Now = function()
		return if stance == "Stand" then "CROUCH" elseif stance == "Crouch" then "LIE\nDOWN" else "STAND\nUP"
	end },
	Reload = { At = "Reload", Text = "RELOAD" },
	Swap = { At = "Swap", Text = "SWAP\nGUN" },
	Frag = { At = "Frag", Text = "", Now = function()
		return left("GRENADE", Gun.Frags)
	end },
	Bandage = { At = "Bandage", Text = "", Now = function()
		return left("BANDAGE", Gun.Bandages)
	end },
	Gadget = { At = "Gadget", Text = "", Now = function()
		return left(string.upper(Config.Gadgets[Gun.Kit].Name):gsub(" ", "\n"), Gun.Gadget)
	end },
	Mark = { At = "Mark", Text = "MARK" },
	More = { At = "More", Text = "MORE" },
} :: { [string]: any } do
	b.Do = function(down: boolean, input: InputObject)
		use(name, down, input)
	end
	table.insert(THUMB, b)
end
local function bind(on: boolean)
	for name, keys in KEYS do
		if on then
			ContextActionService:BindActionAtPriority("War" .. name, function(_, state, input)
				use(name, state == Enum.UserInputState.Begin, input)
				return if name == "Aim" or name == "Fire" then Enum.ContextActionResult.Pass else Enum.ContextActionResult.Sink
			end, false, 2000, table.unpack(keys))
		else
			ContextActionService:UnbindAction("War" .. name)
		end
	end
	if on then
		Touch.set(THUMB)
	else
		Touch.clear()
	end
end
UserInputService.InputBegan:Connect(function(input, taken)
	local n = input.KeyCode.Value - K.One.Value + 1
	if taken or not Gun.Alive or Gun.Flying or Gun.Reading then
		return
	elseif n >= 1 and n <= 5 and Gun.Busy and Gun.Busy.Kind == "Inspect" then
		Gun.Busy = nil
	end
	if n == 1 or n == 2 then
		swap(n)
	elseif n == 3 then
		controls.Frag(true)
	elseif n == 4 then
		controls.Bandage(true)
	elseif n == 5 then
		controls.Gadget(true)
	end
end)

----------------------------------------------------------------------------------------------------
-- Every frame
----------------------------------------------------------------------------------------------------
local walls = RaycastParams.new()
walls.FilterDescendantsInstances = { field, workspace:WaitForChild("Vehicles") }
walls.IgnoreWater = true
local stuck, lookedAt = 1, 0
-- Thumbs are coarse, so the view turns slower while an enemy you can see is by the aim point. It never turns by itself.
local function sticky(): number
	if os.clock() - lookedAt > 0.05 then
		stuck, lookedAt = 1, os.clock()
		local eye = (workspace.CurrentCamera :: Camera).CFrame
		for _, m in field:GetChildren() do
			local torso, h = m:FindFirstChild("UpperTorso"), m:FindFirstChildOfClass("Humanoid")
			if torso and torso:IsA("BasePart") and h and h.Health > 0 and m:GetAttribute("Team") ~= World.side() then
				local slow = Rules.sticky(eye:PointToObjectSpace(torso.Position))
				if slow < stuck and not workspace:Raycast(eye.Position, torso.Position - eye.Position, walls) then
					stuck = slow
				end
			end
		end
	end
	return stuck
end
local climb: { From: Vector3, To: Vector3, At: number }? = nil
local leapt = 0 -- your last jump; the key repeats while it is down, and the next try would measure the wall from up in the air

-- Where you would stand on the wall in front of you, if it is low enough and there is room.
local function ledge(h: Humanoid, root: BasePart): Vector3?
	local at, ahead = root.Position, (root.CFrame.LookVector * V(1, 0, 1)).Unit
	local stand = h.HipHeight + root.Size.Y / 2
	local face = workspace:Raycast(at + V(0, Config.Climb.Low - stand, 0), ahead * 3, walls)
	if not face or math.abs(face.Normal.Y) > 0.4 then
		return nil
	end
	local over = V(face.Position.X, at.Y + Config.Climb.High - stand + 0.5, face.Position.Z) + ahead * 0.5
	local top = workspace:Raycast(over, V(0, Config.Climb.Low - Config.Climb.High, 0), walls)
	if not top or top.Normal.Y < 0.7 then
		return nil
	end
	local to = V(top.Position.X, top.Position.Y + stand + 0.1, top.Position.Z)
	local up = V(at.X, to.Y, at.Z)
	if workspace:Spherecast(at, 0.7, up - at + V(0, 1.4, 0), walls) or workspace:Spherecast(up, 0.7, to - up, walls) or workspace:Raycast(to, V(0, 2, 0), walls) then
		return nil
	end
	return to
end

UserInputService.JumpRequest:Connect(function()
	local h = humanoid
	local root = h and h.RootPart
	if not (Gun.Alive and h and root) or Gun.Flying or climb then
		return
	elseif stance ~= "Stand" then
		stand("Stand") -- up first; the next press jumps
	elseif h.FloorMaterial ~= Enum.Material.Air and os.clock() - leapt > 0.35 then
		local to = ledge(h, root)
		if to then
			climb = { From = root.Position, To = to, At = os.clock() }
			h.JumpHeight = 0
			if not Gun.Busy then
				busy("Climb", Config.Climb.Time)
			end
			World.sound("Gear", nil, 1)
		else
			leapt = os.clock()
		end
	end
end)

local sway, bob, sprinting, breath, focus = Vector2.zero, 0, 0, 0, 0
local strode, jumpHeight = 0, 0 -- studs since your last step
local astray = 0 -- how far the laser has left the middle of the screen, 0 to 1
local showLeft, showRight = 0, 0 -- turning the gun over to look at it
local lastLook = CFrame.identity
local sent, sentAt = 0, 0

local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

local function update(dt: number)
	local cam, w, h = workspace.CurrentCamera, Gun.weapon(), humanoid
	local root = h and h.RootPart
	if not (cam and Gun.Alive and h and w and root) then
		return
	end
	if Gun.Flying then
		if view then
			view.Model.Parent = nil
		end
		h.WalkSpeed = 0
		return
	end
	if Gun.Busy and os.clock() >= Gun.Busy.To + 0.1 then
		Gun.Busy = nil
	elseif Gun.Busy and Gun.Busy.Kind ~= "Reload" and os.clock() >= Gun.Busy.To then
		Gun.Busy = nil
	end
	if held.Fire and Gun.auto() then
		tryFire()
	end

	-- legs
	local vel = root.AssemblyLinearVelocity
	local speed = Vector2.new(vel.X, vel.Z).Magnitude
	local wants = held.Sprint and h.MoveDirection:Dot(cam.CFrame.LookVector * V(1, 0, 1)) > 0.3 and not held.Fire and not held.Aim and Gun.Stamina > 0.02
	if wants and stance ~= "Stand" then
		stand("Stand")
	elseif speed > 1 then
		moving = math.max(moving, os.clock())
	elseif os.clock() - moving > 0.8 then
		held.Sprint, moving = false, math.huge
	end
	local wades = World.wet(root.Position)
	if wades and stance == "Prone" then
		stand("Crouch")
	end
	h.JumpHeight = if stance == "Stand" and not climb and os.clock() - stanceAt > 0.4 then jumpHeight else 0
	local c = climb
	if c then -- pull yourself up, then over
		local t = (os.clock() - c.At) / Config.Climb.Time
		local up, on = ease(math.clamp(t / 0.7, 0, 1)), ease(math.clamp((t - 0.5) / 0.5, 0, 1))
		root.CFrame = root.CFrame.Rotation + V(c.From.X + (c.To.X - c.From.X) * on, c.From.Y + (c.To.Y - c.From.Y) * up, c.From.Z + (c.To.Z - c.From.Z) * on)
		root.AssemblyLinearVelocity = if t < 1 then Vector3.zero else (c.To - c.From) * V(1, 0, 1) * 2
		if t >= 1 then
			climb = nil
		end
	end

	-- lean, as far as a wall beside you allows
	local kind = Pose.Kinds[stance]
	local to = if wants or stance == "Prone" then 0 else (if held.Right then 1 else 0) - (if held.Left then 1 else 0)
	local room = 1
	if to ~= 0 then
		local wall = workspace:Raycast(root.CFrame * V(0, 1.4 - kind.Eye, 0), root.CFrame.RightVector * to * (Pose.Lean + 0.7), walls)
		room = if wall then math.max(0, wall.Distance - 0.7) / Pose.Lean else 1
	end
	leaning += (to * room - leaning) * math.min(1, dt * 9)
	if room < 0.5 then
		to = 0
	end
	if told ~= stance .. to then
		told = stance .. to
		combat:FireServer("Pose", stance, to)
	end
	if h.FloorMaterial ~= Enum.Material.Air and speed > 1.5 then
		strode += speed * dt
		if strode > Gait.stride(speed) then
			strode = 0
			World.step(root.Position, speed, kind.Quiet, true)
		end
	end
	if held.Sprint and Gun.Stamina <= 0.02 then
		held.Sprint = false
	end
	local holds = held.Sprint and held.Aim and Gun.Aim > 0.8
	focus += ((if holds then 1 else 0) - focus) * math.min(1, dt * 9)
	Gun.Stamina = math.clamp(Gun.Stamina + dt / Config.Move.Stamina * (if wants or holds then -1 else Config.Move.StaminaBack), 0, 1)
	h.WalkSpeed = (if wants then Config.Move.Run else Config.Move[if stance == "Stand" then "Walk" else stance]) * w.Weight * Config.Vests[((character :: Model):GetAttribute("Vest") :: string?) or "Standard"].Speed * (1 - 0.35 * Gun.Aim) * (if wades then Config.Move.Wade else 1)
	sprinting += ((if wants and speed > 4 then 1 else 0) - sprinting) * math.min(1, dt * 8)

	-- sights
	local canAim = held.Aim and not (Gun.Busy and Gun.Busy.Kind ~= "Swap") and sprinting < 0.4
	Gun.Aim = math.clamp(Gun.Aim + dt / w.AimTime * (if canAim then 1 else -1.3), 0, 1)
	local aim = ease(Gun.Aim)
	Gun.Scoped = w.AimFov < 30 and aim > 0.92
	Gun.Dot = view ~= nil and view.Optic and aim > 0.9
	local wide = Options.get("Fov")
	local fov = (wide + (w.AimFov - wide) * aim) * (1 - (1 - Config.Aim.Focus) * focus * aim)
	local zoom = Rules.lookSpeed(fov, wide)
	cam.FieldOfView = fov + sprinting * 3
	cam.CFrame = Options.turn(lastLook, cam.CFrame, fov, aim, sticky)

	-- recoil turns the camera itself, then you settle most of the way back
	local step = push * math.min(1, dt * 20)
	push -= step
	debt += step * 0.6
	local back = if os.clock() - lastShot > 0.09 then debt * math.min(1, dt * 6) else Vector2.zero
	debt -= back
	breath += dt
	-- the sights trace a small slow loop, no bigger on the screen through a scope than without one
	local press = World.Pressed
	local roam = Config.Aim.Breath * math.sqrt(zoom) * (1 + (1 - Gun.Stamina) * 1.5 + press * 2) * aim * (1 - focus * (1 - press * 0.5)) * kind.Steady ^ 2 * w.Breath * rested(w, speed)
	local drift = Vector2.new(math.sin(breath * 0.9) * 0.9, math.sin(breath * 1.7) * 0.9) * roam * dt
	local turn = step - back
	local look = cam.CFrame * CFrame.Angles(rad(turn.Y), rad(-turn.X), 0) * CFrame.Angles(rad(drift.Y), rad(drift.X), 0)
	if World.Shake > 0.01 then
		World.Shake *= math.exp(-dt * 4.5)
		local shake = World.Shake * Options.get("Shake")
		look *= CFrame.Angles(0, 0, rad((math.random() - 0.5) * shake * 5))
		look += V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * shake * 0.3
	end
	look *= CFrame.Angles(0, 0, -Pose.Roll * leaning * (1 - 0.4 * aim)) -- Roblox levels the camera again every frame
	cam.CFrame = look
	local eye = h.CameraOffset:Lerp(V(0, -kind.Eye + math.sin(bob * 2) * 0.05 * math.min(1, speed / 11), -0.25), math.min(1, dt * (if stance == "Prone" then 6 else 10)))
	h.CameraOffset = V(leaning * Pose.Lean, eye.Y, eye.Z) -- leaning is eased already

	local pitch = math.asin(math.clamp(look.LookVector.Y, -1, 1))
	if math.abs(pitch - sent) > 0.06 and os.clock() - sentAt > 0.12 then
		sent, sentAt = pitch, os.clock()
		combat:FireServer("Look", pitch)
	end

	-- gun
	local v = view
	if not v then
		return
	end
	v.Model.Parent = if Gun.Scoped then nil else cam :: any -- nothing of the gun shows through the scope
	kickVel += (-kick * 260 - kickVel * 24) * dt
	kick += kickVel * dt
	local rx, ry = lastLook:ToObjectSpace(look):ToOrientation()
	lastLook = look
	sway += (Vector2.new(math.clamp(ry / math.max(dt, 0.001), -5, 5), math.clamp(rx / math.max(dt, 0.001), -5, 5)) * 0.018 - sway) * math.min(1, dt * 9)
	bob += dt * speed * 0.62
	local swing = math.min(1, speed / 14) * (1 - aim * 0.85)
	local pistol = w.Class == "Sidearm"
	local grip = if pistol then "Pistol" elseif w.Parts.Grip == "Vertical" then "Grip" else nil

	local hip = CF(if pistol then 0.34 else 0.46, if pistol then -0.62 else -0.68, if pistol then -1.55 else -1.2) * CFrame.Angles(rad(1.5), rad(3), rad(-2)) * v.Grip:Inverse()
	local ads = CF(0, 0, if pistol then -1.7 elseif v.Optic then -0.85 else -1.2) * v.Sight:Inverse()
	local pose = hip:Lerp(ads, aim)
	pose = CF(math.cos(bob) * 0.035 * swing, -math.abs(math.sin(bob)) * 0.04 * swing + math.sin(breath * 1.4) * 0.006, 0) * pose
	pose = CFrame.Angles(-sway.Y * (1 - aim * 0.9), -sway.X * (1 - aim * 0.9), sway.X * 0.8 * (1 - aim * 0.7)) * pose
	-- looking the gun over: its left side, then its right, turned around the grip
	local seen = if Gun.Busy and Gun.Busy.Kind == "Inspect" then (os.clock() - Gun.Busy.From) / (Gun.Busy.To - Gun.Busy.From) else 1
	showLeft += ((if seen < 0.45 then 1 else 0) - showLeft) * math.min(1, dt * 7)
	showRight += ((if seen > 0.45 and seen < 0.88 then 1 else 0) - showRight) * math.min(1, dt * 7)
	if showLeft + showRight > 0.01 then
		pose = CF(-0.12 * (showLeft + showRight), 0.16 * (showLeft + showRight), -0.1 * showLeft) * pose * v.Grip * CFrame.Angles(rad(10) * showLeft - rad(6) * showRight, rad(-55) * showLeft + rad(35) * showRight, rad(-14) * showLeft + rad(50) * showRight) * v.Grip:Inverse()
	end
	pose = CF(0, kick * 0.02 * (1 - aim * 0.6), kick * 0.22) * CFrame.Angles(kick * 0.09 * (1 - aim * 0.7), 0, 0) * pose
	pose = CF(-0.1 * sprinting, -0.12 * sprinting, 0.1 * sprinting) * CFrame.Angles(-0.35 * sprinting, 0.75 * sprinting, 0.15 * sprinting) * pose
	local dip = 0
	local action = Config.Action[w.Id]
	local round = (os.clock() - lastShot) * w.Rpm / 60 -- 0 at the last shot, 1 when the next can go
	local works: Hands.Work? = if w.Works and round < 1 and not Gun.Busy then Hands.cycle(v.Works, round) else nil
	local bolt = if works then works.Bolt elseif w.Works then 0 elseif os.clock() - lastShot < 0.025 then (os.clock() - lastShot) / 0.025 else math.max(0, 1 - (os.clock() - lastShot - 0.025) / 0.065)
	if action.Locks and Gun.Slots[Gun.Slot].Mag == 0 and (not w.Works or round > 0.52) then
		bolt = 1
	end
	if works then
		pose = CF(works.Move * (1 - aim * 0.8)) * pose * CFrame.identity:Lerp(works.Turn, 1 - aim * 0.8)
	end
	if Gun.Busy then
		local b = Gun.Busy
		local t = math.clamp((os.clock() - b.From) / (b.To - b.From), 0, 1)
		if b.Kind == "Reload" then
			local now = Hands.reload(v.Works, t, b.Empty == true, b.Shells or 1)
			works, bolt = now, if b.Empty and action.Locks or action.Shells then now.Bolt else (if t > 0.72 and b.Empty then now.Bolt * math.clamp((t - 0.72) / 0.07, 0, 1) else 0)
			pose = CF(now.Move) * pose * now.Turn
			local heard = Hands.sounds(v.Works, b.Empty == true, b.Shells or 1)
			local next = heard[(b.Heard or 0) + 1]
			if next and t >= next[1] then
				b.Heard = (b.Heard or 0) + 1
				World.sound(next[2], nil, 0.96 + math.random() * 0.08)
			end
		elseif b.Kind == "Swap" then
			dip = 1 - ease(t)
		elseif b.Kind ~= "Inspect" then
			dip = math.sin(t * math.pi) * 1.1
		end
	end
	local sign = (character :: Model):GetAttribute("Sign") :: string?
	local says = sign ~= nil and Gun.Aim == 0 and not Gun.Busy and sprinting < 0.3
	saying, raised = if says then sign :: string else saying, raised + ((if says then 1 else 0) - raised) * math.min(1, dt * 9)
	if Pose.Signs[saying] and Pose.Signs[saying].Arm == "Right" then -- the left hand alone lets the gun sink
		dip = math.max(dip, 0.3 * raised)
	end
	pose = CF(0, -1.1 * dip, 0) * CFrame.Angles(-0.7 * dip, 0, 0) * pose
	local gunCf = look * pose
	v.Gun:PivotTo(gunCf)
	-- the laser is zeroed to where the rounds go; with the gun out of the shoulder it points where the gun does
	astray += ((if sprinting > 0.3 or (Gun.Busy and Gun.Busy.Kind ~= "Stance") then 1 else 0) - astray) * math.min(1, dt * 9)
	Gun.Beam = if v.Laser and rails.Laser then { From = v.Laser.WorldPosition, Dir = look.LookVector:Lerp(gunCf.LookVector, astray).Unit } else nil
	if v.Mag and works and works.Mag then
		v.Mag.CFrame = gunCf * CF(works.Mag) * v.MagAt
	end
	if bolt > 0 then
		local lift = if not action.Axis then CFrame.identity else CF(0, action.Axis, 0) * CFrame.Angles(0, 0, rad(55) * (if works and works.Lift > 0 then works.Lift else 1)) * CF(0, -action.Axis, 0)
		for _, m in v.Moves do
			m.Part.CFrame = gunCf * CF(0, 0, action.Back * bolt) * lift * m.At
		end
	elseif works and works.Lift > 0 and action.Axis then
		for _, m in v.Moves do
			m.Part.CFrame = gunCf * CF(0, action.Axis, 0) * CFrame.Angles(0, 0, rad(55) * works.Lift) * CF(0, -action.Axis, 0) * m.At
		end
	end
	local left, over = if works then CF(works.Left) else v.Fore, if works then works.Over else 0
	if v.Shell then
		v.Shell.Transparency = if works and works.Holds then 0 else 1
		v.Shell.CFrame = gunCf * left * CF(0, 0.1, -0.05) * CFrame.Angles(0, math.pi / 2, 0)
	end
	for _, arm in v.Arms do
		local right = arm.Sign > 0
		local shoulder = look:PointToWorldSpace(if pistol then V(arm.Sign * 0.62, -1.6, 0.3) elseif right then V(0.62, -1.05, 0.45) elseif Gun.Busy and Gun.Busy.Kind == "Reload" then V(-0.75, -1.45, 0.5) else V(-0.62, -1.1, 0.25))
		local hand = gunCf * (if right then v.Hold + (if works then works.Right else Vector3.zero) else left)
		bendArm(arm, shoulder, hand.Position, gunCf, look, if works and (works.Left - v.Works.Fore).Magnitude > 0.05 then nil else grip, if right == (action.Right == true) then over else 0)
	end
end
RunService:BindToRenderStep("WarGun", Enum.RenderPriority.Camera.Value + 1, update)

-- The laser or the light on or off, if the gun in your hands has it.
local function rail(what: string)
	local w, v = Gun.weapon(), view
	if v and w and Gun.Alive and not Gun.Flying and w.Parts[what] == what then
		rails[what] = not rails[what]
		combat:FireServer("Rail", what, rails[what])
		World.sound("Switch", nil, 1.3)
		if v.Lamp then
			v.Lamp.Enabled = rails.Light
		end
	end
end
function Gun.also(what: string)
	if what == "Laser" or what == "Light" then
		rail(what)
	elseif what == "LeanLeft" then
		held.Left, held.Right = not held.Left, false
	elseif what == "LeanRight" then
		held.Left, held.Right = false, not held.Right
	elseif what == "Settings" then
		Gun.settings()
	elseif what == "Soldiers" then
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList))
	else
		controls[what](true)
	end
end
-- Keys for the two, but only on a gun that has them.
function Gun.rails()
	local w, v = Gun.weapon(), view
	for what, keys in { Laser = { K.K }, Light = { K.L } } :: { [string]: { any } } do
		ContextActionService:UnbindAction("War" .. what)
		if v and w and Gun.Alive and not Gun.Flying and w.Parts[what] == what then
			ContextActionService:BindActionAtPriority("War" .. what, function(_, state)
				if state == Enum.UserInputState.Begin then
					rail(what)
				end
				return Enum.ContextActionResult.Sink
			end, false, 2000, table.unpack(keys))
		end
	end
	if v and v.Lamp then
		v.Lamp.Enabled = rails.Light and not Gun.Flying
	end
	if not v or Gun.Flying then
		Gun.Beam = nil
	end
end

-- Into the drone or tank and back out again.
function Gun.read(on: boolean)
	Gun.Reading, held.Fire, held.Aim, held.Sprint, held.Left, held.Right = on, false, false, false, false, false
	Touch.Covered = on
end
function Gun.fly(what: string?)
	Gun.Flying = what
	held.Fire, held.Aim, held.Sprint, held.Left, held.Right = false, false, false, false, false
	if what and what ~= "Drone" then -- the server had you stand up to climb in
		stance, told = "Stand", "Stand0"
	end
	Gun.Aim, Gun.Scoped, Gun.Dot = 0, false, false
	Options.free()
	if Gun.Alive then
		bind(what == nil)
		Gun.rails()
	end
end

-- keep: all but what the T key does
function Gun.fill(keep: boolean?)
	local kit = Config.Fighters[Gun.Fighter]
	for _, s in Gun.Slots do
		local w = Rules.weapon(Config, s.Code)
		s.Mag, s.Spare = w.Mag, w.Mag * w.Spare
	end
	Gun.Frags, Gun.Bandages = kit.Frags + (Config.Gadgets[Gun.Kit].Frags or 0), kit.Bandages
	Gun.Gadget = if keep then Gun.Gadget else Rules.carries(Config, Gun.Fighter, Gun.Kit)
end

local function stop()
	Gun.Alive, held.Fire, held.Aim, held.Sprint, held.Left, held.Right = false, false, false, false, false, false
	stance, told, leaning, climb = "Stand", "Stand0", 0, nil
	Gun.Aim, Gun.Scoped, Gun.Dot, Gun.Busy = 0, false, false, nil
	Options.free()
	bind(false)
	dropView()
	Gun.rails()
end

local function start(model: Model)
	stop()
	local h = model:WaitForChild("Humanoid", 10) :: Humanoid?
	local cam = workspace.CurrentCamera
	if not (h and cam) or model.Parent == nil or h.Health <= 0 then
		return
	end
	character, humanoid = model, h
	Gun.Fighter, Gun.Kit = (model:GetAttribute("Fighter") :: string?) or "Rifle", (model:GetAttribute("Kit") :: string?) or "Drone"
	Gun.Slots = {}
	for i, name in { "Main", "Side" } do
		local code = (model:GetAttribute(name) :: string?) or (if i == 1 then Gun.Fighter else "Pistol")
		Gun.Slots[i] = { Id = Rules.weapon(Config, code).Id, Code = code, Mag = 0, Spare = 0 }
	end
	rails.Laser, rails.Light = true, false
	Gun.fill()
	Gun.Slot, Gun.Stamina, Gun.Flying, Gun.Quiet = 1, 1, nil, true
	push, debt, kick, kickVel = Vector2.zero, Vector2.zero, 0, 0
	nextShot, World.Pressed = 0, 0
	jumpHeight = if h.JumpHeight > 0 then h.JumpHeight else jumpHeight
	h:SetStateEnabled(Enum.HumanoidStateType.Swimming, false) -- does not come over from the server
	cam.CameraType = Enum.CameraType.Custom
	cam.CameraSubject = h
	model:WaitForChild("RightHand", 5)
	model:WaitForChild("LeftHand", 5)
	Gun.Alive = true
	busy("Swap", 0.6)
	buildView()
	bind(true)
	h.HealthChanged:Connect(function(health)
		if health <= 0 and character == model then
			stop()
		end
	end)
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		root.AncestryChanged:Connect(function()
			task.wait()
			if root.Parent == nil and model.Parent and character == model and h.Health > 0 then -- fallen out of the world, not taken away by the server
				combat:FireServer("Lost")
			end
		end)
	end
	-- your own head and gun must not block your view
	RunService:UnbindFromRenderStep("WarHide")
	local own: { BasePart } = {}
	local function track(p: Instance)
		if p:IsA("BasePart") then
			table.insert(own, p)
		elseif p:IsA("SpotLight") then -- the gun in your view has a lamp of its own
			p.Enabled = false
			p:GetPropertyChangedSignal("Enabled"):Connect(function()
				p.Enabled = false
			end)
		end
	end
	for _, p in model:GetDescendants() do
		track(p)
	end
	model.DescendantAdded:Connect(track)
	RunService:BindToRenderStep("WarHide", Enum.RenderPriority.Last.Value, function()
		local alive = model.Parent ~= nil and h.Health > 0
		for _, p in own do
			p.LocalTransparencyModifier = if alive and Gun.Flying ~= "Drone" then 1 else 0
		end
		if not alive then
			RunService:UnbindFromRenderStep("WarHide")
		end
	end)
end

me.CharacterAdded:Connect(start)
if me.Character then
	task.spawn(start, me.Character)
end

return Gun
