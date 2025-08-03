local PLUGIN = VERITAS

-- Optional: Visual indicator for stat rolls (future polish)
hook.Add("OnChatAdd", "veritasStatRollHighlight", function(panel, speaker, text, bAnonymous, bDead)
    if (isstring(text) and text:find("%[ROLL%]")) then
        surface.PlaySound("buttons/button15.wav") -- subtle feedback
    end
end)

-- Hook placeholder for future UI features
net.Receive("veritasOpenStatSheet", function()
    vgui.Create("veritasStatsMenu") -- defined in cl_ui.lua later
end)

-- Opens stat allocation panel (for /setupstats)
net.Receive("veritasOpenStatAllocator", function()
    local frame = vgui.Create("DFrame")
    frame:SetSize(ScrW() * 0.4, ScrH() * 0.6)
    frame:Center()
    frame:SetTitle("Assign Your Stats (One-Time)")
    frame:MakePopup()

    local allocator = frame:Add("veritasStatAllocator")
    allocator:Dock(FILL)

    local submit = frame:Add("DButton")
    submit:Dock(BOTTOM)
    submit:SetTall(36)
    submit:SetText("Confirm and Save")
    submit.DoClick = function()
        local stats = allocator.stats or {}
        net.Start("veritasSubmitStatSetup")
            net.WriteTable(stats)
        net.SendToServer()

        frame:Close()
    end
end)

net.Receive("veritasContestRequest", function()
    local from = net.ReadEntity()
    local stat = net.ReadString()
    local desc = net.ReadString()

    local frame = vgui.Create("DFrame")
    frame:SetSize(400, 200)
    frame:Center()
    frame:SetTitle("Contested Roll Request")
    frame:MakePopup()

    local label = frame:Add("DLabel")
    label:Dock(TOP)
    label:SetText(from:Nick() .. " wants to contest " .. stat .. " with you.")
    label:SetWrap(true)
    label:SetTall(40)
    label:DockMargin(10, 10, 10, 0)

    if desc and desc ~= "" then
        local d = frame:Add("DLabel")
        d:Dock(TOP)
        d:SetText("⤷ \"" .. desc .. "\"")
        d:SetTall(30)
        d:SetWrap(true)
        d:DockMargin(10, 0, 10, 0)
    end

    -- Dropdown for stat selection
    local dropdown = frame:Add("DComboBox")
    dropdown:Dock(TOP)
    dropdown:DockMargin(10, 10, 10, 10)
    dropdown:SetValue("Select stat to respond with")

    for _, stat in ipairs(PLUGIN.Stats) do
        dropdown:AddChoice(stat .. " - " .. PLUGIN:GetStatName(stat), stat)
    end

    local accept = frame:Add("DButton")
    accept:Dock(LEFT)
    accept:SetText("Accept")
    accept:SetWide(200)
    accept.DoClick = function()
        local _, stat = dropdown:GetSelected()
        if not stat then
            LocalPlayer():Notify("You must select a stat to respond with.")
            return
    end

    net.Start("veritasContestResponse")
        net.WriteBool(true)
        net.WriteString(stat)
    net.SendToServer()
    frame:Close()
end

    local decline = frame:Add("DButton")
    decline:Dock(RIGHT)
    decline:SetText("Decline")
    decline:SetWide(200)
    decline.DoClick = function()
        net.Start("veritasContestResponse")
            net.WriteBool(false)
        net.SendToServer()
        frame:Close()
    end
end)

net.Receive("veritasGMContestRequest", function()
    local npcStat = net.ReadString()
    local desc = net.ReadString()

    local frame = vgui.Create("DFrame")
    frame:SetSize(400, 180)
    frame:Center()
    frame:SetTitle("Contested Roll: NPC Attack (" .. npcStat .. ")")
    frame:MakePopup()

    local label = frame:Add("DLabel")
    label:Dock(TOP)
    label:DockMargin(10, 10, 10, 0)
    label:SetText("An NPC is contesting you using: " .. npcStat .. "\n" .. (desc or ""))
    label:SetWrap(true)

    local dropdown = frame:Add("DComboBox")
    dropdown:Dock(TOP)
    dropdown:DockMargin(10, 10, 10, 10)
    dropdown:SetValue("Select stat to respond with")

    for _, stat in ipairs(PLUGIN.Stats) do
        dropdown:AddChoice(stat .. " - " .. PLUGIN:GetStatName(stat), stat)
    end

    local submit = frame:Add("DButton")
    submit:Dock(BOTTOM)
    submit:SetTall(32)
    submit:SetText("Respond")
    submit.DoClick = function()
        local _, stat = dropdown:GetSelected()
        if not stat then
            LocalPlayer():Notify("Please select a stat to respond with.")
            return
        end

        net.Start("veritasGMContestResponse")
            net.WriteString(stat)
        net.SendToServer()

        frame:Close()
    end
end)


local initiativeList = {}
local currentTurnIndex = 1
local hudVisible = false

-- Toggle HUD visibility client-side
net.Receive("veritasToggleInitiativeHUD2", function()
    hudVisible = not hudVisible

    if hudVisible then
        LocalPlayer():Notify("Initiative HUD enabled.")
    else
        LocalPlayer():Notify("Initiative HUD disabled.")
    end
end)

-- Receive initiative sync from server
net.Receive("veritasSyncInitiativeHUD", function()
    initiativeList = net.ReadTable()
    currentTurnIndex = net.ReadUInt(8)
end)

-- Draw the initiative HUD
hook.Add("HUDPaint", "veritasInitiativeHUD", function()
    if not hudVisible then return end

    local x = 20
    local y = ScrH() * 0.3

    draw.SimpleText("Initiative Order", "DermaLarge", x, y, color_white, 0, 0)
    y = y + 40

    if #initiativeList == 0 then
        draw.SimpleText("No entries.", "DermaDefault", x, y, Color(200, 200, 200), 0, 0)
        return
    end

    for i, entry in ipairs(initiativeList) do
        local color = (i == currentTurnIndex) and Color(80, 255, 80) or color_white
        local text = string.format("%d. %s (%d)", i, entry.name, entry.total)

        draw.SimpleText(text, "DermaDefaultBold", x, y, color, 0, 0)
        y = y + 24
    end
end)

