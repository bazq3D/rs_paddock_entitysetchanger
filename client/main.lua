local currentInteriorCoords = nil
local isUIOpen = false
local isGlobalInteriorsLoaded = false

local clientSavedStates = {} -- Cache of all saved states from server, indexed by staticKey
local loadedInteriors = {} -- Tracks currently loaded MLO interior IDs: [staticKey] = interiorId

-- 🛡️ Mandatory Debug Helper (Rule 7, 11)
local function dbg(msg)
    if Config.Debug then
        -- bazq style formatted debug print
        print(("^4[bazq-rs_paddock_entitysetchanger] ^7%s"):format(msg))
    end
end

-- Notification Helper
local function showNotification(msg, nType)
    nType = nType or "info"
    if GetResourceState('ox_lib') == 'started' then
        exports.ox_lib:notify({
            title = T('notification_title'),
            description = msg,
            type = nType
        })
    else
        BeginTextCommandThefeedPost("STRING")
        AddTextComponentSubstringPlayerName(msg)
        EndTextCommandThefeedPostTicker(false, true)
    end
end

-- Helper to resolve a set of coordinates to a static unique key
local function getStaticKeyForCoords(coords)
    -- 1. Check proximity to presets in Config.Presets
    for presetKey, presetData in pairs(Config.Presets) do
        if presetData.coords and presetData.radius then
            local dist = #(coords - presetData.coords)
            if dist <= presetData.radius then
                return presetKey
            end
        end
    end
    
    -- 2. If no preset matches, generate a coordinates-based static key
    local x = math.floor(coords.x + 0.5)
    local y = math.floor(coords.y + 0.5)
    local z = math.floor(coords.z + 0.5)
    return ("custom_%d_%d_%d"):format(x, y, z)
end

-- Helper to apply saved states to a dynamic interior ID
local function applySavedStatesToInterior(interiorId, staticKey)
    local data = clientSavedStates[staticKey]
    if not data or not data.states then 
        -- If no saved states in DB, check if it's a preset and apply defaults
        if Config.Presets[staticKey] then
            local preset = Config.Presets[staticKey]
            dbg(("Applying default preset sets for %s (Interior %d)"):format(staticKey, interiorId))
            -- Deactivate all shared entity sets first to ensure only the default one is active
            for _, set in ipairs(Config.SharedEntitySets) do
                if set.name == preset.defaultEntitySet then
                    ActivateInteriorEntitySet(interiorId, set.name)
                else
                    DeactivateInteriorEntitySet(interiorId, set.name)
                end
            end
            RefreshInterior(interiorId)
        end
        return 
    end

    dbg(("Applying saved states for %s (Interior %d)"):format(staticKey, interiorId))
    local appliedCount = 0
    for setName, active in pairs(data.states) do
        if active then
            ActivateInteriorEntitySet(interiorId, setName)
            dbg(("Activated: %s"):format(setName))
        else
            DeactivateInteriorEntitySet(interiorId, setName)
            dbg(("Deactivated: %s"):format(setName))
        end
        appliedCount = appliedCount + 1
    end

    if appliedCount > 0 then
        RefreshInterior(interiorId)
        dbg(("Refreshed interior %d after applying %d sets"):format(interiorId, appliedCount))
    end
end

-- Optimized Background Proximity Thread (Rule 8 - sleep when not in use / 0.00ms impact)
CreateThread(function()
    while true do
        if isGlobalInteriorsLoaded then
            -- Loop through all presets
            for presetKey, presetData in pairs(Config.Presets) do
                if presetData.coords then
                    local interiorId = GetInteriorAtCoords(presetData.coords.x, presetData.coords.y, presetData.coords.z)
                    if interiorId ~= 0 then
                        if loadedInteriors[presetKey] ~= interiorId then
                            dbg(("Detected loaded interior %d for preset %s. Applying states..."):format(interiorId, presetKey))
                            applySavedStatesToInterior(interiorId, presetKey)
                            loadedInteriors[presetKey] = interiorId
                        end
                    else
                        loadedInteriors[presetKey] = nil
                    end
                end
            end
            
            -- Also check any custom interiors saved in the database
            for staticKey, data in pairs(clientSavedStates) do
                if not Config.Presets[staticKey] and data.coords then
                    local dbCoords = vec3(data.coords.x, data.coords.y, data.coords.z)
                    local interiorId = GetInteriorAtCoords(dbCoords.x, dbCoords.y, dbCoords.z)
                    if interiorId ~= 0 then
                        if loadedInteriors[staticKey] ~= interiorId then
                            dbg(("Detected loaded custom interior %d for %s. Applying states..."):format(interiorId, staticKey))
                            applySavedStatesToInterior(interiorId, staticKey)
                            loadedInteriors[staticKey] = interiorId
                        end
                    else
                        loadedInteriors[staticKey] = nil
                    end
                end
            end
            
            Wait(2500)
        else
            Wait(250)
        end
    end
end)

-- Sunucu açılışında veya oyuncu girdiğinde TÜM interiorları tek seferde yükleyen yeni fonksiyon
RegisterNetEvent('rs_paddock_entitysetchanger:client:LoadAllInteriorsOnStart', function(allSavedStates)
    clientSavedStates = allSavedStates or {}
    isGlobalInteriorsLoaded = true
    dbg("Loaded all saved interior states from server database.")
    
    -- Reset tracking so proximity thread re-evaluates and applies states
    loadedInteriors = {}
end)

-- Kayıtları sunucudan talep etme tetikleyicileri
AddEventHandler('onClientResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    Wait(200)
    TriggerServerEvent('rs_paddock_entitysetchanger:server:RequestAllInteriors')
end)

-- Check if player has permission to open UI
local function checkPermission(callback)
    TriggerServerCallback('rs_paddock_entitysetchanger:server:CheckPermissions', function(hasPerm)
        callback(hasPerm)
    end)
end

-- Open Editor UI Function
local function openEditorUI()
    if isUIOpen then return end
    
    local ped = PlayerPedId()
    local interiorId = GetInteriorFromEntity(ped)
    
    if interiorId == 0 then
        showNotification(T('not_in_interior'), "error")
        return
    end

    checkPermission(function(allowed)
        if not allowed then
            showNotification(T('no_permission'), "error")
            return
        end

        local coords = GetEntityCoords(ped)
        currentInteriorCoords = coords
        
        local staticKey = getStaticKeyForCoords(coords)
        dbg(("Opening editor for interior: %d (static key: %s) at %s"):format(interiorId, staticKey, tostring(coords)))
        
        TriggerServerCallback('rs_paddock_entitysetchanger:server:GetInteriorDetails', function(details)
            local uiData = {
                interiorId = interiorId,
                coords = { x = math.floor(coords.x * 100) / 100, y = math.floor(coords.y * 100) / 100, z = math.floor(coords.z * 100) / 100 },
                entitySets = {},
                presets = {},
                allStates = clientSavedStates, -- Send all saved states to NUI
                autoPresetKey = "",
                locales = Locales[Config.Locale or 'en']
            }
            
            for key, data in pairs(Config.Presets) do
                uiData.presets[key] = {
                    label = data.label,
                    defaultEntitySet = data.defaultEntitySet
                }
                if key == staticKey then
                    uiData.autoPresetKey = key
                end
            end
            
            local inserted = {}
            -- 1. Insert all shared entitysets in their config order
            for _, set in ipairs(Config.SharedEntitySets) do
                local isActive = IsInteriorEntitySetActive(interiorId, set.name)
                table.insert(uiData.entitySets, {
                    name = set.name,
                    label = set.label,
                    category = set.category or T('ui_category_custom'),
                    active = isActive
                })
                inserted[set.name] = true
            end
            
            -- 2. Insert any custom entitysets from database
            if details and details.entitySets then
                for setName, setDetails in pairs(details.entitySets) do
                    if not inserted[setName] then
                        local isActive = IsInteriorEntitySetActive(interiorId, setName)
                        table.insert(uiData.entitySets, {
                            name = setName,
                            label = setDetails.label or setName,
                            category = setDetails.category or T('ui_category_custom'),
                            active = isActive
                        })
                        inserted[setName] = true
                    end
                end
            end

            isUIOpen = true
            SetNuiFocus(true, true)
            SendNUIMessage({
                action = "openUI",
                data = uiData
            })
        end, staticKey)
    end)
end

-- Register Command
RegisterCommand(Config.CommandName, function()
    openEditorUI()
end, false)

TriggerEvent('chat:addSuggestion', '/' .. Config.CommandName, Config.CommandSuggestion, {})

-- NUI Callbacks
RegisterNUICallback('closeUI', function(data, cb)
    SetNuiFocus(false, false)
    isUIOpen = false
    cb('ok')
end)

RegisterNUICallback('toggleEntitySet', function(data, cb)
    local interiorId = tonumber(data.interiorId)
    local setName = data.setName
    local state = data.state
    
    if interiorId and setName then
        if state then
            -- If activating a shared entityset, deactivate other shared ones locally first
            local isShared = false
            for _, set in ipairs(Config.SharedEntitySets) do
                if set.name == setName then
                    isShared = true
                    break
                end
            end
            
            if isShared then
                for _, set in ipairs(Config.SharedEntitySets) do
                    if set.name ~= setName then
                        DeactivateInteriorEntitySet(interiorId, set.name)
                    end
                end
            end
            ActivateInteriorEntitySet(interiorId, setName)
        else
            DeactivateInteriorEntitySet(interiorId, setName)
        end
        RefreshInterior(interiorId)
        
        local activeCoords = currentInteriorCoords or GetEntityCoords(PlayerPedId())
        local staticKey = getStaticKeyForCoords(activeCoords)
        TriggerServerEvent('rs_paddock_entitysetchanger:server:UpdateEntitySetState', staticKey, activeCoords, setName, state)
        showNotification(T('set_toggled', setName, state and T('ui_active') or T('ui_inactive')), "success")
    end
    cb('ok')
end)


RegisterNUICallback('saveToDatabase', function(data, cb)
    TriggerServerEvent('rs_paddock_entitysetchanger:server:SaveDatabase')
    cb('ok')
end)

RegisterNUICallback('teleportToPreset', function(data, cb)
    local presetKey = data.presetKey
    if presetKey and Config.Presets[presetKey] then
        local coords = Config.Presets[presetKey].coords
        local ped = PlayerPedId()
        
        CreateThread(function()
            DoScreenFadeOut(500)
            while not IsScreenFadedOut() do Wait(10) end
            
            SetEntityCoords(ped, coords.x, coords.y, coords.z, false, false, false, true)
            
            Wait(1000)
            DoScreenFadeIn(500)
        end)
        
        showNotification("Teleporting to " .. Config.Presets[presetKey].label, "success")
        cb({ success = true })
    else
        cb({ success = false })
    end
end)

-- Sync Event from Server
RegisterNetEvent('rs_paddock_entitysetchanger:client:SyncEntitySetState', function(staticKey, setName, state)
    -- Update client cache
    if not clientSavedStates[staticKey] then
        clientSavedStates[staticKey] = {
            staticKey = staticKey,
            states = {}
        }
    end
    clientSavedStates[staticKey].states[setName] = state
    
    -- Apply immediately to currently loaded interior matching this staticKey
    local coords = nil
    if Config.Presets[staticKey] then
        coords = Config.Presets[staticKey].coords
    elseif clientSavedStates[staticKey] and clientSavedStates[staticKey].coords then
        local c = clientSavedStates[staticKey].coords
        coords = vec3(c.x, c.y, c.z)
    end
    
    if coords then
        local interiorId = GetInteriorAtCoords(coords.x, coords.y, coords.z)
        if interiorId ~= 0 then
            if state then
                ActivateInteriorEntitySet(interiorId, setName)
            else
                DeactivateInteriorEntitySet(interiorId, setName)
            end
            RefreshInterior(interiorId)
            dbg(("Synced and applied state for %s: %s -> %s"):format(staticKey, setName, tostring(state)))
        end
    end
end)

RegisterNetEvent('rs_paddock_entitysetchanger:client:Notify', function(msg, nType)
    showNotification(msg, nType)
end)

-- Standalone wrapper for callbacks
function TriggerServerCallback(name, cb, ...)
    local requestId = math.random(111111, 999999)
    local eventName = 'rs_paddock_entitysetchanger:client:callback:' .. requestId
    local eventHandler
    eventHandler = RegisterNetEvent(eventName, function(result)
        RemoveEventHandler(eventHandler)
        cb(result)
    end)
    TriggerServerEvent('rs_paddock_entitysetchanger:server:triggerCallback', name, requestId, ...)
end