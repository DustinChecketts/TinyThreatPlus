local TTP = _G.TinyThreatPlus or select(2, ...)
if not TTP then return end

-- TinyThreatPlus nameplate presentation
--
-- Forever keeps Blizzard's native plate geometry and visibility. TinyThreatPlus
-- only normalizes native text and adds threat, level, target-counter, target
-- highlight, priority, and group-threat information. Legacy clients retain the
-- established compact threat-box augmentation.
--
-- Threat calculation remains in TinyThreatPlus.lua. This file is presentation only.

local BASE_WIDTH = 172
local BASE_BAR_HEIGHT = 20
local BAR_GAP = 3
local CAST_HEIGHT = 10

local function PixelSize(frame, width, height)
    if PixelUtil and PixelUtil.SetSize then
        PixelUtil.SetSize(frame, width, height)
    else
        frame:SetSize(width, height)
    end
end

local function PixelPoint(frame, point, relativeTo, relativePoint, x, y)
    if PixelUtil and PixelUtil.SetPoint then
        PixelUtil.SetPoint(frame, point, relativeTo, relativePoint, x, y)
    else
        frame:SetPoint(point, relativeTo, relativePoint, x, y)
    end
end

local function IsAccessible(value)
    return value ~= nil
        and not TTP.Compat.IsSecretValue(value)
        and TTP.Compat.CanAccessValue(value)
end

function TTP.GetNameplateHealthBar(nameplate)
    local unitFrame = nameplate and nameplate.UnitFrame
    if not unitFrame then return nil end
    local container = unitFrame.HealthBarsContainer
    if container and container.healthBar then return container.healthBar end
    return unitFrame.healthBar or unitFrame.HealthBar
end

local function GetNativeCastBar(nameplate)
    local unitFrame = nameplate and nameplate.UnitFrame
    if not unitFrame then return nil end
    local container = unitFrame.CastBarsContainer
    if container then
        return container.castBar or container.CastBar
    end
    return unitFrame.castBar or unitFrame.CastBar
end
local function CreateLevelBadge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetFrameLevel(parent:GetFrameLevel() + 5)

    badge.art = badge:CreateTexture(nil, "ARTWORK")
    badge.art:SetAllPoints()
    badge.art:SetAtlas("UI-HUD-UnitFrame-SmallCircle", false)
    badge.art:SetIgnoreParentAlpha(true)

    badge.text = badge:CreateFontString(nil, "OVERLAY", "GameNormalNumberFont")
    badge.text:SetAllPoints()
    badge.text:SetJustifyH("CENTER")
    badge.text:SetJustifyV("MIDDLE")
    badge.text:SetFont(STANDARD_TEXT_FONT, 8, "")
    badge.text:SetTextColor(1, 1, 1)

    return badge
end
local function UpdateLevel(plate, unit)
    if not TinyThreatPlusDB.showMobLevel then
        plate.level:Hide()
        return
    end

    local level = UnitEffectiveLevel and UnitEffectiveLevel(unit) or UnitLevel(unit)
    if not IsAccessible(level) or type(level) ~= "number" or level == 0 then
        plate.level:Hide()
        return
    end

    plate.level.text:SetText(level < 0 and "??" or tostring(level))

    -- Forever's GetCreatureDifficultyColor can classify XP-bearing mobs as
    -- gray (confirmed: level 46 player / level 37 creature). Prefer the
    -- Classic XP gray threshold for readable levels, while retaining the
    -- native API as fallback if player level cannot be read.
    local playerLevel = UnitEffectiveLevel and UnitEffectiveLevel("player") or UnitLevel("player")
    if level < 0 then
        plate.level.text:SetTextColor(1, 0.1, 0.1)
    elseif IsAccessible(playerLevel) and type(playerLevel) == "number" then
        local difference = level - playerLevel
        local greyLevel
        if playerLevel <= 5 then
            greyLevel = 0
        elseif playerLevel <= 39 then
            greyLevel = playerLevel - math.floor(playerLevel / 10) - 5
        else
            -- Match MobXPPlus Experience.Grey through Forever's level cap.
            greyLevel = playerLevel - 1 - math.floor(playerLevel / 5)
        end

        if level <= greyLevel then
            plate.level.text:SetTextColor(0.5, 0.5, 0.5)
        elseif difference >= 5 then
            plate.level.text:SetTextColor(1, 0.1, 0.1)
        elseif difference >= 3 then
            plate.level.text:SetTextColor(1, 0.5, 0.25)
        elseif difference >= -2 then
            plate.level.text:SetTextColor(1, 1, 0)
        else
            plate.level.text:SetTextColor(0.25, 0.75, 0.25)
        end
    elseif type(GetCreatureDifficultyColor) == "function" then
        local color = GetCreatureDifficultyColor(level)
        if color and IsAccessible(color.r) and IsAccessible(color.g)
            and IsAccessible(color.b)
        then
            plate.level.text:SetTextColor(color.r, color.g, color.b)
        else
            plate.level.text:SetTextColor(1, 1, 1)
        end
    else
        plate.level.text:SetTextColor(1, 1, 1)
    end

    plate.level:Show()
end
-- Read-only, on-demand comparison of Blizzard and addon level colors.
function TTP.PrintLevelColorDiagnostic()
    if not TTP.Compat.IsForever() then
        print("TTP level diagnostic: Forever only.")
        return
    end

    local function SafeLevel(unit, effective)
        local getter = effective and UnitEffectiveLevel or UnitLevel
        if type(getter) ~= "function" then return "unavailable" end
        local ok, value = pcall(getter, unit)
        if not ok or not IsAccessible(value) then return "protected" end
        return tostring(value)
    end

    local function RGB(r, g, b)
        if not IsAccessible(r) or not IsAccessible(g) or not IsAccessible(b) then
            return "protected/unavailable"
        end
        return string.format("%.3f, %.3f, %.3f", r, g, b)
    end

    print("TTP level colors | player:", SafeLevel("player", false),
        "effective:", SafeLevel("player", true),
        "| target:", SafeLevel("target", false),
        "effective:", SafeLevel("target", true))

    local level = UnitEffectiveLevel and UnitEffectiveLevel("target") or UnitLevel("target")
    local playerLevel = UnitEffectiveLevel and UnitEffectiveLevel("player") or UnitLevel("player")
    if not IsAccessible(level) or not IsAccessible(playerLevel)
        or type(level) ~= "number" or type(playerLevel) ~= "number"
    then
        print("TTP level colors: level values unavailable/protected.")
        return
    end

    local grey
    if playerLevel <= 5 then grey = 0
    elseif playerLevel <= 39 then grey = playerLevel - math.floor(playerLevel / 10) - 5
    elseif playerLevel <= 59 then grey = playerLevel - math.floor(playerLevel / 5) - 1
    else grey = playerLevel - 9 end
    local diff = level - playerLevel
    local fallback = level <= grey and "gray"
        or (diff >= 5 and "red")
        or (diff >= 3 and "orange")
        or (diff >= -2 and "yellow")
        or "green"
    print("TTP level colors | fallback:", fallback, "| gray cutoff:", grey)

    if type(GetCreatureDifficultyColor) == "function" then
        local ok, color = pcall(GetCreatureDifficultyColor, level)
        if ok and color then
            print("TTP level colors | native RGB:", RGB(color.r, color.g, color.b))
        else
            print("TTP level colors | native: failed/unavailable")
        end
    else
        print("TTP level colors | native API missing")
    end

    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit
        and C_NamePlate.GetNamePlateForUnit("target")
    local overlay = plate and plate.TinyThreatPlusNativeEnhancement
    local font = overlay and overlay.level and overlay.level.text
    if font then
        local ok, r, g, b = pcall(font.GetTextColor, font)
        print("TTP level colors | applied RGB:",
            ok and RGB(r, g, b) or "protected/unavailable")
    else
        print("TTP level colors | target nameplate not visible")
    end
end

local function CreateNativeEnhancement(nameplate)
    if nameplate.TinyThreatPlusNativeEnhancement then
        return nameplate.TinyThreatPlusNativeEnhancement
    end

    local unitFrame = nameplate.UnitFrame
    local overlay = CreateFrame("Frame", nil, nameplate)
    overlay:SetFrameStrata(nameplate:GetFrameStrata())
    overlay:SetFrameLevel((unitFrame and unitFrame:GetFrameLevel() or 1) + 20)

    -- Native mode keeps Blizzard's health/name presentation, replaces its
    -- redundant level readout with our HD level badge on the left, and turns
    -- the native right-side level box into the TinyThreatPlus threat box.
    overlay.level = CreateLevelBadge(overlay)


    overlay.threatBadge = CreateFrame("Frame", nil, overlay)
    overlay.threatBadge:SetFrameLevel(overlay:GetFrameLevel() + 5)
    overlay.threatBadge.art = overlay.threatBadge:CreateTexture(nil, "ARTWORK")
    overlay.threatBadge.art:SetAllPoints()
    overlay.threatBadge.art:SetAtlas("UI-HUD-Nameplates-LevelIndicator", false)
    overlay.threatBadge.art:SetIgnoreParentAlpha(true)

    overlay.threat = overlay.threatBadge:CreateFontString(nil, "OVERLAY", "GameNormalNumberFont")
    overlay.threat:SetJustifyH("CENTER")
    overlay.threat:SetJustifyV("MIDDLE")
    overlay.threat:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")

    overlay.counterRing = overlay:CreateTexture(nil, "OVERLAY")
    overlay.counterRing:SetSize(18, 18)
    overlay.counterRing:SetAtlas("PetJournal-LevelBubble")
    overlay.counterRing:Hide()
    overlay.counterText = overlay:CreateFontString(nil, "OVERLAY", "GameNormalNumberFont")
    overlay.counterText:SetSize(18, 18)
    overlay.counterText:SetJustifyH("CENTER")
    overlay.counterText:SetJustifyV("MIDDLE")
    overlay.counterText:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    overlay.counterText:SetTextColor(1, 1, 1)
    overlay.counterText:Hide()

    -- Reuse the native selected-border artwork, independently of Blizzard's
    -- target-only visibility. This adds no replacement health-bar geometry.
    overlay.priority = overlay:CreateTexture(nil, "ARTWORK")
    overlay.priority:Hide()

    -- Group threat leader belongs with the mob it describes, not the target
    -- frame. Keep this deliberately compact beneath the native health bar.
    overlay.leader = CreateFrame("Frame", nil, overlay)
    overlay.leader:SetSize(150, 16)
    overlay.leader.icon = overlay.leader:CreateTexture(nil, "ARTWORK")
    overlay.leader.icon:SetSize(14, 14)
    overlay.leader.icon:SetPoint("LEFT", overlay.leader, "LEFT", 0, 0)
    overlay.leader.roleIcon = overlay.leader:CreateTexture(nil, "ARTWORK")
    overlay.leader.roleIcon:SetSize(14, 14)
    overlay.leader.name = overlay.leader:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    overlay.leader.name:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    overlay.leader.name:SetJustifyH(TinyThreatPlusDB.nativeNameAlignment == "CENTER" and "CENTER" or "LEFT")
    overlay.leader:Hide()
    overlay:Hide()

    nameplate.TinyThreatPlusNativeEnhancement = overlay
    return overlay
end

-- Keep Blizzard's marker frame in place; relocate only its texture.
local function LayoutNativeRaidMarker(overlay, unitFrame, useBadge)
    local mark = unitFrame and unitFrame.RaidTargetFrame
    if not IsAccessible(mark) or not mark then return end
    local icon = mark.RaidTargetIcon
    if not IsAccessible(icon) or not icon then return end
    if InCombatLockdown() and mark.IsProtected and mark:IsProtected() then return end

    if useBadge then
        if overlay.movedRaidMarker == icon then return end
        icon:ClearAllPoints()
        icon:SetPoint("RIGHT", overlay.level, "LEFT", -1, 0)
        icon:SetSize(22, 22)
        overlay.movedRaidMarker = icon
    elseif overlay.movedRaidMarker == icon then
        icon:ClearAllPoints()
        icon:SetAllPoints(mark)
        overlay.movedRaidMarker = nil
    end
end

local function ResetNativeEnhancement(nameplate)
    local overlay = nameplate and nameplate.TinyThreatPlusNativeEnhancement
    if not overlay then return end
    local unitFrame = nameplate.UnitFrame
    local healthBar = TTP.GetNameplateHealthBar(nameplate)
    LayoutNativeRaidMarker(overlay, unitFrame, false)
    if unitFrame and unitFrame.selectionHighlight then
        unitFrame.selectionHighlight:SetDesaturated(false)
        unitFrame.selectionHighlight:SetVertexColor(1, 1, 1, 1)
        unitFrame.selectionHighlight:SetAlpha(1)
    end
    if healthBar and healthBar.selectedBorder then
        healthBar.selectedBorder:SetDesaturated(false)
        healthBar.selectedBorder:SetVertexColor(1, 1, 1, 1)
        healthBar.selectedBorder:SetAlpha(1)
    end
    overlay:Hide()
    overlay.level:Hide()
    overlay.threatBadge:Hide()
    overlay.threat:SetText("")
    overlay.counterRing:Hide()
    overlay.counterText:Hide()
    if overlay.priority then overlay.priority:Hide() end
    overlay.prioritySource = nil
    overlay.stableThreatState = nil
    overlay.textLayoutKey = nil
    overlay.geometryKey = nil
    overlay.auraLayoutKey = nil
    local resetHealth = TTP.GetNameplateHealthBar(nameplate)
    if resetHealth then resetHealth.TinyThreatPlusUnit = nil end
    if overlay.TinyThreatPlusHiddenNativeLevel
        and overlay.TinyThreatPlusHiddenNativeLevel.Show
    then
        overlay.TinyThreatPlusHiddenNativeLevel:Show()
        overlay.TinyThreatPlusHiddenNativeLevel = nil
    end
end

local NATIVE_FONTS = {
    FRIZQT = "Fonts\\FRIZQT__.TTF",
    ARIALN = "Fonts\\ARIALN.TTF",
}

local function GetNativeFont(key)
    return NATIVE_FONTS[key] or STANDARD_TEXT_FONT
end

-- Forever font strings inherit native nameplate scaling. Preserve modern
-- rendering without applying a second scale multiplier.
local function SetForeverFont(fontString, path, size, flags)
    flags = flags == "" and "SLUG" or flags .. ", SLUG"
    local currentPath, currentSize, currentFlags = fontString:GetFont()
    if IsAccessible(currentPath) and IsAccessible(currentSize) and IsAccessible(currentFlags)
        and currentPath == path and currentSize == size and currentFlags == flags then
        return
    end
    fontString:SetFont(path, size, flags)
end

local function ApplyNativeTextTreatment(fontString, fontPath, size, treatment, color, opacity, offset)
    if not fontString then return end
    local flag = ""
    if treatment == "OUTLINE" then
        flag = "OUTLINE"
    elseif treatment == "THICKOUTLINE" then
        flag = "THICKOUTLINE"
    end
    SetForeverFont(fontString, fontPath or STANDARD_TEXT_FONT, size, flag)

    local c = color or { 0, 0, 0 }
    if treatment == "SHADOW" then
        local alpha = math.max(0, math.min(100, tonumber(opacity) or 50)) / 100
        local distance = math.max(0, math.min(3, tonumber(offset) or 1))
        local r, g, b, a = fontString:GetShadowColor()
        if not IsAccessible(r) or not IsAccessible(g) or not IsAccessible(b) or not IsAccessible(a)
            or r ~= (c[1] or 0) or g ~= (c[2] or 0) or b ~= (c[3] or 0) or math.abs(a - alpha) > 0.01 then
            fontString:SetShadowColor(c[1] or 0, c[2] or 0, c[3] or 0, alpha)
        end
        local x, y = fontString:GetShadowOffset()
        if not IsAccessible(x) or not IsAccessible(y) or x ~= distance or y ~= -distance then
            fontString:SetShadowOffset(distance, -distance)
        end
    else
        -- WoW's native OUTLINE flags have a fixed outline color. Clear our
        -- custom shadow so the selected treatment is visually unambiguous.
        fontString:SetShadowColor(0, 0, 0, 0)
        fontString:SetShadowOffset(0, 0)
    end
end

local function LayoutNativeText(healthBar, unitFrame, layout)
    if not healthBar then return end

    local nameSize = math.max(8, math.min(16,
        tonumber(TinyThreatPlusDB.nativeNameFontSize) or 10))
    local nameTreatment = TinyThreatPlusDB.nativeNameOutline or "SHADOW"
    local nameFont = GetNativeFont(TinyThreatPlusDB.nativeNameFont)
    local nameColor = TinyThreatPlusDB.nativeNameOutlineColor or { 0, 0, 0 }

    local name = unitFrame.name or healthBar.unitNameFontString
    if name then
        if layout then
            name:ClearAllPoints()
            PixelPoint(name, "BOTTOMLEFT", healthBar, "TOPLEFT", 0, 2)
            PixelPoint(name, "BOTTOMRIGHT", healthBar, "TOPRIGHT", 0, 2)
            name:SetJustifyV("BOTTOM")
        end
        local alignment = TinyThreatPlusDB.nativeNameAlignment == "CENTER" and "CENTER" or "LEFT"
        local current = name:GetJustifyH()
        if IsAccessible(current) and current ~= alignment then name:SetJustifyH(alignment) end
        ApplyNativeTextTreatment(name, nameFont, nameSize, nameTreatment, nameColor, TinyThreatPlusDB.nativeNameShadowOpacity, TinyThreatPlusDB.nativeNameShadowOffset)
    end

    local healthFontSize = math.max(8, math.min(14,
        tonumber(TinyThreatPlusDB.nativeHealthFontSize) or 9))
    local healthTreatment = TinyThreatPlusDB.nativeHealthOutline or "SHADOW"
    local healthFont = GetNativeFont(TinyThreatPlusDB.nativeHealthFont)
    local healthColor = TinyThreatPlusDB.nativeHealthOutlineColor or { 0, 0, 0 }

    -- Blizzard chooses which health string is visible. Style every supported
    -- presentation without changing visibility or the native primary anchor.
    if healthBar.TextString then
        ApplyNativeTextTreatment(healthBar.TextString, healthFont, healthFontSize, healthTreatment,
            healthColor, TinyThreatPlusDB.nativeHealthShadowOpacity, TinyThreatPlusDB.nativeHealthShadowOffset)
    end
    if healthBar.LeftText then
        if layout then
            healthBar.LeftText:ClearAllPoints()
            PixelPoint(healthBar.LeftText, "LEFT", healthBar, "LEFT", 4, 0)
            healthBar.LeftText:SetJustifyH("LEFT")
        end
        ApplyNativeTextTreatment(healthBar.LeftText, healthFont, healthFontSize, healthTreatment, healthColor, TinyThreatPlusDB.nativeHealthShadowOpacity, TinyThreatPlusDB.nativeHealthShadowOffset)
    end

    if healthBar.RightText then
        if layout then
            healthBar.RightText:ClearAllPoints()
            PixelPoint(healthBar.RightText, "RIGHT", healthBar, "RIGHT", -4, 0)
            healthBar.RightText:SetJustifyH("RIGHT")
        end
        ApplyNativeTextTreatment(healthBar.RightText, healthFont, healthFontSize, healthTreatment, healthColor, TinyThreatPlusDB.nativeHealthShadowOpacity, TinyThreatPlusDB.nativeHealthShadowOffset)
    end


end

-- Keep reaction and tap eligibility separate from attackability. A neutral
-- creature may be attackable without being aggressive, and a denied tap must
-- never be masked by threat coloring.
local function CanOverrideForeverReactionColor(unit)
    if UnitIsTapDenied then
        local denied = TTP.Compat.GetAccessibleValue(UnitIsTapDenied(unit))
        if denied == true or denied == nil then return false end
    end
    if not UnitReaction then return false end
    local reaction = TTP.Compat.GetAccessibleValue(UnitReaction(unit, "player"))
    if type(reaction) ~= "number" or reaction > 4 then return false end
    if reaction <= 2 then return true end

    -- Neutral/unfriendly mobs become threat-color eligible only when our
    -- existing engagement-filtered threat data confirms participation.
    local data = TTP.GetThreatData(unit)
    return data ~= nil and data.hasThreatData == true
end

local function GetForeverBaseHealthColor(unit)
    -- Preserve the unit's actual reaction/tap language whenever TinyThreatPlus
    -- is not actively communicating threat. Do not use the bar's current color
    -- as identity: Blizzard can already have threat-tinted a recycled plate.
    if UnitIsTapDenied then
        local tapped = TTP.Compat.GetAccessibleValue(UnitIsTapDenied(unit))
        if tapped == true then
            return 0.9, 0.9, 0.9
        end
    end

    -- UnitReaction is the stable source for NPC disposition. In particular,
    -- reaction 3 is unfriendly (orange), while reaction 4 is neutral (yellow).
    -- Neither should inherit hostile red from another presentation layer.
    if UnitReaction then
        local reaction = TTP.Compat.GetAccessibleValue(UnitReaction(unit, "player"))
        if type(reaction) == "number" then
            if reaction >= 5 then return 0.10, 0.80, 0.10 end -- friendly
            if reaction == 4 then return 1.00, 1.00, 0.00 end -- neutral
            if reaction == 3 then return 1.00, 0.50, 0.00 end -- unfriendly
            return 0.80, 0.10, 0.10                         -- hostile
        end
    end

    -- Fall back to Blizzard's selection palette if reaction is unavailable.
    if UnitSelectionColor then
        local r, g, b = UnitSelectionColor(unit, true)
        if IsAccessible(r) and IsAccessible(g) and IsAccessible(b) then
            return r, g, b
        end
    end

    return nil
end

local function GetForeverThreatBaseColor(unit)
    local r, g, b = GetForeverBaseHealthColor(unit)
    -- Engaged neutral/unfriendly enemies use the hostile threat palette,
    -- not their idle yellow/orange disposition palette.
    if UnitReaction then
        local reaction = TTP.Compat.GetAccessibleValue(UnitReaction(unit, "player"))
        if reaction == 3 or reaction == 4 then return 0.80, 0.10, 0.10 end
    end
    return r, g, b
end

local function GetNativeThreatBarColor(healthBar, state, unit)
    -- Threat colors are based on the unit's current Blizzard relationship
    -- color, never a stale color cached on a recycled nameplate frame.
    local r, g, b = GetForeverThreatBaseColor(unit)
    if r then
        healthBar.TinyThreatPlusNativeColor = { r, g, b }
    elseif not healthBar.TinyThreatPlusNativeColor then
        healthBar.TinyThreatPlusNativeColor = { 0.72, 0.10, 0.10 }
    end
    local n = healthBar.TinyThreatPlusNativeColor
    local hi = math.max(n[1], n[2], n[3])
    local lo = math.min(n[1], n[2], n[3])
    if state == "good" then return lo, hi, lo end
    if state == "warn" then return hi, hi * 0.78, lo end
    return n[1], n[2], n[3]
end

local function GetStableThreatState(unit, data)
    local r, g, b = TTP.GetThreatColor(unit, data)
    if g > r and g > b then return "good" end
    if r > 0.7 and g > 0.45 then return "warn" end
    return "bad"
end

local function ApplyForeverProtectedThreatText(fontString, unit)
    -- Forever can protect nameplate threat percentages while still allowing
    -- them to flow directly into a FontString. Do not inspect, compare,
    -- round, or stringify the protected value in Lua; SetFormattedText is the
    -- presentation sink. This mirrors the proven Forever threat-meter pattern.
    if not TTP.Compat.IsForever() or not fontString or not fontString.SetFormattedText then
        return false
    end

    local _, _, scaledPercent, _, threatValue = UnitDetailedThreatSituation("player", unit)

    -- A protected threatValue is the player's absolute raw threat on this
    -- mob, not TinyThreatPlus' signed lead over the next player. Showing it in
    -- VALUE mode made numbers such as 443/283/50 look like lead values when
    -- they were not. Until Forever exposes a secret-safe way to subtract the
    -- highest competing source, only use protected data for percentage mode.
    if TinyThreatPlusDB.displayMode == "VALUE" then
        return false
    end

    if not TTP.Compat.IsSecretValue(scaledPercent) then return false end
    fontString:SetFormattedText("%.0f%%", scaledPercent)
    return true
end

local function ApplyForeverProtectedThreatColor(healthBar, unit)
    -- Forever protects off-target threat ownership, but the isTanking boolean
    -- can flow directly through Blizzard's secret-safe color fold.
    if not TTP.Compat.IsForever()
        or not C_CurveUtil or not C_CurveUtil.EvaluateColorValueFromBoolean
    then return false end

    if not CanOverrideForeverReactionColor(unit) then return false end

    local isTanking = UnitDetailedThreatSituation("player", unit)
    if not TTP.Compat.IsSecretValue(isTanking) then return false end

    local nr, ng, nb = GetForeverThreatBaseColor(unit)
    local native
    if nr then
        native = { nr, ng, nb }
        healthBar.TinyThreatPlusNativeColor = native
    else
        native = healthBar.TinyThreatPlusNativeColor
        if not native then return false end
    end

    local hi = math.max(native[1], native[2], native[3])
    local lo = math.min(native[1], native[2], native[3])
    local goodR, goodG, goodB = lo, hi, lo
    local badR, badG, badB = native[1], native[2], native[3]
    local tank = TTP.PlayerIsTank()

    local r = C_CurveUtil.EvaluateColorValueFromBoolean(isTanking,
        tank and goodR or badR, tank and badR or goodR)
    local g = C_CurveUtil.EvaluateColorValueFromBoolean(isTanking,
        tank and goodG or badG, tank and badG or goodG)
    local b = C_CurveUtil.EvaluateColorValueFromBoolean(isTanking,
        tank and goodB or badB, tank and badB or goodB)

    TTP.applyingHealthColor = true
    healthBar:SetStatusBarColor(r, g, b)
    TTP.applyingHealthColor = false
    return true
end

local function ApplyForeverThreatColor(healthBar, unit, data)
    if not healthBar or not healthBar.SetStatusBarColor then return end
    if not TinyThreatPlusDB.roleBasedColors or not data or not data.hasThreatData
        or not CanOverrideForeverReactionColor(unit) then return end

    local state = GetStableThreatState(unit, data)
    local r, g, b = GetNativeThreatBarColor(healthBar, state, unit)
    TTP.applyingHealthColor = true
    healthBar:SetStatusBarColor(r, g, b)
    TTP.applyingHealthColor = false
end

local function HookForeverHealthBarColor(healthBar)
    if not healthBar or healthBar.TinyThreatPlusForeverColorHooked then return end
    healthBar.TinyThreatPlusForeverColorHooked = true

    -- Mirror the mature Anniversary implementation: whenever Blizzard
    -- restores/recolors its native bar, immediately reapply the current threat
    -- state instead of racing it from our update loop.
    hooksecurefunc(healthBar, "SetStatusBarColor", function(bar)
        if TTP.applyingHealthColor then return end
        local unit = bar.TinyThreatPlusUnit
        if not unit or not UnitExists(unit) then return end
        local plate = C_NamePlate.GetNamePlateForUnit(unit)
        if not plate or TTP.GetNameplateHealthBar(plate) ~= bar then
            bar.TinyThreatPlusUnit = nil
            return
        end
        local data = TTP.GetThreatData(unit)
        if not CanOverrideForeverReactionColor(unit) then
            local r, g, b = GetForeverBaseHealthColor(unit)
            if r then
                TTP.applyingHealthColor = true
                bar:SetStatusBarColor(r, g, b)
                TTP.applyingHealthColor = false
            end
            return
        end
        if not TinyThreatPlusDB.roleBasedColors then return end
        if ApplyForeverProtectedThreatColor(bar, unit) then return end
        if data and data.hasThreatData then ApplyForeverThreatColor(bar, unit, data) end
    end)
end

-- Blizzard_NamePlates.xml uses UI-HUD-Nameplates-Selected for selectedBorder.
-- Prefer the live atlas if it is readable, so other native plate styles can
-- supply their own art. Never read the native texture's dimensions or points.
local function UpdatePriorityHighlight(overlay, healthBar, isPriority, isTarget, color, alpha)
    local priority = overlay.priority
    local source = healthBar.selectedBorder
    if not isPriority or not source then
        priority:Hide()
        overlay.prioritySource = nil
        return
    end

    local atlas = "UI-HUD-Nameplates-Selected"
    if source.GetAtlas then
        local ok, liveAtlas = pcall(source.GetAtlas, source)
        if ok and IsAccessible(liveAtlas) and type(liveAtlas) == "string" and liveAtlas ~= "" then
            atlas = liveAtlas
        end
    end
    if overlay.priorityAtlas ~= atlas then
        priority:SetAtlas(atlas, false)
        priority:SetDesaturated(true)
        overlay.priorityAtlas = atlas
    end

    -- Follow the native border's live anchors, including scale/style changes.
    -- When both indicators apply, expand the blue copy just enough to leave
    -- the white current-target border visible inside it.
    local padding = isTarget and 4 or 0
    if overlay.prioritySource ~= source or overlay.priorityPadding ~= padding then
        priority:ClearAllPoints()
        local ok = pcall(function()
            priority:SetPoint("TOPLEFT", source, "TOPLEFT", -padding, padding)
            priority:SetPoint("BOTTOMRIGHT", source, "BOTTOMRIGHT", padding, -padding)
        end)
        if not ok then
            -- Some client builds restrict anchoring directly to native art.
            -- Keep the same atlas and anchor to the exposed health bar instead.
            priority:ClearAllPoints()
            local inset = padding + 3
            ok = pcall(function()
                priority:SetPoint("TOPLEFT", healthBar, "TOPLEFT", -inset, inset)
                priority:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT", inset, -inset)
            end)
        end
        overlay.prioritySource = source
        overlay.priorityPadding = padding
        overlay.priorityAnchored = ok
    end
    if not overlay.priorityAnchored then
        priority:Hide()
        return
    end
    priority:SetVertexColor(color[1] or 0, color[2] or 0.0627451, color[3] or 0.3960784, 1)
    priority:SetAlpha(alpha)
    priority:Show()
end

local function UpdateNativeEnhancement(unit, nameplate)
    if not TTP.IsHostileNPC(unit) then
        ResetNativeEnhancement(nameplate)
        return
    end

    -- Native presentation is additive: Blizzard owns the base plate.

    local healthBar = TTP.GetNameplateHealthBar(nameplate)
    local unitFrame = nameplate.UnitFrame
    if not healthBar or not unitFrame then
        ResetNativeEnhancement(nameplate)
        return
    end


    -- Both indicators use Blizzard's selected-border artwork. Keep current
    -- target visibility native and render priority independently.
    local isCurrentTarget = TTP.Compat.GetAccessibleValue(UnitIsUnit(unit, "target")) == true
    local isPriority = TinyThreatPlusDB.showPriorityMarker
        and TTP.priorityUnit
        and TTP.Compat.GetAccessibleValue(UnitIsUnit(unit, TTP.priorityUnit)) == true

    local highlightColor = TinyThreatPlusDB.targetHighlightColor
        or TTP.defaults.targetHighlightColor
        or { 1, 1, 1 }
    local highlightAlpha = math.max(0.10, math.min(1.00,
        (tonumber(TinyThreatPlusDB.targetHighlightOpacity) or 100) / 100))
    local priorityColor = TinyThreatPlusDB.priorityMarkerColor
        or TTP.defaults.priorityMarkerColor
        or { 0, 0.0627451, 0.3960784 }
    local priorityAlpha = math.max(0.10, math.min(1.00,
        (tonumber(TinyThreatPlusDB.priorityMarkerOpacity) or 100) / 100))

    local borderR, borderG, borderB, borderA = 1, 1, 1, 0
    if isCurrentTarget and TinyThreatPlusDB.showTargetHighlight then
        borderR, borderG, borderB, borderA =
            highlightColor[1] or 1,
            highlightColor[2] or 1,
            highlightColor[3] or 1,
            highlightAlpha
    end

    -- Keep Blizzard's selectedBorder exclusively for current-target feedback.
    -- A separate copy of the native artwork indicates priority.
    if unitFrame.selectionHighlight then
        unitFrame.selectionHighlight:SetAlpha(0)
    end
    if healthBar.selectedBorder then
        healthBar.selectedBorder:SetDesaturated(true)
        healthBar.selectedBorder:SetVertexColor(borderR, borderG, borderB, 1)
        healthBar.selectedBorder:SetAlpha(borderA)
    end

    local overlay = CreateNativeEnhancement(nameplate)
    local db = TinyThreatPlusDB
    local nameColor = db.nativeNameOutlineColor or {}
    local healthColor = db.nativeHealthOutlineColor or {}
    local textKey = table.concat({
        tostring(db.nativeNameFont), tostring(db.nativeNameFontSize), tostring(db.nativeNameOutline),
        tostring(db.nativeNameAlignment), tostring(db.nativeNameShadowOpacity), tostring(db.nativeNameShadowOffset),
        tostring(db.nativeHealthShadowOpacity), tostring(db.nativeHealthShadowOffset),
        tostring(nameColor[1]), tostring(nameColor[2]), tostring(nameColor[3]),
        tostring(db.nativeHealthFont), tostring(db.nativeHealthFontSize), tostring(db.nativeHealthOutline),
        tostring(healthColor[1]), tostring(healthColor[2]), tostring(healthColor[3]),
    }, ":")
    if overlay.textLayoutKey ~= textKey or overlay.textHealthBar ~= healthBar
        or overlay.textName ~= (unitFrame.name or healthBar.unitNameFontString)
        or overlay.textPrimary ~= healthBar.TextString
        or overlay.textLeft ~= healthBar.LeftText or overlay.textRight ~= healthBar.RightText then
        LayoutNativeText(healthBar, unitFrame, true)
        overlay.textLayoutKey = textKey
        overlay.textHealthBar = healthBar
        overlay.textName = unitFrame.name or healthBar.unitNameFontString
        overlay.textPrimary = healthBar.TextString
        overlay.textLeft = healthBar.LeftText
        overlay.textRight = healthBar.RightText
    end

    UpdatePriorityHighlight(overlay, healthBar, isPriority,
        isCurrentTarget and db.showTargetHighlight, priorityColor, priorityAlpha)

    -- Forever exposes its right-side level presentation as a stable frame.
    -- Hide the frame itself rather than inspecting its potentially-secret text.
    -- Our HD badge on the left is the authoritative level presentation.
    local nativeLevelFrame = unitFrame.PlayerLevelDiffFrame
    if nativeLevelFrame and nativeLevelFrame.Hide then
        nativeLevelFrame:Hide()
    end

    -- Blizzard may reset justification when the target changes. Restore only
    -- when the native font string actually differs from the chosen alignment.
    local name = unitFrame.name or healthBar.unitNameFontString
    local alignment = db.nativeNameAlignment == "CENTER" and "CENTER" or "LEFT"
    if name then
        local current = name:GetJustifyH()
        if IsAccessible(current) and current ~= alignment then name:SetJustifyH(alignment) end
    end

    local geometryKey = table.concat({
        tostring(db.nativeLevelBadgeSize), tostring(db.nativeLevelOffsetX), tostring(db.nativeLevelOffsetY),
        tostring(db.nativeThreatWidth), tostring(db.nativeThreatHeight),
        tostring(db.nativeThreatOffsetX), tostring(db.nativeThreatOffsetY),
        tostring(overlay:GetEffectiveScale()),
    }, ":")
    local geometryChanged = overlay.geometryKey ~= geometryKey or overlay.geometryBar ~= healthBar
    if geometryChanged then
        overlay:ClearAllPoints()
        PixelPoint(overlay, "BOTTOM", unitFrame, "BOTTOM", 0, 4)
        PixelSize(overlay, 40, 40)

        local levelSize = math.max(24, math.min(48,
            tonumber(TinyThreatPlusDB.nativeLevelBadgeSize) or 34))
        PixelSize(overlay.level, levelSize, levelSize)
        overlay.level:ClearAllPoints()
        local levelX = math.max(-30, math.min(10, tonumber(TinyThreatPlusDB.nativeLevelOffsetX) or -6))
        local levelY = math.max(-20, math.min(20, tonumber(TinyThreatPlusDB.nativeLevelOffsetY) or 0))
        PixelPoint(overlay.level, "CENTER", healthBar, "LEFT", levelX, levelY)
        local threatBadgeWidth = math.max(20, math.min(60,
            tonumber(TinyThreatPlusDB.nativeThreatWidth) or 34))
        local threatBadgeHeight = math.max(14, math.min(40,
            tonumber(TinyThreatPlusDB.nativeThreatHeight) or 24))
        PixelSize(overlay.threatBadge, threatBadgeWidth, threatBadgeHeight)
        overlay.threatBadge:ClearAllPoints()
        local threatX = math.max(-10, math.min(40, tonumber(TinyThreatPlusDB.nativeThreatOffsetX) or 22))
        local threatY = math.max(-20, math.min(20, tonumber(TinyThreatPlusDB.nativeThreatOffsetY) or 0))
        PixelPoint(overlay.threatBadge, "LEFT", healthBar, "RIGHT", threatX, threatY)
        overlay.threat:ClearAllPoints()
        overlay.threat:SetAllPoints(overlay.threatBadge)
        overlay.geometryKey = geometryKey
        overlay.geometryBar = healthBar
    end

    SetForeverFont(overlay.level.text, STANDARD_TEXT_FONT,
        math.max(8, math.min(16, tonumber(db.nativeLevelFontSize) or 10)), "")
    UpdateLevel(overlay, unit)
    LayoutNativeRaidMarker(overlay, unitFrame, overlay.level:IsShown())
    SetForeverFont(overlay.leader.name, STANDARD_TEXT_FONT, 10, "OUTLINE")
    SetForeverFont(overlay.threat,
        STANDARD_TEXT_FONT,
        math.max(8, math.min(16, tonumber(TinyThreatPlusDB.nativeThreatFontSize) or 12)),
        "OUTLINE"
    )

    local data = TTP.GetThreatData(unit)

    -- Role-based threat state colors the native Blizzard health bar. The
    -- threshold uses the existing threat-safety slider: tanks are green while
    -- securely ahead, yellow inside the caution band, red after losing aggro;
    -- DPS/healers use the inverse semantics.
    -- Match Anniversary's ownership model. Blizzard still owns the native
    -- bar/texture; TinyThreatPlus only overrides its color while this visible
    -- enemy has meaningful threat data. The secure post-hook above prevents
    -- Blizzard health updates from flashing the bar back to its base color.
    healthBar.TinyThreatPlusUnit = unit
    HookForeverHealthBarColor(healthBar)
    if TinyThreatPlusDB.roleBasedColors and CanOverrideForeverReactionColor(unit)
        and ApplyForeverProtectedThreatColor(healthBar, unit) then
        -- Protected off-target threat was applied without inspecting it in Lua.
    elseif TinyThreatPlusDB.roleBasedColors and CanOverrideForeverReactionColor(unit)
        and data and data.hasThreatData then
        ApplyForeverThreatColor(healthBar, unit, data)
    else
        -- Outside meaningful threat, mirror Blizzard's live relationship/tap
        -- color. This is especially important for neutral mobs: a recycled
        -- plate must return to yellow instead of retaining hostile/threat red.
        local r, g, b = GetForeverBaseHealthColor(unit)
        if r then
            healthBar.TinyThreatPlusNativeColor = { r, g, b }
            TTP.applyingHealthColor = true
            healthBar:SetStatusBarColor(r, g, b)
            TTP.applyingHealthColor = false
        end
    end

    local leader = overlay.leader
    if leader then
        leader:Hide()
        if TinyThreatPlusDB.showThreatLeader and data and data.leaderName then
            local leaderUnit = data.leaderUnit
            local _, class = leaderUnit and UnitExists(leaderUnit) and UnitClass(leaderUnit) or nil, nil
            if leaderUnit and UnitExists(leaderUnit) then
                _, class = UnitClass(leaderUnit)
            end
            leader.icon:Hide()
            leader.roleIcon:Hide()
            local role = leaderUnit and UnitExists(leaderUnit) and TTP.GetUnitRole(leaderUnit) or nil
            local roleAtlas = role == "TANK" and "roleicon-tiny-tank"
                or role == "HEALER" and "roleicon-tiny-healer"
                or role == "DAMAGER" and "roleicon-tiny-dps" or nil
            if TinyThreatPlusDB.showThreatLeaderRole and roleAtlas then
                leader.roleIcon:SetAtlas(roleAtlas)
                leader.roleIcon:Show()
            end
            leader.roleIcon:ClearAllPoints()
            leader.name:ClearAllPoints()
            leader.roleIcon:SetPoint("LEFT", leader, "LEFT", 0, 0)
            if leader.roleIcon:IsShown() then leader.name:SetPoint("LEFT", leader.roleIcon, "RIGHT", 3, 0)
            else leader.name:SetPoint("LEFT", leader, "LEFT", 0, 0) end
            leader.name:SetText(data.leaderName)
            if class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] then
                local color = RAID_CLASS_COLORS[class]
                leader.name:SetTextColor(color.r, color.g, color.b)
            else leader.name:SetTextColor(1, 1, 1) end
            leader:ClearAllPoints()
            -- The native cast bar owns the entire strip beneath the health
            -- bar. Stack Threat Leader above our right-side threat badge
            -- instead, left-aligned to the badge and expanding to the right.
            PixelPoint(leader, "BOTTOMLEFT", overlay.threatBadge, "TOPLEFT", 0, 2)
            leader:SetWidth(150)
            leader.name:SetJustifyH("LEFT")
            leader:Show()
        end
    end

    if TinyThreatPlusDB.showNameplateThreat then
        -- Prefer the normal readable TinyThreatPlus presentation whenever the
        -- API gives us ordinary values. For protected off-target nameplates,
        -- pass Blizzard's live threat percentage straight into the FontString.
        -- The addon never learns or branches on that protected number.
        local hasThreatText = ApplyForeverProtectedThreatText(overlay.threat, unit)
        if hasThreatText then
            overlay.threat:SetTextColor(1, 1, 1)
        elseif data then
            local text = TTP.GetThreatDisplayText(data)
            local r, g, b = TTP.GetThreatColor(unit, data)
            overlay.threat:SetText(text)
            overlay.threat:SetTextColor(r, g, b)
            hasThreatText = true
        end

        if hasThreatText then
            overlay.threatBadge:Show()
            overlay.threat:Show()
        else
            overlay.threat:SetText("")
            overlay.threat:Hide()
            overlay.threatBadge:Hide()
        end

        local count = TTP.GetTargetCounter(unit)
        if count then
            overlay.counterRing:ClearAllPoints()
            PixelPoint(overlay.counterRing, "CENTER", overlay.threatBadge, "RIGHT", 5, 0)
            overlay.counterText:ClearAllPoints()
            local counterX = count < 10 and -0.5 or 0
            PixelPoint(overlay.counterText, "CENTER", overlay.counterRing, "CENTER", counterX, 0)
            SetForeverFont(overlay.counterText, STANDARD_TEXT_FONT, count < 10 and 10 or 9, "OUTLINE")
            overlay.counterText:SetText(count)
            overlay.counterRing:Show()
            overlay.counterText:Show()
        else
            overlay.counterRing:Hide()
            overlay.counterText:Hide()
        end
    else
        overlay.threat:SetText("")
        overlay.threat:Hide()
        overlay.threatBadge:Hide()
        overlay.counterRing:Hide()
        overlay.counterText:Hide()
    end

    -- Anchor to the actual visible right-side stack, never read restricted
    -- aura geometry. Extra clearance covers the native badge artwork.
    local auraFrame = unitFrame.AurasFrame or unitFrame.aurasFrame
        or unitFrame.DebuffFrame or unitFrame.debuffFrame
        or unitFrame.BuffFrame or unitFrame.buffFrame
    if auraFrame and auraFrame.ClearAllPoints and auraFrame.SetPoint then
        local anchor = healthBar
        local gap = 6
        if overlay.counterRing:IsShown() then
            anchor = overlay.counterRing
        elseif overlay.threatBadge:IsShown() then
            anchor = overlay.threatBadge
            gap = 6 + math.ceil(overlay.threatBadge:GetWidth() / 10)
        end
        local auraKey = tostring(gap) .. ":" .. geometryKey
        if overlay.auraLayoutKey ~= auraKey or overlay.auraAnchor ~= anchor
            or overlay.auraFrame ~= auraFrame then
            auraFrame:ClearAllPoints()
            PixelPoint(auraFrame, "LEFT", anchor, "RIGHT", gap, 0)
            overlay.auraLayoutKey = auraKey
            overlay.auraAnchor = anchor
            overlay.auraFrame = auraFrame
        end
    end
    overlay:Show()
end

local function UpdateForeverNameplate(unit, nameplate)
    local nativeHealth = TTP.GetNameplateHealthBar(nameplate)
    if not nativeHealth then
        ResetNativeEnhancement(nameplate)
        return
    end
    UpdateNativeEnhancement(unit, nameplate)
end

local function UpdateLegacyNameplate(unit, nameplate)
    -- Anniversary/Era retain Blizzard presentation. TinyThreatPlus only adds
    -- the compact threat box, preserving the established legacy behavior.
    local healthBar = TTP.GetNameplateHealthBar(nameplate)
    if not healthBar or not TTP.IsHostileNPC(unit) then
        if nameplate.TinyThreatPlusLegacyThreat then
            nameplate.TinyThreatPlusLegacyThreat:Hide()
        end
        return
    end

    if not TinyThreatPlusDB.showNameplateThreat then
        if nameplate.TinyThreatPlusLegacyThreat then
            nameplate.TinyThreatPlusLegacyThreat:Hide()
        end
        return
    end

    local data = TTP.GetThreatData(unit)
    if not data then return end

    local box = nameplate.TinyThreatPlusLegacyThreat
    if not box then
        box = TTP.CreateThreatBox(nameplate, "TinyThreatPlusLegacyThreat")
    end

    box:ClearAllPoints()
    PixelPoint(box, "LEFT", healthBar, "RIGHT", 2, 0)

    local text = TTP.GetThreatDisplayText(data)
    local r, g, b = TTP.GetThreatColor(unit, data)
    TTP.UpdateThreatBox(box, 42, 18, 10, text, r, g, b, TTP.GetTargetCounter(unit))
end

-- NAME_PLATE_UNIT_REMOVED may be followed by recycling the same plate.
-- Clear only addon-owned presentation; Blizzard owns the native lifecycle.
function TTP.ClearNameplate(nameplate)
    if not nameplate or nameplate:IsForbidden() then return end
    local overlay = nameplate.TinyThreatPlusNativeEnhancement
    if overlay then
        overlay.priority:Hide()
        overlay.prioritySource = nil
        overlay:Hide()
    end
    if nameplate.TinyThreatPlusLegacyThreat then
        nameplate.TinyThreatPlusLegacyThreat:Hide()
    end
end

function TTP.UpdateNameplate(unit)
    if not TTP.Compat.HasNamePlateAPI() then return end

    local nameplate = C_NamePlate.GetNamePlateForUnit(unit)
    if not nameplate or nameplate:IsForbidden() then return end

    if TTP.Compat.IsForever() then
        UpdateForeverNameplate(unit, nameplate)
    else
        UpdateLegacyNameplate(unit, nameplate)
    end
end

-- Native name updates can replace the font object or reset justification.
-- Restrict the hook to active hostile Forever nameplates owned by this addon.
local function RefreshNativeTypography(frame, layout)
    if not TinyThreatPlusDB or not TTP.Compat.IsForever() or not frame then return end
    if frame.IsForbidden and frame:IsForbidden() then return end
    local unit = frame.unit
    if not IsAccessible(unit) or type(unit) ~= "string" or not unit:match("^nameplate%d+$") then return end
    if not TTP.IsHostileNPC(unit) then return end
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or plate:IsForbidden() or plate.UnitFrame ~= frame then return end
    local overlay = plate.TinyThreatPlusNativeEnhancement
    if not overlay then return end
    local bar = TTP.GetNameplateHealthBar(plate)
    if bar then LayoutNativeText(bar, frame, layout) end
end

if TTP.Compat.IsForever() and hooksecurefunc then
    if type(CompactUnitFrame_UpdateName) == "function" then
        hooksecurefunc("CompactUnitFrame_UpdateName", function(frame)
            RefreshNativeTypography(frame, true)
        end)
    end
    if type(CompactUnitFrame_UpdateHealthText) == "function" then
        hooksecurefunc("CompactUnitFrame_UpdateHealthText", function(frame)
            RefreshNativeTypography(frame, false)
        end)
    end
end

function TTP.PrintTypographyDiagnostic()
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit("target")
    if not plate or plate:IsForbidden() then print("TTP: target a visible enemy nameplate."); return end
    local frame = plate.UnitFrame
    local bar = TTP.GetNameplateHealthBar(plate)
    if not frame or not bar then return end
    local function safe(v)
        return IsAccessible(v) and tostring(v) or "unavailable"
    end
    local db = TinyThreatPlusDB
    print("TTP configured name:", db.nativeNameFont, db.nativeNameFontSize, db.nativeNameOutline,
        db.nativeNameAlignment, db.nativeNameShadowOpacity, db.nativeNameShadowOffset)
    print("TTP configured health:", db.nativeHealthFont, db.nativeHealthFontSize, db.nativeHealthOutline,
        db.nativeHealthShadowOpacity, db.nativeHealthShadowOffset)
    local function describe(label, region)
        if not region then print("TTP", label, "missing"); return end
        local path, size, flags = region:GetFont()
        local r, g, b, a = region:GetShadowColor()
        local x, y = region:GetShadowOffset()
        print("TTP", label, safe(path), safe(size), safe(flags), "shown", safe(region:IsShown()),
            "justify", safe(region:GetJustifyH()), "shadow", safe(r), safe(g), safe(b), safe(a),
            "offset", safe(x), safe(y))
    end
    describe("name", frame.name or bar.unitNameFontString)
    describe("health", bar.TextString)
    describe("left", bar.LeftText)
    describe("right", bar.RightText)
end

