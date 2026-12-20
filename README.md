# Roblox Shop System

A ready-to-use shop for Roblox games: in-game currency, a trail shop with an inventory, DataStore saving and a full animated UI built from code. Written in Luau.

## Demo

[![Roblox Shop System demo](https://img.youtube.com/vi/BnRIO0o9rC8/maxresdefault.jpg)](https://youtu.be/BnRIO0o9rC8)

▶ Watch on YouTube: https://youtu.be/BnRIO0o9rC8

## Features

**Server (secure)**
- Coins, owned items and the equipped item saved with DataStore (retries, autosave, save on leave and on server shutdown)
- Every purchase and equip is checked on the server: item exists, enough coins, not owned yet, anti-spam limit
- Progress is never overwritten if loading failed
- Coins shown in the player list (leaderstats)
- Equipped trail is put on the character and comes back after respawn

**UI (built from code, nothing to set up by hand)**
- Coin counter with count-up animation and a Shop button (or press **B**)
- Shop window with **Shop** / **Inventory** tabs and item cards
- Buy / Equip / Equipped states, unaffordable items greyed out
- Toast messages ("Purchased Lava Trail!", "Not enough coins")
- Open/close, hover and press animations
- Scales down automatically for phones and small screens

## Files

| File | Type | Put it in |
| --- | --- | --- |
| `src/ReplicatedStorage/ShopConfig.lua` | ModuleScript named `ShopConfig` | ReplicatedStorage |
| `src/ServerScriptService/ShopServer.server.lua` | Script | ServerScriptService |
| `src/StarterPlayerScripts/ShopClient.client.lua` | LocalScript | StarterPlayer › StarterPlayerScripts |

## Setup in Roblox Studio

1. Create the three scripts from the table above and paste the code into each. The ModuleScript must be named exactly `ShopConfig`.
2. To test saving in Studio: **Game Settings › Security › Enable Studio Access to API Services** (the game must be published).
3. Press Play.

Using Rojo? `default.project.json` maps everything to the right place: `rojo serve`.

## Customizing

Everything is in `ShopConfig`: starting coins, income, and the item list. Add an item with one line:

```lua
{ Id = "trail_ice", Name = "Ice Trail", Price = 300, Description = "Frozen cold.", Color = Color3.fromRGB(150, 220, 255) },
```

---

Custom Roblox systems on request: shops, inventories, data saving, UI.
