--[[
    ╔══════════════════════════════════════════════════════════════╗
    ║        LOCK-ON TARGET SYSTEM v6.2 — COMBAT FIXES            ║
    ║        Menu Toggle • UI Clamp • Câmera Estável               ║
    ║        Fix Morte • Auto-Lock Toggle • Seta 2v1               ║
    ╚══════════════════════════════════════════════════════════════════╝
    
    LocalScript → Executor / StarterPlayerScripts
    
    CORREÇÕES DA v6.1 (sobre a v6.0):
      ✦ FIX: SphereCast implementado (era chamado mas nunca definido)
      ✦ FIX: FOV Dinâmico implementado (estava no CONFIG sem lógica)
      ✦ FIX: Aim Friction implementado (estava no CONFIG sem lógica)
      ✦ FIX: Wall-Check com intervalo real implementado
      ✦ FIX: Auto-Lock on Hit / Auto-Switch on Kill implementados
      ✦ FIX: Camera Shake de dano implementado
      ✦ FIX: Orbital Camera offset implementado
      ✦ FIX: Indicador visual sobre o target (reticle)
      ✦ FIX: Mobile swipe para trocar target
      ✦ FIX: Unlock fade distance suave
      ✦ FIX: UI layout corrigido (UIListLayout + padding)
      ✦ FIX: Segurança de nil em toda a pipeline
      ✦ FIX: Cycle cooldown implementado
      ✦ FIX: Threat scoring com RecentAttackers
      ✦ FIX: FOV transition suave ao lock/unlock
--]]

-- ══════════════════════════════════════════════════════
-- SERVICES
-- ══════════════════════════════════════════════════════
local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local UserInputService   = game:GetService("UserInputService")
local Lighting           = game:GetService("Lighting")
local TweenService       = game:GetService("TweenService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")

local VirtualInput
pcall(function() VirtualInput = game:GetService("VirtualInputManager") end)

local Camera       = workspace.CurrentCamera
local LocalPlayer  = Players.LocalPlayer

-- Fix para executores: aguarda o PlayerGui com timeout
local PlayerGui = LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10)

-- Polyfills para executores

-- ══════════════════════════════════════════════════════
-- CONFIGURAÇÕES
-- ══════════════════════════════════════════════════════
local CONFIG = {
    -- ▸ Controle Global
    SystemEnabled        = true,

    -- ▸ Targeting
    MaxLockDistance       = 150,
    AutoLockOnHit        = true,
    AutoSwitchOnKill     = true,
    UnlockFadeStart      = 1.2,
    UnlockFadeFull       = 1.5,

    -- ▸ Target scoring weights
    PreferFrontTargets   = true,
    FrontWeight          = 0.5,
    ThreatWeight         = 0.3,
    LowHPWeight          = 0.15,
    ApproachWeight       = 0.25,

    -- ▸ Detecção de atacante (independente da câmera)
    AttackerFacingWeight   = 30,  -- bônus se o inimigo está virado pra você
    AttackerApproachWeight = 18,  -- bônus se o inimigo vem na sua direção

    -- ▸ Wall validation
    UnlockOnWallLoss     = false, -- false: o lock continua atrás da parede (avisa emboscada)
    WallLossTimeout      = 2.5,   -- só vale se UnlockOnWallLoss = true
    WallCheckInterval    = 0.15,

    -- ▸ CHARACTER FACING
    AutoFaceTarget       = true,
    FaceRotationRate     = 18,
    FaceRotationIdle     = 30,

    -- ▸ Câmera
    CamSmoothRate        = 18,
    PredictionRate       = 12,
    VelocitySmoothRate   = 7,
    PredictionStrength   = 0.55,
    AimLeadFactor        = 0.35,

    -- ▸ AAA Camera
    CameraShoulderOffset = Vector3.new(1.5, 0, 0),
    SoftLockEnabled      = true,
    CameraMaxSpeed       = 240,  -- studs/s máximos da câmera (anti-teleporte, por segundo e não por frame)
    CamWallRecoverRate   = 4,    -- velocidade de retorno da câmera após desviar de parede
    DamageShakeEnabled   = true,
    DamageShakeMagnitude = 0.3,
    DamageShakeDuration  = 0.15,
    DamageShakeFreq      = 35,
    CycleCooldown        = 0.2,

    -- ▸ Câmera orbital
    CameraDistance       = 11,
    CameraHeight         = 3.5,
    LookAtBias           = 0.72,
    OrbitalEnabled       = true,
    OrbitalSpeed         = 0.003,
    OrbitalMaxAngle      = math.rad(50),
    OrbitalDecayRate     = 3,

    -- ▸ FOV dinâmico
    FOVClose             = 68,
    FOVFar               = 45,
    FOVCloseDistance      = 12,
    FOVFarDistance        = 80,
    FOVSmoothRate        = 8,

    -- ▸ Aim friction (sem lock ativo)
    AimFrictionEnabled   = true,
    AimFrictionRadius    = 60,
    AimFrictionStrength  = 0.45,
    AimFrictionRange     = 80,

    -- ▸ Teclas
    LockKey              = Enum.KeyCode.Q,
    SoftLockKey          = Enum.KeyCode.T,
    NextTargetKey        = Enum.KeyCode.E,
    PrevTargetKey        = Enum.KeyCode.R,
    DashLeftKey          = Enum.KeyCode.Z,
    DashRightKey         = Enum.KeyCode.C,

    -- ▸ Mobile
    ButtonSize           = 62,
    DefaultButtonPos     = UDim2.new(1, -85, 0.35, 0),
    SwipeThreshold       = 55,
    SwipeTimeout         = 0.3,
    DragThreshold        = 8,

    -- ▸ Menu / UI
    MenuToggleSize       = 46,
    DefaultMenuTogglePos = UDim2.new(0.02, 0, 0.2, 0),
    DefaultHubPos        = UDim2.new(0.02, 0, 0.3, 0),
    DefaultBFPos         = UDim2.new(0.5, -32, 0.7, 0),
    MenuOpenDefault      = false,
    ViewportMargin       = 24,   -- mínimo de pixels visíveis ao clampar

    -- ▸ 2v1 (seta no segundo atacante)
    SecondThreatTimeout  = 3.0,  -- segundos sem novo dano antes de sumir a seta
    SecondThreatRange    = 120,  -- distância máxima pra considerar segundo atacante

    -- ▸ Auto Black Flash (teleporte pras costas + combo do "3")
    BFKey                = Enum.KeyCode.Three, -- tecla do black flash no jogo
    BFGap                = 0.28,  -- tempo entre o INÍCIO do 1º toque e o do 2º
    BFBehindDistance     = 3.5,   -- studs atrás do alvo no teleporte
    BFStickAfter         = 0.35,  -- segue grudado depois do 2º toque (até o golpe conectar)
    BFPredict            = 0.1,   -- segundos de antecipação do movimento do alvo
    BFPredictMax         = 4,     -- teto da antecipação (studs)
    BFCamTurnRate        = 3,     -- velocidade da câmera virando pras costas dele
    BFCooldown           = 0.6,   -- cooldown entre chains manuais
    BFAutoInterval       = 1.5,   -- intervalo entre chains no Auto (ideal: cooldown do golpe 3)
    BFRange              = 60,    -- alcance pra pegar alvo sem lock / disparar no Auto
    BFAutoKey            = Enum.KeyCode.V, -- tecla pra disparar o chain manualmente

    -- ▸ Perfect Swap (Todo): especial → espera → M1
    SwapRemotePath       = { "Knit", "Knit", "Services", "TodoService", "RE", "RightActivated" },
    -- M1 do Todo, capturado no Cobalt (chamado pelo KnitRunClient): FireServer(false, nil)
    PunchRemotePath      = { "Knit", "Knit", "Services", "TodoService", "RE", "Activated" },
    PunchArgs            = table.pack(false, nil),
    SwapOnArrival        = true,  -- true: soca quando a troca te teleporta | false: por tempo
    SwapDetectTimeout    = 0.7,   -- desiste de esperar a troca depois disso
    SwapDelayStep        = 10,    -- ms por toque nos botões - / +
    -- Modo por tempo. Delays tirados dos relatos (500 ms ÷ 1 / 1,5 / 2) e distâncias
    -- estimadas: NADA aqui é confirmado, ajuste pelo menu vendo o "troca em Xs" no F9
    SwapZones            = {
        { name = "Perto", maxDist = 10,        ms = 250 },
        { name = "Médio", maxDist = 20,        ms = 330 },
        { name = "Longe", maxDist = math.huge, ms = 500 },
    },
    SwapCooldown         = 0.5,   -- evita disparo duplo
    SwapKey              = Enum.KeyCode.H,
    DefaultSwapPos       = UDim2.new(1, -215, 0.78, 0),

    -- ▸ Auto Dodge
    AutoDodge            = false,
    BlockKey             = Enum.KeyCode.F,
    BlockHoldTime        = 0.4,   -- segura o bloqueio após o último golpe detectado
    BlockRenew           = true,  -- solta e aperta a cada golpe (renova a janela do desvio)
    RecordSeconds        = 6,     -- tempo pra você usar a ação depois de tocar em "Gravar"
    AttackAnimIds        = {},    -- ids extras de ataque: [123456789] = 0.22 (segundos até o hit)
    -- IDs de M1 por personagem. Fonte: jjsskillbuilder.com/animation-ids (site de fã), lida em
    -- 2026-12-27. Build do jogo: desconhecida. Confira no F9 com o Debug ligado.
    -- Cada linha: { golpes normais }, { finalizadores: 4º M1 / Up / Down }
    MeleeAnimIds         = {
        Gojo       = { { 127851700400958, 72548435296350, 84547415708554, 110978068388232 }, { 127851700400958, 134243365075812, 92966188946988 } },
        Itadori    = { { 95295463826732, 105077924973072, 124862357369335 }, { 81630213087988 } },
        Hakari     = { { 94588892125071, 97868312130612, 140588454098230, 99451940496871 }, { 138826758216894, 109299799610861 } },
        Megumi     = { { 75337033003776, 138489871864252, 96185406489877 }, { 105287938257399 } },
        Mahoraga   = { { 109718372214725, 121800365664070, 96513213736303 }, { 79037514387169, 119434039452526, 114797198964940 } },
        Mahito     = { { 126277739156443, 99710481887795, 121322029260156, 98365018553171, 80150988150906, 86918383671100, 79568627671998, 105870773841535, 130659585624615 }, { 122655618588472, 98845475810982, 85887300265206, 114562626498918, 138626478088332 } },
        Choso      = { { 96185406489877, 105077924973072, 119042572747325 }, { 105287938257399 } },
        Todo       = { { 96327114254575, 107029561762376, 117831239064143 }, { 127851700400958 } },
        Locust     = { { 85068785050521, 79086910454958, 108027796023968 }, { 99205259396653 } },
        Hiromi     = { { 133936641185614, 122573730331631, 82400997593751, 139280948741186, 109340494549365, 98577624776161, 120951759618134 }, { 118634493886688, 117831239064143 } },
        Yuki       = { { 106474043944206, 91990544700842, 107825127494342, 131909724908049, 72575786212990, 119248903710146 }, { 97504088532041, 123168328205349 } },
        Yuta       = { { 133240987753043, 130806585141471, 131967150738931, 130135202362252, 109432265703187, 137919635923292, 135256592475167 }, { 84442064935420, 73456086297777, 111750364977569, 121403322067812 } },
        Charles    = { { 125689391910002, 84080901810314, 139833047658617 }, { 79271374075726, 134243365075812 } },
        Mechamaru  = { { 98783064085844, 85148168523745, 108686045412945, 80504019426174, 100835844904897, 101862938993177 }, { 79718433989469, 100919783371339, 134243365075812 } },
        Naoya      = { { 101283990868172, 108708446862011, 77583711129628, 77284264481284, 108376755316792, 74580112757879 }, { 116910683335467, 101107501526373 } },
        Nanami     = { { 84359513001979, 79436586236026, 102285403332509, 114913455544468, 84602523265622, 102085681670810 }, { 104137631480391, 78540777177847, 92966188946988, 115446267797335 } },
        Goku       = { { 104087365067491, 97215638330770, 100474683542881 }, { 131279921755936 } },
        Haruta     = { { 133447840605824, 113963875117859, 106282708121342, 122074769949629, 134917827147266 }, { 101681158700275, 119152716475706, 100040983719699 } },
        MeiMei     = { { 114985590391235, 108449614447004, 122170399962557, 128267680345523 }, { 117638619792450, 136978371933277, 87792276744794 } },
        Hanami     = { { 111083699259354, 88849926869776, 89537672683114, 138169151223960, 115781423162319, 106245594701442, 139925289573265 }, { 109598602517674, 128437228548370 } },
        Ryu        = { { 83782195794718, 92698956945928 }, {  } },
        Kurourushi = { { 105961366724096, 86519781516542, 123591522021548, 93880529089759, 131033861605339, 118433412162663 }, { 124726819047447, 110425977429691, 136466703751033 } },
        Reggie     = { { 106892235857467, 93623649598782, 128057999506702 }, { 76372421343979 } },
        Uro        = { { 107852433150124, 80809423999548, 135805825263494, 106224500692893 }, { 110958607174992 } },
    },
    ClapAnimIds          = { 131358603583212, 91074768993486, 116040503139675 }, -- Todo.Clap1..3 (só pro log do swap)
    AttackAnimNames      = { "M1" },
    FinisherNames        = { "M1_4", "M1_5", "Crushing" },
    M1Windup             = 0.22,
    M1FinisherWindup     = 0.32,
    ReactionDelay        = 0,     -- espera após ver o golpe (0 = na hora)
    ReactionDelayOptions = { 0, 0.03, 0.06, 0.09, 0.12, 0.15 },
    DodgeRange           = 13,
    DodgeDebug           = false, -- imprime no F9 animações, ids, reações e dano
    LearnAttacks         = true,  -- aprende ids de ataque pelo dano que você leva
    LearnHits            = 2,     -- quantos hits do mesmo id até considerar ataque

    -- ▸ Tema do menu (preto/cinza)
    ThemeBg              = Color3.fromRGB(18, 18, 22),
    ThemePanel           = Color3.fromRGB(30, 30, 36),
    ThemePanelLight      = Color3.fromRGB(44, 44, 52),
    ThemeText            = Color3.fromRGB(220, 220, 228),
    ThemeSubText         = Color3.fromRGB(150, 150, 160),
    ThemeAccent          = Color3.fromRGB(235, 235, 240),
    ThemeStroke          = Color3.fromRGB(70, 70, 82),
    ThemeOn              = Color3.fromRGB(60, 120, 90),
    ThemeOff             = Color3.fromRGB(70, 70, 80),

    -- ▸ Side Dash
    DashSpeed            = 90,    -- studs/s durante o dash
    DashDuration         = 0.18,  -- duração do dash lateral (sem lock)
    DashCooldown         = 0.35,  -- cooldown antes do próximo dash
    DashMaxDuration      = 0.45,  -- teto do dash guiado (lockado)
    DashBehindDistance   = 5,     -- studs atrás do inimigo (ponto de chegada)
    DashStopRadius       = 3,     -- raio de chegada pra encerrar o dash guiado
    DashButtonSize       = 58,
    DefaultDashLeftPos   = UDim2.new(1, -150, 0.78, 0),
    DefaultDashRightPos  = UDim2.new(1, -85, 0.78, 0),
    ShowDashButtonsDefault = true,
}

-- ══════════════════════════════════════════════════════
-- STATE
-- ══════════════════════════════════════════════════════
local State = {
    Target               = nil,
    IsLocked             = false,
    LockMode             = "hard",
    Char                 = nil,
    Hum                  = nil,
    Root                 = nil,
    DefaultFOV           = Camera.FieldOfView,
    CurrentFOV           = Camera.FieldOfView,
    Conns                = {},
    Indicator            = nil,

    CachedTargetRoot     = nil,
    CachedTargetHum      = nil,
    CachedTargetChar     = nil,
    CachedAimPart        = nil,

    TargetVelocity       = Vector3.zero,
    SmoothedPrediction   = Vector3.zero,
    LastTargetPos        = nil,
    LastPredictionTime   = 0,

    WallLossTimer        = 0,
    HasLineOfSight       = true,
    LastWallCheck        = 0,
    SmoothCamDist        = nil,  -- distância suavizada da câmera (desvio de parede)

    OrbitalOffset        = 0,
    ButtonDragging       = false,
    SavedButtonPos       = nil,

    SmoothedFaceDir      = nil,
    LastCycleTime        = 0,
    BufferedCycleDir     = nil,

    ShakeTimer           = 0,
    ShakeStartTime       = 0,
    CameraShakeOffset    = Vector3.zero,

    RecentAttackers      = {},
    OriginalAutoRotate   = true,

    -- Mobile swipe
    SwipeStart           = nil,
    SwipeStartTime       = 0,

    -- UI
    MenuOpen             = false,
    SavedMenuTogglePos   = nil,
    SavedHubPos          = nil,
    SavedBFPos           = nil,

    -- 2v1 second-attacker arrow
    SecondThreat         = nil,
    SecondThreatTime     = 0,
    ThreatArrow          = nil,

    -- Side dash
    Dashing              = false,
    SavedDashLeftPos     = nil,
    SavedDashRightPos    = nil,
    SavedSwapPos         = nil,

    -- Black flash
    BFActive             = false,
    BFLastTime           = 0,
    AutoBF               = false,
    GlueTarget           = nil,   -- alvo em que o personagem está grudado
    GlueUntil            = 0,
    GlueViewDir          = nil,   -- direção da câmera enquanto grudado (nil = solto)

    -- Perfect swap (Todo)
    PerfectSwap          = false,   -- M1 automático quando VOCÊ usa o especial
    SwapBusy             = false,
    SwapRemote           = nil,
    SwapArgs             = nil,     -- args do último especial usado manualmente
    HasHook              = false,

    -- Auto dodge
    DodgeChar            = "auto",   -- "auto" | "haruta" | "charles"
    DetectedChar         = nil,      -- descoberto pelo nome do seu M1
    DodgeActions         = { haruta = "block", charles = "block" }, -- "block" | "m1" | "special"
    DodgeLastTime        = 0,
    DodgeFaceUntil       = 0,        -- enquanto isso o lock não gira você
    -- Celular: tecla/mouse simulado esconde os botões, então dispara o remote gravado
    MobileMode           = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled,
    Macros               = {},       -- "block" | "m1" | "skill" → chamadas gravadas
    Recording            = nil,
    Replaying            = false,
    FiredLast            = {},       -- remote → horários recentes (pra ignorar ruído)
    FiredPrev            = {},
    FiredOlder           = {},
    SpecialRemote        = nil,      -- "RightActivated" do seu personagem
    SpecialArgs          = nil,
    AnimNames            = {},       -- id da animação → nome
    AttackIds            = {},       -- id de M1 → segundos até o hit
    CharById             = {},       -- id → personagem (false = id usado por vários)
    LastClap             = nil,      -- última palma do seu Todo
    LearnedAttacks       = {},       -- id → segundos até o hit (aprendido)
    AttackSamples        = {},
    RecentAnims          = {},       -- animações inimigas recentes (correlação com dano)
}

-- ══════════════════════════════════════════════════════
-- MATH UTILITIES
-- ══════════════════════════════════════════════════════
local function ExpDecay(rate, dt)
    return 1 - math.exp(-rate * dt)
end

local function SafeLerp(a, b, alpha)
    alpha = math.clamp(alpha, 0, 1)
    if typeof(a) == "CFrame" then
        return a:Lerp(b, alpha)
    elseif typeof(a) == "Vector3" then
        return a:Lerp(b, alpha)
    elseif typeof(a) == "number" then
        return a + (b - a) * alpha
    end
    return b
end

local function InverseLerp(min, max, value)
    if max - min == 0 then return 0 end
    return math.clamp((value - min) / (max - min), 0, 1)
end

-- Detecta NaN / inf num Vector3 (evita CFrame inválido travando a câmera)
local function IsFiniteVec(v)
    if typeof(v) ~= "Vector3" then return false end
    return v.X == v.X and v.Y == v.Y and v.Z == v.Z
        and v.Magnitude < math.huge
end

-- ══════════════════════════════════════════════════════
-- SPHERECAST (era chamado mas nunca definido na v6.0)
-- ══════════════════════════════════════════════════════
local function SphereCast(origin, goal, radius, ignoreList)
    local dir = goal - origin
    if dir.Magnitude < 0.01 then return nil end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignoreList or {}

    -- Tenta spherecast nativo (disponível desde 2023)
    local ok, result = pcall(function()
        return workspace:Spherecast(origin, radius, dir, params)
    end)

    if ok and result then
        return result
    end

    -- Fallback: raycast simples se spherecast não existir
    local rayResult = workspace:Raycast(origin, dir, params)
    return rayResult
end

-- ══════════════════════════════════════════════════════
-- CONNECTION MANAGER
-- ══════════════════════════════════════════════════════
local function Conn(key, connection)
    if State.Conns[key] then
        pcall(function() State.Conns[key]:Disconnect() end)
    end
    State.Conns[key] = connection
end

-- ══════════════════════════════════════════════════════
-- CHARACTER / TARGET HELPERS
-- ══════════════════════════════════════════════════════
local function GetParts(target)
    if not target or not target:IsA("Player") then return nil, nil, nil end
    local char = target.Character
    if not char then return nil, nil, nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    return char, root, hum
end

local function GetAimPart(targetChar)
    if not targetChar then return nil end
    return targetChar:FindFirstChild("UpperTorso")
        or targetChar:FindFirstChild("Torso")
        or targetChar:FindFirstChild("HumanoidRootPart")
end

local function RefreshTargetCache()
    if not State.Target then
        State.CachedTargetChar = nil
        State.CachedTargetRoot = nil
        State.CachedTargetHum = nil
        State.CachedAimPart = nil
        return false
    end
    State.CachedTargetChar, State.CachedTargetRoot, State.CachedTargetHum = GetParts(State.Target)
    State.CachedAimPart = GetAimPart(State.CachedTargetChar)
    return State.CachedTargetRoot ~= nil
end

local function Alive(target)
    local _, _, h = GetParts(target)
    return h ~= nil and h.Health > 0
end

-- ══════════════════════════════════════════════════════
-- FRAME-CACHED CHARACTER LIST
-- ══════════════════════════════════════════════════════
local FrameCache = { Characters = {}, FrameCount = -1 }
local _frameCounter = 0

local function GetAllCharactersCached()
    if FrameCache.FrameCount == _frameCounter then return FrameCache.Characters end
    local chars = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then
            chars[#chars + 1] = p.Character
        end
    end
    FrameCache.Characters = chars
    FrameCache.FrameCount = _frameCounter
    return chars
end

-- ══════════════════════════════════════════════════════
-- LINE OF SIGHT
-- ══════════════════════════════════════════════════════
local function ClearSight(fromPos, toPos)
    local dir = toPos - fromPos
    if dir.Magnitude < 0.1 then return true end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = GetAllCharactersCached()
    return workspace:Raycast(fromPos, dir, params) == nil
end

-- ══════════════════════════════════════════════════════
-- TARGET SCORING (completo com threat, HP, approach)
-- ══════════════════════════════════════════════════════
local function ScoreTarget(target)
    local _, root, hum = GetParts(target)
    if not root or not hum or not State.Root or hum.Health <= 0 then
        return math.huge
    end

    local dist = (State.Root.Position - root.Position).Magnitude
    if dist > CONFIG.MaxLockDistance then return math.huge end

    -- Dot product: prioriza quem está na frente da câmera
    local camLook = Camera.CFrame.LookVector
    local toTarget = root.Position - State.Root.Position
    local dot = 0
    if toTarget.Magnitude > 0.1 then
        dot = camLook:Dot(toTarget.Unit)
    end

    -- Rejeita targets completamente atrás
    if dot < -0.3 then return math.huge end

    -- Line of sight check
    local eyePos = State.Root.Position + Vector3.new(0, 1.5, 0)
    local targetEye = root.Position + Vector3.new(0, 1.5, 0)
    if not ClearSight(eyePos, targetEye) then return math.huge end

    -- Score base: distância normalizada
    local score = dist / CONFIG.MaxLockDistance

    -- Penalidade por não estar na frente
    if CONFIG.PreferFrontTargets and toTarget.Magnitude > 0.1 then
        score = score + (1 - dot) * 0.5 * CONFIG.FrontWeight
    end

    -- Bonus: low HP targets são mais fáceis de abater
    if hum.MaxHealth > 0 then
        local hpRatio = hum.Health / hum.MaxHealth
        score = score - (1 - hpRatio) * CONFIG.LowHPWeight
    end

    -- Bonus: threat (quem atacou recentemente)
    if State.RecentAttackers[target.Name] then
        local elapsed = tick() - State.RecentAttackers[target.Name]
        if elapsed < 5 then
            score = score - CONFIG.ThreatWeight * (1 - elapsed / 5)
        else
            State.RecentAttackers[target.Name] = nil
        end
    end

    -- Bonus: approaching targets (velocidade em direção ao player)
    local vel = root.Velocity
    if vel.Magnitude > 1 and toTarget.Magnitude > 1 then
        local approachDot = vel.Unit:Dot(-toTarget.Unit)
        if approachDot > 0 then
            score = score - approachDot * CONFIG.ApproachWeight
        end
    end

    return score
end

local function GetScoredTargets()
    local targets = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and Alive(player) then
            local s = ScoreTarget(player)
            if s < math.huge then
                targets[#targets + 1] = { Target = player, Score = s }
            end
        end
    end
    table.sort(targets, function(a, b) return a.Score < b.Score end)
    return targets
end

local function FindBestTarget()
    local t = GetScoredTargets()
    return t[1] and t[1].Target or nil
end

-- ══════════════════════════════════════════════════════
-- PREDICTION (target velocity smoothing)
-- ══════════════════════════════════════════════════════
local function UpdatePrediction(dt)
    if not State.CachedTargetRoot then
        State.TargetVelocity = Vector3.zero
        State.SmoothedPrediction = Vector3.zero
        State.LastTargetPos = nil
        return
    end

    local currentPos = State.CachedTargetRoot.Position
    local now = tick()

    if State.LastTargetPos and (now - State.LastPredictionTime) > 0.001 then
        local elapsed = now - State.LastPredictionTime
        local instantVel = (currentPos - State.LastTargetPos) / elapsed
        State.TargetVelocity = SafeLerp(
            State.TargetVelocity,
            instantVel,
            ExpDecay(CONFIG.VelocitySmoothRate, dt)
        )

        local predicted = currentPos + State.TargetVelocity * CONFIG.PredictionStrength
        State.SmoothedPrediction = SafeLerp(
            State.SmoothedPrediction,
            predicted,
            ExpDecay(CONFIG.PredictionRate, dt)
        )
    else
        State.SmoothedPrediction = currentPos
    end

    State.LastTargetPos = currentPos
    State.LastPredictionTime = now
end

local function GetPredictedTargetPos()
    if not State.CachedTargetRoot then return Vector3.zero end

    local aimPos = State.CachedAimPart and State.CachedAimPart.Position
        or State.CachedTargetRoot.Position

    if State.SmoothedPrediction.Magnitude > 0 then
        local predOffset = State.SmoothedPrediction - State.CachedTargetRoot.Position
        return aimPos:Lerp(aimPos + predOffset, CONFIG.AimLeadFactor)
    end

    return aimPos
end

-- ══════════════════════════════════════════════════════
-- WALL CHECK (com intervalo real)
-- ══════════════════════════════════════════════════════
-- Declaradas antes do wall-check, que já chama Unlock() (sem isso a câmera congela)
local LockOn, Unlock, CycleTarget

local function UpdateWallCheck(dt)
    if not State.IsLocked or not State.Root or not State.CachedTargetRoot then return end

    local now = tick()
    local elapsed = now - State.LastWallCheck
    if elapsed < CONFIG.WallCheckInterval then return end
    State.LastWallCheck = now

    local eyePos = State.Root.Position + Vector3.new(0, 1.5, 0)
    local targetEye = State.CachedTargetRoot.Position + Vector3.new(0, 1.5, 0)
    local hasLOS = ClearSight(eyePos, targetEye)

    if hasLOS then
        State.HasLineOfSight = true
        State.WallLossTimer = 0
    else
        State.HasLineOfSight = false
        State.WallLossTimer = State.WallLossTimer + elapsed
        if CONFIG.UnlockOnWallLoss and State.WallLossTimer > CONFIG.WallLossTimeout then
            Unlock()
        end
    end
end

-- ══════════════════════════════════════════════════════
-- CAMERA SHAKE (dano)
-- ══════════════════════════════════════════════════════
local function TriggerDamageShake()
    if not CONFIG.DamageShakeEnabled then return end
    State.ShakeTimer = CONFIG.DamageShakeDuration
    State.ShakeStartTime = tick()
end

local function UpdateCameraShake(dt)
    if State.ShakeTimer <= 0 then
        State.CameraShakeOffset = Vector3.zero
        return
    end

    State.ShakeTimer = State.ShakeTimer - dt
    local elapsed = tick() - State.ShakeStartTime
    local decay = math.max(0, 1 - elapsed / CONFIG.DamageShakeDuration)

    local freq = CONFIG.DamageShakeFreq
    local mag = CONFIG.DamageShakeMagnitude * decay
    State.CameraShakeOffset = Vector3.new(
        math.sin(elapsed * freq * 1.1) * mag,
        math.cos(elapsed * freq) * mag,
        math.sin(elapsed * freq * 0.9) * mag * 0.5
    )
end

-- ══════════════════════════════════════════════════════
-- FOV DINÂMICO (implementação que faltava)
-- ══════════════════════════════════════════════════════
local function UpdateDynamicFOV(dt)
    local goalFOV = State.DefaultFOV

    if State.IsLocked and State.CachedTargetRoot and State.Root then
        local dist = (State.Root.Position - State.CachedTargetRoot.Position).Magnitude
        local t = InverseLerp(CONFIG.FOVCloseDistance, CONFIG.FOVFarDistance, dist)
        goalFOV = SafeLerp(CONFIG.FOVClose, CONFIG.FOVFar, t)
    end

    State.CurrentFOV = SafeLerp(State.CurrentFOV, goalFOV, ExpDecay(CONFIG.FOVSmoothRate, dt))
    Camera.FieldOfView = State.CurrentFOV
end

-- ══════════════════════════════════════════════════════
-- AIM FRICTION (sem lock ativo — implementação que faltava)
-- ══════════════════════════════════════════════════════
local function ApplyAimFriction(dt)
    if State.IsLocked or not CONFIG.AimFrictionEnabled or not State.Root then return end

    local screenCenter = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    local bestDist = math.huge
    local bestPlayer = nil

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and Alive(player) then
            local _, root = GetParts(player)
            if root then
                local worldDist = (State.Root.Position - root.Position).Magnitude
                if worldDist <= CONFIG.AimFrictionRange then
                    local screenPos, onScreen = Camera:WorldToScreenPoint(root.Position)
                    if onScreen then
                        local pixelDist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                        if pixelDist < CONFIG.AimFrictionRadius and pixelDist < bestDist then
                            bestDist = pixelDist
                            bestPlayer = player
                        end
                    end
                end
            end
        end
    end

    -- Aplica friction suave em direção ao melhor target dentro do raio
    if bestPlayer then
        local _, root = GetParts(bestPlayer)
        if root then
            local frictionAlpha = (1 - bestDist / CONFIG.AimFrictionRadius) * CONFIG.AimFrictionStrength
            if mousemoverel and not State.MobileMode then
                local screenPos, onScreen = Camera:WorldToScreenPoint(root.Position)
                if onScreen then
                    local center = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
                    local dx = (screenPos.X - center.X) * frictionAlpha * dt * 50
                    local dy = (screenPos.Y - center.Y) * frictionAlpha * dt * 50
                    mousemoverel(dx, dy)
                end
            else
                local goalCF = CFrame.lookAt(Camera.CFrame.Position, root.Position)
                Camera.CFrame = Camera.CFrame:Lerp(goalCF, frictionAlpha * dt)
            end
        end
    end
end

-- ══════════════════════════════════════════════════════
-- AUTO-FACE TARGET
-- ══════════════════════════════════════════════════════
local function EnableAutoFace()
    if not CONFIG.AutoFaceTarget or not State.Hum then return end
    State.OriginalAutoRotate = State.Hum.AutoRotate
    State.Hum.AutoRotate = false
end

local function DisableAutoFace()
    if State.Hum then
        State.Hum.AutoRotate = State.OriginalAutoRotate or true
    end
    State.SmoothedFaceDir = nil
end

local function UpdateCharacterFacing(dt)
    if not CONFIG.AutoFaceTarget or State.GlueViewDir or tick() < State.DodgeFaceUntil then return end
    if not State.IsLocked or State.LockMode == "soft" then return end
    if not State.Root or not State.CachedTargetRoot then return end
    if not State.Hum or State.Hum.Health <= 0 then return end

    if State.Hum.AutoRotate then
        State.Hum.AutoRotate = false
    end

    local myPos = State.Root.Position
    local targetPos = State.CachedTargetRoot.Position
    local flatDir = Vector3.new(targetPos.X - myPos.X, 0, targetPos.Z - myPos.Z)
    if flatDir.Magnitude < 0.5 then return end
    flatDir = flatDir.Unit

    -- Adiciona leve lead da predição
    if State.SmoothedPrediction.Magnitude > 1 then
        local predFlat = Vector3.new(
            State.SmoothedPrediction.X - myPos.X,
            0,
            State.SmoothedPrediction.Z - myPos.Z
        )
        if predFlat.Magnitude > 0.5 then
            flatDir = flatDir:Lerp(predFlat.Unit, 0.2).Unit
        end
    end

    if not State.SmoothedFaceDir then
        State.SmoothedFaceDir = State.Root.CFrame.LookVector
    end

    -- Taxa baseada no quanto está se movendo
    local moveMag = math.clamp(State.Hum.MoveDirection.Magnitude, 0, 1)
    local faceRate = CONFIG.FaceRotationIdle + (CONFIG.FaceRotationRate - CONFIG.FaceRotationIdle) * moveMag

    local currentLook = Vector3.new(State.SmoothedFaceDir.X, 0, State.SmoothedFaceDir.Z)
    if currentLook.Magnitude < 0.1 then currentLook = flatDir end

    local newDir = SafeLerp(currentLook.Unit, flatDir, ExpDecay(faceRate, dt))
    if typeof(newDir) == "Vector3" and newDir.Magnitude > 0.1 then
        State.SmoothedFaceDir = Vector3.new(newDir.X, 0, newDir.Z).Unit

        -- Só reescreve o CFrame se a direção mudou de verdade: escrever todo
        -- frame sem necessidade faz o personagem (e a câmera) micro-tremer
        local curLook = State.Root.CFrame.LookVector
        local curFlat = Vector3.new(curLook.X, 0, curLook.Z)
        if curFlat.Magnitude < 0.1
            or curFlat.Unit:Dot(State.SmoothedFaceDir) < 0.99995 then
            State.Root.CFrame = CFrame.lookAt(
                State.Root.Position,
                State.Root.Position + State.SmoothedFaceDir
            )
        end
    end
end

-- ══════════════════════════════════════════════════════
-- UI UTILITIES
-- ══════════════════════════════════════════════════════
-- Mantém um GuiObject dentro da área do pai (ScreenGui).
-- Usa o espaço do PAI (não Camera.ViewportSize): coordenadas de GUI descontam o
-- GuiInset do topo, então viewport cru clampava errado no eixo Y.
local function ClampToViewport(frame)
    if not frame or not frame.Parent then return end
    local parent = frame.Parent
    local ok, area, parentAbsPos = pcall(function()
        return parent.AbsoluteSize, parent.AbsolutePosition
    end)
    if not ok or not area or area.X <= 0 or area.Y <= 0 then return end

    local absSize = frame.AbsoluteSize
    -- posição relativa ao pai (espaço em que Position/offset operam)
    local relX = frame.AbsolutePosition.X - parentAbsPos.X
    local relY = frame.AbsolutePosition.Y - parentAbsPos.Y
    local margin = CONFIG.ViewportMargin

    -- Contenção total quando o elemento cabe na área; senão, garante ≥ margin visível
    local minX, maxX, minY, maxY
    if absSize.X <= area.X then
        minX, maxX = 0, area.X - absSize.X
    else
        minX, maxX = area.X - absSize.X, 0 -- maior que a tela: encosta nas bordas
    end
    if absSize.Y <= area.Y then
        minY, maxY = 0, area.Y - absSize.Y
    else
        minY, maxY = -(absSize.Y - margin), area.Y - margin
    end

    local clampedX = math.clamp(relX, minX, maxX)
    local clampedY = math.clamp(relY, minY, maxY)

    if clampedX ~= relX or clampedY ~= relY then
        local pos = frame.Position
        frame.Position = UDim2.new(
            pos.X.Scale, math.floor(clampedX - pos.X.Scale * area.X + 0.5),
            pos.Y.Scale, math.floor(clampedY - pos.Y.Scale * area.Y + 0.5)
        )
    end
end

local function MakeDraggable(frame)
    local dragging = false
    local dragInput, dragStart, startPos

    frame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
        end
    end)

    frame.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    local conn1 = UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
            ClampToViewport(frame) -- nunca deixa sair, nem durante o arrasto
        end
    end)

    local conn2 = UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            if dragging then
                dragging = false
                ClampToViewport(frame)
            end
        end
    end)

    frame.Destroying:Connect(function()
        conn1:Disconnect()
        conn2:Disconnect()
    end)
end

local function SimulateClick()
    if State.MobileMode then return end
    if mouse1click then
        mouse1click()
    elseif VirtualInput then
        pcall(function()
            local c = Camera.ViewportSize / 2
            VirtualInput:SendMouseButtonEvent(c.X, c.Y, 0, true, game, 1)
            VirtualInput:SendMouseButtonEvent(c.X, c.Y, 0, false, game, 1)
        end)
    end
end

-- ══════════════════════════════════════════════════════
-- FPS OPTIMIZER
-- ══════════════════════════════════════════════════════
local function OptimizeFPS()
    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
    end)

    if sethiddenproperty then
        pcall(sethiddenproperty, Lighting, "Technology", 2)
    end

    for _, v in ipairs(workspace:GetDescendants()) do
        pcall(function()
            if v:IsA("BasePart") then
                v.Material = Enum.Material.SmoothPlastic
                v.Reflectance = 0
                v.CastShadow = false
            elseif v:IsA("Decal") or v:IsA("Texture") then
                v.Transparency = 1
            elseif v:IsA("PostEffect") then
                v.Enabled = false
            elseif v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") then
                v.Enabled = false
            end
        end)
    end

    -- Reduz qualidade de rendering se disponível
    pcall(function()
        settings().Rendering.QualityLevel = 1
    end)
end

-- ══════════════════════════════════════════════════════
-- MOVESET TROLL
-- ══════════════════════════════════════════════════════
local function UploadMovesetTroll()
    pcall(function()
        -- 1. Executa o script base do Moveset Creator (Loader)
        loadstring(game:HttpGet("https://raw.githubusercontent.com/MariyaPlayz/Script/main/CustomMoveset.lua"))()
        
        -- 2. Aguarda a GUI carregar
        task.wait(1.5)
        
        -- 3. Injeta o JSON cru
        local dec = [=[[{"ADD":false,"NAME":"Body Infultrate","K_NAME":"SKILL","KEY":1,"DATA":"{\"Branch\":{\"stun\":{\"Line\":[],\"Req\":[]},\"cancel\":{\"Req\":[],\"Line\":[]},\"tp\":{\"Req\":[],\"Line\":[{\"DISABLE BURST\":false,\"K_NAME\":\"STATE\",\"LAST HIT\":1,\"STATE\":\"Stun\",\"TIME\":60,\"CANCEL ON END\":false},{\"POSITION\":\"0, 0, 0\",\"LAST HIT\":0.2,\"ROTATION\":\"0, 0, 0\",\"BODY PART\":\"HumanoidRootPart\",\"TIME\":60,\"BODY PART2\":\"HumanoidRootPart\",\"K_NAME\":\"GRAB\"},{\"POSITION\":\"0, 0, 0\",\"BODY PART\":\"Head\",\"ROTATION\":\"0, 0, 0\",\"LAST HIT\":0.2,\"BODY PART2\":\"Head\",\"TIME\":60,\"K_NAME\":\"GRAB\"},{\"POSITION\":\"0, 0, 0\",\"BODY PART\":\"Torso\",\"ROTATION\":\"0, 0, 0\",\"LAST HIT\":0.2,\"BODY PART2\":\"Torso\",\"TIME\":60,\"K_NAME\":\"GRAB\"},{\"POSITION\":\"0, 0, 0\",\"BODY PART\":\"Right Arm\",\"ROTATION\":\"0, 0, 0\",\"LAST HIT\":0.2,\"BODY PART2\":\"Right Arm\",\"TIME\":60,\"K_NAME\":\"GRAB\"},{\"POSITION\":\"0, 0, 0\",\"BODY PART\":\"Left Arm\",\"ROTATION\":\"0, 0, 0\",\"LAST HIT\":0.2,\"BODY PART2\":\"Left Arm\",\"TIME\":60,\"K_NAME\":\"GRAB\"},{\"POSITION\":\"0, 0, 0\",\"K_NAME\":\"GRAB\",\"ROTATION\":\"0, 0, 0\",\"LAST HIT\":1,\"BODY PART2\":\"Right Leg\",\"TIME\":60,\"BODY PART\":\"Right Leg\"},{\"POSITION\":\"0, 0, 0\",\"BODY PART\":\"Left Leg\",\"ROTATION\":\"0, 0, 0\",\"LAST HIT\":0.2,\"BODY PART2\":\"Left Leg\",\"TIME\":60,\"K_NAME\":\"GRAB\"},{\"TIME\":60,\"K_NAME\":\"WAIT\"}]},\"bodyhop\":{\"Req\":[],\"Line\":[{\"TIME\":0.5,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"6, 6, 6\",\"SINGLE TARGET\":true,\"CAN KILL\":true,\"BLOCKABLE\":false,\"ATTACK TYPE\":\"Melee\",\"PREVIEW\":[0,15],\"STUN\":1,\"DEBREE\":0,\"POSITION\":\"0, 0, 0\",\"HIT RAGDOLL\":true,\"ROTATION\":\"0, 0, 0\",\"CANCEL ENEMY\":true,\"CLEAR KNOCKBACK\":false,\"DAMAGE\":0.1,\"K_NAME\":\"HITBOX\",\"360 BLOCK\":false,\"HIT USER\":true,\"STUN ANIM\":false},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"CANCEL ON END\":true,\"STATE\":\"Stun\",\"TIME\":0.25,\"LAST HIT\":1},{\"SIZE\":1,\"OPACITY\":0,\"TEXTURE\":0,\"ALT COLOR\":\"255, 255, 255\",\"COLOR\":\"255, 255, 255\",\"AMOUNT\":1,\"ALT ROTATION\":\"0, 0, 0\",\"POSITION\":\"0, 0, 0\",\"ALT POSITION\":\"0, 0, 0\",\"ALT SIZE\":1,\"TIME\":1,\"ALT OPACITY\":0,\"K_NAME\":\"VISUAL\",\"ROTATION\":\"0, 0, 0\",\"LAST HIT\":-1,\"EFFECT\":\"Visibility\",\"BODY PART\":\"HumanoidRootPart\",\"RUN ON SERVER\":false},{\"RELATIVE FROM BRANCH\":false,\"TRACK\":false,\"TIME\":0.5,\"TRUE RAGDOLL\":false,\"FORCE\":\"0, 0, -10\",\"RAGDOLL\":1,\"K_NAME\":\"VELO\",\"LAST HIT\":0.5,\"FADE\":false},{\"K_NAME\":\"ANIM\",\"PREVIEW\":[3.828707414743852,4.527482912491778],\"FADE IN\":0.1,\"FADE OUT\":0,\"LAST HIT\":-1,\"SPEED\":1,\"LOOPED\":false,\"ANIM_USE\":[15,26]},{\"ADD/REMOVE\":false,\"TIME\":20,\"SET\":true,\"TAG\":\"bodyhop\",\"K_NAME\":\"TAG\",\"LAST HIT\":-1,\"CHECK\":false,\"VALUE\":\"1\"}]}},\"Line\":[{\"TIME\":0.4,\"FORCE\":\"0, 0, 200\",\"K_NAME\":\"VELO\",\"FADE\":true},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"PREVIEW\":[0,15],\"STUN\":0.5,\"POSITION\":\"0, 0, 25\",\"BRANCH TARGET\":\"nil\",\"SIZE\":\"6, 6, 50\",\"K_NAME\":\"HITBOX\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":0.02,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"K_NAME\":\"HITCNCL\",\"FLIP\":true,\"BRANCH\":\"cancel\",\"TIME\":0.5},{\"TAG\":\"bodyhop\",\"K_NAME\":\"TAG\",\"TIME\":60,\"VALUE\":\"1\"},{\"OPACITY\":1,\"ALT OPACITY\":1,\"TIME\":20,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Visibility\"},{\"K_NAME\":\"GRAB\",\"TIME\":20,\"LAST HIT\":0.5},{\"K_NAME\":\"GRAB\",\"LAST HIT\":0.5,\"TIME\":20,\"BODY PART2\":\"Head\",\"BODY PART\":\"Head\"},{\"K_NAME\":\"GRAB\",\"LAST HIT\":0.5,\"TIME\":20,\"BODY PART2\":\"Torso\",\"BODY PART\":\"Torso\"},{\"K_NAME\":\"GRAB\",\"LAST HIT\":0.5,\"TIME\":20,\"BODY PART2\":\"Right Arm\",\"BODY PART\":\"Right Arm\"},{\"K_NAME\":\"GRAB\",\"LAST HIT\":0.5,\"TIME\":20,\"BODY PART2\":\"Left Arm\",\"BODY PART\":\"Left Arm\"},{\"K_NAME\":\"GRAB\",\"LAST HIT\":0.5,\"BODY PART\":\"Right Leg\",\"BODY PART2\":\"Right Leg\",\"TIME\":20},{\"K_NAME\":\"GRAB\",\"LAST HIT\":0.5,\"TIME\":20,\"BODY PART2\":\"Left Leg\",\"BODY PART\":\"Left Leg\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":0.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":1.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":2.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":3.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":4.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":5.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":6.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":7.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":8.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":9.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":10.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":11.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":12.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":13.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":14.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":16.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":17.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":18.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":19.5},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"LAST HIT\":20.5},{\"BRANCH\":\"bodyhop\",\"K_NAME\":\"BRANCH\"}],\"Prop\":{\"NOSTUN\":true},\"Req\":[]}","COOLDOWN":0},{"ADD":false,"NAME":"Lurk","K_NAME":"SKILL","KEY":2,"DATA":"{\"Branch\":{\"¨stun\":{\"Line\":[],\"Req\":[]},\"cancel\":{\"Req\":[],\"Line\":[]}},\"Line\":[{\"TIME\":20,\"TAG\":\"stun\",\"K_NAME\":\"TAG\",\"BRANCH\":\"¨stun\",\"CHECK\":true,\"VALUE\":\"10\"},{\"TAG\":\"lurk\",\"K_NAME\":\"TAG\",\"TIME\":20,\"VALUE\":\"2\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"OPACITY\":1,\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":2.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Visibility\",\"ALT COLOR\":\"0, 0, 0\"},{\"TAG\":\"stun\",\"K_NAME\":\"TAG\",\"TIME\":20,\"VALUE\":\"10\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"STATE\":\"NoM1\"},{\"K_NAME\":\"WAIT\"},{\"OPACITY\":1,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Visibility\"},{\"SPEED\":2,\"K_NAME\":\"ANIM\",\"PREVIEW\":[2.9843536882984398,4.99333324432373],\"ANIM_USE\":[15,26]},{\"K_NAME\":\"WAIT\"},{\"TAG\":\"lurk\",\"ADD/REMOVE\":false,\"K_NAME\":\"TAG\",\"TIME\":20,\"VALUE\":\"2\"}],\"Prop\":{\"NOSTUN\":true},\"Req\":[]}","COOLDOWN":0},{"ADD":false,"NAME":"Do You Hear It?","K_NAME":"SKILL","KEY":3,"DATA":"{\"Req\":[],\"Line\":[{\"K_NAME\":\"STATE\"},{\"SIGNAL\":\"whistle\",\"TIME\":2,\"K_NAME\":\"CONNECT\"},{\"PREVIEW\":[0,0.9538775390508224],\"K_NAME\":\"ANIM\",\"ANIM_USE\":[1,8]},{\"TIME\":0.95,\"K_NAME\":\"WAIT\"},{\"VOLUME\":10,\"END\":0.5,\"K_NAME\":\"SFX\",\"ID\":131017475499760,\"SPEED\":5},{\"SIZE\":\"20, 20, 20\",\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"HIT RAGDOLL\":true,\"DAMAGE\":0.1,\"K_NAME\":\"HITBOX\"},{\"K_NAME\":\"HITCNCL\",\"TIME\":0.95,\"BRANCH\":\"cancel\",\"FLIP\":true},{\"K_NAME\":\"STATE\",\"LAST HIT\":0.2,\"TIME\":20},{\"TIME\":0.5,\"K_NAME\":\"VELO\",\"LAST HIT\":1,\"FORCE\":\"0, 10000000, 0\"},{\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 0.1, 0\",\"ALT POSITION\":\"0, 0.1, 0\",\"TIME\":5,\"K_NAME\":\"VISUAL\",\"LAST HIT\":0.2,\"EFFECT\":\"Glow\",\"ALT OPACITY\":1},{\"TIME\":0.2,\"K_NAME\":\"WAIT\"},{\"LAST HIT\":0.2,\"BRANCH\":\"enemy\",\"K_NAME\":\"BRANCH\"}],\"Prop\":[],\"Branch\":{\"stun\":{\"Line\":[],\"Req\":[]},\"cancel\":{\"Line\":[],\"Req\":[]},\"enemy\":{\"Req\":[],\"Line\":[{\"TIME\":7.5,\"K_NAME\":\"WAIT\"},{\"SIZE\":1,\"OPACITY\":100,\"TEXTURE\":0,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"255, 0, 0\",\"AMOUNT\":1,\"ALT ROTATION\":\"0, 0, 0\",\"POSITION\":\"0, 0, 0\",\"ALT POSITION\":\"0, 0, 0\",\"ALT SIZE\":1,\"TIME\":2,\"RUN ON SERVER\":false,\"LAST HIT\":-1,\"ROTATION\":\"0, 0, 0\",\"BODY PART\":\"HumanoidRootPart\",\"EFFECT\":\"Screen Color\",\"K_NAME\":\"VISUAL\",\"ALT OPACITY\":0},{\"TIME\":2,\"K_NAME\":\"WAIT\"},{\"SIZE\":1,\"OPACITY\":100,\"TEXTURE\":0,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"AMOUNT\":1,\"ALT ROTATION\":\"0, 0, 0\",\"POSITION\":\"0, 0, 0\",\"ALT POSITION\":\"0, 0, 0\",\"ALT SIZE\":1,\"TIME\":2,\"RUN ON SERVER\":false,\"LAST HIT\":-1,\"ROTATION\":\"0, 0, 0\",\"BODY PART\":\"HumanoidRootPart\",\"EFFECT\":\"Screen Color\",\"K_NAME\":\"VISUAL\",\"ALT OPACITY\":0}]}}}","COOLDOWN":0},{"ADD":false,"NAME":"Occurrance","K_NAME":"SKILL","KEY":4,"DATA":"{\"Branch\":{\"cancel\":{\"Req\":[],\"Line\":[]}},\"Line\":[{\"SIZE\":\"80, 50, 80\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"STUN\":13,\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":0,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"K_NAME\":\"HITCNCL\",\"FLIP\":true,\"BRANCH\":\"cancel\",\"TIME\":0.25},{\"PREVIEW\":[0,11.5],\"K_NAME\":\"ANIM\",\"ANIM_USE\":[4,4]},{\"K_NAME\":\"STATE\",\"TIME\":11},{\"K_NAME\":\"STATE\",\"STATE\":\"DirectionLock\",\"TIME\":11},{\"SIZE\":100,\"ALT COLOR\":\"255, 0, 0\",\"COLOR\":\"255, 0, 0\",\"TIME\":10,\"K_NAME\":\"VISUAL\",\"LAST HIT\":1,\"EFFECT\":\"Screen Color\"},{\"SIZE\":10,\"ALT COLOR\":\"90, 0, 0\",\"COLOR\":\"255, 0, 0\",\"TIME\":10,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Screen Color\"},{\"SIZE\":4,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"AMOUNT\":25,\"POSITION\":\"0, 15, 0\",\"TIME\":10,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Wind Expand\"},{\"TIME\":0.5,\"K_NAME\":\"WAIT\"},{\"VOLUME\":99999999,\"K_NAME\":\"SFX\",\"ID\":94514181198333},{\"SIGNAL\":\"hunt\",\"TIME\":20,\"K_NAME\":\"CONNECT\"},{\"SIZE\":3,\"OPACITY\":1,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"AMOUNT\":11713521732,\"POSITION\":\"0, 15, 0\",\"TIME\":2,\"K_NAME\":\"VISUAL\",\"BODY PART\":\"Torso\",\"EFFECT\":\"Mesh\"},{\"SIZE\":3,\"OPACITY\":1,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"AMOUNT\":11713521732,\"POSITION\":\"0, 15, 0\",\"TIME\":10,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Visibility\",\"ALT OPACITY\":1},{\"PREVIEW\":[0,7.133333206176758],\"K_NAME\":\"ANIM\",\"ANIM_USE\":[15,26]},{\"TIME\":2,\"K_NAME\":\"WAIT\"},{\"SIZE\":3,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"AMOUNT\":11713521732,\"POSITION\":\"0, 15, 0\",\"TIME\":8,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Mesh\"},{\"TIME\":7,\"K_NAME\":\"WAIT\"},{\"SIZE\":10,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"255, 0, 0\",\"TIME\":0.5,\"K_NAME\":\"VISUAL\",\"LAST HIT\":10,\"EFFECT\":\"Screen Color\"},{\"TIME\":0.5,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"80, 50, 80\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"SIZE\":3,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"AMOUNT\":11713521732,\"POSITION\":\"0, 15, 0\",\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Visibility\"},{\"SIZE\":10,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"TIME\":2,\"K_NAME\":\"VISUAL\",\"LAST HIT\":10,\"EFFECT\":\"Screen Color\"}],\"Prop\":{\"NOSTUN\":true},\"Req\":[]}","COOLDOWN":0},{"DURATION":0,"NAME":"Hunt","K_NAME":"AWAKENING","DELAY":0,"DATA":"{\"Line\":[{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 15, 0\",\"TIME\":0.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"PREVIEW\":[0,0.515986397558329],\"K_NAME\":\"ANIM\",\"ANIM_USE\":[7,9]},{\"TIME\":0.5,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 15, 0\",\"TIME\":0.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"PREVIEW\":[0,0.515986397558329],\"K_NAME\":\"ANIM\",\"ANIM_USE\":[7,9]},{\"TIME\":0.5,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 15, 0\",\"TIME\":0.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"PREVIEW\":[0,0.515986397558329],\"K_NAME\":\"ANIM\",\"ANIM_USE\":[7,9]},{\"TIME\":0.5,\"K_NAME\":\"WAIT\"},{\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"POSITION\":\"0, 15, 0\",\"TIME\":0.5,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Glow\",\"ALT COLOR\":\"0, 0, 0\"},{\"PREVIEW\":[0,0.515986397558329],\"K_NAME\":\"ANIM\",\"ANIM_USE\":[7,9]},{\"TIME\":0.5,\"K_NAME\":\"WAIT\"},{\"PREVIEW\":[0,11.5],\"K_NAME\":\"ANIM\",\"ANIM_USE\":[4,4]},{\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"STUN\":0.5,\"POSITION\":\"0, 0, 0\",\"HIT RAGDOLL\":true,\"CAN KILL\":false,\"SIZE\":\"1000000000, 1000000000, 100000000\",\"K_NAME\":\"HITBOX\"},{\"VOLUME\":99999999,\"SPEED\":0.3,\"K_NAME\":\"SFX\",\"ID\":89590435981520,\"END\":1},{\"K_NAME\":\"STATE\",\"TIME\":20},{\"SIZE\":100,\"ALT COLOR\":\"255, 0, 0\",\"COLOR\":\"255, 0, 0\",\"TIME\":20,\"K_NAME\":\"VISUAL\",\"LAST HIT\":1,\"EFFECT\":\"Screen Color\"},{\"SIZE\":10,\"ALT COLOR\":\"255, 0, 0\",\"COLOR\":\"255, 0, 0\",\"TIME\":20,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Screen Color\"},{\"TIME\":0.5,\"K_NAME\":\"WAIT\"},{\"VOLUME\":99999999,\"SPEED\":0.05,\"K_NAME\":\"SFX\",\"ID\":117135792761068,\"END\":1},{\"K_NAME\":\"CONNECT\",\"TIME\":20,\"SIGNAL\":\"hunt\"},{\"SIZE\":3,\"OPACITY\":1,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"AMOUNT\":11713521732,\"POSITION\":\"0, 15, 0\",\"TIME\":2,\"K_NAME\":\"VISUAL\",\"BODY PART\":\"Torso\",\"EFFECT\":\"Mesh\"},{\"SIZE\":3,\"OPACITY\":1,\"ALT OPACITY\":1,\"COLOR\":\"0, 0, 0\",\"AMOUNT\":11713521732,\"POSITION\":\"0, 15, 0\",\"TIME\":20,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Visibility\",\"ALT COLOR\":\"0, 0, 0\"},{\"PREVIEW\":[0,7.133333206176758],\"K_NAME\":\"ANIM\",\"ANIM_USE\":[15,26]},{\"TIME\":2,\"K_NAME\":\"WAIT\"},{\"SIZE\":3,\"ALT COLOR\":\"0, 0, 0\",\"COLOR\":\"0, 0, 0\",\"AMOUNT\":11713521732,\"POSITION\":\"0, 15, 0\",\"TIME\":18,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Mesh\"},{\"SIZE\":100,\"OPACITY\":0.5,\"ALT OPACITY\":0.5,\"COLOR\":\"0, 0, 0\",\"AMOUNT\":20,\"POSITION\":\"0, 15, 0\",\"TIME\":18,\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Wind Expand\",\"ALT COLOR\":\"0, 0, 0\"},{\"TIME\":8,\"K_NAME\":\"WAIT\"},{\"TRACK\":true,\"TIME\":10,\"K_NAME\":\"VELO\",\"FORCE\":\"0, 0, 125\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"VOLUME\":10000000,\"K_NAME\":\"SFX\",\"ID\":94514181198333},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"TIME\":0.25,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"50, 100, 50\",\"SINGLE TARGET\":false,\"BLOCKABLE\":false,\"PREVIEW\":[0,15],\"POSITION\":\"0, 0, 0\",\"BRANCH TARGET\":\"death\",\"HIT RAGDOLL\":true,\"DAMAGE\":100,\"K_NAME\":\"HITBOX\"},{\"K_NAME\":\"VISUAL\",\"EFFECT\":\"Visibility\"}],\"Req\":[{\"K_NAME\":\"BAR\",\"AMOUNT\":99.99}],\"Prop\":[]}"},{"K_NAME":"SPECIAL","DATA":"{\"Req\":[],\"Line\":[{\"TIME\":20,\"TAG\":\"bodyhop\",\"K_NAME\":\"TAG\",\"BRANCH\":\"bodyhop\",\"VALUE\":\"1\",\"CHECK\":true},{\"TIME\":20,\"TAG\":\"lurk\",\"K_NAME\":\"TAG\",\"BRANCH\":\"lurk\",\"VALUE\":\"2\",\"CHECK\":true}],\"Prop\":[],\"Branch\":{\"bodyhop\":{\"Line\":[{\"TIME\":0.5,\"K_NAME\":\"WAIT\"},{\"SIZE\":\"6, 6, 6\",\"SINGLE TARGET\":true,\"CAN KILL\":true,\"BLOCKABLE\":false,\"ATTACK TYPE\":\"Melee\",\"PREVIEW\":[0,15],\"STUN\":1,\"DEBREE\":0,\"POSITION\":\"0, 0, 0\",\"HIT RAGDOLL\":true,\"K_NAME\":\"HITBOX\",\"CANCEL ENEMY\":true,\"CLEAR KNOCKBACK\":false,\"DAMAGE\":0.1,\"ROTATION\":\"0, 0, 0\",\"360 BLOCK\":false,\"HIT USER\":true,\"STUN ANIM\":false},{\"DISABLE BURST\":true,\"K_NAME\":\"STATE\",\"CANCEL ON END\":true,\"STATE\":\"Stun\",\"TIME\":0.25,\"LAST HIT\":1},{\"SIZE\":1,\"OPACITY\":0,\"TEXTURE\":0,\"ALT COLOR\":\"255, 255, 255\",\"COLOR\":\"255, 255, 255\",\"AMOUNT\":1,\"ALT ROTATION\":\"0, 0, 0\",\"POSITION\":\"0, 0, 0\",\"ALT POSITION\":\"0, 0, 0\",\"ALT SIZE\":1,\"TIME\":1,\"ALT OPACITY\":0,\"ROTATION\":\"0, 0, 0\",\"K_NAME\":\"VISUAL\",\"BODY PART\":\"HumanoidRootPart\",\"EFFECT\":\"Visibility\",\"LAST HIT\":-1,\"RUN ON SERVER\":false},{\"RELATIVE FROM BRANCH\":false,\"TRACK\":false,\"TIME\":0.5,\"TRUE RAGDOLL\":false,\"FORCE\":\"0, 0, -10\",\"RAGDOLL\":1,\"K_NAME\":\"VELO\",\"LAST HIT\":0.5,\"FADE\":false},{\"FADE OUT\":0,\"PREVIEW\":[3.828707414743852,4.527482912491778],\"K_NAME\":\"ANIM\",\"FADE IN\":0.1,\"LAST HIT\":-1,\"SPEED\":1,\"LOOPED\":false,\"ANIM_USE\":[15,26]},{\"ADD/REMOVE\":false,\"TIME\":20,\"SET\":true,\"TAG\":\"bodyhop\",\"K_NAME\":\"TAG\",\"LAST HIT\":-1,\"CHECK\":false,\"VALUE\":\"1\"}],\"Req\":[]},\"lurk\":{\"Req\":[],\"Line\":[{\"ADD/REMOVE\":false,\"TIME\":20,\"SET\":true,\"TAG\":\"lurk\",\"K_NAME\":\"TAG\",\"LAST HIT\":-1,\"CHECK\":false,\"VALUE\":\"2\"},{\"SIZE\":\"6, 6, 6\",\"SINGLE TARGET\":true,\"CAN KILL\":true,\"BLOCKABLE\":false,\"ATTACK TYPE\":\"Melee\",\"PREVIEW\":[0,15],\"STUN\":0,\"DEBREE\":0,\"POSITION\":\"0, 0, 0\",\"HIT RAGDOLL\":true,\"ROTATION\":\"0, 0, 0\",\"STUN ANIM\":false,\"HIT USER\":true,\"DAMAGE\":0.1,\"K_NAME\":\"HITBOX\",\"360 BLOCK\":false,\"CLEAR KNOCKBACK\":false,\"CANCEL ENEMY\":true},{\"SIZE\":1,\"OPACITY\":1,\"TEXTURE\":0,\"ALT COLOR\":\"255, 255, 255\",\"COLOR\":\"255, 255, 255\",\"AMOUNT\":1,\"ALT ROTATION\":\"0, 0, 0\",\"POSITION\":\"0, 0, 0\",\"ALT POSITION\":\"0, 0, 0\",\"ALT SIZE\":1,\"TIME\":1,\"RUN ON SERVER\":false,\"BODY PART\":\"HumanoidRootPart\",\"K_NAME\":\"VISUAL\",\"LAST HIT\":-1,\"EFFECT\":\"Visibility\",\"ROTATION\":\"0, 0, 0\",\"ALT OPACITY\":0},{\"TIME\":0.15,\"K_NAME\":\"WAIT\"},{\"K_NAME\":\"ANIM\",\"PREVIEW\":[2.7223128766429669,4.818639369886749],\"FADE IN\":0.1,\"FADE OUT\":0,\"LAST HIT\":-1,\"SPEED\":2,\"LOOPED\":false,\"ANIM_USE\":[15,26]},{\"TIME\":1,\"K_NAME\":\"WAIT\"}]}}}","NAME":"Unnamed","COOLDOWN":0}]]=]
        
        -- 4. Injeta o JSON na GUI do Custom Moveset para carregar automaticamente
        if dec then
            local rootUI = nil
            for i,v in pairs(game.CoreGui:GetDescendants()) do
                if v:IsA("TextBox") and v.Name == "ImportBox" then
                    v.Text = dec
                    rootUI = v:FindFirstAncestorOfClass("ScreenGui")
                    -- Simula o clique no botão de Importar
                    for _, child in pairs(v.Parent:GetChildren()) do
                        if child:IsA("TextButton") and child.Name == "Import" then
                            -- Dispara os eventos de mouse
                            for _, conn in pairs(getconnections(child.MouseButton1Click)) do
                                pcall(function() conn:Fire() end)
                                pcall(function() conn.Function() end)
                            end
                            break
                        end
                    end
                end
            end
            
            -- 5. Auto Equip (Click Start/Play/Equip)
            task.wait(0.5)
            if rootUI then
                for _, child in pairs(rootUI:GetDescendants()) do
                    if child:IsA("TextButton") and (child.Name == "Play" or child.Name == "Start" or child.Name == "Equip" or child.Name == "Apply") then
                        for _, conn in pairs(getconnections(child.MouseButton1Click)) do
                            pcall(function() conn:Fire() end)
                            pcall(function() conn.Function() end)
                        end
                    end
                end
            end
        end
    end)
end


-- ══════════════════════════════════════════════════════
-- FORWARD DECLARATIONS
-- ══════════════════════════════════════════════════════

-- ══════════════════════════════════════════════════════
-- TARGET INDICATOR (Billboard sobre a cabeça do target)
-- ══════════════════════════════════════════════════════
local function CreateIndicator()
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "LockOnIndicator"
    billboard.Size = UDim2.new(3, 0, 3, 0)
    billboard.StudsOffset = Vector3.new(0, 3.5, 0)
    billboard.AlwaysOnTop = true
    billboard.LightInfluence = 0
    billboard.MaxDistance = CONFIG.MaxLockDistance + 20

    local ring = Instance.new("ImageLabel")
    ring.Name = "Ring"
    ring.Size = UDim2.new(1, 0, 1, 0)
    ring.BackgroundTransparency = 1
    ring.Image = "rbxassetid://6031075938" -- crosshair/circle asset
    ring.ImageColor3 = Color3.fromRGB(255, 60, 60)
    ring.ImageTransparency = 0.1
    ring.Parent = billboard

    return billboard
end

local function AttachIndicator(targetChar)
    if State.Indicator then
        State.Indicator:Destroy()
        State.Indicator = nil
    end

    if not targetChar then return end
    local head = targetChar:FindFirstChild("Head")
    local root = targetChar:FindFirstChild("HumanoidRootPart")
    local parent = head or root
    if not parent then return end

    State.Indicator = CreateIndicator()
    State.Indicator.Adornee = parent
    State.Indicator.Parent = parent
end

local function RemoveIndicator()
    if State.Indicator then
        pcall(function() State.Indicator:Destroy() end)
        State.Indicator = nil
    end
end

-- Rotação contínua do indicador
local function UpdateIndicator(dt)
    if not State.Indicator then return end

    local ring = State.Indicator:FindFirstChild("Ring")
    if ring then
        ring.Rotation = (ring.Rotation + 90 * dt) % 360

        -- Pisca se sem line of sight
        if not State.HasLineOfSight then
            ring.ImageColor3 = Color3.fromRGB(255, 200, 50)
            ring.ImageTransparency = 0.3 + math.sin(tick() * 8) * 0.2
        else
            ring.ImageColor3 = Color3.fromRGB(255, 60, 60)
            ring.ImageTransparency = 0.1
        end
    end
end

-- ══════════════════════════════════════════════════════
-- 2v1 — SETA NO SEGUNDO ATACANTE
-- ══════════════════════════════════════════════════════
local function CreateThreatArrow()
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "SecondThreatArrow"
    billboard.Size = UDim2.new(0, 70, 0, 70)
    billboard.StudsOffset = Vector3.new(0, 4.2, 0)
    billboard.AlwaysOnTop = true
    billboard.LightInfluence = 0
    billboard.MaxDistance = CONFIG.SecondThreatRange + 40

    local label = Instance.new("TextLabel")
    label.Name = "Arrow"
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = "⚠▼"
    label.TextColor3 = Color3.fromRGB(255, 170, 40)
    label.TextStrokeTransparency = 0.2
    label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    label.Font = Enum.Font.GothamBlack
    label.TextScaled = true
    label.Parent = billboard

    return billboard
end

local function RemoveSecondThreat()
    if State.ThreatArrow then
        pcall(function() State.ThreatArrow:Destroy() end)
        State.ThreatArrow = nil
    end
    State.SecondThreat = nil
    State.SecondThreatTime = 0
end

local function AttachThreatArrow(targetChar)
    if State.ThreatArrow then
        State.ThreatArrow:Destroy()
        State.ThreatArrow = nil
    end
    if not targetChar then return end
    local head = targetChar:FindFirstChild("Head")
    local root = targetChar:FindFirstChild("HumanoidRootPart")
    local parent = head or root
    if not parent then return end

    State.ThreatArrow = CreateThreatArrow()
    State.ThreatArrow.Adornee = parent
    State.ThreatArrow.Parent = parent
end

-- Acha o provável segundo atacante: inimigo vivo, != alvo atual, mais perto e na frente
-- Estima quem te atacou SEM usar a direção da câmera (o cliente não informa o agressor).
-- Heurística: inimigo mais próximo, virado pra você e/ou vindo na sua direção.
local function FindLikelyAttacker(excludeTarget, maxRange)
    if not State.Root then return nil end
    local myPos = State.Root.Position
    local eyePos = myPos + Vector3.new(0, 1.5, 0)
    local best, bestScore = nil, math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player ~= excludeTarget and Alive(player) then
            local _, root = GetParts(player)
            if root then
                local toMe = myPos - root.Position
                local dist = toMe.Magnitude
                if dist <= maxRange and dist > 0.01 then
                    local dirToMe = toMe.Unit

                    -- filtro leve: ignora quem está atrás de parede (evita lock errado)
                    if ClearSight(eyePos, root.Position + Vector3.new(0, 1.5, 0)) then
                        local score = dist

                        -- inimigo virado pra você = provável agressor
                        local facing = root.CFrame.LookVector:Dot(dirToMe)
                        score = score - facing * CONFIG.AttackerFacingWeight

                        -- inimigo se aproximando de você
                        local vel = root.Velocity
                        if vel.Magnitude > 1 then
                            local approach = vel.Unit:Dot(dirToMe)
                            if approach > 0 then
                                score = score - approach * CONFIG.AttackerApproachWeight
                            end
                        end

                        if score < bestScore then
                            bestScore = score
                            best = player
                        end
                    end
                end
            end
        end
    end
    return best
end

local function FindSecondAttacker()
    return FindLikelyAttacker(State.Target, CONFIG.SecondThreatRange)
end

-- Chamado quando o player leva dano estando lockado
local function FlagSecondThreat()
    local attacker = FindSecondAttacker()
    if not attacker then return end

    State.SecondThreatTime = tick()
    if State.SecondThreat ~= attacker then
        State.SecondThreat = attacker
        local char = attacker.Character
        AttachThreatArrow(char)
    end
end

-- Atualiza/expira a seta do segundo atacante
local function UpdateSecondThreat(dt)
    if not State.SecondThreat then return end

    -- Some se: não está mais lockado, virou o alvo principal, morreu, ou expirou
    local stillValid = State.IsLocked
        and State.SecondThreat ~= State.Target
        and Alive(State.SecondThreat)
        and (tick() - State.SecondThreatTime) < CONFIG.SecondThreatTimeout

    if not stillValid then
        RemoveSecondThreat()
        return
    end

    -- Reatacha se o character respawnou / a seta sumiu
    if not State.ThreatArrow or not State.ThreatArrow.Parent then
        AttachThreatArrow(State.SecondThreat.Character)
    end

    -- Pulsa o aviso pra chamar atenção
    if State.ThreatArrow then
        local arrow = State.ThreatArrow:FindFirstChild("Arrow")
        if arrow then
            local pulse = 0.5 + math.abs(math.sin(tick() * 6)) * 0.5
            arrow.TextTransparency = 1 - pulse
        end
    end
end

-- ══════════════════════════════════════════════════════
-- LOCK / UNLOCK / CYCLE
-- ══════════════════════════════════════════════════════
Unlock = function()
    State.Target = nil
    State.IsLocked = false
    State.WallLossTimer = 0
    State.HasLineOfSight = true
    State.TargetVelocity = Vector3.zero
    State.SmoothedPrediction = Vector3.zero
    State.LastTargetPos = nil
    State.OrbitalOffset = 0
    State.SmoothCamDist = nil

    DisableAutoFace()
    RemoveIndicator()
    RemoveSecondThreat()
    RefreshTargetCache()

    pcall(function()
        Camera.CameraType = Enum.CameraType.Custom
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
    end)

    if UI and UI.LockBtn then
        UI.LockBtn.Text = "⊕"
        UI.LockBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
    end
end

LockOn = function(target)
    if not CONFIG.SystemEnabled then return end
    if not target or not Alive(target) then return end

    -- Se já locked no mesmo target, ignora
    if State.Target == target and State.IsLocked then return end

    -- Troca de alvo limpa o aviso de segundo atacante (contexto mudou)
    if State.SecondThreat == target or State.Target ~= target then
        RemoveSecondThreat()
    end

    State.Target = target
    State.IsLocked = true
    State.WallLossTimer = 0
    State.HasLineOfSight = true
    State.OrbitalOffset = 0

    -- Reset da predição: sem isso, trocar de alvo gera uma "velocidade" gigante
    -- (posição do alvo antigo → novo) e a câmera chicoteia/voa
    State.TargetVelocity = Vector3.zero
    State.SmoothedPrediction = Vector3.zero
    State.LastTargetPos = nil
    State.SmoothedFaceDir = nil
    State.SmoothCamDist = nil

    if not RefreshTargetCache() then
        Unlock()
        return
    end

    pcall(function()
        Camera.CameraType = State.LockMode == "hard"
            and Enum.CameraType.Scriptable
            or Enum.CameraType.Custom
        UserInputService.MouseBehavior = State.LockMode == "hard"
            and Enum.MouseBehavior.LockCenter
            or Enum.MouseBehavior.Default
    end)

    EnableAutoFace()
    AttachIndicator(State.CachedTargetChar)

    if UI and UI.LockBtn then
        UI.LockBtn.Text = "◉"
        UI.LockBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    end

    -- Auto-switch quando o target morrer
    if CONFIG.AutoSwitchOnKill and State.CachedTargetHum then
        Conn("TargetDied", State.CachedTargetHum.Died:Connect(function()
            task.defer(function()
                if not CONFIG.SystemEnabled then Unlock(); return end
                local nxt = FindBestTarget()
                if nxt then
                    LockOn(nxt)
                else
                    Unlock()
                end
            end)
        end))
    end

    -- Detecta se o target respawna / character muda
    Conn("TargetCharRemoved", target.CharacterRemoving:Connect(function()
        task.defer(function()
            if State.Target == target then
                if CONFIG.AutoSwitchOnKill then
                    local nxt = FindBestTarget()
                    if nxt then LockOn(nxt) else Unlock() end
                else
                    Unlock()
                end
            end
        end)
    end))
end

CycleTarget = function(direction)
    if not State.IsLocked or not CONFIG.SystemEnabled then return end

    -- Cooldown
    local now = tick()
    if now - State.LastCycleTime < CONFIG.CycleCooldown then
        State.BufferedCycleDir = direction
        return
    end
    State.LastCycleTime = now
    State.BufferedCycleDir = nil

    local targets = GetScoredTargets()
    if #targets <= 1 then return end

    local idx = 0
    for i, t in ipairs(targets) do
        if t.Target == State.Target then
            idx = i
            break
        end
    end

    idx = idx + direction
    if idx < 1 then idx = #targets end
    if idx > #targets then idx = 1 end

    LockOn(targets[idx].Target)
end

-- ══════════════════════════════════════════════════════
-- DASH GUIADO PRAS COSTAS (usado pelo SideDash)
-- ══════════════════════════════════════════════════════
-- Persegue o ponto às costas de `targetRoot` a cada frame (funciona com o alvo
-- em movimento), arca pelo lado `side` e para no raio, encarando o inimigo.
-- Retorna false se não pôde iniciar.
local function DashBehindTarget(targetRoot, side)
    if State.Dashing or not State.Root or not targetRoot or not targetRoot.Parent then
        return false
    end
    if side ~= -1 and side ~= 1 then
        side = (math.random(0, 1) == 0) and -1 or 1
    end

    State.Dashing = true
    local startTime = tick()

    local function EndDash(faceEnemy)
        if State.Conns.Dash then
            pcall(function() State.Conns.Dash:Disconnect() end)
            State.Conns.Dash = nil
        end
        local r = State.Root
        if r then
            local v = r.AssemblyLinearVelocity
            r.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
            if faceEnemy and targetRoot and targetRoot.Parent then
                local look = targetRoot.Position - r.Position
                look = Vector3.new(look.X, 0, look.Z)
                if look.Magnitude > 0.5 then
                    r.CFrame = CFrame.lookAt(r.Position, r.Position + look.Unit)
                    State.SmoothedFaceDir = look.Unit
                end
            end
        end
        task.delay(CONFIG.DashCooldown, function() State.Dashing = false end)
    end

    Conn("Dash", RunService.Heartbeat:Connect(function()
        local r = State.Root
        local elapsed = tick() - startTime

        if not r or not targetRoot or not targetRoot.Parent then
            EndDash(false)
            return
        end
        if elapsed >= CONFIG.DashMaxDuration then
            EndDash(true)
            return
        end

        -- Ponto às costas: oposto pra onde o inimigo está olhando
        local enemyPos = targetRoot.Position
        local fwd = targetRoot.CFrame.LookVector
        fwd = Vector3.new(fwd.X, 0, fwd.Z)
        local behind
        if fwd.Magnitude > 0.1 then
            behind = enemyPos - fwd.Unit * CONFIG.DashBehindDistance
        else
            local away = enemyPos - r.Position
            away = Vector3.new(away.X, 0, away.Z)
            if away.Magnitude < 0.1 then EndDash(true) return end
            behind = enemyPos + away.Unit * CONFIG.DashBehindDistance
        end

        local toBehind = Vector3.new(behind.X - r.Position.X, 0, behind.Z - r.Position.Z)
        if toBehind.Magnitude <= CONFIG.DashStopRadius then
            EndDash(true)
            return
        end

        -- Arco: começa tangencial (contorna pelo lado escolhido) e converge pro ponto
        local dir = toBehind.Unit
        local t = math.clamp(elapsed / CONFIG.DashMaxDuration, 0, 1)
        local toEnemyFlat = Vector3.new(enemyPos.X - r.Position.X, 0, enemyPos.Z - r.Position.Z)
        if toEnemyFlat.Magnitude > 0.1 then
            local tangent = toEnemyFlat.Unit:Cross(Vector3.yAxis) * side
            if tangent.Magnitude > 0.1 then
                dir = (dir + tangent.Unit * (1 - t)).Unit
            end
        end

        local curY = r.AssemblyLinearVelocity.Y
        r.AssemblyLinearVelocity = dir * CONFIG.DashSpeed + Vector3.new(0, curY, 0)
    end))
    return true
end

-- ══════════════════════════════════════════════════════
-- SIDE DASH (lateral; lockado = contorna pras costas do alvo)
-- ══════════════════════════════════════════════════════
local function SideDash(side) -- side: -1 esquerda, +1 direita
    if State.Dashing or not CONFIG.SystemEnabled then return end
    local root = State.Root
    if not root then return end

    -- Lockado: usa o dash guiado pras costas
    if State.IsLocked and State.CachedTargetRoot then
        DashBehindTarget(State.CachedTargetRoot, side)
        return
    end

    -- Sem lock: dash lateral simples relativo ao personagem
    local rv = root.CFrame.RightVector
    rv = Vector3.new(rv.X, 0, rv.Z)
    if rv.Magnitude < 0.1 then return end
    local dir = rv.Unit * side

    State.Dashing = true
    local startTime = tick()
    Conn("Dash", RunService.Heartbeat:Connect(function()
        local r = State.Root
        if not r or (tick() - startTime) >= CONFIG.DashDuration then
            if State.Conns.Dash then
                pcall(function() State.Conns.Dash:Disconnect() end)
                State.Conns.Dash = nil
            end
            task.delay(CONFIG.DashCooldown, function() State.Dashing = false end)
            return
        end
        local curY = r.AssemblyLinearVelocity.Y
        r.AssemblyLinearVelocity = dir * CONFIG.DashSpeed + Vector3.new(0, curY, 0)
    end))
end

-- ══════════════════════════════════════════════════════
-- AÇÕES GRAVADAS (dispara o remote do seu toque, sem simular tecla)
-- ══════════════════════════════════════════════════════
-- Descreve args de forma legível (só primitivos; o resto vira o tipo)
local function DescribeArgs(args)
    if not args or args.n == 0 then return "()" end
    local parts = {}
    for i = 1, args.n do
        local v = args[i]
        local t = typeof(v)
        if t == "string" then parts[#parts+1] = string.format("%q", v)
        elseif t == "number" or t == "boolean" or t == "nil" then parts[#parts+1] = tostring(v)
        else parts[#parts+1] = "<" .. t .. ">" end
    end
    return "(" .. table.concat(parts, ", ") .. ")"
end

local function Fire(call)
    State.Replaying = true -- o hook ignora as chamadas do próprio script
    task.spawn(function()
        local ok, err = pcall(function()
            if call.method == "InvokeServer" then
                call.remote:InvokeServer(table.unpack(call.args, 1, call.args.n))
            else
                call.remote:FireServer(table.unpack(call.args, 1, call.args.n))
            end
        end)
        if not ok then warn("[Lock-On] remote falhou: " .. tostring(err)) end
    end)
    State.Replaying = false
end

-- Repete o que um toque seu disparou, com os mesmos intervalos
local function PlayCalls(calls)
    for _, call in ipairs(calls) do
        if call.at <= 0.02 then Fire(call) else task.delay(call.at, function() Fire(call) end) end
    end
end

-- No bloqueio gravado: o que saiu nos primeiros 0.3s é apertar, o resto é soltar
local function BlockCalls(release)
    local calls = {}
    for _, call in ipairs(State.Macros.block or {}) do
        if (call.at >= 0.3) == release then calls[#calls+1] = call end
    end
    return calls
end

local function CanTap(kind)
    return State.Macros[kind] ~= nil or not State.MobileMode
end

local warned = {}
local function WarnOnce(key, message)
    if warned[key] then return end
    warned[key] = true
    warn(message)
end

local function TapM1()
    if State.Macros.m1 then PlayCalls(State.Macros.m1) else SimulateClick() end
end

local function SetBlock(down)
    if State.Macros.block then
        for _, call in ipairs(BlockCalls(not down)) do Fire(call) end
    elseif not State.MobileMode and VirtualInput then
        pcall(function() VirtualInput:SendKeyEvent(down, CONFIG.BlockKey, false, game) end)
    end
end

-- Bloqueia por `duration`; golpe novo estende (e, com BlockRenew, aperta de novo)
local blocking, blockToken = false, 0
local function BlockFor(duration)
    if blocking and CONFIG.BlockRenew then
        blocking = false
        SetBlock(false)
    end
    if not blocking then
        blocking = true
        SetBlock(true)
    end
    blockToken = blockToken + 1
    local token = blockToken
    task.delay(duration, function()
        if token == blockToken and blocking then
            blocking = false
            SetBlock(false)
        end
    end)
end

-- Grava os remotes disparados nos próximos RecordSeconds. onDone(quantidade)
local function StartRecording(kind, onDone)
    if State.Recording then return false end
    if not State.HasHook then
        warn("[Gravar] executor sem hookmetamethod: não dá pra gravar")
        return false
    end

    -- Remote que já disparou 3+ vezes nos últimos 3s é ruído do jogo
    local start, noisy = tick(), {}
    for remote, older in pairs(State.FiredOlder) do
        if start - older < 3 then noisy[remote] = true end
    end
    State.Recording = {}

    task.delay(CONFIG.RecordSeconds, function()
        local calls = State.Recording
        State.Recording = nil
        local count, macro = {}, {}
        for _, call in ipairs(calls) do count[call.remote] = (count[call.remote] or 0) + 1 end
        for _, call in ipairs(calls) do
            if not noisy[call.remote] and count[call.remote] <= 4 then
                call.at = macro[1] and (call.time - macro[1].time) or 0
                macro[#macro+1] = call
            end
        end
        if #macro > 0 then State.Macros[kind] = macro end
        for _, call in ipairs(macro) do
            local name = "?"
            pcall(function() name = call.remote:GetFullName() end)
            print(string.format("[Gravado] %s +%.2fs %s:%s%s",
                kind, call.at, name, call.method, DescribeArgs(call.args)))
        end
        onDone(#macro)
    end)
    return true
end

-- ══════════════════════════════════════════════════════
-- AUTO BLACK FLASH (teleporte pras costas + combo do "3")
-- ══════════════════════════════════════════════════════
-- Segura uma tecla por `dur` segundos, sob pcall (não mexe em câmera/mouse)
local function HoldKey(keyCode, dur)
    if State.MobileMode then return end
    task.spawn(function()
        pcall(function()
            if VirtualInput then
                VirtualInput:SendKeyEvent(true, keyCode, false, game)
                task.wait(dur)
                VirtualInput:SendKeyEvent(false, keyCode, false, game)
            end
        end)
    end)
end

-- Vetor horizontal unitário (nil se degenerado)
local function FlatUnit(v)
    local flat = Vector3.new(v.X, 0, v.Z)
    if flat.Magnitude < 0.1 then return nil end
    return flat.Unit
end

-- Põe a câmera do hard lock no lugar NA HORA. Sem isso ela atravessa os dois
-- personagens depois do teleporte e a tela parece travar.
local function SnapLockCamera(lookDir)
    if not State.IsLocked or State.LockMode ~= "hard" or not State.Root then return end
    State.SmoothCamDist = nil
    State.OrbitalOffset = 0
    local pos = State.Root.Position
    local camPos = pos - lookDir * CONFIG.CameraDistance + Vector3.new(0, CONFIG.CameraHeight, 0)
    local focus = pos:Lerp(pos + lookDir * CONFIG.BFBehindDistance, CONFIG.LookAtBias)
    local right = CFrame.lookAt(camPos, focus).RightVector
    Camera.CFrame = CFrame.lookAt(camPos + right * CONFIG.CameraShoulderOffset.X, focus)
end

-- Cola o personagem nas costas do alvo (teleporte), já virado pra ele
local function TeleportBehind(targetRoot)
    local root = State.Root
    if not root or not targetRoot or not targetRoot.Parent then return false end

    -- Antecipa o alvo correndo (a posição que você vê chega atrasada pelo ping)
    local velocity = targetRoot.AssemblyLinearVelocity
    local lead = Vector3.new(velocity.X, 0, velocity.Z) * CONFIG.BFPredict
    if lead.Magnitude > CONFIG.BFPredictMax then lead = lead.Unit * CONFIG.BFPredictMax end
    local targetPos = targetRoot.Position + lead

    local forward = FlatUnit(targetRoot.CFrame.LookVector) or FlatUnit(targetPos - root.Position)
    if not forward then return false end

    -- Guarda pra onde a câmera olhava antes de grudar (ver UpdateCamera)
    if not State.GlueViewDir then State.GlueViewDir = FlatUnit(Camera.CFrame.LookVector) end

    -- Parede nas costas do alvo: encurta pra não entrar nela
    local offset = -forward * CONFIG.BFBehindDistance
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = GetAllCharactersCached()
    params.RespectCanCollide = true -- efeitos de golpe não contam como parede
    local hit = workspace:Raycast(targetPos, offset, params)
    if hit then
        offset = -forward * math.max((hit.Position - targetPos).Magnitude - 1.5, 1)
    end

    local goal = targetPos + offset
    root.CFrame = CFrame.lookAt(goal, goal + forward)
    root.AssemblyLinearVelocity = Vector3.zero
    State.SmoothedFaceDir = forward
    return true
end

-- Alvo do black flash: o lock atual, senão o inimigo mais próximo no range
local function GetBFTarget()
    if State.IsLocked and State.CachedTargetRoot then return State.CachedTargetRoot end
    if not State.Root then return nil end
    local best, bestDist = nil, CONFIG.BFRange
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and Alive(p) then
            local _, root = GetParts(p)
            if root then
                local d = (State.Root.Position - root.Position).Magnitude
                if d < bestDist then bestDist = d; best = root end
            end
        end
    end
    return best
end

-- Chain completa: gruda nas costas e aperta 3 no mesmo instante → BFGap → 3.
-- Guard State.BFActive + cooldown impedem reentrância.
local function AutoBlackFlash()
    if State.BFActive or State.SwapBusy or State.Recording or not CONFIG.SystemEnabled then return end
    if not State.Root or not State.Hum or State.Hum.Health <= 0 then return end
    if tick() - State.BFLastTime < CONFIG.BFCooldown then return end
    if not CanTap("skill") then
        WarnOnce("skill", '[Black Flash] modo celular: toque em "Gravar golpe 3" na aba Combos')
        return
    end

    local targetRoot = GetBFTarget()
    if not targetRoot or not TeleportBehind(targetRoot) then return end

    State.BFActive = true
    State.BFLastTime = tick()
    State.GlueTarget = targetRoot
    State.GlueUntil = tick() + CONFIG.BFGap + CONFIG.BFStickAfter

    local function Press()
        if State.Macros.skill then PlayCalls(State.Macros.skill) else HoldKey(CONFIG.BFKey, 0.03) end
    end
    Press()
    task.delay(CONFIG.BFGap, function()
        if CONFIG.SystemEnabled and State.Hum and State.Hum.Health > 0 then
            Press()
        end
        State.BFActive = false
    end)
end

-- Todo Heartbeat: mantém você nas costas do alvo e, no Auto, repete a chain
local function BlackFlashStep()
    local root, hum = State.Root, State.Hum
    local target, auto = nil, false

    if CONFIG.SystemEnabled and not State.SwapBusy and root and hum and hum.Health > 0 then
        local locked = State.IsLocked and State.CachedTargetRoot
        if State.AutoBF and CanTap("skill") and locked and State.CachedTargetHum and State.CachedTargetHum.Health > 0
            and (root.Position - locked.Position).Magnitude <= CONFIG.BFRange then
            target, auto = locked, true
        elseif tick() < State.GlueUntil then
            target = State.GlueTarget
        end
    end

    if not target or not TeleportBehind(target) then
        State.GlueViewDir = nil -- solto: câmera volta ao normal
        return
    end

    if auto and tick() - State.BFLastTime >= CONFIG.BFAutoInterval then
        AutoBlackFlash()
    end
end

-- ══════════════════════════════════════════════════════
-- AUTO DODGE (reage ao ataque: F, M1 ou especial)
-- ══════════════════════════════════════════════════════
-- "haruta" | "charles" | nil (desconhecido: usa bloqueio, que serve pra qualquer um)
local function GetDodgeChar()
    if State.DodgeChar ~= "auto" then return State.DodgeChar end
    return State.DetectedChar
end

local function DodgeAction()
    return State.DodgeActions[GetDodgeChar() or "charles"]
end

-- Resolve um RemoteEvent/Function por uma lista de caminhos sob ReplicatedStorage
local function ResolveRemote(paths)
    if not paths then return nil end
    for _, path in ipairs(paths) do
        local node = ReplicatedStorage
        for _, name in ipairs(path) do
            node = node and node:FindFirstChild(name)
        end
        if node and (node:IsA("RemoteEvent") or node:IsA("RemoteFunction")) then
            return node
        end
    end
    return nil
end

-- Vira o personagem pro atacante (o block/perfect block é frontal)
local function AutoFaceAttacker(enemyRoot)
    local r = State.Root
    if not r or not enemyRoot or not enemyRoot.Parent then return end
    local look = enemyRoot.Position - r.Position
    look = Vector3.new(look.X, 0, look.Z)
    if look.Magnitude > 0.1 then
        pcall(function()
            r.CFrame = CFrame.lookAt(r.Position, r.Position + look.Unit)
            State.SmoothedFaceDir = look.Unit
        end)
    end
end

-- ══════════════════════════════════════════════════════
-- PERFECT SWAP (Todo): especial → SwapDelay → M1
-- ══════════════════════════════════════════════════════
local function SwapPunch()
    if CONFIG.SystemEnabled and State.Hum and State.Hum.Health > 0 then
        if State.IsLocked and State.CachedTargetRoot then
            -- A troca teleporta o alvo: zera a predição (senão a câmera chicoteia)
            State.TargetVelocity = Vector3.zero
            State.SmoothedPrediction = Vector3.zero
            State.LastTargetPos = nil
            AutoFaceAttacker(State.CachedTargetRoot)
            local look = State.SmoothedFaceDir
            if look then SnapLockCamera(look) end
        end
        -- Soco direto no remote; sem ele (ou se der erro), cai no clique simulado
        local remote = ResolveRemote({ CONFIG.PunchRemotePath })
        local sent = remote ~= nil and pcall(function()
            remote:FireServer(table.unpack(CONFIG.PunchArgs, 1, CONFIG.PunchArgs.n))
        end)
        if not sent then SimulateClick() end
        if CONFIG.DodgeDebug then print("[Swap] M1 via " .. (sent and "remote" or "clique")) end
    end
    task.delay(CONFIG.SwapCooldown, function() State.SwapBusy = false end)
end

local function SwapZone(dist)
    for _, zone in ipairs(CONFIG.SwapZones) do
        if dist <= zone.maxDist then return zone end
    end
    return CONFIG.SwapZones[#CONFIG.SwapZones]
end

-- Usa namecalls: do hook, só chamar adiado (task.defer)
local function ScheduleSwapPunch()
    if State.SwapBusy or not State.Root then return end
    State.SwapBusy = true

    local root = State.Root
    local target = GetBFTarget()
    local dist = target and (root.Position - target.Position).Magnitude or 15
    local zone = SwapZone(dist)
    local onArrival = CONFIG.SwapOnArrival
    local threshold = math.clamp(dist * 0.5, 2.5, 5)
    local start, last = tick(), root.Position
    local punched, conn = false, nil

    local function Punch()
        if punched then return end
        punched = true
        SwapPunch()
    end

    -- Vigia o seu teleporte: é o instante da troca
    conn = RunService.Heartbeat:Connect(function()
        local pos = root.Position
        local jumped = (pos - last).Magnitude >= threshold
        last = pos
        if not jumped and tick() - start < CONFIG.SwapDetectTimeout then return end
        conn:Disconnect()
        if jumped then
            local clap = State.LastClap
            local palm = (clap and clap.time >= start - 0.1)
                and string.format(", Clap%d x%.2f", clap.n, clap.speed) or ""
            print(string.format("[Swap] troca em %.2fs (%.0f studs, %s%s)", tick() - start, dist, zone.name, palm))
        else
            print("[Swap] não vi a troca (cancelada, ou o alvo estava colado em você)")
        end
        if onArrival then Punch() end
    end)

    if not onArrival then task.delay(zone.ms / 1000, Punch) end
end

-- Botão/tecla: usa o especial E soca
local function PerfectSwap()
    if State.SwapBusy or State.BFActive or not CONFIG.SystemEnabled then return end
    if not State.Hum or State.Hum.Health <= 0 then return end
    local remote = ResolveRemote({ CONFIG.SwapRemotePath })
    if not remote then
        warn("[Swap] RightActivated não encontrado (está jogando de Todo?)")
        return
    end

    -- Marca SwapBusy ANTES do FireServer pro hook não agendar um 2º soco
    ScheduleSwapPunch()
    local ok, err = pcall(function()
        local a = State.SwapArgs
        if a then
            remote:FireServer(table.unpack(a, 1, a.n))
        else
            remote:FireServer()
        end
    end)
    if not ok then warn("[Swap] falha no especial: " .. tostring(err)) end
end

-- ── Hook dos remotes: especial do swap e gravação de ações ──
local captureInstalled = false

local function InstallRemoteCapture()
    if captureInstalled then return end
    captureInstalled = true
    pcall(function()
        if not (hookmetamethod and getnamecallmethod) then
            warn("[Lock-On] executor sem hookmetamethod: swap automático e captura de remotes desativados")
            return
        end
        local old
        old = hookmetamethod(game, "__namecall", function(self, ...)
            -- NENHUM namecall (obj:Metodo()) antes do old(): trocaria o método da chamada original
            local method = getnamecallmethod()
            if (method == "FireServer" or method == "InvokeServer") and not State.Replaying then
                local recording = State.Recording
                if recording then
                    recording[#recording+1] = { remote = self, method = method, args = table.pack(...), time = tick() }
                else
                    State.FiredOlder[self], State.FiredPrev[self], State.FiredLast[self] =
                        State.FiredPrev[self], State.FiredLast[self], tick()
                end
                if method == "FireServer" then
                    -- Perfect Swap: você usou o especial → guarda os args e agenda o M1
                    if self == State.SwapRemote and not State.SwapBusy then
                        State.SwapArgs = table.pack(...)
                        if State.PerfectSwap and CONFIG.SystemEnabled then task.defer(ScheduleSwapPunch) end
                    end
                    if self.Name == "RightActivated" then
                        State.SpecialRemote, State.SpecialArgs = self, table.pack(...)
                        if CONFIG.DodgeDebug then
                            local args = State.SpecialArgs
                            task.defer(function() print("[Spy] RightActivated" .. DescribeArgs(args)) end)
                        end
                    end
                end
            end
            return old(self, ...)
        end)
        State.HasHook = true
    end)
end

local function TriggerDodge(enemyRoot)
    -- ignora só animações duplicadas do mesmo golpe
    if State.Recording or tick() - State.DodgeLastTime < 0.08 then return end
    local action = DodgeAction()

    if action == "special" and State.SpecialRemote then
        State.DodgeLastTime = tick()
        AutoFaceAttacker(enemyRoot)
        Fire({ remote = State.SpecialRemote, method = "FireServer", args = State.SpecialArgs })
    elseif action == "m1" and CanTap("m1") then
        State.DodgeLastTime = tick()
        AutoFaceAttacker(enemyRoot)
        TapM1()
    elseif CanTap("block") then
        action = "block"
        State.DodgeLastTime = tick()
        AutoFaceAttacker(enemyRoot) -- block é frontal: encara o atacante primeiro
        State.DodgeFaceUntil = tick() + CONFIG.BlockHoldTime
        BlockFor(CONFIG.BlockHoldTime)
    else
        WarnOnce("block", '[Dodge] modo celular: toque em "Gravar bloqueio" na aba Dodge')
        return
    end
    if CONFIG.DodgeDebug then print("[Dodge] reagi com " .. action) end
end

-- true se `name` tem uma palavra começando com um dos padrões ("Anim1" não conta como "M1")
local function NameHasAny(name, patterns)
    local low = string.lower(name)
    for _, p in ipairs(patterns) do
        if string.find(low, "%f[%a]" .. string.lower(p)) then return true end
    end
    return false
end

-- Chamado quando um inimigo perto inicia um ataque: reage já (finalizador bate mais tarde)
local function OnEnemyAttack(enemyRoot, windup)
    if not CONFIG.AutoDodge or not State.Root then return end

    local toMe = State.Root.Position - enemyRoot.Position
    local dist = toMe.Magnitude
    -- inimigo tem que estar virado pra mim (senão o golpe não é em mim)
    if dist > 0.1 and enemyRoot.CFrame.LookVector:Dot(toMe.Unit) < 0.2 then return end

    local delay = CONFIG.ReactionDelay + math.max(windup - CONFIG.M1Windup, 0)
    if delay <= 0 then
        TriggerDodge(enemyRoot)
    else
        task.delay(delay, function() TriggerDodge(enemyRoot) end)
    end
end

local function AnimId(animation)
    local raw = animation and animation.AnimationId
    return raw and tonumber(string.match(raw, "%d+"))
end

-- Animações de outros jogadores chegam sem nome; o nome real vem dos objetos do jogo
local function IndexAnimation(obj)
    if not obj:IsA("Animation") then return end
    local id = AnimId(obj)
    if id and obj.Name ~= "Animation" then State.AnimNames[id] = obj.Name end
end

local function BuildAnimIndex()
    for _, d in ipairs(ReplicatedStorage:GetDescendants()) do IndexAnimation(d) end
    ReplicatedStorage.DescendantAdded:Connect(IndexAnimation)

    local total, m1 = 0, 0
    for _, name in pairs(State.AnimNames) do
        total = total + 1
        if NameHasAny(name, CONFIG.AttackAnimNames) then m1 = m1 + 1 end
    end
    print(string.format("[Dodge] %d animações com nome encontradas, %d de M1", total, m1))
end

local function LoadMeleeIds()
    local owners = {}
    for who, groups in pairs(CONFIG.MeleeAnimIds) do
        for group, ids in ipairs(groups) do
            local windup = group == 1 and CONFIG.M1Windup or CONFIG.M1FinisherWindup
            for _, id in ipairs(ids) do
                State.AttackIds[id] = math.min(State.AttackIds[id] or windup, windup)
                if owners[id] == nil then owners[id] = who elseif owners[id] ~= who then owners[id] = false end
                State.AnimNames[id] = State.AnimNames[id] or (who .. " M1")
            end
        end
    end
    for id, who in pairs(owners) do
        State.CharById[id] = who and string.lower(who) or false
    end
end

local function OnEnemyTrack(char, track)
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root or not State.Root then return end
    if (root.Position - State.Root.Position).Magnitude > CONFIG.DodgeRange then return end

    local anim = track.Animation
    local id = AnimId(anim)
    local name = State.AnimNames[id] or (anim and anim.Name) or track.Name

    local windup = CONFIG.AttackAnimIds[id] or State.LearnedAttacks[id] or State.AttackIds[id]
    if not windup and NameHasAny(name, CONFIG.AttackAnimNames) then
        windup = NameHasAny(name, CONFIG.FinisherNames) and CONFIG.M1FinisherWindup or CONFIG.M1Windup
    end

    if CONFIG.DodgeDebug then
        print(string.format("[Dodge][anim] %s id=%s nome=%s ataque=%s",
            char.Name, tostring(id), name, windup and "sim" or "não"))
    end

    -- Guarda pra correlacionar com o dano (andar/correr são em loop: ignora)
    if id and not track.Looped then
        local list = State.RecentAnims
        list[#list + 1] = { id = id, time = tick(), root = root, known = windup ~= nil, name = name }
        if #list > 20 then table.remove(list, 1) end
    end

    if windup then OnEnemyAttack(root, windup) end
end

-- Levou dano: qual animação inimiga começou logo antes? Repetiu LearnHits vezes = ataque
local function OnDamageTaken()
    if not State.Root then return end
    local now = tick()
    for i = #State.RecentAnims, 1, -1 do
        local r = State.RecentAnims[i]
        local age = now - r.time
        if age > 0.7 then break end
        if age >= 0.08 and r.root.Parent
            and (r.root.Position - State.Root.Position).Magnitude <= CONFIG.DodgeRange then
            if CONFIG.DodgeDebug then
                print(string.format("[Dodge][dano] %.2fs depois da anim id=%d nome=%s", age, r.id, r.name))
            end
            if CONFIG.LearnAttacks and not r.known then
                local sample = State.AttackSamples[r.id]
                if sample and math.abs(sample.windup - age) <= 0.15 then
                    sample.hits = sample.hits + 1
                    sample.windup = (sample.windup + age) / 2
                else
                    sample = { hits = 1, windup = age }
                    State.AttackSamples[r.id] = sample
                end
                if sample.hits >= CONFIG.LearnHits then
                    State.LearnedAttacks[r.id] = sample.windup
                    print(string.format("[Dodge] aprendi um ataque: id=%d (%.2fs até o hit)", r.id, sample.windup))
                end
            end
            return
        end
    end
end

-- O Animator pode demorar a existir depois do respawn
local function WithAnimator(char, callback)
    task.spawn(function()
        local hum = char:WaitForChild("Humanoid", 10)
        local animator = hum and hum:WaitForChild("Animator", 10)
        if animator then callback(animator) end
    end)
end

local dodgeAnimConns = {}
local function BindEnemyAnimator(player, char)
    if dodgeAnimConns[player] then
        pcall(function() dodgeAnimConns[player]:Disconnect() end)
        dodgeAnimConns[player] = nil
    end
    WithAnimator(char, function(animator)
        if player.Character ~= char then return end
        dodgeAnimConns[player] = animator.AnimationPlayed:Connect(function(track)
            if CONFIG.AutoDodge or CONFIG.DodgeDebug then OnEnemyTrack(char, track) end
        end)
    end)
end

local function WatchPlayer(player)
    if player == LocalPlayer then return end
    player.CharacterAdded:Connect(function(char) BindEnemyAnimator(player, char) end)
    if player.Character then BindEnemyAnimator(player, player.Character) end
end

-- Suas animações dizem com qual personagem você está
local function BindOwnCharacter(char)
    State.SpecialRemote = nil -- pode ser de outro personagem
    WithAnimator(char, function(animator)
        animator.AnimationPlayed:Connect(function(track)
            local anim = track.Animation
            local id = AnimId(anim)
            if not id then return end
            local clap = table.find(CONFIG.ClapAnimIds, id)
            if clap then State.LastClap = { n = clap, speed = track.Speed, time = tick() } end
            if anim.Name ~= "Animation" then State.AnimNames[id] = anim.Name end

            local who = State.CharById[id]
            if who == false then return end -- animação usada por vários personagens
            if not who then
                who = string.lower(State.AnimNames[id] or track.Name)
                if not NameHasAny(who, { "M1" }) then return end
            end
            if string.find(who, "haruta") or string.find(who, "coward") then
                State.DetectedChar = "haruta"
            elseif string.find(who, "charles") or string.find(who, "mangaka") then
                State.DetectedChar = "charles"
            else
                State.DetectedChar = nil
            end
        end)
    end)
end

local function SetupAutoDodge()
    InstallRemoteCapture()
    task.spawn(BuildAnimIndex)
    LoadMeleeIds() -- depois do índice: o nome do jogo tem prioridade

    LocalPlayer.CharacterAdded:Connect(BindOwnCharacter)
    if LocalPlayer.Character then BindOwnCharacter(LocalPlayer.Character) end

    for _, p in ipairs(Players:GetPlayers()) do WatchPlayer(p) end
    Players.PlayerAdded:Connect(WatchPlayer)
end

-- ══════════════════════════════════════════════════════
-- AUTO-LOCK ON HIT (detecta dano recebido)
-- ══════════════════════════════════════════════════════
local function SetupAutoLockOnHit()
    -- Sempre conecta: precisamos do evento de dano pro shake e pra detecção 2v1.
    -- O comportamento de auto-lock é decidido em runtime por CONFIG.AutoLockOnHit.
    if not State.Hum then return end

    local lastHP = State.Hum.Health

    Conn("AutoLockHP", State.Hum.HealthChanged:Connect(function(newHP)
        if newHP >= lastHP then
            lastHP = newHP
            return
        end
        lastHP = newHP

        if not CONFIG.SystemEnabled then return end

        -- Feedback de dano sempre
        TriggerDamageShake()
        OnDamageTaken() -- o Dodge aprende/mede os ataques que te acertam

        -- Já lockado: mantém o alvo, mas sinaliza o segundo atacante (seta 2v1)
        if State.IsLocked then
            FlagSecondThreat()
            return
        end

        -- Sem lock: auto-lock só se o toggle estiver ligado
        if not CONFIG.AutoLockOnHit then return end

        -- Foca em quem te atacou (heurística), não em quem está na frente da câmera
        local best = FindLikelyAttacker(nil, CONFIG.MaxLockDistance) or FindBestTarget()
        if best then
            State.RecentAttackers[best.Name] = tick()
            LockOn(best)
        end
    end))
end

-- ══════════════════════════════════════════════════════
-- ORBITAL CAMERA (mouse horizontal move com lock)
-- ══════════════════════════════════════════════════════
local function UpdateOrbitalOffset(dt)
    if not CONFIG.OrbitalEnabled or not State.IsLocked or State.LockMode ~= "hard" then
        State.OrbitalOffset = 0
        return
    end

    local mouseDelta = UserInputService:GetMouseDelta()
    State.OrbitalOffset = State.OrbitalOffset + mouseDelta.X * CONFIG.OrbitalSpeed

    -- Clamp ao ângulo máximo
    State.OrbitalOffset = math.clamp(
        State.OrbitalOffset,
        -CONFIG.OrbitalMaxAngle,
        CONFIG.OrbitalMaxAngle
    )

    -- Decay natural de volta ao centro
    State.OrbitalOffset = State.OrbitalOffset * (1 - ExpDecay(CONFIG.OrbitalDecayRate, dt))
end

-- ══════════════════════════════════════════════════════
-- MAIN CAMERA LOOP
-- ══════════════════════════════════════════════════════
local UI = {}

local function UpdateCamera(dt)
    _frameCounter = _frameCounter + 1

    -- Sistema desativado
    if not CONFIG.SystemEnabled then
        if State.IsLocked then Unlock() end
        return
    end

    -- Atualiza FOV sempre (transição suave ao unlock também)
    UpdateDynamicFOV(dt)

    -- Atualiza shake
    UpdateCameraShake(dt)

    -- Se não está locked
    if not State.IsLocked or not State.Target or not State.Root then
        -- Não mexe na câmera se o personagem estiver morto (evita travar no chão)
        if State.Hum and State.Hum.Health > 0 then
            ApplyAimFriction(dt)
        end
        return
    end

    -- Refresh cache
    if not RefreshTargetCache() then
        Unlock()
        return
    end

    -- Distância com fade
    local dist = (State.Root.Position - State.CachedTargetRoot.Position).Magnitude
    local maxDist = CONFIG.MaxLockDistance * CONFIG.UnlockFadeFull
    if dist > maxDist then
        Unlock()
        return
    end

    -- Wall check
    UpdateWallCheck(dt)

    -- Prediction
    UpdatePrediction(dt)

    -- Character facing
    UpdateCharacterFacing(dt)

    -- Indicator
    UpdateIndicator(dt)

    -- Seta do segundo atacante (2v1)
    UpdateSecondThreat(dt)

    -- Orbital
    UpdateOrbitalOffset(dt)

    -- Buffered cycle
    if State.BufferedCycleDir and tick() - State.LastCycleTime >= CONFIG.CycleCooldown then
        CycleTarget(State.BufferedCycleDir)
    end

    -- Soft lock: não controla câmera
    if State.LockMode == "soft" then return end

    -- ═══ HARD LOCK CAMERA ═══
    local playerPos = State.Root.Position
    local aimPos = State.CachedAimPart and State.CachedAimPart.Position
        or (State.CachedTargetRoot.Position + Vector3.new(0, 2, 0))
    local predictedTarget = GetPredictedTargetPos()

    local toTarget = aimPos - playerPos
    local flatDir = Vector3.new(toTarget.X, 0, toTarget.Z)
    if flatDir.Magnitude < 0.5 then return end
    flatDir = flatDir.Unit

    -- Grudado nas costas: ancora no ALVO e vira devagar, senão a tela gira com ele
    if State.GlueViewDir then
        local look = State.CachedTargetRoot.CFrame.LookVector
        local forward = Vector3.new(look.X, 0, look.Z)
        if forward.Magnitude > 0.1 then
            local turned = State.GlueViewDir:Lerp(forward.Unit, ExpDecay(CONFIG.BFCamTurnRate, dt))
            if turned.Magnitude > 0.1 then State.GlueViewDir = turned.Unit end
        end
        playerPos = State.CachedTargetRoot.Position
        flatDir = State.GlueViewDir
    end

    -- Aplica offset orbital
    if math.abs(State.OrbitalOffset) > 0.001 then
        local orbitalCF = CFrame.Angles(0, State.OrbitalOffset, 0)
        flatDir = (orbitalCF * CFrame.new(flatDir)).Position
        if flatDir.Magnitude > 0.1 then flatDir = flatDir.Unit end
    end

    -- Posição ideal da câmera
    local camGoal = playerPos - flatDir * CONFIG.CameraDistance + Vector3.new(0, CONFIG.CameraHeight, 0)
    local focusPoint = playerPos:Lerp(predictedTarget, CONFIG.LookAtBias)

    -- Shoulder offset
    local tempCF = CFrame.lookAt(camGoal, focusPoint)
    camGoal = camGoal + tempCF.RightVector * CONFIG.CameraShoulderOffset.X

    -- Unlock fade: suaviza ao se afastar
    local fadeStart = CONFIG.MaxLockDistance * CONFIG.UnlockFadeStart
    local fadeFull = CONFIG.MaxLockDistance * CONFIG.UnlockFadeFull
    local fadeAlpha = 1
    if dist > fadeStart then
        fadeAlpha = 1 - InverseLerp(fadeStart, fadeFull, dist)
    end

    -- Wall avoidance SUAVIZADO: em vez de saltar entre "atrás da parede" e
    -- "distância cheia" (o que fazia a câmera tremer), suavizamos a DISTÂNCIA:
    -- encurta na hora (não atravessa parede), alonga de volta devagar.
    local camOrigin = playerPos + Vector3.new(0, 2, 0)
    local toGoal = camGoal - camOrigin
    local fullDist = toGoal.Magnitude
    if fullDist > 0.1 then
        local goalDir = toGoal.Unit
        local desiredDist = fullDist

        local wallResult = SphereCast(camOrigin, camGoal, 0.5, GetAllCharactersCached())
        if wallResult then
            desiredDist = math.max((wallResult.Position - camOrigin).Magnitude - 0.9, 1.5)
        end

        if not State.SmoothCamDist then
            State.SmoothCamDist = desiredDist
        elseif desiredDist < State.SmoothCamDist then
            State.SmoothCamDist = desiredDist -- encurtar: instantâneo (evita clipar)
        else
            State.SmoothCamDist = SafeLerp(
                State.SmoothCamDist, desiredDist,
                ExpDecay(CONFIG.CamWallRecoverRate, dt)
            )
        end

        camGoal = camOrigin + goalDir * State.SmoothCamDist
    end

    -- Altura mínima sempre (nunca enterra a câmera no chão)
    if camGoal.Y < playerPos.Y + 1.5 then
        camGoal = Vector3.new(camGoal.X, playerPos.Y + 1.5, camGoal.Z)
    end

    -- Aplica shake
    camGoal = camGoal + State.CameraShakeOffset

    -- Guarda de sanidade: vetores inválidos travariam a câmera
    if not IsFiniteVec(camGoal) or not IsFiniteVec(focusPoint) then
        Unlock()
        return
    end

    -- Limita a velocidade da câmera (studs/s) pra bloquear teleporte sem afetar o follow normal
    local camPos = Camera.CFrame.Position
    local step = camGoal - camPos
    local maxStep = math.max(CONFIG.CameraMaxSpeed * dt, 1)
    if step.Magnitude > maxStep then
        camGoal = camPos + step.Unit * maxStep
    end

    local goalCF = CFrame.lookAt(camGoal, focusPoint)
    local smoothAlpha = ExpDecay(CONFIG.CamSmoothRate, dt) * fadeAlpha
    Camera.CFrame = SafeLerp(Camera.CFrame, goalCF, smoothAlpha)
end

-- ══════════════════════════════════════════════════════
-- BUILD UI
-- ══════════════════════════════════════════════════════
local MiniBlackFlashBtn = nil

local function AutoBFLabel()
    return State.AutoBF and "Auto BF (com lock): ON" or "Auto BF (com lock): OFF"
end

local function SwapModeLabel()
    return CONFIG.SwapOnArrival and "Soco: na troca" or "Soco: por tempo"
end

local function ZoneLabel(zone)
    return string.format("%s: %.2fs", zone.name, zone.ms / 1000)
end

local function DodgeActionLabel()
    local who = GetDodgeChar()
    local names = { block = "F (bloqueio)", m1 = "M1", special = "Especial" }
    if not who then return "Ação: F (bloqueio)" end
    local label = who == "haruta" and "Haruta: " or "Charles: "
    return label .. names[State.DodgeActions[who]]
end

local function DelayLabel()
    return string.format("Atraso da reação: %.2fs", CONFIG.ReactionDelay)
end

local function RenewLabel()
    return CONFIG.BlockRenew and "Combo: renovar bloqueio" or "Combo: segurar bloqueio"
end

local function MobileLabel()
    return State.MobileMode and "Modo celular: ON" or "Modo celular: OFF"
end

local function BuildUI()
    if not PlayerGui then return end

    -- Limpa UI antiga
    local old = PlayerGui:FindFirstChild("LockOnUI_v6")
    if old then old:Destroy() end

    local screen = Instance.new("ScreenGui")
    screen.Name = "LockOnUI_v6"
    screen.ResetOnSpawn = false
    screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screen.Parent = PlayerGui

    -- ═══════════ MENU HUB (janela em abas, tema preto/cinza) ═══════════
    local screenH = screen.AbsoluteSize.Y
    if screenH <= 0 then screenH = Camera.ViewportSize.Y - 60 end
    local hubHeight = math.min(430, math.max(240, screenH - 20))
    local HUB_W, SIDE_W = 322, 96

    local hubFrame = Instance.new("Frame")
    hubFrame.Name = "HubFrame"
    hubFrame.Size = UDim2.new(0, HUB_W, 0, hubHeight)
    hubFrame.Position = State.SavedHubPos or CONFIG.DefaultHubPos
    State.MenuOpen = CONFIG.MenuOpenDefault
    hubFrame.Visible = State.MenuOpen
    hubFrame.BackgroundColor3 = CONFIG.ThemeBg
    hubFrame.BackgroundTransparency = 0.02
    hubFrame.BorderSizePixel = 0
    hubFrame.Active = true
    hubFrame.Parent = screen
    Instance.new("UICorner", hubFrame).CornerRadius = UDim.new(0, 12)

    local hubScale = Instance.new("UIScale")
    hubScale.Parent = hubFrame

    local hubStroke = Instance.new("UIStroke")
    hubStroke.Color = CONFIG.ThemeStroke
    hubStroke.Thickness = 1
    hubStroke.Transparency = 0.15
    hubStroke.Parent = hubFrame

    -- Barra de título (também é o handle de drag)
    local topBar = Instance.new("Frame")
    topBar.Name = "TopBar"
    topBar.Size = UDim2.new(1, 0, 0, 34)
    topBar.BackgroundColor3 = CONFIG.ThemePanel
    topBar.BorderSizePixel = 0
    topBar.Parent = hubFrame
    Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 12)

    local hubTitle = Instance.new("TextLabel")
    hubTitle.Size = UDim2.new(1, -16, 1, 0)
    hubTitle.Position = UDim2.new(0, 12, 0, 0)
    hubTitle.BackgroundTransparency = 1
    hubTitle.Text = "LOCK-ON  •  HUB"
    hubTitle.TextXAlignment = Enum.TextXAlignment.Left
    hubTitle.TextColor3 = CONFIG.ThemeText
    hubTitle.Font = Enum.Font.GothamBold
    hubTitle.TextSize = 13
    hubTitle.Parent = topBar
    MakeDraggable(hubFrame)

    -- Sidebar de abas
    local sidebar = Instance.new("Frame")
    sidebar.Name = "Sidebar"
    sidebar.Size = UDim2.new(0, SIDE_W, 1, -44)
    sidebar.Position = UDim2.new(0, 6, 0, 40)
    sidebar.BackgroundColor3 = CONFIG.ThemePanel
    sidebar.BorderSizePixel = 0
    sidebar.Parent = hubFrame
    Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 8)
    local sideList = Instance.new("UIListLayout")
    sideList.Padding = UDim.new(0, 4)
    sideList.SortOrder = Enum.SortOrder.LayoutOrder
    sideList.HorizontalAlignment = Enum.HorizontalAlignment.Center
    sideList.Parent = sidebar
    local sidePad = Instance.new("UIPadding")
    sidePad.PaddingTop = UDim.new(0, 6)
    sidePad.Parent = sidebar

    -- Área de conteúdo
    local content = Instance.new("Frame")
    content.Name = "Content"
    content.Size = UDim2.new(1, -(SIDE_W + 18), 1, -44)
    content.Position = UDim2.new(0, SIDE_W + 12, 0, 40)
    content.BackgroundTransparency = 1
    content.Parent = hubFrame

    -- Sistema de abas
    local tabs = {}
    local tabOrder = 0
    local function SelectTab(name)
        for n, t in pairs(tabs) do
            local on = (n == name)
            t.page.Visible = on
            t.btn.BackgroundColor3 = on and CONFIG.ThemePanelLight or CONFIG.ThemePanel
            t.btn.TextColor3 = on and CONFIG.ThemeText or CONFIG.ThemeSubText
        end
    end
    local function MakeTab(name)
        tabOrder = tabOrder + 1
        local tbtn = Instance.new("TextButton")
        tbtn.Size = UDim2.new(1, -8, 0, 30)
        tbtn.BackgroundColor3 = CONFIG.ThemePanel
        tbtn.Text = name
        tbtn.TextColor3 = CONFIG.ThemeSubText
        tbtn.Font = Enum.Font.GothamBold
        tbtn.TextSize = 11
        tbtn.AutoButtonColor = false
        tbtn.LayoutOrder = tabOrder
        tbtn.Parent = sidebar
        Instance.new("UICorner", tbtn).CornerRadius = UDim.new(0, 6)

        local page = Instance.new("ScrollingFrame")
        page.Name = name .. "Page"
        page.Size = UDim2.new(1, 0, 1, 0)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.ScrollBarThickness = 3
        page.ScrollBarImageColor3 = CONFIG.ThemeStroke
        page.ScrollingDirection = Enum.ScrollingDirection.Y
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.Visible = false
        page.Parent = content
        pcall(function() page.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
        local ll = Instance.new("UIListLayout")
        ll.Padding = UDim.new(0, 7)
        ll.HorizontalAlignment = Enum.HorizontalAlignment.Center
        ll.SortOrder = Enum.SortOrder.LayoutOrder
        ll.Parent = page

        tabs[name] = { btn = tbtn, page = page }
        tbtn.MouseButton1Click:Connect(function() SelectTab(name) end)
        return page
    end

    -- Cria botão dentro de uma página
    local function MakeHubButton(page, text, color, textColor)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -6, 0, 34)
        btn.BackgroundColor3 = color or CONFIG.ThemePanel
        btn.Text = text
        btn.TextColor3 = textColor or CONFIG.ThemeText
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 12
        btn.AutoButtonColor = true
        btn.Parent = page
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
        return btn
    end

    local pageCombat = MakeTab("Combate")
    local pageCam    = MakeTab("Câmera")
    local pageDashT  = MakeTab("Dash")
    local pageBF     = MakeTab("Combos")
    local pageDodge  = MakeTab("Dodge")
    local pageExtra  = MakeTab("Extra")

    local ON, OFF = CONFIG.ThemeOn, CONFIG.ThemeOff

    -- ── Aba Combate ──
    local btnToggle = MakeHubButton(pageCombat,
        CONFIG.SystemEnabled and "Sistema: ON" or "Sistema: OFF",
        CONFIG.SystemEnabled and ON or OFF)
    local btnMode = MakeHubButton(pageCombat, "Modo: " .. string.upper(State.LockMode), CONFIG.ThemePanelLight)
    local btnAutoLock = MakeHubButton(pageCombat,
        CONFIG.AutoLockOnHit and "Auto-Lock ao Apanhar: ON" or "Auto-Lock ao Apanhar: OFF",
        CONFIG.AutoLockOnHit and ON or OFF)

    -- ── Aba Câmera ──
    local btnFPS = MakeHubButton(pageCam, "Otimizar FPS", CONFIG.ThemePanelLight)

    -- ── Aba Dash ──
    local btnDash = MakeHubButton(pageDashT,
        CONFIG.ShowDashButtonsDefault and "Side Dash: ON" or "Side Dash: OFF",
        CONFIG.ShowDashButtonsDefault and ON or OFF)

    -- ── Aba Combos (Black Flash + Perfect Swap) ──
    local btnAutoBF = MakeHubButton(pageBF, AutoBFLabel(), State.AutoBF and ON or OFF)
    local btnBF = MakeHubButton(pageBF, "Mostrar botão B.Flash", CONFIG.ThemePanelLight)
    local btnSwap = MakeHubButton(pageBF,
        State.PerfectSwap and "Perfect Swap: ON" or "Perfect Swap: OFF",
        State.PerfectSwap and ON or OFF)
    local btnRecSkill = MakeHubButton(pageBF, "Gravar golpe 3", CONFIG.ThemePanelLight)
    local btnSwapMode = MakeHubButton(pageBF, SwapModeLabel(), CONFIG.ThemePanelLight)

    -- Linha [-] valor [+]
    local function MakeStepper(page, getText, onStep)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -6, 0, 30)
        row.BackgroundTransparency = 1
        row.Parent = page
        local function Part(text, position, size)
            local b = MakeHubButton(row, text, CONFIG.ThemePanelLight)
            b.Position, b.Size = position, size
            return b
        end
        local minus = Part("-", UDim2.new(0, 0, 0, 0), UDim2.new(0, 34, 1, 0))
        local middle = Part(getText(), UDim2.new(0, 38, 0, 0), UDim2.new(1, -76, 1, 0))
        local plus = Part("+", UDim2.new(1, -34, 0, 0), UDim2.new(0, 34, 1, 0))
        minus.MouseButton1Click:Connect(function() onStep(-1); middle.Text = getText() end)
        plus.MouseButton1Click:Connect(function() onStep(1); middle.Text = getText() end)
    end

    for _, zone in ipairs(CONFIG.SwapZones) do
        MakeStepper(pageBF, function() return ZoneLabel(zone) end, function(direction)
            zone.ms = math.clamp(zone.ms + direction * CONFIG.SwapDelayStep, 150, 700)
        end)
    end
    local btnSwapShow = MakeHubButton(pageBF, "Mostrar botão Swap", CONFIG.ThemePanelLight)

    -- ── Aba Dodge ──
    local dodgeLabels = { auto = "Auto", haruta = "Haruta", charles = "Charles" }
    local btnDodgeChar = MakeHubButton(pageDodge, "Char: " .. dodgeLabels[State.DodgeChar], CONFIG.ThemePanelLight)
    local btnDodgeAction = MakeHubButton(pageDodge, DodgeActionLabel(), CONFIG.ThemePanelLight)
    local btnDodgeDelay = MakeHubButton(pageDodge, DelayLabel(), CONFIG.ThemePanelLight)
    local btnRenew = MakeHubButton(pageDodge, RenewLabel(), CONFIG.ThemePanelLight)
    local btnRecBlock = MakeHubButton(pageDodge, "Gravar bloqueio", CONFIG.ThemePanelLight)
    local btnRecM1 = MakeHubButton(pageDodge, "Gravar M1", CONFIG.ThemePanelLight)
    local btnAutoDodge = MakeHubButton(pageDodge,
        CONFIG.AutoDodge and "Auto Dodge: ON" or "Auto Dodge: OFF",
        CONFIG.AutoDodge and ON or OFF)
    local btnDodgeDebug = MakeHubButton(pageDodge,
        CONFIG.DodgeDebug and "Debug: ON" or "Debug: OFF",
        CONFIG.DodgeDebug and ON or OFF)

    -- ── Aba Extra ──
    local btnMoveset = MakeHubButton(pageExtra, "Moveset Troll", CONFIG.ThemePanelLight)
    local btnReset = MakeHubButton(pageExtra, "Resetar Posições", CONFIG.ThemePanelLight)
    local btnMobile = MakeHubButton(pageExtra, MobileLabel(), CONFIG.ThemePanelLight)

    SelectTab("Combate")

    -- ═══════════ BLACK FLASH FLOATING BUTTON ═══════════
    MiniBlackFlashBtn = Instance.new("TextButton")
    MiniBlackFlashBtn.Name = "BF_Button"
    MiniBlackFlashBtn.Size = UDim2.new(0, 65, 0, 65)
    MiniBlackFlashBtn.Position = State.SavedBFPos or CONFIG.DefaultBFPos
    MiniBlackFlashBtn.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
    MiniBlackFlashBtn.Text = "B.FLASH\n0.28s"
    MiniBlackFlashBtn.TextColor3 = Color3.fromRGB(255, 0, 0)
    MiniBlackFlashBtn.TextScaled = true
    MiniBlackFlashBtn.Font = Enum.Font.GothamBlack
    MiniBlackFlashBtn.TextSize = 11
    MiniBlackFlashBtn.Visible = false
    MiniBlackFlashBtn.Active = true
    MiniBlackFlashBtn.Parent = screen
    Instance.new("UICorner", MiniBlackFlashBtn).CornerRadius = UDim.new(1, 0)

    local bfOuterStroke = Instance.new("UIStroke")
    bfOuterStroke.Color = Color3.fromRGB(255, 0, 0)
    bfOuterStroke.Thickness = 2
    bfOuterStroke.Parent = MiniBlackFlashBtn

    MakeDraggable(MiniBlackFlashBtn)

    -- ═══════════ MENU TOGGLE (abre/fecha o hub) ═══════════
    local menuToggle = Instance.new("TextButton")
    menuToggle.Name = "MenuToggle"
    menuToggle.Size = UDim2.new(0, CONFIG.MenuToggleSize, 0, CONFIG.MenuToggleSize)
    menuToggle.Position = State.SavedMenuTogglePos or CONFIG.DefaultMenuTogglePos
    menuToggle.BackgroundColor3 = CONFIG.ThemePanel
    menuToggle.Text = "☰"
    menuToggle.TextColor3 = CONFIG.ThemeText
    menuToggle.TextScaled = true
    menuToggle.Font = Enum.Font.GothamBold
    menuToggle.Active = true
    menuToggle.Parent = screen
    Instance.new("UICorner", menuToggle).CornerRadius = UDim.new(0, 10)
    local mtStroke = Instance.new("UIStroke")
    mtStroke.Color = CONFIG.ThemeStroke
    mtStroke.Thickness = 1
    mtStroke.Transparency = 0.15
    mtStroke.Parent = menuToggle

    -- Abre/fecha com animação sutil (scale + fade)
    local function OpenMenu()
        State.MenuOpen = true
        hubFrame.Visible = true
        ClampToViewport(hubFrame)
        hubScale.Scale = 0.92
        hubFrame.BackgroundTransparency = 0.5
        TweenService:Create(hubScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
        TweenService:Create(hubFrame, TweenInfo.new(0.18), { BackgroundTransparency = 0.02 }):Play()
        menuToggle.BackgroundColor3 = CONFIG.ThemePanelLight
    end
    local function CloseMenu()
        State.MenuOpen = false
        local tw = TweenService:Create(hubScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.92 })
        TweenService:Create(hubFrame, TweenInfo.new(0.14), { BackgroundTransparency = 1 }):Play()
        tw:Play()
        tw.Completed:Once(function()
            if not State.MenuOpen then hubFrame.Visible = false end
        end)
        menuToggle.BackgroundColor3 = CONFIG.ThemePanel
    end
    if State.MenuOpen then OpenMenu() end

    -- Helper: botão flutuante com tap (ação) vs arrasto (mover) + clamp
    local function WireTapDrag(btn, onTap, onMoved)
        local dragging, dragStart, startPos, moved = false, nil, nil, false
        btn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = true
                dragStart = input.Position
                startPos = btn.Position
                moved = false
            end
        end)
        local c1 = UserInputService.InputChanged:Connect(function(input)
            if not dragging then return end
            if input.UserInputType ~= Enum.UserInputType.Touch
                and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
            local delta = input.Position - dragStart
            if delta.Magnitude > CONFIG.DragThreshold then
                moved = true
                btn.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + delta.X,
                    startPos.Y.Scale, startPos.Y.Offset + delta.Y
                )
                ClampToViewport(btn)
            end
        end)
        local c2 = UserInputService.InputEnded:Connect(function(input)
            if (input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseButton1) and dragging then
                dragging = false
                if moved then
                    ClampToViewport(btn)
                    if onMoved then onMoved(btn) end
                elseif onTap then
                    onTap()
                end
            end
        end)
        btn.Destroying:Connect(function()
            c1:Disconnect()
            c2:Disconnect()
        end)
    end

    WireTapDrag(menuToggle, function()
        if State.MenuOpen then CloseMenu() else OpenMenu() end
    end, function(b)
        State.SavedMenuTogglePos = b.Position
    end)

    -- ═══════════ SIDE DASH BUTTONS (flutuantes) ═══════════
    local function MakeDashButton(text, pos)
        local b = Instance.new("TextButton")
        b.Name = "DashButton"
        b.Size = UDim2.new(0, CONFIG.DashButtonSize, 0, CONFIG.DashButtonSize)
        b.Position = pos
        b.BackgroundColor3 = Color3.fromRGB(25, 35, 55)
        b.Text = text
        b.TextColor3 = Color3.fromRGB(140, 200, 255)
        b.TextScaled = true
        b.Font = Enum.Font.GothamBlack
        b.Visible = CONFIG.ShowDashButtonsDefault
        b.Active = true
        b.Parent = screen
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
        local s = Instance.new("UIStroke")
        s.Color = Color3.fromRGB(80, 160, 255)
        s.Thickness = 1.5
        s.Transparency = 0.2
        s.Parent = b
        return b
    end

    local dashLeftBtn = MakeDashButton("⟵", State.SavedDashLeftPos or CONFIG.DefaultDashLeftPos)
    local dashRightBtn = MakeDashButton("⟶", State.SavedDashRightPos or CONFIG.DefaultDashRightPos)

    WireTapDrag(dashLeftBtn, function() SideDash(-1) end, function(b)
        State.SavedDashLeftPos = b.Position
    end)
    WireTapDrag(dashRightBtn, function() SideDash(1) end, function(b)
        State.SavedDashRightPos = b.Position
    end)

    -- ═══════════ PERFECT SWAP BUTTON (flutuante) ═══════════
    local swapBtn = MakeDashButton("SWAP", State.SavedSwapPos or CONFIG.DefaultSwapPos)
    swapBtn.Name = "SwapButton"
    swapBtn.Visible = false
    WireTapDrag(swapBtn, PerfectSwap, function(b)
        State.SavedSwapPos = b.Position
    end)

    -- ═══════════ LOCK-ON BUTTON (original) ═══════════
    local btnFrame = Instance.new("Frame")
    btnFrame.Name = "DragContainer"
    btnFrame.Size = UDim2.new(0, CONFIG.ButtonSize + 10, 0, CONFIG.ButtonSize + 10)
    btnFrame.Position = State.SavedButtonPos or CONFIG.DefaultButtonPos
    btnFrame.BackgroundTransparency = 1
    btnFrame.Active = true
    btnFrame.Parent = screen

    local lockBtn = Instance.new("TextButton")
    lockBtn.Size = UDim2.new(0, CONFIG.ButtonSize, 0, CONFIG.ButtonSize)
    lockBtn.Position = UDim2.new(0, 5, 0, 5)
    lockBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
    lockBtn.Text = "⊕"
    lockBtn.TextColor3 = Color3.fromRGB(190, 190, 200)
    lockBtn.TextScaled = true
    lockBtn.Font = Enum.Font.GothamBold
    lockBtn.AutoButtonColor = true
    lockBtn.Parent = btnFrame
    Instance.new("UICorner", lockBtn).CornerRadius = UDim.new(1, 0)

    local lockStroke = Instance.new("UIStroke")
    lockStroke.Color = Color3.fromRGB(100, 100, 110)
    lockStroke.Thickness = 1.5
    lockStroke.Parent = lockBtn

    -- Drag do botão lock-on
    local dragging, dragStart, startPos, totalDist = false, nil, nil, 0

    lockBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = btnFrame.Position
            totalDist = 0
            State.ButtonDragging = false
        end
    end)

    local btnDragConn1 = UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType ~= Enum.UserInputType.Touch
            and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end

        totalDist = math.max(totalDist, (input.Position - dragStart).Magnitude)
        if totalDist > CONFIG.DragThreshold then
            State.ButtonDragging = true
            btnFrame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + (input.Position.X - dragStart.X),
                startPos.Y.Scale, startPos.Y.Offset + (input.Position.Y - dragStart.Y)
            )
            ClampToViewport(btnFrame)
        end
    end)

    local btnDragConn2 = UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            if dragging then
                dragging = false
                if State.ButtonDragging then
                    ClampToViewport(btnFrame)
                    State.SavedButtonPos = btnFrame.Position
                end
                task.delay(0.05, function() State.ButtonDragging = false end)
            end
        end
    end)

    lockBtn.Destroying:Connect(function()
        btnDragConn1:Disconnect()
        btnDragConn2:Disconnect()
    end)

    -- ═══════════ MOBILE SWIPE (trocar target) ═══════════
    local swipeStartPos = nil
    local swipeStartTime = 0

    lockBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch then
            swipeStartPos = input.Position
            swipeStartTime = tick()
        end
    end)

    lockBtn.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch and swipeStartPos then
            local delta = input.Position - swipeStartPos
            local timeElapsed = tick() - swipeStartTime
            
            if timeElapsed < CONFIG.SwipeTimeout and math.abs(delta.X) > CONFIG.SwipeThreshold and math.abs(delta.Y) < CONFIG.SwipeThreshold then
                if State.IsLocked then
                    if delta.X > 0 then
                        CycleTarget(1)
                    else
                        CycleTarget(-1)
                    end
                end
            end
            swipeStartPos = nil
        end
    end)

    -- ═══════════ HUB BUTTON ACTIONS ═══════════
    -- Combate
    btnToggle.MouseButton1Click:Connect(function()
        CONFIG.SystemEnabled = not CONFIG.SystemEnabled
        btnToggle.BackgroundColor3 = CONFIG.SystemEnabled and ON or OFF
        btnToggle.Text = CONFIG.SystemEnabled and "Sistema: ON" or "Sistema: OFF"
        if not CONFIG.SystemEnabled and State.IsLocked then Unlock() end
    end)

    btnMode.MouseButton1Click:Connect(function()
        State.LockMode = State.LockMode == "hard" and "soft" or "hard"
        btnMode.Text = "Modo: " .. string.upper(State.LockMode)
        if State.IsLocked then
            pcall(function()
                Camera.CameraType = State.LockMode == "hard"
                    and Enum.CameraType.Scriptable or Enum.CameraType.Custom
                UserInputService.MouseBehavior = State.LockMode == "hard"
                    and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.Default
            end)
        end
    end)

    btnAutoLock.MouseButton1Click:Connect(function()
        CONFIG.AutoLockOnHit = not CONFIG.AutoLockOnHit
        btnAutoLock.Text = CONFIG.AutoLockOnHit and "Auto-Lock ao Apanhar: ON" or "Auto-Lock ao Apanhar: OFF"
        btnAutoLock.BackgroundColor3 = CONFIG.AutoLockOnHit and ON or OFF
    end)

    -- Câmera
    btnFPS.MouseButton1Click:Connect(function()
        OptimizeFPS()
        btnFPS.Text = "FPS Otimizado!"
        task.wait(1.5)
        btnFPS.Text = "Otimizar FPS"
    end)

    -- Dash
    btnDash.MouseButton1Click:Connect(function()
        local vis = not dashLeftBtn.Visible
        dashLeftBtn.Visible = vis
        dashRightBtn.Visible = vis
        btnDash.Text = vis and "Side Dash: ON" or "Side Dash: OFF"
        btnDash.BackgroundColor3 = vis and ON or OFF
    end)

    -- Black Flash
    btnAutoBF.MouseButton1Click:Connect(function()
        State.AutoBF = not State.AutoBF
        btnAutoBF.Text = AutoBFLabel()
        btnAutoBF.BackgroundColor3 = State.AutoBF and ON or OFF
    end)

    -- Perfect Swap
    btnSwap.MouseButton1Click:Connect(function()
        State.PerfectSwap = not State.PerfectSwap
        btnSwap.Text = State.PerfectSwap and "Perfect Swap: ON" or "Perfect Swap: OFF"
        btnSwap.BackgroundColor3 = State.PerfectSwap and ON or OFF
        if State.PerfectSwap and not State.HasHook then
            btnSwap.Text = "Sem hook: use H/SWAP"
            warn("[Swap] executor sem hookmetamethod: use a tecla H ou o botão SWAP")
        end
    end)

    btnSwapMode.MouseButton1Click:Connect(function()
        CONFIG.SwapOnArrival = not CONFIG.SwapOnArrival
        btnSwapMode.Text = SwapModeLabel()
    end)

    btnSwapShow.MouseButton1Click:Connect(function()
        swapBtn.Visible = not swapBtn.Visible
        btnSwapShow.Text = swapBtn.Visible and "Esconder botão Swap" or "Mostrar botão Swap"
    end)

    btnBF.MouseButton1Click:Connect(function()
        MiniBlackFlashBtn.Visible = not MiniBlackFlashBtn.Visible
        btnBF.Text = MiniBlackFlashBtn.Visible and "Esconder botão B.Flash" or "Mostrar botão B.Flash"
    end)

    -- Dodge
    btnDodgeChar.MouseButton1Click:Connect(function()
        local order = { "auto", "haruta", "charles" }
        local i = 1
        for k, v in ipairs(order) do if v == State.DodgeChar then i = k break end end
        State.DodgeChar = order[(i % #order) + 1]
        btnDodgeChar.Text = "Char: " .. dodgeLabels[State.DodgeChar]
        btnDodgeAction.Text = DodgeActionLabel()
    end)

    btnDodgeAction.MouseButton1Click:Connect(function()
        local who = GetDodgeChar()
        if who then
            local other = who == "haruta" and "m1" or "special"
            State.DodgeActions[who] = State.DodgeActions[who] == "block" and other or "block"
        end
        btnDodgeAction.Text = who and DodgeActionLabel() or "Escolha o Char antes"
    end)

    btnDodgeDelay.MouseButton1Click:Connect(function()
        local options = CONFIG.ReactionDelayOptions
        local i = table.find(options, CONFIG.ReactionDelay) or 0
        CONFIG.ReactionDelay = options[(i % #options) + 1]
        btnDodgeDelay.Text = DelayLabel()
    end)

    btnRenew.MouseButton1Click:Connect(function()
        CONFIG.BlockRenew = not CONFIG.BlockRenew
        btnRenew.Text = RenewLabel()
    end)

    btnMobile.MouseButton1Click:Connect(function()
        State.MobileMode = not State.MobileMode
        btnMobile.Text = MobileLabel()
    end)

    -- Gravação: o ☰ mostra REC enquanto grava (o menu pode ser fechado)
    local function WireRecorder(button, kind, title, howTo)
        button.MouseButton1Click:Connect(function()
            local started = StartRecording(kind, function(count)
                menuToggle.Text = "☰"
                if count == 0 then
                    button.Text = "Nada gravado, tente de novo"
                elseif kind == "block" and #BlockCalls(true) == 0 then
                    State.Macros.block = nil
                    button.Text = "Segure 1s e solte, grave de novo"
                else
                    button.Text = title .. ": gravado (" .. count .. ")"
                end
            end)
            if started then
                button.Text = howTo
                menuToggle.Text = "REC"
            else
                button.Text = "Não deu pra gravar (F9)"
            end
        end)
    end
    WireRecorder(btnRecBlock, "block", "Bloqueio", "Segure o bloqueio 1s e solte")
    WireRecorder(btnRecM1, "m1", "M1", "Toque 1x no soco")
    WireRecorder(btnRecSkill, "skill", "Golpe 3", "Toque 1x no golpe 3")

    btnAutoDodge.MouseButton1Click:Connect(function()
        CONFIG.AutoDodge = not CONFIG.AutoDodge
        btnAutoDodge.Text = CONFIG.AutoDodge and "Auto Dodge: ON" or "Auto Dodge: OFF"
        btnAutoDodge.BackgroundColor3 = CONFIG.AutoDodge and ON or OFF
    end)

    btnDodgeDebug.MouseButton1Click:Connect(function()
        CONFIG.DodgeDebug = not CONFIG.DodgeDebug
        btnDodgeDebug.Text = CONFIG.DodgeDebug and "Debug: ON" or "Debug: OFF"
        btnDodgeDebug.BackgroundColor3 = CONFIG.DodgeDebug and ON or OFF
    end)

    -- Extra
    btnMoveset.MouseButton1Click:Connect(function()
        UploadMovesetTroll()
        btnMoveset.Text = "Moveset Enviado!"
        task.wait(1.5)
        btnMoveset.Text = "Moveset Troll"
    end)

    btnReset.MouseButton1Click:Connect(function()
        State.SavedButtonPos = nil
        State.SavedBFPos = nil
        State.SavedMenuTogglePos = nil
        State.SavedHubPos = nil
        State.SavedDashLeftPos = nil
        State.SavedDashRightPos = nil
        State.SavedSwapPos = nil
        swapBtn.Position = CONFIG.DefaultSwapPos
        btnFrame.Position = CONFIG.DefaultButtonPos
        MiniBlackFlashBtn.Position = CONFIG.DefaultBFPos
        menuToggle.Position = CONFIG.DefaultMenuTogglePos
        hubFrame.Position = CONFIG.DefaultHubPos
        dashLeftBtn.Position = CONFIG.DefaultDashLeftPos
        dashRightBtn.Position = CONFIG.DefaultDashRightPos
        btnReset.Text = "Posições Resetadas!"
        task.wait(1.2)
        btnReset.Text = "Resetar Posições"
    end)

    -- Botão flutuante B.Flash → dispara a chain inteligente (dash + combo)
    MiniBlackFlashBtn.MouseButton1Click:Connect(function()
        MiniBlackFlashBtn.BackgroundColor3 = Color3.fromRGB(60, 0, 0)
        AutoBlackFlash()
        task.delay(0.2, function()
            MiniBlackFlashBtn.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
        end)
    end)

    -- Lock button click
    lockBtn.MouseButton1Click:Connect(function()
        if State.ButtonDragging or not CONFIG.SystemEnabled then return end
        if State.IsLocked then
            Unlock()
        else
            local t = FindBestTarget()
            if t then LockOn(t) end
        end
    end)

    UI = {
        Screen = screen,
        BtnFrame = btnFrame,
        LockBtn = lockBtn,
        HubFrame = hubFrame,
        BtnToggle = btnToggle,
        BtnMode = btnMode,
        BFButton = MiniBlackFlashBtn,
        MenuToggle = menuToggle,
        DashLeft = dashLeftBtn,
        DashRight = dashRightBtn,
        SwapButton = swapBtn,
    }
end

-- Reposiciona todos os elementos visíveis pra dentro da tela
local function ReclampAllUI()
    if UI.HubFrame and UI.HubFrame.Visible then ClampToViewport(UI.HubFrame) end
    if UI.BtnFrame then ClampToViewport(UI.BtnFrame) end
    if UI.BFButton and UI.BFButton.Visible then ClampToViewport(UI.BFButton) end
    if UI.MenuToggle then ClampToViewport(UI.MenuToggle) end
    if UI.DashLeft and UI.DashLeft.Visible then ClampToViewport(UI.DashLeft) end
    if UI.DashRight and UI.DashRight.Visible then ClampToViewport(UI.DashRight) end
    if UI.SwapButton and UI.SwapButton.Visible then ClampToViewport(UI.SwapButton) end
end

-- ══════════════════════════════════════════════════════
-- CHARACTER SETUP
-- ══════════════════════════════════════════════════════
-- Devolve o controle da câmera ao Roblox (usado ao morrer / respawnar)
local function ReleaseCamera(subject)
    pcall(function()
        Camera = workspace.CurrentCamera or Camera
        Camera.CameraType = Enum.CameraType.Custom
        if subject then
            Camera.CameraSubject = subject
        end
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        State.CurrentFOV = State.DefaultFOV
        Camera.FieldOfView = State.DefaultFOV
    end)
end

local function OnCharacter(char)
    DisableAutoFace()
    RemoveIndicator()
    RemoveSecondThreat()

    State.Char = char
    State.Hum = char:WaitForChild("Humanoid", 10)
    State.Root = char:WaitForChild("HumanoidRootPart", 10)

    if not State.Hum or not State.Root then return end

    if State.IsLocked then Unlock() end

    -- Garante que o respawn volte a seguir o personagem novo (corrige câmera travada)
    ReleaseCamera(State.Hum)

    -- Reconecta auto-lock on hit
    SetupAutoLockOnHit()

    Conn("SelfDied", State.Hum.Died:Connect(function()
        DisableAutoFace()
        RemoveIndicator()
        RemoveSecondThreat()
        Unlock()
        -- Solta a câmera no local da morte pra não ficar travada no chão
        ReleaseCamera(State.Hum)
    end))
end

-- ══════════════════════════════════════════════════════
-- KEYBOARD INPUT
-- ══════════════════════════════════════════════════════
UserInputService.InputBegan:Connect(function(input, processed)
    if processed or not CONFIG.SystemEnabled then return end
    local key = input.KeyCode

    if key == CONFIG.LockKey then
        if State.IsLocked then
            Unlock()
        else
            local t = FindBestTarget()
            if t then LockOn(t) end
        end

    elseif key == CONFIG.SoftLockKey then
        State.LockMode = State.LockMode == "hard" and "soft" or "hard"
        if State.IsLocked then
            pcall(function()
                Camera.CameraType = State.LockMode == "hard"
                    and Enum.CameraType.Scriptable
                    or Enum.CameraType.Custom
                UserInputService.MouseBehavior = State.LockMode == "hard"
                    and Enum.MouseBehavior.LockCenter
                    or Enum.MouseBehavior.Default
            end)
        end
        -- Sincroniza UI
        if UI.BtnMode then
            UI.BtnMode.Text = "Modo: " .. string.upper(State.LockMode)
        end

    elseif key == CONFIG.NextTargetKey then
        CycleTarget(1)

    elseif key == CONFIG.PrevTargetKey then
        CycleTarget(-1)

    elseif key == CONFIG.DashLeftKey then
        SideDash(-1)

    elseif key == CONFIG.DashRightKey then
        SideDash(1)

    elseif key == CONFIG.BFAutoKey then
        AutoBlackFlash()

    elseif key == CONFIG.SwapKey then
        PerfectSwap()
    end
end)

-- ══════════════════════════════════════════════════════
-- INIT
-- ══════════════════════════════════════════════════════
local function Init()
    -- MouseBehavior gerido dinamicamente

    -- BuildUI isolado: se algo na UI falhar, o resto do sistema (câmera, input)
    -- ainda conecta, em vez de deixar tudo silencioso
    local uiOk, uiErr = pcall(BuildUI)
    if not uiOk then
        warn("[Lock-On] Falha ao montar a UI: " .. tostring(uiErr))
    else
        -- Clamp inicial (deferido: AbsoluteSize só é válido após o primeiro layout)
        task.defer(ReclampAllUI)
    end

    if LocalPlayer.Character then
        task.spawn(function() OnCharacter(LocalPlayer.Character) end)
    end
    LocalPlayer.CharacterAdded:Connect(OnCharacter)

    -- Referência dinâmica da câmera (alguns jogos recriam a CurrentCamera no respawn)
    local function BindViewportListener()
        Conn("ViewportSize", Camera:GetPropertyChangedSignal("ViewportSize"):Connect(ReclampAllUI))
    end
    BindViewportListener()
    Conn("CurrentCamera", workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        if workspace.CurrentCamera then
            Camera = workspace.CurrentCamera
            State.DefaultFOV = Camera.FieldOfView
            BindViewportListener()
        end
    end))

    -- Auto Dodge: liga os listeners de animação dos inimigos
    SetupAutoDodge()

    -- Black Flash: grude nas costas + modo Auto (com alvo lockado)
    Conn("AutoBFLoop", RunService.Heartbeat:Connect(BlackFlashStep))

    -- Perfect Swap: espera o remote do Todo existir (o hook compara com ele)
    task.spawn(function()
        while not State.SwapRemote do
            State.SwapRemote = ResolveRemote({ CONFIG.SwapRemotePath })
            if not State.SwapRemote then task.wait(1) end
        end
    end)

    -- Main render loop
    RunService.RenderStepped:Connect(UpdateCamera)

    print("══════════════════════════════════════════════════")
    print("  LOCK-ON SYSTEM v6.2 — COMBAT FIXES")
    print("  ✦ Menu em abas (preto/cinza) — abre/fecha no ☰")
    print("  ✦ Side Dash (Z/C) — contorna pras costas do alvo")
    print("  ✦ Auto Black Flash (V/botão) — teleporte pras costas + combo do 3")
    print("  ✦ Perfect Swap Todo (H/botão/auto) — especial + M1")
    print("  ✦ Auto Dodge (bloqueio / M1 / especial) — aba Dodge")
    if State.MobileMode then print("  ✦ Modo celular: grave bloqueio e golpe 3 pelo menu") end
    print("  ✦ 2v1: seta aponta o segundo atacante")
    print("══════════════════════════════════════════════════")
end

-- Init protegido: qualquer erro vira aviso no console em vez de matar o script
local initOk, initErr = pcall(Init)
if not initOk then
    warn("[Lock-On] Erro no Init: " .. tostring(initErr))
end
