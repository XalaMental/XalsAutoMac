-- WhatsNew.lua
-- Xal's AutoMac
--
-- Shows a "what's new" splash automatically the FIRST time a player logs in
-- after the addon has been updated to a new version - never during normal,
-- unchanged play. Compares the addon's real installed version (read from the
-- .toc at runtime) against the last version this player actually saw, and
-- only pops up when they differ.
--
-- WHATS_NEW below gets updated by hand to match CHANGELOG.md every release.
local addonName, addonTable = ...
addonTable.WhatsNew = {}
local W = addonTable.WhatsNew
local Brand = addonTable.BrandStyle

-- ── Update this block every release to match CHANGELOG.md ──────
W.WHATS_NEW = {
    date = "December 2026",
    intro = "AutoMac now works on WoW Forever.",
    sections = {
        { heading = "New on WoW Forever", items = {
            "Interrupt, healing, mana potion, bandage and cleanse macros for your class.",
            "Potion and bandage macros keep up with what's in your bags.",
            "Suggested Macros for all nine classes.",
        } },
        { heading = "Fixed", items = {
            "Removed leftover test messages from chat.",
        } },
    },
}

-- ── Version check ────────────────────────────────────────────
local function GetInstalledVersion()
    local v
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        v = C_AddOns.GetAddOnMetadata(addonName, "Version")
    elseif _G.GetAddOnMetadata then
        v = _G.GetAddOnMetadata(addonName, "Version")
    end
    if v == "@project-version@" then
        return "dev"
    end
    return v
end

local FW = 400

local function BuildFrame(installedVersion)
    local f = CreateFrame("Frame", "XalsAutoMacWhatsNewFrame", UIParent)
    f:SetSize(FW, 300)
    f:SetPoint("CENTER", UIParent, "CENTER", -160, -100)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)

    Brand.ApplyBackground(f)
    Brand.DrawBorder(f, 1) -- flush-edge outer window border, current family standard

    local data = W.WHATS_NEW
    Brand.Title(f, "What's New", 22, "TOP", f, "TOP", 0, -20)

    -- Standing link, every splash regardless of that version's content -
    -- not part of the release notes themselves.
    local discordLink = Brand.MakeDiscordLogoLink(f, 84)
    discordLink:SetPoint("TOPRIGHT", f, "TOPRIGHT", -Brand.SAFE_MARGIN, -Brand.SAFE_MARGIN)

    local verLine = Brand.FS(f, "Version " .. installedVersion .. (data.date and ("  ·  " .. data.date) or ""),
        Brand.BODY_FONT_PATH, 12, "", Brand.GOLD[1], Brand.GOLD[2], Brand.GOLD[3])
    verLine:SetPoint("TOP", f, "TOP", 0, -50)
    verLine:SetJustifyH("CENTER")

    Brand.DrawHeaderDivider(f, Brand.SAFE_MARGIN, 66, FW - Brand.SAFE_MARGIN * 2)

    -- Each line chains off the one above, so wrapped lines can never stack on
    -- top of each other; the window is sized from the real last line.
    local top = f:CreateTexture(nil, "ARTWORK")
    top:SetColorTexture(0, 0, 0, 0)
    top:SetSize(1, 1)
    top:SetPoint("TOPLEFT", f, "TOPLEFT", Brand.SAFE_MARGIN, -80)
    local last, lastIndent = top, 0

    local function Line(text, indent, gap, size, flags, color)
        local fs = Brand.FS(f, text, Brand.BODY_FONT_PATH, size, flags, color[1], color[2], color[3])
        fs:SetPoint("TOPLEFT", last, "BOTTOMLEFT", indent - lastIndent, -gap)
        fs:SetWidth(FW - Brand.SAFE_MARGIN * 2 - indent)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        last, lastIndent = fs, indent
    end

    if data.intro and data.intro ~= "" then
        Line(data.intro, 0, 0, 12, "", { 0.85, 0.85, 0.85 })
    end
    for _, section in ipairs(data.sections or {}) do
        Line(section.heading, 0, 16, 13, "OUTLINE", Brand.HEADER_COLOR)
        for _, item in ipairs(section.items or {}) do
            Line("-  " .. item, 6, 6, 12, "", Brand.GOLD)
        end
    end

    local closeBtn = Brand.MakeCloseButton(f, function()
        f:Hide()
    end)
    closeBtn:SetPoint("BOTTOM", f, "BOTTOM", 0, 18)

    f:SetScript("OnShow", function(self)
        C_Timer.After(0, function()
            local frameTop, bottom = self:GetTop(), last:GetBottom()
            if frameTop and bottom then self:SetHeight(frameTop - bottom + 56) end
        end)
    end)
    f:Hide() -- so the Show() below runs OnShow

    return f
end

-- Call this from Core.lua's ADDON_LOADED handler.
function W:CheckAndShow()
    local installed = GetInstalledVersion()
    if not installed then return end

    local db = _G["XalsAutoMacDB"]
    if not db then return end

    if db.lastSeenVersion ~= installed then
        db.lastSeenVersion = installed
        local ok, frame = pcall(BuildFrame, installed)
        if ok and frame then frame:Show() end
    end
end
