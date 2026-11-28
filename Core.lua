local addonName, G = ...
-- VoidMark Gear Sim: keeps a snapshot of everything the Warpath gear sim needs.
-- Per character (VoidMarkGearSimDB.chars["Name-Realm"]):
--   slots    worn item link per slot (enchants included)
--   bags     gear links in your bags (with counts)
--   bank     gear links in your bank (read when the bank is open, kept after)
--   items    per link: name, quality, item level, required level, slot type,
--            GetItemStats numbers and the tooltip text (Equip:/Use:/Set: lines)
--   stats    character sheet: health, mana, base stats, spell damage per school,
--            healing, hit, crit, armor, resistances, mana regen
--   buffs    buffs up when the stats were read
--   talents  every talent tree with ranks
-- Nothing is sent anywhere. Copy it with /vmsim or the Sim button on the
-- character window and paste it into VoidMark Warpath > Gear Sim, or let Warpath
-- read this saved file after /reload.
G.version = "0.1.1"
G.MAX_LINES = 40
G.MAX_ITEMS = 150
local NOT_GEAR = { INVTYPE_BAG = true, INVTYPE_NON_EQUIP = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true,
    INVTYPE_BODY = true, INVTYPE_TABARD = true, [""] = true }
G.NOT_GEAR = NOT_GEAR
local SCHOOLS = { [2] = "holy", [3] = "fire", [4] = "nature", [5] = "frost", [6] = "shadow", [7] = "arcane" }
local RESISTS = { [1] = "holy", [2] = "fire", [3] = "nature", [4] = "frost", [5] = "shadow", [6] = "arcane" }
local STATS = { "strength", "agility", "stamina", "intellect", "spirit" }

local function secret(v) return issecretvalue and issecretvalue(v) end
function G:Num(v) return type(v) == "number" and not secret(v) and v == v and v > -1e9 and v < 1e9 and v or nil end
function G:Text(v) return type(v) == "string" and not secret(v) and v or nil end
function G:Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local function pack(...) return select("#", ...), { ... } end
    local n, r = pack(pcall(fn, ...))
    if not r[1] then return nil end
    local out = {}
    for i = 2, n do if not secret(r[i]) then out[i - 1] = r[i] end end
    return unpack(out, 1, n - 1)
end
function G:Now() return time() end
function G:Print(s) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffae82ffVoidMark Gear Sim:|r " .. tostring(s)) end end
function G:ItemID(link) link = self:Text(link); return link and tonumber(link:match("item:(%d+)")) end

function G:Initialize()
    local db = type(VoidMarkGearSimDB) == "table" and VoidMarkGearSimDB or {}
    VoidMarkGearSimDB = db
    db.version = 1
    db.chars = type(db.chars) == "table" and db.chars or {}
    self.db = db
    local name = self:Text((self:Call(UnitName, "player"))) or "Unknown"
    local realm = self:Text((self:Call(GetRealmName))) or "Unknown"
    self.key = name .. "-" .. realm
    local c = type(db.chars[self.key]) == "table" and db.chars[self.key] or {}
    db.chars[self.key] = c
    c.name, c.realm = name, realm
    c.items = type(c.items) == "table" and c.items or {}
    c.bags = type(c.bags) == "table" and c.bags or {}
    c.bank = type(c.bank) == "table" and c.bank or {}
    c.slots = type(c.slots) == "table" and c.slots or {}
    self.char = c
    return c
end

------------------------------------------------------------------------------
-- Items
------------------------------------------------------------------------------
function G:ItemInfo(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, _, quality, ilvl, req, _, _, _, equipLoc = self:Call(get, link)
    if not self:Text(name) then return nil end
    return { name = name, q = self:Num(quality), ilvl = self:Num(ilvl), req = self:Num(req), loc = self:Text(equipLoc) or "" }
end

function G:ItemStats(link)
    local get = (C_Item and C_Item.GetItemStats) or GetItemStats
    local raw = self:Call(get, link)
    local out = {}
    if type(raw) == "table" then for k, v in pairs(raw) do if self:Text(k) and self:Num(v) then out[k] = v end end end
    return out
end

-- Tooltip text after the name line. Left and right text are joined with " | "
-- (e.g. "Head | Cloth").
function G:TooltipLines(link)
    local lines = {}
    local function add(left, right)
        left, right = self:Text(left), self:Text(right)
        if left and right and right ~= "" then left = left .. " | " .. right end
        if left and left ~= "" and #lines < self.MAX_LINES then lines[#lines + 1] = left end
    end
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local data = self:Call(C_TooltipInfo.GetHyperlink, link)
        if type(data) == "table" and type(data.lines) == "table" then
            for i = 2, #data.lines do
                local l = data.lines[i]
                if type(l) == "table" then add(l.leftText, l.rightText) end
            end
            return lines
        end
    end
    local tip = self.tip
    if not tip then
        tip = CreateFrame("GameTooltip", "VoidMarkGearSimTip", nil, "GameTooltipTemplate")
        self.tip = tip
    end
    if not (tip and tip.SetHyperlink) then return lines end
    self:Call(tip.SetOwner, tip, WorldFrame or UIParent, "ANCHOR_NONE")
    self:Call(tip.ClearLines, tip)
    if not self:Call(function() tip:SetHyperlink(link); return true end) then return lines end
    local count = self:Call(tip.NumLines, tip) or 0
    for i = 2, math.min(count, self.MAX_LINES + 1) do
        local l, r = _G["VoidMarkGearSimTipTextLeft" .. i], _G["VoidMarkGearSimTipTextRight" .. i]
        add(l and self:Call(l.GetText, l), r and self:Call(r.GetText, r))
    end
    self:Call(tip.Hide, tip)
    return lines
end

-- Details for one link, from the cache when already read. Returns nil while
-- the game has not loaded the item yet.
function G:Detail(link)
    local c = self.char
    local d = c.items[link]
    if type(d) == "table" and d.name and d.lines then return d end
    local info = self:ItemInfo(link)
    if not info then return nil end
    info.id = self:ItemID(link)
    info.stats = self:ItemStats(link)
    info.lines = self:TooltipLines(link)
    c.items[link] = info
    return info
end

function G:IsGear(d) return d and not NOT_GEAR[d.loc or ""] end

------------------------------------------------------------------------------
-- Scans
------------------------------------------------------------------------------
function G:ScanWorn()
    if type(GetInventoryItemLink) ~= "function" then return end
    local slots = {}
    for slot = 1, 19 do
        local link = self:Text(self:Call(GetInventoryItemLink, "player", slot))
        if link and link:find("item:", 1, true) then slots[slot] = link end
    end
    self.char.slots = slots
    self.char.wornAt = self:Now()
end

function G:ScanContainers(bank)
    if bank and not self.bankOpen then return end
    local api = C_Container or _G
    local numSlots = api.GetContainerNumSlots or GetContainerNumSlots
    local itemInfo = api.GetContainerItemInfo or GetContainerItemInfo
    local itemLink = api.GetContainerItemLink or GetContainerItemLink
    if type(numSlots) ~= "function" then return end
    local bags = {}
    if bank then
        bags[1] = BANK_CONTAINER or -1
        for i = (NUM_BAG_SLOTS or 4) + 1, (NUM_BAG_SLOTS or 4) + (NUM_BANKBAGSLOTS or 7) do bags[#bags + 1] = i end
    else
        for i = 0, NUM_BAG_SLOTS or 4 do bags[#bags + 1] = i end
    end
    local found = {}
    for _, bag in ipairs(bags) do
        local size = self:Num(self:Call(numSlots, bag))
        if not size then return end -- keep the last good list until every bag is readable
        for slot = 1, size do
            local link
            if type(itemLink) == "function" then link = self:Call(itemLink, bag, slot) end
            if not link and type(itemInfo) == "function" then
                local a = self:Call(itemInfo, bag, slot)
                if type(a) == "table" then link = a.hyperlink end
            end
            link = self:Text(link)
            if link and link:find("item:", 1, true) then found[link] = (found[link] or 0) + 1 end
        end
    end
    local key = bank and "bank" or "bags"
    self.char[key] = found
    self.char[key .. "At"] = self:Now()
end

function G:ReadStats()
    local s = { level = self:Num(self:Call(UnitLevel, "player")) }
    s.health = self:Num(self:Call(UnitHealthMax, "player"))
    s.mana = self:Num(self:Call(UnitPowerMax, "player", 0))
    for i, key in ipairs(STATS) do
        local base, total, plus, minus = self:Call(UnitStat, "player", i)
        if self:Num(total) then s[key] = { base = self:Num(base), total = total, plus = self:Num(plus), minus = self:Num(minus) } end
    end
    if type(GetSpellBonusDamage) == "function" then
        s.spellDamage = {}
        for school, key in pairs(SCHOOLS) do s.spellDamage[key] = self:Num(self:Call(GetSpellBonusDamage, school)) end
    end
    s.healing = self:Num(self:Call(GetSpellBonusHealing))
    if type(GetSpellCritChance) == "function" then
        s.spellCrit = {}
        for school, key in pairs(SCHOOLS) do s.spellCrit[key] = self:Num(self:Call(GetSpellCritChance, school)) end
    end
    s.spellHit = self:Num(self:Call(GetSpellHitModifier))
    s.meleeCrit = self:Num(self:Call(GetCritChance))
    s.meleeHit = self:Num(self:Call(GetHitModifier))
    local _, armor = self:Call(UnitArmor, "player")
    s.armor = self:Num(armor)
    if type(UnitResistance) == "function" then
        s.resist = {}
        for i, key in pairs(RESISTS) do
            local _, total = self:Call(UnitResistance, "player", i)
            s.resist[key] = self:Num(total)
        end
    end
    local base, casting = self:Call(GetManaRegen)
    s.regen = { base = self:Num(base), casting = self:Num(casting) }
    return s
end

function G:ReadBuffs()
    local names = {}
    for i = 1, 40 do
        local name
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local a = self:Call(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            name = type(a) == "table" and a.name
        else
            name = self:Call(UnitBuff, "player", i)
        end
        name = self:Text(name)
        if not name then break end
        names[#names + 1] = name
    end
    return names
end

function G:ReadTalents()
    if type(GetNumTalentTabs) ~= "function" then return nil end
    local tabs = {}
    for tab = 1, self:Num(self:Call(GetNumTalentTabs)) or 0 do
        local tabName = self:Call(GetTalentTabInfo, tab)
        local list = {}
        for i = 1, self:Num(self:Call(GetNumTalents, tab)) or 0 do
            local name, _, _, _, rank, maxRank = self:Call(GetTalentInfo, tab, i)
            name = self:Text(name)
            if name then list[#list + 1] = { n = name, r = self:Num(rank) or 0, m = self:Num(maxRank) or 0 } end
        end
        tabs[#tabs + 1] = { tab = self:Text(tabName) or ("Tree " .. tab), list = list }
    end
    return tabs
end

-- Item details for every gear link we know about. Unknown ones are retried
-- when the game loads them. Details no longer referenced are dropped.
function G:RefreshItems()
    local c = self.char
    local keep, pending, count = {}, 0, 0
    local function want(link, worn)
        if keep[link] or count >= self.MAX_ITEMS then return end
        local d = self:Detail(link)
        if not d then pending = pending + 1; return end
        if self:IsGear(d, worn) then keep[link] = d; count = count + 1 end
    end
    for _, link in pairs(c.slots) do want(link, true) end
    for _, key in ipairs({ "bags", "bank" }) do
        local sorted = {}
        for link in pairs(c[key]) do sorted[#sorted + 1] = link end
        table.sort(sorted)
        for _, link in ipairs(sorted) do want(link, false) end
    end
    c.items = keep
    c.pending = pending > 0 and pending or nil
    return pending
end

function G:Snapshot(manual)
    if not self.char then return end
    self:ScanWorn()
    self:ScanContainers(false)
    if self.bankOpen then self:ScanContainers(true) end
    local c = self.char
    c.class = self:Text((select(2, self:Call(UnitClass, "player")))) or c.class
    c.race = self:Text((select(2, self:Call(UnitRace, "player")))) or c.race
    c.level = self:Num(self:Call(UnitLevel, "player")) or c.level
    c.stats = self:ReadStats()
    c.buffs = self:ReadBuffs()
    c.talents = self:ReadTalents() or c.talents
    local pending = self:RefreshItems()
    c.at = self:Now()
    self.retries = pending > 0 and ((self.retries or 0) + 1) or 0
    if manual and pending > 0 then self:Print(pending .. " items are still loading; they fill in shortly.") end
    return c
end

------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------
local frame = CreateFrame("Frame")
G.frame = frame
local pending = false
function G:Soon()
    if pending then return end
    pending = true
    local function run() pending = false; pcall(G.Snapshot, G) end
    if C_Timer and C_Timer.After then C_Timer.After(0.5, run) else run() end
end
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("BANKFRAME_OPENED")
frame:RegisterEvent("BANKFRAME_CLOSED")
frame:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
frame:RegisterEvent("CHARACTER_POINTS_CHANGED")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:SetScript("OnEvent", function(_, event, arg)
    if event == "ADDON_LOADED" then
        if arg == addonName then G:Initialize() end
        return
    end
    if not G.char then return end
    if event == "BANKFRAME_OPENED" then
        G.bankOpen = true
        G:Soon()
    elseif event == "BANKFRAME_CLOSED" then
        -- The bank list was read while it was open; reading at close can see
        -- empty slots and would wipe it.
        G.bankOpen = false
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if G.char.pending and (G.retries or 0) < 5 then G:Soon() end
    elseif event == "PLAYER_LOGOUT" then
        -- /reload and logout: last snapshot plus the paste text Warpath reads.
        pcall(G.Snapshot, G)
        if G.SaveExport then pcall(G.SaveExport, G) end
    else
        G:Soon()
    end
end)
