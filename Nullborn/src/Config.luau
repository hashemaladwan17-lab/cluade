--!strict
-- Every tunable number and name. The server decides outcomes; clients read this for display only.
return {
	Title = "NULLBORN", -- working title
	Squad = "The Ninth Banner",
	WalkSpeed = 22,

	-- Four-hit combo. Reach is in studs, Arc is the lowest dot product that still counts as "in front".
	Slash = { Damage = { 14, 14, 17, 28 }, Cooldown = { 0.34, 0.34, 0.36, 0.62 }, Reset = 1.1, Reach = 13, Arc = 0.1 },
	Slam = { Damage = 46, Cooldown = 4, Radius = 13, Ahead = 8, Delay = 0.34 },
	Dash = { Cooldown = 1, Safe = 0.35, Speed = 95 },
	Cut = { Window = 0.32, Reach = 12, ReturnDamage = 40 }, -- slicing spells out of the air
	Fusion = { Damage = 130, Radius = 20, Range = 90 },
	Form = { Seconds = 14, Damage = 2, Reach = 1.35, Drain = 0.12 }, -- Drain: share of damage healed
	Power = { Hit = 3, Cut = 16 }, -- out of 100

	Mage = { Health = 95, Damage = 13, BoltSpeed = 58, Speed = 15, Near = 20, Far = 36 },
	Demon = { Name = "Malgrath, the Unburied", Health = 1500, Damage = 22, BoltSpeed = 50, Speed = 19 },
	Waves = { { "Ember", "Gale", "Tide" }, { "Stone", "Void", "Ember", "Gale" } },

	-- shortcut: the first two ranks only, until Codex's Ranks.luau lands
	Ranks = { "Recruit", "Bladesworn" },
}
