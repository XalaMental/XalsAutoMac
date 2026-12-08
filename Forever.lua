-- Forever.lua
-- Xal's AutoMac - WoW Forever.
--
-- Loaded only by XalsAutoMac_Camelot.toc, ahead of Core.lua. Holds Forever's
-- class spells, consumables and suggested macros, builds the Generate buttons
-- for them, and keeps the healing / mana / bandage macros matched to what's in
-- your bags. Core.lua uses addonTable.Forever when it exists.

local ADDON_NAME, addonTable = ...
addonTable.Forever = {}
local Forever = addonTable.Forever

--------------------------------------------------------------------------
-- Spells. IDs are rank 1 -- /cast by name always uses the highest rank
-- you know. Hunters have no interrupt in Forever; Paladins get their stun.
--------------------------------------------------------------------------
local INTERRUPTS = {
    WARRIOR = { id = 72,    learned = "level 12", note = "Shield Bash needs a shield. Pummel is used in Berserker Stance" },
    ROGUE   = { id = 1766,  learned = "level 12" },
    MAGE    = { id = 2139,  learned = "level 24" },
    SHAMAN  = { id = 8042,  learned = "level 4" },
    PALADIN = { id = 853,   learned = "level 8", note = "Hammer of Justice is a stun - it only stops casts from enemies that can be stunned" },
    PRIEST  = { id = 15487, learned = "a Shadow talent", note = "Shadow talent" },
    DRUID   = { id = 16979, learned = "a Feral talent", note = "Feral talent, Bear Form only" },
    WARLOCK = { id = 19244, pet = true, note = "Requires your Felhunter out" },
}
local PUMMEL_ID = 6552

-- Each class's dispels: one group per button press (plain, then Shift), each
-- group listed best first.
local DISPELS = {
    PRIEST  = { { 527 }, { 552, 528 } },   -- Dispel Magic / Abolish, Cure Disease
    PALADIN = { { 4987, 1152 } },          -- Cleanse, Purify
    DRUID   = { { 2782 }, { 2893, 8946 } }, -- Remove Curse / Abolish, Cure Poison
    SHAMAN  = { { 526 }, { 2870 } },       -- Cure Poison / Cure Disease
    MAGE    = { { 475 } },                 -- Remove Lesser Curse
    WARLOCK = { { 19505 } },               -- Devour Magic (Felhunter)
}
local PET_DISPEL = { WARLOCK = true }

local NO_MANA = { WARRIOR = true, ROGUE = true }

local RECUPERATE_IDS = { [1231411] = true, [1231418] = true }

--------------------------------------------------------------------------
-- Consumables, best first. Only what's actually in your bags and usable at
-- your level goes into a macro.
--------------------------------------------------------------------------
local HEALTHSTONES = {
    19013, 19012, 9421,  -- Major
    19011, 19010, 5510,  -- Greater
    19009, 19008, 5509,  -- Healthstone
    19007, 19006, 5511,  -- Lesser
    19005, 19004, 5512,  -- Minor
}

local HEALING_POTIONS = {
    13446, 23579, 17348, 3928, 17349, 1710, 287977,
    268883, 929, 268882, 858, 287967, 268881, 118, 287966, 282011,
    -- Discolored potions hurt you back, so they're only used when you have
    -- nothing else.
    241650, 247242, 247241, 247240, 247239, 4596,
}

local MANA_POTIONS = {
    13444, 23578, 18253, 13443, 17351, 6149, 274935, 17352, 3827,
    3385, 287969, 2455, 287968, 2456, 282013,
}

local BANDAGES = {
    23684, 14530, 19307, 20066, 272058, 20234, 20243, 19066, 14529,
    8545, 8544, 20065, 272057, 20232, 20237, 19067,
    6451, 6450, 20067, 272056, 20235, 20244, 19068,
    3531, 3530, 2581, 1251,
}

local MAX_LINES = 3

--------------------------------------------------------------------------
-- Suggested macros, per class.
--------------------------------------------------------------------------
local Q = "INV_Misc_QuestionMark"
local function M(name, macroName, body)
    return { name = name, macroName = macroName, icon = Q, body = body }
end

local FRIEND = "[@mouseover,help,nodead][help,nodead][@player] "
local ENEMY = "[@focus,harm,nodead][@mouseover,harm,nodead][] "

Forever.SUGGESTED_MACROS = {
    WARRIOR = {
        M("Charge / Intercept", "Charge/Intrcpt",
            "#showtooltip\n/cast [nocombat,stance:1] Charge; [combat,stance:3] Intercept; [nocombat] Battle Stance; Berserker Stance"),
        M("Overpower (stance swap)", "Overpower",
            "#showtooltip Overpower\n/startattack\n/cast [stance:1] Overpower; Battle Stance"),
        M("Taunt (stance swap)", "Taunt",
            "#showtooltip Taunt\n/cast [stance:2,@mouseover,harm,nodead][stance:2] Taunt; Defensive Stance"),
        M("Sunder Armor (auto target)", "Sunder",
            "#showtooltip Sunder Armor\n/targetenemy [noharm][dead]\n/startattack\n/cast Sunder Armor"),
        M("Shield Wall / Shift: Last Stand", "Wall/LastStand",
            "#showtooltip\n/cast [mod:shift] Last Stand; [stance:2] Shield Wall; Defensive Stance"),
    },
    PALADIN = {
        M("Holy Light / Shift: Flash of Light", "Holy Heals",
            "#showtooltip\n/cast [mod:shift,@mouseover,help,nodead][mod:shift,help,nodead][mod:shift,@player] Flash of Light; " .. FRIEND .. "Holy Light"),
        M("Lay on Hands (Alt: yourself)", "Lay on Hands",
            "#showtooltip Lay on Hands\n/cast [mod:alt,@player]" .. FRIEND .. "Lay on Hands"),
        M("Might / Shift: Wisdom", "Might/Wisdom",
            "#showtooltip\n/cast [mod:shift,@mouseover,help,nodead][mod:shift,@player] Blessing of Wisdom; [@mouseover,help,nodead][@player] Blessing of Might"),
        M("Blessing of Protection (mouseover)", "BoP Mouseover",
            "#showtooltip Blessing of Protection\n/cast " .. FRIEND .. "Blessing of Protection"),
        M("Redemption (mouseover)", "Redemption MO",
            "#showtooltip Redemption\n/cast [@mouseover,help,dead][help,dead] Redemption"),
    },
    HUNTER = {
        M("Hunter's Mark + pet attack", "Mark + Pet",
            "#showtooltip Hunter's Mark\n/petattack\n/cast Hunter's Mark"),
        M("Pet attack / follow / stay", "Pet Control",
            "/petfollow [mod:shift]\n/petstay [mod:ctrl]\n/petattack [nomod,@mouseover,harm,nodead][nomod]"),
        M("Call / Mend / Shift: Revive Pet", "Pet Care",
            "#showtooltip\n/cast [mod:shift] Revive Pet; [nopet] Call Pet; Mend Pet"),
        M("Aspects on one button", "Aspects",
            "#showtooltip\n/cast [mod:shift] !Aspect of the Cheetah; [mod:ctrl] !Aspect of the Monkey; !Aspect of the Hawk"),
        M("Raptor Strike + Mongoose Bite", "Melee",
            "#showtooltip Raptor Strike\n/startattack\n/cast Mongoose Bite\n/cast Raptor Strike"),
    },
    ROGUE = {
        M("Opener / Sinister Strike", "Opener",
            "#showtooltip\n/cast [stealth,mod:shift] Cheap Shot; [stealth] Ambush; Sinister Strike\n/startattack [nostealth]"),
        M("Stealth (never toggles off)", "Stealth",
            "#showtooltip Stealth\n/cast !Stealth"),
        M("Sap (stealths first)", "Sap",
            "#showtooltip Sap\n/cast [nostealth] !Stealth; [@mouseover,harm,nodead][] Sap"),
        M("Kick (focus/mouseover)", "Kick MO",
            "#showtooltip Kick\n/cast " .. ENEMY .. "Kick"),
        M("Blind (focus/mouseover)", "Blind MO",
            "#showtooltip Blind\n/cast " .. ENEMY .. "Blind"),
    },
    PRIEST = {
        M("Heal / Shift: Flash Heal", "Heals",
            "#showtooltip\n/cast [mod:shift,@mouseover,help,nodead][mod:shift,help,nodead][mod:shift,@player] Flash Heal; " .. FRIEND .. "Heal"),
        M("Power Word: Shield (mouseover)", "Shield MO",
            "#showtooltip Power Word: Shield\n/cast " .. FRIEND .. "Power Word: Shield"),
        M("Renew (mouseover)", "Renew MO",
            "#showtooltip Renew\n/cast " .. FRIEND .. "Renew"),
        M("Dispel Magic (friend or foe)", "Dispel MO",
            "#showtooltip Dispel Magic\n/cast [@mouseover,help,nodead][@mouseover,harm,nodead][help,nodead][harm,nodead][@player] Dispel Magic"),
        M("Resurrection (mouseover)", "Rez MO",
            "#showtooltip Resurrection\n/cast [@mouseover,help,dead][help,dead] Resurrection"),
    },
    SHAMAN = {
        M("Earth Shock (stops your cast)", "Kick Shock",
            "#showtooltip Earth Shock\n/stopcasting\n/cast " .. ENEMY .. "Earth Shock"),
        M("Shocks on one button", "Shocks",
            "#showtooltip\n/cast [mod:shift] Frost Shock; [mod:ctrl] Flame Shock; Earth Shock"),
        M("Healing Wave (Alt: yourself)", "Heal Wave MO",
            "#showtooltip Healing Wave\n/cast [mod:alt,@player]" .. FRIEND .. "Healing Wave"),
        M("Earth totems on one button", "Earth Totems",
            "#showtooltip\n/cast [mod:shift] Stoneskin Totem; [mod:ctrl] Earthbind Totem; [mod:alt] Tremor Totem; Strength of Earth Totem"),
        M("Purge (mouseover)", "Purge MO",
            "#showtooltip Purge\n/cast [@mouseover,harm,nodead][@focus,harm,nodead][] Purge"),
    },
    MAGE = {
        M("Polymorph (focus/mouseover)", "Sheep",
            "#showtooltip Polymorph\n/cast " .. ENEMY .. "Polymorph"),
        M("Counterspell (stops your cast)", "CS Stopcast",
            "#showtooltip Counterspell\n/stopcasting\n/cast " .. ENEMY .. "Counterspell"),
        M("Ice Block (press again to cancel)", "Ice Block",
            "#showtooltip Ice Block\n/stopcasting\n/cancelaura Ice Block\n/cast Ice Block"),
        M("Stopcast Blink", "Stopcast Blink",
            "#showtooltip Blink\n/stopcasting\n/cast Blink"),
        M("Arcane Intellect (mouseover)", "Intellect MO",
            "#showtooltip Arcane Intellect\n/cast " .. FRIEND .. "Arcane Intellect"),
    },
    WARLOCK = {
        M("Summon demons on one button", "Demons",
            "#showtooltip\n/cast [mod:shift] Summon Voidwalker; [mod:ctrl] Summon Succubus; [mod:alt] Summon Felhunter; Summon Imp"),
        M("Pet attack / follow", "Pet Control",
            "/petfollow [mod:shift]\n/petattack [nomod,@mouseover,harm,nodead][nomod]"),
        M("Pet's main ability", "Pet Ability",
            "#showtooltip\n/petattack\n/cast [pet:Voidwalker] Torment; [pet:Succubus] Lash of Pain; [pet:Imp] Firebolt"),
        M("Fear (focus/mouseover)", "Fear MO",
            "#showtooltip Fear\n/cast " .. ENEMY .. "Fear"),
        M("Health Funnel / Consume Shadows", "Pet Heal",
            "#showtooltip\n/cast [nocombat,pet:Voidwalker] Consume Shadows; Health Funnel"),
    },
    DRUID = {
        M("Cat Form + Prowl", "Cat Prowl",
            "#showtooltip Prowl\n/cast [noform][form:1] Cat Form; !Prowl"),
        M("Travel forms on one button", "Travel",
            "#showtooltip\n/cast [swimming] Aquatic Form; [mod:shift,outdoors] Travel Form; Cat Form"),
        M("Bear: Maul / Shift: Swipe", "Bear",
            "#showtooltip\n/startattack [form:1,harm,nodead]\n/cast [form:1,mod:shift] Swipe; [form:1] Maul; Bear Form"),
        M("Rejuvenation / Shift: Regrowth", "HoTs MO",
            "#showtooltip\n/cast [mod:shift,@mouseover,help,nodead][mod:shift,help,nodead][mod:shift,@player] Regrowth; " .. FRIEND .. "Rejuvenation"),
        M("Rebirth (mouseover)", "Rebirth MO",
            "#showtooltip Rebirth\n/cast [@mouseover,help,dead][help,dead] Rebirth"),
    },
}

--------------------------------------------------------------------------
-- Macro bodies
--------------------------------------------------------------------------
local api -- helpers handed over by Core.lua in BuildSlots

local function KnownByName()
    local known = {}
    for _, spell in ipairs(api.GetKnownSpells()) do
        known[spell.name] = true
    end
    return known
end

-- Same pattern as Retail: interrupt your focus if you have one, otherwise the
-- nearest enemy, then give you your target back.
local function InterruptBody(focusCast, cast)
    local lines = {
        "#showtooltip",
        "/cast " .. focusCast,
        "/stopmacro [@focus,exists,nodead,harm]",
        "/focus target",
        "/cleartarget",
        "/targetenemy",
        "/cast " .. cast,
        "/target focus",
        "/clearfocus",
        "/startattack",
    }
    -- Longer spell names in other languages can push past the 255 limit.
    if #table.concat(lines, "\n") > 255 then table.remove(lines) end
    return table.concat(lines, "\n")
end

local function BuildInterrupt(classToken)
    local data = INTERRUPTS[classToken]
    local name = api.SpellName(data.id)
    local known = KnownByName()
    local pummel = classToken == "WARRIOR" and api.SpellName(PUMMEL_ID)

    if pummel and known[pummel] then
        return InterruptBody(
            "[@focus,harm,nodead,stance:3] " .. pummel .. "; [@focus,harm,nodead] " .. name,
            "[stance:3] " .. pummel .. "; " .. name)
    end
    if not data.pet and not known[name] then
        return nil, "You haven't learned " .. name .. " yet (" .. data.learned .. ")."
    end
    return InterruptBody("[@focus,exists,nodead,harm] " .. name, name)
end

local function BuildDispel(classToken)
    local known = KnownByName()
    local picks = {}
    for _, group in ipairs(DISPELS[classToken]) do
        for _, id in ipairs(group) do
            local name = api.SpellName(id)
            if PET_DISPEL[classToken] or known[name] then
                picks[#picks + 1] = name
                break
            end
        end
    end

    if #picks == 0 then
        return nil, "You haven't learned a cleanse yet."
    end
    if #picks == 1 then
        return "#showtooltip\n/cast [@mouseover,help,nodead][@target,nodead] " .. picks[1]
    end
    return table.concat({
        "#showtooltip",
        "/cast [nomod:shift,@mouseover,help,nodead][nomod:shift,@target,nodead] " .. picks[1],
        "/cast [mod:shift,@mouseover,help,nodead][mod:shift,@target,nodead] " .. picks[2],
    }, "\n"), nil, picks[1] .. " (Shift: " .. picks[2] .. ") ready -- review it in the window on the left."
end

-- The items from a best-first list that are in your bags and usable now.
local function Owned(list, limit)
    local out = {}
    local level = UnitLevel("player")
    for _, id in ipairs(list) do
        if (C_Item.GetItemCount(id) or 0) > 0 then
            local minLevel = select(5, C_Item.GetItemInfo(id))
            if not minLevel or minLevel <= level then
                out[#out + 1] = id
                if #out >= limit then break end
            end
        end
    end
    return out
end

-- Each returns the macro body and whether anything from your bags is in it.
local CONSUMABLES = {}

function CONSUMABLES.XAMPotion()
    local lines = { "#showtooltip" }
    local stone = Owned(HEALTHSTONES, 1)[1]
    if stone then lines[#lines + 1] = "/use item:" .. stone end
    local potions = Owned(HEALING_POTIONS, MAX_LINES)
    for _, id in ipairs(potions) do
        lines[#lines + 1] = "/use [combat] item:" .. id
    end
    for _, spell in ipairs(api.GetKnownSpells()) do
        if RECUPERATE_IDS[spell.id] then
            lines[#lines + 1] = "/cast [nocombat] " .. spell.name
            break
        end
    end
    return table.concat(lines, "\n"), (stone or potions[1]) ~= nil
end

function CONSUMABLES.XAMMana()
    local lines = { "#showtooltip" }
    local potions = Owned(MANA_POTIONS, MAX_LINES)
    for _, id in ipairs(potions) do
        lines[#lines + 1] = "/use item:" .. id
    end
    return table.concat(lines, "\n"), potions[1] ~= nil
end

function CONSUMABLES.XAMBandage()
    local lines = { "#showtooltip" }
    local bandages = Owned(BANDAGES, MAX_LINES)
    for _, id in ipairs(bandages) do
        lines[#lines + 1] = "/use [@mouseover,help,nodead][@player] item:" .. id
    end
    return table.concat(lines, "\n"), bandages[1] ~= nil
end

--------------------------------------------------------------------------
-- Auto update. A macro is only rewritten while it's still exactly what
-- AutoMac last wrote, so one you've edited yourself is left alone.
--------------------------------------------------------------------------
local function ReadMacro(name)
    local index = GetMacroIndexByName(name)
    if not index or index == 0 then return nil end
    local _, _, body = GetMacroInfo(index)
    return index, body
end

local function Remember(name)
    local db = api.GetCharDB()
    db.managed = db.managed or {}
    local _, body = ReadMacro(name)
    db.managed[name] = body
end

function Forever.UpdateMacros()
    if not api or InCombatLockdown() then return end
    if addonTable.Options and not addonTable.Options:Get("autoUpdateMacros", true) then return end
    -- Leave things alone while Blizzard's macro window is open, so nothing
    -- changes underneath what you're typing.
    if MacroFrame and MacroFrame:IsShown() then return end

    local managed = api.GetCharDB().managed
    if not managed then return end

    for name, build in pairs(CONSUMABLES) do
        local index, current = ReadMacro(name)
        if index and current == managed[name] then
            local body, hasItems = build()
            -- Ran out of everything: keep the old lines for when you restock.
            if hasItems and body ~= current then
                EditMacro(index, nil, nil, body)
                Remember(name)
            end
        end
    end
end

local pending = false
local function QueueUpdate()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        Forever.UpdateMacros()
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("UPDATE_MACROS")
events:SetScript("OnEvent", QueueUpdate)

--------------------------------------------------------------------------
-- Generate buttons, in the shape Core.lua draws them.
--------------------------------------------------------------------------
local function ConsumableSlot(label, name, emptyText)
    local hasItems
    return { label = label, name = name, icon = Q,
        build = function()
            local body
            body, hasItems = CONSUMABLES[name]()
            local note
            if not hasItems then
                note = emptyText .. " The macro fills itself in when you get one."
            end
            return body, nil, note
        end,
        onSaved = function() Remember(name) end }
end

function Forever.BuildSlots(classToken, helpers)
    api = helpers
    local slots = {}

    local interrupt = INTERRUPTS[classToken]
    slots[#slots + 1] = { label = "Interrupt", name = "XAMKick", icon = Q,
        disabled = not interrupt,
        note = not interrupt and "Your class has no interrupt" or interrupt.note,
        build = function() return BuildInterrupt(classToken) end }

    slots[#slots + 1] = ConsumableSlot("Healing", "XAMPotion", "No healing potion or Healthstone in your bags.")
    if not NO_MANA[classToken] then
        slots[#slots + 1] = ConsumableSlot("Mana Potion", "XAMMana", "No mana potion in your bags.")
    end
    slots[#slots + 1] = ConsumableSlot("Bandage", "XAMBandage", "No bandage in your bags.")

    if DISPELS[classToken] then
        slots[#slots + 1] = { label = "Cleanse", name = "XAMCleanse", icon = Q,
            note = PET_DISPEL[classToken] and "Requires your Felhunter out" or nil,
            build = function() return BuildDispel(classToken) end }
    end

    return slots
end
