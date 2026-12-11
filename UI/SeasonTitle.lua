--[[
SeasonTitle.lua - Season title section of the dashboard

Purpose: Shows where your score stands against the season title cutoff (top
         0.1%) of your region: cutoff, points still needed, this week's change,
         the projection, the next Keystone achievement and how old the data is.
         The numbers come from TitleUtils; this file only lays them out.
Dependencies: TitleUtils, TitleData, ColorUtils, UIHelpers, LibMrMythicalUI-1.0 (optional)
Author: Braunerr
--]]

local MrMythical = MrMythical or {}
MrMythical.SeasonTitle = {}

local SeasonTitle = MrMythical.SeasonTitle

local GREEN = "|cff40ff40"
local GRAY = "|cff9d9d9d"

local function getUILib()
    return LibStub and LibStub("LibMrMythicalUI-1.0", true) or nil
end

local function isSecret(value)
    return issecretvalue and issecretvalue(value) and true or false
end

--- Your overall Mythic+ score, 0 when the game does not give it.
local function currentScore()
    if not (C_ChallengeMode and C_ChallengeMode.GetOverallDungeonScore) then
        return 0
    end
    local ok, score = pcall(C_ChallengeMode.GetOverallDungeonScore)
    if not ok or isSecret(score) or type(score) ~= "number" then
        return 0
    end
    return score
end

local function colorScore(score)
    local TitleUtils = MrMythical.TitleUtils
    local ColorUtils = MrMythical.ColorUtils
    local color = ColorUtils and ColorUtils.getScoreColor and ColorUtils.getScoreColor(score) or ""
    return color .. TitleUtils.formatScore(score) .. "|r"
end

local function formatDate(epoch)
    local formatDateFn = date or (os and os.date)
    if not epoch or not formatDateFn then
        return nil
    end
    return formatDateFn("%b %d", epoch)
end

local function now()
    return (GetServerTime and GetServerTime()) or (time and time()) or 0
end

--- Label/value rows for a summary from TitleUtils.buildSummary.
--- @param s table Summary
--- @return table rows { { label, value } }
--- @return string|nil note
function SeasonTitle.buildRows(s)
    local TitleUtils = MrMythical.TitleUtils
    local regionName = s.region and s.region:upper() or "your region"
    local rows = {}
    local note

    if s.status == "ok" then
        rows[#rows + 1] = { "Title cutoff (" .. regionName .. ")", colorScore(s.cutoff) }
        rows[#rows + 1] = { "Your score", colorScore(s.score) }
        rows[#rows + 1] = { "Still needed", s.inRange and (GREEN .. "In range|r")
            or (TitleUtils.formatChange(s.gap) .. " points") }
        rows[#rows + 1] = { "Cutoff change this week", s.thisWeek and TitleUtils.formatChange(s.thisWeek)
            or (GRAY .. "Not known yet|r") }
        if s.projected then
            local when = s.projectionWhen
            local day = formatDate(s.projectedAt)
            rows[#rows + 1] = { "Projected cutoff", colorScore(s.projected) .. " " .. when
                .. (day and (" (" .. day .. ")") or "") }
            rows[#rows + 1] = { "Needed for the projection", (s.projectedGap or 0) <= 0 and (GREEN .. "In range|r")
                or (TitleUtils.formatChange(s.projectedGap) .. " points") }
        else
            rows[#rows + 1] = { "Projected cutoff", GRAY .. "Not enough history yet|r" }
        end
        note = "Raider.IO cutoffs via mrmythical.com, updated " .. (s.age or "at an unknown time") .. "."
    else
        if s.status == "placeholder" then
            note = "No title data in this version of the addon yet. The daily Mr. Mythical update brings it."
        elseif s.status == "unsupported" then
            note = "Season title data covers the US, EU, KR and TW regions only."
        else
            note = "No title data for " .. regionName .. " in this release"
                .. (s.age and (" (updated " .. s.age .. ")") or "") .. "."
        end
        rows[#rows + 1] = { "Your score", colorScore(s.score) }
    end

    local m = s.nextMilestone
    if m then
        rows[#rows + 1] = { "Next achievement", m.label .. " " .. colorScore(m.score)
            .. " (" .. TitleUtils.formatChange(m.gap) .. ")" }
    else
        rows[#rows + 1] = { "Next achievement", GREEN .. "All Keystone achievements reached|r" }
    end
    return rows, note
end

--- Creates the section.
--- @param parent Frame
--- @param width number
--- @return Frame
function SeasonTitle.create(parent, width)
    local TitleUtils = MrMythical.TitleUtils
    local UIHelpers = MrMythical.UIHelpers
    local Lib = getUILib()
    width = width or 560

    local regionSlug = Lib and Lib.RegionSlug and Lib:RegionSlug() or nil
    local summary = TitleUtils.buildSummary(MrMythical.TitleData, regionSlug, currentScore(), now())
    local rows, note = SeasonTitle.buildRows(summary)

    local rowHeight = 20
    local height = 30 + 14 + #rows * rowHeight + 34

    local section, content
    if Lib and Lib.CreateSection then
        section = Lib:CreateSection(parent, { title = TitleUtils.TITLE_LABEL, width = width, height = height })
        content = section:GetContent()
    else
        section = CreateFrame("Frame", nil, parent)
        section:SetSize(width, height)
        UIHelpers.createFontString(section, "OVERLAY", "GameFontNormal", TitleUtils.TITLE_LABEL, "TOPLEFT", 10, -8)
        content = CreateFrame("Frame", nil, section)
        content:SetPoint("TOPLEFT", 10, -34)
        content:SetPoint("BOTTOMRIGHT", -10, 10)
    end

    local labelWidth = 200
    for i, row in ipairs(rows) do
        local y = -(i - 1) * rowHeight
        local label = UIHelpers.createFontString(content, "OVERLAY", "GameFontHighlight", row[1], "TOPLEFT", 0, y)
        label:SetWidth(labelWidth)
        label:SetJustifyH("LEFT")
        UIHelpers.setTextColor(label, "INFO_TEXT")
        local value = UIHelpers.createFontString(content, "OVERLAY", "GameFontHighlight", row[2], "TOPLEFT", labelWidth, y)
        value:SetWidth(width - labelWidth - 30)
        value:SetJustifyH("LEFT")
    end

    if note then
        local noteText = UIHelpers.createFontString(content, "OVERLAY", "GameFontDisableSmall", note,
            "TOPLEFT", 0, -#rows * rowHeight - 8)
        noteText:SetWidth(width - 30)
        noteText:SetJustifyH("LEFT")
        UIHelpers.setTextColor(noteText, "INFO_TEXT")
    end

    return section
end

return SeasonTitle
