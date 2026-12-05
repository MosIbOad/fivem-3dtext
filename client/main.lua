local textLabels = {}
local cachedStreamedLabels = {}
local localNextId = -1
local currentDimension = 0

local DEG2RAD = math.pi / 180.0
local CAM_MARGIN = Config.Performance.camMarginDeg * DEG2RAD
local camCosThreshold = -1.0

local LOS_FLAGS = Config.Performance.losFlags
local LOS_INTERVAL = Config.Performance.losInterval
local LOS_MAX_PROBES_PER_FRAME = Config.Performance.losMaxProbesPerFrame
local LOS_END_OFFSET = Config.Performance.losEndOffset

local function buildClientLabel(id, data)
    local d = Config.Defaults
    local color = data.color or d.color
    local losEnabled = type(data.losVisible) == 'boolean' and data.losVisible or d.losVisible

    return {
        id = id,
        position = vector3(data.position.x, data.position.y, data.position.z),
        dimension = type(data.dimension) == 'number' and data.dimension or d.dimension,
        drawDistance = type(data.drawDistance) == 'number' and data.drawDistance or d.drawDistance,
        text = tostring(data.text or ''),
        scale = type(data.scale) == 'number' and data.scale or d.scale,
        secondScale = type(data.secondScale) == 'number' and data.secondScale or d.secondScale,
        font = type(data.font) == 'number' and data.font or d.font,
        color = {
            r = color.r or d.color.r,
            g = color.g or d.color.g,
            b = color.b or d.color.b,
            a = color.a or d.color.a
        },
        center = type(data.center) == 'boolean' and data.center or d.center,
        outline = type(data.outline) == 'boolean' and data.outline or d.outline,
        dropShadow = type(data.dropShadow) == 'boolean' and data.dropShadow or d.dropShadow,
        losEnabled = losEnabled,
        losVisible = not losEnabled,
        losHandle = 0,
        losLastCheck = 0
    }
end

local function draw3DText(x, y, z, label)
    SetDrawOrigin(x, y, z, 0)
    SetTextScale(label.scale, label.scale * label.secondScale)
    SetTextFont(label.font)
    SetTextProportional(1)
    SetTextColour(label.color.r, label.color.g, label.color.b, label.color.a)
    SetTextCentre(label.center)

    if label.outline then
        SetTextOutline()
    end
    if label.dropShadow then
        SetTextDropshadow(1, 0, 0, 0, 255)
    end

    SetTextEntry('STRING')
    AddTextComponentString(label.text)
    DrawText(0.0, 0.0)
    ClearDrawOrigin()
end

local function updateStreamedLabels()
    if next(textLabels) == nil then
        if #cachedStreamedLabels > 0 then
            cachedStreamedLabels = {}
        end
        return
    end

    local playerCoords = GetEntityCoords(PlayerPedId())
    local px, py, pz = playerCoords.x, playerCoords.y, playerCoords.z
    local visible = {}
    local count = 0

    for _, label in pairs(textLabels) do
        if label.dimension == currentDimension then
            local maxDist = label.drawDistance
            local dx = label.position.x - px
            local dy = label.position.y - py
            local dz = label.position.z - pz
            local distSq = dx * dx + dy * dy + dz * dz

            if distSq <= (maxDist * maxDist) then
                count = count + 1
                visible[count] = label
            end
        end
    end

    cachedStreamedLabels = visible
end

local function updateCameraParams()
    local vFov = GetFinalRenderedCamFov() * DEG2RAD
    local aspect = GetAspectRatio(false)
    local halfHFov = math.atan(math.tan(vFov * 0.5) * aspect)
    camCosThreshold = math.cos(math.min(halfHFov + CAM_MARGIN, math.pi))
end

local function updateLabelLos(label, now, cx, cy, cz, dist, probeBudget)
    if label.losHandle ~= 0 then
        local status, hit = GetShapeTestResult(label.losHandle)
        if status ~= 1 then
            local isBlocked = (hit == 1 or hit == true)
            label.losVisible = (status == 2) and (not isBlocked) or false
            label.losHandle = 0
            label.losLastCheck = now
        end
        return
    end

    if probeBudget.left <= 0 then return end
    if (now - label.losLastCheck) < LOS_INTERVAL then return end

    local pos = label.position
    local k = dist > LOS_END_OFFSET and ((dist - LOS_END_OFFSET) / dist) or 0.0
    local ex = cx + (pos.x - cx) * k
    local ey = cy + (pos.y - cy) * k
    local ez = cz + (pos.z - cz) * k

    label.losHandle = StartShapeTestLosProbe(cx, cy, cz, ex, ey, ez, LOS_FLAGS, PlayerPedId(), 7)
    probeBudget.left = probeBudget.left - 1
end

local function applyPatch(label, patch)
    if patch.position then
        label.position = vector3(patch.position.x, patch.position.y, patch.position.z)
    end
    if type(patch.dimension) == 'number' then label.dimension = patch.dimension end
    if type(patch.drawDistance) == 'number' then label.drawDistance = patch.drawDistance end
    if type(patch.text) == 'string' then label.text = patch.text end
    if type(patch.scale) == 'number' then label.scale = patch.scale end
    if type(patch.secondScale) == 'number' then label.secondScale = patch.secondScale end
    if type(patch.font) == 'number' then label.font = patch.font end
    if type(patch.color) == 'table' then
        label.color = {
            r = patch.color.r or label.color.r,
            g = patch.color.g or label.color.g,
            b = patch.color.b or label.color.b,
            a = patch.color.a or label.color.a
        }
    end
    if type(patch.center) == 'boolean' then label.center = patch.center end
    if type(patch.outline) == 'boolean' then label.outline = patch.outline end
    if type(patch.dropShadow) == 'boolean' then label.dropShadow = patch.dropShadow end

    if type(patch.losVisible) == 'boolean' then
        label.losEnabled = patch.losVisible
        if not patch.losVisible then
            label.losVisible = true
            label.losHandle = 0
        else
            label.losVisible = false
            label.losLastCheck = 0
        end
    end
end

-- Client-side yerel label oluşturma (Negatif ID ile server ID'leriyle çakışmaz)
local function CreateLocalLabel(data)
    if type(data) ~= 'table' or not data.position then
        return nil
    end

    local id = localNextId
    localNextId = localNextId - 1

    textLabels[id] = buildClientLabel(id, data)
    updateStreamedLabels()
    return id
end

local function UpdateLocalLabel(id, patch)
    local label = textLabels[id]
    if not label or id > 0 or type(patch) ~= 'table' then
        return false
    end

    applyPatch(label, patch)
    updateStreamedLabels()
    return true
end

local function DeleteLocalLabel(id)
    if not textLabels[id] or id > 0 then
        return false
    end

    textLabels[id] = nil
    updateStreamedLabels()
    return true
end

local function GetClientLabel(id)
    return textLabels[id]
end

-- Server Senkronizasyon Eventleri
RegisterNetEvent('3dtext:client:syncAll', function(serverLabels)
    for id in pairs(textLabels) do
        if id > 0 then
            textLabels[id] = nil
        end
    end

    for id, data in pairs(serverLabels) do
        textLabels[id] = buildClientLabel(id, data)
    end

    updateStreamedLabels()
end)

RegisterNetEvent('3dtext:client:create', function(data)
    if not data or not data.id then return end
    textLabels[data.id] = buildClientLabel(data.id, data)
    updateStreamedLabels()
end)

RegisterNetEvent('3dtext:client:update', function(id, patch)
    local label = textLabels[id]
    if not label then return end
    applyPatch(label, patch)
    updateStreamedLabels()
end)

RegisterNetEvent('3dtext:client:delete', function(id)
    if not textLabels[id] then return end
    textLabels[id] = nil
    updateStreamedLabels()
end)

-- Event for optional Routing Bucket / Dimension synchronisation
RegisterNetEvent('3dtext:client:setDimension', function(dim)
    if type(dim) == 'number' then
        currentDimension = dim
        updateStreamedLabels()
    end
end)

-- 300 ms Pool and Camera Parameter Update Cycle
CreateThread(function()
    updateCameraParams()
    TriggerServerEvent('3dtext:server:requestSync')

    while true do
        updateStreamedLabels()
        updateCameraParams()
        Wait(Config.Performance.streamInterval)
    end
end)

-- Main Render Loop (Sleeps if there is no active streamed label -> 0.00ms resmon)
CreateThread(function()
    local probeBudget = { left = 0 }

    while true do
        local len = #cachedStreamedLabels
        if len == 0 then
            Wait(250)
        else
            local now = GetGameTimer()
            probeBudget.left = LOS_MAX_PROBES_PER_FRAME

            local camCoord = GetFinalRenderedCamCoord()
            local cx, cy, cz = camCoord.x, camCoord.y, camCoord.z

            local camRot = GetFinalRenderedCamRot(2)
            local radX = camRot.x * DEG2RAD
            local radZ = camRot.z * DEG2RAD
            local cosX = math.cos(radX)
            local fx = -math.sin(radZ) * cosX
            local fy = math.cos(radZ) * cosX
            local fz = math.sin(radX)

            for i = 1, len do
                local label = cachedStreamedLabels[i]
                local pos = label.position
                local x, y, z = pos.x, pos.y, pos.z

                local dx = x - cx
                local dy = y - cy
                local dz = z - cz
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz)

                if dist > 0.1 and (dx * fx + dy * fy + dz * fz) < (camCosThreshold * dist) then
                    if label.losEnabled then
                        label.losVisible = false
                    end
                else
                    local canDraw = true
                    if label.losEnabled then
                        updateLabelLos(label, now, cx, cy, cz, dist, probeBudget)
                        canDraw = label.losVisible
                    end

                    if canDraw then
                        draw3DText(x, y, z, label)
                    end
                end
            end

            Wait(0)
        end
    end
end)

exports('CreateLabel', CreateLocalLabel)
exports('UpdateLabel', UpdateLocalLabel)
exports('DeleteLabel', DeleteLocalLabel)
exports('GetLabel', GetClientLabel)