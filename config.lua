Config = {}

-- Strict Debug Control: No "naked" prints.
Config.Debug = false -- Set to true to show console outputs using the dbg() helper

Config.Locale = 'en' -- Default language: 'en', 'tr', 'it', 'de', 'fr', 'es'

-- Permission configuration for command and editor access
Config.UseAcePermissions = true
Config.AcePermissions = {
    "rs_paddock.entityset",
    "group.admin",
    "command.admin"
}

-- Command Settings
Config.CommandName = "paddock_entityset"
Config.CommandSuggestion = "Open the interior entity set editor UI"

-- Shared/Global Entity Sets (All maps will have access to all of these)
Config.SharedEntitySets = {
    { name = "1st_red", label = "Red Style", category = "Garage Theme" },
    { name = "2nd_yellow", label = "Yellow Style", category = "Garage Theme" },
    { name = "3rd_purple", label = "Purple Style", category = "Garage Theme" },
    { name = "4th_turquoise", label = "Turquoise Style", category = "Garage Theme" },
    { name = "5th_darkred", label = "Dark Red Style", category = "Garage Theme" },
}

-- Default Preconfigured Preset Templates
-- These can be matched automatically by Interior ID or proximity coordinates,
-- and are also selectable manually from a dropdown selector in the UI.
Config.Presets = {
    ["rs_paddock_def"] = {
        label = "RS Paddock // Del Pierro ",
        coords = vec3(-2202.1, -392.147, 15.0792),
        radius = 50.0,
        defaultEntitySet = "1st_red"
    },
    ["rs_paddock_dock"] = {
        label = "RS Paddock // Autopia Parkway ",
        coords = vec3(-427.033, -2177.26, 10.4944),
        radius = 50.0,
        defaultEntitySet = "3rd_purple"
    },
    ["rs_paddock_lh"] = {
        label = "RS Paddock // Light House ",
        coords = vec3(3296.77051, 5195.473, 20.8722019),
        radius = 50.0,
        defaultEntitySet = "5th_darkred"
    },
    ["rs_paddock_paleto"] = {
        label = "RS Paddock // Great Ocean Highway // Paleto ",
        coords = vec3(1418.66333, 6583.02734, 16.663002),
        radius = 50.0,
        defaultEntitySet = "2nd_yellow"
    },
    ["rs_paddock_sandy"] = {
        label = "RS Paddock // Alamo Sea // North Calafia Way ",
        coords = vec3(737.417, 4169.41, 42.4905),
        radius = 50.0,
        defaultEntitySet = "4th_turquoise"
    },
}

