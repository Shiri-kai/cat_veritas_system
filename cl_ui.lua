local PLUGIN = PLUGIN

--------------------------------------------------------
-- CHARACTER SHEET DISPLAY (STAT VIEWER)
--------------------------------------------------------
local PANEL = {}

function PANEL:Init()
    self:SetSize(ScrW() * 0.4, ScrH() * 0.6)
    self:Center()
    self:SetTitle("Character Stats")
    self:MakePopup()

    self.scroll = self:Add("DScrollPanel")
    self.scroll:Dock(FILL)

    self:BuildSheet()
end

function PANEL:BuildSheet()
    local char = LocalPlayer():GetCharacter()
    if not char then return end

    local stats = char:GetData("stats", {})
    local grades = char:GetData("grades", {})

    for _, stat in ipairs(PLUGIN.Stats) do
        local statName = PLUGIN:GetStatName(stat)
        local statVal = stats[stat] or 0
        local gradeVal = grades[stat] or 1

        local entry = self.scroll:Add("DPanel")
        entry:Dock(TOP)
        entry:DockMargin(5, 5, 5, 0)
        entry:SetTall(32)

        entry.Paint = function(pnl, w, h)
            surface.SetDrawColor(30, 30, 30, 200)
            surface.DrawRect(0, 0, w, h)
        end

        local label = entry:Add("DLabel")
        label:Dock(LEFT)
        label:SetWide(250)
        label:SetText(statName .. " (" .. stat .. "): " .. statVal .. " [Grade: " .. gradeVal .. "]")
        label:SetFont("DermaDefaultBold")
        label:DockMargin(10, 6, 0, 0)

        local rollBtn = entry:Add("DButton")
        rollBtn:Dock(RIGHT)
        rollBtn:SetWide(60)
        rollBtn:SetText("Roll")
        rollBtn.DoClick = function()
	    local popup = vgui.Create("DFrame")
	    popup:SetSize(360, 220)
	    popup:Center()
	    popup:SetTitle("Roll: " .. statName)
	    popup:MakePopup()

	    local bonusLabel = popup:Add("DLabel")
	    bonusLabel:SetText("Bonus:")
	    bonusLabel:Dock(TOP)
	    bonusLabel:DockMargin(10, 10, 10, 0)

	    local bonusEntry = popup:Add("DTextEntry")
 	    bonusEntry:Dock(TOP)
 	    bonusEntry:DockMargin(10, 0, 10, 0)
	    bonusEntry:SetNumeric(true)
	    bonusEntry:SetPlaceholderText("e.g. 5")

	    local descLabel = popup:Add("DLabel")
	    descLabel:SetText("Description:")
	    descLabel:Dock(TOP)
	    descLabel:DockMargin(10, 10, 10, 0)

 	    local descEntry = popup:Add("DTextEntry")
	    descEntry:Dock(TOP)
	    descEntry:DockMargin(10, 0, 10, 0)
	    descEntry:SetPlaceholderText("Context of the roll")

	    local rollButton = popup:Add("DButton")
	    rollButton:Dock(BOTTOM)
	    rollButton:SetText("Roll Stat")
	    rollButton:SetTall(32)
	    rollButton.DoClick = function()
	        local bonus = tonumber(bonusEntry:GetValue()) or 0
	        local desc = descEntry:GetValue() or ""

        	net.Start("veritasRollStat")
            	net.WriteString(stat)
            	net.WriteInt(bonus, 16)
	            net.WriteString(desc)
	        net.SendToServer()

 	       popup:Close()
	    end
	end
    end
end

vgui.Register("veritasStatsMenu", PANEL, "DFrame")

--------------------------------------------------------
-- CHARACTER CREATION: STAT ALLOCATION PANEL
--------------------------------------------------------
local PANEL = {}

function PANEL:Init()
    self.pointsLeft = 40
    self.stats = table.Copy(PLUGIN.DefaultStats)

    self.layout = self:Add("DScrollPanel")
    self.layout:Dock(FILL)

    self.labels = {}

    for _, stat in ipairs(PLUGIN.Stats) do
        local statName = PLUGIN:GetStatName(stat)

        local row = self.layout:Add("DPanel")
        row:Dock(TOP)
        row:SetTall(32)
        row:DockMargin(5, 5, 5, 0)
        row.Paint = function(pnl, w, h)
            surface.SetDrawColor(40, 40, 40, 180)
            surface.DrawRect(0, 0, w, h)
        end

        local name = row:Add("DLabel")
        name:Dock(LEFT)
        name:SetText(statName .. " (" .. stat .. ")")
        name:SetWide(140)
        name:SetContentAlignment(4)
        name:DockMargin(10, 6, 0, 0)

        local minus = row:Add("DButton")
        minus:SetText("-")
        minus:SetWide(25)
        minus:Dock(RIGHT)
        minus.DoClick = function()
            if self.stats[stat] > 5 then
                self.stats[stat] = self.stats[stat] - 1
                self.pointsLeft = self.pointsLeft + 1
                self:UpdateDisplay()
            end
        end

        local plus = row:Add("DButton")
        plus:SetText("+")
        plus:SetWide(25)
        plus:Dock(RIGHT)
        plus.DoClick = function()
            if self.stats[stat] < 20 and self.pointsLeft > 0 then
                self.stats[stat] = self.stats[stat] + 1
                self.pointsLeft = self.pointsLeft - 1
                self:UpdateDisplay()
            end
        end

        local label = row:Add("DLabel")
        label:Dock(RIGHT)
        label:SetWide(30)
        label:SetContentAlignment(5)

        self.labels[stat] = label
    end

    self.status = self:Add("DLabel")
    self.status:Dock(BOTTOM)
    self.status:SetTall(24)
    self.status:SetContentAlignment(5)
    self.status:SetText("Points remaining: 40")
end

function PANEL:UpdateDisplay()
    for stat, label in pairs(self.labels) do
        label:SetText(self.stats[stat])
    end

    self.status:SetText("Points remaining: " .. self.pointsLeft)

    if self.payload then
        self.payload:Set("veritasStats", self.stats)
    end
end

function PANEL:SetPayload(payload)
    self.payload = payload
    self:UpdateDisplay()
end

vgui.Register("veritasStatAllocator", PANEL, "DPanel")
