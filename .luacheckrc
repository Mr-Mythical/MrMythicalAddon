-- luacheck settings (https://luacheck.readthedocs.io), read by AddonSentry and
-- by local runs. The WoW API itself is left to the checker's own definitions.

-- Embedded libraries are checked in their own repositories.
exclude_files = { "Libs/", ".release/" }

-- `self` is unused in many methods that must keep the colon form.
self = false

-- What the addon itself defines: its namespace, its saved variables (see the
-- .toc), its slash command and its debug switch.
globals = {
	"MrMythical",
	"MRM_SavedVars",
	"MRM_RunHistory",
	"MrMythicalDebug",
	"SLASH_MRMYTHICAL1",
	"SlashCmdList",
}

-- Game globals that are checked for before use, and the embedded LibStub.
read_globals = {
	"LibStub",
	"RegionalUniqueNamesEnabled",
	"issecretvalue",
}

-- Tests run outside the game and stand in for its globals on purpose, so the
-- warnings about defining, setting and reading globals do not apply to them.
files["tests"] = {
	ignore = { "11.", "12.", "14." },
}
