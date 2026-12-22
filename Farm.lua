--[[
    NOTURNO HUB - EXTENSÃO: ABA FARM
     Versão: 1.0.8.11
     Base: 1.0.8.10

     Novidades 1.0.8.11 (detecção de "estou jogando" igual à do Mario Hub):
       ✅ Só farma se o roster do servidor diz que VOCÊ está vivo nesta rodada
          (entrou no meio da rodada = espera a próxima, em vez de voar até o mapa)
       ✅ Morreu na rodada = não volta a farmar (antes respawnava no lobby e voava até o mapa)
       ✅ Sem roster (remote ausente): exige ferramenta ou estar DENTRO da caixa do mapa
       ✅ Status mostra o motivo ("você não está nesta rodada", "você morreu"...)

     Herdado 1.0.8.10:
       ✅ Configurações salvas/carregadas pela aba CONFIG do painel (v0.9.12+):
          velocidade, distância segura, evitar assassino, reset com mochila cheia e Auto Farm

     Herdado 1.0.8.9:
       ✅ Paleta "Noturno X-Men" (tema padrão do painel v0.9.9)

     Novidades 1.0.8.8 (integração com o painel v0.9.8):
       ✅ Espera o painel terminar de montar a aba FARM (até 60s) antes de injetar
       ✅ Sobrevive a recarregar o painel (re-injeta sozinha quando o hub é executado de novo)
       ✅ Altura da UI calculada pelo UIListLayout (sem cadeia de AutomaticSize)
       ✅ Remotes aceitos como BaseRemoteEvent (inclui UnreliableRemoteEvent)
       ✅ Erros da extensão aparecem no console com o prefixo [NOTURNO HUB]

     Herdado 1.0.8.7 (autofarm reescrito com base no do xDTaraZ):
       ✅ Moedas = peças filhas de CoinContainer que têm "CoinVisual"
       ✅ "Collected" é lido no CoinVisual (antes lia na peça e nunca marcava)
       ✅ Mapa achado como modelo do workspace com CoinContainer (ignora RegularLobby)
       ✅ Chegada em 1.5 studs, espera 0.15s e ignora a moeda por 4s
       ✅ Alvo preso há mais de 6s é ignorado (anti-travamento)
       ✅ Freia perto da moeda (velocidade = min(velocidade, dist * 20))
       ✅ Não foge do assassino se VOCÊ for o assassino
       ✅ RoundActive não fica mais travado em "false" depois do fim da rodada

     Herdado: mochila reseta no início/fim da rodada, morrer não reseta,
              injeta versão no ABOUT (Indicador 4)
]]

local HUB_NAME = "NOTURNO HUB"
local EXT_VERSION = "1.0.8.11"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ============================================================
-- PALETA
-- ============================================================
local Themes = {
    ["Noturno X-Men"] = { Main = Color3.fromRGB(12,14,34), Header = Color3.fromRGB(120,24,44),
        Button = Color3.fromRGB(24,30,76), Track = Color3.fromRGB(54,66,150),
        Accent = Color3.fromRGB(255,208,48), Text = Color3.fromRGB(228,234,255) },
    Noturno = { Main = Color3.fromRGB(28,22,40), Header = Color3.fromRGB(58,38,92),
        Button = Color3.fromRGB(48,36,72), Track = Color3.fromRGB(90,70,130),
        Accent = Color3.fromRGB(160,120,255), Text = Color3.fromRGB(235,225,255) },
    Neon = { Main = Color3.fromRGB(20,14,30), Header = Color3.fromRGB(120,60,200),
        Button = Color3.fromRGB(60,30,100), Track = Color3.fromRGB(180,120,255),
        Accent = Color3.fromRGB(220,140,255), Text = Color3.fromRGB(245,235,255) },
    Midnight = { Main = Color3.fromRGB(18,18,36), Header = Color3.fromRGB(40,40,90),
        Button = Color3.fromRGB(35,35,70), Track = Color3.fromRGB(70,70,130),
        Accent = Color3.fromRGB(120,140,255), Text = Color3.fromRGB(225,230,255) },
    Void = { Main = Color3.fromRGB(12,10,18), Header = Color3.fromRGB(35,20,55),
        Button = Color3.fromRGB(28,20,42), Track = Color3.fromRGB(65,45,95),
        Accent = Color3.fromRGB(150,100,255), Text = Color3.fromRGB(220,210,240) },
    ["Blood Moon"] = { Main = Color3.fromRGB(25,0,0), Header = Color3.fromRGB(120,0,0),
        Button = Color3.fromRGB(50,0,0), Track = Color3.fromRGB(80,0,0),
        Accent = Color3.fromRGB(255,10,10), Text = Color3.fromRGB(255,180,180) },
    Christmas = { Main = Color3.fromRGB(5,25,10), Header = Color3.fromRGB(15,80,30),
        Button = Color3.fromRGB(10,50,20), Track = Color3.fromRGB(150,20,20),
        Accent = Color3.fromRGB(255,50,50), Text = Color3.fromRGB(200,255,200) },
    Halloween = { Main = Color3.fromRGB(15,5,20), Header = Color3.fromRGB(60,10,80),
        Button = Color3.fromRGB(30,5,40), Track = Color3.fromRGB(120,60,0),
        Accent = Color3.fromRGB(255,120,0), Text = Color3.fromRGB(255,220,150) },
    Valentine = { Main = Color3.fromRGB(45,5,25), Header = Color3.fromRGB(120,20,60),
        Button = Color3.fromRGB(70,10,40), Track = Color3.fromRGB(180,40,90),
        Accent = Color3.fromRGB(255,105,180), Text = Color3.fromRGB(255,210,230) },
}

-- ============================================================
-- BOOT (re-executável: roda de novo se o painel for recarregado)
-- ============================================================
local genv = (type(getgenv) == "function" and getgenv()) or _G

local function Boot()
local Dead = false
if type(genv.__NoturnoFarmStop) == "function" then
    pcall(genv.__NoturnoFarmStop)
end

local ScreenGui, Main, PagesContainer, FarmPage, AboutPage
local deadline = os.clock() + 60
local warned = false
repeat
    ScreenGui = PlayerGui:FindFirstChild("NoturnoHub") or PlayerGui:FindFirstChild("HelloKittyHub")
    Main = ScreenGui and ScreenGui:FindFirstChild("Main")
    PagesContainer = Main and Main:FindFirstChild("PagesContainer")
    FarmPage = PagesContainer and PagesContainer:FindFirstChild("FARM")
    if FarmPage and FarmPage:FindFirstChild("Rows") then break end
    if not warned then
        warned = true
        print("[" .. HUB_NAME .. "] Farm: aguardando o painel montar a aba FARM...")
    end
    task.wait(0.25)
until os.clock() > deadline

if not (ScreenGui and Main and PagesContainer and FarmPage) then
    warn("[" .. HUB_NAME .. "] Farm: painel/aba FARM não encontrados após 60s. Execute o painel primeiro.")
    return
end
AboutPage = PagesContainer:FindFirstChild("ABOUT")

for _, host in ipairs({ FarmPage, FarmPage:FindFirstChild("Rows") }) do
    for _, child in ipairs(host:GetChildren()) do
        if child.Name == "FarmExtensionMarker" or child.Name == "FarmDLC_Layout" then
            child:Destroy()
        end
    end
end

local function Create(className, properties, parent)
    local obj = Instance.new(className)
    for k,v in pairs(properties) do obj[k] = v end
    obj.Parent = parent
    return obj
end

Create("Folder", { Name = "FarmExtensionMarker" }, FarmPage)

-- ============================================================
-- TEMA
-- ============================================================
local function ColorDistance(a, b)
    return math.sqrt((a.R-b.R)^2 + (a.G-b.G)^2 + (a.B-b.B)^2)
end
local function DetectThemeName()
    local mc = Main.BackgroundColor3
    local bestName, bestDist = "Noturno", math.huge
    for name, palette in pairs(Themes) do
        local d = ColorDistance(mc, palette.Main)
        if d < bestDist then bestName, bestDist = name, d end
    end
    return bestName
end

local CurrentThemeName = DetectThemeName()
local Theme = Themes[CurrentThemeName] or Themes.Noturno

local AllUIElements = {}
local function Register(entry) table.insert(AllUIElements, entry) end

local AboutCard = nil
local AboutCardStroke = nil
local AboutTitle = nil
local AboutVersion = nil

local function ApplyThemeToEntry(entry)
    local o = entry.Obj
    if not o or not o.Parent then return end
    if entry.Type == "Header" then
        o.TextColor3 = Theme.Text
    elseif entry.Type == "Divider" then
        o.BackgroundColor3 = Theme.Track
    elseif entry.Type == "ToggleRow" then
        o.BackgroundColor3 = Theme.Button
        if entry.Label then entry.Label.TextColor3 = Theme.Text end
        if entry.Track then
            local isOn = entry.Track:GetAttribute("Active") == true
            entry.Track.BackgroundColor3 = isOn and Theme.Header or Theme.Track
            local stroke = entry.Track:FindFirstChildOfClass("UIStroke")
            if stroke then
                stroke.Color = Theme.Accent
                stroke.Transparency = isOn and 0.3 or 0.7
            end
        end
    elseif entry.Type == "Slider" then
        o.BackgroundColor3 = Theme.Button
        if entry.Label then entry.Label.TextColor3 = Theme.Text end
        if entry.Bar then entry.Bar.BackgroundColor3 = Theme.Track end
    elseif entry.Type == "BagProgress" then
        o.BackgroundColor3 = Theme.Button
        if entry.Title then entry.Title.TextColor3 = Theme.Text end
        if entry.Bg then entry.Bg.BackgroundColor3 = Theme.Track end
    elseif entry.Type == "Status" then
        o.TextColor3 = Theme.Text
    end
end

local function ReapplyTheme()
    for _, entry in ipairs(AllUIElements) do
        pcall(ApplyThemeToEntry, entry)
    end
    if AboutCard and AboutCard.Parent then AboutCard.BackgroundColor3 = Theme.Button end
    if AboutCardStroke and AboutCardStroke.Parent then AboutCardStroke.Color = Theme.Accent end
    if AboutTitle and AboutTitle.Parent then AboutTitle.TextColor3 = Theme.Text end
    if AboutVersion and AboutVersion.Parent then AboutVersion.TextColor3 = Theme.Accent end
end

-- ============================================================
-- INJEÇÃO NO ABOUT
-- ============================================================
local function FindAboutRows()
    if not AboutPage then
        AboutPage = PagesContainer and PagesContainer:FindFirstChild("ABOUT")
    end
    if not AboutPage then return nil end
    return AboutPage:FindFirstChild("Rows")
end

local function FindEmptySlotInRows(rows)
    if not rows then return nil end
    local lines = {}
    for _, child in ipairs(rows:GetChildren()) do
        if child:IsA("Frame") then
            local layout = child:FindFirstChildOfClass("UIListLayout")
            if layout and layout.FillDirection == Enum.FillDirection.Horizontal then
                table.insert(lines, child)
            end
        end
    end
    table.sort(lines, function(a,b) return a.LayoutOrder < b.LayoutOrder end)

    for _, line in ipairs(lines) do
        for _, card in ipairs(line:GetChildren()) do
            if card:IsA("Frame") then
                local injectedBy = card:GetAttribute("InjectedBy")
                if not injectedBy or injectedBy == "Farm" then
                    local hasText = false
                    for _, desc in ipairs(card:GetDescendants()) do
                        if desc:IsA("TextLabel") and desc.Text and desc.Text ~= "" then
                            hasText = true
                            break
                        end
                    end
                    if not hasText then
                        return card
                    end
                end
            end
        end
    end
    return nil
end

local function CreateAboutCard(rows)
    if not rows then return nil end
    local card = Create("Frame", {
        Size = UDim2.new(0.47,0,0,70),
        BackgroundColor3 = Theme.Button,
        BorderSizePixel = 0,
        LayoutOrder = 970,
    }, rows)
    Create("UICorner", { CornerRadius = UDim.new(0,8) }, card)
    local stroke = Create("UIStroke", { Color = Theme.Accent, Thickness = 1.2, Transparency = 0.5 }, card)
    return card, stroke
end

local function FillAboutCard(card, stroke)
    if not card or not card.Parent then return end
    for _, child in ipairs(card:GetChildren()) do
        if child:IsA("TextLabel") then child:Destroy() end
    end
    card:SetAttribute("InjectedBy", "Farm")

    AboutTitle = Create("TextLabel", {
        Size = UDim2.new(1,0,0,26),
        Position = UDim2.fromOffset(0,12),
        BackgroundTransparency = 1,
        Text = "💰 Farm",
        TextColor3 = Theme.Text,
        TextSize = 14,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Center
    }, card)

    AboutVersion = Create("TextLabel", {
        Size = UDim2.new(1,0,0,20),
        Position = UDim2.fromOffset(0,38),
        BackgroundTransparency = 1,
        Text = "Versão: " .. EXT_VERSION,
        TextColor3 = Theme.Accent,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Center
    }, card)

    AboutCard = card
    AboutCardStroke = stroke
end

local function InjectAboutVersion()
    local rows = FindAboutRows()
    if not rows then return end
    if AboutCard and AboutCard.Parent then
        if AboutVersion and AboutVersion.Parent then
            AboutVersion.Text = "Versão: " .. EXT_VERSION
            AboutVersion.TextColor3 = Theme.Accent
        end
        if AboutTitle and AboutTitle.Parent then AboutTitle.TextColor3 = Theme.Text end
        if AboutCardStroke and AboutCardStroke.Parent then AboutCardStroke.Color = Theme.Accent end
        if AboutCard then AboutCard.BackgroundColor3 = Theme.Button end
        return
    end
    local slot = FindEmptySlotInRows(rows)
    local stroke
    if slot then
        stroke = slot:FindFirstChildOfClass("UIStroke")
        FillAboutCard(slot, stroke)
        print("[" .. HUB_NAME .. "] Indicador Farm injetado em slot existente.")
    else
        local newCard, newStroke = CreateAboutCard(rows)
        if newCard then
            FillAboutCard(newCard, newStroke)
            print("[" .. HUB_NAME .. "] Indicador Farm criado em novo card.")
        end
    end
end

local function RemoveAboutInjection()
    if AboutCard and AboutCard.Parent then AboutCard:Destroy() end
    AboutCard = nil
    AboutCardStroke = nil
    AboutTitle = nil
    AboutVersion = nil
end

-- ============================================================
-- CONSTANTES DO FARM (valores do autofarm do xDTaraZ)
-- ============================================================
local FARM = {
    Arrive = 1.5,         -- distância para considerar "chegou"
    Brake = 20,           -- freia: velocidade = min(FarmSpeed, dist * Brake)
    Settle = 0.15,        -- espera depois de chegar
    SkipTime = 4,         -- segundos ignorando uma moeda já visitada
    TargetTimeout = 6,    -- alvo preso há mais que isso é ignorado
    SafetyRecheck = 0.4,  -- reavalia o assassino a cada X segundos
    EndedBlock = 10,      -- segundos que "round encerrado" bloqueia o farm
    RosterEvery = 1,      -- segundos entre consultas ao roster (quem está jogando)
}
local LOBBY_NAME = "RegularLobby"

-- ============================================================
-- HELPERS
-- ============================================================
local function GetRoot(player)
    local p = player or LocalPlayer
    local char = p.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function GetHumanoid(player)
    local p = player or LocalPlayer
    local char = p.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function HasKnife(player)
    local char = player.Character
    local backpack = player:FindFirstChild("Backpack")
    return ((char and char:FindFirstChild("Knife"))
        or (backpack and backpack:FindFirstChild("Knife"))) and true or false
end

-- Mapa = modelo do workspace (que não é o lobby) com um CoinContainer dentro
local function GetMap()
    for _, child in ipairs(workspace:GetChildren()) do
        if child:IsA("Model") and child.Name ~= LOBBY_NAME and child:FindFirstChild("CoinContainer") then
            return child
        end
    end
    local map = workspace:FindFirstChild("Map")
    if map and map:IsA("Model") and map:FindFirstChild("CoinContainer", true) then
        return map
    end
    return nil
end

local function GetCoinContainer()
    local map = GetMap()
    if map then
        local c = map:FindFirstChild("CoinContainer", true)
        if c then return c end
    end
    local lobby = workspace:FindFirstChild(LOBBY_NAME)
    local c = workspace:FindFirstChild("CoinContainer", true)
    if c and not (lobby and c:IsDescendantOf(lobby)) then return c end
    return nil
end

local function HasRoundTool()
    local char = LocalPlayer.Character
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    local hasKnife = (char and char:FindFirstChild("Knife"))
        or (backpack and backpack:FindFirstChild("Knife"))
    local hasGun = (char and char:FindFirstChild("Gun"))
        or (backpack and backpack:FindFirstChild("Gun"))
    return hasKnife or hasGun
end

-- dentro da caixa do mapa (margem pequena) — só é usado se o roster não estiver disponível
local function IsInsideMap(root)
    local map = GetMap()
    if not map then return false end
    local ok, cf, size = pcall(function() return map:GetBoundingBox() end)
    if not ok or typeof(cf) ~= "CFrame" or typeof(size) ~= "Vector3" then return false end
    local rel = cf:PointToObjectSpace(root.Position)
    return math.abs(rel.X) <= size.X / 2 + 15
        and math.abs(rel.Y) <= size.Y / 2 + 40
        and math.abs(rel.Z) <= size.Z / 2 + 15
end

local RoundActive = nil
local RoundEndedAt = 0
local DiedThisRound = false

-- roster do servidor: quem está jogando esta rodada (mesma fonte do Mario Hub)
local Roster = {}
local RosterValid = false
local RosterFetchedAt = 0
local RosterBusy = false
local RosterBusyAt = 0

local function RefreshRoster(force)
    if RosterBusy and os.clock() - RosterBusyAt < 5 then return end
    if not force and os.clock() - RosterFetchedAt < FARM.RosterEvery then return end
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local gameplay = remotes and remotes:FindFirstChild("Gameplay")
    local rf = gameplay and gameplay:FindFirstChild("GetCurrentPlayerData")
    if not rf or not rf:IsA("RemoteFunction") then return end
    RosterBusy = true
    RosterBusyAt = os.clock()
    RosterFetchedAt = os.clock()
    task.spawn(function()
        local ok, roster = pcall(function() return rf:InvokeServer() end)
        if ok and type(roster) == "table" then
            Roster = roster
            RosterValid = true
        end
        RosterBusy = false
    end)
end

local function MyRosterEntry()
    return Roster[LocalPlayer.Name] or Roster[LocalPlayer.UserId] or Roster[tostring(LocalPlayer.UserId)]
end

local function IsInActiveRound()
    local hum = GetHumanoid()
    if not hum or hum.Health <= 0 then
        return false, "morto"
    end
    local root = GetRoot()
    if not root then
        return false, "sem personagem"
    end
    if not GetCoinContainer() then
        return false, "fora de partida"
    end
    -- "round encerrado" só bloqueia por alguns segundos (evita travar para sempre)
    if RoundActive == false and os.clock() - RoundEndedAt < FARM.EndedBlock then
        return false, "round encerrado"
    end
    if DiedThisRound then
        return false, "você morreu — aguardando a próxima rodada"
    end
    -- fonte principal: o servidor diz se VOCÊ está vivo nesta rodada
    if RosterValid then
        local entry = MyRosterEntry()
        if entry and not entry.Dead then
            return true, "em partida"
        end
        if entry and entry.Dead then
            return false, "você está morto nesta rodada"
        end
        return false, "você não está nesta rodada (aguardando a próxima)"
    end
    -- sem roster: precisa ter ferramenta da rodada ou estar DENTRO do mapa
    if HasRoundTool() then
        return true, "em partida (tem ferramenta)"
    end
    if IsInsideMap(root) then
        return true, "em partida (dentro do mapa)"
    end
    return false, "aguardando início da rodada"
end

-- ============================================================
-- NOCLIP FARM
-- ============================================================
local FarmNoclipActive = false
local FarmNoclipSaved = {}
local FarmNoclipConn = nil

local function ApplyFarmNoclip()
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if FarmNoclipSaved[part] == nil then
                FarmNoclipSaved[part] = part.CanCollide
            end
            part.CanCollide = false
        end
    end
end

local function RestoreFarmNoclip()
    for part, original in pairs(FarmNoclipSaved) do
        if part and part.Parent then
            part.CanCollide = original
        end
    end
    table.clear(FarmNoclipSaved)
end

local function StartFarmNoclip()
    if FarmNoclipActive then return end
    FarmNoclipActive = true
    if FarmNoclipConn then
        pcall(function() FarmNoclipConn:Disconnect() end)
    end
    FarmNoclipConn = RunService.Stepped:Connect(function()
        if not FarmNoclipActive then return end
        ApplyFarmNoclip()
    end)
    ApplyFarmNoclip()
end

local function StopFarmNoclip()
    if not FarmNoclipActive then return end
    FarmNoclipActive = false
    if FarmNoclipConn then
        pcall(function() FarmNoclipConn:Disconnect() end)
        FarmNoclipConn = nil
    end
    RestoreFarmNoclip()
end

local function SyncFarmNoclip(shouldBeOn)
    if shouldBeOn and not FarmNoclipActive then
        StartFarmNoclip()
    elseif not shouldBeOn and FarmNoclipActive then
        StopFarmNoclip()
    end
end

-- ============================================================
-- ESTADO
-- ============================================================
local FarmState = {
    Conn = nil,
    Velocity = nil,
    Attachment = nil,
    Target = nil,
    TargetSince = 0,
    WaitUntil = 0,
    LastSafetyCheck = 0,
    Skipped = {},          -- [moeda] = os.clock() da última visita
    UsesVisual = false,    -- este mapa usa CoinVisual nas moedas?
    BagCurrent = 0,
    BagMaximum = 0,
    ResetUsedThisRound = false,
    LastStatus = "",
    StealCount = 0,
    InRound = false,
    DeadButKeptBag = false,
}

local FarmSettings = {
    AutoFarm = false,
    FarmSpeed = 22,
    AvoidMurderer = true,
    MurdererRadius = 30,
    ResetWhenFull = false,
}

local FarmUI = {
    StatusLabel = nil,
    BagTitle = nil,
    BagFill = nil,
}

-- ============================================================
-- SINAIS
-- ============================================================
local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
local Gameplay = Remotes and Remotes:FindFirstChild("Gameplay")
local CoinCollected = Gameplay and Gameplay:FindFirstChild("CoinCollected")
local CoinsStarted = Gameplay and Gameplay:FindFirstChild("CoinsStarted")
local RoundStart = Gameplay and Gameplay:FindFirstChild("RoundStart")
local RoundEnd = Gameplay and Gameplay:FindFirstChild("RoundEnd")

-- ============================================================
-- LÓGICA
-- ============================================================
local function SetFarmStatus(text)
    if FarmState.LastStatus == text then return end
    FarmState.LastStatus = text
    if FarmUI.StatusLabel and FarmUI.StatusLabel.Parent then
        FarmUI.StatusLabel.Text = "Status: " .. text
    end
end

local function UpdateBagDisplay()
    local title = FarmUI.BagTitle
    local fill = FarmUI.BagFill
    if not title or not title.Parent or not fill or not fill.Parent then return end
    if FarmState.BagMaximum <= 0 then
        title.Text = "MOCHILA: aguardando..."
        fill.Size = UDim2.new(0,0,1,0)
        fill.BackgroundColor3 = Color3.fromRGB(100,255,130)
        return
    end
    local pct = math.clamp(FarmState.BagCurrent / FarmState.BagMaximum, 0, 1)
    local roundTag = ""
    if (not FarmState.InRound or FarmState.DeadButKeptBag) and FarmState.BagCurrent > 0 then
        roundTag = " ⏳"
    end
    title.Text = string.format("MOCHILA: %d/%d (%d%%)%s",
        FarmState.BagCurrent, FarmState.BagMaximum, math.floor(pct*100), roundTag)
    fill.Size = UDim2.new(pct, 0, 1, 0)
    if pct >= 1 then fill.BackgroundColor3 = Color3.fromRGB(255,45,65)
    elseif pct >= 0.75 then fill.BackgroundColor3 = Color3.fromRGB(255,170,50)
    else fill.BackgroundColor3 = Color3.fromRGB(100,255,130) end
end

local function ResetBag()
    FarmState.BagCurrent = 0
    FarmState.BagMaximum = 0
    FarmState.ResetUsedThisRound = false
    FarmState.StealCount = 0
    FarmState.DeadButKeptBag = false
    FarmState.Skipped = {}
    FarmState.UsesVisual = false
    DiedThisRound = false
    UpdateBagDisplay()
end

local function IsBagFull()
    return FarmState.BagMaximum > 0 and FarmState.BagCurrent >= FarmState.BagMaximum
end

-- Moeda viva: o "Collected" fica no CoinVisual (como no autofarm do xDTaraZ).
-- Mapas sem CoinVisual caem no atributo da própria peça.
local function IsCoinAlive(coin)
    if not coin or not coin.Parent or not coin:IsA("BasePart") then return false end
    if coin:GetAttribute("Collected") == true then return false end
    local visual = coin:FindFirstChild("CoinVisual")
    if visual then
        return visual:GetAttribute("Collected") ~= true
    end
    return not FarmState.UsesVisual
end

local function CoinList(container)
    local list = {}
    for _, c in ipairs(container:GetChildren()) do
        if c:IsA("BasePart") then table.insert(list, c) end
    end
    if #list == 0 then
        -- mapa com moedas aninhadas
        for _, c in ipairs(container:GetDescendants()) do
            if c:IsA("BasePart") and c.Name ~= "CoinVisual" then table.insert(list, c) end
        end
    end
    return list
end

local function GetMurdererRoot()
    if HasKnife(LocalPlayer) then return nil end -- se você é o assassino, não precisa fugir
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and HasKnife(p) then
            local char = p.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if root and hum and hum.Health > 0 then return root end
        end
    end
    return nil
end

local function PickFarmTarget()
    local root = GetRoot()
    if not root then return nil end
    local container = GetCoinContainer()
    if not container then return nil end

    local list = CoinList(container)
    if not FarmState.UsesVisual then
        for _, c in ipairs(list) do
            if c:FindFirstChild("CoinVisual") then
                FarmState.UsesVisual = true
                break
            end
        end
    end

    local murdererRoot = FarmSettings.AvoidMurderer and GetMurdererRoot() or nil
    local now = os.clock()
    local best, bestDist = nil, math.huge
    local safest, safestDist = nil, -math.huge

    for _, coin in ipairs(list) do
        if IsCoinAlive(coin) then
            local skippedAt = FarmState.Skipped[coin]
            local skipped = skippedAt and (now - skippedAt) < FARM.SkipTime
            if not skipped then
                local dMe = (coin.Position - root.Position).Magnitude
                if murdererRoot then
                    local dMur = (coin.Position - murdererRoot.Position).Magnitude
                    if dMur > safestDist then safest, safestDist = coin, dMur end
                    if dMur > FarmSettings.MurdererRadius and dMe < bestDist then
                        best, bestDist = coin, dMe
                    end
                elseif dMe < bestDist then
                    best, bestDist = coin, dMe
                end
            end
        end
    end
    return best or safest
end

local function StopFarm()
    if FarmState.Conn then
        pcall(function() FarmState.Conn:Disconnect() end)
        FarmState.Conn = nil
    end
    if FarmState.Velocity then
        pcall(function() FarmState.Velocity:Destroy() end)
        FarmState.Velocity = nil
    end
    if FarmState.Attachment then
        pcall(function() FarmState.Attachment:Destroy() end)
        FarmState.Attachment = nil
    end
    FarmState.Target = nil
    FarmState.WaitUntil = 0
    StopFarmNoclip()
end

local function StartFarm()
    if FarmState.Conn then return end
    if not FarmSettings.AutoFarm then return end

    local inRound, reason = IsInActiveRound()
    if not inRound then
        SetFarmStatus("aguardando entrar em partida (" .. reason .. ")")
        return
    end

    local root = GetRoot()
    local hum = GetHumanoid()
    if not root or not hum or hum.Health <= 0 then return end

    FarmState.Attachment = Instance.new("Attachment")
    FarmState.Attachment.Name = "__FarmAttachment"
    FarmState.Attachment.Parent = root

    FarmState.Velocity = Instance.new("LinearVelocity")
    FarmState.Velocity.Name = "__FarmVelocity"
    FarmState.Velocity.Attachment0 = FarmState.Attachment
    FarmState.Velocity.RelativeTo = Enum.ActuatorRelativeTo.World
    FarmState.Velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
    FarmState.Velocity.ForceLimitsEnabled = false
    FarmState.Velocity.VectorVelocity = Vector3.zero
    FarmState.Velocity.Enabled = false
    FarmState.Velocity.Parent = root

    FarmState.Conn = RunService.Heartbeat:Connect(function()
        if not FarmSettings.AutoFarm then StopFarm(); return end

        local inRound2, reason2 = IsInActiveRound()
        if not inRound2 then
            if FarmState.Velocity and FarmState.Velocity.Enabled then
                FarmState.Velocity.Enabled = false
            end
            SyncFarmNoclip(false)
            FarmState.Target = nil
            SetFarmStatus("aguardando entrar em partida (" .. reason2 .. ")")
            return
        end

        local currentRoot = GetRoot()
        local currentHum = GetHumanoid()
        if not currentRoot or not currentHum or currentHum.Health <= 0 then
            StopFarm()
            SetFarmStatus("personagem morto, farm parado")
            return
        end

        if not FarmState.Velocity or not FarmState.Velocity.Parent then
            StopFarm()
            return
        end

        if IsBagFull() then
            if FarmState.Velocity.Enabled then FarmState.Velocity.Enabled = false end
            SyncFarmNoclip(false)
            SetFarmStatus("mochila cheia! (você pode andar)")
            if FarmSettings.ResetWhenFull
               and not FarmState.ResetUsedThisRound then
                FarmState.ResetUsedThisRound = true
                StopFarm()
                task.spawn(function()
                    task.wait(0.5)
                    if currentHum.Parent and currentHum.Health > 0 then
                        pcall(function() currentHum.Health = 0 end)
                    end
                end)
            end
            return
        end

        local now = os.clock()

        -- moeda sumiu / foi coletada por outro jogador
        if FarmState.Target and not IsCoinAlive(FarmState.Target) then
            FarmState.Target = nil
            FarmState.StealCount = FarmState.StealCount + 1
            SetFarmStatus(string.format("moeda roubada! retargetando... (%d)", FarmState.StealCount))
        end

        -- alvo preso há muito tempo: ignora e escolhe outro
        if FarmState.Target and now - FarmState.TargetSince > FARM.TargetTimeout then
            FarmState.Skipped[FarmState.Target] = now
            FarmState.Target = nil
        end

        -- reavalia o assassino de tempos em tempos
        if FarmState.Target and FarmSettings.AvoidMurderer
           and now - FarmState.LastSafetyCheck > FARM.SafetyRecheck then
            FarmState.LastSafetyCheck = now
            local mur = GetMurdererRoot()
            if mur and (FarmState.Target.Position - mur.Position).Magnitude < FarmSettings.MurdererRadius then
                FarmState.Target = nil
            end
        end

        -- pausa curta depois de chegar numa moeda
        if now < FarmState.WaitUntil then
            if FarmState.Velocity.Enabled then FarmState.Velocity.Enabled = false end
            SyncFarmNoclip(false)
            return
        end

        if not FarmState.Target then
            FarmState.Target = PickFarmTarget()
            FarmState.TargetSince = now
        end

        if not FarmState.Target then
            if FarmState.Velocity.Enabled then FarmState.Velocity.Enabled = false end
            SyncFarmNoclip(false)
            SetFarmStatus("livre — pode andar (aguardando moeda)")
            return
        end

        local delta = FarmState.Target.Position - currentRoot.Position
        local dist = delta.Magnitude

        if dist <= FARM.Arrive then
            if FarmState.Velocity.Enabled then FarmState.Velocity.Enabled = false end
            SyncFarmNoclip(false)
            FarmState.Skipped[FarmState.Target] = now
            FarmState.Target = nil
            FarmState.WaitUntil = now + FARM.Settle
            SetFarmStatus("coletando...")
            return
        end

        SyncFarmNoclip(true)

        local spd = math.min(FarmSettings.FarmSpeed, dist * FARM.Brake)
        FarmState.Velocity.VectorVelocity = delta.Unit * spd
        if not FarmState.Velocity.Enabled then FarmState.Velocity.Enabled = true end
        SetFarmStatus("farmando...")
    end)
end

-- ============================================================
-- UI HELPERS
-- ============================================================
-- registro dos controles por título (usado pelo sistema de salvamento)
local ControlsByTitle = {}

local function AddHeader(parent, text, order)
    local lbl = Create("TextLabel", {
        Size = UDim2.new(1,0,0,20), BackgroundTransparency = 1,
        Text = text, TextColor3 = Theme.Text, TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = order or 1,
    }, parent)
    Register({ Type = "Header", Obj = lbl })
    return lbl
end

local function AddDivider(parent, order)
    local line = Create("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Track, BackgroundTransparency = 0.5,
        BorderSizePixel = 0, LayoutOrder = order or 5,
    }, parent)
    Register({ Type = "Divider", Obj = line })
    return line
end

local function AddToggle(parent, title, initial, callback, order)
    local row = Create("Frame", {
        Size = UDim2.new(1,0,0,34), BackgroundColor3 = Theme.Button,
        BorderSizePixel = 0, LayoutOrder = order or 10,
    }, parent)
    Create("UICorner", { CornerRadius = UDim.new(0,7) }, row)
    local label = Create("TextLabel", {
        Size = UDim2.new(1,-60,1,0), Position = UDim2.fromOffset(10,0),
        BackgroundTransparency = 1, Text = title, TextColor3 = Theme.Text,
        TextSize = 11, Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local track = Create("Frame", {
        Name = "ToggleTrack", Size = UDim2.fromOffset(36,20),
        Position = UDim2.new(1,-46,0.5,-10),
        BackgroundColor3 = initial and Theme.Header or Theme.Track,
        BorderSizePixel = 0,
    }, row)
    Create("UICorner", { CornerRadius = UDim.new(1,0) }, track)
    Create("UIStroke", { Color = Theme.Accent, Thickness = 1,
        Transparency = initial and 0.3 or 0.7 }, track)
    local knob = Create("Frame", {
        Size = UDim2.fromOffset(14,14),
        Position = initial and UDim2.new(1,-17,0,3) or UDim2.fromOffset(3,3),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0,
    }, track)
    Create("UICorner", { CornerRadius = UDim.new(1,0) }, knob)
    local hitbox = Create("TextButton", {
        Size = UDim2.new(1,0,1,0), BackgroundTransparency = 1,
        Text = "", AutoButtonColor = false,
    }, row)
    track:SetAttribute("Active", initial)
    local function updateVisual(enabled)
        track:SetAttribute("Active", enabled)
        track.BackgroundColor3 = enabled and Theme.Header or Theme.Track
        knob.Position = enabled and UDim2.new(1,-17,0,3) or UDim2.fromOffset(3,3)
        local stroke = track:FindFirstChildOfClass("UIStroke")
        if stroke then stroke.Transparency = enabled and 0.3 or 0.7 end
    end
    hitbox.MouseButton1Click:Connect(function()
        if not hitbox.Active then return end
        local newState = not (track:GetAttribute("Active") == true)
        updateVisual(newState)
        callback(newState)
    end)
    Register({ Type = "ToggleRow", Obj = row, Label = label, Track = track })
    ControlsByTitle[title] = { Set = function(value) updateVisual(value); callback(value) end }
    return { Row = row, SetState = updateVisual }
end

local function AddSlider(parent, title, setting, min, max, step, order)
    local frame = Create("Frame", {
        Name = "SliderContainer", Size = UDim2.new(1,0,0,55),
        BackgroundColor3 = Theme.Button, BorderSizePixel = 0,
        LayoutOrder = order or 10,
    }, parent)
    Create("UICorner", { CornerRadius = UDim.new(0,7) }, frame)
    local label = Create("TextLabel", {
        Size = UDim2.new(1,-16,0,22), Position = UDim2.fromOffset(8,2),
        BackgroundTransparency = 1,
        Text = title .. ": " .. tostring(FarmSettings[setting]),
        TextColor3 = Theme.Text, TextSize = 12, Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, frame)
    local bar = Create("Frame", {
        Name = "SliderBackground", Size = UDim2.new(1,-20,0,8),
        Position = UDim2.fromOffset(10,35),
        BackgroundColor3 = Theme.Track, BorderSizePixel = 0, Active = true,
    }, frame)
    Create("UICorner", { CornerRadius = UDim.new(1,0) }, bar)
    local fill = Create("Frame", {
        Name = "SliderFill", Size = UDim2.new(0,0,1,0),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0,
    }, bar)
    Create("UICorner", { CornerRadius = UDim.new(1,0) }, fill)
    local knob = Create("Frame", {
        Name = "SliderKnob", Size = UDim2.fromOffset(16,16),
        AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.new(0,0,0.5,0),
        BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0,
    }, bar)
    Create("UICorner", { CornerRadius = UDim.new(1,0) }, knob)
    local dragging = false
    local function Update(value)
        value = math.clamp(value, min, max)
        value = math.floor(value/step + 0.5) * step
        FarmSettings[setting] = math.clamp(value, min, max)
        local pct = (FarmSettings[setting] - min) / (max - min)
        fill.Size = UDim2.new(pct, 0, 1, 0)
        knob.Position = UDim2.new(pct, 0, 0.5, 0)
        label.Text = title .. ": " .. tostring(FarmSettings[setting])
    end
    local function UpdateFromInput(input)
        if bar.AbsoluteSize.X <= 0 then return end
        local pct = math.clamp(
            (input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X,
            0, 1)
        Update(min + (max - min) * pct)
    end
    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; UpdateFromInput(input)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            UpdateFromInput(input)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    Register({ Type = "Slider", Obj = frame, Label = label, Bar = bar })
    ControlsByTitle[title] = { Set = Update }
    Update(FarmSettings[setting])
    return frame
end

local function AddBagProgress(parent, order)
    local frame = Create("Frame", {
        Name = "BagProgress", Size = UDim2.new(1, 0, 0, 58),
        BackgroundColor3 = Theme.Button, BorderSizePixel = 0,
        LayoutOrder = order or 10,
    }, parent)
    Create("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)
    local title = Create("TextLabel", {
        Name = "BagTitle",
        Size = UDim2.new(1,-16,0,20), Position = UDim2.fromOffset(8,3),
        BackgroundTransparency = 1, Text = "MOCHILA: aguardando...",
        TextColor3 = Theme.Text, TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, frame)
    local bg = Create("Frame", {
        Name = "BagBg",
        Size = UDim2.new(1,-16,0,14), Position = UDim2.fromOffset(8,30),
        BackgroundColor3 = Theme.Track, BorderSizePixel = 0,
    }, frame)
    Create("UICorner", { CornerRadius = UDim.new(1,0) }, bg)
    local fill = Create("Frame", {
        Name = "BagFill", Size = UDim2.new(0,0,1,0),
        BackgroundColor3 = Color3.fromRGB(100,255,130), BorderSizePixel = 0,
    }, bg)
    Create("UICorner", { CornerRadius = UDim.new(1,0) }, fill)
    FarmUI.BagTitle = title
    FarmUI.BagFill = fill
    Register({ Type = "BagProgress", Obj = frame, Title = title, Bg = bg })
    return frame
end

-- ============================================================
-- LAYOUT
-- ============================================================
local RowsHost = FarmPage:FindFirstChild("Rows") or FarmPage
local LayoutFrame = Create("Frame", {
    Name = "FarmDLC_Layout",
    Size = UDim2.new(1,-6,0,460),   -- estimativa inicial; ajustada pelo UIListLayout abaixo
    BackgroundTransparency = 1,
    LayoutOrder = 200,
}, RowsHost)

local Col = Create("Frame", {
    Size = UDim2.new(1,0,1,0),
    BackgroundTransparency = 1,
}, LayoutFrame)
local ColLayout = Create("UIListLayout", {
    Padding = UDim.new(0,8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, Col)
local function SyncLayoutHeight()
    local h = ColLayout.AbsoluteContentSize.Y
    if h > 0 and LayoutFrame.Parent then
        LayoutFrame.Size = UDim2.new(1,-6,0,h)
    end
end
ColLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(SyncLayoutHeight)

-- ============================================================
-- INJEÇÃO
-- ============================================================
AddHeader(Col, "💰 AUTO FARM", 1)

AddToggle(Col, "Auto Farm Coins", false, function(state)
    FarmSettings.AutoFarm = state
    if state then
        FarmState.ResetUsedThisRound = false
        FarmState.Target = nil
        FarmState.WaitUntil = 0
        FarmState.Skipped = {}
        FarmState.StealCount = 0
        SetFarmStatus("AutoFarm ativado")
        StartFarm()
    else
        StopFarm()
        SetFarmStatus("AutoFarm desativado")
    end
end, 2)

AddSlider(Col, "Velocidade do Farm", "FarmSpeed", 5, 50, 1, 3)

AddDivider(Col, 4)

AddBagProgress(Col, 5)

AddDivider(Col, 6)

AddHeader(Col, "🛡 SEGURANÇA", 7)

AddToggle(Col, "Evitar Assassino", FarmSettings.AvoidMurderer, function(state)
    FarmSettings.AvoidMurderer = state
end, 8)

AddSlider(Col, "Distância Segura", "MurdererRadius", 10, 100, 5, 9)

AddDivider(Col, 10)

AddToggle(Col, "Reset quando Mochila Cheia", FarmSettings.ResetWhenFull, function(state)
    FarmSettings.ResetWhenFull = state
end, 11)

AddDivider(Col, 12)

FarmUI.StatusLabel = Create("TextLabel", {
    Size = UDim2.new(1,0,0,30),
    BackgroundTransparency = 1,
    Text = "Status: Pronto.",
    TextColor3 = Theme.Text, TextSize = 10,
    Font = Enum.Font.Gotham,
    TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
    LayoutOrder = 13,
}, Col)
Register({ Type = "Status", Obj = FarmUI.StatusLabel })

-- ✅ REGISTRO NO SISTEMA DE SALVAMENTO DO PAINEL (aba CONFIG)
local FarmExtEntry = nil
do
    local env = (type(getgenv) == "function" and getgenv()) or _G
    env.NoturnoExt = env.NoturnoExt or { Entries = {}, Pending = {} }
    -- { chave salva, título do controle } — sliders primeiro, toggles depois
    local SAVE_MAP = {
        { "FarmSpeed", "Velocidade do Farm" },
        { "MurdererRadius", "Distância Segura" },
        { "AvoidMurderer", "Evitar Assassino" },
        { "ResetWhenFull", "Reset quando Mochila Cheia" },
        { "AutoFarm", "Auto Farm Coins" },
    }
    FarmExtEntry = {
        Get = function()
            local out = {}
            for _, item in ipairs(SAVE_MAP) do out[item[1]] = FarmSettings[item[1]] end
            return out
        end,
        Set = function(data)
            if type(data) ~= "table" then return end
            for _, item in ipairs(SAVE_MAP) do
                local value = data[item[1]]
                local control = ControlsByTitle[item[2]]
                if control and value ~= nil and type(value) == type(FarmSettings[item[1]]) then
                    pcall(control.Set, value)
                end
            end
        end,
    }
    env.NoturnoExt.Entries["Farm"] = FarmExtEntry
    local pending = env.NoturnoExt.Pending["Farm"]
    if pending then
        env.NoturnoExt.Pending["Farm"] = nil
        pcall(FarmExtEntry.Set, pending)
    end
end

-- ============================================================
-- SINAIS
-- ============================================================
local SignalConns = {}
local function TrackConn(conn)
    table.insert(SignalConns, conn)
    return conn
end

if CoinCollected and CoinCollected:IsA("BaseRemoteEvent") then
    TrackConn(CoinCollected.OnClientEvent:Connect(function(_, cur, max)
        cur = tonumber(cur); max = tonumber(max)
        if cur and max and max > 0 then
            FarmState.BagCurrent = cur
            FarmState.BagMaximum = max
            if cur == 0 and FarmState.DeadButKeptBag then
                FarmState.DeadButKeptBag = false
            end
            UpdateBagDisplay()
        end
    end))
end

local function OnRoundReset()
    ResetBag()
    RefreshRoster(true)
    FarmState.InRound = true
    StopFarm()
    if FarmSettings.AutoFarm then
        SetFarmStatus("nova rodada, retomando...")
        task.delay(1, function()
            if FarmSettings.AutoFarm then StartFarm() end
        end)
    end
end

-- INÍCIO da rodada — via CoinsStarted
if CoinsStarted and CoinsStarted:IsA("BaseRemoteEvent") then
    TrackConn(CoinsStarted.OnClientEvent:Connect(function()
        RoundActive = true
        OnRoundReset()
    end))
end

-- INÍCIO da rodada — via RoundStart
if RoundStart and RoundStart:IsA("BaseRemoteEvent") then
    TrackConn(RoundStart.OnClientEvent:Connect(function()
        RoundActive = true
        ResetBag()
        RefreshRoster(true)
        FarmState.InRound = true
        FarmState.ResetUsedThisRound = false
        FarmState.StealCount = 0
    end))
end

-- FIM da rodada — via RoundEnd
if RoundEnd and RoundEnd:IsA("BaseRemoteEvent") then
    TrackConn(RoundEnd.OnClientEvent:Connect(function()
        RoundActive = false
        RoundEndedAt = os.clock()
        Roster = {}
        FarmState.InRound = false
        StopFarm()
        ResetBag()
        SetFarmStatus("partida encerrada — mochila resetada")
    end))
end

-- Morrer NA PARTIDA não reseta a mochila
-- morreu DURANTE a rodada = não volta a farmar até a próxima
local function WatchDeath(char)
    local hum = char and (char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5))
    if hum then
        TrackConn(hum.Died:Connect(function()
            if FarmState.InRound then DiedThisRound = true end
        end))
    end
end
if LocalPlayer.Character then task.spawn(WatchDeath, LocalPlayer.Character) end

TrackConn(LocalPlayer.CharacterAdded:Connect(function(char)
    task.spawn(WatchDeath, char)
    StopFarmNoclip()
    if FarmState.InRound and FarmState.BagCurrent > 0 then
        FarmState.DeadButKeptBag = true
        print("[Farm] Morreu na partida — mochila mantida:", FarmState.BagCurrent, "/", FarmState.BagMaximum)
    end
    FarmState.Target = nil
    FarmState.WaitUntil = 0
    UpdateBagDisplay()
    StopFarm()
    task.wait(1)
    if FarmSettings.AutoFarm then
        local hum = GetHumanoid()
        if hum and hum.Health > 0 then
            StartFarm()
        end
    end
end))

-- ============================================================
-- MONITOR
-- ============================================================
task.spawn(function()
    while not Dead and ScreenGui.Parent and FarmPage.Parent do
        -- sem mapa carregado = rodada acabou de vez; libera a detecção da próxima
        if not GetMap() then
            RoundActive = nil
            Roster = {} -- sem mapa = sem rodada
        else
            RefreshRoster(false)
        end
        if FarmSettings.AutoFarm and not FarmState.Conn then
            local inRound = IsInActiveRound()
            if inRound then
                StartFarm()
            end
        end
        task.wait(1)
    end
    StopFarm()
end)

-- ============================================================
-- INJETA NO ABOUT
-- ============================================================
task.spawn(function()
    task.wait(0.8)
    pcall(InjectAboutVersion)
end)

task.spawn(function()
    while not Dead and ScreenGui.Parent do
        pcall(function()
            if not AboutCard or not AboutCard.Parent then
                InjectAboutVersion()
            elseif AboutVersion and AboutVersion.Parent then
                if AboutVersion.Text ~= "Versão: " .. EXT_VERSION then
                    AboutVersion.Text = "Versão: " .. EXT_VERSION
                end
            end
        end)
        task.wait(3)
    end
end)

-- ============================================================
-- TEMA
-- ============================================================
task.spawn(function()
    local lastTheme = CurrentThemeName
    while not Dead and ScreenGui.Parent and FarmPage.Parent do
        local newName = DetectThemeName()
        if newName ~= lastTheme then
            lastTheme = newName
            Theme = Themes[newName] or Themes.Noturno
            CurrentThemeName = newName
            ReapplyTheme()
        end
        task.wait(2)
    end
end)

-- ============================================================
-- CLEANUP
-- ============================================================
local function Shutdown()
    if Dead then return end
    Dead = true
    do
        local env = (type(getgenv) == "function" and getgenv()) or _G
        local reg = env.NoturnoExt
        if reg and reg.Entries["Farm"] == FarmExtEntry then reg.Entries["Farm"] = nil end
    end
    FarmSettings.AutoFarm = false
    StopFarm()
    StopFarmNoclip()
    for _, conn in ipairs(SignalConns) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(SignalConns)
    pcall(RemoveAboutInjection)
    if LayoutFrame and LayoutFrame.Parent then LayoutFrame:Destroy() end
end
genv.__NoturnoFarmStop = Shutdown

ScreenGui.AncestryChanged:Connect(function()
    if not ScreenGui.Parent then Shutdown() end
end)

print("[" .. HUB_NAME .. "] Extensão FARM v" .. EXT_VERSION .. " | Tema: " .. CurrentThemeName)
print("[About] Versão do Farm injetada no Indicador 4")
print("[Farm] Autofarm baseado no do xDTaraZ (CoinVisual, chegada 1.5, skip 4s)")
print("[Farm] UI injetada em " .. RowsHost:GetFullName() .. " (altura " .. tostring(LayoutFrame.Size.Y.Offset) .. ")")
end -- Boot

-- ============================================================
-- WATCHDOG: se o painel for executado de novo, re-injeta a extensão
-- ============================================================
local Booting = false
local function SafeBoot()
    if Booting then return end
    Booting = true
    local ok, err = pcall(Boot)
    Booting = false
    if not ok then
        warn("[" .. HUB_NAME .. "] Erro na extensão FARM: " .. tostring(err))
    end
end

if genv.__NoturnoFarmWatch then
    pcall(function() genv.__NoturnoFarmWatch:Disconnect() end)
end
genv.__NoturnoFarmWatch = PlayerGui.ChildAdded:Connect(function(child)
    if child.Name == "NoturnoHub" or child.Name == "HelloKittyHub" then
        task.defer(SafeBoot)
    end
end)

SafeBoot()
