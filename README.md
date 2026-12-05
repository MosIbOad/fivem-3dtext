# fivem-3dtext

A standalone, zero-dependency, high-performance 3D text label system for FiveM written in CfxLua (Lua 5.4). Built with bandwidth-throttled latent state synchronization, camera frustum culling, interval-based spatial pooling, and budgeted asynchronous Line-of-Sight (LOS) raycasting.

## Features

- **Framework-Agnostic:** Works out of the box on any FiveM server with zero external dependencies (ESX, QBCore, Qbox, or custom frameworks).
- **Client & Server API:** Create globally synchronized labels from the server or client-only local labels using a collision-free ID space (`> 0` for server, `< 0` for local client).
- **Latent Initial Sync:** Uses `TriggerLatentClientEvent` with configurable bandwidth throttling (`latentSyncBps`) when syncing large label pools to joining players, preventing reliable-channel congestion and network hitches.
- **Frustum Culling:** Skips native draw calls for labels outside the active camera view cone using dot-product math.
- **Budgeted Async LOS Raycasting:** Prevents labels from bleeding through walls and map objects using `StartShapeTestLosProbe` with per-frame probe budgets and per-label cooldowns.
- **Interval Spatial Pooling:** Filters labels by distance and dimension/routing bucket every `300ms` instead of iterating over the entire pool every frame.
- **Idle-Zero Overhead:** Automatically puts the render thread to sleep (`0.00ms` resmon) when no streamed labels are nearby.
- **Automatic Resource Cleanup:** Automatically removes server-created labels if the external resource that registered them is stopped or restarted.

---

## Installation

1. Download or clone this repository into your server's `resources` directory:
   ```bash
   git clone [https://github.com/MosIbOad/fivem-3dtext.git](https://github.com/MosIbOad/fivem-3dtext.git)
   ```
2. Ensure the folder is named `fivem-3dtext`.
3. Add the following line to your `server.cfg`:
   ```cfg
   ensure fivem-3dtext
   ```

---

## Configuration

All default visual properties and performance thresholds can be tuned in `shared/config.lua`:

```lua
Config = {}

Config.Defaults = {
    drawDistance = 15.0,
    dimension = 0,
    scale = 0.35,
    secondScale = 1.0,
    font = 0,
    color = { r = 255, g = 255, b = 255, a = 255 },
    center = true,
    outline = true,
    dropShadow = true,
    losVisible = true
}

Config.Performance = {
    streamInterval = 300,        -- Distance and dimension pooling interval (ms)
    camMarginDeg = 15.0,         -- Camera view frustum edge margin (degrees)
    losFlags = 1 | 16,           -- 1: Map, 16: Objects (Add | 256 to include foliage/trees)
    losInterval = 150,           -- Cooldown between raycast checks per label (ms)
    losMaxProbesPerFrame = 3,    -- Maximum new async raycast probes initiated per frame
    losEndOffset = 0.3,          -- Shorten raycast endpoint toward camera to prevent surface clipping (m)
    latentSyncBps = 50000        -- Max bandwidth for initial full sync (bytes/sec, ~50 KB/s)
}
```

---

## Label Options Schema

| Property | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `position` | `vector3` | **Required** | World coordinates of the 3D text label. |
| `text` | `string` | `""` | Text content to render (supports GTA formatting codes like `~g~`, `~w~`, `~n~`). |
| `drawDistance` | `number` | `15.0` | Maximum visibility distance in meters. |
| `dimension` | `number` | `0` | Virtual dimension / routing bucket ID. |
| `scale` | `number` | `0.35` | Primary horizontal/base text scale. |
| `secondScale` | `number` | `1.0` | Vertical scale multiplier (`scale * secondScale`). |
| `font` | `number` | `0` | GTA V font ID (`0`–`7`). |
| `color` | `table` | `{ r = 255, g = 255, b = 255, a = 255 }` | RGBA color table (`0`–`255`). |
| `center` | `boolean` | `true` | Centers the text horizontally on the anchor point. |
| `outline` | `boolean` | `true` | Renders a dark outline around characters. |
| `dropShadow` | `boolean` | `true` | Renders a drop shadow behind characters. |
| `losVisible` | `boolean` | `true` | When `true`, hides the label behind walls/objects via raycast checks. |

---

## Exports API

### Server Exports

Labels created on the server are automatically synced to all connected players and streamed to newly joining clients via `TriggerLatentClientEvent`.

#### `CreateLabel(data)`
Creates a synchronized 3D text label and returns its numeric `id`.
```lua
local labelId = exports['fivem-3dtext']:CreateLabel({
    position = vector3(215.76, -810.12, 30.73),
    text = '~g~[E]~w~ Open Garage',
    drawDistance = 12.0,
    dimension = 0,
    losVisible = true
})
```

#### `UpdateLabel(id, patch)`
Updates one or more properties on an existing label and syncs the delta to all clients. Returns `boolean`.
```lua
exports['fivem-3dtext']:UpdateLabel(labelId, {
    text = '~r~Garage Full',
    color = { r = 255, g = 80, b = 80, a = 255 }
})
```

#### `DeleteLabel(id)`
Deletes a synchronized label from the server and all clients. Returns `boolean`.
```lua
exports['fivem-3dtext']:DeleteLabel(labelId)
```

#### `GetLabel(id)`
Returns the server-side data table for a specific label ID, or `nil` if not found.
```lua
local label = exports['fivem-3dtext']:GetLabel(labelId)
```

#### `GetAllLabels()`
Returns a key-value table of all active server labels.
```lua
local allLabels = exports['fivem-3dtext']:GetAllLabels()
```

---

### Client Exports

Labels created on the client exist only for that specific player and use negative IDs (`-1`, `-2`, ...) so they never collide with server-issued IDs.

#### `CreateLabel(data)`
Creates a local 3D text label and returns its negative `id`.
```lua
local localId = exports['fivem-3dtext']:CreateLabel({
    position = vector3(-1037.5, -2737.8, 20.16),
    text = 'Personal Waypoint',
    scale = 0.4,
    losVisible = false
})
```

#### `UpdateLabel(id, patch)`
Updates a local client label. Returns `boolean`.
```lua
exports['fivem-3dtext']:UpdateLabel(localId, {
    text = 'Objective Reached'
})
```

#### `DeleteLabel(id)`
Removes a local client label. Returns `boolean`.
```lua
exports['fivem-3dtext']:DeleteLabel(localId)
```

#### `GetLabel(id)`
Returns the client-side data table for any active label (server or local) by ID.
```lua
local label = exports['fivem-3dtext']:GetLabel(localId)
```

---

## Dimension / Routing Bucket Sync

If your server uses FiveM routing buckets (`SetPlayerRoutingBucket`), notify the client whenever a player's bucket changes so dimension filtering stays accurate:

```lua
-- Server-side example when changing a player's routing bucket
SetPlayerRoutingBucket(playerId, newBucket)
TriggerClientEvent('3dtext:client:setDimension', playerId, newBucket)
```

---

## Architecture Overview

1. **Latent State Synchronization (`server/main.lua`):** On client initialization (`3dtext:server:requestSync`), the full label table is streamed via `TriggerLatentClientEvent` capped at `latentSyncBps` (with per-player spam protection), while subsequent single-label mutations use standard `TriggerClientEvent` deltas.
2. **Spatial & Dimension Filtering (`300ms` thread):** Filters the master label table by matching `dimension` and squared Euclidean distance (`dx² + dy² + dz² <= drawDistance²`), avoiding square-root calculations and per-frame table allocations.
3. **Frustum Culling (Render thread):** Computes the camera's forward vector once per frame (`GetFinalRenderedCamCoord` & `GetFinalRenderedCamRot`) and checks each streamed label against `cos(halfHFov + margin)`. Labels outside the camera cone are skipped before any text or raycast natives are called.
4. **Budgeted Async LOS (Render thread):** Dispatches at most `losMaxProbesPerFrame` asynchronous shape tests per frame (`StartShapeTestLosProbe`) and polls results on subsequent frames (`GetShapeTestResult`), preventing frame spikes even in dense label clusters.

---

## License

MIT License — feel free to use, modify, and distribute in your own projects.