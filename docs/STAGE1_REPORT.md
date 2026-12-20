# Stage 1 report — Visual foundation

## What was built
A walkable hub of five connected areas plus the first exploration location, all on foot, no teleports:

| Area | Highlights |
|---|---|
| **Lobby** (spawn) | Gold-ringed spawn medallion facing the hall, the SOLD! crest over the hall entrance, Bidder Registration desk (fanned paddles) and Collections & Claims desk (bell, ledger), walnut slat walls, olive trees, directory totem. |
| **Auction Floor** | 128×128 brick-and-steel hall with Warren roof trusses and walnut wainscot. Semicircular stage with a rotating turntable carrying the featured lot (a locked steamer trunk), auctioneer lectern with gavel, 64-stud display wall plus two angled side screens, a 4-can spotlight rig + rim light, 8 numbered bid podiums on a carpeted ring (each has a tagged bid light for Stage 2), 6 curved rows of leather seats (centre + two radial aisles), standing rail with high tables, pendant lamps kept out of sightlines, SOLD! banners. |
| **The Lounge** | Warm walnut floor, two sofa groups on a rug, back-lit bar with stools and bottles, linear fireplace with flicker, a painting, and the **Recent Sales** board (server-bound). |
| **Collectors' Gallery** (showroom) | Dark museum room: six lit vitrines (four house pieces — pocket watch, cobalt vase, rangefinder camera, spinning brass globe — and two "Reserved for your discoveries"), three framed works with picture lights. |
| **Expeditions** (preview gates) | Gate A open to Storage Units; Gates B (The Attic) and C (Shipwreck) shuttered "Arriving soon". Departures board, gold floor lane to Gate A, inspection-kit wall (torch, loupe, UV lamp). |
| **Storage Units — B-Wing** | Loading corridor with hazard paint → long aisle of 14 roll-up units (corrugated doors, amber sconce per door, cool fluorescent strips, one flickering, wet patches, haze). Open B-04 (shelving + boxes), half-open **B-07, the featured lot** (the same trunk, a sheeted wardrobe and chair, a valve radio, a painting turned to the wall, bare bulb, dust motes, preview easel), open B-10 (workbench, tools, grandfather clock, dust sheets), closed B-11 with cold light leaking under the door, freight lift and B-WING stencil at the end. |

Systems:
- **Server-authoritative auction schedule** (`AuctionShowcase`): owns `ReplicatedStorage.SOLD.AuctionState`; cycles Preview (120 s) → Take your seats (20 s) → Bidding (30 s, no bids yet) → Next lot (20 s). Clients only read it.
- **Displays** (client): every display binds labels to state attributes; countdown is computed locally from a shared server clock (no per-second network traffic); phase pill colours per phase; countdown turns red under 10 s.
- **Zone controller** (client): detects the area, eases Atmosphere / colour grade / ambient to that area's preset (the storage wing is cooler, hazier and higher-contrast), and shows a quiet title card.
- **Ambient life** (client, one Heartbeat loop, range-culled): turntable and globe rotation, fire / bulb / fluorescent flicker, breathing glows.
- **Edit-time world builder** (`SOLD_WorldBuilder`): the whole static world is generated from code, section by section, so it can be rebuilt and tuned.

## Files
All new (the repo was empty). See `src/` (18 scripts, ~2,500 lines), `place/SOLD.rbxlx`, `default.project.json`, `docs/`.

## What was tested (in Roblox Studio playtests)
| Test | Result |
|---|---|
| Place opens with Future lighting, world builds from code | Passed: 1,865 parts, 120 lights |
| Server state replicates; countdown and phase pill update on all displays | Passed (after fixing a race where displays streamed in before their labels) |
| Zone grading and title card on entering each area | Passed (title card rebuilt without CanvasGroup after it lingered in captures) |
| Turntable rotates the lot about its axis | Passed (after fixing the model pivot) |
| Walkability: pathfinding from spawn to the ring, stage top, lounge, showroom, gallery, B-07 door, inside B-07, end of the aisle | Passed: all 8 paths found |
| Script errors in output | None from SOLD! code |
| Client frame rate on this PC during playtest | ~57 fps |

## What failed or was not tested
- **Mobile, tablet and console** were not tested on devices. The world is built for it (decor has collisions/queries/shadows off, StreamingEnabled on, one ambient loop, no per-part scripts), but a Device Emulator / real-device pass belongs to Stage 4.
- **Sound** is not in yet (no verified audio assets without a signed-in Studio) — planned for Stage 4.
- **Multiplayer** was tested with one player only.
- Custom textures/meshes were not used: Studio is not signed in to Roblox, so asset upload and the Creator Store were unavailable. Everything uses built-in materials.

## What needs your attention
1. **Sign Studio in to Roblox** and publish the place (File → Publish to Roblox) when you are ready. Until then it lives in `Documents\SOLD\SOLD.rbxlx` (also committed in `place/`). Signing in also fixes the avatar/animation load warnings in the output.
2. Walk it yourself and tell me what you love and what feels off: brightness of the hall and showroom, chair density, the storage-unit door colour.
3. Decide on Stage 2 start: bidding, the inspection tools, the reveal camera and results.
