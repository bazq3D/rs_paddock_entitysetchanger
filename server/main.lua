local interiorDb = {}
local dbSavePending = false

-- 🛡️ Mandatory Debug Helper (Rule 7, 11)
local function dbg(msg)
    if Config.Debug then
        -- bazq style formatted debug print
        print(("^4[bazq-rs_paddock_entitysetchanger] ^7%s"):format(msg))
    end
end

-- Helper to check if a string is purely numeric (legacy dynamic ID)
local function isNumericString(str)
    return str:match("^%d+$") ~= nil
end

-- Utility to get table size
local function table_size(t)
    local count = 0
    for _ in pairs(t) do count = count + 1 end
    return count
end

-- Database Saving
local function saveDatabase()
    if not dbSavePending then return end
    local content = json.encode(interiorDb, { indent = true })
    local success = SaveResourceFile(GetCurrentResourceName(), "data/interiors.json", content, -1)
    if success then
        dbg("Database saved successfully to data/interiors.json")
        dbSavePending = false
    else
        dbg("ERROR: Failed to save database to data/interiors.json")
    end
end

-- Queue database save (debounced)
local function queueSave()
    if dbSavePending then return end
    dbSavePending = true
    SetTimeout(5000, function()
        saveDatabase()
    end)
end

-- Database Loading & Migration
local function loadDatabase()
    local fileContent = LoadResourceFile(GetCurrentResourceName(), "data/interiors.json")
    if fileContent then
        local success, data = pcall(json.decode, fileContent)
        if success and data then
            interiorDb = data
            dbg("Loaded " .. tostring(table_size(interiorDb)) .. " saved interiors from database.")
            
            -- Database migration: Migrate old numeric dynamic interiorId keys to static keys
            local migrated = false
            local newDb = {}
            for key, val in pairs(interiorDb) do
                if isNumericString(key) then
                    local targetKey = nil
                    
                    -- Match by coordinates to a preset in config
                    if val.coords then
                        local coords = vec3(val.coords.x, val.coords.y, val.coords.z)
                        for presetKey, presetData in pairs(Config.Presets) do
                            local presetCoords = presetData.coords
                            local dist = #(coords - presetCoords)
                            if dist <= 25.0 then
                                targetKey = presetKey
                                break
                            end
                        end
                        
                        -- If no preset matches, create a coordinate-based static key
                        if not targetKey then
                            targetKey = ("custom_%d_%d_%d"):format(
                                math.floor(coords.x + 0.5),
                                math.floor(coords.y + 0.5),
                                math.floor(coords.z + 0.5)
                            )
                        end
                    end
                    
                    if targetKey then
                        dbg(("Migrating legacy interior ID key '%s' to static key '%s'"):format(key, targetKey))
                        if not newDb[targetKey] then
                            newDb[targetKey] = val
                            newDb[targetKey].staticKey = targetKey
                        else
                            -- Merge if multiple legacy keys map to the same static key
                            newDb[targetKey].states = newDb[targetKey].states or {}
                            newDb[targetKey].entitySets = newDb[targetKey].entitySets or {}
                            for k, v in pairs(val.states or {}) do
                                newDb[targetKey].states[k] = v
                            end
                            for k, v in pairs(val.entitySets or {}) do
                                newDb[targetKey].entitySets[k] = v
                            end
                        end
                        migrated = true
                    else
                        newDb[key] = val
                    end
                else
                    newDb[key] = val
                end
            end
            
            if migrated then
                interiorDb = newDb
                dbSavePending = true
                saveDatabase()
                dbg("Database successfully migrated to static key architecture and saved.")
            end
        end
    else
        dbg("data/interiors.json not found. Initializing empty database.")
        interiorDb = {}
    end
end

-- Send database state to player
local function sendAllInteriorsToPlayer(src)
    if not src then return end
    TriggerClientEvent('rs_paddock_entitysetchanger:client:LoadAllInteriorsOnStart', src, interiorDb)
end

-- Player data request event
RegisterNetEvent('rs_paddock_entitysetchanger:server:RequestAllInteriors', function()
    sendAllInteriorsToPlayer(source)
end)

-- Check player permissions using native ACE
local function hasPermission(source)
    if Config.UseAcePermissions then
        if Config.AcePermissions then
            for _, permission in ipairs(Config.AcePermissions) do
                if IsPlayerAceAllowed(source, permission) then
                    return true
                end
            end
        end
        return false
    end
    return true
end

-- Server Callback Registry
local serverCallbacks = {}
function RegisterServerCallback(name, handler)
    serverCallbacks[name] = handler
end

-- Callback trigger event
RegisterNetEvent('rs_paddock_entitysetchanger:server:triggerCallback', function(name, requestId, ...)
    local source = source
    if serverCallbacks[name] then
        serverCallbacks[name](source, function(...)
            TriggerClientEvent('rs_paddock_entitysetchanger:client:callback:' .. requestId, source, ...)
        end, ...)
    else
        dbg("Warning: Callback '" .. name .. "' requested but not registered server-side.")
    end
end)

-- Initialize Database and Callbacks
CreateThread(function()
    loadDatabase()
    
    RegisterServerCallback('rs_paddock_entitysetchanger:server:CheckPermissions', function(source, cb)
        cb(hasPermission(source))
    end)

    RegisterServerCallback('rs_paddock_entitysetchanger:server:GetInteriorDetails', function(source, cb, staticKey)
        if interiorDb[staticKey] then
            cb(interiorDb[staticKey])
        else
            cb(nil)
        end
    end)
end)

-- Events
RegisterNetEvent('rs_paddock_entitysetchanger:server:UpdateEntitySetState', function(staticKey, coords, setName, state)
    local source = source
    if not hasPermission(source) then return end
    
    if not interiorDb[staticKey] then
        interiorDb[staticKey] = {
            staticKey = staticKey,
            coords = { x = coords.x, y = coords.y, z = coords.z },
            entitySets = {},
            states = {}
        }
    end
    
    interiorDb[staticKey].states[setName] = state
    
    -- If activating a shared entity set, deactivate all other shared entity sets
    if state then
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
                    if interiorDb[staticKey].states[set.name] ~= false then
                        interiorDb[staticKey].states[set.name] = false
                        TriggerClientEvent('rs_paddock_entitysetchanger:client:SyncEntitySetState', -1, staticKey, set.name, false)
                    end
                end
            end
        end
    end
    
    queueSave()
    
    -- Sync to all players in the session
    TriggerClientEvent('rs_paddock_entitysetchanger:client:SyncEntitySetState', -1, staticKey, setName, state)
    dbg(("Server Sync: Static Key %s Set %s -> %s"):format(staticKey, setName, tostring(state)))
end)

RegisterNetEvent('rs_paddock_entitysetchanger:server:SaveDatabase', function()
    local source = source
    if not hasPermission(source) then return end
    if dbSavePending then
        saveDatabase()
        TriggerClientEvent('rs_paddock_entitysetchanger:client:Notify', source, T('saved_success'), "success")
    else
        TriggerClientEvent('rs_paddock_entitysetchanger:client:Notify', source, T('saved_success') .. " (Up to date)", "success")
    end
end)

-- Force save database on resource stop
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        if dbSavePending then
            dbg("Saving database before resource stop...")
            saveDatabase()
        end
    end
end)