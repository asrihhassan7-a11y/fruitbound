# Fidget Factory

Design a toy, roll its rarity, then load it into your factory as the blueprint a machine mass-produces.
Separate game: never install it into the Fruitbound place.

## Play it
Open `FidgetFactory.rbxl` in Roblox Studio and press Play. The map, scripts and lighting are already in it.
Saving in Studio needs Game Settings > Security > Enable Studio Access to API Services. Without it the game still runs, unsaved.
Studio uses its own save store, so testing never touches real players.

To update the live game, publish this place over the old Squish Lab place. The save store name is unchanged, so v1 players
keep coins, toys, supplies and unlocks. Set the server size to 8 (one factory per player).

## What you need to fill in (`src/shared/Config.luau`)
- `Icons`: upload the PNGs in `icons/` and paste the ids. Until then emoji are shown.
- `Passes`: create the game passes and paste the ids. Id 0 hides a pass.
- `Badges`: create badges and paste the ids. Id 0 skips a badge.
- `Sounds.Music`: a track you have permission to use. Other sounds ship with Roblox.

## Layout
| Folder | Goes to |
|---|---|
| `src/shared` | ReplicatedStorage.FidgetFactory (config, formulas, toy models) |
| `src/server` | ServerScriptService.FidgetServer (`Main` is the only server Script, `Logic` holds every rule) |
| `src/client` | StarterPlayerScripts.FidgetClient |

## Rebuild and test (needs [Lune](https://lune-org.github.io/docs))
```
lune run tools/build        # src -> FidgetFactory.rbxl (overwrites it, including map edits made in Studio)
lune run tools/test_rules   # rules, hostile input, v1 migration, pacing
lune run tools/test_fuzz    # two robots press everything at random, the save must stay healthy
lune run tools/test_live    # real server + client scripts against a simulated engine
```
The simulated engine checks logic, class, property and enum names. It does not replace playing in Studio and on a phone.

## Decisions
| Topic | Choice |
|---|---|
| A day | UTC day; missing one restarts the gift streak |
| Full toy box | Crafting and the day 7 gift are refused, nothing is spent |
| Offline income | 30% rate, up to 4 hours |
| Rebirth | Resets coins, machines, upgrades. Keeps toys, unlocks, supplies, Toy Box, Toy Book |
| Fusing | Uses the two cheapest matching toys, never locked or factory ones; stops at Mythic |
| Customer orders | 3 at a time, for your newest three toy types. The cheapest matching toy is handed over, never a locked or factory one |
| Potions | Only from orders, never sold. 10 minutes each, stack to an hour, keep running while offline |
| Trading | 6 toys a side. Any change clears both "Ready"s; 3 second countdown. You can only receive toy types you have unlocked |
| Friends | +10% factory income per friend in the server, up to 5 |
| Pets | Coins only, odds on the egg. 3 different pets follow; bonuses add to factory income and tap coins, not luck. 3 alike make a golden one (2x). They survive rebirth and can't be traded |
| Capsules | One every 15 s, at most 6 on the map. First to touch it gets it. 6% are golden (8x). A full Party Meter rains 6 + 2 per player |
| Play gifts | Minutes played per UTC day; unopened gifts are lost at midnight UTC |
| Likes | Once per factory per day; both players get a few coins |
| Party Meter | 600 taps per player in the server (a new toy counts as 10) starts a bonus event. It never overlaps another event |
| Phones | Touch devices draw simpler belt toys and pets at shorter range; belts move every second frame |
| Big and Giant toys | 5% and 0.4% of mixes, 1.5x and 5x value. Not raised by luck. "Sell to...", fusing and orders never use them up (same for Golden and Galaxy); belts cap the size at 1.6x |
| Giant spinner | Anyone can push it (max every 0.6s); each push is worth 3 taps on the Party Meter |
| Day and night | 10-minute loop, 1.5 minutes of it night, same for everyone. Turning off "Fancy effects" keeps it day |
| Reveal | The rarity climbs one step at a time over a black outline; one tap skips it, Reduced Motion turns it off |
| Order customers | Each player sees their own three waiting at the Order Desk. Client side picture only |
| Showcase | The most valuable toy you own turns above your entrance; everyone sees it |
| Test report | Only in Studio: a box bottom right lists errors 8 s after Play. Players never see it |
| Titles | Over the head, from rebirths only: Rookie, Maker 1, Expert 2, Master 3, Legend 5, King 8 |
| Trampoline | Just for fun, no coins. It bounces you on your own device |
| Map size | Kept small on purpose: 176 x 240 studs. Leaderboards sit above the shops |
| Robux | No pass changes luck, so crafting is never a paid random item. Odds are shown anyway |

## What stops cheating
| Attack | Stopped by |
|---|---|
| Double-submitting a craft | Name filtering (which waits) runs first; the check and the charge then happen together |
| Fake ids, negative or NaN amounts, huge strings | Checked in `Logic`, covered by tests |
| Request floods, auto-clickers | Token bucket on requests, 0.25 s limit on play rewards |
| Server hopping or rejoining to duplicate | Session lock; a rejoin waits for the last save |
| Save outage | Player is kicked instead of being given a blank save |
| Pulling a toy out at the last second of a trade | Any change stops the countdown; everything is checked again at the swap |
| Duplicating by trading | The swap moves both sides or neither, then both players save at once. If Roblox fails one of those two saves and the server also crashes, a copy or a loss is still possible |
| Faked capsule touches | The server checks the player is really within 14 studs |
| Edited client odds, prices, coins | The server computes all of them |
