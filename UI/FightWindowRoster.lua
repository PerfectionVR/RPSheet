-- The combat window's top: who is in the fight, in initiative order, each a tile
-- with a picture and a health bar (UI/Portrait.lua) that is clicked to pick them; the fight's log (Integrations/FightLog.lua);
-- and this character's own line: hit points, Armor Class, and what is left of its turn.
local _, ns = ...
local RPSheet = ns.addon
local UI = ns.UI
local F = ns.Fight
local AceGUI = LibStub("AceGUI-3.0")

local function Click(widget, _, button)
    widget:GetUserData("onClick")(button)
end

local RED = "|cffff5555"

-- A tile for each combatant, four to a row: the picture, the name, what there is to
-- say of them now, and their hit points. A click picks them (UI/FightWindowTarget.lua).
function UI.AddFightRoster(self, body, session)
    local target = F.joined and F.Target()
    local theme, owner = RPSheet.db.profile.theme, F.IsOwner()
    for _, key in ipairs(F.Roster()) do
        local member = session.members[key]
        local down, turn = member.hp <= 0, session.turn == key
        local template = F.Template(member)
        local usedUp = owner and F.CreatureUsedUp and F.CreatureUsedUp(key) or {}
        local notes = {}
        if key == target then notes[#notes + 1] = RED .. "target|r" end
        if turn then notes[#notes + 1] = UI.MARK .. "turn|r" end
        if down then notes[#notes + 1] = "down" end
        if #usedUp > 0 then notes[#notes + 1] = "used up" end
        if #notes == 0 then notes[1] = member.init and ("init %d"):format(member.init) or "no init yet" end

        local tile = AceGUI:Create("RPSheetPortrait")
        tile:SetStyle(theme, key == target and "target" or turn and "turn" or nil)
        tile:SetRelativeWidth(0.2495)
        tile:SetPicture(not member.npc and key or nil, ns.Rules.CreatureIcon(template, not member.npc), down)
        tile:SetName(F.MarkIcon(member.mark) .. (down and (UI.GREY .. member.name .. "|r") or member.name))
        tile:SetNote(table.concat(notes, ", "))
        tile:SetValue(member.hp, member.max, UI.HealthColor(member.hp, member.max))
        tile:SetUserData("onClick", function() F.PickTarget(key) end)
        tile:SetCallback("OnClick", Click)
        UI.AttachTooltip(tile, member.name, ("Initiative %s, Armor Class %d, %d of %d hit points.%s%s%s\n\nClick to pick %s: your attacks are aimed at them. Click again to pick no one.%s"):format(
            member.init and tostring(member.init) or "not rolled yet", member.ac, member.hp, member.max,
            member.npc and "\nRun by the session's owner." or "", turn and "\nIt is their turn." or "",
            #usedUp > 0 and ("\nUsed up: " .. table.concat(usedUp, ", ") .. ".") or "", member.name,
            owner and "\nAs the session's owner you also pick here who a saving throw, damage or healing is for, and who a creature of yours attacks." or ""))
        body:AddChild(tile)
    end
end

-- The log, in a part of its own that scrolls: every line this client has, the last
-- one at the bottom. One piece of text, so a long fight is still one row.
function UI.AddFightLog(self, body)
    local lines = F.LogLines()
    if #lines == 0 then return end
    local shown = {}
    for index, line in ipairs(lines) do shown[index] = F.LogText(line) end
    UI.AddLabel(body, 1, table.concat(shown, "\n"))
end

local FREE, USED = { 0.18, 0.75, 0.18 }, { 0.35, 0.35, 0.35 }

local function Slot(name, used)
    local color = used and USED or FREE
    return ("%s %s%s|r"):format(UI.Pip(color[1], color[2], color[3]), used and UI.GREY or "", name)
end

-- This character's own line, under the roster.
function UI.AddFightStatus(self, body)
    local me = F.Mine()
    if not me then return end
    local text = ("HP %d/%d  AC %d"):format(me.hp, me.max, me.ac)
    if F.Running() then
        local used = F.used
        text = ("%s    %s  %s  %s"):format(text, Slot("Action", used.action and (used.attacks or 0) <= 0), Slot("Bonus", used.bonus),
            Slot("Reaction", RPSheet:State().reactionUsed))
    end
    UI.AddLabel(body, 1, text, nil, "Your turn", F.Running()
        and ("%s.\nA turn is one action, one bonus action when something gives you one, and your movement. Your reaction comes back when your turn starts and can be used on anyone's turn. Only one spell a turn can spend a spell slot."):format(
            (F.TurnText():gsub("^%l", string.upper)))
        or "Your hit points and Armor Class as the session has them.")
end
