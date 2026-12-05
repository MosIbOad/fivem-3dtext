local labels = {}
local nextId = 1

local function mergeDefaults(data)
    local d = Config.Defaults
    local color = data.color or d.color

    return {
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
        losVisible = type(data.losVisible) == 'boolean' and data.losVisible or d.losVisible
    }
end

local function CreateLabel(data)
    if type(data) ~= 'table' or not data.position then
        return nil
    end

    local id = nextId
    nextId = nextId + 1

    local label = mergeDefaults(data)
    label.id = id
    label.invoker = GetInvokingResource()

    labels[id] = label
    TriggerClientEvent('3dtext:client:create', -1, label)

    return id
end

local function UpdateLabel(id, patch)
    local label = labels[id]
    if not label or type(patch) ~= 'table' then
        return false
    end

    local validPatch = {}

    if patch.position then
        label.position = vector3(patch.position.x, patch.position.y, patch.position.z)
        validPatch.position = label.position
    end
    if type(patch.dimension) == 'number' then
        label.dimension = patch.dimension
        validPatch.dimension = patch.dimension
    end
    if type(patch.drawDistance) == 'number' then
        label.drawDistance = patch.drawDistance
        validPatch.drawDistance = patch.drawDistance
    end
    if type(patch.text) == 'string' then
        label.text = patch.text
        validPatch.text = patch.text
    end
    if type(patch.scale) == 'number' then
        label.scale = patch.scale
        validPatch.scale = patch.scale
    end
    if type(patch.secondScale) == 'number' then
        label.secondScale = patch.secondScale
        validPatch.secondScale = patch.secondScale
    end
    if type(patch.font) == 'number' then
        label.font = patch.font
        validPatch.font = patch.font
    end
    if type(patch.color) == 'table' then
        label.color = {
            r = patch.color.r or label.color.r,
            g = patch.color.g or label.color.g,
            b = patch.color.b or label.color.b,
            a = patch.color.a or label.color.a
        }
        validPatch.color = label.color
    end
    if type(patch.center) == 'boolean' then
        label.center = patch.center
        validPatch.center = patch.center
    end
    if type(patch.outline) == 'boolean' then
        label.outline = patch.outline
        validPatch.outline = patch.outline
    end
    if type(patch.dropShadow) == 'boolean' then
        label.dropShadow = patch.dropShadow
        validPatch.dropShadow = patch.dropShadow
    end
    if type(patch.losVisible) == 'boolean' then
        label.losVisible = patch.losVisible
        validPatch.losVisible = patch.losVisible
    end

    if next(validPatch) ~= nil then
        TriggerClientEvent('3dtext:client:update', -1, id, validPatch)
    end

    return true
end

local function DeleteLabel(id)
    if not labels[id] then
        return false
    end

    labels[id] = nil
    TriggerClientEvent('3dtext:client:delete', -1, id)
    return true
end

local function GetLabel(id)
    return labels[id]
end

local function GetAllLabels()
    return labels
end

local syncedPlayers = {}

RegisterNetEvent('3dtext:server:requestSync', function()
    local src = source

    -- Prevent the same player from spamming the event
    if syncedPlayers[src] then
        return
    end
    syncedPlayers[src] = true

    -- Generate network traffic if the table is empty
    if next(labels) == nil then
        return
    end

    TriggerLatentClientEvent('3dtext:client:syncAll', src, Config.Performance.latentSyncBps, labels)
end)

AddEventHandler('playerDropped', function()
    local src = source
    syncedPlayers[src] = nil
end)

-- When another resource is stopped, clear the labels created by that resource
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then return end

    for id, label in pairs(labels) do
        if label.invoker == resourceName then
            DeleteLabel(id)
        end
    end
end)

exports('CreateLabel', CreateLabel)
exports('UpdateLabel', UpdateLabel)
exports('DeleteLabel', DeleteLabel)
exports('GetLabel', GetLabel)
exports('GetAllLabels', GetAllLabels)