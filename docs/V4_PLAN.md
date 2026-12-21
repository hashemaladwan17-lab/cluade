# SOLD! v4: unit sizes, the Mega Vault, 116 collectibles, retention (builds on V2_PLAN.md + V3_PROGRESSION.md)

The person: "different size storage rooms, small, medium etc. and the biggest one is Robux… a lot of collectibles…
really rare ones where it's really hard to get… a book where you try to fill it out… take the top aspects that make
players want to come back… we need this to be the top game."

Everything in V2/V3 stays valid unless changed here. **Do not break the working v3 loop** (auction → finds to the Bag →
showroom pedestals earn $/s → shop/Robux → boards).

## Research notes that drive this (2026)
- Roblox discovery now ranks on day-1, day 2–7 and day 8–28 retention, session quality, co-play and spend over a
  28-day window, and explicitly does not reward thumbnails that don't deliver. So: retention first, and the icon
  and thumbnails must show real gameplay (real collectibles, real units).
- Top games share a simple repeatable loop, a long-term collection goal, social reasons to play together, fast
  first session, shareable "big moment" events, and frequent updates. Fixed login bonuses alone are weak; mix
  in variable in-session rewards (playtime gifts, rare drops).
- **Paid random items** (the Vault, bought with Robux) must show drop odds before purchase, and must not be sold to
  players where `PolicyService:GetPolicyInfoForPlayerAsync(p).ArePaidRandomItemsRestricted` is true.

## 1. Unit sizes (WORLD + SERVER + CLIENT)
Every `SOLD_Unit` model gets attribute `Size` = `"Small" | "Medium" | "Large"`.
| Size | Where (WORLD) | Interior (W×D×H) | Door opening | Containers | Kind weights ×| Rotation weight |
|---|---|---|---|---|---|---|
| Small | Row A (8 units) | 12×14×10 | 10×9 | 3–5 | Safe ×0, Trunk ×0.5, Sheet ×0.7 | 40 |
| Medium | Rows B, C (6 each) | 16×20×12 (as now) | 14×11 | 5–9 (as now) | as now | 40 |
| Large | Rows D, E (4 each) | 24×28×14 | 22×13 | 9–14 | Box ×0.6, Sheet ×1.5, Trunk ×2, Safe ×3 (max 2 Safes) | 20 |
- Config (SERVER): `Config.Sizes = { Small = {Label, Containers={Min,Max}, KindMult={...}, MaxSafes, Weight}, ... }`
  and `Config.SizeOrder = {"Small","Medium","Large"}`. `pickUnit` first picks a size by Weight (only sizes that have
  free units), then a unit of that size (still avoiding the last `RecentUnits`). A unit with no `Size` = Medium.
- `Containers.plan` already fills the Interior part, so bigger interiors fit more; it must honour the size's Min/Max.
- AuctionState gains attribute `UnitSize`. Intermission notice for Large: "BIG ONE! A LARGE unit is up next at D-02!".
- CLIENT: size chip next to the unit id on the auction pill ("SMALL"/"MEDIUM"/"LARGE", Large = gold + pulse),
  same on the plaza `SOLD_AuctionBoard`.
- WORLD: each unit's sign shows the size under the id (e.g. small sticker "LARGE"). Large blocks must still fit the
  lot: no overlap with other rows, lanes ≥ 14 studs, fence/plaza/showrooms untouched. Keep names/parts per V2
  ("Door" with attribute `Lift`, "Barrier", "Interior", "Front" = PrimaryPart, "Sign" with SignGui.Label, "Lamp").
  Raise `Lift` for taller doors.

## 2. The Mega Vault (the Robux tier) (WORLD + SERVER + CLIENT)
The biggest, best "unit" is a private **Mega Vault**: a Vault Key opens it for you alone, instantly, any time.
- WORLD: a big gold-and-black "MEGA VAULT" building on/near the plaza, easy to see from spawn (round vault door,
  lights, "MEGA VAULT" sign). Model tag `SOLD_Vault`, children: `Door` (the round door; the client swings it),
  `PromptPart` (invisible part at the door where the prompt goes), `Stage` (a part inside/in front where the
  client shows the opened items), `Sign`. Under 400 parts, ≤ 6 lights.
- Keys: `VaultKeys` count in the profile. Sources: Robux (`VaultKey1` R$99, `VaultKey3` R$249 dev products),
  daily streak day 7, the 60-minute playtime gift, completing a book set, codes.
- `Action "OpenVault" {}` (SERVER): needs ≥ 1 key, 6 s cooldown. Consumes 1 key, rolls `Config.Vault.Rolls = 6`
  items with `Config.Vault.Odds = { Uncommon = 10, Rare = 45, Epic = 32.5, Legendary = 10.3, Mythic = 2, Secret = 0.2 }`
  (sum 100), each with the normal mutation roll, adds them to the Bag (over the cap → auto-sell with Notice,
  as for unit finds), marks them discovered, fires `Vault` RemoteEvent to that player
  `{ Rolls = { {Uid, ItemId, Name, Rarity, Value, Mutation} } }`, sets attributes on the vault model
  `OpenedBy` (display name) + `OpenedAt` (os.time) so every client swings the door, and announces Legendary+
  (section 4). Returns `{ ok, err }`.
- Robux keys: `Action "Robux" {Id="VaultKey1"}`: if the player's policy says paid random items are restricted,
  return `{ ok=false, err="Vault Keys can't be bought in your region." }`. Server sets player attribute
  `PaidRandomRestricted` (bool) on join so the UI can hide the buy buttons.
- CLIENT: a ProximityPrompt "Open Mega Vault" on `PromptPart` opens the **Vault screen**: key count, big OPEN button,
  "Get keys" (R$99 / R$249, hidden if restricted), and a **Drop rates** table built from `Config.Vault.Odds`
  (always visible before buying, this is required). Opening plays a reveal: 6 cards flip one by one, rarity glow,
  bigger fanfare per tier; Mythic = red flash + shake; Secret = black/white glitch, huge "SECRET!!" banner,
  screen shake, unique sound. Items also pop up on the vault `Stage` locally. "Put on display" shortcut.

## 3. Collectibles and the Collection Book (SERVER owns Items/Config; ART builds art; CLIENT the book)
- `Shared/Items.luau` is already written (by the lead): **116 items**, new rarities `Mythic` (75k–250k) and `Secret`
  (500k–2M), every item has `Set`; `Items.Sets` (Label, Color, Order) and `Items.SetOrder` (13 sets). Container
  odds include Mythic/Secret (Secret only in Safes, 0.02%). Don't rename ids. SERVER may tune numbers only.
- Every new item has `Art = Id`. **ART** must add a builder for each of the 72 new art ids in `Client/ItemArt.luau`
  (same style as the existing ones: a few parts each, readable silhouette, real materials, no assets; Mythic and
  Secret ones get extra flair: Neon accents, ForceField/Glass, a PointLight at most; ≤ 30 parts each, height
  0.8–3.5 studs). `ItemArt.build` must never error.
- Income: `Config.Progression.IndexBonus` becomes **0.01** (116 items → +116%), plus **+5% per completed set**.
- Set completion (SERVER): when every item of a set is in `Index`, once per profile (`SetsDone[set] = true`): grant
  `Config.Retention.SetReward = { Cash = 2500 * #setItems, VaultKey = 1 }`, Notice "SET COMPLETE: Toy Chest!", and
  an `Announce` to the server.
- Book (CLIENT): pages/tabs per set in `Items.SetOrder` with a progress bar "7/9" and the reward ("+5% income +
  Vault Key", "CLAIMED ✓" style but with plain text, no ✓ glyph), total "54/116 found". Undiscovered = black
  silhouette + "???"; Secret items show as a black card "SECRET" until found. Found Mythic/Secret cards shimmer.
  Show the drop-source hint ("Found in: Safes, Mega Vault") for Mythic/Secret.

## 4. Retention systems (SERVER rules + CLIENT UI). All numbers in `Config.Retention`.
- **Offline earnings**: profile `LastSeen` (os.time, written on every save). On load, `away = min(now - LastSeen,
  3 h)`; if ≥ 60 s, credit `floor(IncomePerSec * away * 0.5)` and fire `Welcome` RemoteEvent `{ Away, Amount }`.
  CLIENT: "Welcome back! Your showroom earned $X while you were away" popup with a big COLLECT button (closes).
- **Daily streak** (7 days, UTC days): profile `Daily = { Day, Last }`. On join, if `today > Last`: `Day` = next
  (wrap 7→1) if `today == Last + 1` else 1; claimable. `Action "ClaimDaily" {}` grants
  `Config.Retention.Daily[Day]` = `{Cash=1000}, {Magnifier=2}, {Cash=5000}, {XRay=1}, {Cash=15000},
  {Magnifier=3, XRay=1}, {VaultKey=1}` and sets `Last = today`. CLIENT: popup on join with the 7 days (today
  highlighted, day 7 "VAULT KEY"), and a rail button with a red dot while claimable.
- **Playtime gifts** (per session, timer from join): tiers at 5, 15, 30, 60 minutes =
  `{Cash=750}, {Magnifier=1}, {XRay=1}, {VaultKey=1}`. `Action "ClaimGift" {Tier}` checks session time.
  CLIENT: gift button with a countdown to the next tier; glows when ready.
- **Friends boost**: +10% income per friend in the server, max +40% (`Player:IsFriendsWith`, cached on join,
  refreshed on joins/leaves). Player attribute `FriendBoost` (0..0.4). CLIENT: pill "Friends +20%" under the
  income chip, and a toast when a friend joins.
- **Codes**: `Config.Codes = { SOLD = {Cash=5000}, VAULT = {VaultKey=1}, XRAY = {XRay=2} }`, case-insensitive,
  once per profile (`Codes[code] = true`). `Action "Redeem" {Code}`. CLIENT: "CODES" entry in the Shop menu.
- **Big-find announcements**: on any Legendary+ find (units and vault), `Announce` RemoteEvent to all players
  `{ Name, ItemId, ItemName, Rarity, Value, Mutation, Global }`; Mythic/Secret also go to every server via
  MessagingService topic `SOLD_Announce` (pcall; `Global = true` when it came from another server).
  CLIENT: Legendary = toast; Mythic = big banner; Secret = full-screen banner + sound, for everyone.
- Income multiplier = `(1 + IndexBonus*discovered + 0.05*setsDone + FriendBoost) * (2 if DoubleCash)`.

## 5. Profile (SERVER). Same DataStore `SOLD_v3`, bump to `V = 4`, migrate in place (missing fields default):
add `VaultKeys = 0`, `LastSeen = 0`, `Daily = { Day = 0, Last = 0 }`, `Codes = {}`, `SetsDone = {}`.
Snapshot (Profile remote) adds: `VaultKeys`, `Daily = {Day, Claimable}`, `GiftsClaimed = {[tier]=true}`,
`SessionStart` (os.time at join), `SetsDone`, `SetCount` (completed), `FriendBoost`, `IncomeMult`.

## 6. Robux (lead creates the products on Roblox and fills the ids)
`Config.Products.VaultKey1 = { Id = 0, Robux = 99, Name = "1 Vault Key", VaultKey = 1 }`,
`VaultKey3 = { Id = 0, Robux = 249, Name = "3 Vault Keys", VaultKey = 3 }`. Product grants must handle the new
`VaultKey` field (existing products: add `VaultKey = 0`). Id 0 in Studio = granted directly, as in v3.
CLIENT: R$ store lists them first ("MEGA VAULT KEYS").

## 7. Remotes added (SERVER creates): `Vault`, `Announce`, `Welcome` (RemoteEvents). Actions added: `OpenVault`,
`ClaimDaily`, `ClaimGift {Tier}`, `Redeem {Code}`. All rate-limited, all validated server-side.

## 8. Testing hooks (SERVER): SOLD_Debug gains `keys {UserId, Count}`, `away {UserId, Seconds}` (set LastSeen back
then reload offline earnings), `daily {UserId, Day}`, `session {UserId, Minutes}` (shift SessionStart), `secret
{UserId}` (give a random Secret). SelfTest: catalog (116 ids unique, bands, sets valid, every set non-empty), vault
odds sum to 100, size config valid, retention tables valid, a seeded vault roll.

## File ownership (do not edit outside your area; ask the lead if you need a change elsewhere)
- **WORLD**: `src/ServerStorage/SOLD_WorldBuilder/*` (Units sizes, the Vault building, signs).
- **SERVER**: `src/ServerScriptService/SOLD/**`, `Shared/Config.luau`, `Shared/Items.luau` (numbers only), `Shared/Format.luau`.
- **CLIENT**: `src/ReplicatedStorage/SOLD/Client/*` except `ItemArt.luau`, `src/StarterPlayer/**`, `Shared/Sounds.luau`.
- **ART**: `src/ReplicatedStorage/SOLD/Client/ItemArt.luau` only.
Nobody touches Roblox Studio; the lead installs and playtests. Check syntax with
`/tmp/claude-0/luau/luau-compile --binary <file> > /dev/null` (must print nothing) and keep `--!strict` files clean
where they were. Keep the bright, chunky, friendly style. No "✕", "✓", "→" glyphs in UI text (the UI font lacks
them); use plain letters.
