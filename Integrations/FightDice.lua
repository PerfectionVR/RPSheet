-- Combat sessions, part 15: a player's d20 where the game itself can't roll it. A
-- /roll is made by the game and seen by the whole group, so the session's owner can
-- hold a line against it (FightReferee.lua). With rolls set to "Self only", or in a
-- game that lets nothing into chat outside a click, the addon would roll for itself
-- and nobody could tell. In a session the die is then asked of the owner's game: it
-- rolls, remembers what it gave, and sends it. With no answer in a few seconds the
-- roll is made the usual way, and the owner's game says the die is the player's own.
local _, ns = ...
local RPSheet = ns.addon
local F = ns.Fight

local WAIT = 3
local asked, serial = {}, 0 -- [number] = callback

local function OwnDice(self)
    return self.db.profile.channel == "SELF" or ns.Game.ChatNeedsClick()
end

local Roll, IsRolling = RPSheet.Roll, RPSheet.IsRolling

function RPSheet:Roll(sides, callback)
    if tonumber(sides) ~= 20 or not F.Mine() or F.IsOwner() or not OwnDice(self) then return Roll(self, sides, callback) end
    if next(asked) then return end -- one roll at a time, as with the game's own
    serial = serial + 1
    local number = serial
    if not F.Send("X", { n = number }) then return Roll(self, sides, callback) end
    asked[number] = callback
    C_Timer.After(WAIT, function()
        if not asked[number] then return end
        asked[number] = nil
        Roll(self, sides, callback)
    end)
end

function RPSheet:IsRolling()
    return next(asked) ~= nil or IsRolling(self)
end

function F.owner.X(sender, data)
    local member = F.session.members[sender]
    local number = F.Num(data.n, 1, 999999, nil)
    if not member or member.npc or not number then return end
    F.Send("Y", { to = sender, n = number, v = F.RefereeDie(sender) })
end

function F.player.Y(sender, data)
    if not F.Mine() or F.session.owner ~= sender or data.to ~= F.Me() then return end
    local number, value = F.Num(data.n, 1, 999999, nil), F.Num(data.v, 1, 20, nil)
    local callback = number and value and asked[number]
    if not callback then return end
    asked[number] = nil
    callback(value)
end
