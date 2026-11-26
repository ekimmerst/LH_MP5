local addonName = ...
local Addon = {}
LH_MP5 = Addon
local DURATION = 5
local driver = CreateFrame("Frame")
local overlay, spark, bar, personalOverlay, personalSpark, personalBar, castEnd

local function InitializeSettings()
    LH_MP5DB = type(LH_MP5DB) == "table" and LH_MP5DB or {}
    LH_MP5DB.enabled = LH_MP5DB.enabled ~= false
    LH_MP5DB.showPersonalResourceBar = LH_MP5DB.showPersonalResourceBar == true
end

function Addon:IsEnabled() return type(LH_MP5DB) ~= "table" or LH_MP5DB.enabled ~= false end
function Addon:ShowPersonalResourceBar()
    return type(LH_MP5DB) == "table" and LH_MP5DB.showPersonalResourceBar == true
end

local function Readable(value)
    if issecretvalue and issecretvalue(value) then return false end
    if canaccessvalue and not canaccessvalue(value) then return false end
    return true
end

local function UsesMana()
    local powerType = UnitPowerType("player")
    return Readable(powerType) and powerType == 0
end

local function CostsMana(spellID)
    if not Readable(spellID) or type(spellID) ~= "number" then return false end
    local getCosts = C_Spell and C_Spell.GetSpellPowerCost or GetSpellPowerCost
    if not getCosts then return false end
    local costs = getCosts(spellID)
    if not Readable(costs) or type(costs) ~= "table" then return false end
    for _, info in ipairs(costs) do
        if Readable(info.type) and info.type == 0
            and Readable(info.cost) and type(info.cost) == "number" and info.cost > 0 then
            return true
        end
    end
    return false
end

local function AttachSpark(target, currentOverlay, currentSpark)
    if not currentOverlay then
        currentOverlay = CreateFrame("Frame", nil, target)
        currentOverlay:EnableMouse(false)
        currentOverlay:SetAllPoints(target)
        currentSpark = currentOverlay:CreateTexture(nil, "OVERLAY")
        currentSpark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
        currentSpark:SetBlendMode("ADD")
        currentSpark:SetAlpha(0.65)
        currentSpark:Hide()
    end
    if currentOverlay:GetParent() ~= target then
        currentOverlay:SetParent(target)
        currentOverlay:ClearAllPoints()
        currentOverlay:SetAllPoints(target)
    end
    currentOverlay:SetFrameLevel(target:GetFrameLevel() + 5)
    return currentOverlay, currentSpark
end

local function Attach()
    local player = PlayerFrame
    local main = player and player.PlayerFrameContent
        and player.PlayerFrameContent.PlayerFrameContentMain
    local target = PlayerFrameManaBar or (player and player.manabar)
        or (main and main.ManaBarArea and main.ManaBarArea.ManaBar)
    if target then
        overlay, spark = AttachSpark(target, overlay, spark)
        bar = target
    end
    if Addon:ShowPersonalResourceBar() then
        local personal = PersonalResourceDisplayFrame
        local powerBar = personal and personal.PowerBar
        if powerBar then
            personalOverlay, personalSpark = AttachSpark(powerBar, personalOverlay, personalSpark)
            personalBar = powerBar
        end
    end
end

local function Reset()
    castEnd = nil
    if spark then spark:Hide() end
    if personalSpark then personalSpark:Hide() end
end

local function UpdateSpark(target, targetOverlay, targetSpark, remaining)
    if not targetSpark then return end
    if target and target:IsShown() then
        targetSpark:SetSize(16, target:GetHeight() * 2)
        targetSpark:ClearAllPoints()
        targetSpark:SetPoint("CENTER", targetOverlay, "LEFT", target:GetWidth() * remaining / DURATION, 0)
        targetSpark:Show()
    else
        targetSpark:Hide()
    end
end

local function Update()
    if not Addon:IsEnabled() then Reset(); return end
    if not castEnd then return end
    if not UsesMana() then
        Reset()
        return
    end
    local remaining = castEnd - GetTime()
    if remaining <= 0 then
        Reset()
    else
        UpdateSpark(bar, overlay, spark, remaining)
        if Addon:ShowPersonalResourceBar() then
            if not personalBar then Attach() end
            UpdateSpark(personalBar, personalOverlay, personalSpark, remaining)
        end
    end
end

function Addon:SetEnabled(enabled)
    InitializeSettings()
    LH_MP5DB.enabled = enabled == true
    if LH_MP5DB.enabled then Attach() else Reset() end
    if self.RefreshSettings then self:RefreshSettings() end
end

function Addon:SetShowPersonalResourceBar(enabled)
    InitializeSettings()
    LH_MP5DB.showPersonalResourceBar = enabled == true
    if LH_MP5DB.showPersonalResourceBar and self:IsEnabled() then
        Attach()
        Update()
    elseif personalSpark then
        personalSpark:Hide()
    end
    if self.RefreshSettings then self:RefreshSettings() end
end

driver:SetScript("OnEvent", function(_, event, unit, castGUID, spellID)
    if event == "PLAYER_ENTERING_WORLD" then
        if Addon:IsEnabled() then Attach() end
        Reset()
    elseif event == "ADDON_LOADED" then
        if unit == addonName then InitializeSettings() end
        if Addon:IsEnabled() then Attach() end
    elseif Addon:IsEnabled() and Readable(unit) and unit == "player" then
        if event == "UNIT_DISPLAYPOWER" then
            Attach()
            Reset()
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" and UsesMana() and CostsMana(spellID) then
            -- Estimate from spell costs; current mana may be a protected value.
            castEnd = GetTime() + DURATION
            Update()
        end
    end
end)
driver:SetScript("OnUpdate", Update)
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ADDON_LOADED",
    "UNIT_SPELLCAST_SUCCEEDED", "UNIT_DISPLAYPOWER" }) do
    driver:RegisterEvent(event)
end

SLASH_LH_MP51 = "/lh_mp5"
SlashCmdList.LH_MP5 = function(message)
    local command = (message or ""):lower():match("^%s*(.-)%s*$")
    if command == "on" or command == "off" then
        Addon:SetEnabled(command == "on")
        print(Addon:IsEnabled() and "LH_MP5: Enabled." or "LH_MP5: Disabled.")
    elseif command == "" and Addon.category then
        Settings.OpenToCategory(Addon.category:GetID())
    else
        print("LH_MP5: /lh_mp5 on | off. Use /lh_mp5 to open settings.")
    end
end
