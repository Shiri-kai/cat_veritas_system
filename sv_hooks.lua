local PLUGIN = PLUGIN

print("[DEBUG] sv_hooks.lua loaded - PLUGIN name is: ", PLUGIN.name or "nil")

util.AddNetworkString("veritasOpenStatAllocator")
util.AddNetworkString("veritasOpenStatSheet")
util.AddNetworkString("veritasSubmitStatSetup")
util.AddNetworkString("veritasContestRequest")
util.AddNetworkString("veritasContestResponse")
util.AddNetworkString("veritasGMContestRequest")
util.AddNetworkString("veritasGMContestResponse")
util.AddNetworkString("veritasSyncInitiativeHUD")
util.AddNetworkString("veritasToggleInitiativeHUD2")
util.AddNetworkString("veritasAdvanceTurn")

-- On character creation, initialize stat and grade data
function PLUGIN:OnCharacterCreated(client, character)
    character:InitializeVeritasStats()
end

-- Optional safety: ensure stats exist if plugin added mid-wipe
function PLUGIN:PlayerLoadedCharacter(client, character)
    local stats = character:GetData("stats")
    local grades = character:GetData("grades")

    if not stats or table.IsEmpty(stats) then
        character:SetData("stats", table.Copy(PLUGIN.DefaultStats))
    end

    if not grades or table.IsEmpty(grades) then
        character:SetData("grades", table.Copy(PLUGIN.DefaultGrades))
    end
end

net.Receive("veritasSubmitStatSetup", function(len, client)
    local char = client:GetCharacter()
    if not char then return end

    if char:GetData("statsSetup", false) then
        client:Notify("You have already assigned your stats.")
        return
    end

    local stats = net.ReadTable()

    -- Simple server-side validation
    local total = 0
    for stat, val in pairs(stats) do
        val = tonumber(val) or 0
        if val < 5 or val > 20 then
            client:Notify("Invalid stat value for " .. stat)
            return
        end
        total = total + (val - 5)
    end

    if total > 40 then
        client:Notify("Too many points used.")
        return
    end

    -- Save to character
    char:SetData("stats", stats)
    char:SetData("grades", table.Copy(PLUGIN.DefaultGrades))
    char:SetData("statsSetup", true)

    client:Notify("Stat setup complete!")
end)

net.Receive("veritasGMContestResponse", function(_, client)
    local chosenStat = net.ReadString():upper()
    local steamID = client:SteamID()

    local data = PLUGIN.PendingGMContests and PLUGIN.PendingGMContests[steamID]
    if not data then return end

    PLUGIN.PendingGMContests[steamID] = nil

    local char = client:GetCharacter()
    if not char then return end

    local defenderStat = chosenStat
    local attackerStat = data.attackerStat
    local npcStatVal = data.npcStatVal
    local npcGrade = data.npcGrade
    local desc = data.desc or ""
    local gm = data.from

    if not table.HasValue(PLUGIN.Stats, defenderStat) then
        return client:Notify("Invalid stat selected.")
    end

    -- Roll phase
    local rollPlayer = math.random(1, 100)
    local rollNPC = math.random(1, 100)

    local playerVal = char:GetStat(defenderStat)
    local playerGrade = char:GetGrade(defenderStat)

    -- Grade mod logic
    local gradeDiff = playerGrade - npcGrade
    local penaltyPercent = math.abs(gradeDiff) * 0.1
    local modDesc = ""

    if gradeDiff > 0 then
        npcStatVal = math.floor(npcStatVal * (1 - penaltyPercent))
        modDesc = "NPC suffers -" .. (penaltyPercent * 100) .. "% penalty due to grade difference."
    elseif gradeDiff < 0 then
        playerVal = math.floor(playerVal * (1 - penaltyPercent))
        modDesc = client:Nick() .. " suffers -" .. (penaltyPercent * 100) .. "% penalty due to grade difference."
    end

    local totalPlayer = rollPlayer + playerVal
    local totalNPC = rollNPC + npcStatVal

    local result
    if totalPlayer > totalNPC then
        result = client:Nick() .. " wins!"
    elseif totalNPC > totalPlayer then
        result = "NPC wins!"
    else
        result = "It's a tie!"
    end

    local msg = string.format(
        "[GM CONTEST] %s (%s) vs NPC (%s)\n%s: %d + %d = %d\nNPC: %d + %d = %d\n%s\n%s\n⤷ \"%s\"",
        client:Nick(), defenderStat, attackerStat,
        client:Nick(), rollPlayer, playerVal, totalPlayer,
        rollNPC, npcStatVal, totalNPC,
        modDesc,
        result,
        desc
    )

    -- Send to all nearby players
    PLUGIN:SendLocalRoll(client:GetPos(), "rollstat", msg)
end)

-- Tracks who has HUD enabled
PLUGIN.InitiativeViewers = PLUGIN.InitiativeViewers or {}
PLUGIN.InitiativeList = PLUGIN.InitiativeList or {}
PLUGIN.InitiativeTurnIndex = PLUGIN.InitiativeTurnIndex or 1

-- Sync initiative to a specific player
function PLUGIN:SyncInitiativeTo(ply)
    net.Start("veritasSyncInitiativeHUD")
        net.WriteTable(self.InitiativeList or {})
        net.WriteUInt(self.InitiativeTurnIndex or 1, 8)
    net.Send(ply)
end

-- Sync to all viewers
function PLUGIN:SyncAllInitiative()
    for steamID in pairs(self.InitiativeViewers or {}) do
        local p = player.GetBySteamID(steamID)
        if IsValid(p) then
            self:SyncInitiativeTo(p)
        end
    end
end

-- Advance to next turn
function PLUGIN:AdvanceInitiativeTurn()
    if not self.InitiativeList or #self.InitiativeList == 0 then return end
    self.InitiativeTurnIndex = (self.InitiativeTurnIndex % #self.InitiativeList) + 1
    self:SyncAllInitiative()
end

-- Toggle HUD visibility
net.Receive("veritasToggleInitiativeHUD2", function(_, client)
    local steamID = client:SteamID()
    PLUGIN.InitiativeViewers = PLUGIN.InitiativeViewers or {}

    if PLUGIN.InitiativeViewers[steamID] then
        PLUGIN.InitiativeViewers[steamID] = nil
        client:Notify("Initiative HUD disabled.")
    else
        PLUGIN.InitiativeViewers[steamID] = true
        client:Notify("Initiative HUD enabled.")
        PLUGIN:SyncInitiativeTo(client)
    end

    net.Start("veritasToggleInitiativeHUD2")
    net.Send(client)
end)

-- Handle player advancing their own turn
net.Receive("veritasAdvanceTurn", function(_, client)
    local current = PLUGIN.InitiativeList[PLUGIN.InitiativeTurnIndex or 1]
    if not current then return end

    if current.steamID ~= client:SteamID() then
        print("[DEBUG] Turn check failed:")
        print("→ Expected SteamID:", current.steamID)
        print("→ Actual SteamID:  ", client:SteamID())
        client:Notify("It's not your turn!")
        return
    end

    PLUGIN:AdvanceInitiativeTurn()
end)