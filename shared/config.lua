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