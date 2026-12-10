-- Run from the repository root: lua tests/link_utils_test.lua
-- Checks Utils/LinkUtils.lua (menu entries, /mrm link, supporter badge) without
-- the game, with the embedded LibMrMythicalUI and small stand-ins for WoW globals.

-- WoW stand-ins ---------------------------------------------------------------
function GetCurrentRegion() return 3 end -- eu
function GetNormalizedRealmName() return "TarrenMill" end
strmatch = string.match

-- Secret values: any table marked here counts as secret.
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
function issecretvalue(v) return v == SECRET end

local units = {
    player = { name = "Braunerr", realm = nil, isPlayer = true },
    target = { name = "Ëlf", realm = "AggraPortuguês", isPlayer = true },
    focus = { name = "Training Dummy", isPlayer = false },
    party1 = { name = SECRET, realm = SECRET, isPlayer = true },
    party2 = { name = "Secretrealm", realm = SECRET, isPlayer = true },
}
function UnitExists(unit) return units[unit] ~= nil end
function UnitIsPlayer(unit) return units[unit] and units[unit].isPlayer or false end
function UnitFullName(unit) local u = units[unit]; if u then return u.name, u.realm end end
function RegionalUniqueNamesEnabled() return false end
WOW_PROJECT_ID = 1

C_LFGList = {
    GetSearchResultInfo = function(id)
        if id == 7 then return { leaderName = "Leader-Kazzak" } end
        if id == 8 then return { leaderName = nil } end
        if id == 9 then return { leaderName = SECRET } end
    end,
    GetApplicantMemberInfo = function(applicantID, memberIdx)
        if applicantID == 3 and memberIdx == 1 then return "Applicant" end
        if applicantID == 3 and memberIdx == 2 then return "Other-Draenor" end
    end,
}

local registered = {}
Menu = { ModifyMenu = function(tag, callback) registered[tag] = callback end }

local tooltipCallbacks = {}
Enum = { TooltipDataType = { Unit = 2 } }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) tooltipCallbacks[kind] = fn end }

local printed = {}
print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end

-- Load the embedded lib and the addon modules ---------------------------------
dofile("Libs/LibMrMythicalUI/LibStub/LibStub.lua")
assert(loadfile("Libs/LibMrMythicalUI/Core.lua"))("MrMythical")
dofile("Libs/LibMrMythicalUI/Mythical.lua")
local lib = LibStub("LibMrMythicalUI-1.0")
local copied = {}
function lib:ShowCopyDialog(title, text) copied[#copied + 1] = { title = title, text = text } end

MrMythical = {}
MRM_SavedVars = {}
dofile("Data/SupporterData.lua")
dofile("Utils/LinkUtils.lua")
local L = MrMythical.LinkUtils

local failures, checks = 0, 0
local function eq(actual, expected, what)
    checks = checks + 1
    if actual ~= expected then
        failures = failures + 1
        io.stdout:write(("FAIL %s: expected %s, got %s\n"):format(what, tostring(expected), tostring(actual)))
    end
end

-- Placeholder data file loads with the contract fields
eq(MrMythical.SupporterData.generatedAt, 0, "supporter placeholder generatedAt")
eq(next(MrMythical.SupporterData.characters), nil, "supporter placeholder is empty")

-- splitName
local n, r = L.splitName("Name-Tarren Mill")
eq(n, "Name", "split name"); eq(r, "Tarren Mill", "split realm")
n, r = L.splitName("Name-Azjol-Nerub")
eq(r, "Azjol-Nerub", "realm with a hyphen")
n, r = L.splitName("Name", "Draenor")
eq(n, "Name", "name only"); eq(r, "Draenor", "fallback realm")
n, r = L.splitName("Name")
eq(r, nil, "no realm")
eq(L.splitName(""), nil, "empty")
eq(L.splitName(SECRET), nil, "secret name")
eq(L.splitName(nil), nil, "nil name")

-- Units
n, r = L.nameRealmFromUnit("player")
eq(n, "Braunerr", "player name"); eq(r, nil, "own realm is nil")
n, r = L.nameRealmFromUnit("target")
eq(n, "Ëlf", "target name"); eq(r, "AggraPortuguês", "target realm")
eq(L.nameRealmFromUnit("focus"), nil, "NPC gives nothing")
eq(L.nameRealmFromUnit("party1"), nil, "secret name gives nothing")
eq(L.nameRealmFromUnit("party2"), nil, "secret realm gives nothing")
eq(L.nameRealmFromUnit("raid40"), nil, "missing unit")
eq(L.nameRealmFromUnit(SECRET), nil, "secret unit token")

-- Menus: tags
local tags = L.menuTags()
local tagSet = {}
for _, t in ipairs(tags) do tagSet[t] = true end
for _, t in ipairs({ "MENU_UNIT_SELF", "MENU_UNIT_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER",
    "MENU_UNIT_FRIEND", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_COMMUNITIES_GUILD_MEMBER",
    "MENU_UNIT_COMMUNITIES_WOW_MEMBER", "MENU_LFG_FRAME_SEARCH_ENTRY", "MENU_LFG_FRAME_MEMBER_APPLY" }) do
    eq(tagSet[t], true, "tag " .. t)
end

-- Menus: name and realm from the callback arguments
n, r = L.nameRealmFromMenu("MENU_UNIT_TARGET", nil, { unit = "target", name = "Ëlf" })
eq(n, "Ëlf", "unit menu name"); eq(r, "AggraPortuguês", "unit menu realm")
n, r = L.nameRealmFromMenu("MENU_UNIT_FRIEND", nil, { name = "Chatter", surname = "Kazzak", chatTarget = "Chatter-Kazzak" })
eq(n, "Chatter", "chat name"); eq(r, "Kazzak", "chat realm from chatTarget")
n, r = L.nameRealmFromMenu("MENU_UNIT_FRIEND", nil, { name = "Chatter", surname = "Kazzak" })
eq(r, "Kazzak", "chat realm from surname")
n, r = L.nameRealmFromMenu("MENU_UNIT_COMMUNITIES_GUILD_MEMBER", nil, { name = "Guildie", server = "Silvermoon" })
eq(n, "Guildie", "community name"); eq(r, "Silvermoon", "community server")
n, r = L.nameRealmFromMenu("MENU_UNIT_FRIEND", nil, { name = "Local" })
eq(n, "Local", "same-realm name"); eq(r, nil, "same realm")
eq(L.nameRealmFromMenu("MENU_UNIT_FRIEND", nil, { name = SECRET }), nil, "secret menu name")
eq(L.nameRealmFromMenu("MENU_UNIT_PARTY", nil, { unit = "party1" }), nil, "secret unit in menu")
n, r = L.nameRealmFromMenu("MENU_UNIT_BN_FRIEND", nil, { accountInfo = { gameAccountInfo = {
    characterName = "Bnetfriend", realmName = "Ravencrest", wowProjectID = 1 } } })
eq(n, "Bnetfriend", "bnet name"); eq(r, "Ravencrest", "bnet realm")
eq(L.nameRealmFromMenu("MENU_UNIT_BN_FRIEND", nil, { accountInfo = { gameAccountInfo = {
    characterName = "Classic", realmName = "Firemaw", wowProjectID = 2 } } }), nil, "bnet friend on Classic")
eq(L.nameRealmFromMenu("MENU_UNIT_BN_FRIEND", nil, { accountInfo = { gameAccountInfo = {} } }), nil, "bnet friend not in game")

n, r = L.nameRealmFromMenu("MENU_LFG_FRAME_SEARCH_ENTRY", { resultID = 7 }, nil)
eq(n, "Leader", "lfg leader"); eq(r, "Kazzak", "lfg leader realm")
eq(L.nameRealmFromMenu("MENU_LFG_FRAME_SEARCH_ENTRY", { resultID = 8 }, nil), nil, "lfg leader hidden")
eq(L.nameRealmFromMenu("MENU_LFG_FRAME_SEARCH_ENTRY", { resultID = 9 }, nil), nil, "lfg leader secret")
local applicantParent = { applicantID = 3 }
local function member(idx) return { memberIdx = idx, GetParent = function() return applicantParent end } end
n, r = L.nameRealmFromMenu("MENU_LFG_FRAME_MEMBER_APPLY", member(1), nil)
eq(n, "Applicant", "applicant same realm"); eq(r, nil, "applicant realm nil")
n, r = L.nameRealmFromMenu("MENU_LFG_FRAME_MEMBER_APPLY", member(2), nil)
eq(r, "Draenor", "applicant other realm")
eq(L.nameRealmFromMenu("MENU_LFG_FRAME_MEMBER_APPLY", member(5), nil), nil, "applicant gone")

-- Menus: registration and the entry itself
L.registerMenus()
L.registerMenus() -- second call does nothing
local count = 0
for _ in pairs(registered) do count = count + 1 end
eq(count, #tags, "one callback per tag")

local function fakeRoot()
    local root = { items = {} }
    function root:CreateDivider() self.items[#self.items + 1] = { kind = "divider" } end
    function root:CreateButton(text, fn) self.items[#self.items + 1] = { kind = "button", text = text, fn = fn } end
    return root
end

local root = fakeRoot()
registered.MENU_UNIT_TARGET(nil, root, { unit = "target" })
eq(#root.items, 2, "divider and button added")
eq(root.items[2].text, "Copy Mr. Mythical link", "button text")
root.items[2].fn()
eq(copied[#copied].text, "https://mrmythical.com/character/eu/aggraportugues/%C3%ABlf?src=addon", "copied link")
eq(copied[#copied].title, "Mr. Mythical: Ëlf-AggraPortuguês", "dialog title")

root = fakeRoot()
registered.MENU_UNIT_TARGET(nil, root, { unit = "focus" })
eq(#root.items, 0, "no entry for an NPC")
root = fakeRoot()
registered.MENU_UNIT_PARTY(nil, root, { unit = "party1" })
eq(#root.items, 0, "no entry for a secret unit")

MRM_SavedVars.SHOW_MENU_LINKS = false
root = fakeRoot()
registered.MENU_UNIT_TARGET(nil, root, { unit = "target" })
eq(#root.items, 0, "option off: no entry")
MRM_SavedVars.SHOW_MENU_LINKS = true

-- Unsupported region (China): no entry, no link
GetCurrentRegion = function() return 5 end
root = fakeRoot()
registered.MENU_UNIT_TARGET(nil, root, { unit = "target" })
eq(#root.items, 0, "unsupported region: no entry")
eq(L.showCharacterLink("Someone", "Kazzak"), false, "unsupported region: no dialog")
GetCurrentRegion = function() return 3 end

-- /mrm link
local before = #copied
L.handleLinkCommand("")
eq(copied[#copied].text, "https://mrmythical.com/character/eu/aggraportugues/%C3%ABlf?src=addon", "/mrm link uses the target")
units.target = nil
L.handleLinkCommand(nil)
eq(copied[#copied].text, "https://mrmythical.com/character/eu/tarrenmill/braunerr?src=addon", "/mrm link falls back to you")
L.handleLinkCommand("  Somebody-Tarren Mill ")
eq(copied[#copied].text, "https://mrmythical.com/character/eu/tarrenmill/somebody?src=addon", "/mrm link Name-Realm")
L.handleLinkCommand("Somebody")
eq(copied[#copied].text, "https://mrmythical.com/character/eu/tarrenmill/somebody?src=addon", "/mrm link Name: your realm")
eq(#copied, before + 4, "four dialogs")

-- Supporter badge
MrMythical.SupporterData = { generatedAt = 1, characters = { ["eu:tarrenmill:braunerr"] = true, ["eu:kazzak:fan"] = true } }
eq(L.isSupporter("Braunerr"), true, "supporter on own realm")
eq(L.isSupporter("Fan", "Kazzak"), true, "supporter on other realm")
eq(L.isSupporter("Nobody", "Kazzak"), false, "not a supporter")
eq(L.isSupporter(SECRET, "Kazzak"), false, "secret name")

L.registerTooltip()
local onTooltip = tooltipCallbacks[Enum.TooltipDataType.Unit]
eq(onTooltip, L.onUnitTooltip, "unit tooltip hook registered")
local function fakeTooltip(unit)
    local tip = { lines = {} }
    function tip:GetUnit() return "Name", unit end
    function tip:AddLine(text) self.lines[#self.lines + 1] = text end
    return tip
end
local tip = fakeTooltip("player")
onTooltip(tip)
eq(#tip.lines, 1, "badge added for a supporter")
eq(tip.lines[1], lib:SupporterBadgeText(), "badge text")
eq(tip.lines[1]:find("Mr. Mythical supporter", 1, true) ~= nil, true, "badge says supporter")
tip = fakeTooltip("party1")
onTooltip(tip)
eq(#tip.lines, 0, "secret unit: no badge")
tip = fakeTooltip(SECRET)
onTooltip(tip)
eq(#tip.lines, 0, "secret unit token: no badge")
tip = fakeTooltip("focus")
onTooltip(tip)
eq(#tip.lines, 0, "NPC: no badge")
MRM_SavedVars.SHOW_SUPPORTER_BADGE = false
tip = fakeTooltip("player")
onTooltip(tip)
eq(#tip.lines, 0, "option off: no badge")

if failures > 0 then
    io.stdout:write(("%d of %d checks failed\n"):format(failures, checks))
    os.exit(1)
end
io.stdout:write(("link_utils_test: all %d checks passed\n"):format(checks))
