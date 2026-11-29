-- Combat sessions, part 13: what a combatant from the creature list can do on its
-- turn (Data/Creatures.lua has what each of them may). It has one action: its attacks,
-- in one of the ways its list entry gives (so many of each, or so many of any), or one
-- of the saves it forces, which may catch several combatants but each of them once.
-- Some of those saves go along with the attacks or take the place of some; some are a
-- bonus action, one a turn; some come back on a roll at the start of its turn once
-- used, or have a number of uses a day. Reactions, legendary actions, traits and what
-- comes with a hit are not held against the turn. The owner can give the combatant
-- another action. Kept by the owner's client, over a reload too: the turn that runs,
-- and for the session what is used up.
local _, ns = ...
local RPSheet = ns.addon
local F = ns.Fight

-- { id = the session's, turn = { mark, attacks, made, wild, action, multi, bonus, used, caught },
--   kept = { [key] = { spent = { [index] = true }, day = { [index] = uses } } } }
local function Store()
    local char, id = RPSheet.db.char, F.session.id
    if type(char.fightCreatures) ~= "table" or char.fightCreatures.id ~= id then
        char.fightCreatures = { id = id, turn = {}, kept = {} }
    end
    return char.fightCreatures
end

local function Kept(key)
    local kept = Store().kept
    kept[key] = kept[key] or { spent = {}, day = {} }
    return kept[key]
end

-- The turn's count for the combatant whose turn it is, or nil for anyone else.
local function Turn(key)
    local session = F.session
    if not session or session.phase ~= "RUN" or not key or key ~= session.turn then return nil end
    local store = Store()
    local mark = ("%s:%s:%d"):format(session.id, key, session.round)
    if store.turn.mark ~= mark then store.turn = { mark = mark, attacks = 0, made = {}, wild = {}, used = {}, caught = {} } end
    return store.turn
end

-- The attacks still open when `made` ({ [attack's name] = times }) and `wild` (what
-- took an attack's place: the attack's name, or false for any) are fitted into one of
-- the creature's ways to attack, or nil when they fit none.
local function Fits(template, made, wild)
    local best
    for _, option in ipairs(template.options) do
        local room, free, fits = {}, 0, true
        for index, slot in ipairs(option) do room[index] = slot.count end
        local function Take(name)
            for index, slot in ipairs(option) do
                if (slot.name == name or not slot.name) and room[index] > 0 then
                    room[index] = room[index] - 1
                    return true
                end
            end
            return false
        end
        for name, times in pairs(made) do
            local standIn = template.standIns[name]
            if standIn and standIn.most and times > standIn.most then fits = false end
            for _ = 1, times do
                if not standIn then
                    fits = fits and Take(name)
                elseif standIn.slot then
                    fits = fits and Take(standIn.slot)
                else
                    free = free + 1
                end
            end
        end
        for _, slot in ipairs(wild) do
            if slot then fits = fits and Take(slot) else free = free + 1 end
        end
        local left = -free
        for _, count in ipairs(room) do left = left + count end
        if fits and left >= 0 and (not best or left > best) then best = left end
    end
    return best
end

local function Plus(made, name)
    local more = {}
    for key, times in pairs(made) do more[key] = times end
    more[name] = (more[name] or 0) + 1
    return more
end

-- The most attacks its action is.
function F.CreatureAttacks(key)
    local template = F.Template(F.session.members[key or ""])
    return template and template.attacksPerAction or 1
end

-- The attacks it has left this turn, or nil when it isn't its turn.
function F.CreatureAttacksLeft(key)
    local now = Turn(key)
    if not now then return nil end
    local template = F.Template(F.session.members[key])
    return now.action and 0 or (template and Fits(template, now.made, now.wild)) or 0
end

-- The attacks that can take another's place, as a sentence after the action's, or "".
function F.StandInText(template)
    local text = ""
    for _, attack in ipairs(template.attacks) do
        local standIn = template.standIns[attack.name]
        if standIn then
            text = text .. (" %s can take the place of %s."):format(attack.name,
                standIn.most == 1 and "one of them" or standIn.most and (standIn.most .. " of them") or "any of them")
        end
    end
    return text
end

-- What sets a forced save apart from a plain action, in a few words, or "".
function F.ForceNote(force)
    local words = {}
    if force.kind == "bonus" then words[#words + 1] = "bonus action" end
    if force.kind == "reaction" then words[#words + 1] = "reaction" end
    if force.kind == "legendary" then words[#words + 1] = "legendary action" end
    if force.kind == "trait" then words[#words + 1] = "no action" end
    if force.kind == "rider" then words[#words + 1] = "on a hit with it" end
    if force.with then words[#words + 1] = "with its attacks" end
    if force.swap then
        words[#words + 1] = force.swapFor and ("instead of %d %s"):format(force.swap, force.swapFor)
            or force.swap == 1 and "instead of 1 attack" or ("instead of %d attacks"):format(force.swap)
    end
    if force.recharge then words[#words + 1] = force.recharge >= 6 and "recharge 6" or ("recharge %d-6"):format(force.recharge) end
    if force.perDay then words[#words + 1] = ("%d a day"):format(force.perDay) end
    return table.concat(words, ", ")
end

local function Wild(now, force)
    local wild = {}
    for index, slot in ipairs(now.wild) do wild[index] = slot end
    for _ = 1, force.swap do wild[#wild + 1] = force.swapFor or false end
    return wild
end

-- Why the combatant can't do this now, or nil. `kind` is "attack" or "force", `index`
-- its place in the template's list, `target` who a forced save would catch.
function F.CreatureWhy(kind, index, key, target)
    local now = Turn(key)
    if not now then return nil end
    local member = F.session.members[key]
    local template, name = F.Template(member), member.name
    if kind == "attack" then
        local attack = template.attacks[index]
        if not attack or attack.legendary then return nil end
        if now.action then return ("%s used its action for %s this turn."):format(name, template.forces[now.action].name) end
        if Fits(template, now.made, now.wild) == 0 then
            local most = template.attacksPerAction
            return most == 1 and ("%s has attacked this turn."):format(name)
                or now.attacks == most and ("%s has made its %d attacks this turn."):format(name, most)
                or ("%s has made its attacks this turn."):format(name)
        end
        if not Fits(template, Plus(now.made, attack.name), now.wild) then
            return ((now.made[attack.name] or 0) > 0 and "%s can't make another %s attack this turn: its action is %s."
                or "%s can't make a %s attack along with the others this turn: its action is %s."):format(name, attack.name, template.actionText or "one attack")
        end
        return nil
    end
    local force = template.forces[index]
    if not force then return nil end
    if target and now.caught[index] and now.caught[index][target] then
        return ("%s is already caught in %s this turn."):format(F.session.members[target].name, force.name)
    end
    if now.used[index] then return nil end -- paid for this turn: it catches one more
    local mine = Kept(key)
    if force.recharge and mine.spent[index] then
        return ("%s is used up. It comes back on a %s on a d6, rolled when %s's turn starts."):format(force.name,
            force.recharge >= 6 and "6" or (force.recharge .. " or higher"), name)
    end
    if force.perDay and (mine.day[index] or 0) >= force.perDay then
        return ("%s has used %s as often as it can today."):format(name, force.name)
    end
    if force.kind == "bonus" then
        return now.bonus and ("%s has used its bonus action this turn."):format(name) or nil
    elseif force.kind ~= "action" then
        return nil
    end
    if now.action then return ("%s used its action for %s this turn."):format(name, template.forces[now.action].name) end
    if force.with then return nil end
    if force.swap then
        if not Fits(template, now.made, Wild(now, force)) then
            return ("%s has no %s left to give up for %s."):format(name, force.swapFor and (force.swapFor .. " attack") or "attack", force.name)
        end
        return nil
    end
    if now.attacks > 0 or now.multi then return ("%s used its action to attack this turn."):format(name) end
    return nil
end

function F.CreatureSpent(kind, index, key, target)
    local now = Turn(key)
    if not now then return end
    local template = F.Template(F.session.members[key])
    if kind == "attack" then
        local attack = template.attacks[index]
        if attack and not attack.legendary then
            now.attacks = now.attacks + 1
            now.made[attack.name] = (now.made[attack.name] or 0) + 1
        end
        return
    end
    local force = template.forces[index]
    if target then
        now.caught[index] = now.caught[index] or {}
        now.caught[index][target] = true
    end
    if now.used[index] then return end
    now.used[index] = true
    local mine = Kept(key)
    if force.recharge then mine.spent[index] = true end
    if force.perDay then mine.day[index] = (mine.day[index] or 0) + 1 end
    if force.kind == "bonus" then
        now.bonus = index
    elseif force.kind == "action" then
        if force.with then
            now.multi = true
        elseif force.swap then
            now.multi, now.attacks, now.wild = true, now.attacks + force.swap, Wild(now, force)
        else
            now.action = index
        end
    end
end

-- The names of what the combatant has used up until a roll or a day brings it back.
function F.CreatureUsedUp(key)
    local names = {}
    local session = F.session
    local template = session and F.Template(session.members[key or ""])
    local store = RPSheet.db.char.fightCreatures
    local mine = template and type(store) == "table" and store.id == session.id and store.kept[key]
    if not mine then return names end
    for index, force in ipairs(template.forces) do
        if (force.recharge and mine.spent[index]) or (force.perDay and (mine.day[index] or 0) >= force.perDay) then
            names[#names + 1] = force.name
        end
    end
    return names
end

-- The owner gives the combatant whose turn it is another action.
function F.CreatureAnotherAction()
    local now = F.IsOwner() and Turn(F.session.turn)
    if not now then return end
    now.attacks, now.made, now.wild, now.action, now.multi = 0, {}, {}, nil, nil
    F.Changed()
end

-- A combatant's turn starts (FightOwner.lua): what it used up may come back.
function F.CreatureTurnStarts(key)
    local session = F.session
    local member = session and session.members[key or ""]
    local template = F.Template(member)
    if not template or not F.IsOwner() then return end
    local mine = Store().kept[key]
    if not mine then return end
    for index, force in ipairs(template.forces) do
        if mine.spent[index] and force.recharge then
            local die = math.random(1, 6)
            if die >= force.recharge then
                mine.spent[index] = nil
                F.Say(("rolls a %d: %s is back."):format(die, force.name), member)
            else
                F.Say(("rolls a %d: %s is not back yet."):format(die, force.name), member)
            end
        end
    end
end
