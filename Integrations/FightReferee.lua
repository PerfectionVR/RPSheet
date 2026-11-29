-- Combat sessions, part 14: the owner's client as referee of the players. A player's
-- own game holds their turn to the rules (FightTurn.lua); here the owner's game holds
-- what it is told against the same rules, so a game that was tampered with, or one
-- that fell out of step, can't act out of turn, act twice, or make up a die:
--   * every line that costs something says what (FightGate.lua), and is counted
--     against that player's turn. One that doesn't fit is said as refused, and
--     nothing comes of it;
--   * the d20 of a line must be one the owner's game saw: a roll of the game itself
--     (its line in chat is seen by the whole group), or one this game handed out
--     (FightDice.lua). Otherwise the line says so;
--   * initiative is taken only as the total of a line that was just said;
--   * hit points that rise, or an Armor Class or hit point maximum that changes,
--     with nothing said by that player around it, is said.
-- Kept over a reload, like a creature's turn (FightCreatureTurn.lua).
local _, ns = ...
local RPSheet = ns.addon
local F = ns.Fight

local FRESH = 120 -- seconds a die that was seen stays good for
local QUIET = 6   -- seconds around a line in which a change of hit points is its doing

local dice = {}   -- [key] = { { value, at }, ... }: d20s seen or handed out, not yet used
local spoke = {}  -- [key] = when their last line came, or healing was sent to them
local totals = {} -- [key] = the total of their last initiative line

-- { id = the session's, [key] = { action, attacks, bonus, slot, reaction, surged } }
local function Tally(key)
    local char, id = RPSheet.db.char, F.session.id
    if type(char.fightReferee) ~= "table" or char.fightReferee.id ~= id then char.fightReferee = { id = id } end
    local store = char.fightReferee
    store[key] = store[key] or {}
    return store[key]
end

-- A player's turn starts (FightOwner.lua): everything is free again.
function F.RefereeTurnStarts(key)
    local member = F.session.members[key or ""]
    if not member or member.npc then return end
    local tally = Tally(key)
    for field in pairs(tally) do tally[field] = nil end
end

-- Counts a line's cost against the sender's turn. Returns why it can't be, or nil.
function F.RefereeCharge(sender, member, data)
    local cost = data.cost
    if member.npc or type(cost) ~= "string" then return nil end
    local session, tally = F.session, Tally(sender)
    if data.name == "Action Surge" then
        if tally.surged then return "a second Action Surge this turn" end
        tally.surged, tally.action, tally.attacks = true, nil, nil
    end
    if cost == "REACTION" then
        if tally.reaction then return "a second reaction before their next turn" end
        tally.reaction = true
        return nil
    end
    if cost ~= "ACTION" and cost ~= "ATTACK" and cost ~= "BONUS" then return nil end
    if session.phase ~= "RUN" then return nil end
    if session.turn ~= sender then return "not their turn" end
    if data.slot == true then
        if tally.slot then return "a second spell with a slot this turn" end
        tally.slot = true
    end
    if cost == "BONUS" then
        if tally.bonus then return "a second bonus action this turn" end
        tally.bonus = true
    elseif cost == "ATTACK" and (tally.attacks or 0) > 0 then
        tally.attacks = tally.attacks - 1
    elseif tally.action then
        return cost == "ATTACK" and "more attacks than their action has" or "a second action this turn"
    else
        tally.action = true
        tally.attacks = cost == "ATTACK" and (member.attacks or 1) - 1 or nil
    end
    return nil
end

local function Keep(key, value)
    local list = dice[key] or {}
    dice[key] = list
    list[#list + 1] = { value = value, at = GetTime() }
    while #list > 8 do table.remove(list, 1) end
end

-- A d20 this game hands to a player whose own game can't roll one (FightDice.lua).
function F.RefereeDie(key)
    local value = math.random(1, 20)
    Keep(key, value)
    return value
end

-- True when the d20 of `sender`'s line is one that was seen. What was seen is used up.
-- (A die under 10 that counts as a 10 is a feature some characters have.)
function F.RefereeSaw(sender, die)
    local list, found = dice[sender] or {}, false
    for _, entry in ipairs(list) do
        if GetTime() - entry.at <= FRESH and (entry.value == die or (die == 10 and entry.value < 10)) then found = true end
    end
    dice[sender] = nil
    return found
end

-- The game's own roll lines, of anyone in the session.
local System = RPSheet.CHAT_MSG_SYSTEM
function RPSheet:CHAT_MSG_SYSTEM(event, message)
    if F.session and F.IsOwner() then
        local ok, name, roll, low, high = pcall(ns.Game.ParseRoll, message)
        local key = ok and name and low == 1 and high == 20 and ns.Game.SenderKey(name)
        if key and key ~= F.Me() and F.session.members[key] then Keep(key, roll) end
    end
    return System(self, event, message)
end

-- A line came from `sender`, or something was sent that changes their hit points.
function F.RefereeHeard(sender, initiative)
    spoke[sender] = GetTime()
    totals[sender] = initiative
end

-- The total `sender` may report as initiative: the one of the line they just said.
function F.RefereeInitiative(sender)
    return totals[sender]
end

-- What changed in a player's numbers with nothing said, as a line for the log, or nil.
function F.RefereeChange(sender, member, ac, max, hp)
    if member.npc or F.session.phase == "LOBBY" then return nil end
    if spoke[sender] and GetTime() - spoke[sender] <= QUIET then return nil end
    local words = {}
    if hp > member.hp and member.hp > 0 then words[#words + 1] = ("hit points went from %d to %d"):format(member.hp, hp) end
    if max ~= member.max then words[#words + 1] = ("the hit point maximum went from %d to %d"):format(member.max, max) end
    if ac ~= member.ac then words[#words + 1] = ("Armor Class went from %d to %d"):format(member.ac, ac) end
    if #words == 0 then return nil end
    return ("%s, with nothing rolled or said."):format(table.concat(words, " and "))
end
