--[[
TitleUtils.lua - Season title (top 0.1%) arithmetic

Purpose: Works out how far a score is from the season title cutoff, the next
         Keystone achievement, and how old the title data is. Pure functions:
         no frames and no game API calls, so tests run them outside the game.
         Mirrors titleStanding / nextTarget in the site's titleCutoff.ts.
Dependencies: None (reads MrMythical.TitleData only when given it)
Author: Braunerr
--]]

local MrMythical = MrMythical or {}
MrMythical.TitleUtils = {}

local TitleUtils = MrMythical.TitleUtils

local floor, ceil, max, abs = math.floor, math.ceil, math.max, math.abs

--- Projection horizon while the end of the season is not announced (site: PROJECTION_WEEKS).
TitleUtils.PROJECTION_WEEKS = 4

TitleUtils.TITLE_LABEL = "Season title (top 0.1%)"

--- Used when the data file has no milestones. Midnight Season 2 values, highest first.
TitleUtils.FALLBACK_MILESTONES = {
    { name = "Keystone Myth", score = 3600 },
    { name = "Keystone Legend", score = 3000 },
    { name = "Keystone Hero", score = 2500 },
    { name = "Keystone Master", score = 2000 },
    { name = "Keystone Conqueror", score = 1500 },
    { name = "Keystone Explorer", score = 1000 },
}

--- Rounds to one decimal, like the site's round1 (Math.round rounds halves up).
--- @param n number
--- @return number
function TitleUtils.round1(n)
    return floor(n * 10 + 0.5) / 10
end

--- Where a score stands against today's cutoff and the projected one.
--- @param score number Overall Mythic+ score
--- @param region table Region entry of TitleData.regions (cutoff, projected)
--- @return table { cutoff, gap, inRange, projectedGap } (projectedGap nil without a projection)
function TitleUtils.titleStanding(score, region)
    local cutoff = region.cutoff
    local projected = region.projected
    return {
        cutoff = cutoff,
        gap = max(0, TitleUtils.round1(cutoff - score)),
        inRange = score >= cutoff,
        projectedGap = projected and max(0, TitleUtils.round1(projected - score)) or nil,
    }
end

local function milestonesOf(region)
    if region and type(region.milestones) == "table" and #region.milestones > 0 then
        return region.milestones
    end
    return TitleUtils.FALLBACK_MILESTONES
end

local function lowestAbove(targets, score)
    local best
    for _, target in ipairs(targets) do
        if target.score > score and (not best or target.score < best.score) then
            best = target
        end
    end
    return best
end

--- The next Keystone achievement above the score; nil once all are reached.
--- @param score number
--- @param region table|nil Region entry (its milestones), nil for the fallback list
--- @return table|nil { label, score }
function TitleUtils.nextMilestone(score, region)
    local targets = {}
    for _, m in ipairs(milestonesOf(region)) do
        if type(m.score) == "number" then
            targets[#targets + 1] = { label = m.name, score = m.score }
        end
    end
    return lowestAbove(targets, score)
end

--- The next score worth aiming for: the nearest Keystone achievement or the
--- title (its projected cutoff when higher) above the score. Nil once the
--- score is above every target. Same rules as the site's nextTarget.
--- @param score number
--- @param region table|nil Region entry, nil when there is no title data
--- @return table|nil { label, score }
function TitleUtils.nextTarget(score, region)
    local targets = {}
    for _, m in ipairs(milestonesOf(region)) do
        if type(m.score) == "number" then
            targets[#targets + 1] = { label = m.name, score = m.score }
        end
    end
    if region and region.cutoff then
        -- Early in a season the title cutoff sits below the top achievements.
        targets[#targets + 1] = {
            label = TitleUtils.TITLE_LABEL,
            score = ceil(max(region.cutoff, region.projected or 0)),
        }
    end
    return lowestAbove(targets, score)
end

--- "updated 3 h ago" style age of a timestamp.
--- @param seconds number Age in seconds
--- @return string
function TitleUtils.formatAge(seconds)
    seconds = max(0, seconds or 0)
    if seconds < 60 then
        return "just now"
    elseif seconds < 3600 then
        return string.format("%d min ago", floor(seconds / 60))
    elseif seconds < 48 * 3600 then
        return string.format("%d h ago", floor(seconds / 3600))
    end
    return string.format("%d days ago", floor(seconds / 86400))
end

--- A score with one decimal only when it has one: 3521.4, 3600.
--- @param n number
--- @return string
function TitleUtils.formatScore(n)
    local r = TitleUtils.round1(n)
    if r == floor(r) then
        return string.format("%d", r)
    end
    return string.format("%.1f", r)
end

--- A change with its sign: +12.3, -4, 0.
--- @param n number
--- @return string
function TitleUtils.formatChange(n)
    local r = TitleUtils.round1(n)
    if r > 0 then
        return "+" .. TitleUtils.formatScore(r)
    elseif r < 0 then
        return "-" .. TitleUtils.formatScore(abs(r))
    end
    return "0"
end

--- "at season end" or "in 4 weeks".
--- @param region table Region entry
--- @return string
function TitleUtils.projectionWhen(region)
    if region.toSeasonEnd then
        return "at season end"
    end
    return string.format("in %d weeks", TitleUtils.PROJECTION_WEEKS)
end

--- Whether there is title data for a region.
--- @param titleData table|nil MrMythical.TitleData
--- @param regionSlug string|nil "us", "eu", "kr", "tw" or nil
--- @return string status "ok", "placeholder", "unsupported" or "missing"
--- @return table|nil region The region entry when status is "ok"
function TitleUtils.regionStatus(titleData, regionSlug)
    if not regionSlug then
        return "unsupported", nil
    end
    if type(titleData) ~= "table" or not titleData.generatedAt or titleData.generatedAt <= 0 then
        return "placeholder", nil
    end
    local region = type(titleData.regions) == "table" and titleData.regions[regionSlug] or nil
    if type(region) ~= "table" or type(region.cutoff) ~= "number" or region.cutoff <= 0 then
        return "missing", nil
    end
    return "ok", region
end

--- Everything the dashboard's title section shows, as plain values.
--- @param titleData table|nil MrMythical.TitleData
--- @param regionSlug string|nil
--- @param score number Overall Mythic+ score
--- @param now number Epoch seconds
--- @return table summary
function TitleUtils.buildSummary(titleData, regionSlug, score, now)
    score = tonumber(score) or 0
    local status, region = TitleUtils.regionStatus(titleData, regionSlug)
    local summary = {
        status = status,
        region = regionSlug,
        score = score,
        nextMilestone = TitleUtils.nextMilestone(score, region),
    }
    if summary.nextMilestone then
        summary.nextMilestone.gap = TitleUtils.round1(summary.nextMilestone.score - score)
    end
    if type(titleData) == "table" and (tonumber(titleData.generatedAt) or 0) > 0 and now then
        summary.age = TitleUtils.formatAge(now - titleData.generatedAt)
    end
    if status ~= "ok" or not region then
        return summary
    end

    local standing = TitleUtils.titleStanding(score, region)
    summary.cutoff = standing.cutoff
    summary.gap = standing.gap
    summary.inRange = standing.inRange
    summary.thisWeek = region.thisWeek
    summary.perWeek = region.perWeek
    summary.projected = region.projected
    summary.projectedAt = region.projectedAt
    summary.projectedGap = standing.projectedGap
    summary.projectionWhen = TitleUtils.projectionWhen(region)
    summary.players = region.players
    return summary
end

return TitleUtils
