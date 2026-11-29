-- Combat sessions, part 17: a character in a fight is not changed. From the call for
-- initiative until the session is over or left, there is no resting, no level taken
-- or undone, no new character, and the pages that edit the character directly are
-- greyed (Options/Root.lua asks F.Locked). What a turn does to the character (hit
-- points, slots, uses, conditions) goes on as ever. Before initiative is called, while
-- everyone gathers, nothing is locked.
--
-- This wraps RPSheet:LongRest, :ShortRest and :LevelDown, ns.OpenLevelDialog and
-- ns.OpenWizard: it loads after everything that defines or wraps them.
local _, ns = ...
local RPSheet = ns.addon
local F = ns.Fight

function F.Locked()
    return F.Mine() ~= nil and F.session.phase ~= "LOBBY"
end

-- True, with the reason said, when `what` has to wait.
local function Held(what)
    if not F.Locked() then return false end
    RPSheet:Print(("Your character is in a fight: %s waits until it is over, or until you leave it."):format(what))
    return true
end

local LongRest, ShortRest, LevelDown = RPSheet.LongRest, RPSheet.ShortRest, RPSheet.LevelDown

function RPSheet:LongRest(...)
    if Held("a long rest") then return end
    return LongRest(self, ...)
end

function RPSheet:ShortRest(...)
    if Held("a short rest") then return end
    return ShortRest(self, ...)
end

function RPSheet:LevelDown(...)
    if Held("undoing a level") then return end
    return LevelDown(self, ...)
end

local OpenLevelDialog, OpenWizard = ns.OpenLevelDialog, ns.OpenWizard

function ns.OpenLevelDialog(...)
    if Held("taking a level") then return end
    return OpenLevelDialog(...)
end

function ns.OpenWizard(...)
    if Held("a new character") then return end
    return OpenWizard(...)
end
