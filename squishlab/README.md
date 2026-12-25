# Squish Lab (slime, squishy and hand spinner maker)

Separate game. Never install into the FruitBound place.

## Where each file goes (new empty Baseplate place)
| File | Roblox location | Type |
|---|---|---|
| `src/ReplicatedStorage/SquishLab/Config.lua` | ReplicatedStorage > Folder `SquishLab` > `Config` | ModuleScript |
| `src/ReplicatedStorage/SquishLab/ToyBuilder.lua` | ReplicatedStorage > `SquishLab` > `ToyBuilder` | ModuleScript |
| `src/ServerScriptService/SquishLabServer/DataService.lua` | ServerScriptService > Folder `SquishLabServer` > `DataService` | ModuleScript |
| `src/ServerScriptService/SquishLabServer/Main.server.lua` | ServerScriptService > `SquishLabServer` > `Main` | Script |
| `src/StarterPlayerScripts/SquishLabClient.client.lua` | StarterPlayer > StarterPlayerScripts > `SquishLabClient` | LocalScript |

## v1
- Toy Maker: Slime (Glossy/Clear/Matte/Glow), Squishy (Bun/Block/Mochi with a cute face), Hand Spinner (2/3/4 arms).
- 12 colors and 7 add-ins (glitter, foam beads, sprinkles, star sparkle, LED, rainbow); premium ones unlock with coins (tap twice to buy).
- Name your toy (text filtered). Live 3D preview you can tap to squish or spin.
- Play: equip a toy and tap/click. Slime squishes, hold then release to stretch; squishy squashes and bounces; spinner spins up and slows down. Every play earns coins (server rate-limited). Other players see your toy react.
- Collection of up to 30 toys with Play and Recycle (50% refund, tap twice).
- DataStore saving: UpdateAsync, session lock, retries, autosave 60s, BindToClose; kicks instead of handing out blank data.
- Sounds: put sound ids in `Config.Sounds` (left empty on purpose).

## Testing
Studio needs Game Settings > Security > "Enable Studio Access to API Services" on, or set `Config.MOCK_DATA = true` only for the test, then back to `false`.
