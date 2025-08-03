local PLUGIN = PLUGIN

util.AddNetworkString("veritasRollStat")

net.Receive("veritasRollStat", function(len, client)
    local stat = net.ReadString()
    local bonus = net.ReadInt(16)
    local desc = net.ReadString()

    local char = client:GetCharacter()
    if not char then return end

    stat = stat:upper()
    if not table.HasValue(PLUGIN.Stats, stat) then
        return client:Notify("Invalid stat.")
    end

    local statVal = char:GetStat(stat)
    local roll = math.random(1, 100)
    local total = roll + statVal + bonus

    local statName = PLUGIN:GetStatName(stat)

    local msg = string.format(
        "%s rolls %s: %d (roll) + %d (stat) + %d (bonus) = %d",
        client:Name(), statName, roll, statVal, bonus, total
    )

    if desc ~= "" then
        msg = msg .. string.format("\n   ⤷ \"%s\"", desc)
    end

    PLUGIN:SendLocalRoll(client:GetPos(), "rollstat", msg)
end)

net.Receive("veritasContestResponse", function(_, client)
    local accepted = net.ReadBool()
    local defenderStat = accepted and net.ReadString() or nil

    local char = client:GetCharacter()
    if not char then return end

    local steamID = client:SteamID()
    local data = PLUGIN.PendingContests and PLUGIN.PendingContests[steamID]
    if not data then return end

    local attacker = data.from
    local desc = data.desc or ""
    local statA = data.stat -- attacker-chosen stat

    PLUGIN.PendingContests[steamID] = nil

    if not accepted then
        if IsValid(attacker) then
            attacker:Notify(client:Nick() .. " declined the contest.")
        end
        return
    end

    if not IsValid(attacker) or not attacker:GetCharacter() then
        return client:Notify("The contest initiator is no longer available.")
    end

    local charA = attacker:GetCharacter()
    local charB = char

    local statB = defenderStat:upper()

    if not table.HasValue(PLUGIN.Stats, statB) then
        return client:Notify("Invalid stat selected for defense.")
    end

    -- Rolls
    local rollA = math.random(1, 100)
    local rollB = math.random(1, 100)

    local valA = charA:GetStat(statA)
    local valB = charB:GetStat(statB)

    local gradeA = charA:GetGrade(statA)
    local gradeB = charB:GetGrade(statB)

    -- Grade difference logic
    local gradeDiff = gradeA - gradeB
    local modDesc = ""
    local penaltyPercent = math.abs(gradeDiff) * 0.1

    if gradeDiff > 0 then
        valB = math.floor(valB * (1 - penaltyPercent))
        modDesc = string.format("%s suffers -%d%% penalty due to grade difference.", client:Nick(), penaltyPercent * 100)
    elseif gradeDiff < 0 then
        valA = math.floor(valA * (1 - penaltyPercent))
        modDesc = string.format("%s suffers -%d%% penalty due to grade difference.", attacker:Nick(), penaltyPercent * 100)
    end

    local totalA = rollA + valA
    local totalB = rollB + valB

    local result
    if totalA > totalB then
        result = attacker:Nick() .. " wins!"
    elseif totalB > totalA then
        result = client:Nick() .. " wins!"
    else
        result = "It's a tie!"
    end

    local msg = string.format(
        "[CONTEST] %s (%s) vs %s (%s)\n%s: %d + %d = %d\n%s: %d + %d = %d\n%s\n%s\n⤷ \"%s\"",
        attacker:Nick(), statA, client:Nick(), statB,
        attacker:Nick(), rollA, valA, totalA,
        client:Nick(), rollB, valB, totalB,
        modDesc,
        result,
        desc
    )

    local receivers = {}

    for _, ply in ipairs(player.GetAll()) do
        local distA = ply:GetPos():DistToSqr(attacker:GetPos())
        local distB = ply:GetPos():DistToSqr(client:GetPos())

        if distA <= (600 * 600) or distB <= (600 * 600) then
            table.insert(receivers, ply)
        end
    end

    for _, ply in ipairs(receivers) do
        ix.chat.Send(ply, "rollstat", msg)
    end
end)

