-- Combat sessions, part 16: the damage of a player's attack. A sheet rolls an attack's
-- damage along with the attack and writes both into one line. Here the damage is also
-- kept as numbers, and goes to the session's owner with the line (FightGate.lua): when
-- the owner's game finds that the attack hits, the target takes it (F.Hurt,
-- FightStatBlocks.lua): a creature with its resistances, a player on their own sheet.
local _, ns = ...
local F = ns.Fight
local R = ns.Rules

local MOST = 8
local rolled = {} -- since the last line: { { amount, type }, ... }

local Dice = ns.RollText.Dice
function ns.RollText.Dice(label, rolls, sides, mod)
    local plain = tostring(label):lower()
    -- (damage a spell does to its own caster is not the target's)
    if plain:find("damage", 1, true) and not plain:find("to you", 1, true) and #rolled < MOST then
        local amount, kind = mod, nil
        for _, roll in ipairs(rolls) do amount = amount + roll end
        for word in plain:gmatch("%a+") do
            if R.DAMAGE_TYPE[word] then kind = word end
        end
        rolled[#rolled + 1] = { amount = math.max(0, amount), type = kind }
    end
    return Dice(label, rolls, sides, mod)
end

-- Damage with no dice, of the line that is about to be said (an Unarmed Strike).
function F.NoteDamage(amount, kind)
    if #rolled < MOST then rolled[#rolled + 1] = { amount = math.max(0, amount), type = kind } end
end

-- The damage rolled for the line that is being said now. It is forgotten with it.
function F.TakeRolledDamage()
    local list = rolled
    rolled = {}
    return list
end

-- Damage as another client reported it, made safe.
function F.CleanDamage(data)
    local list = {}
    if type(data) ~= "table" then return list end
    for index = 1, math.min(#data, MOST) do
        local part = data[index]
        local amount = type(part) == "table" and F.Num(part.amount, 1, 9999, nil)
        if amount then
            list[#list + 1] = { amount = amount, type = type(part.type) == "string" and R.DAMAGE_TYPE[part.type] and part.type or nil }
        end
    end
    return list
end
