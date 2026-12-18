local TTP = _G.TinyThreatPlus or select(2, ...)
if not TTP then error("TinyThreatPlus: shared addon namespace is unavailable.") end

local PANEL_NAME = "TinyThreatPlus"
local panel = CreateFrame("Frame", "TinyThreatPlusOptionsPanel")
panel.name = PANEL_NAME

local controls = {}
local pages = {}
local tabs = {}
local tabOrder = {}
local isForever = TTP.Compat.IsForever()
local refreshing = false
local activePage = "GENERAL"

local function EnsureCore()
    if type(TTP.ApplyDefaults) ~= "function" then
        error("TinyThreatPlus: core file did not initialize correctly.")
    end
    TTP.ApplyDefaults()
end

local function RefreshAddon()
    if refreshing then return end
    EnsureCore()
    if type(TTP.UpdateAll) == "function" then TTP.UpdateAll() end
end

local function AddTooltip(frame, title, text)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text and text ~= "" then GameTooltip:AddLine(text, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 20, -18)
title:SetText("TinyThreatPlus")

local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
subtitle:SetText("Customize threat information and nameplates.")

local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
reset:SetSize(110, 22)
reset:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -24, -18)
reset:SetText("Page Defaults")
AddTooltip(reset, "Page Defaults", "Resets only the settings on the current tab.")

local tabBar = CreateFrame("Frame", nil, panel)
tabBar:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -58)
tabBar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -18, -58)
tabBar:SetHeight(28)

local function CreatePage(key)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -94)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 12)

    local page = CreateFrame("Frame", nil, scroll)
    page:SetSize(550, 1)
    scroll:SetScrollChild(page)
    scroll:HookScript("OnSizeChanged", function(_, width)
        if width > 0 then page:SetWidth(width) end
    end)
    scroll:Hide()
    pages[key] = { scroll = scroll, content = page, nextY = -12, keys = {} }
end

local function SetPage(key)
    activePage = key
    for pageKey, page in pairs(pages) do
        if pageKey == key then
            local width = page.scroll:GetWidth()
            if width > 0 then page.content:SetWidth(width) end
            page.scroll:Show()
        else
            page.scroll:Hide()
        end
    end
    for tabKey, button in pairs(tabs) do
        button:SetEnabled(tabKey ~= key)
    end
end

local function MakeTab(key, label)
    local button = CreateFrame("Button", nil, tabBar, "UIPanelButtonTemplate")
    button:SetHeight(24)
    button:SetText(label)
    button:SetScript("OnClick", function() SetPage(key) end)
    tabs[key] = button
    tabOrder[#tabOrder + 1] = button
    CreatePage(key)
end

local function LayoutTabs()
    local width = tabBar:GetWidth()
    if width < 100 then return end
    local gap = 4
    local tabWidth = (width - gap * (#tabOrder - 1)) / #tabOrder
    for index, button in ipairs(tabOrder) do
        button:ClearAllPoints()
        button:SetWidth(tabWidth)
        button:SetPoint("LEFT", tabBar, "LEFT", (index - 1) * (tabWidth + gap), 0)
    end
end

MakeTab("GENERAL", "General")
MakeTab("THREAT", "Threat")
if isForever then
    MakeTab("NAMEPLATES", "Nameplates")
    MakeTab("HIGHLIGHTS", "Highlights")
end
MakeTab("GROUP", "Group")
tabBar:SetScript("OnSizeChanged", LayoutTabs)
LayoutTabs()

local function Section(page, text, description)
    local p = pages[page]
    if p.nextY < -12 then p.nextY = p.nextY - 12 end
    local header = p.content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 8, p.nextY)
    header:SetText(text)
    p.nextY = p.nextY - 24

    local line = p.content:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", 8, p.nextY)
    line:SetPoint("TOPRIGHT", -8, p.nextY)
    line:SetHeight(1)
    line:SetColorTexture(0.7, 0.6, 0.4, 0.25)
    p.nextY = p.nextY - 12

    if description then
        local desc = p.content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        desc:SetPoint("TOPLEFT", 16, p.nextY)
        desc:SetPoint("TOPRIGHT", -16, p.nextY)
        desc:SetJustifyH("LEFT")
        desc:SetText(description)
        p.nextY = p.nextY - 36
    end
end

-- All sliders, choices, and color pickers share one label/control column.
local CONTROL_X = 220
local function MakeLabel(parent, y, label)
    local labelText = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    labelText:SetPoint("TOPLEFT", 16, y)
    labelText:SetWidth(CONTROL_X - 28)
    labelText:SetJustifyH("LEFT")
    labelText:SetText(label)
end

local function RegisterControl(page, key, control)
    pages[page].keys[#pages[page].keys + 1] = key
    controls[#controls + 1] = control
end

local function NextRow(page, height)
    local p = pages[page]
    local y = p.nextY
    p.nextY = p.nextY - (height or 38)
    return p.content, y
end

local function MakeToggle(page, label, key, tooltip)
    local parent, y = NextRow(page, 32)
    local check = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
    check:SetPoint("TOPLEFT", 12, y + 5)
    check.Text:SetText(label)
    check.Text:SetPoint("LEFT", check, "RIGHT", 4, 1)
    AddTooltip(check, label, tooltip)
    check:SetScript("OnClick", function(self)
        EnsureCore()
        TinyThreatPlusDB[key] = self:GetChecked() == true
        RefreshAddon()
    end)
    check.Refresh = function() check:SetChecked(TinyThreatPlusDB[key] == true) end
    RegisterControl(page, key, check)
end

local function MakeSlider(page, label, key, minimum, maximum, step, suffix, tooltip)
    local parent, y = NextRow(page, 36)
    MakeLabel(parent, y, label)

    local slider = CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", CONTROL_X, y + 2)
    slider:SetPoint("TOPRIGHT", -72, y + 2)
    slider:SetMinMaxValues(minimum, maximum)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider.Low:SetText("")
    slider.High:SetText("")
    slider.Text:SetText("")

    slider.valueText = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    slider.valueText:SetPoint("LEFT", slider, "RIGHT", 6, 0)
    slider.valueText:SetWidth(58)
    slider.valueText:SetJustifyH("RIGHT")
    AddTooltip(slider, label, tooltip)

    slider:SetScript("OnValueChanged", function(self, value)
        local rounded = math.floor((value / step) + 0.5) * step
        self.valueText:SetText(string.format("%g%s", rounded, suffix or ""))
        if refreshing then return end
        TinyThreatPlusDB[key] = rounded
        RefreshAddon()
    end)
    slider.Refresh = function()
        local value = tonumber(TinyThreatPlusDB[key]) or TTP.defaults[key] or minimum
        slider:SetValue(value)
        slider.valueText:SetText(string.format("%g%s", slider:GetValue(), suffix or ""))
    end
    RegisterControl(page, key, slider)
end

local function MakeChoice(page, label, key, choices, tooltip)
    local parent, y = NextRow(page, 36)
    MakeLabel(parent, y, label)

    local left = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    left:SetSize(24, 22)
    left:SetPoint("TOPLEFT", CONTROL_X, y + 4)
    left:SetText("<")
    local choice = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    choice:SetHeight(22)
    choice:SetPoint("LEFT", left, "RIGHT", 4, 0)
    local right = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    right:SetSize(24, 22)
    right:SetPoint("TOPRIGHT", -8, y + 4)
    choice:SetPoint("RIGHT", right, "LEFT", -4, 0)
    right:SetText(">")

    AddTooltip(left, label, tooltip)
    AddTooltip(choice, label, tooltip)
    AddTooltip(right, label, tooltip)

    local function FindIndex()
        for index, item in ipairs(choices) do
            if TinyThreatPlusDB[key] == item.value then return index end
        end
        return 1
    end
    local function SetIndex(index)
        if index < 1 then index = #choices elseif index > #choices then index = 1 end
        TinyThreatPlusDB[key] = choices[index].value
        choice:SetText(choices[index].label)
        RefreshAddon()
    end
    left:SetScript("OnClick", function() SetIndex(FindIndex() - 1) end)
    right:SetScript("OnClick", function() SetIndex(FindIndex() + 1) end)
    choice:SetScript("OnClick", function() SetIndex(FindIndex() + 1) end)
    choice.Refresh = function() choice:SetText(choices[FindIndex()].label) end
    RegisterControl(page, key, choice)
end

local function MakeColorPicker(page, label, key, tooltip)
    local parent, y = NextRow(page, 36)
    MakeLabel(parent, y, label)

    local swatch = CreateFrame("Button", nil, parent)
    swatch:SetSize(54, 22)
    swatch:EnableMouse(true)
    swatch:RegisterForClicks("LeftButtonUp")
    swatch:SetPoint("TOPLEFT", CONTROL_X, y + 3)
    swatch.texture = swatch:CreateTexture(nil, "ARTWORK")
    swatch:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    local border = swatch:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.75, 0.75, 0.75, 1)
    swatch.texture:SetPoint("TOPLEFT", 2, -2)
    swatch.texture:SetPoint("BOTTOMRIGHT", -2, 2)
    swatch.texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    AddTooltip(swatch, label, tooltip)

    local function GetColor()
        local color = TinyThreatPlusDB[key] or TTP.defaults[key] or { 1, 1, 1 }
        return color[1] or 1, color[2] or 1, color[3] or 1
    end
    local function ApplyColor(r, g, b)
        TinyThreatPlusDB[key] = { r, g, b }
        swatch.texture:SetVertexColor(r, g, b)
        RefreshAddon()
    end
    swatch:SetScript("OnClick", function()
        local oldR, oldG, oldB = GetColor()
        local function Changed()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            ApplyColor(r, g, b)
        end
        local function Cancelled(previous)
            if type(previous) == "table" then
                ApplyColor(previous.r or previous[1] or oldR, previous.g or previous[2] or oldG, previous.b or previous[3] or oldB)
            else
                ApplyColor(oldR, oldG, oldB)
            end
        end
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({ r=oldR, g=oldG, b=oldB, hasOpacity=false, swatchFunc=Changed, cancelFunc=Cancelled })
        else
            ColorPickerFrame.hasOpacity = false
            ColorPickerFrame.previousValues = { oldR, oldG, oldB }
            ColorPickerFrame.func = Changed
            ColorPickerFrame.cancelFunc = Cancelled
            ColorPickerFrame:SetColorRGB(oldR, oldG, oldB)
            ColorPickerFrame:Show()
        end
    end)
    swatch.Refresh = function()
        local r, g, b = GetColor()
        swatch.texture:SetVertexColor(r, g, b)
    end
    RegisterControl(page, key, swatch)
end

Section("GENERAL", "Threat Readouts")
MakeToggle("GENERAL", "Show Threat on Nameplates", "showNameplateThreat", "Shows threat information on hostile nameplates.")
MakeToggle("GENERAL", "Show Threat on Target Frame", "showTargetFrame", "Shows the threat readout on the target frame.")
MakeToggle("GENERAL", "Always Show Threat Readouts", "alwaysShowThreatBoxes", "Shows an idle threat readout before active threat information exists.")

Section("GENERAL", "Threat Behavior")
MakeToggle("GENERAL", "Use Role-Based Threat Colors", "roleBasedColors", "Colors threat state according to your assigned role.")

Section("THREAT", "Display")
MakeChoice("THREAT", "Threat Display", "displayMode", {
    { label="Value Difference", value="VALUE" },
    { label="Percentage", value="PERCENT" },
}, "Chooses exact threat difference or percentage display when available.")

if isForever then
    Section("THREAT", "Nameplate Threat Readout")
    MakeSlider("THREAT", "Width", "nativeThreatWidth", 20, 60, 2, " px", "Sets nameplate threat-readout width.")
    MakeSlider("THREAT", "Height", "nativeThreatHeight", 14, 40, 2, " px", "Sets nameplate threat-readout height.")
    MakeSlider("THREAT", "Font Size", "nativeThreatFontSize", 8, 16, 1, " px", "Sets nameplate threat font size.")
    MakeSlider("THREAT", "X Offset", "nativeThreatOffsetX", -10, 40, 1, " px", "Moves the nameplate threat readout horizontally.")
    MakeSlider("THREAT", "Y Offset", "nativeThreatOffsetY", -20, 20, 1, " px", "Moves the nameplate threat readout vertically.")

    Section("THREAT", "Target Frame Threat Readout")
    MakeSlider("THREAT", "Width", "targetThreatWidth", 28, 64, 2, " px", "Sets target-frame threat-readout width.")
    MakeSlider("THREAT", "Height", "targetThreatHeight", 16, 28, 2, " px", "Sets target-frame threat-readout height.")
    MakeSlider("THREAT", "Font Size", "targetThreatFontSize", 8, 16, 1, " px", "Sets target-frame threat font size.")
    MakeSlider("THREAT", "X Offset", "targetThreatOffsetX", -40, 40, 1, " px", "Moves the target-frame threat readout horizontally.")
    MakeSlider("THREAT", "Y Offset", "targetThreatOffsetY", -30, 40, 1, " px", "Moves the target-frame threat readout vertically.")
else
    Section("THREAT", "Target Frame Threat Readout")
end
MakeSlider("THREAT", "Scale", "targetThreatScale", 50, 150, 5, "%", "Scales the target-frame threat readout.")

if isForever then
    Section("NAMEPLATES", "Enemy Name")
    MakeChoice("NAMEPLATES", "Font", "nativeNameFont", {
        { label="Friz Quadrata", value="FRIZQT" },
        { label="Arial Narrow", value="ARIALN" },
    }, "Selects the font used by Blizzard's native enemy-name FontString.")
    MakeSlider("NAMEPLATES", "Font Size", "nativeNameFontSize", 8, 16, 1, " px", "Sets enemy-name font size above the health bar.")
    MakeChoice("NAMEPLATES", "Alignment", "nativeNameAlignment", {
        { label="Left", value="LEFT" }, { label="Center", value="CENTER" },
    }, "Aligns the enemy name above the health bar.")
    MakeChoice("NAMEPLATES", "Edge", "nativeNameOutline", {
        { label="Off", value="NONE" }, { label="Shadow", value="SHADOW" },
        { label="Thin Outline", value="OUTLINE" }, { label="Thick Outline", value="THICKOUTLINE" },
    }, "Selects the enemy-name edge treatment.")
    MakeColorPicker("NAMEPLATES", "Shadow Color", "nativeNameOutlineColor", "Sets the shadow color when Enemy Name Edge is Shadow.")
    MakeSlider("NAMEPLATES", "Shadow Opacity", "nativeNameShadowOpacity", 0, 100, 5, "%", "Controls shadow darkness when Shadow is selected.")
    MakeSlider("NAMEPLATES", "Shadow Offset", "nativeNameShadowOffset", 0, 3, 0.5, " px", "Controls shadow displacement when Shadow is selected.")

    Section("NAMEPLATES", "Health Text")
    MakeChoice("NAMEPLATES", "Font", "nativeHealthFont", {
        { label="Friz Quadrata", value="FRIZQT" },
        { label="Arial Narrow", value="ARIALN" },
    }, "Selects the font used by Blizzard's native health value and percentage.")
    MakeSlider("NAMEPLATES", "Font Size", "nativeHealthFontSize", 8, 14, 1, " px", "Sets health value and percentage font size.")
    MakeChoice("NAMEPLATES", "Edge", "nativeHealthOutline", {
        { label="Off", value="NONE" }, { label="Shadow", value="SHADOW" },
        { label="Thin Outline", value="OUTLINE" }, { label="Thick Outline", value="THICKOUTLINE" },
    }, "Selects the health-text edge treatment.")
    MakeColorPicker("NAMEPLATES", "Shadow Color", "nativeHealthOutlineColor", "Sets the shadow color when Health Text Edge is Shadow.")
    MakeSlider("NAMEPLATES", "Shadow Opacity", "nativeHealthShadowOpacity", 0, 100, 5, "%", "Controls shadow darkness when Shadow is selected.")
    MakeSlider("NAMEPLATES", "Shadow Offset", "nativeHealthShadowOffset", 0, 3, 0.5, " px", "Controls shadow displacement when Shadow is selected.")

    Section("NAMEPLATES", "Mob Level")
    MakeToggle("NAMEPLATES", "Show Mob Level", "showMobLevel", "Shows the difficulty-colored mob-level badge.")
    MakeSlider("NAMEPLATES", "Badge Size", "nativeLevelBadgeSize", 24, 48, 2, " px", "Sets mob-level badge size.")
    MakeSlider("NAMEPLATES", "Font Size", "nativeLevelFontSize", 8, 16, 1, " px", "Sets mob-level font size.")
    MakeSlider("NAMEPLATES", "X Offset", "nativeLevelOffsetX", -30, 10, 1, " px", "Moves the mob-level badge horizontally.")
    MakeSlider("NAMEPLATES", "Y Offset", "nativeLevelOffsetY", -20, 20, 1, " px", "Moves the mob-level badge vertically.")

    Section("HIGHLIGHTS", "Current Target")
    MakeToggle("HIGHLIGHTS", "Highlight Current Target", "showTargetHighlight", "Uses Blizzard's selected-target border for the current target.")
    MakeColorPicker("HIGHLIGHTS", "Color", "targetHighlightColor", "Tints Blizzard's selected-target border.")
    MakeSlider("HIGHLIGHTS", "Opacity", "targetHighlightOpacity", 10, 100, 5, "%", "Sets current-target highlight opacity.")

    Section("HIGHLIGHTS", "Target Priority")
    MakeToggle("HIGHLIGHTS", "Enable Target Priority", "showPriorityMarker", "Highlights one enemy that deserves attention in multi-target combat.")
    MakeToggle("HIGHLIGHTS", "Enable Target Priority While Solo", "priorityWhileSolo", "Allows priority logic while solo with an active pet.")
    MakeSlider("HIGHLIGHTS", "Threat Threshold", "priorityThreatThreshold", 0, 100, 5, "%", "Sets the threat safety gate used by Target Priority.")
    MakeColorPicker("HIGHLIGHTS", "Color", "priorityMarkerColor", "Tints the native-style priority glow.")
    MakeSlider("HIGHLIGHTS", "Opacity", "priorityMarkerOpacity", 10, 100, 5, "%", "Sets priority glow opacity.")
end

Section("GROUP", "Threat Leader")
MakeToggle("GROUP", "Show Threat Leader", "showThreatLeader", "Shows the player or pet currently leading threat when available.")
MakeToggle("GROUP", "Show Threat Leader Role", "showThreatLeaderRole", "Shows the threat leader's assigned Tank, Healer, or Damage role.")
if not isForever then
    MakeToggle("GROUP", "Show Threat Leader Class Icon", "showThreatLeaderClassIcon", "Shows the threat leader's class or pet icon on the target frame.")
    Section("GROUP", "Target Counters")
    MakeToggle("GROUP", "Show Nameplate Target Counter", "showTargetCounter", "Shows how many party or raid members are targeting each hostile nameplate.")
    MakeToggle("GROUP", "Show Target Frame Target Counter", "showTargetFrameCounter", "Shows how many party or raid members are targeting your current hostile target.")
else
    Section("GROUP", "Target Counters", "Group target counts are unavailable on Forever due to protected unit identity.")
end

-- Size the scroll child to its actual controls, rather than clipping long
-- pages or leaving empty scroll space beneath short pages.
for _, page in pairs(pages) do
    page.content:SetHeight(-page.nextY + 12)
end

local function CopyDefault(key)
    local value = TTP.defaults[key]
    if type(value) == "table" then
        TinyThreatPlusDB[key] = {}
        for index, item in pairs(value) do TinyThreatPlusDB[key][index] = item end
    else
        TinyThreatPlusDB[key] = value
    end
end

local function ResetActivePage()
    EnsureCore()
    for _, key in ipairs(pages[activePage].keys) do
        CopyDefault(key)
    end
    RefreshAddon()
end

local function RefreshControls()
    EnsureCore()
    refreshing = true
    for _, control in ipairs(controls) do
        if control.Refresh then control.Refresh() end
    end
    refreshing = false
end

reset:SetScript("OnClick", function()
    ResetActivePage()
    RefreshControls()
end)

panel:SetScript("OnShow", function()
    RefreshControls()
    LayoutTabs()
    if not pages[activePage] then activePage = "GENERAL" end
    SetPage(activePage)
end)

SetPage("GENERAL")

if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, PANEL_NAME)
    category.ID = PANEL_NAME
    Settings.RegisterAddOnCategory(category)
elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
end

SLASH_TINYTHREATPLUSOPTIONS1 = "/ttpoptions"
SlashCmdList.TINYTHREATPLUSOPTIONS = function()
    if Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(PANEL_NAME)
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
    else
        print("TinyThreatPlus: unable to open the options panel on this client.")
    end
end

