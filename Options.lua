-- Options.lua
-- Xal's AutoMac - settings.
--
-- Family settings layout: a standalone window with a sidebar of sections
-- (Home first), one small page per section, every setting in its own bordered
-- card, window height fitted to the open page, pages that scroll when they
-- are taller than the view. The same pages also appear in Blizzard's own
-- Escape -> Options -> AddOns entry, inside a scroll area of their own.
--
-- Separate from the main /xam panel (Generate/Custom Macro/Suggested Macros).

local ADDON_NAME, addonTable = ...
addonTable.Options = {}
local Options = addonTable.Options
local Brand = addonTable.BrandStyle

local PANEL_NAME = "Xal's AutoMac"

local SIDEBAR_W = 132
local CONTENT_W = 340
local SCROLL_GUTTER = 6 -- room on the right for the scroll thumb
local WIN_W = 14 + SIDEBAR_W + 10 + 2 + 26 + CONTENT_W + 14
local MIN_H = 320
local HEADER_H = 88 -- sidebar / divider top, matches the family header layout
local CONTENT_TOP_GAP = 32

local PANEL_LABEL_FONT_SIZE = 14
local PANEL_DESC_FONT_SIZE = 13

local window, content, scroll, thumb
local sectionButtons = {}
local sectionPages = {}
local activeSection = "Home"

-- Where the "you can use a stronger potion now" level-up notice shows.
-- Read by Core.lua's PLAYER_LEVEL_UP handler.
Options.NOTIFY_CHAT = "chat"
Options.NOTIFY_ERROR = "error"
Options.NOTIFY_RAIDWARNING = "raidwarning"

function Options:Get(key, default)
    if type(XalsAutoMacDB) ~= "table" then return default end
    if XalsAutoMacDB[key] == nil then return default end
    return XalsAutoMacDB[key]
end

function Options:Set(key, value)
    if type(XalsAutoMacDB) ~= "table" then return end
    XalsAutoMacDB[key] = value
end

--------------------------------------------------------------------------
-- Cards - every setting lives in its own mini panel: lighter fill, thin
-- border, a title, a short divider, then the setting's controls. Everything
-- inside chains off card.anchor so FitCard can size the card from the real
-- bottom element once the page has drawn.
--------------------------------------------------------------------------
local CARD_PAD = 10
local CARD_GAP = 12

local function NewCard(parent, title)
    parent.cards = parent.cards or {}
    local card = CreateFrame("Frame", nil, parent)
    local prev = parent.cards[#parent.cards]
    if prev then
        card:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -CARD_GAP)
    else
        card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    end
    card:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    card:SetHeight(60) -- placeholder; FitCard sets the real height
    Brand.ApplyCardBackground(card)
    Brand.DrawBorder(card, 0)

    if title then
        local t = Brand.FS(card, title, Brand.BODY_FONT_PATH_SEMIBOLD, 14, nil,
            Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
        t:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -8)

        local div = card:CreateTexture(nil, "ARTWORK")
        div:SetColorTexture(Brand.DIVIDER_COLOR[1], Brand.DIVIDER_COLOR[2], Brand.DIVIDER_COLOR[3], 1)
        div:SetHeight(Brand.LINE_THICKNESS)
        div:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -30)
        div:SetPoint("TOPRIGHT", card, "TOPRIGHT", -CARD_PAD, -30)
        card.anchor = div
    else
        -- Untitled card (Home): content starts from an invisible top edge.
        local top = card:CreateTexture(nil, "ARTWORK")
        top:SetColorTexture(0, 0, 0, 0)
        top:SetHeight(1)
        top:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -2)
        top:SetPoint("TOPRIGHT", card, "TOPRIGHT", -CARD_PAD, -2)
        card.anchor = top
    end
    parent.cards[#parent.cards + 1] = card
    return card
end

local function Place(card, elem, gap, xNudge)
    elem:SetPoint("TOPLEFT", card.anchor, "BOTTOMLEFT", xNudge or 0, -gap)
    card.anchor = elem
end

local function FitCard(card)
    local top, bottom = card:GetTop(), card.anchor and card.anchor:GetBottom()
    if top and bottom then
        card:SetHeight(math.max(40, (top - bottom) + CARD_PAD + 2))
    end
end

local function CardDesc(card, text, gap)
    local desc = Brand.FS(card, "", Brand.BODY_FONT_PATH, PANEL_DESC_FONT_SIZE, nil, 0.62, 0.62, 0.62)
    desc:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD, 0)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    desc:SetText(text)
    Place(card, desc, gap)
    return desc
end

local function CardToggle(card, label, description, checked, onToggle)
    local cb = Brand.MakeCheckbox(card, 20)
    cb:SetChecked(checked)
    cb.OnToggle = function(self) onToggle(self:GetChecked() and true or false) end
    Place(card, cb, 10)

    local text = Brand.FS(card, label, Brand.BODY_FONT_PATH, PANEL_LABEL_FONT_SIZE, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    text:SetPoint("LEFT", cb, "RIGHT", 8, 0)
    text:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)

    CardDesc(card, description, 4)
    return cb
end

local function CardLink(card, label, onClick)
    local link = Brand.MakeTextLink(card, label, onClick, 12)
    Place(card, link, 6, -4)
    -- Next element lines back up with the card padding, not the link's nudge.
    local spacer = card:CreateTexture(nil, "ARTWORK")
    spacer:SetSize(1, 1)
    spacer:SetColorTexture(0, 0, 0, 0)
    spacer:SetPoint("TOPLEFT", link, "BOTTOMLEFT", 4, 0)
    card.anchor = spacer
end

-- Shared hidden FontString used only to measure text, so a dropdown button
-- is sized to its OWN widest option instead of a guessed fixed width.
local measureFS = UIParent:CreateFontString(nil, "BACKGROUND")
local DROPDOWN_ARROW_PADDING = 44
local DROPDOWN_MIN_WIDTH = 90

local function MeasureDropdownWidth(options)
    measureFS:SetFontObject(GameFontHighlightSmall)
    local widest = DROPDOWN_MIN_WIDTH
    for _, opt in ipairs(options) do
        measureFS:SetText(opt.label)
        widest = math.max(widest, measureFS:GetStringWidth() + DROPDOWN_ARROW_PADDING)
    end
    return widest
end

local function CardDropdown(card, options, getValue, setValue)
    local dropdown = Brand.MakeDropdown(card, MeasureDropdownWidth(options))
    Place(card, dropdown, 10)

    local ddOptions = {}
    for _, opt in ipairs(options) do
        table.insert(ddOptions, { key = opt.value, name = opt.label })
    end
    dropdown:SetOptions(ddOptions)
    dropdown:SetValue(getValue())
    dropdown.OnSelect = setValue
    return dropdown
end

--------------------------------------------------------------------------
-- Pages
--------------------------------------------------------------------------
local function BuildHome(parent)
    local card = NewCard(parent, nil)

    local icon = card:CreateTexture(nil, "ARTWORK")
    icon:SetSize(72, 72)
    icon:SetPoint("TOP", card, "TOP", 0, -14)
    icon:SetTexture("Interface\\AddOns\\XalsAutoMac\\Textures\\MinimapIcon_v1.png")

    local lead = Brand.FS(card, "The macros you'd write by hand, written for you.",
        Brand.TITLE_FONT_PATH, 16, nil, Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    lead:SetPoint("TOP", icon, "BOTTOM", 0, -14)
    lead:SetWidth(CONTENT_W - SCROLL_GUTTER - CARD_PAD * 2 - 10)
    lead:SetJustifyH("CENTER")
    lead:SetWordWrap(true)

    local rule = card:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
    rule:SetPoint("TOP", lead, "BOTTOM", 0, -14)
    rule:SetSize(50, Brand.LINE_THICKNESS)

    local about = addonTable.Forever
        and "AutoMac builds the macros you'd otherwise rewrite on every character - interrupt, healing, mana potion, bandage, cleanse - matched to your class, keeps the potion and bandage ones matched to your bags, and hands them to Blizzard's own macro editor. Open it from the minimap button or with /xam."
        or "AutoMac builds the macros you'd otherwise rewrite on every character - interrupt, healing potion, DPS potion, cleanse - matched to your class and spec, and hands them to Blizzard's own macro editor. Open it from the minimap button or with /xam."
    local body = Brand.FS(card, about, Brand.BODY_FONT_PATH, 12, nil, 0.85, 0.85, 0.85)
    body:SetPoint("TOP", rule, "BOTTOM", 0, -14)
    body:SetWidth(CONTENT_W - SCROLL_GUTTER - CARD_PAD * 2 - 10)
    body:SetJustifyH("CENTER")
    body:SetWordWrap(true)

    card.anchor = body
end

local function BuildMinimap(parent)
    local card = NewCard(parent, "Minimap Button")
    CardToggle(card, "Show minimap button",
        "Shows the AutoMac launcher icon on the minimap. Left-click opens the macro panel, right-click opens these settings.",
        Options:Get("showMinimapButton", true),
        function(checked)
            Options:Set("showMinimapButton", checked)
            if addonTable.MinimapButton then
                addonTable.MinimapButton:SetShown(checked)
            end
        end)
end

local function BuildNotices(parent)
    local card = NewCard(parent, "Potion Level-Up Notice")
    CardDesc(card,
        "When you level past what your current healing potion macro needs, AutoMac lets you know it's time to regenerate it. Choose where that shows up.", 10)
    CardDropdown(card, {
        { value = Options.NOTIFY_CHAT, label = "Chat" },
        { value = Options.NOTIFY_ERROR, label = "Error Banner" },
        { value = Options.NOTIFY_RAIDWARNING, label = "Raid Warning" },
    },
    function() return Options:Get("potionNotifyMode", Options.NOTIFY_CHAT) end,
    function(value) Options:Set("potionNotifyMode", value) end)
    CardDesc(card,
        "Chat prints a normal message. Error Banner is the small text at the top-center, like a spell-failure message. Raid Warning is the big center-screen banner - hard to miss.", 8)
end

local function BuildBuilder(parent)
    local card = NewCard(parent, "Macro Builder")
    CardDesc(card,
        "Build a spell macro without knowing the syntax: pick a spell and plain-language options, watch the real macro text build live, and chain \"if this, else that\" conditions.", 10)
    CardLink(card, "Open Macro Builder", function()
        addonTable.MacroBuilder:Open()
    end)
end

-- WoW Forever updates the macros itself, so it gets this page instead of the
-- level-up notice.
local function BuildUpdating(parent)
    local card = NewCard(parent, "Automatic Updates")
    CardToggle(card, "Keep potion and bandage macros up to date",
        "Switches your Healing, Mana Potion and Bandage macros to the best ones in your bags as they change, outside combat. A macro you've edited yourself is left alone.",
        Options:Get("autoUpdateMacros", true),
        function(checked)
            Options:Set("autoUpdateMacros", checked)
            if checked then addonTable.Forever.UpdateMacros() end
        end)
end

local SECTIONS = {
    { name = "Home", build = BuildHome },
    { name = "Minimap", build = BuildMinimap },
    addonTable.Forever and { name = "Updating", build = BuildUpdating }
        or { name = "Notices", build = BuildNotices },
    { name = "Macro Builder", build = BuildBuilder },
}

--------------------------------------------------------------------------
-- Scrolling - used by BOTH entry points (this window and the native Esc
-- menu), so the helpers take the scroll pieces as arguments.
--------------------------------------------------------------------------
local function ScrollUpdateThumb(sc, child, th)
    if not (sc and th) then return end
    local viewH = sc:GetHeight()
    local contentH = child:GetHeight()
    if not viewH or viewH <= 0 or contentH <= viewH + 1 then
        th:Hide()
        return
    end
    local range = contentH - viewH
    local thumbH = math.max(24, viewH * viewH / contentH)
    local pos = sc:GetVerticalScroll() / range
    th:SetHeight(thumbH)
    th:ClearAllPoints()
    th:SetPoint("TOPRIGHT", sc, "TOPRIGHT", 0, -(viewH - thumbH) * pos)
    th:Show()
end

-- Sizes each card to its contents, then (one frame later, once those
-- heights have laid out) returns the page's real height via callback.
local function MeasurePage(page, callback)
    for _, card in ipairs(page.cards or {}) do FitCard(card) end
    C_Timer.After(0, function()
        local top = page:GetTop()
        local last = page.cards and page.cards[#page.cards]
        local bottom = last and last:GetBottom()
        if top and bottom then callback(top - bottom) end
    end)
end

local function WireScroll(sc, child, th)
    sc:EnableMouseWheel(true)
    sc:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange()
        self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * 40)))
        ScrollUpdateThumb(sc, child, th)
    end)
end

local function MakeThumb(parent)
    local th = parent:CreateTexture(nil, "OVERLAY")
    th:SetWidth(3)
    th:SetColorTexture(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 0.9)
    th:Hide()
    return th
end

--------------------------------------------------------------------------
-- Standalone window
--------------------------------------------------------------------------
local function GetPage(name)
    if sectionPages[name] then return sectionPages[name] end
    local page = CreateFrame("Frame", nil, content)
    page:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    page:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    page:SetHeight(1)
    page:Hide()
    for _, section in ipairs(SECTIONS) do
        if section.name == name then section.build(page) end
    end
    sectionPages[name] = page
    return page
end

local function SetLinkSelected(btn, selected)
    local c = selected and Brand.HEADER_COLOR or Brand.SIDEBAR_UNSELECTED
    btn.label:SetTextColor(c[1], c[2], c[3], 1)
    btn.selected = selected
    btn:SetScript("OnLeave", function()
        local cc = btn.selected and Brand.HEADER_COLOR or Brand.SIDEBAR_UNSELECTED
        btn.label:SetTextColor(cc[1], cc[2], cc[3], 1)
    end)
end

local function ShowSection(name)
    activeSection = name
    for key, btn in pairs(sectionButtons) do
        SetLinkSelected(btn, key == name)
    end
    for key, page in pairs(sectionPages) do
        if key ~= name then page:Hide() end
    end
    local page = GetPage(name)
    page:Show()
    scroll:SetVerticalScroll(0)
    content:SetHeight(1)
    MeasurePage(page, function(pageH)
        -- Window height follows the open page, capped to the screen; anything
        -- taller than the cap scrolls.
        local maxH = math.max(MIN_H, math.floor(UIParent:GetHeight() * 0.85))
        local want = HEADER_H + CONTENT_TOP_GAP + pageH + 24 + Brand.SAFE_MARGIN
        window:SetHeight(math.max(MIN_H, math.min(maxH, want)))
        C_Timer.After(0, function()
            local viewH = scroll:GetHeight()
            content:SetHeight(math.max(viewH, pageH + 2))
            scroll:SetVerticalScroll(0)
            ScrollUpdateThumb(scroll, content, thumb)
        end)
    end)
end

local function BuildWindow()
    if window then return window end

    local f = CreateFrame("Frame", "XalsAutoMacOptionsWindow", UIParent)
    tinsert(UISpecialFrames, "XalsAutoMacOptionsWindow")
    f:SetSize(WIN_W, MIN_H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        Options:Set("optionsPos", { point = point, relPoint = relPoint, x = x, y = y })
    end)
    f:SetClampedToScreen(true)

    local pos = Options:Get("optionsPos", nil)
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 200, 0)
    end

    Brand.ApplyBackground(f)
    Brand.DrawBorder(f, 1)

    Brand.Title(f, PANEL_NAME, 28, "TOP", f, "TOP", 0, -20)
    Brand.DrawHeaderDivider(f, Brand.SAFE_MARGIN, 70, WIN_W - Brand.SAFE_MARGIN * 2)

    local close = Brand.MakeCloseButton(f, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -Brand.SAFE_MARGIN, -Brand.SAFE_MARGIN)

    local sidebar = CreateFrame("Frame", nil, f)
    sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", Brand.SAFE_MARGIN, -HEADER_H)
    sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", Brand.SAFE_MARGIN, Brand.SAFE_MARGIN)
    sidebar:SetWidth(SIDEBAR_W)

    local vDivider = f:CreateTexture(nil, "ARTWORK")
    vDivider:SetColorTexture(Brand.DIVIDER_COLOR[1], Brand.DIVIDER_COLOR[2], Brand.DIVIDER_COLOR[3], 1)
    vDivider:SetWidth(Brand.LINE_THICKNESS)
    vDivider:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 10, 0)
    vDivider:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMRIGHT", 10, 0)

    scroll = CreateFrame("ScrollFrame", nil, f)
    scroll:SetPoint("TOPLEFT", vDivider, "TOPRIGHT", 26, -CONTENT_TOP_GAP)
    scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -Brand.SAFE_MARGIN, Brand.SAFE_MARGIN)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(CONTENT_W - SCROLL_GUTTER, 1)
    scroll:SetScrollChild(content)
    thumb = MakeThumb(f)
    WireScroll(scroll, content, thumb)

    local y = -32
    for _, section in ipairs(SECTIONS) do
        local btn = Brand.MakeTextLink(sidebar, section.name, function() ShowSection(section.name) end)
        btn:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 4, y)
        sectionButtons[section.name] = btn
        y = y - 24
    end

    local discordLogo = Brand.MakeDiscordLogoLink(sidebar, SIDEBAR_W - 16)
    discordLogo:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 8, 0)

    f:Hide()
    window = f
    f:SetScript("OnShow", function() ShowSection(activeSection) end)
    return f
end

function Options:Open()
    local f = BuildWindow()
    f:Show()
end

function Options:Toggle()
    local f = BuildWindow()
    if f:IsShown() then f:Hide() else f:Show() end
end

--------------------------------------------------------------------------
-- Native AddOns list entry (Escape -> Options -> AddOns -> Xal's AutoMac).
-- Blizzard shows the registered frame in a fixed-size canvas, so it holds a
-- scroll area; every section's cards are stacked on one long page inside it
-- and the scroll appears automatically when they don't fit.
--------------------------------------------------------------------------
local function BuildNativePanel()
    local wrapper = CreateFrame("Frame")
    wrapper.name = PANEL_NAME

    local sc = CreateFrame("ScrollFrame", nil, wrapper)
    sc:SetPoint("TOPLEFT", wrapper, "TOPLEFT", 0, 0)
    sc:SetPoint("BOTTOMRIGHT", wrapper, "BOTTOMRIGHT", -8, 0)

    local child = CreateFrame("Frame", nil, sc)
    child:SetSize(1, 1)
    sc:SetScrollChild(child)
    sc:SetScript("OnSizeChanged", function(_, width)
        if width and width > 0 then child:SetWidth(width) end
    end)

    local th = MakeThumb(wrapper)
    WireScroll(sc, child, th)

    local page
    wrapper:SetScript("OnShow", function()
        if not page then
            page = CreateFrame("Frame", nil, child)
            page:SetPoint("TOPLEFT", child, "TOPLEFT", 16, -16)
            page:SetPoint("RIGHT", child, "RIGHT", -16, 0)
            page:SetHeight(1)
            local title = Brand.FS(page, PANEL_NAME, Brand.TITLE_FONT_PATH, 22, nil,
                Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
            title:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
            -- Cards stack under the title via an invisible spacer "card".
            local spacer = CreateFrame("Frame", nil, page)
            spacer:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
            spacer:SetPoint("RIGHT", page, "RIGHT", 0, 0)
            spacer:SetHeight(34)
            page.cards = { spacer }
            for _, section in ipairs(SECTIONS) do
                if section.name ~= "Home" then section.build(page) end
            end
        end
        local viewH = sc:GetHeight()
        child:SetHeight(viewH and viewH > 0 and viewH or 1)
        sc:SetVerticalScroll(0)
        ScrollUpdateThumb(sc, child, th)
        for _, card in ipairs(page.cards) do FitCard(card) end
        C_Timer.After(0, function()
            for _, card in ipairs(page.cards) do FitCard(card) end
            local top = page:GetTop()
            local last = page.cards[#page.cards]
            local bottom = last and last:GetBottom()
            if top and bottom then
                child:SetHeight(math.max(sc:GetHeight(), (top - bottom) + 32))
                ScrollUpdateThumb(sc, child, th)
            end
        end)
    end)

    return wrapper
end

function Options:Init()
    if self.category then return end
    local panel = BuildNativePanel()
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        category.ID = panel.name
        Settings.RegisterAddOnCategory(category)
        self.category = category
    end
end

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function()
    Options:Init()
end)
