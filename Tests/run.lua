-- VoidMark Gear Sim tests. Lua 5.1: lua Tests/run.lua
-- Mocks only the game API the addon touches. Writes Tests/sample-export.txt,
-- which Warpath's sim tests parse, so both sides agree on the format.
local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
local root = source:match("^(.*)/Tests/run.lua$") or "."
local now = 1795800000
function time() return now end
function GetTime() return now end
issecretvalue = nil
local messages = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, s) messages[#messages + 1] = s end }
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function flush() while #timers > 0 do table.remove(timers, 1)() end end

local frames = {}
local function widget(name)
    local w = { scripts = {}, hooks = {}, events = {}, shown = true, text = "", name = name }
    local m = {}
    function m:RegisterEvent(e) self.events[e] = true end
    function m:SetScript(k, fn) self.scripts[k] = fn end
    function m:GetScript(k) return self.scripts[k] end
    function m:HookScript(k, fn) self.hooks[k] = self.hooks[k] or {}; table.insert(self.hooks[k], fn) end
    function m:Show() self.shown = true end
    function m:Hide() self.shown = false end
    function m:IsShown() return self.shown end
    function m:SetText(t) self.text = t; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end end
    function m:GetText() return self.text end
    function m:CreateFontString() return widget() end
    setmetatable(w, { __index = function(_, k) return m[k] or (k:match("^[A-Z]") and function() end or nil) end })
    if name then _G[name] = w end
    return w
end
function CreateFrame(_, name) local f = widget(name); frames[#frames + 1] = f; return f end
UIParent = widget(); WorldFrame = widget(); GameTooltip = widget(); PaperDollFrame = widget(); CharacterFrame = widget()
UISpecialFrames = {}; SlashCmdList = {}
function tinsert(t, v) table.insert(t, v) end
ChatFontNormal = {}

local function fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then
            f.scripts.OnEvent(f, event, ...)
            for _, h in ipairs(f.hooks.OnEvent or {}) do h(f, event, ...) end
        end
    end
end

-- Game data -----------------------------------------------------------------
local function link(id, name, enchant) return "|cff0070dd|Hitem:" .. id .. ":" .. (enchant or "") .. ":::::::60:::::|h[" .. name .. "]|h|r" end
local ITEMS = {
    [16693] = { "Devout Crown", 3, 62, 57, "INVTYPE_HEAD", { ITEM_MOD_STAMINA_SHORT = 13, ITEM_MOD_INTELLECT_SHORT = 24 },
        { "Binds when picked up", "Head | Cloth", "71 Armor", "+13 Stamina", "+24 Intellect", "+15 Spirit", "Devout Garb (4/8)",
          "(2) Set: +200 Armor.", "(4) Set: Increases damage and healing done by magical spells and effects by up to 23." } },
    [18727] = { "Crimson Felt Hat", 3, 59, 54, "INVTYPE_HEAD", {}, { "Head | Cloth", "68 Armor", "+8 Stamina", "+8 Intellect", "+8 Spirit",
          "Equip: Increases damage and healing done by magical spells and effects by up to 30." } },
    [22268] = { "Draconic Infused Emblem", 3, 63, 58, "INVTYPE_TRINKET", {}, { "Unique-Equipped", "Trinket",
          "Use: Increases damage and healing done by magical spells and effects by up to 100 for 15 sec. (1 Min, 15 Sec Cooldown)" } },
    [14047] = { "Runecloth", 1, 50, 0, "INVTYPE_NON_EQUIP_IGNORE", {}, {} },
    [5976] = { "Guild Tabard", 1, 20, 0, "INVTYPE_TABARD", {}, { "Tabard" } },
    [18102] = { "Dragonrider Boots", 3, 63, 58, "INVTYPE_FEET", {}, { "Feet | Cloth", "61 Armor", "+5 Stamina", "+16 Intellect",
          "Equip: Increases damage and healing done by magical spells and effects by up to 18." } },
}
local uncached = {}
function GetItemInfo(l)
    local id = tonumber(tostring(l):match("item:(%d+)"))
    local d = ITEMS[id]
    if not d or uncached[id] then return nil end
    return d[1], l, d[2], d[3], d[4], "Armor", "Cloth", 1, d[5]
end
function GetItemStats(l) local d = ITEMS[tonumber(l:match("item:(%d+)"))]; return d and d[6] end
C_TooltipInfo = { GetHyperlink = function(l)
    local d = ITEMS[tonumber(l:match("item:(%d+)"))]
    local lines = { { leftText = d[1] } }
    for _, s in ipairs(d[7]) do
        local left, right = s:match("^(.-) | (.+)$")
        lines[#lines + 1] = left and { leftText = left, rightText = right } or { leftText = s }
    end
    return { lines = lines }
end }
local worn = { [1] = link(16693, "Devout Crown", "2588"), [13] = link(22268, "Draconic Infused Emblem"), [19] = link(5976, "Guild Tabard") }
function GetInventoryItemLink(_, slot) return worn[slot] end
local bags = { [0] = { link(18727, "Crimson Felt Hat"), link(14047, "Runecloth"), link(18727, "Crimson Felt Hat") }, [1] = {}, [2] = {}, [3] = {}, [4] = {} }
local bank = { [-1] = { link(18102, "Dragonrider Boots") } }
for i = 5, 11 do bank[i] = {} end
local bankReadable = true
C_Container = {
    GetContainerNumSlots = function(bag)
        local b = bags[bag] or bank[bag]
        if bank[bag] and not bankReadable then return nil end
        return b and #b or 0
    end,
    GetContainerItemLink = function(bag, slot) local b = bags[bag] or bank[bag]; return b and b[slot] end,
}
NUM_BAG_SLOTS = 4; NUM_BANKBAGSLOTS = 7; BANK_CONTAINER = -1
-- Forever: UnitName gives the first name; the surname comes from UnitNameUnmodified.
function UnitName() return "Voidmark" end
function UnitNameUnmodified() return "Voidmark", "Soulreaver" end
NameUtil = { GetFullNameWithoutRealm = function(first, last) return first .. " " .. last end }
local realmReady = false
function GetRealmName() return "" end
function GetNormalizedRealmName() return realmReady and "CAMWOWUS2Realm8PvP" or "" end
function UnitClass() return "Priest", "PRIEST" end
function UnitRace() return "Undead", "Scourge" end
function UnitLevel() return 60 end
function UnitHealthMax() return 3747 end
function UnitPowerMax() return 5200 end
function UnitStat(_, i) return 40 + i, 80 + i, i, 0 end
function GetSpellBonusDamage(s) return s == 6 and 264 or 241 end
function GetSpellBonusHealing() return 241 end
function GetSpellCritChance() return 4.5 end
function GetSpellHitModifier() return 0 end
function UnitSpellHaste() return 15 end
function GetCritChance() return 5 end
function GetHitModifier() return 0 end
function UnitArmor() return 900, 1100 end
function UnitResistance(_, i) return 0, i == 2 and 15 or 0 end
function GetManaRegen() return 30.5, 8.25 end
C_UnitAuras = { GetAuraDataByIndex = function(_, i) local b = { "Shadowform", 'Power Word: "Fortitude"' }; return b[i] and { name = b[i] } end }
-- Forever talents live in C_Traits; the Classic API only shows an empty tree.
local TRAITS = { [11] = { "Shadow Focus", 5, 5 }, [12] = { "Darkness", 5, 5 }, [13] = { "Shadowform", 1, 1 }, [14] = { "Mind Flay", 0, 1 } }
C_ClassTalents = { GetActiveConfigID = function() return 7 end }
C_Traits = {
    GetConfigInfo = function(id) return id == 7 and { treeIDs = { 900 } } end,
    GetTreeNodes = function() return { 11, 12, 13, 14 } end,
    GetNodeInfo = function(_, node) local d = TRAITS[node]; return { currentRank = d[2], maxRanks = d[3], activeEntry = { entryID = node * 10 } } end,
    GetEntryInfo = function(_, entry) return { definitionID = entry * 10 } end,
    GetDefinitionInfo = function(def) return { spellID = def } end,
}
C_Spell = { GetSpellName = function(spell) local d = TRAITS[spell / 100]; return d and d[1] end }
function GetNumTalentTabs() return 1 end
function GetTalentTabInfo() return nil end
function GetNumTalents(t) return t == 3 and 3 or 1 end
function GetTalentInfo(t, i)
    if t == 3 then return ({ "Shadow Focus", "Darkness", "Shadowform" })[i], "icon", i, 1, ({ 5, 5, 1 })[i], ({ 5, 5, 1 })[i] end
    return "Wand Specialization", "icon", 1, 1, 0, 5
end

-- Load the addon ---------------------------------------------------------------
local G = {}
local toc = assert(io.open(root .. "/VoidMarkGearSim.toc")):read("*a")
for file in toc:gmatch("\n([%w_]+%.lua)") do assert(loadfile(root .. "/" .. file))("VoidMarkGearSim", G) end

local count = 0
local function test(name, fn)
    local ok, err = pcall(fn)
    print((ok and "PASS " or "FAIL ") .. name .. (ok and "" or (": " .. tostring(err))))
    if not ok then os.exit(1) end
    count = count + 1
end
local function eq(a, b, what) assert(a == b, (what or "") .. " " .. tostring(a) .. " ~= " .. tostring(b)) end

test("TOC version matches and all files load", function()
    eq(G.version, toc:match("## Version: (%S+)"))
    assert(SlashCmdList.VOIDMARKGEARSIM, "slash")
end)

test("Login builds the snapshot: worn, bag gear, stats, buffs, talents", function()
    local scepter = link(13349, "Scepter of the Unholy")
    ITEMS[13349] = { "Scepter of the Unholy", 3, 63, 58, "INVTYPE_WEAPONMAINHAND", {}, { "Main Hand | Mace", "+5 Stamina",
        "Equip: Increases damage done by Shadow spells and effects by up to 88." } }
    VoidMarkGearSimDB = { chars = { ["Voidmark-CAMWOWUS2Realm8PvP"] = { name = "Voidmark", bank = { [scepter] = 1 }, bankAt = 1795000000,
        items = { [scepter] = { name = "Scepter of the Unholy", loc = "INVTYPE_WEAPONMAINHAND", lines = { "Main Hand | Mace" }, stats = {} } } } } }
    fire("ADDON_LOADED", "VoidMarkGearSim")
    eq(G.char.realm, "Unknown", "realm not loaded yet at ADDON_LOADED")
    eq(G.char.bank[link(13349, "Scepter of the Unholy")], 1, "bank kept even while the realm is still unknown")
    realmReady = true
    fire("PLAYER_LOGIN"); flush()
    eq(VoidMarkGearSimDB.chars["Voidmark-CAMWOWUS2Realm8PvP"], nil, "first-name-only record from 0.1 removed")
    eq(VoidMarkGearSimDB.chars["Voidmark Soulreaver-Unknown"], nil, "moved off the Unknown realm")
    local c = VoidMarkGearSimDB.chars["Voidmark Soulreaver-CAMWOWUS2Realm8PvP"]
    assert(c and c == G.char, "character record")
    eq(c.slots[1], link(16693, "Devout Crown", "2588"), "worn head keeps enchant")
    eq(c.slots[19], link(5976, "Guild Tabard"))
    eq(c.bags[link(18727, "Crimson Felt Hat")], 2, "bag count")
    assert(c.items[link(18727, "Crimson Felt Hat")], "bag gear detail")
    eq(c.items[link(14047, "Runecloth")], nil, "not gear")
    eq(c.items[link(5976, "Guild Tabard")], nil, "tabard is not gear")
    local crown = c.items[link(16693, "Devout Crown", "2588")]
    eq(crown.loc, "INVTYPE_HEAD"); eq(crown.ilvl, 62); eq(crown.stats.ITEM_MOD_INTELLECT_SHORT, 24)
    eq(crown.lines[1], "Binds when picked up"); eq(crown.lines[2], "Head | Cloth")
    eq(c.stats.haste, 15, "spell haste"); eq(c.stats.health, 3747); eq(c.stats.spellDamage.shadow, 264); eq(c.stats.stamina.total, 83); eq(c.stats.regen.casting, 8.25)
    eq(c.buffs[1], "Shadowform")
    eq(c.name, "Voidmark Soulreaver", "full name with surname"); eq(c.realm, "CAMWOWUS2Realm8PvP", "realm when GetRealmName is empty")
    eq(#c.talents, 1); eq(#c.talents[1].list, 3, "purchased talents only")
    eq(c.talents[1].list[1].n, "Shadow Focus"); eq(c.talents[1].list[1].r, 5); eq(c.talents[1].list[1].m, 5); eq(c.talents[1].list[3].n, "Shadowform")
    eq(c.class, "PRIEST"); eq(c.level, 60)
    eq(c.bank[link(13349, "Scepter of the Unholy")], 1, "bank list kept from the first-name-only record")
    eq(c.bankAt, 1795000000, "bank time kept")
    assert(c.items[link(13349, "Scepter of the Unholy")], "bank item detail kept")
end)

test("Bank gear is read while the bank is open and kept after it closes", function()
    fire("BANKFRAME_OPENED"); flush()
    local c = G.char
    eq(c.bank[link(18102, "Dragonrider Boots")], 1)
    assert(c.items[link(18102, "Dragonrider Boots")], "bank detail")
    bankReadable = false
    fire("BANKFRAME_CLOSED"); fire("BAG_UPDATE_DELAYED"); flush()
    eq(c.bank[link(18102, "Dragonrider Boots")], 1, "kept after close")
    assert(c.items[link(18102, "Dragonrider Boots")], "detail kept")
end)

test("Items the game has not loaded wait and fill in later", function()
    bags[1] = { link(18102, "Dragonrider Boots"), link(99999, "Unknown") }
    ITEMS[99999] = { "Lost Robe", 3, 60, 55, "INVTYPE_ROBE", {}, { "Chest | Cloth", "+10 Stamina" } }
    uncached[99999] = true
    fire("BAG_UPDATE_DELAYED"); flush()
    eq(G.char.pending, 1)
    eq(G.char.items[link(99999, "Unknown")], nil)
    uncached[99999] = nil
    fire("GET_ITEM_INFO_RECEIVED"); flush()
    eq(G.char.pending, nil)
    eq(G.char.items[link(99999, "Unknown")].name, "Lost Robe")
end)

test("Unreadable bags keep the last good list", function()
    local before = G.char.bags
    local real = C_Container.GetContainerNumSlots
    C_Container.GetContainerNumSlots = function() return nil end
    fire("BAG_UPDATE_DELAYED"); flush()
    eq(G.char.bags, before)
    C_Container.GetContainerNumSlots = real
end)

local function adler(s)
    local a, b = 1, 0
    for i = 1, #s do a = (a + s:byte(i)) % 65521; b = (b + a) % 65521 end
    return string.format("%08x", b * 65536 + a)
end

test("Export text: header, length and checksum match, JSON escapes quotes", function()
    local text = G:Export()
    local len, sum, json = text:match("^VMGS1:(%d+):(%x+):(.*)$")
    assert(json, "format")
    eq(tonumber(len), #json, "length")
    eq(sum, adler(json), "checksum")
    assert(json:find('"Power Word: \\"Fortitude\\""', 1, true), "quotes escaped")
    assert(json:find('"class":"PRIEST"', 1, true))
    assert(json:find('"worn":1', 1, true))
    assert(json:find('"bank":1', 1, true))
    assert(json:find('"8.2500"', 1, true) == nil and json:find('8.2500', 1, true), "decimal numbers")
    assert(not json:find("Runecloth", 1, true), "non-gear left out")
    assert(not text:find("|", 1, true), "no | anywhere, so copying from the game's text box can't change it")
    assert(json:find("\\u007ccff0070dd\\u007cHitem:16693", 1, true), "links kept, | written as \\u007c")
end)

test("Copy window opens selected with the text; logout saves .export for Warpath", function()
    SlashCmdList.VOIDMARKGEARSIM("")
    local f = VoidMarkGearSimWindow
    assert(f and f.shown, "window")
    assert(f.box.text:find("^VMGS1:"), "box text")
    assert(G.char.export == f.box.text, "saved export")
    G.char.export = nil
    fire("PLAYER_LOGOUT")
    assert(G.char.export and G.char.export:find("^VMGS1:"), "export at logout")
    local out = assert(io.open(root .. "/Tests/sample-export.txt", "w"))
    out:write(G.char.export); out:close()
end)

test("Close button hides the window directly (works in combat); Sim toggles it", function()
    local f = VoidMarkGearSimWindow
    SlashCmdList.VOIDMARKGEARSIM("")
    assert(not f.shown, "second Sim click closes")
    SlashCmdList.VOIDMARKGEARSIM("")
    assert(f.shown, "opens again")
    HideUIPanel = function() error("panel manager blocked in combat") end
    local closed = false
    for _, w in ipairs(frames) do
        if w.scripts.OnClick and w ~= VoidMarkGearSimCharacterButton then
            local ok = pcall(w.scripts.OnClick, w)
            if ok and not f.shown then closed = true; break end
            f:Show()
        end
    end
    assert(closed, "close without the panel manager")
    HideUIPanel = nil
end)

test("Character window gets the Sim button at login", function()
    assert(VoidMarkGearSimCharacterButton, "button")
end)

print("PASS: " .. count .. " tests; " .. _VERSION)
