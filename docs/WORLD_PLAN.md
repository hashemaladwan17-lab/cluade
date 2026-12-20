# SOLD! — World Design & Implementation Plan

## 0. What existed before this work
- GitHub repo `hashemaladwan17-lab/cluade`: empty (no commits).
- Roblox Studio: no SOLD! place existed. The only recent place is an unrelated horror game ("The Wrong Number"), which was not touched.
- Studio is not signed in to Roblox (template/cloud places return 401), so SOLD! lives in a local place file:
  `Documents\SOLD\SOLD.rbxlx`. Lighting.Technology = Future was set in the file (scripts cannot set it).

## 1. Visual identity (from the three references)
| Reference | What SOLD! takes from it |
|---|---|
| Storage corridor (corrugated doors, warm sconces, cool strip lights, wet floor, haze) | The Storage Units environment: warm/cool light split, reflective concrete, long one-point perspective aisle |
| Dark auction web UI (serif italic lot title, mono labels, big price, countdown tiles) | The auction display wall and future phone UI: serif italic for lot names, mono for data, big numerals |
| Dark fintech phone UI (near-black cards, gold gradient hero cards, rounded) | The smartphone (Stage 3): dark cards, one gold hero card per screen, generous spacing |

Palette: Near-black 14,14,16 · Charcoal 32,31,33 · Graphite 52,50,50 · Ivory 236,228,212 · Champagne gold 201,170,110 · Bronze 140,104,68 · Walnut 78,52,36 · Signal red 190,52,42 (LIVE / countdown only).
Gold rule: gold marks only things that matter (logo "!", stage edge, the lot, the highest-bid light, wayfinding inlay).
Type: Garamond italic (lot names, logo) · Montserrat (headings, signage) · Roboto Mono (numbers, labels).

## 2. World layout (top view, studs; X = east, Z = south, floor at Y = 0)
```
              Z=-64  ┌──────── STAGE + DISPLAY WALL ────────┐┌─ EXPEDITION GALLERY ─┐┌ loading ┐┌──── STORAGE UNITS (B-Wing) ────┐
                     │  turntable · lectern · bid podiums   ││ Gate A ──────────────┼┼─────────┼┼─ aisle, 7 units per side ─────┤
 SHOWROOM (-112..-64)│                                      ││ Gate B (soon)        │└─────────┘└────────────────────────────────┘
 glass cases,        │        AUCTION FLOOR (-64..64)       ││ Gate C (soon)        │
 hero pieces    ◄────┤        curved seating rows           ├┴──────────────────────┤
                     │                                      ├──► LOUNGE (64..112)   │
                     │                                      │   sofas, bar, sales   │
              Z=64   └────────────┬──── opening ─────┬──────┘└──────────────────────┘
                                  │      LOBBY       │  spawn, reception, SOLD! logo
              Z=104               └──────────────────┘
```
- One hub, every area reachable on foot. No teleports, no loading screens. Exploration gates are physical doorways.
- Wayfinding: a gold floor inlay runs lobby → stage; hanging signs at every junction; each area has its own floor material and light colour so players know where they are; a zone title card fades in on entering an area.

## 3. Lighting plan
- Global: Future lighting, night outside (enclosed building), low ambient, gentle bloom (no glare), warm colour correction.
- Hall: warm pendants + wall washers; stage gets focused spotlights on the turntable; display wall is self-lit.
- Lounge: warmest, low pendants, backlit bar.
- Showroom: dark room, each case spot-lit (museum feel).
- Storage: cool fluorescent strips + warm amber sconces per door, denser haze, one flickering tube, featured unit lit from inside.
- Client zone controller tweens Atmosphere / ColorCorrection between presets per area.

## 4. Code structure (Rojo-friendly, see /src)
- `ServerStorage/SOLD_WorldBuilder` — edit-time builder modules that generate the static world (kept so the world can be rebuilt/edited by code). Not run in game.
- `ReplicatedStorage/SOLD/Shared` — Palette, Zones config, AuctionState folder (attributes, server-written).
- `ServerScriptService/SOLD/AuctionShowcase` — server-authoritative auction schedule (Stage 1: preview/announce cycle that drives the displays; real bidding is Stage 2).
- `StarterPlayerScripts/SOLD/WorldClient` — client-only visuals: zone presets + title card, ambient animations (turntable, flicker, dust), display rendering.
- CollectionService tags drive ambient behaviour (`SOLD_Spin`, `SOLD_Flicker`, `SOLD_Pulse`).

## 5. Performance budget
- Target < 5,000 parts total; decor is CanCollide/CanTouch/CanQuery off and CastShadow off; only key lights cast shadows.
- Interiors of closed storage units are not built. StreamingEnabled on.
- One client heartbeat loop for all ambient animation, throttled; no per-part scripts.

## 6. Stages
1. Visual foundation (this pass): hub, auction floor, lounge, showroom shell, expedition gallery, storage units, lighting, navigation, ambient life, display wall driven by server state.
2. Playable auction: lot generation, preview phase in the storage unit, inspection tools, bidding at podiums + phone, reveal camera, results.
3. Expansion: Attic, Shipwreck, item catalog, showroom player displays, phone UI.
4. Polish: sound, animation, device testing, multiplayer load testing.
