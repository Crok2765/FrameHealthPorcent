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
            local font, size, flags = t.fs:GetFont()
            t.baseSize = t.baseSize or size
            if FHP_FullActive and t.frame == PlayerFrame
               and (t.bar == PlayerFrameHealthBar or t.bar == PlayerFrameManaBar) then
                -- marco completo: el texto va en el centro de su barra, un poco más pequeño
                a = { "CENTER", t.bar, "CENTER", 0, 0 }
                off = (FrameHealthPorcentDB and FrameHealthPorcentDB.playerTextY or 0)
                t.fs:SetFont(font, math.max(7, t.baseSize - 2), flags)
            elseif size ~= t.baseSize then
                t.fs:SetFont(font, t.baseSize, flags)
            end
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

    -- Los recuadros pequeños (Target del Target, barra de lanzamiento) van
    -- SIEMPRE encima de los grandes: si no, al escalar el Target su recuadro
    -- tapa al del Target del Target y se arrastra el Target en su lugar.
    local small = (key == "TargetTarget" or key == "CastBar")
    local LABELS = { Player = "Player", Target = "Target", Focus = "Focus",
                     TargetTarget = "Target del Target", CastBar = "Barra de lanzamiento" }

    local mover = CreateFrame("Frame", nil, UIParent)
    mover:SetPoint("CENTER", frame, "CENTER")
    mover:SetFrameStrata("TOOLTIP")
    mover:SetFrameLevel(small and 30 or 10)

    mover:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background" })
    if small then
        mover:SetBackdropColor(1, 0.5, 0, 0.45)
    else
        mover:SetBackdropColor(0, 0.6, 1, 0.3)
    end

    local text = mover:CreateFontString(nil,"OVERLAY", small and "GameFontNormalSmall" or "GameFontNormal")
    text:SetPoint("CENTER")
    text:SetText(LABELS[key] or key)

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
        if FHP_RefreshProfiles then FHP_RefreshProfiles() end
    end)

    mover.target = frame
    mover:Hide()
    movers[key] = mover
end

-- =====================================================
-- CUADRÍCULA (como el addon Align)
-- Líneas cada N píxeles desde el centro de la pantalla; las del centro en rojo.
-- =====================================================

local gridFrame
local gridOn = false

-- Resolución real de la pantalla (píxeles). Todo se coloca en píxeles
-- enteros: si una línea cae entre dos píxeles el juego la redondea
-- distinto cada vez y salen celdas de tamaños desiguales.
local function ScreenPixels()
    local w, h = (GetCVar and GetCVar("gxResolution") or ""):match("(%d+)x(%d+)")
    w, h = tonumber(w), tonumber(h)
    if not w or not h or w <= 0 or h <= 0 then
        local sc = UIParent:GetEffectiveScale()
        w, h = math.floor(UIParent:GetWidth() * sc + 0.5), math.floor(UIParent:GetHeight() * sc + 0.5)
    end
    return w, h
end

local function DrawGrid()
    local size = (FrameHealthPorcentDB and FrameHealthPorcentDB.gridSize) or 64
    size = math.max(8, math.min(256, math.floor(size + 0.5)))
    if not gridFrame then
        gridFrame = CreateFrame("Frame", nil, UIParent)
        gridFrame:SetAllPoints(UIParent)
        gridFrame:SetFrameStrata("BACKGROUND")
        gridFrame.lines = {}
    end
    for _, t in ipairs(gridFrame.lines) do t:Hide() end

    local physW, physH = ScreenPixels()
    local pxX = UIParent:GetWidth() / physW      -- 1 píxel en unidades de UIParent
    local pxY = UIParent:GetHeight() / physH
    local cx, cy = math.floor(physW / 2), math.floor(physH / 2)   -- centro en píxel entero

    local n = 0
    local function Line(vertical, pix, center)
        n = n + 1
        local t = gridFrame.lines[n]
        if not t then
            t = gridFrame:CreateTexture(nil, "BACKGROUND")
            gridFrame.lines[n] = t
        end
        t:ClearAllPoints()
        -- 2 px (3 el centro): si la ventana es más pequeña que la resolución
        -- (modo ventana), Windows encoge la imagen y una línea de 1 px puede
        -- desaparecer, juntando dos celdas. Con 2 px nunca desaparece.
        if center then t:SetTexture(1, 0, 0, 0.9) else t:SetTexture(0, 0, 0, 0.45) end
        local thick = center and 3 or 2
        local start = pix - math.floor(thick / 2)
        if vertical then
            t:SetWidth(thick * pxX)
            t:SetPoint("TOPLEFT", gridFrame, "TOPLEFT", start * pxX, 0)
            t:SetPoint("BOTTOMLEFT", gridFrame, "BOTTOMLEFT", start * pxX, 0)
        else
            t:SetHeight(thick * pxY)
            t:SetPoint("TOPLEFT", gridFrame, "TOPLEFT", 0, -start * pxY)
            t:SetPoint("TOPRIGHT", gridFrame, "TOPRIGHT", 0, -start * pxY)
        end
        t:Show()
    end
    for x = cx - size, 0, -size do Line(true, x) end
    for x = cx + size, physW - 1, size do Line(true, x) end
    for y = cy - size, 0, -size do Line(false, y) end
    for y = cy + size, physH - 1, size do Line(false, y) end
    -- las del centro al final, para que queden encima (2 píxeles, en rojo)
    Line(true, cx, true)
    Line(false, cy, true)
    gridFrame:Show()
end

function FHP_SetGrid(show)
    gridOn = show and true or false
    if gridOn then DrawGrid() elseif gridFrame then gridFrame:Hide() end
end
function FHP_GridShown() return gridOn end

-- Si cambia la escala de la interfaz o la resolución, se vuelve a dibujar
local gridWatch = CreateFrame("Frame")
gridWatch:RegisterEvent("UI_SCALE_CHANGED")
gridWatch:RegisterEvent("DISPLAY_SIZE_CHANGED")
gridWatch:SetScript("OnEvent", function() if gridOn then DrawGrid() end end)

function FHP_UnlockFrames()
    FHP_Unlocked = true
    if FrameHealthPorcentDB and FrameHealthPorcentDB.gridOnUnlock ~= false then FHP_SetGrid(true) end
    for key, mover in pairs(movers) do
        local f = mover.target
        local ratio = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        -- Con un marco de clase el recuadro sigue a la textura (está desplazada
        -- respecto al PlayerFrame de Blizzard porque el adorno sobresale)
        -- (solo la parte visible del marco, sin el margen transparente de la
        -- textura; las medidas van en unidades del PlayerFrame -> x ratio)
        mover:ClearAllPoints()
        local box = key == "Player" and FHP_FullActive and FHP_FullGeo and FHP_FullGeo.box
        if box then
            mover:SetPoint("CENTER", f, "CENTER", box[1] * ratio, box[2] * ratio)
            mover:SetSize(box[3] * ratio, box[4] * ratio)
        else
            mover:SetPoint("CENTER", f, "CENTER", 0, 0)
            mover:SetSize(math.max(f:GetWidth() * ratio, 60), math.max(f:GetHeight() * ratio, 24))
        end
        if key == "CastBar" and not (FrameHealthPorcentDB and FrameHealthPorcentDB.castbarMove
                                     and FrameHealthPorcentDB.castbarShow ~= false) then
            mover:Hide()
        else
            mover:Show()
        end
    end
end

function FHP_LockFrames()
    FHP_Unlocked = false
    if FrameHealthPorcentDB and FrameHealthPorcentDB.gridOnUnlock ~= false then FHP_SetGrid(false) end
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

-- Barra de lanzamiento del Focus: Blizzard le pone escala 1.33
-- (SMALL_FOCUS_UPSCALE) para compensar el Focus pequeño. Al escalar el
-- Focus esa escala se multiplica y la barra queda enorme. Con la opción
-- activada se deja en 1, así sigue exactamente el tamaño del frame.
local function FixFocusSpellbar()
    local db = FrameHealthPorcentDB
    local sb = FocusFrame and (FocusFrame.spellbar or _G["FocusFrameSpellBar"])
    if not sb or not db then return end
    if db.focusCastJoin ~= false then
        sb:SetScale(1)
    elseif FocusFrame.smallSize and SMALL_FOCUS_UPSCALE then
        sb:SetScale(SMALL_FOCUS_UPSCALE)
    else
        sb:SetScale(1)
    end
end
if FocusFrame_SetSmallSize then hooksecurefunc("FocusFrame_SetSmallSize", FixFocusSpellbar) end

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
    FixFocusSpellbar()

    local tot = GetToTFrame()
    if tot then
        tot:SetScale(FrameHealthPorcentDB.totScale)
    end
    -- los recuadros de mover se ajustan a la nueva escala
    if FHP_Unlocked and FHP_UnlockFrames then FHP_UnlockFrames() end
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
    local g = FHP_FullGeo
    if g then
        -- el borde de los marcos completos cubre el doble de la textura (con margen)
        combatGlow:SetSize(g.tex[1] * 2, g.tex[2] * 2)
        combatGlow:SetPoint("CENTER", PlayerFrame, "CENTER", g.tex[3] + (db.glowOffX or 0), g.tex[4] + (db.glowOffY or 0))
    else
        combatGlow:SetSize(512, 256)
        combatGlow:SetPoint("CENTER", PlayerFrame, "CENTER", db.glowOffX or 0, db.glowOffY or 0)
    end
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

-- =====================================================
-- MARCOS COMPLETOS POR CLASE (media\\clases)
-- Texturas de 256x128 (el tamaño de la del marco de Blizzard) con aro para
-- el retrato y huecos para nombre, vida y poder. El retrato se encoge para
-- entrar en el aro (port = diámetro). Detrás del nombre y las barras va un
-- fondo oscuro, porque en algunas texturas esos huecos son transparentes.
-- Medidas en unidades del PlayerFrame (respecto a su centro):
--   tex = ancho, alto, x, y del centro de la textura
--   hp / pw = izquierda, arriba, ancho, alto de la barra de vida / poder
--   nameAt = centro del hueco del nombre
-- =====================================================

local FULL = {
    C_WARRIOR = { name = "Guerrero", file = "Warrior", box = { 29.8, 13.5, 320, 105 }, alt = { 76, -22.5 }, port = 65,
        tex = { 512, 128, 37.8, 17 }, hp = { -5.2, 4, 163, 12 }, pw = { -6.8, -9.5, 164, 12 },
        nameAt = { 76, 19 }, nameBox = { -5.2, 4, 163, 12 } },
    C_PALADIN = { name = "Paladín", file = "Paladin", box = { 62.2, 15.8, 333, 109.5 }, alt = { 81.5, -22.5 }, port = 65,
        tex = { 512, 128, 68.2, 17 }, hp = { -3.8, 4, 171, 11.5 }, pw = { -6.8, -10, 173.5, 11.5 },
        nameAt = { 81.5, 19 }, nameBox = { -3.8, 4, 171, 11.5 } },
    C_HUNTER = { name = "Cazador", file = "Hunter", box = { 33, 14, 311, 94.5 }, alt = { 76.5, -21.8 }, port = 66,
        tex = { 512, 128, 38.5, 13.8 }, hp = { -4.5, 3.8, 162.5, 11 }, pw = { -8.5, -9.2, 166.5, 11.5 },
        nameAt = { 76.5, 18.8 }, nameBox = { -4.5, 3.8, 162.5, 11 } },
    C_ROGUE = { name = "Pícaro", file = "Rogue", box = { 42.8, 13.2, 329.5, 93.5 }, alt = { 82.2, -22 }, port = 65,
        tex = { 512, 128, 68, 13.5 }, hp = { -4, 3, 173, 11 }, pw = { -7, -9.5, 175.5, 11.5 },
        nameAt = { 82.2, 18 }, nameBox = { -4, 3, 173, 11 } },
    C_PRIEST = { name = "Sacerdote", file = "Priest", box = { 37.2, 13, 303.5, 95.5 }, alt = { 76.2, -22.2 }, port = 66,
        tex = { 512, 128, 38, 12.8 }, hp = { -3.5, 3.8, 160, 11.5 }, pw = { -9, -9.2, 165.5, 12 },
        nameAt = { 76.2, 18.8 }, nameBox = { -3.5, 3.8, 160, 11.5 } },
    C_DEATHKNIGHT = { name = "Caballero de la Muerte", file = "DeathKnight", box = { 45, 13.2, 313, 95.5 }, alt = { 80.5, -22 }, port = 65,
        tex = { 512, 128, 66.5, 13 }, hp = { -5, 4, 171.5, 11.5 }, pw = { -10.5, -9, 177, 12 },
        nameAt = { 80.5, 19 }, nameBox = { -5, 4, 171.5, 11.5 } },
    C_SHAMAN = { name = "Chamán", file = "Shaman", box = { 33.5, 11, 302.5, 95 }, alt = { 76.8, -21.5 }, port = 67,
        tex = { 512, 128, 38.8, 11 }, hp = { -3.2, 4, 160.5, 11 }, pw = { -8.2, -8.5, 165.5, 12 },
        nameAt = { 76.8, 19 }, nameBox = { -3.2, 4, 160.5, 11 } },
    C_MAGE = { name = "Mago", file = "Mage", box = { 44, 11.5, 318.5, 94 }, alt = { 82, -21.5 }, port = 67,
        tex = { 512, 128, 67.2, 11 }, hp = { -2.8, 4, 170, 11 }, pw = { -7.2, -9.5, 174.5, 11 },
        nameAt = { 82, 19 }, nameBox = { -2.8, 4, 170, 11 } },
    C_WARLOCK = { name = "Brujo", file = "Warlock", box = { 41.8, 5.8, 323.5, 106.5 }, alt = { 82.2, -23 }, port = 66,
        tex = { 512, 128, 67, 1.5 }, hp = { -3, 4, 171, 12 }, pw = { -5.5, -10.5, 173, 11.5 },
        nameAt = { 82.2, 19 }, nameBox = { -3, 4, 171, 12 } },
    C_DRUID = { name = "Druida", file = "Druid", box = { 32.8, 5.8, 297, 106.5 }, alt = { 76.8, -23 }, port = 67,
        tex = { 512, 128, 38.2, 1.5 }, hp = { -2.8, 3.5, 159.5, 11.5 }, pw = { -8.2, -9.5, 165, 12 },
        nameAt = { 76.8, 18.5 }, nameBox = { -2.8, 3.5, 159.5, 11.5 } },
}
local CLASS_TO_FULL = {}
for _, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT",
                     "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    CLASS_TO_FULL[c] = "C_" .. c
end
FHP_STYLE_CMDS = { auto = "AUTO", clase = "AUTO", guerrero = "C_WARRIOR", paladin = "C_PALADIN",
    ["paladín"] = "C_PALADIN", cazador = "C_HUNTER", picaro = "C_ROGUE", ["pícaro"] = "C_ROGUE",
    sacerdote = "C_PRIEST", caballero = "C_DEATHKNIGHT", chaman = "C_SHAMAN", ["chamán"] = "C_SHAMAN",
    mago = "C_MAGE", brujo = "C_WARLOCK", druida = "C_DRUID" }
FHP_FULL_NAMES = {}
for k, v in pairs(FULL) do FHP_FULL_NAMES[k] = v.name end

-- Automático: el marco de la clase del personaje (si existe), si no DH
local function ResolveStyle(style)
    if style == "AUTO" then
        local _, cls = UnitClass("player")
        return (cls and CLASS_TO_FULL[cls]) or "DH"
    end
    return style
end
FHP_ResolveStyle = ResolveStyle

-- La textura va en styleFrame (por encima de las barras), como el marco de
-- Blizzard: los huecos de vida/poder son transparentes y las barras se ven
-- a través de ellos, con el borde de la textura tapando sus orillas.
local fullTex = styleFrame:CreateTexture(nil, "ARTWORK")
fullTex:SetDrawLayer("ARTWORK", 1)
fullTex:Hide()
FHP_FullTex = fullTex

-- fondos oscuros del nombre y las barras (debajo de la textura del marco)
local fullBacks = {}
for i = 1, 3 do
    local t = PlayerFrame:CreateTexture(nil, "BACKGROUND")
    t:SetDrawLayer("BACKGROUND", -8)
    t:SetTexture(0.03, 0.03, 0.04, 0.85)
    t:Hide()
    fullBacks[i] = t
end

-- Geometría original de Blizzard para poder volver a ella
local origGeo = {}
local function SaveGeo(r)
    if not r or origGeo[r] then return end
    local pts = {}
    for i = 1, r:GetNumPoints() do pts[i] = { r:GetPoint(i) } end
    origGeo[r] = { pts = pts, w = r:GetWidth(), h = r:GetHeight() }
end
local function RestoreGeo(r, keepPoints)
    local g = r and origGeo[r]
    if not g then return end
    if not keepPoints then
        r:ClearAllPoints()
        for _, p in ipairs(g.pts) do r:SetPoint(unpack(p)) end
        r:SetWidth(g.w)
    end
    r:SetHeight(g.h)
end
local function FullRegions()
    return PlayerFrameHealthBar, PlayerFrameManaBar, PlayerFrameBackground, PlayerName, PlayerPortrait,
           PlayerFrameAlternateManaBar
end
local altLevel   -- nivel original de la barra extra del druida
for _, r in ipairs({ FullRegions() }) do SaveGeo(r) end

FHP_FullActive = nil   -- clave del marco completo activo
FHP_FullGeo = nil

local function LeaveFullStyle(inVehicleNow)
    if not FHP_FullActive then return end
    fullTex:Hide()
    for _, t in ipairs(fullBacks) do t:Hide() end
    for _, r in ipairs({ FullRegions() }) do
        -- en vehículo Blizzard coloca las barras; solo se devuelve la altura
        RestoreGeo(r, inVehicleNow and r ~= PlayerFrameBackground and r ~= PlayerPortrait)
    end
    if PlayerFrameBackground then PlayerFrameBackground:SetAlpha(1) end
    if PlayerFrameAlternateManaBar and altLevel then
        PlayerFrameAlternateManaBar:SetFrameLevel(altLevel)
    end
    PlayerFrameHealthBar.FHP_Shift, PlayerFrameManaBar.FHP_Shift = 0, 0
    if PlayerFrameBackground then PlayerFrameBackground.FHP_Shift = 0 end
    FHP_FullActive, FHP_FullGeo = nil, nil
end

local function EnterFullStyle(key)
    local d = FULL[key]
    local path = MEDIA .. "clases\\marco_" .. string.lower(d.file) .. ".tga"
    if not fullTex:SetTexture(path) then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff8800FrameHealthPorcent:|r no se pudo cargar " .. path)
    end
    fullTex:SetSize(d.tex[1], d.tex[2])
    fullTex:ClearAllPoints()
    fullTex:SetPoint("CENTER", PlayerFrame, "CENTER", d.tex[3], d.tex[4])
    fullTex:Show()

    -- fondos oscuros: nombre, vida y poder (parte vacía de las barras)
    -- (el nombre ya tiene su fondo oscuro dentro de la textura)
    fullBacks[1]:Hide()
    local boxes = { [2] = d.hp, [3] = d.pw }
    for i, b in pairs(boxes) do
        local t = fullBacks[i]
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", PlayerFrame, "CENTER", b[1], b[2])
        t:SetWidth(b[3])
        t:SetHeight(b[4])
        t:Show()
    end

    local function Place(bar, g)
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", PlayerFrame, "CENTER", g[1], g[2])
        bar:SetWidth(g[3])
        bar:SetHeight(g[4])
        bar.FHP_Shift = 0
    end
    Place(PlayerFrameHealthBar, d.hp)
    Place(PlayerFrameManaBar, d.pw)
    if PlayerFrameBackground then PlayerFrameBackground:SetAlpha(0) end   -- la textura ya trae los huecos oscuros
    if PlayerName then
        PlayerName:ClearAllPoints()
        PlayerName:SetPoint("CENTER", PlayerFrame, "CENTER", d.nameAt[1], d.nameAt[2])
    end
    -- retrato más pequeño, centrado en el aro (centro del retrato de Blizzard)
    if PlayerPortrait then
        PlayerPortrait:ClearAllPoints()
        PlayerPortrait:SetPoint("CENTER", PlayerFrame, "CENTER", -42, 6)
        PlayerPortrait:SetWidth(d.port)
        PlayerPortrait:SetHeight(d.port)
    end
    -- barra extra del druida (forma de oso/gato): justo debajo del marco y por
    -- encima del arte, para que la textura no la tape
    local alt = PlayerFrameAlternateManaBar
    if alt and d.alt then
        altLevel = altLevel or alt:GetFrameLevel()
        alt:ClearAllPoints()
        alt:SetPoint("TOP", PlayerFrame, "CENTER", d.alt[1], d.alt[2])
        alt:SetFrameLevel(styleFrame:GetFrameLevel() + 1)
    end
    FHP_FullActive, FHP_FullGeo = key, d
    FHP_BarShift = 0
end

function FHP_ReapplyStyle()
    if FrameHealthPorcentDB then FHP_ApplyPlayerStyleRaw(FrameHealthPorcentDB.playerStyle) end
end

local function ApplyPlayerStyleInner(style)

    HideAllStyles()
    LeaveFullStyle(false)

    -- En vehículo se deja el arte de Blizzard del vehículo
    if inVehicle then return end

    style = ResolveStyle(style)

    if FULL[style] then
        -- Marcos de clase: textura completa por encima de las barras; las barras
        -- se ven por las ranuras transparentes (como el marco de Blizzard)
        PlayerFrameTexture:Hide()
        SetupLayers()
        if FHP_LevelRing then FHP_LevelRing:Show() end
        combatGlow:SetTexture(MEDIA .. "clases\\brillo_" .. string.lower(FULL[style].file) .. ".tga")
        EnterFullStyle(style)
        SetCustomActive(true)
        PlaceCombatGlow()
        if FHP_ApplyTextOffsets then FHP_ApplyTextOffsets() end
        return
    end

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
    PlaceCombatGlow()
    ShiftPlayerBars(FrameHealthPorcentDB.playerBarY or -2)
    SetCustomActive(true)

    if not styleTextures[style] then
        styleTextures[style] = BuildStyle(style)
    end
    for _, tex in ipairs(styleTextures[style]) do tex:Show() end
end

-- Tras cambiar de estilo, si los frames están desbloqueados se recoloca el recuadro azul
local function ApplyPlayerStyle(style)
    ApplyPlayerStyleInner(style)
    if FHP_UpdatePortraits then FHP_UpdatePortraits() end
    if FHP_Unlocked and FHP_UnlockFrames then FHP_UnlockFrames() end
end

FHP_ApplyPlayerStyleRaw = function(style) ApplyPlayerStyle(style) end

-- Blizzard vuelve a mostrar su marco al entrar/salir de un vehículo
if PlayerFrame_ToVehicleArt then
    hooksecurefunc("PlayerFrame_ToVehicleArt", function()
        inVehicle = true
        HideAllStyles()
        LeaveFullStyle(true)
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
-- BARRA DE LANZAMIENTO DEL PLAYER (CastingBarFrame)
-- Blizzard la recoloca sola (UIParent_ManageFramePositions, vehículos),
-- así que después de cada recolocación se vuelve a poner donde la dejaste.
-- Con la opción desactivada se queda exactamente como la deja Blizzard.
-- =====================================================

local castApplying = false

local function PlaceCastBar()
    local f = CastingBarFrame
    local db = FrameHealthPorcentDB
    if not f or not db or not db.castbarMove or castApplying then return end
    castApplying = true
    if db.CastBar then ApplyPointData(f, db.CastBar) end
    f:SetScale(db.castbarScale or 1)
    castApplying = false
end

-- Ocultar del todo: sin eventos la barra no vuelve a salir.
-- Al activarla de nuevo se le devuelven los eventos de Blizzard.
local castHidden = false
local function SetCastBarShown(show)
    local f = CastingBarFrame
    if not f then return end
    if not show and not castHidden then
        f:UnregisterAllEvents()
        f:Hide()
        castHidden = true
    elseif show and castHidden then
        if CastingBarFrame_OnLoad then
            CastingBarFrame_OnLoad(f, "player", true, false)
        end
        castHidden = false
    end
end

local function ApplyCastBar()
    local f = CastingBarFrame
    local db = FrameHealthPorcentDB
    if not f or not db then return end
    SetCastBarShown(db.castbarShow ~= false)
    f:SetMovable(true)
    if db.castbarMove then
        PlaceCastBar()
    else
        if movers.CastBar then movers.CastBar:Hide() end
        f:SetScale(1)
        if defaultPoints.CastBar then ApplyPointData(f, defaultPoints.CastBar) end
        if UIParent_ManageFramePositions and not InCombat() then UIParent_ManageFramePositions() end
    end
end
FHP_ApplyCastBar = function() ApplyCastBar() end

for _, fn in ipairs({ "UIParent_ManageFramePositions", "PlayerFrame_AttachCastBar", "PlayerFrame_DetachCastBar" }) do
    if _G[fn] then hooksecurefunc(fn, PlaceCastBar) end
end

-- Blizzard le vuelve a dar eventos al entrar/salir de vehículos: si está oculta, se quitan otra vez
local function KeepCastBarHidden(self)
    if castHidden and (self == nil or self == CastingBarFrame) and CastingBarFrame then
        CastingBarFrame:UnregisterAllEvents()
        CastingBarFrame:Hide()
    end
end
if CastingBarFrame_SetUnit then hooksecurefunc("CastingBarFrame_SetUnit", KeepCastBarHidden) end
if PlayerFrame_AttachCastBar then hooksecurefunc("PlayerFrame_AttachCastBar", function() KeepCastBarHidden() end) end
if PlayerFrame_DetachCastBar then hooksecurefunc("PlayerFrame_DetachCastBar", function() KeepCastBarHidden() end) end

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
    FrameHealthPorcentDB.CastBar = nil
    FrameHealthPorcentDB.castbarScale = 1
    ApplyCastBar()
end

-- =====================================================
-- RETRATOS 3D (Player, Target y Focus)
-- El modelo 3D es un cuadrado dentro del círculo del retrato; el retrato 2D
-- se oscurece y queda como fondo redondo. Con la opción en 2D todo vuelve
-- al retrato normal de Blizzard.
-- =====================================================

local PORTRAITS = {
    { unit = "player", frame = "PlayerFrame", tex = "PlayerPortrait",      art = "PlayerFrameTexture" },
    { unit = "target", frame = "TargetFrame", tex = "TargetFramePortrait", art = "TargetFrameTextureFrame" },
    { unit = "focus",  frame = "FocusFrame",  tex = "FocusFramePortrait",  art = "FocusFrameTextureFrame" },
}

local portraitModels = {}

local function Use3D()
    return not FrameHealthPorcentDB or FrameHealthPorcentDB.portrait3D ~= false
end

-- El modelo y un disco oscuro de fondo van POR DEBAJO de todo el frame
-- (nivel del frame - 1 y - 2): así el aro, el nivel y los iconos quedan
-- siempre encima y tapan las orillas del cuadrado 3D. El retrato 2D de
-- Blizzard se oculta mientras se ve el 3D.
local function UpdatePortrait(p)
    local frame, tex = _G[p.frame], _G[p.tex]
    if not frame or not tex then return end
    local unit = frame.unit or p.unit            -- en vehículo el Player usa "vehicle"
    local m = portraitModels[p.unit]
    if not m then
        local bg = CreateFrame("Frame", nil, frame)
        bg.tex = bg:CreateTexture(nil, "BACKGROUND")
        bg.tex:SetAllPoints(bg)
        m = CreateFrame("PlayerModel", nil, frame)
        m:SetScript("OnShow", function(self) self:SetCamera(0) end)
        m.bg = bg
        portraitModels[p.unit] = m
    end
    local L = frame:GetFrameLevel()
    m.bg:SetFrameLevel(math.max(L - 2, 0))
    m:SetFrameLevel(math.max(L - 1, 0))

    local k = (FrameHealthPorcentDB and FrameHealthPorcentDB.portrait3DSize) or 0.87
    local d = math.max(tex:GetWidth(), 20)
    m:ClearAllPoints()
    m:SetPoint("CENTER", tex, "CENTER", 0, 0)
    m:SetWidth(d * k)
    m:SetHeight(d * k)
    m.bg:ClearAllPoints()
    m.bg:SetPoint("CENTER", tex, "CENTER", 0, 0)
    m.bg:SetWidth(d)
    m.bg:SetHeight(d)

    if Use3D() and UnitExists(unit) and UnitIsVisible(unit) then
        SetPortraitTexture(m.bg.tex, unit)          -- forma redonda del retrato...
        m.bg.tex:SetVertexColor(0.0, 0.0, 0.0)  -- ...oscurecida como fondo
        m.bg:Show()
        m:Show()
        m:SetUnit(unit)
        m:SetCamera(0)
        m.FHP_Unit, m.FHP_Visible = UnitGUID(unit), true
        tex:SetAlpha(0)
    else
        m:Hide()
        m.bg:Hide()
        m.FHP_Unit, m.FHP_Visible = UnitExists(unit) and UnitGUID(unit), false
        tex:SetAlpha(1)
        tex:SetVertexColor(1, 1, 1)
    end
end

function FHP_UpdatePortraits()
    for _, p in ipairs(PORTRAITS) do UpdatePortrait(p) end
end

-- Como SquidFrame: cada vez que Blizzard actualiza un retrato (cambio de
-- objetivo, de modelo, vehículo, etc.) se actualiza también el 3D.
hooksecurefunc("SetPortraitTexture", function(texture)
    if not texture then return end
    for _, p in ipairs(PORTRAITS) do
        if texture == _G[p.tex] then
            UpdatePortrait(p)
            return
        end
    end
end)

local portraitEvents = CreateFrame("Frame")
portraitEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
portraitEvents:RegisterEvent("PLAYER_TARGET_CHANGED")
portraitEvents:RegisterEvent("PLAYER_FOCUS_CHANGED")
portraitEvents:RegisterEvent("UNIT_MODEL_CHANGED")
portraitEvents:RegisterEvent("UNIT_PORTRAIT_UPDATE")
portraitEvents:RegisterEvent("UNIT_ENTERED_VEHICLE")
portraitEvents:RegisterEvent("UNIT_EXITED_VEHICLE")
portraitEvents:SetScript("OnEvent", function(self, event, unit)
    if event == "PLAYER_TARGET_CHANGED" then
        UpdatePortrait(PORTRAITS[2])
    elseif event == "PLAYER_FOCUS_CHANGED" then
        UpdatePortrait(PORTRAITS[3])
    elseif unit then
        for _, p in ipairs(PORTRAITS) do
            local f = _G[p.frame]
            if unit == p.unit or (f and f.unit == unit) or (p.unit == "player" and unit == "vehicle") then
                UpdatePortrait(p)
            end
        end
    else
        FHP_UpdatePortraits()
    end
end)
-- Si el objetivo entra o sale del rango de visión, cambia entre 3D y 2D
local portraitElapsed = 0
portraitEvents:SetScript("OnUpdate", function(self, elapsed)
    portraitElapsed = portraitElapsed + elapsed
    if portraitElapsed < 0.5 then return end
    portraitElapsed = 0
    if not Use3D() then return end
    for i = 2, 3 do
        local p = PORTRAITS[i]
        local m, f = portraitModels[p.unit], _G[p.frame]
        local unit = f and f.unit or p.unit
        if m and UnitExists(unit) and (UnitIsVisible(unit) and true or false) ~= m.FHP_Visible then
            UpdatePortrait(p)
        end
    end
end)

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

    elseif FHP_STYLE_CMDS[cmd] then
        local key = FHP_STYLE_CMDS[cmd]
        FrameHealthPorcentDB.playerStyle = key
        ApplyPlayerStyle(key)
        local real = FHP_ResolveStyle(key)
        print("|cffffff00Estilo:|r |cff00ff00" .. (FHP_FULL_NAMES[real] or real) .. "|r")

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

    elseif cmd == "perfiles" or cmd == "perfil" then
        if arg ~= "" then
            if FHP_LoadProfileByName(arg) then
                print("|cffffff00Perfil cargado:|r |cff00ff00" .. arg .. "|r")
            else
                print("Perfil no encontrado. Incluidos: defecto, heal, dps")
            end
        else
            FHP_OpenProfiles()
        end

    elseif cmd == "grid" or cmd == "cuadricula" or cmd == "align" then
        local n = tonumber(arg)
        if n then
            FrameHealthPorcentDB.gridSize = math.max(8, math.min(256, math.floor(n + 0.5)))
            FHP_SetGrid(true)
        else
            FHP_SetGrid(not FHP_GridShown())
        end
        print("|cffffff00Cuadrícula:|r " .. (FHP_GridShown() and ("|cff00ff00VISIBLE|r (" .. FrameHealthPorcentDB.gridSize .. " px)") or "|cffff0000OCULTA|r"))

    elseif cmd == "castbar" or cmd == "barra" then
        FrameHealthPorcentDB.castbarShow = (FrameHealthPorcentDB.castbarShow == false)
        ApplyCastBar()
        print("|cffffff00Barra de lanzamiento:|r " .. (FrameHealthPorcentDB.castbarShow and "|cff00ff00VISIBLE|r" or "|cffff0000OCULTA|r"))

    elseif cmd == "cast" then
        FrameHealthPorcentDB.castbarMove = not FrameHealthPorcentDB.castbarMove
        ApplyCastBar()
        print("|cffffff00Mover barra de lanzamiento:|r " .. (FrameHealthPorcentDB.castbarMove and "|cff00ff00ACTIVADO|r" or "|cffff0000DESACTIVADO|r"))

    elseif cmd == "3d" or cmd == "2d" then
        FrameHealthPorcentDB.portrait3D = (cmd == "3d")
        FHP_UpdatePortraits()
        if FHP_RefreshOptions then FHP_RefreshOptions() end
        print("|cffffff00Retratos:|r " .. (cmd == "3d" and "|cff00ff003D|r" or "|cff00ff002D|r"))

    elseif cmd == "config" or cmd == "opciones" then
        if FHP_OpenOptions then FHP_OpenOptions() end

    elseif cmd == "help" or cmd == "" then
        print("|cff00ff00========== Frame Health/Porcent ==========")
        print("|cffffff00/fhp help|r  - Ayuda")
        print("|cffffff00/fhp config|r  - Abrir el panel de opciones")
        print("|cffffff00/fhp 3d|r  /  |cffffff00/fhp 2d|r  - Retratos 3D o 2D (Player, Target y Focus)")
        print("|cffffff00/fhp perfiles|r  - Guardar, cargar y compartir perfiles")
        print("|cffffff00/fhp perfil defecto / heal / dps|r  - Cargar un perfil incluido")
        print("|cffffff00/fhp barra|r  - Mostrar/ocultar la barra de lanzamiento")
        print("|cffffff00/fhp cast|r  - Activar/desactivar mover la barra de lanzamiento")
        print("|cffffff00/fhp move|r  - Unlock frames (incluye la barra de lanzamiento)")
        print("|cffffff00/fhp grid|r  - Mostrar/ocultar cuadrícula  (|cffffff00/fhp grid 32|r = tamaño)")
        print("|cffffff00/fhp lock|r  - Lock frames")
        print("|cffffff00/fhp reset|r  - Posiciones y escalas por defecto")
        print("|cffffff00/fhpscale player X|r  - Scale Player")
        print("|cffffff00/fhpscale target X|r  - Scale Target")
        print("|cffffff00/fhpscale focus X|r   - Scale Focus")
        print("|cffffff00/fhpscale tot X|r     - Scale Target del Target")
        print("|cffffff00/fhp dh|r  - Estilo Demon Hunter")
        print("|cffffff00/fhp dk|r  - Estilo Death Knight")
        print("|cffffff00/fhp original|r  - Frame original de Blizzard")
        print("|cffffff00/fhp auto|r  - Marco de tu clase")
        print("|cffffff00/fhp guerrero / paladin / cazador / picaro / sacerdote|r  - Marco de esa clase")
        print("|cffffff00/fhp caballero / chaman / mago / brujo / druida|r  - Marco de esa clase")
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

-- Contenido con barra de desplazamiento: el área de Interfaz > AddOns mide
-- unos 420 px de ancho con la escala por defecto, así que todo va en una
-- columna y lo que no quepa se ve bajando con la rueda del ratón.
function FHP_MakeScrollArea(panel, name, height)
    local sf = CreateFrame("ScrollFrame", name, panel, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 4, -4)
    sf:SetPoint("BOTTOMRIGHT", -26, 4)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(380, height)
    sf:SetScrollChild(content)
    local pw = panel:GetWidth()
    if pw and pw > 130 then content:SetWidth(pw - 30) end
    sf:SetScript("OnShow", function(self)
        local w = self:GetWidth()
        if w and w > 100 then content:SetWidth(w) end
    end)
    return content
end

local optContent   -- se crea al abrir el panel por primera vez

local function Round(v, step)
    v = math.floor(v / step + 0.5) * step
    return tonumber(format("%.2f", v))
end

local function MakeHeader(text, x, y)
    local fs = optContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

-- Casilla para escribir el número a mano (Enter = aplicar, Esc = cancelar)
local function MakeNumber(name, label, minv, maxv, x, y, get, set)
    local text = optContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("TOPLEFT", x, y - 4)
    text:SetText(label)

    local box = CreateFrame("EditBox", "FHP_Opt" .. name, optContent, "InputBoxTemplate")
    box:SetSize(60, 20)
    box:SetPoint("TOPLEFT", x + 175, y)
    box:SetAutoFocus(false)
    box:SetMaxLetters(6)
    box:SetJustifyH("CENTER")

    local range = optContent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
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
    local c = CreateFrame("CheckButton", "FHP_Opt" .. name, optContent, "InterfaceOptionsCheckButtonTemplate")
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
    local b = CreateFrame("Button", nil, optContent, "UIPanelButtonTemplate")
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
for k, v in pairs(FHP_FULL_NAMES) do styleNames[k] = v end
styleNames.AUTO = "Automático según la clase"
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
    optContent = FHP_MakeScrollArea(optPanel, "FHP_OptionsScroll", 1180)
    local L = 12
    local y = -12

    local title = optContent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", L, y)
    title:SetText("|cffff7d0aFrame Health/Porcent|r  |cff888888por CROK|r")
    local hint = optContent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", L, y - 22)
    hint:SetText("Baja con la rueda del ratón para ver todas las opciones.")

    -- Estilo
    y = -56
    MakeHeader("Estilo del Player", L, y)
    MakeButton("DH", 60, L, y - 18, function() SetStyle("DH") end)
    MakeButton("DK", 60, L + 64, y - 18, function() SetStyle("DK") end)
    MakeButton("Original", 80, L + 128, y - 18, function() SetStyle("BLIZZ") end)
    -- marcos completos por clase
    local CB = {
        { "Mi clase", "AUTO" }, { "Guerrero", "C_WARRIOR" }, { "Paladín", "C_PALADIN" }, { "Cazador", "C_HUNTER" },
        { "Pícaro", "C_ROGUE" }, { "Sacerdote", "C_PRIEST" }, { "C. Muerte", "C_DEATHKNIGHT" }, { "Chamán", "C_SHAMAN" },
        { "Mago", "C_MAGE" }, { "Brujo", "C_WARLOCK" }, { "Druida", "C_DRUID" },
    }
    for i, b in ipairs(CB) do
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        local key = b[2]
        MakeButton(b[1], 80, L + col * 84, y - 44 - row * 26, function() SetStyle(key) end)
    end
    local styleLabel = optContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    styleLabel:SetPoint("TOPLEFT", L, y - 124)

    -- Formato
    y = -206
    MakeHeader("Formato de la vida / maná", L, y)
    MakeButton("Completo", 76, L, y - 18, function() SetMode("completo") end)
    MakeButton("Corto", 64, L + 80, y - 18, function() SetMode("corto") end)
    MakeButton("%", 44, L + 148, y - 18, function() SetMode("porcentaje") end)
    local modeLabel = optContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    modeLabel:SetPoint("TOPLEFT", L, y - 44)

    -- Posición y cuadrícula
    y = -276
    MakeHeader("Posición", L, y)
    MakeCheck("Unlock", "Desbloquear frames (arrastrar)", L, y - 16,
        function() return FHP_Unlocked end,
        function(v) if v then FHP_UnlockFrames() else FHP_LockFrames() end end)
    MakeCheck("Grid", "Mostrar cuadrícula (como Align)", L, y - 40,
        function() return FHP_GridShown() end,
        function(v) FHP_SetGrid(v) end)
    MakeCheck("GridUnlock", "Cuadrícula automática al desbloquear", L, y - 64,
        function() return DB().gridOnUnlock ~= false end,
        function(v) DB().gridOnUnlock = v end)
    MakeNumber("GridSize", "Cuadrícula (píxeles)", 8, 256, L, y - 94,
        function() return DB().gridSize or 64 end,
        function(v) DB().gridSize = math.max(8, math.min(256, math.floor(v + 0.5))); if FHP_GridShown() then FHP_SetGrid(true) end end)

    -- Escalas
    y = -414
    MakeHeader("Escala  |cff888888(escribe el número y pulsa Enter)|r", L, y)
    MakeNumber("ScalePlayer", "Player", 0.3, 3, L, y - 24,
        function() return DB().playerScale end,
        function(v) DB().playerScale = v; ApplyScales() end)
    MakeNumber("ScaleTarget", "Target", 0.3, 3, L, y - 52,
        function() return DB().targetScale end,
        function(v) DB().targetScale = v; ApplyScales() end)
    MakeNumber("ScaleFocus", "Focus", 0.3, 3, L, y - 80,
        function() return DB().focusScale end,
        function(v) DB().focusScale = v; ApplyScales() end)
    MakeNumber("ScaleToT", "Target del Target", 0.3, 3, L, y - 108,
        function() return DB().totScale end,
        function(v) DB().totScale = v; ApplyScales() end)
    MakeCheck("FocusCast", "Barra de lanzamiento del Focus unida al frame", L, y - 136,
        function() return DB().focusCastJoin ~= false end,
        function(v) DB().focusCastJoin = v; FixFocusSpellbar() end)

    -- Ajustes finos
    y = -584
    MakeHeader("Ajustes finos", L, y)
    MakeNumber("TextY", "Altura de los textos", -20, 20, L, y - 24,
        function() return DB().playerTextY end,
        function(v) DB().playerTextY = v; FHP_ApplyTextOffsets() end)
    MakeNumber("BarY", "Altura barras (DH/DK)", -20, 20, L, y - 52,
        function() return DB().playerBarY end,
        function(v) DB().playerBarY = v; ApplyPlayerStyle(DB().playerStyle) end)

    -- Borde de combate
    y = -674
    MakeHeader("Borde de combate (DH/DK)", L, y)
    MakeCheck("GlowTest", "Mostrar borde (prueba)", L, y - 16,
        function() return glowTest end,
        function(v) glowTest = v end)
    MakeNumber("GlowX", "Borde: horizontal", -50, 50, L, y - 46,
        function() return DB().glowOffX or 0 end,
        function(v) DB().glowOffX = v; PlaceCombatGlow() end)
    MakeNumber("GlowY", "Borde: vertical", -50, 50, L, y - 74,
        function() return DB().glowOffY or 0 end,
        function(v) DB().glowOffY = v; PlaceCombatGlow() end)

    -- Target del Target
    y = -780
    MakeHeader("Target del Target", L, y)
    MakeCheck("ToTText", "Mostrar texto de vida", L, y - 16,
        function() return DB().showToTText end,
        function(v) DB().showToTText = v; UpdateAll() end)

    -- Barra de lanzamiento del Player
    y = -836
    MakeHeader("Barra de lanzamiento del Player", L, y)
    MakeCheck("CastShow", "Mostrar barra de lanzamiento", L, y - 16,
        function() return DB().castbarShow ~= false end,
        function(v) DB().castbarShow = v; ApplyCastBar(); if FHP_Unlocked then FHP_UnlockFrames() end end)
    MakeCheck("CastMove", "Mover barra de lanzamiento", L, y - 40,
        function() return DB().castbarMove end,
        function(v) DB().castbarMove = v; ApplyCastBar(); if FHP_Unlocked then FHP_UnlockFrames() end end)
    MakeNumber("CastScale", "Escala de la barra", 0.3, 3, L, y - 70,
        function() return DB().castbarScale or 1 end,
        function(v) DB().castbarScale = v; ApplyCastBar() end)

    -- Retratos
    y = -950
    MakeHeader("Retratos (Player, Target y Focus)", L, y)
    MakeCheck("Portrait3D", "Retratos 3D (desmarcado = 2D)", L, y - 16,
        function() return DB().portrait3D ~= false end,
        function(v) DB().portrait3D = v; FHP_UpdatePortraits() end)
    MakeNumber("Portrait3DSize", "Tamaño del retrato 3D", 0.5, 1.3, L, y - 46,
        function() return DB().portrait3DSize or 0 end,
        function(v) DB().portrait3DSize = v; FHP_UpdatePortraits() end)

    -- Restablecer y perfiles
    y = -1030
    MakeButton("Restablecer posiciones y escalas", 230, L, y, function()
        ResetFrames()
    end)
    local note = optContent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", L, y - 26)
    note:SetWidth(360)
    note:SetJustifyH("LEFT")
    note:SetText("En combate las escalas se aplican al salir de combate y no se puede restablecer.")
    MakeButton("Perfiles: guardar, cargar y compartir...", 260, L, y - 58, function()
        if FHP_OpenProfiles then FHP_OpenProfiles() end
    end)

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
-- PERFILES
-- FrameHealthPorcentProfiles (toda la cuenta) = { [nombre] = ajustes }
-- Para compartir se usa un texto con este formato (sin código ejecutable):
--   FHP1;clave=nVALOR;clave=bVALOR;clave=sTEXTO;Frame=pPUNTO,REL,PUNTO,X,Y
-- =====================================================

local PROFILE_KEYS = {
    playerScale = "n", targetScale = "n", focusScale = "n", totScale = "n",
    playerStyle = "s", textMode = "s", playerTextY = "n", playerBarY = "n",
    glowOffX = "n", glowOffY = "n", showToTText = "b",
    castbarMove = "b", castbarScale = "n", castbarShow = "b", focusCastJoin = "b",
    portrait3D = "b", portrait3DSize = "n",
}
local POS_KEYS = { "Player", "Target", "Focus", "TargetTarget", "CastBar" }
local VALID_POINTS = { TOPLEFT = 1, TOP = 1, TOPRIGHT = 1, LEFT = 1, CENTER = 1, RIGHT = 1,
                       BOTTOMLEFT = 1, BOTTOM = 1, BOTTOMRIGHT = 1 }
local VALID_STRINGS = {
    playerStyle = { DH = 1, DK = 1, BLIZZ = 1, AUTO = 1, C_WARRIOR = 1, C_PALADIN = 1, C_HUNTER = 1,
                    C_ROGUE = 1, C_PRIEST = 1, C_DEATHKNIGHT = 1, C_SHAMAN = 1, C_MAGE = 1,
                    C_WARLOCK = 1, C_DRUID = 1 },
    textMode = { completo = 1, corto = 1, porcentaje = 1 },
}

local function CopyPos(p)
    if type(p) ~= "table" then return nil end
    return { p[1], p[2], p[3], p[4], p[5] }
end

-- Foto de los ajustes actuales
local function Snapshot()
    local db, t = FrameHealthPorcentDB, {}
    for k in pairs(PROFILE_KEYS) do t[k] = db[k] end
    for _, k in ipairs(POS_KEYS) do t[k] = CopyPos(db[k]) end
    return t
end

local function Round2(v) return math.floor(v * 100 + 0.5) / 100 end

local function Serialize(t)
    local parts = { "FHP1" }
    local keys = {}
    for k in pairs(PROFILE_KEYS) do table.insert(keys, k) end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local v, kind = t[k], PROFILE_KEYS[k]
        if v ~= nil then
            if kind == "n" then table.insert(parts, k .. "=n" .. Round2(v))
            elseif kind == "b" then table.insert(parts, k .. "=b" .. (v and "1" or "0"))
            else table.insert(parts, k .. "=s" .. tostring(v)) end
        end
    end
    for _, k in ipairs(POS_KEYS) do
        local p = t[k]
        if p then
            local rel = type(p[2]) == "string" and p[2] or "UIParent"
            table.insert(parts, k .. "=p" .. p[1] .. "," .. rel .. "," .. (p[3] or p[1]) .. ","
                .. Round2(p[4] or 0) .. "," .. Round2(p[5] or 0))
        end
    end
    return table.concat(parts, ";")
end

-- Lee el texto de un perfil. Devuelve la tabla o nil y el motivo.
local function Deserialize(str)
    if type(str) ~= "string" then return nil, "texto vacío" end
    str = str:gsub("%s", "")
    if str:sub(1, 5) ~= "FHP1;" then return nil, "no es un perfil de Frame Health/Porcent" end
    local t, count = {}, 0
    for item in str:sub(6):gmatch("[^;]+") do
        local k, kind, v = item:match("^([%a]+)=(%a)(.*)$")
        if k then
            if PROFILE_KEYS[k] and PROFILE_KEYS[k] == kind then
                if kind == "n" then
                    v = tonumber(v)
                    if v and v > -1000 and v < 1000 then t[k] = v; count = count + 1 end
                elseif kind == "b" then
                    t[k] = (v == "1"); count = count + 1
                elseif VALID_STRINGS[k] and VALID_STRINGS[k][v] then
                    t[k] = v; count = count + 1
                end
            elseif kind == "p" then
                for _, pk in ipairs(POS_KEYS) do
                    if pk == k then
                        local a, rel, b, x, y = v:match("^(%u+),([%w_]+),(%u+),(%-?[%d%.]+),(%-?[%d%.]+)$")
                        x, y = tonumber(x), tonumber(y)
                        if a and VALID_POINTS[a] and VALID_POINTS[b] and x and y
                           and math.abs(x) < 5000 and math.abs(y) < 5000 then
                            t[k] = { a, rel, b, x, y }; count = count + 1
                        end
                    end
                end
            end
        end
    end
    if count == 0 then return nil, "no contiene ajustes válidos" end
    return t
end

-- ---------- Cadena de exportación estilo WeakAuras / ElvUI ----------
-- !FHP:1! + suma de control (4) + datos comprimidos (LZW) en base64.
-- Dentro va: nombre del perfil, salto de línea y los ajustes (formato FHP1,
-- que al importar se vuelve a validar clave por clave).
local EXPORT_HEADER = "!FHP:1!"
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789()"
local B64DEC = {}
for i = 1, 64 do B64DEC[B64:sub(i, i)] = i - 1 end

local function LZWCompress(str)
    local dict, size = {}, 256
    for i = 0, 255 do dict[string.char(i)] = i end
    local w, out = "", {}
    for i = 1, #str do
        local c = str:sub(i, i)
        local wc = w .. c
        if dict[wc] then
            w = wc
        else
            out[#out + 1] = dict[w]
            if size < 4096 then dict[wc] = size; size = size + 1 end
            w = c
        end
    end
    if w ~= "" then out[#out + 1] = dict[w] end
    return out
end

local function LZWDecompress(codes)
    local dict, size = {}, 256
    for i = 0, 255 do dict[i] = string.char(i) end
    local w = dict[codes[1]]
    if not w then return nil end
    local out = { w }
    for i = 2, #codes do
        local k, entry = codes[i], nil
        if dict[k] then entry = dict[k]
        elseif k == size then entry = w .. w:sub(1, 1)
        else return nil end
        out[#out + 1] = entry
        if size < 4096 then dict[size] = w .. entry:sub(1, 1); size = size + 1 end
        w = entry
    end
    return table.concat(out)
end

local function Checksum(str)
    local a, b = 1, 0
    for i = 1, #str do
        a = (a + str:byte(i)) % 4093
        b = (b + a) % 4093
    end
    return b * 4096 + a            -- 24 bits
end

local function Num24(n)
    return B64:sub(math.floor(n / 262144) % 64 + 1, math.floor(n / 262144) % 64 + 1)
        .. B64:sub(math.floor(n / 4096) % 64 + 1, math.floor(n / 4096) % 64 + 1)
        .. B64:sub(math.floor(n / 64) % 64 + 1, math.floor(n / 64) % 64 + 1)
        .. B64:sub(n % 64 + 1, n % 64 + 1)
end

local function EncodeProfile(name, settings)
    local payload = (name or "Perfil") .. "\n" .. Serialize(settings)
    local codes, body = LZWCompress(payload), {}
    for i, c in ipairs(codes) do
        local hi, lo = math.floor(c / 64), c % 64
        body[i] = B64:sub(hi + 1, hi + 1) .. B64:sub(lo + 1, lo + 1)
    end
    return EXPORT_HEADER .. Num24(Checksum(payload)) .. table.concat(body)
end

-- Devuelve: nombre, ajustes   o   nil, motivo
local function DecodeProfile(text)
    if type(text) ~= "string" then return nil, "texto vacío" end
    text = text:gsub("%s", "")
    -- formato antiguo en texto plano
    if text:sub(1, 5) == "FHP1;" then
        local t, why = Deserialize(text)
        return t and "Importado" or nil, t or why
    end
    if text:sub(1, #EXPORT_HEADER) ~= EXPORT_HEADER then
        return nil, "no es un perfil de Frame Health/Porcent"
    end
    local data = text:sub(#EXPORT_HEADER + 1)
    if #data < 6 or (#data - 4) % 2 ~= 0 then return nil, "el texto está incompleto" end
    local sum = 0
    for i = 1, 4 do
        local v = B64DEC[data:sub(i, i)]
        if not v then return nil, "el texto está dañado" end
        sum = sum * 64 + v
    end
    local codes = {}
    for i = 5, #data, 2 do
        local hi, lo = B64DEC[data:sub(i, i)], B64DEC[data:sub(i + 1, i + 1)]
        if not hi or not lo then return nil, "el texto está dañado" end
        codes[#codes + 1] = hi * 64 + lo
    end
    local payload = LZWDecompress(codes)
    if not payload or Checksum(payload) ~= sum then
        return nil, "el texto está incompleto o dañado (¿se copió entero?)"
    end
    local name, ser = payload:match("^([^\n]*)\n(.*)$")
    if not ser then return nil, "el texto está dañado" end
    local t, why = Deserialize(ser)
    if not t then return nil, why end
    return name, t
end

-- Aplica unos ajustes (perfil cargado, importado o recibido)
local function ApplySettings(t)
    if InCombat() then
        print("|cffff0000Frame Health/Porcent:|r no se puede cargar un perfil en combate.")
        return false
    end
    local db = FrameHealthPorcentDB
    for k in pairs(PROFILE_KEYS) do
        if t[k] ~= nil then db[k] = t[k] end
    end
    local frames = { Player = PlayerFrame, Target = TargetFrame, Focus = FocusFrame, TargetTarget = GetToTFrame() }
    for _, k in ipairs(POS_KEYS) do
        db[k] = CopyPos(t[k])
        local f = frames[k]
        if f then
            if db[k] then ApplyPointData(f, db[k]) elseif defaultPoints[k] then ApplyPointData(f, defaultPoints[k]) end
            -- las posiciones las guarda el addon, no la caché de interfaz del juego
            if f.SetUserPlaced and f:IsMovable() then f:SetUserPlaced(false) end
        end
    end
    if not db.CastBar and CastingBarFrame and defaultPoints.CastBar then
        ApplyPointData(CastingBarFrame, defaultPoints.CastBar)
    end
    ApplyScales()
    ApplyPlayerStyle(db.playerStyle)
    FHP_ApplyTextOffsets()
    PlaceCombatGlow()
    ApplyCastBar()
    UpdateAll()
    if FHP_RefreshOptions then FHP_RefreshOptions() end
    return true
end

-- ---------- Perfiles incluidos en el addon ----------
-- No se pueden borrar ni sobrescribir. Las posiciones que faltan
-- (por ejemplo el Target del Target) vuelven a la de Blizzard.
local PRESET_ORDER = { "Por defecto", "Heal", "DPS/Tank" }
-- Perfiles diseñados por Crok (sacados de sus cadenas !FHP:1!).
-- Las posiciones que no aparecen vuelven a la de Blizzard.
local PRESETS = {
    ["Por defecto"] = {
        playerScale = 1, targetScale = 1, focusScale = 1, totScale = 1,
        playerStyle = "DH", textMode = "corto", playerTextY = 0, playerBarY = -1,
        glowOffX = 0, glowOffY = 0, showToTText = false,
        castbarShow = true, castbarMove = true, castbarScale = 1,
        -- sin posiciones: todos los frames en su sitio de Blizzard
    },
    ["Heal"] = {
        playerScale = 1, targetScale = 1, focusScale = 1, totScale = 1,
        playerStyle = "BLIZZ", textMode = "corto", playerTextY = 0, playerBarY = -1,
        glowOffX = 0, glowOffY = 0, showToTText = false,
        castbarShow = true, castbarMove = true, castbarScale = 1,
        Player       = { "BOTTOM", "UIParent", "BOTTOM", -308.82, 131.64 },
        Target       = { "BOTTOM", "UIParent", "BOTTOM", 311.45, 138.18 },
        Focus        = { "LEFT", "UIParent", "LEFT", 308.27, -234.18 },
        TargetTarget = { "BOTTOM", "UIParent", "BOTTOM", 412.5, 224.18 },
        CastBar      = { "BOTTOM", "UIParent", "BOTTOM", -307.55, 241.18 },
    },
    ["DPS/Tank"] = {
        playerScale = 1, targetScale = 1, focusScale = 1, totScale = 1,
        playerStyle = "BLIZZ", textMode = "corto", playerTextY = 0, playerBarY = -1,
        glowOffX = 0, glowOffY = 0, showToTText = false,
        castbarShow = false, castbarMove = true, castbarScale = 1,
        Player       = { "CENTER", "UIParent", "CENTER", -319.91, -207.45 },
        Target       = { "CENTER", "UIParent", "CENTER", 285.91, -211.27 },
        Focus        = { "LEFT", "UIParent", "LEFT", 290.82, -208 },
        TargetTarget = { "CENTER", "UIParent", "CENTER", 355.27, -137.5 },
        CastBar      = { "BOTTOM", "UIParent", "BOTTOM", -307.55, 241.18 },
    },
}

local function IsPreset(name) return name and PRESETS[name] ~= nil end

local function LoadPreset(name)
    local t = PRESETS[name]
    if not t then return false end
    -- copia, para que el perfil incluido nunca se modifique
    local c = {}
    for k, v in pairs(t) do c[k] = type(v) == "table" and CopyPos(v) or v end
    return ApplySettings(c)
end

local function ProfileNames()
    local list = {}
    for name in pairs(FrameHealthPorcentProfiles or {}) do table.insert(list, name) end
    table.sort(list)
    return list
end

local function CleanName(name)
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[;|%^]", "")
    if name == "" then return nil end
    return name:sub(1, 40)
end

-- ---------- Envío por mensaje de addon (otros jugadores con el addon) ----------
local COMM = "FHP"
local incoming = {}

StaticPopupDialogs["FHP_PROFILE_RECEIVED"] = {
    text = "|cffff7d0a%s|r te ha enviado un perfil de Frame Health/Porcent.\nSe guardará como \"%s\". ¿Aceptar?",
    button1 = "Guardar",
    button2 = "Rechazar",
    OnAccept = function(self, data)
        if data and data.settings then
            FrameHealthPorcentProfiles[data.name] = data.settings
            print("|cffffff00Perfil guardado:|r |cff00ff00" .. data.name .. "|r  (cárgalo en /fhp perfiles)")
            if FHP_RefreshProfiles then FHP_RefreshProfiles() end
        end
    end,
    timeout = 60, whileDead = 1, hideOnEscape = 1,
}
StaticPopupDialogs["FHP_PROFILE_DELETE"] = {
    text = "¿Borrar el perfil \"%s\"? No se puede deshacer.",
    button1 = "Borrar",
    button2 = "Cancelar",
    OnAccept = function(self, data)
        if data then
            FrameHealthPorcentProfiles[data] = nil
            print("|cffffff00Perfil borrado:|r " .. data)
            if FHP_RefreshProfiles then FHP_RefreshProfiles() end
        end
    end,
    timeout = 0, whileDead = 1, hideOnEscape = 1,
}

local function SendProfile(target, name)
    target = CleanName(target)
    if not target then return false, "escribe el nombre del jugador" end
    local data = EncodeProfile(CleanName(name) or "Perfil", Snapshot())
    local id = tostring(math.random(1000, 9999))
    local size = 220
    local n = math.ceil(#data / size)
    for i = 1, n do
        local chunk = data:sub((i - 1) * size + 1, i * size)
        -- separador "^": no aparece en la cadena exportada
        SendAddonMessage(COMM, id .. "^" .. i .. "^" .. n .. "^" .. chunk, "WHISPER", target)
    end
    return true
end

local comm = CreateFrame("Frame")
comm:RegisterEvent("CHAT_MSG_ADDON")
comm:SetScript("OnEvent", function(self, event, prefix, msg, channel, sender)
    if prefix ~= COMM or channel ~= "WHISPER" or not FrameHealthPorcentProfiles then return end
    local id, i, n, chunk = msg:match("^(%d+)%^(%d+)%^(%d+)%^(.*)$")
    i, n = tonumber(i), tonumber(n)
    if not id or not i or not n or n > 30 then return end
    local key = sender .. ":" .. id
    local buf = incoming[key] or { parts = {}, got = 0 }
    incoming[key] = buf
    if not buf.parts[i] then buf.parts[i] = chunk; buf.got = buf.got + 1 end
    if buf.got < n then return end
    incoming[key] = nil
    local label, settings = DecodeProfile(table.concat(buf.parts))
    if not label then return end
    local name = CleanName(label .. " (de " .. sender .. ")") or ("Perfil de " .. sender)
    StaticPopup_Show("FHP_PROFILE_RECEIVED", sender, name, { name = name, settings = settings })
end)

-- ---------- Panel "Perfiles" ----------
local profPanel = CreateFrame("Frame", "FHP_ProfilesPanel", UIParent)
profPanel.name = "Perfiles"
profPanel.parent = "Frame Health/Porcent"
profPanel:Hide()

local pp = {}
local profContent

local function Status(msg, ok)
    if pp.status then pp.status:SetText((ok and "|cff00ff00" or "|cffff4040") .. msg .. "|r") end
end

local function PPButton(label, w, point, rel, relPoint, x, y, onClick)
    local b = CreateFrame("Button", nil, profContent, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetPoint(point, rel, relPoint, x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    return b
end

local function PPEdit(name, w, point, rel, relPoint, x, y)
    local e = CreateFrame("EditBox", "FHP_PP" .. name, profContent, "InputBoxTemplate")
    e:SetSize(w, 20)
    e:SetPoint(point, rel, relPoint, x, y)
    e:SetAutoFocus(false)
    e:SetMaxLetters(40)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return e
end

local function BuildProfilesPanel()
    profContent = FHP_MakeScrollArea(profPanel, "FHP_ProfilesScroll", 640)
    local title = profContent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cffff7d0aPerfiles|r")
    local sub = profContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    sub:SetWidth(370)
    sub:SetJustifyH("LEFT")
    sub:SetText("Guarda tus ajustes (estilo, posiciones, escalas, textos, borde y barras de lanzamiento) y compártelos.")

    -- Guardar / cargar / borrar
    local h1 = profContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    h1:SetPoint("TOPLEFT", 12, -64)
    h1:SetText("Mis perfiles")

    local dd = CreateFrame("Frame", "FHP_ProfileDropDown", profContent, "UIDropDownMenuTemplate")
    dd:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", -16, -6)
    UIDropDownMenu_SetWidth(dd, 200)
    pp.dd = dd
    UIDropDownMenu_Initialize(dd, function(self, level)
        local hdr = UIDropDownMenu_CreateInfo()
        hdr.text = "Incluidos en el addon"; hdr.isTitle = true; hdr.notCheckable = true
        UIDropDownMenu_AddButton(hdr, level)
        for _, name in ipairs(PRESET_ORDER) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = "|cffff7d0a" .. name .. "|r"
            info.checked = (pp.selected == name)
            info.func = function()
                pp.selected = name
                pp.name:SetText(name)
                UIDropDownMenu_SetText(dd, name)
                CloseDropDownMenus()
            end
            UIDropDownMenu_AddButton(info, level)
        end
        local hdr2 = UIDropDownMenu_CreateInfo()
        hdr2.text = "Mis perfiles"; hdr2.isTitle = true; hdr2.notCheckable = true
        UIDropDownMenu_AddButton(hdr2, level)
        local names = ProfileNames()
        if #names == 0 then
            local info = UIDropDownMenu_CreateInfo()
            info.text = "(no hay perfiles guardados)"; info.disabled = true; info.notCheckable = true
            UIDropDownMenu_AddButton(info, level)
        end
        for _, name in ipairs(names) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = name
            info.checked = (pp.selected == name)
            info.func = function()
                pp.selected = name
                pp.name:SetText(name)
                UIDropDownMenu_SetText(dd, name)
                CloseDropDownMenus()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    local quick = profContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    quick:SetPoint("TOPLEFT", 14, -122)
    quick:SetText("Rápido:")
    local qx = 0
    for _, name in ipairs(PRESET_ORDER) do
        local w = (name == "Por defecto") and 86 or 72
        PPButton(name, w, "LEFT", quick, "RIGHT", 6 + qx, 0, function()
            if LoadPreset(name) then
                pp.selected = name
                pp.name:SetText(name)
                UIDropDownMenu_SetText(dd, name)
                Status("Perfil incluido \"" .. name .. "\" cargado.", true)
            end
        end)
        qx = qx + w + 4
    end

    local nameLabel = profContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    nameLabel:SetPoint("TOPLEFT", 14, -156)
    nameLabel:SetText("Nombre:")
    pp.name = PPEdit("Name", 200, "LEFT", nameLabel, "RIGHT", 12, 0)

    PPButton("Guardar actual", 116, "TOPLEFT", profContent, "TOPLEFT", 12, -182, function()
        local name = CleanName(pp.name:GetText())
        if not name then return Status("Escribe un nombre para el perfil.") end
        if IsPreset(name) then return Status("\"" .. name .. "\" es un perfil incluido: guárdalo con otro nombre.") end
        FrameHealthPorcentProfiles[name] = Snapshot()
        pp.selected = name
        UIDropDownMenu_SetText(dd, name)
        Status("Perfil \"" .. name .. "\" guardado.", true)
    end)
    PPButton("Cargar", 84, "TOPLEFT", profContent, "TOPLEFT", 132, -182, function()
        local name = CleanName(pp.name:GetText()) or pp.selected
        if IsPreset(name) then
            if LoadPreset(name) then Status("Perfil incluido \"" .. name .. "\" cargado.", true) end
            return
        end
        local t = name and FrameHealthPorcentProfiles[name]
        if not t then return Status("Elige un perfil de la lista.") end
        if ApplySettings(t) then Status("Perfil \"" .. name .. "\" cargado.", true) end
    end)
    PPButton("Borrar", 84, "TOPLEFT", profContent, "TOPLEFT", 220, -182, function()
        local name = CleanName(pp.name:GetText()) or pp.selected
        if IsPreset(name) then return Status("Los perfiles incluidos no se pueden borrar.") end
        if not name or not FrameHealthPorcentProfiles[name] then return Status("Elige un perfil de la lista.") end
        StaticPopup_Show("FHP_PROFILE_DELETE", name, nil, name)
    end)

    -- Compartir como texto
    local h2 = profContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    h2:SetPoint("TOPLEFT", 12, -226)
    h2:SetText("Compartir como texto")
    local help = profContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -4)
    help:SetWidth(370)
    help:SetJustifyH("LEFT")
    help:SetText("Exportar: copia la cadena con Ctrl+C y compártela (Discord, web...), como en WeakAuras o ElvUI.  Importar: pega la cadena (Ctrl+V) y pulsa Importar; se guarda con el nombre que trae, sin sobrescribir los tuyos.")

    local box = CreateFrame("Frame", nil, profContent)
    box:SetPoint("TOPLEFT", 12, -296)
    box:SetSize(370, 110)
    box:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                      tile = true, tileSize = 16, edgeSize = 16,
                      insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    box:SetBackdropColor(0, 0, 0, 0.8)
    local sf = CreateFrame("ScrollFrame", "FHP_ProfileScroll", box, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 8, -8)
    sf:SetPoint("BOTTOMRIGHT", -28, 8)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetFontObject(ChatFontNormal)
    eb:SetWidth(330)
    eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sf:SetScrollChild(eb)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() eb:SetFocus() end)
    pp.text = eb

    PPButton("Exportar ajustes actuales", 180, "TOPLEFT", box, "BOTTOMLEFT", 0, -6, function()
        eb:SetText(EncodeProfile(CleanName(pp.name:GetText()) or (UnitName("player") .. " - Frame Health"), Snapshot()))
        eb:SetFocus()
        eb:HighlightText()
        Status("Texto listo: pulsa Ctrl+C para copiarlo.", true)
    end)
    PPButton("Importar", 100, "TOPLEFT", box, "BOTTOMLEFT", 186, -6, function()
        local label, t = DecodeProfile(eb:GetText())
        if not label then return Status("No se pudo importar: " .. tostring(t) .. ".") end
        -- nombre del perfil que viene en la cadena; si ya existe, no se sobrescribe
        local base = CleanName(label) or "Importado"
        if IsPreset(base) then base = base .. " (importado)" end
        local name, n = base, 2
        while FrameHealthPorcentProfiles[name] do name = base .. " (" .. n .. ")"; n = n + 1 end
        FrameHealthPorcentProfiles[name] = t
        pp.selected = name
        pp.name:SetText(name)
        UIDropDownMenu_SetText(dd, name)
        Status("Importado como \"" .. name .. "\". Pulsa Cargar para usarlo.", true)
    end)

    -- Enviar a un jugador
    local h3 = profContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    h3:SetPoint("TOPLEFT", 12, -452)
    h3:SetText("Enviar a un jugador (necesita tener el addon)")
    local tl = profContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    tl:SetPoint("TOPLEFT", 14, -476)
    tl:SetText("Jugador:")
    pp.target = PPEdit("Target", 120, "LEFT", tl, "RIGHT", 12, 0)
    PPButton("Usar mi objetivo", 120, "LEFT", pp.target, "RIGHT", 8, 0, function()
        if UnitExists("target") and UnitIsPlayer("target") then
            pp.target:SetText(UnitName("target"))
        else
            Status("Selecciona a un jugador como objetivo.")
        end
    end)
    PPButton("Enviar mis ajustes", 130, "TOPLEFT", profContent, "TOPLEFT", 12, -502, function()
        local ok, why = SendProfile(pp.target:GetText(), pp.name:GetText())
        if ok then
            Status("Enviado a " .. pp.target:GetText() .. ". Le aparecerá un aviso para aceptarlo.", true)
        else
            Status(why .. ".")
        end
    end)

    pp.status = profContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    pp.status:SetPoint("TOPLEFT", 12, -538)
    pp.status:SetWidth(370)
    pp.status:SetJustifyH("LEFT")
end

function FHP_RefreshProfiles()
    if pp.dd then UIDropDownMenu_SetText(pp.dd, pp.selected or "Elegir perfil...") end
end

profPanel:SetScript("OnShow", function(self)
    if not self.built then
        BuildProfilesPanel()
        self.built = true
    end
    FHP_RefreshProfiles()
end)

if InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(profPanel)
end

function FHP_LoadProfileByName(arg)
    local alias = { defecto = "Por defecto", ["por defecto"] = "Por defecto", heal = "Heal",
                    dps = "DPS/Tank", tank = "DPS/Tank", ["dps/tank"] = "DPS/Tank" }
    local name = alias[arg]
    if name then return LoadPreset(name) end
    for n, t in pairs(FrameHealthPorcentProfiles or {}) do
        if string.lower(n) == arg then return ApplySettings(t) end
    end
    return false
end

function FHP_OpenProfiles()
    InterfaceOptionsFrame_OpenToCategory(profPanel)
    InterfaceOptionsFrame_OpenToCategory(profPanel)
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
-- COMPATIBILIDAD CON ElvUI
-- ElvUI puede ocultar los frames de Blizzard (Player/Target/Focus)
-- aunque sus propios marcos estén desactivados. Este addon trabaja
-- sobre los frames de Blizzard, así que se avisa de qué opción cambiar.
-- =====================================================

local elvCheck = CreateFrame("Frame")
elvCheck:RegisterEvent("PLAYER_ENTERING_WORLD")
elvCheck:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_ENTERING_WORLD")
    local waited = 0
    self:SetScript("OnUpdate", function(f, e)
        waited = waited + e
        if waited < 3 then return end          -- dejar que ElvUI termine de cargar
        f:SetScript("OnUpdate", nil)
        if not (IsAddOnLoaded and IsAddOnLoaded("ElvUI")) then return end
        local hidden = {}
        local check = { { PlayerFrame, "Player" }, { TargetFrame, "Target" }, { FocusFrame, "Focus" } }
        for _, c in ipairs(check) do
            if c[1] and c[1]:GetParent() ~= UIParent then table.insert(hidden, c[2]) end
        end
        if #hidden == 0 then return end
        print("|cffff7d0aFrame Health/Porcent:|r ElvUI está ocultando los frames de Blizzard (" .. table.concat(hidden, ", ") .. ").")
        print("  Para usar este addon: |cffffff00/ec|r > |cffffff00UnitFrames|r > |cffffff00General|r > |cffffff00Disabled Blizzard Frames|r")
        print("  y desmarca Player, Target y Focus. Después |cffffff00/reload|r.")
        print("  (O desactiva el módulo UnitFrames de ElvUI entero: |cffffff00/ec|r > UnitFrames > Enable.)")
    end)
end)

local autoWatch = CreateFrame("Frame")
autoWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
autoWatch:SetScript("OnEvent", function()
    if FrameHealthPorcentDB and FrameHealthPorcentDB.playerStyle == "AUTO" and FHP_ReapplyStyle then
        FHP_ReapplyStyle()
    end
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

    if CastingBarFrame then
        defaultPoints.CastBar = GetPointData(CastingBarFrame)
        CreateMover(CastingBarFrame, "CastBar")
        ApplyCastBar()
    end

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
    if FrameHealthPorcentDB.castbarMove == nil then FrameHealthPorcentDB.castbarMove = true end
    if FrameHealthPorcentDB.castbarShow == nil then FrameHealthPorcentDB.castbarShow = true end
    if FrameHealthPorcentDB.focusCastJoin == nil then FrameHealthPorcentDB.focusCastJoin = true end
    if FrameHealthPorcentDB.portrait3D == nil then FrameHealthPorcentDB.portrait3D = true end
    if FrameHealthPorcentDB.gridOnUnlock == nil then FrameHealthPorcentDB.gridOnUnlock = true end
    FrameHealthPorcentDB.gridSize = FrameHealthPorcentDB.gridSize or 64
    FrameHealthPorcentDB.castbarScale = FrameHealthPorcentDB.castbarScale or 1
    FrameHealthPorcentProfiles = FrameHealthPorcentProfiles or {}

    InitAddon()
end)
