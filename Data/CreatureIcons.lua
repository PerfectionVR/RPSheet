-- The picture a combatant of a fight gets when the game has no portrait for it: an
-- icon of the game by the creature's type, one for a player who is out of sight, and
-- one for a combatant the session's owner typed in.
--   R.CreatureIcon(template or nil, isPlayer) = the icon's path
local _, ns = ...
local R = ns.Rules

local ICONS = "Interface\\Icons\\"
local BY_KIND = {
    aberration = "INV_Misc_Eye_01",
    beast = "Ability_Hunter_BeastCall",
    construct = "Trade_Engineering",
    dragon = "INV_Misc_Head_Dragon_01",
    elemental = "Spell_Fire_Elemental_Totem",
    fey = "Spell_Nature_FaerieFire",
    fiend = "Spell_Shadow_SummonFelGuard",
    giant = "Ability_WarStomp",
    humanoid = "Achievement_Character_Human_Male",
    monstrosity = "Ability_Hunter_Pet_Spider",
    plant = "Ability_Druid_TreeofLife",
    undead = "Spell_Shadow_RaiseDead",
}

function R.CreatureIcon(template, isPlayer)
    if isPlayer then return ICONS .. "Achievement_Character_Human_Male" end
    return ICONS .. (template and BY_KIND[template.kind] or "INV_Misc_QuestionMark")
end
