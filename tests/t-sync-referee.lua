-- The owner's game as referee, with three players: what a player's game reports is
-- held against the turn and against the dice the owner's game saw. An honest line goes
-- through untouched; a line out of turn, a second action, a second reaction and an
-- initiative nobody rolled are refused; a made-up die and hit points that rise with
-- nothing said are pointed out. A player whose game can't roll gets the die from the
-- owner's.
SYNC_SCRIPT = true
dofile(ARG3 .. "/t-sync-clients.lua")

local world = NewWorld()
local maren = world:AddClient({ name = "Maren" }):Login():OpenSheet()
local laura = world:AddClient({ name = "Laura" }):Login():OpenSheet()
local thok = world:AddClient({ name = "Thok" }):Login():OpenSheet()
world:Group({ maren, laura, thok })
world:Advance(10)
maren:Build("WARRIOR", "", 5)
laura:Build("MAGE", "", 5)
thok:Build("ROGUE", "", 3)
for _, client in ipairs({ maren, laura, thok }) do client.addon.db.profile.channel = "PARTY" end
world:Advance(5)

local function Fight(client) return client.ns.Fight end
local function SaidSince(from, needle)
    for index = from + 1, #maren.said do
        if maren.said[index].text:find(needle, 1, true) then return maren.said[index].text end
    end
end
local function Roll(client, value)
    client.rolls = { value }
    client:Do(Fight(client).RollInitiative)
    world:Advance(2)
end
-- A line as a game that was tampered with would send it.
local function Forge(client, kind, data)
    client:Do(Fight(client).Send, kind, data)
    world:Advance(2)
end

maren:Do(Fight(maren).Start)
world:Advance(2)
laura:Do(Fight(laura).Join)
thok:Do(Fight(thok).Join)
world:Advance(2)
maren:Do(Fight(maren).CallInitiative)
world:Advance(2)

Section("initiative", function()
    local said = #maren.said
    Forge(thok, "R", { init = 25, dex = 3 })
    Check(SaidSince(said, "not rolled in the session"), "an initiative with no roll behind it is pointed out")
    Eq(Fight(maren).session.members[thok.full].init, nil, "and not taken")
    said = #maren.said
    Roll(thok, 5)
    Check(Fight(maren).session.members[thok.full].init, "the one that was rolled is")
    Check(not SaidSince(said, "their own"), "and its die was seen: " .. tostring(SaidSince(said, "Thok rolls")))
    Roll(laura, 18)
    Roll(maren, 10)
    Eq(Fight(maren).session.turn, laura.full, "the turns start")
    Eq(Fight(maren).session.members[maren.full].attacks, 2, "the session knows how many attacks an Attack action is")
end)

Section("a turn is counted by the owner's game", function()
    local F = Fight(laura)
    F.target = thok.full
    local said = #maren.said
    laura.rolls = { 15, 3, 3, 3 }
    laura:Do(laura.addon.Attack, laura.addon, nil, {})
    world:Advance(3)
    local line = SaidSince(said, "Laura attacks") or ""
    Check(line:find("hits Thok", 1, true) or line:find("misses Thok", 1, true), "an honest attack is resolved: " .. line)
    Check(not line:find("their own", 1, true) and not line:find("refused", 1, true), "and nothing is pointed out")
    said = #maren.said
    Forge(laura, "A", { text = "attacks again", cost = "ATTACK", attack = true, total = 30, die = 20, target = thok.full })
    line = SaidSince(said, "attacks again") or ""
    Check(line:find("refused: more attacks than their action has", 1, true), "a second attack without Extra Attack is refused: " .. line)
    Check(not line:find("hits", 1, true), "and nothing comes of it")
    said = #maren.said
    Forge(laura, "A", { text = "casts something", cost = "BONUS", slot = true })
    Check(not (SaidSince(said, "casts something") or ""):find("refused", 1, true), "a bonus action is still free")
    said = #maren.said
    Forge(laura, "A", { text = "casts something more", cost = "BONUS" })
    Check((SaidSince(said, "casts something more") or ""):find("a second bonus action", 1, true), "a second one is refused")
end)

Section("out of turn", function()
    local said = #maren.said
    Forge(thok, "A", { text = "stabs", cost = "ATTACK", attack = true, total = 30, die = 20, target = laura.full })
    local line = SaidSince(said, "stabs") or ""
    Check(line:find("refused: not their turn", 1, true), "an attack out of turn is refused: " .. line)
    Check(not line:find("hits", 1, true), "and is not resolved")
    said = #maren.said
    Forge(thok, "A", { text = "reacts", cost = "REACTION" })
    Check(not (SaidSince(said, "reacts") or ""):find("refused", 1, true), "a reaction is taken on anyone's turn")
    said = #maren.said
    Forge(thok, "A", { text = "reacts again", cost = "REACTION" })
    Check((SaidSince(said, "reacts again") or ""):find("a second reaction", 1, true), "but only one")
end)

Section("a die nobody saw", function()
    local said = #maren.said
    Forge(thok, "A", { text = "rolls a check: 20 + 5 = 25", total = 25, die = 20 })
    Check((SaidSince(said, "rolls a check") or ""):find("the die is their own", 1, true), "a die that was not rolled is pointed out")
    -- the game's own roll, seen by the group, is not
    said = #maren.said
    thok.rolls = { 7 }
    thok:Do(thok.addon.RollCheck, thok.addon, "Stealth", 5, nil, false, {})
    world:Advance(3)
    local line = SaidSince(said, "Thok rolls") or ""
    Check(line ~= "" and not line:find("their own", 1, true), "a roll of the game is taken as it is: " .. line)
    -- a game that rolls for itself asks the owner's game for the die
    thok.addon.db.profile.channel = "SELF"
    said = #maren.said
    thok:Do(thok.addon.RollCheck, thok.addon, "Stealth", 5, nil, false, {})
    world:Advance(3)
    line = SaidSince(said, "Thok rolls") or ""
    Check(line ~= "" and not line:find("their own", 1, true), "with rolls kept to oneself the die comes from the owner's game: " .. line)
    thok.addon.db.profile.channel = "PARTY"
end)

Section("hit points that rise by themselves", function()
    local state = thok.addon:State()
    world:Advance(20)
    local said = #maren.said
    state.hp = thok.addon:MaxHP() - 5
    thok:Do(Fight(thok).StatusChanged)
    world:Advance(2)
    Check(not SaidSince(said, "went from"), "losing hit points is nobody's business")
    world:Advance(20)
    state.hp = thok.addon:MaxHP()
    thok:Do(Fight(thok).StatusChanged)
    world:Advance(2)
    Check(SaidSince(said, "hit points went from"), "gaining them with nothing said is pointed out: " .. tostring(SaidSince(said, "went from")))
end)

Section("the next turn", function()
    laura:Do(Fight(laura).EndTurn)
    world:Advance(2)
    Eq(Fight(maren).session.turn, maren.full, "the turn moves on")
    maren:Do(Fight(maren).NextTurn)
    world:Advance(2)
    Eq(Fight(maren).session.turn, thok.full, "to the third")
    local said = #maren.said
    Forge(thok, "A", { text = "reacts once more", cost = "REACTION" })
    Check(not (SaidSince(said, "reacts once more") or ""):find("refused", 1, true), "their own turn gives the reaction back")
end)

Section("an attack that hits deals its damage", function()
    local F = Fight(maren)
    maren:Do(F.NextTurn) -- past Thok: Laura's turn
    world:Advance(2)
    Eq(F.session.turn, laura.full, "the round goes round")
    Fight(laura).target = thok.full
    local hp, said = thok.addon:State().hp, #maren.said
    laura.rolls = { 20, 3, 3, 3, 3 }
    laura:Do(laura.addon.Attack, laura.addon, nil, {})
    world:Advance(6)
    Check(SaidSince(said, "critical hit on Thok"), "a player's attack hits another: " .. tostring(SaidSince(said, "Laura attacks")))
    Check(thok.addon:State().hp < hp, "and their sheet takes the damage that was rolled with it")
    -- a creature of the owner's takes it in the owner's game
    maren:Do(F.AddCreature, "Felguard")
    world:Advance(3)
    local felguard
    for key, member in pairs(F.session.members) do
        if member.name == "Felguard" then felguard = key end
    end
    laura:Do(Fight(laura).EndTurn)
    world:Advance(2)
    for _ = 1, 6 do
        if F.session.turn ~= maren.full then
            maren:Do(F.NextTurn)
            world:Advance(2)
        end
    end
    Eq(F.session.turn, maren.full, "the owner's turn comes")
    F.target = felguard
    said = #maren.said
    maren.rolls = { 19, 4, 4 }
    maren:Do(maren.addon.Attack, maren.addon, nil, {})
    world:Advance(4)
    Check(SaidSince(said, "hits Felguard"), "the owner's own attack hits the creature: " .. tostring(SaidSince(said, "Maren attacks")))
    local member = F.session.members[felguard]
    Check(member.hp < member.max, "which loses the hit points")
    Check(SaidSince(said, "Felguard takes"), "and the log says so")
    -- a miss deals nothing
    hp = member.hp
    maren.rolls = { 1, 4, 4 }
    maren:Do(maren.addon.Attack, maren.addon, nil, {})
    world:Advance(4)
    Eq(member.hp, hp, "a miss deals nothing")
end)

Section("a character in a fight is not changed", function()
    local F = Fight(maren)
    Check(Fight(laura).Locked(), "a fight locks the character")
    local printed = #laura.printed
    laura:Do(laura.addon.LongRest, laura.addon)
    local told = false
    for index = printed + 1, #laura.printed do
        if tostring(laura.printed[index]):find("a long rest waits", 1, true) then told = true end
    end
    Check(told, "a long rest is held back, with the reason")
    Check(laura.ns.options.args.customize.disabled() and laura.ns.options.args.character.disabled(), "the pages that edit the character are greyed")
    Check(not laura.ns.options.args.locked.hidden(), "and a line says why")
    Check(not laura.ns.options.args.general.disabled, "the settings stay open")
    maren:Do(F.End)
    world:Advance(2)
    Check(not Fight(laura).Locked() and not laura.ns.options.args.customize.disabled(), "after the fight everything is open again")
end)

world:CheckClean("referee")
Summary("t-sync-referee")
