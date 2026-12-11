-- luacheck settings (https://luacheck.readthedocs.io), read by AddonSentry and by
-- local runs: `luacheck .` from this folder.

-- Embedded libraries are checked in their own repositories.
exclude_files = { "Libs/", ".release/" }

max_line_length = false

-- Handlers keep the argument order the game calls them with, so an unused
-- argument, or a handler's own `self` inside a method, is expected.
ignore = { "212", "432/self" }

-- What the addon defines or writes to: its namespace, its saved variables (see the .toc), its slash command and its debug switch.
globals = {
	"MRM_RunHistory",
	"MRM_SavedVars",
	"MrMythical",
	"MrMythicalDebug",
	"SLASH_MRMYTHICAL1",
	"SlashCmdList",
}

-- The game API the addon reads. A name that is not listed is reported as
-- undefined, which is how a typo or a missing `local` shows up.
read_globals = {
	"C_AddOns",
	"C_ChallengeMode",
	"C_LFGList",
	"C_MythicPlus",
	"C_Timer",
	"CreateFrame",
	"date",
	"Enum",
	"GameTooltip",
	"GetAverageItemLevel",
	"GetCurrentRegion",
	"GetNumGroupMembers",
	"GetRealmName",
	"GetServerTime",
	"GetSpecialization",
	"GetSpecializationInfo",
	"hooksecurefunc",
	"InCombatLockdown",
	"IsAltKeyDown",
	"IsControlKeyDown",
	"IsInGroup",
	"IsInRaid",
	"issecretvalue",
	"IsShiftKeyDown",
	"ItemRefTooltip",
	"LibStub",
	"Menu",
	"RaiderIO",
	"RegionalUniqueNamesEnabled",
	"Settings",
	"SettingsPanel",
	"strsplit",
	"time",
	"TooltipDataProcessor",
	"UIParent",
	"UnitClass",
	"UnitExists",
	"UnitFullName",
	"UnitIsPlayer",
	"UnitName",
	"WOW_PROJECT_ID",
}

-- Tests run outside the game and stand in for its globals on purpose.
files["tests"] = {
	ignore = { "11.", "12.", "14." },
}
