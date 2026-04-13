-- GearShift.lua
-- Modern two-slot gear set switcher for WoW TBC Anniversary
-- Left-click a set button to equip it, right-click to save current gear.

local ADDON_NAME = "GearShift"
local VERSION    = "1.0.0"

-- Inventory slot IDs for all equippable slots
local GEAR_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }

-- Default set icons (head / chest)
local DEFAULT_ICONS = {
    "Interface\\Icons\\INV_Helmet_08",
    "Interface\\Icons\\INV_Chest_Chain_08",
}

-- Colour palette
local C = {
    frameBg      = { 0.07, 0.07, 0.09, 0.96 },
    frameBdr     = { 0.22, 0.22, 0.28, 1.00 },
    titleBg      = { 0.12, 0.12, 0.17, 1.00 },
    btnBg        = { 0.11, 0.11, 0.16, 1.00 },
    btnBdr       = { 0.20, 0.20, 0.27, 1.00 },
    btnHoverBg   = { 0.17, 0.17, 0.24, 1.00 },
    btnHoverBdr  = { 0.30, 0.52, 0.92, 1.00 },
    accent       = { 0.30, 0.60, 1.00, 1.00 },
    iconBg       = { 0.15, 0.15, 0.21, 1.00 },
    divider      = { 0.22, 0.22, 0.29, 0.80 },
    textMain     = { 0.88, 0.88, 0.92, 1.00 },
    textSub      = { 0.50, 0.50, 0.56, 1.00 },
    textGreen    = { 0.35, 0.88, 0.48, 1.00 },
    textYellow   = { 1.00, 0.78, 0.25, 1.00 },
    textRed      = { 0.92, 0.35, 0.35, 1.00 },
    textBlue     = { 0.45, 0.72, 1.00, 1.00 },
}

-- ─── Helpers ─────────────────────────────────────────────────────────────────

local function Backdrop(frame, bg, bdr, edge)
    edge = edge or 10
    frame:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = edge,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    frame:SetBackdropBorderColor(bdr[1], bdr[2], bdr[3], bdr[4])
end

local function HLine(parent, yOff)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetHeight(1)
    t:SetPoint("TOPLEFT",  parent, "TOPLEFT",  8, yOff)
    t:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -8, yOff)
    t:SetColorTexture(C.divider[1], C.divider[2], C.divider[3], C.divider[4])
    return t
end

local function MakeFont(obj, size, flags)
    obj:SetFont("Fonts\\FRIZQT__.TTF", size, flags or "")
end

-- ─── DB init ─────────────────────────────────────────────────────────────────

local function InitDB()
    if not GearShiftDB then GearShiftDB = {} end
    if not GearShiftDB.sets then
        GearShiftDB.sets = {
            [1] = { name = "Set 1", items = {} },
            [2] = { name = "Set 2", items = {} },
        }
    end
    for i = 1, 2 do
        if not GearShiftDB.sets[i] then
            GearShiftDB.sets[i] = { name = "Set " .. i, items = {} }
        end
        if not GearShiftDB.sets[i].items then
            GearShiftDB.sets[i].items = {}
        end
    end
    if not GearShiftDB.position then GearShiftDB.position = {} end
end

-- ─── Gear logic ──────────────────────────────────────────────────────────────

local function ItemIDFromLink(link)
    if not link then return nil end
    return tonumber(link:match("item:(%d+):"))
end

local function FindInBags(itemID)
    for bag = 0, 4 do
        for slot = 1, GetContainerNumSlots(bag) do
            if ItemIDFromLink(GetContainerItemLink(bag, slot)) == itemID then
                return bag, slot
            end
        end
    end
    return nil, nil
end

local function CountSetItems(idx)
    local n = 0
    for _ in pairs(GearShiftDB.sets[idx].items) do n = n + 1 end
    return n
end

local function SaveGearSet(idx)
    local set = GearShiftDB.sets[idx]
    set.items = {}
    local count = 0
    for _, slotID in ipairs(GEAR_SLOTS) do
        local itemID = GetInventoryItemID("player", slotID)
        if itemID and itemID > 0 then
            local name = GetItemInfo(itemID)
            set.items[slotID] = { id = itemID, name = name or "" }
            count = count + 1
        end
    end
    return count
end

local function EquipGearSet(idx, onDone)
    local set = GearShiftDB.sets[idx]
    if not set.items or not next(set.items) then
        onDone("'" .. set.name .. "' has no saved gear — right-click to save.", "warning")
        return
    end

    local missing, swapped, already = {}, 0, 0

    for slotID, item in pairs(set.items) do
        if GetInventoryItemID("player", slotID) == item.id then
            already = already + 1
        else
            local bag, slot = FindInBags(item.id)
            if bag then
                local target = (item.name ~= "") and item.name or item.id
                EquipItemByName(target, slotID)
                swapped = swapped + 1
            else
                local label = (item.name ~= "") and item.name or ("Item #" .. item.id)
                table.insert(missing, label)
            end
        end
    end

    if #missing > 0 then
        local msg = (#missing == 1)
            and ("Not in bags: " .. missing[1])
            or  (#missing .. " items not in bags")
        onDone(msg, "warning")
    elseif swapped > 0 then
        local s = swapped == 1 and "item" or "items"
        onDone(set.name .. " equipped! (" .. swapped .. " " .. s .. " swapped)", "success")
    else
        onDone(set.name .. " is already equipped!", "info")
    end
end

-- ─── UI ──────────────────────────────────────────────────────────────────────

local GS              -- main frame reference
local btnRefs = {}    -- { button, icon, nameEdit, countText }

local function RefreshSetButton(i)
    local ref = btnRefs[i]
    if not ref then return end
    local set = GearShiftDB.sets[i]
    ref.nameEdit:SetText(set.name)

    local n = CountSetItems(i)
    if n > 0 then
        ref.countText:SetText(n .. " items saved")
        ref.countText:SetTextColor(C.textGreen[1], C.textGreen[2], C.textGreen[3], 1)
    else
        ref.countText:SetText("No gear saved")
        ref.countText:SetTextColor(C.textSub[1], C.textSub[2], C.textSub[3], 1)
    end

    -- Show head piece icon if available
    if set.items and set.items[1] then
        local _, _, _, _, _, _, _, _, _, tex = GetItemInfo(set.items[1].id)
        if tex then ref.icon:SetTexture(tex) end
    end
end

local function BuildUI()
    -- ── Main frame ───────────────────────────────────────────────────────────
    local frame = CreateFrame("Frame", "GearShiftFrame", UIParent, "BackdropTemplate")
    frame:SetSize(308, 200)
    frame:SetPoint("CENTER", UIParent, "CENTER", 200, 100)
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    Backdrop(frame, C.frameBg, C.frameBdr, 12)

    -- ── Title bar ────────────────────────────────────────────────────────────
    local titleBgTex = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    titleBgTex:SetPoint("TOPLEFT",  frame, "TOPLEFT",   4, -4)
    titleBgTex:SetPoint("TOPRIGHT", frame, "TOPRIGHT",  -4, -4)
    titleBgTex:SetHeight(26)
    titleBgTex:SetColorTexture(C.titleBg[1], C.titleBg[2], C.titleBg[3], C.titleBg[4])

    -- Blue accent stripe on the left of the title
    local accentStripe = frame:CreateTexture(nil, "ARTWORK")
    accentStripe:SetWidth(3)
    accentStripe:SetPoint("TOPLEFT",    frame, "TOPLEFT", 4, -4)
    accentStripe:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 7, -30)
    accentStripe:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)

    -- Drag region (covers title bar, not the close button)
    local dragZone = CreateFrame("Frame", nil, frame)
    dragZone:SetPoint("TOPLEFT",  frame, "TOPLEFT",  4, -4)
    dragZone:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -26, -4)
    dragZone:SetHeight(26)
    dragZone:EnableMouse(true)
    dragZone:RegisterForDrag("LeftButton")
    dragZone:SetScript("OnDragStart", function() frame:StartMoving() end)
    dragZone:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local x, y = frame:GetCenter()
        GearShiftDB.position = { x = x, y = y }
    end)

    local titleLabel = dragZone:CreateFontString(nil, "OVERLAY")
    MakeFont(titleLabel, 13, "OUTLINE")
    titleLabel:SetPoint("LEFT", dragZone, "LEFT", 14, 0)
    titleLabel:SetText("|cFF4D9FFFGearShift|r")

    local verLabel = dragZone:CreateFontString(nil, "OVERLAY")
    MakeFont(verLabel, 8)
    verLabel:SetPoint("LEFT", titleLabel, "RIGHT", 5, -1)
    verLabel:SetText("v" .. VERSION)
    verLabel:SetTextColor(C.textSub[1], C.textSub[2], C.textSub[3], 0.7)

    -- Close button
    local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetSize(22, 22)
    closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 1, -2)
    closeBtn:SetScript("OnClick", function() frame:Hide() end)

    -- Divider below title
    HLine(frame, -30)

    -- ── Status bar ───────────────────────────────────────────────────────────
    HLine(frame, -168)

    local statusText = frame:CreateFontString(nil, "OVERLAY")
    MakeFont(statusText, 10)
    statusText:SetPoint("BOTTOMLEFT",  frame, "BOTTOMLEFT",  10, 9)
    statusText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 9)
    statusText:SetHeight(16)
    statusText:SetJustifyH("CENTER")
    statusText:SetText("Left-click: equip   |   Right-click: save")
    statusText:SetTextColor(C.textSub[1], C.textSub[2], C.textSub[3], 1)

    local statusTimer = nil
    local function SetStatus(msg, kind)
        if statusTimer then statusTimer:Cancel(); statusTimer = nil end
        local col = C.textMain
        if     kind == "success" then col = C.textGreen
        elseif kind == "warning" then col = C.textYellow
        elseif kind == "error"   then col = C.textRed
        elseif kind == "info"    then col = C.textBlue
        end
        statusText:SetText(msg)
        statusText:SetTextColor(col[1], col[2], col[3], 1)
        statusTimer = C_Timer.NewTimer(5, function()
            statusText:SetText("Left-click: equip   |   Right-click: save")
            statusText:SetTextColor(C.textSub[1], C.textSub[2], C.textSub[3], 1)
        end)
    end

    -- ── Set buttons ──────────────────────────────────────────────────────────
    local BTN_W, BTN_H, GAP = 130, 125, 8
    local startX = (308 - BTN_W * 2 - GAP) / 2   -- ~20px

    for i = 1, 2 do
        local xOff = startX + (i - 1) * (BTN_W + GAP)

        local btn = CreateFrame("Button", "GearShiftSetBtn" .. i, frame, "BackdropTemplate")
        btn:SetSize(BTN_W, BTN_H)
        btn:SetPoint("TOPLEFT", frame, "TOPLEFT", xOff, -37)
        Backdrop(btn, C.btnBg, C.btnBdr, 8)

        -- Icon background
        local iconBg = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
        iconBg:SetSize(52, 52)
        iconBg:SetPoint("TOP", btn, "TOP", 0, -12)
        iconBg:SetColorTexture(C.iconBg[1], C.iconBg[2], C.iconBg[3], C.iconBg[4])

        -- Icon border (subtle)
        local iconBdr = btn:CreateTexture(nil, "BORDER")
        iconBdr:SetSize(54, 54)
        iconBdr:SetPoint("CENTER", iconBg, "CENTER")
        iconBdr:SetColorTexture(C.btnBdr[1], C.btnBdr[2], C.btnBdr[3], 0.6)

        -- Gear icon
        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(46, 46)
        icon:SetPoint("CENTER", iconBg, "CENTER")
        icon:SetTexture(DEFAULT_ICONS[i])

        -- Set name (editable inline)
        local nameEdit = CreateFrame("EditBox", "GearShiftNameEdit" .. i, btn)
        nameEdit:SetSize(BTN_W - 14, 18)
        nameEdit:SetPoint("TOP", btn, "TOP", 0, -72)
        MakeFont(nameEdit, 12, "OUTLINE")
        nameEdit:SetJustifyH("CENTER")
        nameEdit:SetAutoFocus(false)
        nameEdit:SetMaxLetters(22)
        nameEdit:SetText(GearShiftDB.sets[i].name)
        nameEdit:SetTextColor(C.textMain[1], C.textMain[2], C.textMain[3], 1)
        nameEdit:SetScript("OnEnterPressed", function(self)
            local v = self:GetText():match("^%s*(.-)%s*$")
            if v == "" then v = "Set " .. i end
            GearShiftDB.sets[i].name = v
            self:SetText(v)
            self:ClearFocus()
        end)
        nameEdit:SetScript("OnEscapePressed", function(self)
            self:SetText(GearShiftDB.sets[i].name)
            self:ClearFocus()
        end)
        -- Stop button clicks propagating through the editbox
        nameEdit:SetScript("OnMouseDown", function(self, button)
            if button == "LeftButton" then
                self:SetFocus()
            end
        end)

        -- Item count
        local countText = btn:CreateFontString(nil, "OVERLAY")
        MakeFont(countText, 10)
        countText:SetPoint("TOP", nameEdit, "BOTTOM", 0, -4)
        countText:SetWidth(BTN_W - 14)
        countText:SetJustifyH("CENTER")
        countText:SetText("No gear saved")
        countText:SetTextColor(C.textSub[1], C.textSub[2], C.textSub[3], 1)

        -- Hint text
        local hintText = btn:CreateFontString(nil, "OVERLAY")
        MakeFont(hintText, 9)
        hintText:SetPoint("BOTTOM", btn, "BOTTOM", 0, 7)
        hintText:SetWidth(BTN_W - 10)
        hintText:SetJustifyH("CENTER")
        hintText:SetText("Click name to rename")
        hintText:SetTextColor(C.textSub[1], C.textSub[2], C.textSub[3], 0.5)

        -- Hover
        btn:SetScript("OnEnter", function()
            btn:SetBackdropColor(C.btnHoverBg[1], C.btnHoverBg[2], C.btnHoverBg[3], C.btnHoverBg[4])
            btn:SetBackdropBorderColor(C.btnHoverBdr[1], C.btnHoverBdr[2], C.btnHoverBdr[3], C.btnHoverBdr[4])
        end)
        btn:SetScript("OnLeave", function()
            btn:SetBackdropColor(C.btnBg[1], C.btnBg[2], C.btnBg[3], C.btnBg[4])
            btn:SetBackdropBorderColor(C.btnBdr[1], C.btnBdr[2], C.btnBdr[3], C.btnBdr[4])
        end)

        -- Clicks
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:SetScript("OnClick", function(_, button)
            if button == "LeftButton" then
                EquipGearSet(i, SetStatus)
            elseif button == "RightButton" then
                local count = SaveGearSet(i)
                RefreshSetButton(i)
                if count > 0 then
                    SetStatus("Saved " .. count .. " items to '" .. GearShiftDB.sets[i].name .. "'", "success")
                else
                    SetStatus("Nothing equipped to save!", "warning")
                end
            end
        end)

        btnRefs[i] = { button = btn, icon = icon, nameEdit = nameEdit, countText = countText }
    end

    -- Restore saved position
    local pos = GearShiftDB.position
    if pos and pos.x and pos.y then
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    end

    GS = frame
    for i = 1, 2 do RefreshSetButton(i) end
end

-- ─── Events ──────────────────────────────────────────────────────────────────

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        InitDB()
    elseif event == "PLAYER_LOGIN" then
        BuildUI()
        print(string.format(
            "|cFF4D9FFF[GearShift]|r v%s loaded — |cFFFFFFFF/gs|r to show/hide.",
            VERSION
        ))
    end
end)

-- ─── Slash commands ───────────────────────────────────────────────────────────

SLASH_GEARSHIFT1 = "/gearshift"
SLASH_GEARSHIFT2 = "/gs"
SlashCmdList["GEARSHIFT"] = function(msg)
    if not GS then return end
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "show" then
        GS:Show()
    elseif cmd == "hide" then
        GS:Hide()
    elseif cmd == "reset" then
        GS:ClearAllPoints()
        GS:SetPoint("CENTER", UIParent, "CENTER", 200, 100)
        GearShiftDB.position = {}
        print("|cFF4D9FFF[GearShift]|r Position reset.")
    else
        if GS:IsShown() then GS:Hide() else GS:Show() end
    end
end
