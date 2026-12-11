-- Run from the repository root: lua tests/title_utils_test.lua
-- Checks the season title arithmetic in Utils/TitleUtils.lua without the game.
-- Cases follow the site's titleStanding / nextTarget (titleCutoff.ts).

MrMythical = {}
dofile("Utils/TitleUtils.lua")
local T = MrMythical.TitleUtils

local failures, checks = 0, 0
local function eq(actual, expected, what)
    checks = checks + 1
    if actual ~= expected then
        failures = failures + 1
        print(("FAIL %s: expected %s, got %s"):format(what, tostring(expected), tostring(actual)))
    end
end

-- round1 rounds halves up, like Math.round(n * 10) / 10
eq(T.round1(12.34), 12.3, "round1 down")
eq(T.round1(12.35), 12.4, "round1 half up")
eq(T.round1(-0.04), 0, "round1 small negative")

local eu = {
    cutoff = 3521.4, players = 1203, population = 1203456,
    thisWeek = 12.3, perWeek = 30.1,
    projected = 3610, projectedAt = 1798934400, toSeasonEnd = false,
    updatedAt = 1796810000,
    milestones = { { name = "Keystone Myth", score = 3600 }, { name = "Keystone Legend", score = 3000 } },
}

-- titleStanding
local s = T.titleStanding(3400, eu)
eq(s.cutoff, 3521.4, "standing cutoff")
eq(s.gap, 121.4, "standing gap")
eq(s.inRange, false, "standing not in range")
eq(s.projectedGap, 210, "standing projected gap")

s = T.titleStanding(3521.4, eu)
eq(s.gap, 0, "at the cutoff: gap 0")
eq(s.inRange, true, "at the cutoff: in range")

s = T.titleStanding(3700, eu)
eq(s.gap, 0, "above: gap never negative")
eq(s.projectedGap, 0, "above: projected gap never negative")

s = T.titleStanding(3000, { cutoff = 3100 })
eq(s.projectedGap, nil, "no projection: projected gap nil")

-- nextTarget: milestones plus the title (projected when higher), lowest above the score
local t = T.nextTarget(2900, eu)
eq(t.label, "Keystone Legend", "next target below Legend")
eq(t.score, 3000, "next target score")
t = T.nextTarget(3000, eu)
eq(t.label, "Keystone Myth", "a score equal to a target has passed it")
eq(t.score, 3600, "Myth comes before the title")
t = T.nextTarget(3605, eu)
eq(t.label, T.TITLE_LABEL, "title above Myth")
eq(t.score, 3610, "title target uses the projected cutoff when higher")
t = T.nextTarget(3650, eu)
eq(t, nil, "nothing above")
t = T.nextTarget(3520, { cutoff = 3520.2, milestones = {} })
eq(t.label, T.TITLE_LABEL, "empty milestones fall back, title still counts")
eq(t.score, 3521, "title target rounds up")
t = T.nextTarget(2600, nil)
eq(t.label, "Keystone Legend", "no data: fallback milestones")
-- Early in a season the cutoff sits below the top achievements.
t = T.nextTarget(2600, { cutoff = 2800, milestones = eu.milestones })
eq(t.label, T.TITLE_LABEL, "early season: title before Legend")
eq(t.score, 2800, "early season title score")

-- nextMilestone: achievements only
local m = T.nextMilestone(3400, eu)
eq(m.label, "Keystone Myth", "next milestone")
eq(T.nextMilestone(3600, eu), nil, "all milestones reached")
eq(T.nextMilestone(1200, nil).label, "Keystone Conqueror", "fallback milestone")

-- Formatting
eq(T.formatAge(30), "just now", "age seconds")
eq(T.formatAge(125), "2 min ago", "age minutes")
eq(T.formatAge(3 * 3600 + 100), "3 h ago", "age hours")
eq(T.formatAge(3 * 86400), "3 days ago", "age days")
eq(T.formatAge(-50), "just now", "clock skew")
eq(T.formatScore(3521.4), "3521.4", "score with decimal")
eq(T.formatScore(3600), "3600", "whole score")
eq(T.formatScore(3599.96), "3600", "rounded to whole")
eq(T.formatChange(12.3), "+12.3", "positive change")
eq(T.formatChange(-4), "-4", "negative change")
eq(T.formatChange(0.01), "0", "no change")
eq(T.projectionWhen(eu), "in 4 weeks", "projection horizon")
eq(T.projectionWhen({ toSeasonEnd = true }), "at season end", "projection to season end")

-- regionStatus
eq(T.regionStatus({ generatedAt = 0, regions = {} }, "eu"), "placeholder", "placeholder file")
eq(T.regionStatus(nil, "eu"), "placeholder", "no file")
eq(T.regionStatus({ generatedAt = 100, regions = {} }, nil), "unsupported", "unsupported region")
eq(T.regionStatus({ generatedAt = 100, regions = { us = eu } }, "eu"), "missing", "region missing")
local status, region = T.regionStatus({ generatedAt = 100, regions = { eu = eu } }, "eu")
eq(status, "ok", "region present")
eq(region, eu, "region entry returned")

-- buildSummary
local data = { generatedAt = 1796820000, season = "season-mn-2", regions = { eu = eu } }
local sum = T.buildSummary(data, "eu", 3400, 1796820000 + 3 * 3600)
eq(sum.status, "ok", "summary status")
eq(sum.cutoff, 3521.4, "summary cutoff")
eq(sum.gap, 121.4, "summary gap")
eq(sum.inRange, false, "summary in range")
eq(sum.thisWeek, 12.3, "summary this week")
eq(sum.projected, 3610, "summary projected")
eq(sum.projectedGap, 210, "summary projected gap")
eq(sum.projectionWhen, "in 4 weeks", "summary projection when")
eq(sum.age, "3 h ago", "summary age")
eq(sum.nextMilestone.label, "Keystone Myth", "summary next milestone")
eq(sum.nextMilestone.gap, 200, "summary next milestone gap")

sum = T.buildSummary({ generatedAt = 0, regions = {} }, "eu", 2100, 1000)
eq(sum.status, "placeholder", "placeholder summary")
eq(sum.age, nil, "placeholder has no age")
eq(sum.cutoff, nil, "placeholder has no cutoff")
eq(sum.nextMilestone.label, "Keystone Hero", "placeholder still gives a milestone")

sum = T.buildSummary(data, "us", 2100, 1796820000 + 120)
eq(sum.status, "missing", "missing region summary")
eq(sum.age, "2 min ago", "missing region still has the file's age")

sum = T.buildSummary(data, "eu", nil, 1796820000)
eq(sum.score, 0, "missing score counts as 0")

-- The placeholder data file shipped in the repo loads and reads as "no data yet"
dofile("Data/TitleData.lua")
eq(MrMythical.TitleData.generatedAt, 0, "placeholder file generatedAt")
eq(T.buildSummary(MrMythical.TitleData, "eu", 2000, 1000).status, "placeholder", "placeholder file status")

-- Dashboard rows (UI/SeasonTitle.lua) from a summary, with the real score colours
-- The game runs Lua 5.1, where unpack is a global; newer Lua keeps it in table.
rawset(_G, "unpack", rawget(_G, "unpack") or rawget(table, "unpack"))
dofile("Data/ConfigData.lua")
dofile("Data/GradientsData.lua")
dofile("Utils/ColorUtils.lua")
dofile("UI/SeasonTitle.lua")
MRM_SavedVars = {}
local function find(rows, label)
    for _, row in ipairs(rows) do
        if row[1] == label then return row[2] end
    end
end
local rows, note = MrMythical.SeasonTitle.buildRows(T.buildSummary(data, "eu", 3400, 1796820000 + 3 * 3600))
eq(find(rows, "Title cutoff (EU)"), MrMythical.ColorUtils.getScoreColor(3521.4) .. "3521.4|r", "cutoff row coloured")
eq(find(rows, "Still needed"), "+121.4 points", "still needed row")
eq(find(rows, "Cutoff change this week"), "+12.3", "this week row")
eq(find(rows, "Projected cutoff"):find("in 4 weeks", 1, true) ~= nil, true, "projection row says when")
eq(find(rows, "Needed for the projection"), "+210 points", "projection gap row")
eq(find(rows, "Next achievement"):find("Keystone Myth", 1, true) ~= nil, true, "next achievement row")
eq(note:find("updated 3 h ago", 1, true) ~= nil, true, "note gives the age")
rows, note = MrMythical.SeasonTitle.buildRows(T.buildSummary(MrMythical.TitleData, "eu", 2000, 1000))
eq(note:find("No title data", 1, true) ~= nil, true, "placeholder note")
eq(find(rows, "Title cutoff (EU)"), nil, "placeholder: no cutoff row")
eq(MrMythical.ColorUtils.getScoreColor(4400), "|cffff8000", "top score colour")
eq(MrMythical.ColorUtils.getScoreColor(10), "|cffffffff", "lowest tier colour below the scale")
MRM_SavedVars.PLAIN_SCORE_COLORS = true
eq(MrMythical.ColorUtils.getScoreColor(4400), "|cffffffff", "plain colours option")

if failures > 0 then
    print(("%d of %d checks failed"):format(failures, checks))
    os.exit(1)
end
print(("title_utils_test: all %d checks passed"):format(checks))
