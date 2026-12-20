# SOLD! v3 — progression loop (builds on docs/V2_PLAN.md, which stays valid unless changed here)

The person: "they get the money, but they have nothing to use it on… I want it to be like Steal a Brainrot…
collectibles… use money on gadgets… Robux for an X-ray… a global leaderboard… people need a reason to keep playing."

## The loop
Win a unit → open containers → every find is a **Collectible** that goes to your **inventory** (no more instant cash)
→ put collectibles on the pedestals of **your own Showroom plot**, where each one **earns cash every second**
(like Steal a Brainrot) → spend cash on bigger units, **gadgets** and **more pedestals** → climb the **global
leaderboard** (net worth) and fill the **Collection Book**. You can **sell** a collectible any time for its value.

## Numbers (Config.Progression, GAMEPLAY owns)
- Income per displayed collectible per second = `max(1, floor(Value * 0.01))` × income multiplier.
- Income multiplier = `(1 + 0.02 * discoveredCount)` × (2 if the 2x Cash pass) . discoveredCount = distinct item ids
  ever found (Collection Book), max 44 → +88%.
- Mutations rolled per find (server): `Gold` ×2 value 7%, `Diamond` ×3 2%, `Rainbow` ×5 0.5% (Lucky Charm adds +50%
  relative to each chance). Value = base roll × multiplier.
- Pedestals: 8 to start, +1 per "Extra Pedestal" upgrade (cash, price `1500 * 1.45^(owned extra)`), max 16 (+4 more
  with the VIP pass → 20 cap; WORLD builds 20 pedestals per plot).
- Inventory cap 60 (displayed ones count). When full, new finds auto-sell with a Notice.
- Starting cash stays 2,500. Sell price = Value.

## Gadgets (cash shop; GAMEPLAY rules, CLIENT UI)
| Id | Price | Kind | Effect |
|---|---|---|---|
| `Flashlight` | 1,500 | permanent | At Peek start, privately marks each container holding Rare+ with a glint (each Rare+ container detected with 60% chance). |
| `Magnifier` | 300 each | consumable | During Peek/Bidding, use on one container in the active unit (within 30 studs): private value range ±25%. |
| `XRay` | 4,000 each (or Robux) | consumable | During Peek/Bidding: privately reveals the rarity of every container in the active unit. |
| `LuckyCharm` | 12,000 | permanent | Mutation chances ×1.5. |
| `Crowbar` | 2,500 | permanent | Open prompts are instant (HoldDuration 0) and you open 1.5× faster… simply: HoldDuration 0 for you. |
| `ExtraPedestal` | scaling | upgrade | +1 pedestal (see above). |

## Robux (MarketplaceService; ids in Config.Products / Config.Passes, all 0 until the person publishes and
creates them). When an id is 0 **and** RunService:IsStudio(), a purchase request is granted directly so it can be
tested; otherwise prompt the real purchase. ProcessReceipt must be idempotent (record PurchaseId in the profile).
- Developer products: `XRay1` (1 X-Ray, R$25), `XRay5` (5 X-Rays, R$99), `Cash25k` ($25,000, R$49),
  `Cash150k` ($150,000, R$199).
- Game passes: `DoubleCash` (2x income, R$249), `VIP` (+4 pedestals, gold name tag, R$199).
Prices shown in the UI come from Config (the real price is whatever the person sets on Roblox).

## Profile (saved; GAMEPLAY) — DataStore `SOLD_v3`, key `p_<userId>`, UpdateAsync, autosave 60 s, BindToClose
```
{ V=3, Cash, UnitsWon, BestFind, NetWorthBest,
  Items = { [uid] = { Id=itemId, Mut="None"|"Gold"|"Diamond"|"Rainbow", Value, Slot=0|n } },
  Index = { [itemId] = true }, Gadgets = { Flashlight=true, ... }, Magnifier=n, XRay=n, Extra=n,
  Passes = { DoubleCash=bool, VIP=bool }, Receipts = { [purchaseId]=true } }
```
uids are strings (`tostring(os.time())..counter`). Never trust client values; client sends only uids / ids.
Migrate the v2 save (`SOLD_v2`) if present: carry Cash, UnitsWon, BestFind.

## Remotes (server creates under ReplicatedStorage.SOLD.Remotes, in addition to v2's)
- `Action` RemoteFunction, client→server `(action: string, args: table)` → `{ ok: boolean, err: string? }`.
  Actions: `Display {Uid, Slot}`, `Undisplay {Uid}`, `Sell {Uid}`, `SellAllUndisplayed {}`,
  `Buy {Id}` (gadget id or "ExtraPedestal"), `Use {Id="Magnifier"|"XRay", Container=Model?}`,
  `Robux {Id}` (product or pass id key), `Home {}` (teleport to your plot). Rate-limit every action.
- `Profile` RemoteEvent server→owner: full profile snapshot (same shape as above plus `Slots` = pedestal count,
  `IncomePerSec`, `NetWorth`, `Discovered`) sent on join and after every change (debounce 0.2 s).
- `PeekInfo` RemoteEvent server→one player: `{ Kind="Flashlight"|"Magnifier"|"XRay", Container=Model,
  Rarity=string?, Low=number?, High=number? }` (Flashlight: one event per glinting container).
- `Income` RemoteEvent server→owner every 1 s: `{ Amount }` (for the floating +$ ticker).
- v2 `Reveal` payload gains `Mutation` (string) and `Uid`; `Summary` now has `Found` = total value of finds
  (they went to the inventory) and `Kept` = number of collectibles added.
- Player attributes: `Cash`, `UnitsWon`, `NetWorth`, `IncomePerSec`, `PlotIndex`. leaderstats: `Cash`, `Worth`.

## World (WORLD owns, new builder section `Showrooms.luau`, may adjust others carefully)
- **8 Showroom plots** (max server size 8). Model tag `SOLD_Plot`, attribute `PlotIndex` 1..8, Persistent.
  Each plot ~36×36, a bright floor pad with low walls/rails, an open entrance, and:
  - Folder `Pedestals` with 20 parts `Pedestal_01`..`Pedestal_20` (attribute `Slot` = n), top surface the place
    an item stands (item base = pedestal top centre, facing the plot entrance). Lay out so 1–8 are the front rows.
  - `Sign` part with SurfaceGui + TextLabel `Label` ("EMPTY SHOWROOM" by default; server writes "<Name>'s Showroom").
  - `Spawn` part (invisible, non-colliding, on the floor at the entrance, LookVector into the plot).
  - Plots must be reachable on foot from the facility within ~20 s, visible from the plaza, and must not break the
    v2 units/plaza/fence (put them in a showroom district, e.g. a widened ring or a new area through a second gate).
- `SOLD_ShopKiosk` part: a cheerful "GADGET SHOP" stall near the plaza (CLIENT adds a local ProximityPrompt).
- `SOLD_GlobalBoard` part (e.g. 16×10) near the spawn/office: "WORLD'S RICHEST" (CLIENT renders).
- Keep `SOLD_Leaderboard` (server board) and `SOLD_AuctionBoard` as they are.
- Totals stay < 6,000 parts, < 80 lights.

## Server rendering of showrooms (GAMEPLAY)
For each displayed collectible, the server builds the item with `ReplicatedStorage.SOLD.Client.ItemArt`
(it only builds parts, safe on the server) on its pedestal, scaled to ~2.5 studs tall, with a mutation look
(Gold: gold colour/Metal material; Diamond: icy cyan Glass/ForceField sparkle; Rainbow: client-animated hue — set
attribute `Mutation` on the model; CLIENT animates rainbow & adds sparkles), plus a BillboardGui showing name,
`$X/s` and the mutation tag. Models are under `workspace.SOLD_Showrooms.Plot_<n>`, tag `SOLD_Display`,
attributes `Owner` (userId), `Uid`, `ItemId`, `Mutation`, `Rarity`, `Value`.

## Client (CLIENT owns)
- HUD buttons (left side, chunky): **Inventory** (grid of collectibles with rarity/mutation colour, value, $/s,
  Display/Sell, Sell-all-undisplayed), **Collection Book** (all 44 items, silhouettes for undiscovered, % complete,
  current income bonus), **Shop** (Gadgets tab with cash prices + owned state, Robux tab), **Home** (teleport).
- Income: cash chip shows `+$X/s`; floating "+$" ticks.
- During Peek/Bidding: gadget bar with Magnifier (count) and X-Ray (count) buttons; Magnifier → click/tap a
  container (or nearest container under the crosshair) then `Use`. PeekInfo results render locally: rarity-coloured
  Highlight + floating tag on containers (X-Ray/Flashlight glint), value range tag (Magnifier).
- Boards: `SOLD_GlobalBoard` — read the global top list from `ReplicatedStorage.SOLD.GlobalTop` (a StringValue
  with JSON `[{Name, Worth, UserId}]`, server refreshes it from an OrderedDataStore every 60 s; in Studio falls back
  to this server's players) — and update the existing leaderboard to rank by `NetWorth`.
- Rainbow display animation & mutation sparkles on `SOLD_Display` models. Sounds for buy, sell, display.
