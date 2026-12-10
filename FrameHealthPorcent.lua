print("|cffff7d0aFrame Health/Porcent")
print("|cffff7d0aMovible + Escala + Vida/%")
print("|cffff7d0aAutor: CROK")

local addonName = ...

-- =====================================================
-- NOMBRES DE FRAMES (3.3.5a)
-- En 3.3.x el Target del Target se llama "TargetFrameToT"
-- (antes "TargetofTargetFrame"). "TargetFrameToTFrame" no existe.
-- =====================================================

local function GetToTFrame()
    return _G["TargetFrameToT"] or _G["TargetofTargetFrame"]
end

local function GetFocusToTFrame()
    return _G["FocusFrameToT"]
end

local function InCombat()
    return InCombatLockdown and InCombatLockdown()
end

-- =====================================================
-- FORMATO DE NUMEROS
-- =====================================================

local function Short(n)
    if n >= 1000000 then
        return format("%.2fM", n / 1000000)
    elseif n >= 10000 then
        return format("%.1fk", n / 1000)
    end
    return tostring(n)
end

local function Percent(cur, max)
    local p = math.floor((cur / max) * 100 + 0.5)
    -- Que no ponga 100% si falta vida, ni 0% si sigue vivo
    if cur < max and p >= 100 then p = 99 end
    if cur > 0 and p <= 0 then p = 1 end
    return p
end

local function FormatValue(cur, max, mode)
    local pct = Percent(cur, max)
    if mode == "porcentaje" then
        return pct .. "%"
    elseif mode == "completo" then
        return cur .. " / " .. pct .. "%"
    end
    return Short(cur) .. " / " .. pct .. "%"
end

-- =====================================================
-- TEXTOS PROPIOS
-- Blizzard reescribe y oculta su propio TextString (mouseover,
-- opción "Mostrar texto de estado"), y por eso el texto del addon
-- se borraba o no salía. Aquí se apaga el texto de Blizzard y se
-- usa uno propio por encima del frame.
-- =====================================================

local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

local texts = {}   -- lista de { frame, bar, fs, kind, small }

local function DisableBlizzardText(bar)
    if not bar or bar.FHP_Disabled then return end
    if bar.TextString then
        bar.FHP_OrigText = bar.TextString
        bar.FHP_Dummy = hiddenParent:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
        bar.TextString:Hide()
        -- Blizzard seguirá llamando a TextString:Show()/SetText()
        -- pero sobre una fuente invisible
        bar.TextString = bar.FHP_Dummy
    end
    bar.FHP_Disabled = true
end

-- Devuelve el texto de la barra a Blizzard (formato normal)
local function UseBlizzardText(bar)
    if bar.FHP_OrigText and bar.TextString ~= bar.FHP_OrigText then
        bar.TextString = bar.FHP_OrigText
        TextStatusBar_UpdateTextString(bar)
    end
end

-- La barra usa el texto del addon (valor / %)
local function UseAddonText(bar)
    if bar.FHP_Dummy and bar.TextString ~= bar.FHP_Dummy then
        bar.FHP_OrigText:Hide()
        bar.TextString = bar.FHP_Dummy
    end
end

local function CreateBarText(unitFrame, bar, kind, small, centered)
    if not unitFrame or not bar then return end

    DisableBlizzardText(bar)

    local holder = CreateFrame("Frame", nil, bar)
    holder:SetAllPoints(bar)
    holder:SetFrameLevel(unitFrame:GetFrameLevel() + 20)

    local fs = holder:CreateFontString(nil, "OVERLAY")
    local font, size = TextStatusBarText:GetFont()
    if small then
        fs:SetFont(font, 8, "OUTLINE")
    else
        fs:SetFont(font, size or 10, "OUTLINE")
    end
    fs:SetTextColor(1, 1, 1)
    -- Misma posición que el texto original de Blizzard, que está
    -- centrado en la parte VISIBLE de la barra (no en la barra entera,
    -- que se mete por debajo del retrato)
    local orig = bar.FHP_OrigText
    local point, rel, relPoint, x, y
    if orig then point, rel, relPoint, x, y = orig:GetPoint() end
    local anchor
    if point and not small and not centered then
        anchor = { point, rel, relPoint, x or 0, y or 0 }
        fs:SetJustifyH(orig:GetJustifyH() or "CENTER")
    else
        anchor = { "CENTER", bar, "CENTER", 0, small and 1 or 0 }
    end
    fs:SetPoint(unpack(anchor))

    table.insert(texts, {
        frame  = unitFrame,
        bar    = bar,
        fs     = fs,
        kind   = kind,
        small  = small,
        anchor = anchor,
        centered = centered,
    })
end

-- Altura de los textos de Player, Target y Focus (vida, maná y también
-- el texto normal de Blizzard de energía/ira/poder rúnico). El borde del
-- marco tapa unos píxeles de arriba de cada barra, por eso el centro de
-- la barra queda más alto que la parte visible. Negativo = más abajo.
function FHP_ApplyTextOffsets()
    local base = FrameHealthPorcentDB and FrameHealthPorcentDB.playerTextY or -2
    for _, t in ipairs(texts) do
        if not t.small and not t.centered then
            local off = base
            -- Los textos del Player bajan junto con las barras
            if t.frame == PlayerFrame then off = off + (FHP_BarShift or 0) end
            local a = t.anchor
            t.fs:ClearAllPoints()
            t.fs:SetPoint(a[1], a[2], a[3], a[4], a[5] + off)
            if t.bar.FHP_OrigText then
                t.bar.FHP_OrigText:ClearAllPoints()
                t.bar.FHP_OrigText:SetPoint(a[1], a[2], a[3], a[4], a[5] + off)
            end
        end
    end
end

local function UpdateText(t)
    local unit = t.bar.unit or t.frame.unit
    local fs = t.fs

    if not unit or not UnitExists(unit) then
        fs:SetText("")
        return
    end

    -- Target del Target / Target del Focus: texto opcional
    if t.small and not (FrameHealthPorcentDB and FrameHealthPorcentDB.showToTText) then
        fs:SetText("")
        return
    end

    local mode = FrameHealthPorcentDB and FrameHealthPorcentDB.textMode or "corto"
    if t.small and mode == "completo" then mode = "corto" end

    if t.kind == "health" then
        if not UnitIsConnected(unit) then
            fs:SetText("Desconectado")
            return
        end
        if UnitIsGhost(unit) then
            fs:SetText("Fantasma")
            return
        end
        if UnitIsDead(unit) then
            -- Target y Focus ya muestran "Muerto" de Blizzard
            if t.frame.deadText then fs:SetText("") else fs:SetText("Muerto") end
            return
        end

        local hp, hpmax = UnitHealth(unit), UnitHealthMax(unit)
        if hpmax and hpmax > 0 then
            fs:SetText(FormatValue(hp, hpmax, mode))
        else
            fs:SetText("")
        end
    elseif t.kind == "altmana" then
        local mp, mpmax = UnitPower(unit, 0), UnitPowerMax(unit, 0)
        if mpmax and mpmax > 0 then
            fs:SetText(FormatValue(mp, mpmax, mode))
        else
            fs:SetText("")
        end
    else
        -- Solo el MANÁ usa valor / %. Energía, ira y poder rúnico usan el
        -- formato normal de Blizzard (actual / máximo), pero dibujado por
        -- el addon para que quede encima del marco DH/DK y alineado.
        if UnitPowerType(unit) ~= 0 then
            local p, pmax = UnitPower(unit), UnitPowerMax(unit)
            if pmax and pmax > 0 and not UnitIsDeadOrGhost(unit) then
                fs:SetText(p .. " / " .. pmax)
            else
                fs:SetText("")
            end
            return
        end

        local mp, mpmax = UnitPower(unit), UnitPowerMax(unit)
        if mpmax and mpmax > 0 and not UnitIsDeadOrGhost(unit) then
            fs:SetText(FormatValue(mp, mpmax, mode))
        else
            fs:SetText("")
        end
    end
end

local function UpdateAll()
    for _, t in ipairs(texts) do
        UpdateText(t)
    end
end

local function SetupTexts()
    CreateBarText(PlayerFrame, PlayerFrameHealthBar, "health")
    CreateBarText(PlayerFrame, PlayerFrameManaBar, "power")

    -- Barra extra de maná del druida (forma de oso / felina)
    if PlayerFrameAlternateManaBar then
        CreateBarText(PlayerFrame, PlayerFrameAlternateManaBar, "altmana", false, true)
    end

    CreateBarText(TargetFrame, TargetFrameHealthBar, "health")
    CreateBarText(TargetFrame, TargetFrameManaBar, "power")

    if FocusFrame then
        CreateBarText(FocusFrame, FocusFrameHealthBar, "health")
        CreateBarText(FocusFrame, FocusFrameManaBar, "power")
    end

    local tot = GetToTFrame()
    if tot then
        CreateBarText(tot, tot.healthbar or _G[tot:GetName() .. "HealthBar"], "health", true)
    end

    local ftot = GetFocusToTFrame()
    if ftot then
        CreateBarText(ftot, ftot.healthbar or _G[ftot:GetName() .. "HealthBar"], "health", true)
    end
end

-- Eventos de 3.3.5a (UNIT_POWER_UPDATE no existe en este cliente)
local textFrame = CreateFrame("Frame")
for _, ev in ipairs({
    "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
    "UNIT_TARGET", "UNIT_HEALTH", "UNIT_MAXHEALTH",
    "UNIT_MANA", "UNIT_MAXMANA", "UNIT_RAGE", "UNIT_MAXRAGE",
    "UNIT_ENERGY", "UNIT_MAXENERGY", "UNIT_FOCUS", "UNIT_MAXFOCUS",
    "UNIT_RUNIC_POWER", "UNIT_MAXRUNIC_POWER", "UNIT_DISPLAYPOWER",
    "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "UNIT_CONNECTION",
}) do
    textFrame:RegisterEvent(ev)
end
textFrame:SetScript("OnEvent", UpdateAll)

-- El Target del Target no recibe eventos fiables: refresco cada 0.2s
local elapsedTotal = 0
textFrame:SetScript("OnUpdate", function(self, elapsed)
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal < 0.2 then return end
    elapsedTotal = 0
    UpdateAll()
end)

-- =====================================================
-- POSICIONES
-- =====================================================

local defaultPoints = {}

local function GetPointData(frame)
    local point, rel, relPoint, x, y = frame:GetPoint()
    if not point then return nil end
    local relName = (rel and rel.GetName and rel:GetName()) or "UIParent"
    return { point, relName, relPoint, x, y }
end

local function SavePosition(frame, key)
    FrameHealthPorcentDB[key] = GetPointData(frame)
end

local function ApplyPointData(frame, data)
    if not data then return end
    local point, rel, relPoint, x, y = unpack(data)
    -- Versiones anteriores guardaban el frame en vez del nombre
    if type(rel) ~= "string" or not _G[rel] then rel = "UIParent" end
    frame:ClearAllPoints()
    frame:SetPoint(point, _G[rel], relPoint, x, y)
end

local function LoadPosition(frame, key)
    defaultPoints[key] = defaultPoints[key] or GetPointData(frame)
    if FrameHealthPorcentDB[key] then
        ApplyPointData(frame, FrameHealthPorcentDB[key])
    end
end

-- =====================================================
-- MOVERS
-- =====================================================

local movers = {}

local function CreateMover(frame, key)

    local mover = CreateFrame("Frame", nil, UIParent)
    mover:SetPoint("CENTER", frame, "CENTER")
    mover:SetFrameStrata("TOOLTIP")

    mover:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background" })
    mover:SetBackdropColor(0,0.6,1,0.3)

    local text = mover:CreateFontString(nil,"OVERLAY","GameFontNormal")
    text:SetPoint("CENTER")
    text:SetText(key)

    mover:EnableMouse(true)
    mover:SetMovable(true)
    mover:RegisterForDrag("LeftButton")

    mover:SetScript("OnDragStart", function()
        if InCombat() then return end
        frame:StartMoving()
    end)

    mover:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        SavePosition(frame, key)
    end)

    mover.target = frame
    mover:Hide()
    movers[key] = mover
end

function FHP_UnlockFrames()
    FHP_Unlocked = true
    for _, mover in pairs(movers) do
        local f = mover.target
        local ratio = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        mover:SetSize(f:GetWidth() * ratio, f:GetHeight() * ratio)
        mover:Show()
    end
end

function FHP_LockFrames()
    FHP_Unlocked = false
    for _, mover in pairs(movers) do mover:Hide() end
end

-- ==========================================
-- RESTORE BLIZZARD COMBO POINT BEHAVIOR
-- ==========================================

local function RestoreComboPoints()

    if not ComboFrame then return end
    if not TargetFrameTextureFrame then return end

    ComboFrame:SetParent(TargetFrameTextureFrame)
    ComboFrame:ClearAllPoints()
    ComboFrame:SetPoint("TOPLEFT", TargetFrameTextureFrame, "TOPLEFT", -70, -5)
    ComboFrame:SetScale(1)
    ComboFrame:SetFrameLevel(TargetFrameTextureFrame:GetFrameLevel() + 2)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_TARGET_CHANGED")
f:SetScript("OnEvent", function()
    RestoreComboPoints()
end)

RestoreComboPoints()

-- =====================================================
-- ESCALAS
-- =====================================================

local pendingScales = false

local function ApplyScales()

    if InCombat() then
        pendingScales = true
        return
    end

    PlayerFrame:SetScale(FrameHealthPorcentDB.playerScale)
    TargetFrame:SetScale(FrameHealthPorcentDB.targetScale)

    if FocusFrame then
        FocusFrame:SetScale(FrameHealthPorcentDB.focusScale)
    end

    local tot = GetToTFrame()
    if tot then
        tot:SetScale(FrameHealthPorcentDB.totScale)
    end
end

local regen = CreateFrame("Frame")
regen:RegisterEvent("PLAYER_REGEN_ENABLED")
regen:SetScript("OnEvent", function()
    if pendingScales then
        pendingScales = false
        ApplyScales()
    end
end)

SLASH_FHPSCALE1 = "/fhpscale"
SlashCmdList["FHPSCALE"] = function(msg)

    local frame,value = msg:match("(%S+)%s+(%S+)")
    value = tonumber(value)

    if not frame or not value then
        print("/fhpscale player 1.2")
        print("/fhpscale target 1.5")
        print("/fhpscale focus 0.9")
        print("/fhpscale tot 1.0")
        return
    end

    frame = string.lower(frame)

    if frame == "player" then
        FrameHealthPorcentDB.playerScale = value
    elseif frame == "target" then
        FrameHealthPorcentDB.targetScale = value
    elseif frame == "focus" then
        FrameHealthPorcentDB.focusScale = value
    elseif frame == "tot" then
        FrameHealthPorcentDB.totScale = value
    else
        print("Frames válidos: player / target / focus / tot")
        return
    end

    if InCombat() then
        print("|cffff0000En combate:|r la escala se aplicará al salir de combate.")
    end
    ApplyScales()
end

-- =====================================================
-- PLAYER STYLE SYSTEM
-- =====================================================

local MEDIA = "Interface\\AddOns\\FrameHealthPorcent\\media\\"
local styleTextures = {}   -- [style] = { texturas }
local inVehicle = false

-- Capas del PlayerFrame:
--   barras de vida/maná  <  arte del estilo  <  iconos/nivel/nombre  <  textos
-- Las texturas creadas directamente en PlayerFrame siempre quedan por
-- DEBAJO de las barras (son frames hijos), por eso las barras se veían
-- encima del marco. El arte va ahora en un frame propio por encima.
local styleFrame = CreateFrame("Frame", nil, PlayerFrame)
styleFrame:SetAllPoints(PlayerFrame)

local iconFrame = CreateFrame("Frame", nil, PlayerFrame)
iconFrame:SetAllPoints(PlayerFrame)

local layersReady = false

local function SetupLayers()
    if layersReady then return end
    layersReady = true

    local base = math.max(PlayerFrameHealthBar:GetFrameLevel(), PlayerFrameManaBar:GetFrameLevel())
    styleFrame:SetFrameLevel(base + 1)
    iconFrame:SetFrameLevel(base + 3)

    -- NIVEL: el texto de Blizzard no se puede sacar de su capa en este
    -- cliente, así que se oculta y se pone una copia encima del arte,
    -- en el mismo sitio y con el color amarillo del Target.
    if PlayerLevelText and not FHP_LevelText then
        local lvl = iconFrame:CreateFontString(nil, "OVERLAY")
        local font, size, flags = PlayerLevelText:GetFont()
        lvl:SetFont(font, size or 10, flags)
        lvl:SetPoint("CENTER", PlayerLevelText, "CENTER", 0, 0)
        lvl:SetTextColor(1, 0.82, 0)
        PlayerLevelText:SetAlpha(0)
        FHP_LevelText = lvl

        function FHP_UpdateLevelText()
            if PlayerLevelText:IsShown() then
                lvl:SetText(PlayerLevelText:GetText() or "")
                lvl:Show()
            else
                lvl:Hide()
            end
        end
        FHP_UpdateLevelText()
    end

    -- CÍRCULO DEL NIVEL: los marcos DH/DK no lo traen (el de Blizzard
    -- va dentro de su propia textura), así que se dibuja uno aquí.
    if PlayerLevelText and not FHP_LevelRing then
        local S = 0.85
        local ring = CreateFrame("Frame", nil, iconFrame)
        ring:SetSize(20 * S, 20 * S)
        ring:SetPoint("CENTER", PlayerLevelText, "CENTER", 0, 0)
        ring:SetFrameLevel(base + 2)   -- entre el arte y el número

        local bg = ring:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        bg:SetVertexColor(0, 0, 0, 1)
        bg:SetAllPoints(ring)

        local border = ring:CreateTexture(nil, "BORDER")
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        border:SetSize(53 * S, 53 * S)
        border:SetPoint("TOPLEFT", ring, "CENTER", -17 * S, 15 * S)

        ring:Hide()
        FHP_LevelRing = ring
    end

    -- ICONO DE DESCANSO (zzz): copia encima del arte. Ocupa el sitio del
    -- nivel fuera de combate; en combate se ve el nivel como en el objetivo.
    if not FHP_StatusIcons then
        FHP_StatusIcons = {}
        -- Texturas de Blizzard (UI-StateIcon): zzz y espadas
        local defs = {
            { orig = PlayerRestIcon,   coords = { 0, 0.5, 0, 0.421875 },
              active = function() return IsResting() end },
        }
        for _, d in ipairs(defs) do
            if d.orig then
                local copy = iconFrame:CreateTexture(nil, "OVERLAY")
                copy:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
                copy:SetTexCoord(unpack(d.coords))
                copy:SetSize(d.orig:GetWidth(), d.orig:GetHeight())
                copy:SetPoint("CENTER", d.orig, "CENTER", 0, 0)
                copy:Hide()
                table.insert(FHP_StatusIcons, { copy = copy, active = d.active })
            end
        end

        iconFrame:SetScript("OnUpdate", function()
            local anyShown = false
            for _, ic in ipairs(FHP_StatusIcons) do
                -- En combate se ve el nivel (como en el objetivo), no el zzz
                local show = ic.active() and not UnitAffectingCombat("player")
                if show then
                    ic.copy:Show()
                    anyShown = true
                else
                    ic.copy:Hide()
                end
            end
            if FHP_LevelText then
                if anyShown or not PlayerLevelText:IsShown() then
                    FHP_LevelText:Hide()
                else
                    FHP_LevelText:SetText(PlayerLevelText:GetText() or "")
                    FHP_LevelText:Show()
                end
            end
        end)
    end

    -- Nivel, nombre e iconos encima del arte
    for _, name in ipairs({
        "PlayerName", "PlayerPVPIcon", "PlayerLeaderIcon", "PlayerMasterIcon",
        "PlayerHitIndicator", "PlayerPVPTimerText",
    }) do
        local region = _G[name]
        if region and region.SetParent then
            pcall(region.SetParent, region, iconFrame)
        end
    end

    for _, name in ipairs({ "PlayerFrameGroupIndicator", "PlayerFrameRoleIcon" }) do
        local frame = _G[name]
        if frame and frame.SetFrameLevel then
            frame:SetFrameLevel(base + 4)
        end
    end
end

-- back = true -> la textura va DETRÁS de las barras (en PlayerFrame)
-- back = nil  -> la textura va DELANTE de las barras (marco)
local function NewTex(layer, file, sublevel, back)
    local parent = back and PlayerFrame or styleFrame
    local tex = parent:CreateTexture(nil, layer)
    tex:SetTexture(MEDIA .. file)
    tex:SetDrawLayer(layer, sublevel)
    return tex
end

local function BuildStyle(style)

    local list = {}

    if style == "DH" then

        -- Marco base volteado
        local customBase = NewTex("OVERLAY", "ui-focusframe-large.blp", 5)   -- debajo de la pieza del retrato (runas)
        customBase:SetSize(256,134)
        customBase:SetPoint("CENTER", PlayerFrame, "CENTER", 10, -17)
        customBase:SetTexCoord(1, 0, 0, 1)
        table.insert(list, customBase)

        -- Arte principal
        -- Va detrás de las barras para no taparlas
        local mainTex = NewTex("ARTWORK", "CustomTextures.blp", 7, true)
        mainTex:SetTexCoord(534/1024, 960/1024, 0/512, 322/512)
        mainTex:SetSize(220,161)
        mainTex:SetPoint("CENTER", PlayerFrame, "CENTER", 32, 0)
        table.insert(list, mainTex)

        -- Parte izquierda
        local secondTex = NewTex("OVERLAY", "CustomTextures.blp", 7)
        secondTex:SetTexCoord(112/1024, 238/1024, 232/512, 394/512)
        secondTex:SetSize(66,81)
        secondTex:SetPoint("CENTER", PlayerFrame, "CENTER", -70, 3)
        table.insert(list, secondTex)

    elseif style == "DK" then

        -- Marco base volteado
        local customBase = NewTex("OVERLAY", "ui-focusframe-large.blp", 5)   -- debajo de la pieza del retrato (runas)
        customBase:SetSize(256,134)
        customBase:SetPoint("CENTER", PlayerFrame, "CENTER", 10, -17)
        customBase:SetTexCoord(1, 0, 0, 1)
        table.insert(list, customBase)

        -- Arte principal
        local mainTex = NewTex("ARTWORK", "CustomTextures.blp", 5, true)
        mainTex:SetTexCoord(0/1024, 534/1024, 0/512, 232/512)
        mainTex:SetSize(280, 115)
        mainTex:SetPoint("CENTER", PlayerFrame, "CENTER", -25, 3)
        table.insert(list, mainTex)

        -- Parte izquierda
        local secondTex = NewTex("OVERLAY", "CustomTextures.blp", 7)
        secondTex:SetTexCoord(0/1024, 112/1024, 232/512, 428/512)
        secondTex:SetSize(56, 98)
        secondTex:SetPoint("CENTER", PlayerFrame, "CENTER", -55, 3)
        table.insert(list, secondTex)
    end

    return list
end

local function HideAllStyles()
    for _, list in pairs(styleTextures) do
        for _, tex in ipairs(list) do tex:Hide() end
    end
end

-- =====================================================
-- POSICIÓN DE LAS BARRAS DEL PLAYER CON DH/DK
-- El hueco de las barras del marco DH/DK está unos píxeles más abajo
-- que en el marco de Blizzard, así que las barras se bajan.
-- =====================================================

local barBase = {}
FHP_BarShift = 0

local function ShiftPlayerBars(shift)
    for _, bar in ipairs({ PlayerFrameHealthBar, PlayerFrameManaBar, PlayerFrameBackground }) do
        local point, rel, relPoint, x, y = bar:GetPoint(1)
        if point then
            -- Guardar la posición de Blizzard (sin el desplazamiento actual)
            barBase[bar] = { point, rel, relPoint, x, y - (bar.FHP_Shift or 0) }
            local b = barBase[bar]
            bar:ClearAllPoints()
            bar:SetPoint(b[1], b[2], b[3], b[4], b[5] + shift)
            bar.FHP_Shift = shift
        end
    end
    FHP_BarShift = shift
    if FHP_ApplyTextOffsets then FHP_ApplyTextOffsets() end
end

-- Brillos de Blizzard (rojo en combate, amarillo en descanso, círculo
-- rojo detrás de las espadas). Tienen la forma del marco de Blizzard y
-- con DH/DK asomaban por los lados, así que se ocultan con esos estilos.
local customActive = false
local blizzGlows = {
    "PlayerStatusTexture", "PlayerStatusGlow", "PlayerFrameFlash",
    "PlayerAttackIcon", "PlayerAttackBackground", "PlayerAttackGlow",
    "PlayerRestGlow",
}
for _, name in ipairs(blizzGlows) do
    local r = _G[name]
    if r and r.Show then
        hooksecurefunc(r, "Show", function(self)
            if customActive then self:Hide() end
        end)
    end
end

local function SetCustomActive(active)
    customActive = active
    if active then
        for _, name in ipairs(blizzGlows) do
            local r = _G[name]
            if r then r:Hide() end
        end
    elseif PlayerFrame_UpdateStatus then
        pcall(PlayerFrame_UpdateStatus)
    end
end

-- =====================================================
-- BORDE DE COMBATE DH/DK (como el del objetivo)
-- media\glow_dh.tga y media\glow_dk.tga son el contorno de cada estilo
-- (marco + piezas DH/DK) ya calculado, del tamaño 512x256 centrado en
-- el PlayerFrame, así el brillo sigue la forma de las texturas.
-- =====================================================

local combatGlow = styleFrame:CreateTexture(nil, "BACKGROUND")
combatGlow:SetSize(512, 256)
combatGlow:SetVertexColor(1, 0, 0)
combatGlow:SetBlendMode("ADD")
combatGlow:Hide()

local glowTest = false

local function PlaceCombatGlow()
    local db = FrameHealthPorcentDB or {}
    combatGlow:ClearAllPoints()
    combatGlow:SetPoint("CENTER", PlayerFrame, "CENTER", db.glowOffX or 0, db.glowOffY or 0)
end

local glowWatcher = CreateFrame("Frame")
local glowElapsed = 0
glowWatcher:SetScript("OnUpdate", function(self, elapsed)
    glowElapsed = glowElapsed + elapsed
    if glowElapsed < 0.1 then return end
    glowElapsed = 0

    if customActive and not inVehicle and (glowTest or UnitAffectingCombat("player")) then
        -- Color de amenaza si hay (amarillo/naranja/rojo), si no rojo
        local status = UnitThreatSituation and UnitThreatSituation("player")
        if status and status > 0 and GetThreatStatusColor then
            combatGlow:SetVertexColor(GetThreatStatusColor(status))
        else
            combatGlow:SetVertexColor(1, 0, 0)
        end
        combatGlow:Show()
    else
        combatGlow:Hide()
    end
end)

local function ApplyPlayerStyle(style)

    HideAllStyles()

    -- En vehículo se deja el arte de Blizzard del vehículo
    if inVehicle then return end

    if style ~= "DH" and style ~= "DK" then
        -- ORIGINAL de Blizzard (su textura ya trae el círculo del nivel)
        PlayerFrameTexture:Show()
        if FHP_LevelRing then FHP_LevelRing:Hide() end
        ShiftPlayerBars(0)
        SetCustomActive(false)
        return
    end

    PlayerFrameTexture:Hide()
    SetupLayers()
    if FHP_LevelRing then FHP_LevelRing:Show() end
    combatGlow:SetTexture(MEDIA .. "glow_" .. string.lower(style) .. ".tga")
    ShiftPlayerBars(FrameHealthPorcentDB.playerBarY or -2)
    SetCustomActive(true)

    if not styleTextures[style] then
        styleTextures[style] = BuildStyle(style)
    end
    for _, tex in ipairs(styleTextures[style]) do tex:Show() end
end

-- Blizzard vuelve a mostrar su marco al entrar/salir de un vehículo
if PlayerFrame_ToVehicleArt then
    hooksecurefunc("PlayerFrame_ToVehicleArt", function()
        inVehicle = true
        HideAllStyles()
        SetCustomActive(false)
        -- Blizzard recoloca las barras para el vehículo
        PlayerFrameHealthBar.FHP_Shift = 0
        PlayerFrameManaBar.FHP_Shift = 0
        if PlayerFrameBackground then PlayerFrameBackground.FHP_Shift = 0 end
        FHP_BarShift = 0
        if FHP_ApplyTextOffsets then FHP_ApplyTextOffsets() end
        if FHP_LevelRing then FHP_LevelRing:Hide() end
    end)
end
if PlayerFrame_ToPlayerArt then
    hooksecurefunc("PlayerFrame_ToPlayerArt", function()
        inVehicle = false
        PlayerFrameHealthBar.FHP_Shift = 0
        PlayerFrameManaBar.FHP_Shift = 0
        if PlayerFrameBackground then PlayerFrameBackground.FHP_Shift = 0 end
        if FrameHealthPorcentDB then
            ApplyPlayerStyle(FrameHealthPorcentDB.playerStyle)
        end
    end)
end

-- =====================================================
-- RESET POSICIONES / ESCALAS
-- =====================================================

local function ResetFrames()
    if InCombat() then
        print("|cffff0000No se puede resetear en combate.|r")
        return
    end

    local frames = {
        Player = PlayerFrame,
        Target = TargetFrame,
        Focus = FocusFrame,
        TargetTarget = GetToTFrame(),
    }

    for key, frame in pairs(frames) do
        if frame then
            FrameHealthPorcentDB[key] = nil
            if frame.SetUserPlaced and frame:IsMovable() then
                frame:SetUserPlaced(false)
            end
            ApplyPointData(frame, defaultPoints[key])
        end
    end

    FrameHealthPorcentDB.playerScale = 1
    FrameHealthPorcentDB.targetScale = 1
    FrameHealthPorcentDB.focusScale  = 1
    FrameHealthPorcentDB.totScale    = 1
    ApplyScales()
end

-- =====================================================
-- SLASH
-- =====================================================

SLASH_FHP1 = "/fhp"
SlashCmdList["FHP"] = function(msg)

    msg = string.lower(msg or "")
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")

    if cmd == "move" then
        FHP_UnlockFrames()

    elseif cmd == "lock" then
        FHP_LockFrames()

    elseif cmd == "dh" then
        FrameHealthPorcentDB.playerStyle = "DH"
        ApplyPlayerStyle("DH")
        print("|cffffff00Estilo DH|r |cff00ff00- APLICADO|r")

    elseif cmd == "dk" then
        FrameHealthPorcentDB.playerStyle = "DK"
        ApplyPlayerStyle("DK")
        print("|cffffff00Estilo DK|r |cff00ff00- APLICADO|r")

    elseif cmd == "original" or cmd == "blizzard" or cmd == "default" then
        FrameHealthPorcentDB.playerStyle = "BLIZZ"
        ApplyPlayerStyle("BLIZZ")
        print("|cffffff00Frame original de Blizzard|r |cff00ff00- APLICADO|r")

    elseif cmd == "reset" then
        ResetFrames()
        print("|cffffff00Posiciones y escalas|r |cff00ff00- RESETEADAS|r")

    elseif cmd == "texto" then
        if arg == "completo" or arg == "corto" or arg == "porcentaje" then
            FrameHealthPorcentDB.textMode = arg
            UpdateAll()
            print("|cffffff00Texto:|r |cff00ff00" .. arg .. "|r")
        else
            print("|cffffff00/fhp texto completo|r  - 25300 / 85%")
            print("|cffffff00/fhp texto corto|r     - 25.3k / 85%")
            print("|cffffff00/fhp texto porcentaje|r - 85%")
        end

    elseif cmd == "barras" then
        local n = tonumber(arg)
        if n then
            FrameHealthPorcentDB.playerBarY = n
            ApplyPlayerStyle(FrameHealthPorcentDB.playerStyle)
            print("|cffffff00Altura barras Player (DH/DK):|r |cff00ff00" .. n .. "|r")
        else
            print("|cffffff00/fhp barras -2|r  (negativo = más abajo, 0 = posición de Blizzard)")
            print("Actual: " .. FrameHealthPorcentDB.playerBarY)
        end

    elseif cmd == "borde" then
        local x, y = arg:match("^(%-?[%d%.]+)%s+(%-?[%d%.]+)$")
        if arg == "prueba" then
            glowTest = not glowTest
            print("|cffffff00Borde de combate (prueba):|r " .. (glowTest and "|cff00ff00VISIBLE|r" or "|cffff0000OCULTO|r"))
        elseif x then
            FrameHealthPorcentDB.glowOffX = tonumber(x)
            FrameHealthPorcentDB.glowOffY = tonumber(y)
            PlaceCombatGlow()
            print("|cffffff00Borde de combate movido:|r " .. x .. " " .. y)
        else
            print("|cffffff00/fhp borde prueba|r  - Mostrar/ocultar el borde fuera de combate")
            print("|cffffff00/fhp borde X Y|r  - Mover el borde (admite decimales: /fhp borde 0.5 -1, 0 0 = por defecto)")
        end

    elseif cmd == "altura" then
        local n = tonumber(arg)
        if n then
            FrameHealthPorcentDB.playerTextY = n
            FHP_ApplyTextOffsets()
            print("|cffffff00Altura textos:|r |cff00ff00" .. n .. "|r")
        else
            print("|cffffff00/fhp altura -2|r  (negativo = más abajo, positivo = más arriba, 0 = Blizzard)")
            print("Actual: " .. FrameHealthPorcentDB.playerTextY)
        end

    elseif cmd == "config" or cmd == "opciones" then
        if FHP_OpenOptions then FHP_OpenOptions() end

    elseif cmd == "help" or cmd == "" then
        print("|cff00ff00========== Frame Health/Porcent ==========")
        print("|cffffff00/fhp help|r  - Ayuda")
        print("|cffffff00/fhp config|r  - Abrir el panel de opciones")
        print("|cffffff00/fhp move|r  - Unlock frames")
        print("|cffffff00/fhp lock|r  - Lock frames")
        print("|cffffff00/fhp reset|r  - Posiciones y escalas por defecto")
        print("|cffffff00/fhpscale player X|r  - Scale Player")
        print("|cffffff00/fhpscale target X|r  - Scale Target")
        print("|cffffff00/fhpscale focus X|r   - Scale Focus")
        print("|cffffff00/fhpscale tot X|r     - Scale Target del Target")
        print("|cffffff00/fhp dh|r  - Estilo Demon Hunter")
        print("|cffffff00/fhp dk|r  - Estilo Death Knight")
        print("|cffffff00/fhp original|r  - Frame original de Blizzard")
        print("|cffffff00/fhp texto completo/corto/porcentaje|r  - Formato vida")
        print("|cffffff00/fhp altura X|r  - Subir/bajar textos de las barras")
        print("|cffffff00/fhp barras X|r  - Subir/bajar barras del Player (DH/DK)")
        print("|cffffff00/fhp borde prueba|r  - Ver el borde de combate (DH/DK)")
        print("|cff00ff00===========================================")

    else
        print("Usa /fhp help")
    end

    if ChatFrame1EditBox and ChatFrame1EditBox:IsShown() then
        ChatEdit_OnEscapePressed(ChatFrame1EditBox)
    end
end

-- =====================================================
-- PANEL DE OPCIONES (Interfaz > AddOns > Frame Health/Porcent)
-- =====================================================

local optPanel = CreateFrame("Frame", "FHP_OptionsPanel", UIParent)
optPanel.name = "Frame Health/Porcent"
optPanel:Hide()

local optWidgets = {}

local function Round(v, step)
    v = math.floor(v / step + 0.5) * step
    return tonumber(format("%.2f", v))
end

local function MakeHeader(text, x, y)
    local fs = optPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

-- Casilla para escribir el número a mano (Enter = aplicar, Esc = cancelar)
local function MakeNumber(name, label, minv, maxv, x, y, get, set)
    local text = optPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("TOPLEFT", x, y - 4)
    text:SetText(label)

    local box = CreateFrame("EditBox", "FHP_Opt" .. name, optPanel, "InputBoxTemplate")
    box:SetSize(60, 20)
    box:SetPoint("TOPLEFT", x + 150, y)
    box:SetAutoFocus(false)
    box:SetMaxLetters(6)
    box:SetJustifyH("CENTER")

    local range = optPanel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    range:SetPoint("LEFT", box, "RIGHT", 6, 0)
    range:SetText(minv .. " a " .. maxv)

    local function Apply(self)
        local txt = (self:GetText() or ""):gsub(",", ".")
        local v = tonumber(txt)
        if v then
            if v < minv then v = minv end
            if v > maxv then v = maxv end
            v = tonumber(format("%.2f", v))
            set(v)
        end
        self.Refresh()
    end

    box:SetScript("OnEnterPressed", function(self) Apply(self); self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self) self.Refresh(); self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", function(self) Apply(self) end)

    box.Refresh = function() box:SetText(tostring(get())) end
    table.insert(optWidgets, box)
    return box
end

local function MakeCheck(name, label, x, y, get, set)
    local c = CreateFrame("CheckButton", "FHP_Opt" .. name, optPanel, "InterfaceOptionsCheckButtonTemplate")
    c:SetPoint("TOPLEFT", x, y)
    _G[c:GetName() .. "Text"]:SetText(label)
    c:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
    end)
    c.Refresh = function() c:SetChecked(get()) end
    table.insert(optWidgets, c)
    return c
end

local function MakeButton(label, width, x, y, onClick)
    local b = CreateFrame("Button", nil, optPanel, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", function()
        onClick()
        if FHP_RefreshOptions then FHP_RefreshOptions() end
    end)
    return b
end

local function DB() return FrameHealthPorcentDB end

local styleNames = { DH = "Demon Hunter", DK = "Death Knight", BLIZZ = "Original Blizzard" }
local modeNames  = { completo = "25300 / 85%", corto = "25.3k / 85%", porcentaje = "85%" }

local function SetStyle(style)
    DB().playerStyle = style
    ApplyPlayerStyle(style)
end

local function SetMode(mode)
    DB().textMode = mode
    UpdateAll()
end

local function BuildOptions()
    local title = optPanel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cffff7d0aFrame Health/Porcent|r  |cff888888por CROK|r")

    -- ===== Columna izquierda =====
    local L = 16

    MakeHeader("Estilo del Player", L, -52)
    MakeButton("DH", 70, L, -72, function() SetStyle("DH") end)
    MakeButton("DK", 70, L + 74, -72, function() SetStyle("DK") end)
    MakeButton("Original", 80, L + 148, -72, function() SetStyle("BLIZZ") end)
    local styleLabel = optPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    styleLabel:SetPoint("TOPLEFT", L, -98)

    MakeHeader("Formato de la vida / maná", L, -128)
    MakeButton("Completo", 76, L, -148, function() SetMode("completo") end)
    MakeButton("Corto", 70, L + 80, -148, function() SetMode("corto") end)
    MakeButton("%", 50, L + 154, -148, function() SetMode("porcentaje") end)
    local modeLabel = optPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    modeLabel:SetPoint("TOPLEFT", L, -174)

    MakeHeader("Posición", L, -204)
    MakeCheck("Unlock", "Desbloquear frames (arrastrar)", L, -222,
        function() return FHP_Unlocked end,
        function(v) if v then FHP_UnlockFrames() else FHP_LockFrames() end end)

    MakeHeader("Borde de combate (DH/DK)", L, -262)
    MakeCheck("GlowTest", "Mostrar borde (prueba)", L, -280,
        function() return glowTest end,
        function(v) glowTest = v end)

    MakeHeader("Target del Target", L, -312)
    MakeCheck("ToTText", "Mostrar texto de vida", L, -330,
        function() return DB().showToTText end,
        function(v) DB().showToTText = v; UpdateAll() end)

    MakeButton("Restablecer posiciones y escalas", 230, L, -372, function()
        ResetFrames()
    end)
    local note = optPanel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", L, -400)
    note:SetWidth(240)
    note:SetJustifyH("LEFT")
    note:SetText("En combate las escalas se aplican al salir de combate y no se puede restablecer.")

    -- ===== Columna derecha =====
    local R = 300

    MakeHeader("Escala  |cff888888(escribe el número y pulsa Enter)|r", R, -52)
    MakeNumber("ScalePlayer", "Player", 0.3, 3, R, -80,
        function() return DB().playerScale end,
        function(v) DB().playerScale = v; ApplyScales() end)
    MakeNumber("ScaleTarget", "Target", 0.3, 3, R, -118,
        function() return DB().targetScale end,
        function(v) DB().targetScale = v; ApplyScales() end)
    MakeNumber("ScaleFocus", "Focus", 0.3, 3, R, -156,
        function() return DB().focusScale end,
        function(v) DB().focusScale = v; ApplyScales() end)
    MakeNumber("ScaleToT", "Target del Target", 0.3, 3, R, -194,
        function() return DB().totScale end,
        function(v) DB().totScale = v; ApplyScales() end)

    MakeHeader("Ajustes finos", R, -232)
    MakeNumber("TextY", "Altura de los textos", -20, 20, R, -260,
        function() return DB().playerTextY end,
        function(v) DB().playerTextY = v; FHP_ApplyTextOffsets() end)
    MakeNumber("BarY", "Altura barras (DH/DK)", -20, 20, R, -298,
        function() return DB().playerBarY end,
        function(v) DB().playerBarY = v; ApplyPlayerStyle(DB().playerStyle) end)
    MakeNumber("GlowX", "Borde: horizontal", -50, 50, R, -336,
        function() return DB().glowOffX or 0 end,
        function(v) DB().glowOffX = v; PlaceCombatGlow() end)
    MakeNumber("GlowY", "Borde: vertical", -50, 50, R, -374,
        function() return DB().glowOffY or 0 end,
        function(v) DB().glowOffY = v; PlaceCombatGlow() end)

    function FHP_RefreshOptions()
        for _, w in ipairs(optWidgets) do w.Refresh() end
        styleLabel:SetText("Actual: |cff00ff00" .. (styleNames[DB().playerStyle] or DB().playerStyle) .. "|r")
        modeLabel:SetText("Actual: |cff00ff00" .. (modeNames[DB().textMode] or DB().textMode) .. "|r")
    end
end

optPanel:SetScript("OnShow", function(self)
    if not self.built then
        BuildOptions()
        self.built = true
    end
    FHP_RefreshOptions()
end)

if InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(optPanel)
end

function FHP_OpenOptions()
    -- En 3.3.5 la primera llamada a veces no abre la categoría, por eso dos
    InterfaceOptionsFrame_OpenToCategory(optPanel)
    InterfaceOptionsFrame_OpenToCategory(optPanel)
end

-- =====================================================
-- TARGET DEL TARGET CUANDO TE TARGETEAS A TI MISMO
-- Blizzard oculta el ToT si el objetivo eres tú. Aquí se vuelve a
-- mostrar (también el del Focus). El ToT es un frame protegido, así
-- que en combate no se puede mostrar desde un addon: si te targeteas
-- a ti mismo en combate, aparecerá al salir de combate.
-- =====================================================

local function ForceSelfToT(tot)
    if not tot or InCombat() then return end
    local parent = tot:GetParent()
    if not parent or not parent.unit or not tot.unit then return end
    if parent.showToT == false then return end       -- opción desactivada

    local me = PlayerFrame.unit or "player"
    if UnitExists(parent.unit) and UnitIsUnit(parent.unit, me)
       and UnitExists(tot.unit) and UnitHealth(parent.unit) > 0 then
        -- Solo se refresca al mostrarlo (Blizzard llama a esto muy seguido)
        if not tot:IsShown() then
            tot:Show()
            if UnitFrame_Update then UnitFrame_Update(tot) end
            if TargetofTarget_CheckDead then pcall(TargetofTarget_CheckDead, tot) end
            if TargetofTargetHealthCheck then pcall(TargetofTargetHealthCheck, tot) end
        end
    end
end

if TargetofTarget_Update then
    hooksecurefunc("TargetofTarget_Update", function(self)
        ForceSelfToT(self)
    end)
end

local totWatcher = CreateFrame("Frame")
totWatcher:RegisterEvent("PLAYER_TARGET_CHANGED")
totWatcher:RegisterEvent("PLAYER_FOCUS_CHANGED")
totWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")
totWatcher:RegisterEvent("UNIT_TARGET")
totWatcher:SetScript("OnEvent", function()
    ForceSelfToT(GetToTFrame())
    ForceSelfToT(GetFocusToTFrame())
end)

-- =====================================================
-- INIT
-- =====================================================

local function InitAddon()

    PlayerFrame:SetMovable(true)
    TargetFrame:SetMovable(true)
    if FocusFrame then FocusFrame:SetMovable(true) end

    local tot = GetToTFrame()
    if tot then tot:SetMovable(true) end

    CreateMover(PlayerFrame,"Player")
    CreateMover(TargetFrame,"Target")
    if FocusFrame then CreateMover(FocusFrame,"Focus") end
    if tot then CreateMover(tot,"TargetTarget") end

    LoadPosition(PlayerFrame,"Player")
    LoadPosition(TargetFrame,"Target")
    if FocusFrame then LoadPosition(FocusFrame,"Focus") end
    if tot then LoadPosition(tot,"TargetTarget") end

    ApplyScales()
    PlaceCombatGlow()
    ApplyPlayerStyle(FrameHealthPorcentDB.playerStyle)
    SetupTexts()
    FHP_ApplyTextOffsets()
    UpdateAll()
end

-- =====================================================
-- DATABASE INIT
-- =====================================================

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")

loader:SetScript("OnEvent", function(self, event, name)
    if name ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")

    FrameHealthPorcentDB = FrameHealthPorcentDB or {}

    FrameHealthPorcentDB.playerScale = FrameHealthPorcentDB.playerScale or 1
    FrameHealthPorcentDB.targetScale = FrameHealthPorcentDB.targetScale or 1
    FrameHealthPorcentDB.focusScale  = FrameHealthPorcentDB.focusScale  or 1
    FrameHealthPorcentDB.totScale    = FrameHealthPorcentDB.totScale    or 1
    FrameHealthPorcentDB.playerStyle = FrameHealthPorcentDB.playerStyle or "DH"
    FrameHealthPorcentDB.textMode    = FrameHealthPorcentDB.textMode    or "corto"
    FrameHealthPorcentDB.playerTextY = FrameHealthPorcentDB.playerTextY or -2
    FrameHealthPorcentDB.playerBarY  = FrameHealthPorcentDB.playerBarY  or -2
    if FrameHealthPorcentDB.showToTText == nil then FrameHealthPorcentDB.showToTText = false end

    InitAddon()
end)
