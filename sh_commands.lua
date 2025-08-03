local PLUGIN = PLUGIN

-- /setstat <target> <stat> <value>
ix.command.Add("SetStat", {
    description = "Set a character's stat value.",
    adminOnly = true,
    arguments = {
        ix.type.character,
        ix.type.string, -- stat shortname
        ix.type.number
    },
    OnRun = function(self, client, targetChar, statName, value)
        statName = statName:upper()

        if not table.HasValue(PLUGIN.Stats, statName) then
            return client:Notify("Invalid stat name. Use STRN, RFLX, etc.")
        end

        targetChar:SetStat(statName, value)
        client:Notify("Set " .. targetChar:GetName() .. "'s " .. PLUGIN:GetStatName(statName) .. " to " .. value)
    end
})

-- /setgrade <target> <stat> <grade>
ix.command.Add("SetGrade", {
    description = "Set a character's stat grade (1-10).",
    adminOnly = true,
    arguments = {
        ix.type.character,
        ix.type.string, -- stat shortname
        ix.type.number
    },
    OnRun = function(self, client, targetChar, statName, grade)
        statName = statName:upper()

        if not table.HasValue(PLUGIN.Stats, statName) then
            return client:Notify("Invalid stat name. Use STRN, RFLX, etc.")
        end

        if grade < 1 or grade > 10 then
            return client:Notify("Grade must be between 1 and 10.")
        end

        targetChar:SetGrade(statName, grade)
        client:Notify("Set " .. targetChar:GetName() .. "'s " .. PLUGIN:GetStatName(statName) .. " grade to " .. grade)
    end
})

ix.command.Add("SetupStats", {
    description = "Assign your character's stats. Can only be done once.",
    OnRun = function(self, client)
        local char = client:GetCharacter()
        if not char then return end

        if char:GetData("statsSetup", false) then
            return client:Notify("You have already set your stats.")
        end

        client:Notify("Opening stat setup menu...")
        net.Start("veritasOpenStatAllocator")
        net.Send(client)
    end
})

ix.command.Add("CharSheet", {
    description = "View your character's stats and grades.",
    OnRun = function(self, client)
        net.Start("veritasOpenStatSheet")
        net.Send(client)
    end
})

ix.command.Add("CheckStatsSetup", {
    description = "Check if a player has assigned their stats.",
    adminOnly = true,
    arguments = {ix.type.character},
    OnRun = function(self, client, targetChar)
        local setup = targetChar:GetData("statsSetup", false)
        local name = targetChar:GetName()

        if setup then
            client:Notify(name .. " has completed stat setup.")
        else
            client:Notify(name .. " has NOT completed stat setup.")
        end
    end
})


-- /rollstat <stat> [bonus] [description]
ix.command.Add("RollStat", {
    description = "Roll a d100 and add a stat bonus.",
    arguments = {
        ix.type.string, -- stat
        ix.type.number, -- optional bonus
        ix.type.text -- optional description
    },
    OnRun = function(self, client, statArg, bonus, description)
        local char = client:GetCharacter()
        if not char then return end

        local stat = statArg:upper()
        if not table.HasValue(PLUGIN.Stats, stat) then
            return client:Notify("Invalid stat. Use STRN, RFLX, etc.")
        end

        bonus = bonus or 0
        description = description or ""

        local roll = math.random(1, 100)
        local statVal = char:GetStat(stat)
        local total = roll + statVal + bonus

        local statName = PLUGIN:GetStatName(stat)

        local text = string.format(
            "%s rolls %s: %d (roll) + %d (stat) + %d (bonus) = %d",
            client:Name(), statName, roll, statVal, bonus, total
        )

        if description ~= "" then
            text = text .. string.format("\n   ⤷ \"%s\"", description)
        end

        ix.chat.Send(client, "rollstat", text)
    end
})

ix.command.Add("Contest", {
    description = "Challenge another player to a contested roll.",
    arguments = {
        ix.type.player,       -- target
        ix.type.string,       -- stat
        ix.type.text          -- description (optional)
    },
    OnRun = function(self, client, target, stat, desc)
        -- if client == target then
        --     return client:Notify("You cannot contest yourself.")
        -- end

        local char = client:GetCharacter()
        local targetChar = target:GetCharacter()
        if not char or not targetChar then return end

        stat = stat:upper()
        if not table.HasValue(PLUGIN.Stats, stat) then
            return client:Notify("Invalid stat.")
        end

        -- store pending request
        PLUGIN.PendingContests[target:SteamID()] = {
            from = client,
            stat = stat,
            desc = desc or ""
        }

        -- send popup to target
        net.Start("veritasContestRequest")
            net.WriteEntity(client)
            net.WriteString(stat)
            net.WriteString(desc or "")
        net.Send(target)

        client:Notify("Contest request sent to " .. target:Nick())
    end
})

ix.command.Add("GMContest", {
    description = "Admin-only command to initiate a contested roll against a player using a manually entered NPC stat and grade.",
    adminOnly = true,
    arguments = {
        ix.type.player,     -- Target player
        ix.type.string,     -- NPC attack stat
        ix.type.number,     -- NPC stat value
        ix.type.number,     -- NPC stat grade
        ix.type.text        -- Optional description
    },
    OnRun = function(self, client, target, npcStat, npcValue, npcGrade, description)
        local steamID = target:SteamID()
        local char = target:GetCharacter()
        if not char then return client:Notify("Target has no character.") end

        npcStat = npcStat:upper()
        if not table.HasValue(PLUGIN.Stats, npcStat) then
            return client:Notify("Invalid stat. Use STRN, RFLX, etc.")
        end

        if npcValue < 0 or npcValue > 999 then
            return client:Notify("NPC stat value out of range.")
        end

        if npcGrade < 1 or npcGrade > 10 then
            return client:Notify("NPC grade must be between 1 and 10.")
        end

        PLUGIN.PendingGMContests = PLUGIN.PendingGMContests or {}
        PLUGIN.PendingGMContests[steamID] = {
            from = client,
            attackerStat = npcStat,
            npcStatVal = npcValue,
            npcGrade = npcGrade,
            desc = description or ""
        }

        -- Send prompt to player
        net.Start("veritasGMContestRequest")
            net.WriteString(npcStat)
            net.WriteString(description or "")
        net.Send(target)

        client:Notify("Awaiting response from " .. target:Nick())
    end
})

ix.command.Add("RollInitiative", {
    description = "Roll initiative using a stat and optional bonus.",
    arguments = {
        ix.type.string,
        ix.type.number
    },
    OnRun = function(self, client, statArg, bonus)
        local char = client:GetCharacter()
        if not char then return end

        bonus = bonus or 0
        statArg = statArg:upper()

        if not table.HasValue(PLUGIN.Stats, statArg) then
            return client:Notify("Invalid stat.")
        end

        local baseStat = char:GetStat(statArg)
        local roll = math.random(1, 100)
        local total = roll + baseStat + bonus

        PLUGIN.InitiativeList = PLUGIN.InitiativeList or {}

        table.insert(PLUGIN.InitiativeList, {
            name = client:Nick(),
	    steamID = client:SteamID(),
            roll = roll,
            bonus = bonus,
            stat = statArg,
            total = total,
            isGM = false
        })

        local msg = string.format("[INITIATIVE] %s rolls %s: %d + %d (stat) + %d (bonus) = %d",
            client:Nick(), statArg, roll, baseStat, bonus, total)

        PLUGIN:SendLocalRoll(client:GetPos(), "rollstat", msg)
	PLUGIN:SortInitiative()
	PLUGIN:SyncInitiativeTo(client)
        PLUGIN:SyncAllInitiative()
    end
})

ix.command.Add("GMRollInitiative", {
    description = "Roll initiative for an NPC or GM-created entity.",
    adminOnly = true,
    arguments = {
        ix.type.string,   -- Display name
        ix.type.number  -- Stat modifier
    },
    OnRun = function(self, client, name, statMod)
        local roll = math.random(1, 100)
        local total = roll + statMod

        table.insert(PLUGIN.InitiativeList, {
            name = name,
            roll = roll,
            bonus = statMod,
            stat = "Manual",
            total = total,
            isGM = true
        })

        local msg = string.format("[INITIATIVE] %s rolls: %d + %d = %d",
            name, roll, statMod, total
        )

        PLUGIN:SendLocalRoll(client:GetPos(), "rollstat", msg)
	PLUGIN:SortInitiative()
	PLUGIN:SyncInitiativeTo(client)
	PLUGIN:SyncAllInitiative()
    end
})

-- Toggle the HUD
ix.command.Add("ShowInitiative", {
    description = "Toggle the initiative HUD.",
    OnRun = function(self, client)
        net.Start("veritasToggleInitiativeHUD2")
        net.Send(client)
	PLUGIN:SyncAllInitiative()
	PLUGIN:SyncInitiativeTo(client)
    end
})

-- Player: Advance own turn
ix.command.Add("NextTurn", {
    description = "End your turn and advance to the next in initiative.",
    OnRun = function(self, client)
        local current = PLUGIN.InitiativeList[PLUGIN.InitiativeTurnIndex or 1]
        if not current then
            return client:Notify("No initiative data available.")
        end

        if current.steamID ~= client:SteamID() then
            return client:Notify("It's not your turn!")
        end

        PLUGIN:AdvanceInitiativeTurn()
	PLUGIN:SyncAllInitiative()
	PLUGIN:SyncInitiativeTo(client)
        return client:Notify("You ended your turn.")
    end
})

-- Admin: Force turn advance
ix.command.Add("GMNextTurn", {
    description = "Advance to the next initiative slot.",
    adminOnly = true,
    OnRun = function(self, client)
        PLUGIN:AdvanceInitiativeTurn()
	PLUGIN:SyncAllInitiative()
	PLUGIN:SyncInitiativeTo(client)
        client:Notify("Turn advanced.")
    end
})

-- Clear all initiative
ix.command.Add("InitiativeClear", {
    description = "Clear the current initiative order.",
    adminOnly = true,
    OnRun = function(self, client)
        PLUGIN.InitiativeList = {}
        PLUGIN.InitiativeTurnIndex = 1
	PLUGIN:SyncInitiativeTo(client)
        PLUGIN:SyncAllInitiative()
        client:Notify("Initiative order cleared.")
    end
})

-- Remove yourself
ix.command.Add("InitiativeLeave", {
    description = "Remove yourself from the initiative list.",
    OnRun = function(self, client)
        local name = client:Nick()
        for i, entry in ipairs(PLUGIN.InitiativeList) do
            if entry.name == name then
                table.remove(PLUGIN.InitiativeList, i)
                PLUGIN:SyncAllInitiative()
		PLUGIN:SyncInitiativeTo(client)
                return client:Notify("You left the initiative list.")
            end
        end
        client:Notify("You were not in the initiative list.")
    end
})

-- Admin remove by name
ix.command.Add("GMInitiativeLeave", {
    description = "Remove a player or NPC from the initiative list by name.",
    adminOnly = true,
    arguments = { ix.type.string },
    OnRun = function(self, client, name)
        local removed = false
        for i = #PLUGIN.InitiativeList, 1, -1 do
            if string.lower(PLUGIN.InitiativeList[i].name) == string.lower(name) then
                table.remove(PLUGIN.InitiativeList, i)
                removed = true
            end
        end

        if removed then
            client:Notify("Removed \"" .. name .. "\" from initiative.")
            PLUGIN:SyncAllInitiative()
	    PLUGIN:SyncInitiativeTo(client)
        else
            client:Notify("Could not find that name in the list.")
        end
    end
})