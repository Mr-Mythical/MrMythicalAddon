--[[
LinkUtils.lua - Mr. Mythical site links and supporter badges

Purpose: "Copy Mr. Mythical link" in right-click menus and /mrm link, and the
         supporter badge on player tooltips. Works out a character's name and
         realm from a unit, a menu or typed text, and skips anything the game
         hands over as a secret value (Midnight: combat and instances).
Dependencies: LibMrMythicalUI-1.0 (Mythical.lua), SupporterData
Author: Braunerr
--]]

local MrMythical = MrMythical or {}
MrMythical.LinkUtils = {}

local LinkUtils = MrMythical.LinkUtils

LinkUtils.MENU_TEXT = "Copy Mr. Mythical link"

--- Unit popup menus (Blizzard tags them "MENU_UNIT_" .. which) that can show a player.
LinkUtils.UNIT_MENUS = {
    "SELF",
    "PLAYER",
    "PARTY",
    "RAID_PLAYER",
    "RAID",
    "ENEMY_PLAYER",
    "TARGET",
    "FOCUS",
    "ARENAENEMY",
    "FRIEND",
    "BN_FRIEND",
    "CHAT_ROSTER",
    "GUILD",
    "GUILD_OFFLINE",
    "COMMUNITIES_WOW_MEMBER",
    "COMMUNITIES_GUILD_MEMBER",
}

--- Group finder menus: they pass no contextData; the owner frame holds the ids.
LinkUtils.LFG_MENUS = {
    MENU_LFG_FRAME_SEARCH_ENTRY = "leader",
    MENU_LFG_FRAME_MEMBER_APPLY = "applicant",
}

local function getUILib()
    return LibStub and LibStub("LibMrMythicalUI-1.0", true) or nil
end

--- True for a secret value (Midnight), which cannot be compared, joined or used as a key.
--- @param value any
--- @return boolean
function LinkUtils.isSecret(value)
    if issecretvalue and issecretvalue(value) then
        return true
    end
    return false
end

--- A usable string: not secret, not empty.
local function plainString(value)
    if LinkUtils.isSecret(value) or type(value) ~= "string" or value == "" then
        return nil
    end
    return value
end

--- Splits "Name-Realm" (or takes "Name" with a separate realm).
--- @param fullName string|nil
--- @param realm string|nil Realm to use when fullName has none
--- @return string|nil name, string|nil realm
function LinkUtils.splitName(fullName, realm)
    fullName = plainString(fullName)
    if not fullName then
        return nil, nil
    end
    local name, ownRealm = fullName:match("^([^%-]+)%-(.+)$")
    if not name then
        name = fullName
    end
    return name, plainString(ownRealm) or plainString(realm)
end

--- Name and realm of a player unit; nil for NPCs, missing units and secret values.
--- The realm is nil for your own realm.
--- @param unit string Unit token
--- @return string|nil name, string|nil realm
function LinkUtils.nameRealmFromUnit(unit)
    if LinkUtils.isSecret(unit) or type(unit) ~= "string" or not UnitExists or not UnitIsPlayer then
        return nil, nil
    end
    local ok, exists, isPlayer = pcall(function()
        return UnitExists(unit), UnitIsPlayer(unit)
    end)
    if not ok or LinkUtils.isSecret(exists) or LinkUtils.isSecret(isPlayer) or not exists or not isPlayer then
        return nil, nil
    end
    local okName, name, realm = pcall(UnitFullName, unit)
    if not okName then
        return nil, nil
    end
    name = plainString(name)
    if not name or LinkUtils.isSecret(realm) then
        return nil, nil
    end
    return name, plainString(realm)
end

--- Group finder: the listing's leader or an applicant, from the menu's owner frame.
local function nameRealmFromLFG(kind, owner)
    if type(owner) ~= "table" or not C_LFGList then
        return nil, nil
    end
    if kind == "leader" then
        local resultID = owner.resultID
        if not resultID or not C_LFGList.GetSearchResultInfo then
            return nil, nil
        end
        local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
        if not ok or type(info) ~= "table" or LinkUtils.isSecret(info) then
            return nil, nil
        end
        return LinkUtils.splitName(info.leaderName)
    end
    local memberIdx = owner.memberIdx
    local parent = owner.GetParent and owner:GetParent()
    local applicantID = parent and parent.applicantID
    if not memberIdx or not applicantID or not C_LFGList.GetApplicantMemberInfo then
        return nil, nil
    end
    local ok, fullName = pcall(C_LFGList.GetApplicantMemberInfo, applicantID, memberIdx)
    if not ok then
        return nil, nil
    end
    return LinkUtils.splitName(fullName)
end

--- Name and realm for a tagged menu (Menu.ModifyMenu callback arguments).
--- @param tag string The menu tag the callback was registered for
--- @param owner table|nil Frame the menu opened from
--- @param contextData table|nil Unit popup context (unit, name, server, chatTarget, accountInfo, ...)
--- @return string|nil name, string|nil realm (realm nil for your own realm)
function LinkUtils.nameRealmFromMenu(tag, owner, contextData)
    local lfgKind = LinkUtils.LFG_MENUS[tag]
    if lfgKind then
        return nameRealmFromLFG(lfgKind, owner)
    end
    if type(contextData) ~= "table" then
        return nil, nil
    end

    if contextData.unit ~= nil then
        local name, realm = LinkUtils.nameRealmFromUnit(contextData.unit)
        if name then
            return name, realm
        end
        -- Fall through: a menu for a unit that is gone may still carry its name.
    end

    local account = contextData.accountInfo
    if type(account) == "table" and not LinkUtils.isSecret(account) then
        local game = account.gameAccountInfo
        if type(game) == "table" and not LinkUtils.isSecret(game) then
            local name, realm = plainString(game.characterName), plainString(game.realmName)
            -- Friends in other games or on Classic have no Retail character: no link.
            if WOW_PROJECT_ID and game.wowProjectID and game.wowProjectID ~= WOW_PROJECT_ID then
                return nil, nil
            end
            if name and realm then
                return name, realm
            end
        end
        return nil, nil
    end

    -- Chat names: chatTarget keeps "Name-Realm"; name has the realm split off
    -- into surname (or server, from callers that pass it).
    local realm = plainString(contextData.server)
    if not realm and not (RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()) then
        realm = plainString(contextData.surname)
    end
    local fullName = plainString(contextData.chatTarget) or plainString(contextData.name)
    return LinkUtils.splitName(fullName, realm)
end

--- The character's mrmythical.com address; nil outside the regions the site covers.
--- @param name string
--- @param realm string|nil nil for your own realm
--- @return string|nil
function LinkUtils.characterURL(name, realm)
    local Lib = getUILib()
    if not Lib or not Lib.CharacterURL or not plainString(name) then
        return nil
    end
    return Lib:CharacterURL(name, plainString(realm))
end

--- Opens the copy dialog with a character's link, or explains why there is none.
--- @param name string
--- @param realm string|nil
--- @return boolean shown
function LinkUtils.showCharacterLink(name, realm)
    local url = LinkUtils.characterURL(name, realm)
    if not url then
        print("|cffffcc00Mr. Mythical:|r no site link for this character (the site covers US, EU, KR and TW).")
        return false
    end
    local title = realm and (name .. "-" .. realm) or name
    getUILib():ShowCopyDialog("Mr. Mythical: " .. title, url)
    return true
end

--- /mrm link [Name-Realm]: the named character, else your target if it is a player, else you.
--- @param text string|nil Everything after "link"
function LinkUtils.handleLinkCommand(text)
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    local name, realm
    if text ~= "" then
        name, realm = LinkUtils.splitName(text)
    else
        name, realm = LinkUtils.nameRealmFromUnit("target")
        if not name then
            name, realm = LinkUtils.nameRealmFromUnit("player")
        end
    end
    if not name then
        print("|cffffcc00Mr. Mythical:|r usage: /mrm link (your target, else you) or /mrm link Name-Realm")
        return
    end
    LinkUtils.showCharacterLink(name, realm)
end

local function menuLinksEnabled()
    return not (MRM_SavedVars and MRM_SavedVars.SHOW_MENU_LINKS == false)
end

--- Builds the menu callback for one tag.
--- @param tag string
--- @return function callback(owner, rootDescription, contextData)
function LinkUtils.makeMenuCallback(tag)
    return function(owner, rootDescription, contextData)
        if not menuLinksEnabled() or not rootDescription then
            return
        end
        local ok, name, realm = pcall(LinkUtils.nameRealmFromMenu, tag, owner, contextData)
        if not ok or not name or not LinkUtils.characterURL(name, realm) then
            return
        end
        rootDescription:CreateDivider()
        rootDescription:CreateButton(LinkUtils.MENU_TEXT, function()
            LinkUtils.showCharacterLink(name, realm)
        end)
    end
end

--- All menu tags the link entry goes into.
--- @return table
function LinkUtils.menuTags()
    local tags = {}
    for _, which in ipairs(LinkUtils.UNIT_MENUS) do
        tags[#tags + 1] = "MENU_UNIT_" .. which
    end
    for tag in pairs(LinkUtils.LFG_MENUS) do
        tags[#tags + 1] = tag
    end
    table.sort(tags)
    return tags
end

local menusRegistered = false

--- Adds the link entry to the menus once. The option is read each time a menu opens,
--- since Blizzard's Menu API has no way to take a modification back.
function LinkUtils.registerMenus()
    if menusRegistered or not (Menu and Menu.ModifyMenu) then
        return
    end
    menusRegistered = true
    for _, tag in ipairs(LinkUtils.menuTags()) do
        Menu.ModifyMenu(tag, LinkUtils.makeMenuCallback(tag))
    end
end

--[[ Supporter badge ]]

--- True when the character shows a Mr. Mythical supporter badge on the site.
--- @param name string
--- @param realm string|nil nil for your own realm
--- @return boolean
function LinkUtils.isSupporter(name, realm)
    local data = MrMythical.SupporterData
    local Lib = getUILib()
    if type(data) ~= "table" or type(data.characters) ~= "table" or not Lib or not plainString(name) then
        return false
    end
    local key = Lib:CharacterKey(name, plainString(realm))
    return key ~= nil and data.characters[key] == true
end

local function badgeEnabled()
    return not (MRM_SavedVars and MRM_SavedVars.SHOW_SUPPORTER_BADGE == false)
end

--- TooltipDataProcessor post-call for unit tooltips.
--- @param tooltip GameTooltip
function LinkUtils.onUnitTooltip(tooltip)
    if not badgeEnabled() or type(tooltip) ~= "table" or not tooltip.GetUnit or not tooltip.AddLine then
        return
    end
    local data = MrMythical.SupporterData
    if type(data) ~= "table" or type(data.characters) ~= "table" or next(data.characters) == nil then
        return
    end
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    if not ok or LinkUtils.isSecret(unit) or not unit then
        return
    end
    local name, realm = LinkUtils.nameRealmFromUnit(unit)
    if name and LinkUtils.isSupporter(name, realm) then
        tooltip:AddLine(getUILib():SupporterBadgeText())
    end
end

--- Hooks unit tooltips once.
function LinkUtils.registerTooltip()
    if LinkUtils._tooltipRegistered or not (TooltipDataProcessor and Enum and Enum.TooltipDataType) then
        return
    end
    LinkUtils._tooltipRegistered = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, LinkUtils.onUnitTooltip)
end

return LinkUtils
