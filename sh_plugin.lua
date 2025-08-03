local PLUGIN = PLUGIN

PLUGIN.name = "Veritas Character System"
PLUGIN.author = "The Cat"
PLUGIN.description = "Implements a character stat and progression system for Veritas."

_G.VERITAS = PLUGIN

ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_hooks.lua")
ix.util.Include("sv_meta.lua")
ix.util.Include("cl_ui.lua")
ix.util.Include("sv_rolls.lua")
ix.util.Include("sh_commands.lua")

-- Shared: Define base stat keys
PLUGIN.Stats = {
    "STRN",
    "RFLX",
    "TGHN",
    "INTL",
    "TECH",
    "PRSN",
    "WYRD"
}

-- Shared: Default stat values and grade values on character creation
PLUGIN.DefaultStats = {
    STRN = 5,
    RFLX = 5,
    TGHN = 5,
    INTL = 5,
    TECH = 5,
    PRSN = 5,
    WYRD = 5
}

PLUGIN.DefaultGrades = {
    STRN = 1,
    RFLX = 1,
    TGHN = 1,
    INTL = 1,
    TECH = 1,
    PRSN = 1,
    WYRD = 1
}

-- Shared: Return a pretty name for a stat
function PLUGIN:GetStatName(short)
    local map = {
        STRN = "Strength",
        RFLX = "Reflex",
        TGHN = "Toughness",
        INTL = "Intelligence",
        TECH = "Technique",
        PRSN = "Persona",
        WYRD = "Wyrdness"
    }

    return map[short] or short
end

PLUGIN.PendingContests = PLUGIN.PendingContests or {}
PLUGIN.PendingGMContests = PLUGIN.PendingGMContests or {}

PLUGIN.InitiativeList = PLUGIN.InitiativeList or {}
PLUGIN.InitiativeTurnIndex = PLUGIN.InitiativeTurnIndex or 1
PLUGIN.InitiativeViewers = PLUGIN.InitiativeViewers or {} -- SteamIDs with HUD enabled

-- Utility to send chat messages to players within range
function PLUGIN:SendLocalRoll(origin, chatClass, message, range)
    range = range or 600

    for _, ply in ipairs(player.GetAll()) do
        if ply:GetPos():DistToSqr(origin) <= (range * range) then
            ix.chat.Send(ply, chatClass, message)
        end
    end
end

function PLUGIN:SortInitiative()
    table.sort(self.InitiativeList, function(a, b)
        return a.total > b.total
    end)
end


-- Chat class for rolls
ix.chat.Register("rollstat", {
    CanSay = function(self, speaker, text)
        return true
    end,
    OnChatAdd = function(self, speaker, text)
        chat.AddText(Color(150, 150, 255), "[ROLL] ", Color(200, 200, 255), text)
    end,
    prefix = {"/rollstat"},
    font = "ChatFont",
    filter = "ooc"
})