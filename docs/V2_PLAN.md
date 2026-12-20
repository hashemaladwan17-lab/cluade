# SOLD! v2 — Storage Wars-style auctions in a bright free-roam facility

The person rejected v1 (dark auction-hall hub). v2 is a full restart: **a sunny outdoor self-storage
facility** that players roam together. Every couple of minutes an auction starts at one unit. Players
run over, peek through the open roll-up door, bid at the door, and the winner walks in and opens the
boxes one by one while everyone watches the finds pop out.

Feel: bright, colourful, toy-like, readable. Think "sunny afternoon, fresh paint, cartoony signage",
not "dim warehouse". Every surface should read clearly in daylight.

## Repo layout (Rojo, `src/`)

| Path | Owner |
|---|---|
| `ServerStorage/SOLD_WorldBuilder/` Build, Kit, Facility*, Lighting | WORLD |
| `ReplicatedStorage/SOLD/Shared/Palette.luau` | WORLD (may add colours; never remove/rename existing keys) |
| `ServerScriptService/SOLD/**` | GAMEPLAY |
| `ReplicatedStorage/SOLD/Shared/Config.luau`, `Items.luau` | GAMEPLAY |
| `ReplicatedStorage/SOLD/Client/**`, `StarterPlayer/**`, `ReplicatedStorage/SOLD/Shared/Sounds.luau` | CLIENT |
| `ReplicatedStorage/SOLD/Shared/Format.luau` | shared, don't change signatures |

Kept from v1 and reusable: `Shared/Format` (money, signed, clock), `Shared/Items` (catalog, to be
extended), `Client/ItemArt` (procedural item models), `Client/Ui` (UI helpers),
`ServerScriptService/SOLD/Modules/Bidding` (pure bid rules + anti-snipe) and `Economy`.

Studio: place `SOLD.rbxlx`, studio_id `a4e60e94-2028-49fd-8910-bc8d2b84411b`. StreamingEnabled is ON.
Lighting.Technology is already Future (scripts can't set it). Studio is not signed in, but
`rbxassetid://` audio from the Creator Store DOES load.

## World contract (WORLD builds, GAMEPLAY/CLIENT rely on it)

Everything under `workspace.SOLD_World`. Ground at Y=0. Facility roughly 320 x 320 studs centred on
the origin, fenced. Entrance gate on the south side (+Z). `SpawnLocation`(s) just inside the gate,
Neutral, facing north (-Z).

**Units.** At least 24 rentable units in colourful one-storey blocks along asphalt lanes. Each unit:

- A `Model` named `Unit_<Row><NN>` (e.g. `Unit_B03`), CollectionService tag `SOLD_Unit`,
  attribute `UnitId` = `"B-03"`, `ModelStreamingMode = Persistent`.
- Interior: 16 wide x 20 deep x 12 tall (clear inside), opening 14 wide x 11 tall on the lane side.
- Children with these exact names:
  - `Door` — BasePart, the closed roll-up door filling the opening (~14 x 11 x 0.4), anchored,
    CanCollide true. Ribbed look via a Texture or stripes is welcome but `Door` itself must be one
    part. GAMEPLAY opens it by tweening `Door.CFrame` up by `Door:GetAttribute("Lift")` studs
    (WORLD sets `Lift`, e.g. 10.5) and back down. Put the door housing/header so the lifted door
    hides inside it.
  - `Barrier` — invisible (Transparency 1) CanCollide true part filling the opening just inside
    the door line, CanQuery false. Keeps people out while peeking. GAMEPLAY toggles CanCollide.
  - `Interior` — invisible, CanCollide false, CanQuery false, CanTouch false part exactly filling
    the clear interior volume. Its CFrame's LookVector points from the back wall OUT to the door.
    GAMEPLAY spawns loot containers inside this box.
  - `Sign` — part above the door with a SurfaceGui on the lane-facing face containing a TextLabel
    named `Label` showing the unit id. GAMEPLAY may change `Label.Text` / colour.
  - `Front` — invisible anchored, CanCollide false part centred on the ground 6 studs outside the
    door, LookVector facing the door. Used as the "stand here" point and the bidding-range centre.
- Units read as cheerful: bright painted roll-up doors (each block its own colour: tomato red,
  sunflower yellow, sky blue, mint, tangerine), white/cream walls, clean concrete aprons,
  painted lane markings.

**Other tagged parts.**
- `SOLD_AuctionBoard` — a big part (e.g. 24 x 12) at the central plaza, its `Front` face toward
  where players stand. CLIENT puts a SurfaceGui on it (next/now auction, top finds).
- `SOLD_Leaderboard` — part (e.g. 12 x 14) by the office, `Front` face out. CLIENT fills it.
- Office building near the entrance (cosmetic, enterable lobby nice-to-have), food truck /
  benches / umbrellas / trees / flower beds / lamp posts / forklift / dumpster props for life.

**Performance.** Aim < 6,000 parts total and < 80 lights (daylight does the work; avoid PointLights
except a few accents). Use `Kit` helpers; decor parts are non-colliding/non-querying.

## Lighting (WORLD, `Lighting.luau` section)

Sunny mid-afternoon: ClockTime ~14.5, GeographicLatitude ~35, Brightness ~3, Ambient and
OutdoorAmbient bright and slightly warm (no black shadows), EnvironmentDiffuseScale and
EnvironmentSpecularScale 1, soft Atmosphere (low density, light blue haze), Clouds (cover ~0.5,
white), a ColorCorrection with a small saturation boost, subtle Bloom, SunRays light. Must look bright
and fun in screenshots — that's the whole point of the restart.

## Gameplay contract (GAMEPLAY implements, CLIENT renders)

Server-authoritative. Remotes are created by the server under `ReplicatedStorage.SOLD.Remotes`
(Folder): `PlaceBid` (RemoteEvent, client→server, no args: bid the next increment), `Notice`
(RemoteEvent, server→client `{ Kind: string, Text: string }`), `Reveal` (RemoteEvent, server→all,
see below), `Opened` (RemoteEvent, server→all `{ UnitId, Winner, WinnerId, Paid }` when the unit is
handed over), `Summary` (RemoteEvent, server→winner `{ UnitId, Paid, Found, Profit, Best }`).

State lives in attributes on `ReplicatedStorage.SOLD.AuctionState` (Folder):

| Attribute | Meaning |
|---|---|
| `Phase` | `"Intermission"`, `"Peek"`, `"Bidding"`, `"Opening"`, `"Closing"` |
| `UnitId` | active/next unit id, e.g. `"B-03"` |
| `EndsAt` | server time (`workspace:GetServerTimeNow()`) the phase ends |
| `Opening` | opening bid for this unit |
| `HighBid` | current high bid (0 = none) |
| `HighBidder` | display name of the leader (players or rival NPC bidders) |
| `HighBidderId` | userId of leader; negative numbers are NPC rivals |
| `NextBid` | amount the next PlaceBid will bid |
| `Going` | 0 none, 1 "going once", 2 "going twice" |
| `Winner`, `WinnerId`, `Paid` | set when sold (Opening/Closing) |
| `AuctionNo` | increments every auction |

Phase timings (Config, Studio may scale via a `TimeScale` attribute on the server script):
Intermission 20 s (next unit announced, beacon on it) → Peek 25 s (door rolls up, Barrier on, players
look in from the door) → Bidding 20 s (anti-snipe: a bid in the last 8 s resets the clock to 8 s;
"going once" at 6 s, "going twice" at 3 s; must stand within 45 studs of the unit's `Front`) →
Opening up to 50 s (Barrier off, winner opens containers with a ProximityPrompt; ends early when all
are opened; leftovers auto-open at the end) → Closing 5 s (door rolls down, containers cleared).
No bids → "PASSED", straight to Closing.

**Containers.** When a unit is chosen, the server fills `Interior` with 5–9 containers it builds
itself (anchored parts, cartoon-bright but believable): `Box` (cardboard), `Crate` (wood), `Tote`
(plastic bin with lid), `Sheet` (furniture under a dust sheet), `Trunk`, and rarely `Safe`. Each
container is a Model with tag `SOLD_Container`, attributes `UnitId`, `Kind`, `Opened` (bool), and a
ProximityPrompt (ActionText "Open", ObjectText kind name, HoldDuration 0.4, RequiresLineOfSight
false, MaxActivationDistance 10) that only works for the winner during Opening. The container kind
drives the rarity odds (Box mostly Common, Sheet/Trunk better, Safe Epic/Legendary-heavy), so reading
the unit during Peek is the skill. One item is rolled per container (server-side, secret until open).

**Reveal event** (server→all) `{ UnitId, Container: Model, ItemId, Name, Rarity, Value, Winner,
WinnerId, Total }` where `Total` is the running found value for this unit. Server credits `Value` to
the winner immediately. CLIENT pops the item out of the container (ItemArt model rising + spinning,
rarity-coloured glow and burst for Rare+, name + value billboard), plays a rarity sound, and shows a
toast to the winner. The opened container's lid/flap visibly opens (server does that).

**Economy.** Starting cash $2,500. Cash/UnitsWon/BestFind as player attributes plus `leaderstats`
(`Cash`, `Units`). DataStore saving of Cash/UnitsWon/BestFind with pcall (silently session-only in
Studio when DataStores are unavailable).

**Rivals.** 2–3 named NPC rival bidders (e.g. "Big Earl", "Dotty", "The Collector") bid against
players with a hidden max based on a noisy estimate of the unit's true value, so a solo player still
gets a real auction. They never win more than they'd profit from on average.

**Values.** Rarity ranges roughly: Common 15–150, Uncommon 150–600, Rare 600–2,500,
Epic 2,500–9,000, Legendary 15,000–60,000. A typical unit is worth ~1,500–4,000; opening bid ~
20–30% of the expected value, rounded to $50.

**Items.** Keep the 22 existing catalog items and add fun storage-unit finds. New art ids CLIENT must
add to ItemArt (same builder signature as existing ones): `OldTV`, `Toolbox`, `Bicycle`, `Guitar`,
`GameConsole`, `RecordPlayer`, `Sneakers`, `ComicBox`, `Trophy`, `GardenGnome`, `Lamp`,
`ArcadeCabinet`, `Jukebox`, `GoldWatch`, `CashStack`, `GoldBars`, `SignedBaseball`,
`RetroComputer`, `Skateboard`, `TeddyBear`, `Vase`, `Typewriter`. Items list entries keep the v1
shape (`Id, Name, Rarity, Category, Min, Max, Art, Hints`).

## Client contract (CLIENT)

Bright, chunky, rounded UI (big friendly fonts like FredokaOne / GothamBold, white panels, colourful
accent per phase, drop shadows), scaled for phone and PC:
- Top status pill: phase name, unit id, countdown.
- Wayfinding: a BillboardGui marker over the active unit (AlwaysOnTop, "AUCTION — B-03 · 42 m"),
  hidden when you're there; optional Beam arrow.
- Bid dock (bottom centre) during Bidding: current high bid + bidder, big "BID $X" button
  (keyboard B / gamepad R1), disabled with a reason when out of range or too poor; flashes when
  outbid. GOING ONCE / GOING TWICE / SOLD! big callouts.
- Cash chip with animated +/- deltas. Results card for the winner (`Summary`).
- Reveal popups (see Reveal event), and container prompts styled to match.
- SurfaceGuis on `SOLD_AuctionBoard` and `SOLD_Leaderboard`.
- **Audio** (`Shared/Sounds.luau` lists ids; a client `Audio` module plays them): looping upbeat
  background music playlist (low volume), outdoor ambience (birds/breeze), SFX for bid, outbid,
  going once/twice, sold (gavel), door roll up/down, container open, reveal per rarity (pop → chime
  → fanfare), cash register, UI clicks, countdown ticks. Every id verified to load in Studio. A mute
  music toggle.
