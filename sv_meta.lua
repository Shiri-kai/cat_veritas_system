local CHAR = ix.meta.character
local PLUGIN = PLUGIN

-- Initialize default stats/grades on first character creation
function CHAR:InitializeVeritasStats()
    local stats = table.Copy(PLUGIN.DefaultStats)
    local grades = table.Copy(PLUGIN.DefaultGrades)

    self:SetData("stats", stats)
    self:SetData("grades", grades)
end

-- Get a stat value (e.g., STRN = 10)
function CHAR:GetStat(stat)
    stat = stat:upper()
    local stats = self:GetData("stats", {})

    return stats[stat] or 0
end

-- Set a stat value
function CHAR:SetStat(stat, value)
    stat = stat:upper()
    local stats = self:GetData("stats", {})

    stats[stat] = math.Clamp(value, 0, 999) -- security ceiling
    self:SetData("stats", stats)
end

-- Add to a stat
function CHAR:AddStat(stat, amount)
    self:SetStat(stat, self:GetStat(stat) + amount)
end

-- Get a stat grade (admin-assigned)
function CHAR:GetGrade(stat)
    stat = stat:upper()
    local grades = self:GetData("grades", {})

    return grades[stat] or 1
end

-- Set a stat grade (admin only)
function CHAR:SetGrade(stat, grade)
    stat = stat:upper()
    local grades = self:GetData("grades", {})

    grades[stat] = math.Clamp(grade, 1, 10)
    self:SetData("grades", grades)
end

-- Add to a grade
function CHAR:AddGrade(stat, amount)
    self:SetGrade(stat, self:GetGrade(stat) + amount)
end
