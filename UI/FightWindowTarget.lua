-- The combat window's target line, above the tabs: who is picked among the tiles of
-- the roster. That is who this character's attacks are aimed at, so the
-- session can say whether an attack roll hits (Integrations/FightGate.lua, F.Target).
-- An attack that is clicked with no one picked first asks here who it is for.
local _, ns = ...
local UI = ns.UI
local F = ns.Fight

-- Everyone in the fight but this character, in the order of the roster.
function F.Others()
    local list, me = {}, F.Me()
    for _, key in ipairs(F.Roster()) do
        if key ~= me then list[#list + 1] = key end
    end
    return list
end

-- Who this character's attacks are aimed at: never itself.
local function Aimed()
    local key = F.Target()
    return key ~= F.Me() and key or nil
end

-- Runs an action of the combat window (Integrations/FightActions.lua). An attack with
-- no target is held until one is picked in the target row.
function F.Act(entry)
    if entry.section == "Attack" and not Aimed() and #F.Others() > 0 then
        F.aiming = { name = entry.name, run = entry.run }
        F.Changed()
        return
    end
    F.aiming = nil
    entry.run()
end

-- The attack that waited for a target goes on, at `key` or at no one in the fight.
local function Loose(key)
    local held = F.aiming
    F.aiming = nil
    F.target = key
    if held then held.run() end
    F.Changed()
end

-- A click on a combatant's tile (UI/FightWindowRoster.lua): the attack that waits is
-- aimed at them, or they are picked, or let go when they were.
function F.PickTarget(key)
    if F.aiming then
        if key ~= F.Me() then Loose(key) end
        return
    end
    F.target = F.target ~= key and key or nil
    F.Changed()
end

function UI.AddFightTarget(self, body, session)
    if not F.Running() then
        F.aiming = nil
        return
    end
    if #F.Others() == 0 then
        F.aiming = nil
        return
    end
    local aimed, held = Aimed(), F.aiming
    if held then
        UI.AddLabel(body, 1, ("%sWho is %s for? Click their picture above.|r"):format(UI.MARK, held.name))
        UI.AddButton(body, 0.5, "No one in the fight", function() Loose(nil) end, "No one in the fight",
            ("%s is rolled without a target: the session doesn't say whether it hits."):format(held.name))
        UI.AddButton(body, 0.5, "Call it off", function()
            F.aiming = nil
            F.Changed()
        end, "Call it off", "Nothing is rolled and nothing is spent.")
    else
        UI.AddLabel(body, 1, aimed and ("Target: %s%s|r"):format(UI.ACCENT, session.members[aimed].name)
            or (UI.GREY .. "Target: no one. Click a picture above to aim your attacks.|r"), nil, "Target",
            "Your attacks are aimed at whoever is picked among the pictures above, and the session says whether an attack roll hits. With no one picked an attack asks first.")
    end
end
