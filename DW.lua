--// VantaH | Dandy's World
--// Made by VantaH
--// ESP, twisted and item alerts, auto skill checks and Auto Barnaby for Matcha.
--// Scans workspace.CurrentRoom.*.Monsters, .Items and .Generators.

--// Set to true, or set _G.RESET_TO_DEFAULT_SETTINGS = true before running, to wipe all saved config.
local RESET_TO_DEFAULT_SETTINGS = false
if _G.RESET_TO_DEFAULT_SETTINGS == true then
    RESET_TO_DEFAULT_SETTINGS = true
    _G.RESET_TO_DEFAULT_SETTINGS = nil
end

local ALLOWED_UNIVERSE = 5569032992
if game.GameId ~= ALLOWED_UNIVERSE then
    if type(notify) == "function" then
        pcall(notify, "Dandy's World", "Wrong game (universe " .. tostring(game.GameId) .. ") - aborted.", 4)
    end
    return
end

local PLACE_MODE = game.PlaceId == 16552821455 and "main" or game.PlaceId == 16116270224 and "lobby" or "other"

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local LocalPlayer = Players and Players.LocalPlayer

local HttpService = game:GetService("HttpService")
if not (Players and Workspace and RunService and LocalPlayer) then
    if type(notify) == "function" then
        pcall(notify, "Dandy's World", "Not in a game yet - rejoin, then run the script again.", 4)
    end
    return
end

local WDOG = {Folder = "DW/Watchdog", Signal = "DW/Watchdog/signal.txt", Status = "DW/Watchdog/status.txt", Settings = "DW/Watchdog/settings.json", State = "DW/Watchdog/state.txt", Resume = "DW/Watchdog/resume.txt", Link = "DW/Watchdog/PrivateServer.txt", ResumeMaxAge = 300, StatusEvery = 10, StatusAt = 0, CheckEvery = 2, CheckAt = 0, Count = 0, Synced = nil, LostSent = false, LostSince = nil, LostFor = 15, FreezeSent = false, LoadedAt = os.clock(), FreezeGrace = 60, Limit = 20, BarnabyAt = nil, BarnabyAfter = 90, BarnabyFreeze = 60, StateLabel = nil, Countdown = nil, CountFrom = 3}

local WATCH = {Size = 800, Index = 0, Count = 0, At = {}, Text = {}, Address = {}, Value = {}, File = "DW/FreezeDump.txt", FrameOffset = 0x10, ClockOffset = 0x28, CheckEvery = 0.25, CheckAt = 0, Stall = 1.5, Frame = nil, FrameAt = 0, Frozen = false, Dumps = 0, MaxDumps = 5}
WATCH.Guard = {File = "DW/TeleportGuard.txt", MaxLog = 20000, Model = nil, Vtable = nil, Chains = {}, MaxChains = 8, Next = 0, Span = 0x1000, Depth = 0x400, Step = 0x80, ScanFrame = nil, Ready = false, Settle = 5, SettleAt = nil, Misses = 0, MissFrame = nil, MissLimit = 3, Tripped = false}

function WATCH.note(text, address, value)
    local i = WATCH.Index % WATCH.Size + 1
    WATCH.Index, WATCH.Count = i, WATCH.Count + 1
    WATCH.At[i], WATCH.Text[i], WATCH.Address[i], WATCH.Value[i] = os.clock(), text, address, value
end

local rawMemoryWrite = memory_write
local function memory_write(kind, address, value)
    WATCH.note(kind, address, value)
    return rawMemoryWrite(kind, address, value)
end

if _G.DW_CLEANUP then
    pcall(_G.DW_CLEANUP)
    _G.DW_CLEANUP = nil
end

local VantaUI = (function()
    local ok, source = pcall(readfile, "VantaUI/VantaUI.lua")
    if not (ok and type(source) == "string" and #source > 0) then ok, source = pcall(httpget, "https://raw.githubusercontent.com/VantaHacker/VantaH-Matcha/refs/heads/main/VantaUI.lua") end
    local chunk = ok and type(source) == "string" and loadstring(source)
    if not chunk then return nil end
    return pcall(chunk) and _G.VantaUI or nil
end)()

if not VantaUI then
    if type(notify) == "function" then
        pcall(notify, "Dandy's World", "Could not load VantaUI - aborted.", 4)
    end
    return
end

local NativeFireProximityPrompt = type(fireproximityprompt) == "function" and fireproximityprompt or nil
local FireProximityPrompt = (function()
    local ok, source = pcall(readfile, "FireProximityPrompt.lua")
    if not (ok and type(source) == "string" and #source > 0) then ok, source = pcall(httpget, "https://raw.githubusercontent.com/VantaHacker/VantaH-Matcha/refs/heads/main/FireProximityPrompt.lua") end
    local chunk = ok and type(source) == "string" and loadstring(source)
    if not chunk then return nil end
    return pcall(chunk) and _G.FireProximityPrompt or nil
end)()

if FireProximityPrompt then FireProximityPrompt.SetupTries = 0 end
local ITEM_USES = {"Collectible", "Healing", "Machines", "Skill Check", "Speed", "Stamina", "Stealth", "Random Effect", "Distraction"}

local ITEM_INFO = {
    Bandage = {name = "Bandage", rarity = "Rare", use = "Healing", effect = "Heals 1 heart", floor = true, store = true, cost = 60},
    HealthKit = {name = "Health Kit", rarity = "Very Rare", use = "Healing", effect = "Restores all hearts", floor = true, store = true, cost = 100},
    Pop = {name = "Pop", rarity = "Common", use = "Stamina", effect = "+45 stamina", floor = true, store = true, cost = 25},
    PopBottle = {name = "Bottle o' Pop", rarity = "Very Rare", use = "Stamina", effect = "Refills stamina", floor = true, store = true, cost = 85},
    ProteinBar = {name = "Protein Bar", rarity = "Uncommon", use = "Stamina", effect = "+150% stamina regen", floor = true, store = true, cost = 45, duration = 15},
    StaminaCandy = {name = "Stamina Candy", rarity = "Common", use = "Stamina", effect = "+50% stamina regen", floor = true, store = true, cost = 35, duration = 20},
    Chocolate = {name = "Chocolate", rarity = "Common", use = "Stamina", effect = "+25 max stamina, +10% walk speed", floor = true, store = true, cost = 22, duration = 10},
    ChocolateBox = {name = "Box o' Chocolates", rarity = "Very Rare", use = "Stamina", effect = "+25 max stamina, +10% run speed", floor = true, store = true, cost = 88, duration = 10, charges = 5},
    JumperCable = {name = "Jumper Cable", rarity = "Rare", use = "Machines", effect = "Adds a large amount of completion", needsMachine = true, floor = true, store = true, cost = 65},
    Valve = {name = "Valve", rarity = "Ultra Rare", use = "Machines", effect = "Instantly completes the machine", needsMachine = true, floor = false, store = true, cost = 150},
    Instructions = {name = "Instructions", rarity = "Uncommon", use = "Machines", effect = "+100% extraction speed", needsMachine = true, floor = false, store = true, cost = 40, duration = 10},
    ExtractionSpeedCandy = {name = "Extraction Speed Candy", rarity = "Uncommon", use = "Machines", effect = "+50% extraction speed", floor = true, store = true, cost = 35, duration = 5},
    BonBon = {name = "BonBon", rarity = "Rare", use = "Machines", effect = "+50% extraction speed, +25% movement speed", abilityOnly = true, floor = false, store = false, cost = 0, duration = 10},
    SkillCheckCandy = {name = "Skill Check Candy", rarity = "Uncommon", use = "Skill Check", effect = "+25% skill check chance", floor = true, store = true, cost = 42, duration = 15},
    Stopwatch = {name = "Stopwatch", rarity = "Common", use = "Skill Check", effect = "+50 skill check window", needsMachine = true, floor = false, store = true, cost = 18, duration = 15},
    SpeedCandy = {name = "Speed Candy", rarity = "Uncommon", use = "Speed", effect = "+25% walk and run speed", floor = true, store = true, cost = 45, duration = 5},
    ChristmasCookie = {name = "Christmas Cookie", rarity = "Rare", use = "Speed", effect = "+15% speed to nearby Toons", abilityOnly = true, floor = false, store = false, cost = 0, duration = 10},
    DandyEasterEggs = {name = "Dandy's Easter Eggs", rarity = "Rare", use = "Speed", effect = "+15% speed to nearby Toons", abilityOnly = true, floor = false, store = false, cost = 0, duration = 10},
    StealthCandy = {name = "Stealth Candy", rarity = "Common", use = "Stealth", effect = "+25% stealth", floor = true, store = true, cost = 35, duration = 8},
    SmokeBomb = {name = "Smoke Bomb", rarity = "Ultra Rare", use = "Stealth", effect = "Chasing Twisted loses interest", floor = true, store = true, cost = 150, duration = 3},
    EjectButton = {name = "Eject Button", rarity = "Ultra Rare", use = "Speed", effect = "+25 stealth, walk and run speed, removes Slow", floor = true, store = true, cost = 150, duration = 3},
    Gumball = {name = "Gumballs", rarity = "Common", use = "Random Effect", effect = "Random 10% effect", floor = true, store = true, cost = 20, duration = 5, charges = 3},
    Jawbreaker = {name = "Jawbreaker", rarity = "Rare", use = "Random Effect", effect = "Random 50% effect", floor = true, store = true, cost = 58, duration = 20},
    AirHorn = {name = "Air Horn", rarity = "Rare", use = "Distraction", effect = "Lowers stealth, alerts nearby Twisteds", floor = true, store = true, cost = 55, duration = 10},
    AlarmClock = {name = "Alarm Clock", rarity = "Rare", use = "Distraction", effect = "Rings for 8 s, attracting Twisteds", abilityOnly = true, floor = false, store = false, labStore = true, cost = 70, duration = 8},
    Cobweb = {name = "Cobweb", rarity = "Rare", use = "Distraction", effect = "Web stuns up to 2 Twisteds for 6 s", abilityOnly = true, floor = false, store = false, cost = 0, duration = 20},
    BallOfWax = {name = "Ball of Wax", rarity = "Rare", use = "Speed", effect = "Slows you to a crawl", abilityOnly = true, floor = false, store = false, cost = 0, duration = 10},
    DandyCorn = {name = "Dandy Corn", rarity = "Rare", use = "Speed", effect = "+25% speed to nearby Toons", abilityOnly = true, floor = false, store = false, cost = 0, duration = 10},
    ExtraHeart = {name = "Extra Heart", rarity = "Ultra Rare", use = "Healing", effect = "Bonus heart that absorbs the next hit, stacks", anyHealth = true, abilityOnly = true, floor = false, store = false, labFloor = true, labStore = true, cost = 100},
    GlitterGlue = {name = "Glitter Glue", rarity = "Rare", use = "Machines", effect = "Puddle: +75% extraction speed, Slowness 1", needsMachine = true, abilityOnly = true, floor = false, store = false, labFloor = true, labStore = true, cost = 60, duration = 60},
    Tape = {name = "Tape", rarity = "Common", use = "Collectible", effect = "Gives 10 Tapes", floor = true, store = false, cost = 5},
    Ornament = {name = "Ornament", rarity = "Common", use = "Collectible", effect = "Gives 5 baubles", floor = false, store = false, cost = 5, event = true},
    Pumpkin = {name = "Pumpkin", rarity = "Common", use = "Collectible", effect = "Halloween event pickup", floor = false, store = false, cost = 0, event = true},
    Basket = {name = "Basket", rarity = "Common", use = "Collectible", effect = "Easter event pickup", floor = false, store = false, cost = 0, event = true},
    CollectablePiece = {name = "Special", rarity = "Common", use = "Collectible", effect = "Event special collectible, collected by walking near it", floor = false, store = false, cost = 0},
}

local MONSTER_INFO = {

    AstroMonster = { name = "Twisted Astro", rarity = "Main Character" },
    BassieMonster = { name = "Twisted Bassie", rarity = "Main Character" },
    BlottMonster = { name = "Twisted Blot", rarity = "Rare" },
    BlotHand_R = { name = "Twisted Blot Hand", rarity = "Rare" },
    BlotHand_L = { name = "Twisted Blot Hand", rarity = "Rare" },
    BobetteMonster = { name = "Twisted Bobette", rarity = "Main Character" },
    -- Christmas 2026: summoned when the Cheer meter hits 0 (stage "Giant"), hunts the BobetteNaughtyTarget player
    BlueBobette = { name = "HM-001-EX-01", rarity = "Main Character" },
    BoxtenMonster = { name = "Twisted Boxten", rarity = "Common" },
    BrightneyMonster = { name = "Twisted Brightney", rarity = "Uncommon" },
    BrushaMonster = { name = "Twisted Brusha", rarity = "Common" },
    CoalMonster = { name = "Twisted Coal", rarity = "Rare" },
    CocoaMonster = { name = "Twisted Cocoa", rarity = "Rare" },
    ConnieMonster = { name = "Twisted Connie", rarity = "Uncommon" },
    CosmoMonster = { name = "Twisted Cosmo", rarity = "Common" },
    DandyMonster = { name = "Twisted Dandy", rarity = "Lethal" },
    DyleMonster = { name = "Twisted Dyle", rarity = "Lethal" },
    EclipseMonster = { name = "Twisted Eclipse", rarity = "Rare" },
    EggsonMonster = { name = "Twisted Eggson", rarity = "Common" },
    FinnMonster = { name = "Twisted Finn", rarity = "Uncommon" },
    FlutterMonster = { name = "Twisted Flutter", rarity = "Rare" },
    FlyteMonster = { name = "Twisted Flyte", rarity = "Uncommon" },
    GigiMonster = { name = "Twisted Gigi", rarity = "Rare" },
    GingerMonster = { name = "Twisted Ginger", rarity = "Uncommon" },
    GlistenMonster = { name = "Twisted Glisten", rarity = "Rare" },
    GoobMonster = { name = "Twisted Goob", rarity = "Rare" },
    GourdyMonster = { name = "Twisted Gourdy", rarity = "Main Character" },
    LooeyMonster = { name = "Twisted Looey", rarity = "Common" },
    PebbleMonster = { name = "Twisted Pebble", rarity = "Main Character" },
    PoppyMonster = { name = "Twisted Poppy", rarity = "Common" },
    RazzleDazzleMonster = { name = "Twisted Razzle & Dazzle", rarity = "Uncommon" },
    RibeccaMonster = { name = "Twisted Ribecca", rarity = "Common" },
    RodgerMonster = { name = "Twisted Rodger", rarity = "Uncommon" },
    RudieMonster = { name = "Twisted Rudie", rarity = "Common" },
    ScrapsMonster = { name = "Twisted Scraps", rarity = "Rare" },
    ShellyMonster = { name = "Twisted Shelly", rarity = "Main Character" },
    ShrimpoMonster = { name = "Twisted Shrimpo", rarity = "Common" },
    SoulvesterMonster = { name = "Twisted Soulvester", rarity = "Uncommon" },
    SproutMonster = { name = "Twisted Sprout", rarity = "Main Character" },
    SquirmMonster = { name = "Twisted Squirm", rarity = "Rare" },
    TeaganMonster = { name = "Twisted Teagan", rarity = "Uncommon" },
    TishaMonster = { name = "Twisted Tisha", rarity = "Common" },
    ToodlesMonster = { name = "Twisted Toodles", rarity = "Uncommon" },
    VeeMonster = { name = "Twisted Vee", rarity = "Main Character" },
    WaxwellMonster = { name = "Twisted Waxwell", rarity = "Rare" },
    YattaMonster = { name = "Twisted Yatta", rarity = "Common" },
    TwistedDessa = { name = "Twisted Dessa", rarity = "Lethal" },
    DessaMonster = { name = "Twisted Dessa", rarity = "Lethal", researchOnly = true },
    TwistedDioda = { name = "Twisted Dioda", rarity = "Lethal" },
    DiodaMonster = { name = "Twisted Dioda", rarity = "Lethal", researchOnly = true },
}

local ALERT_MONSTERS = {}
for monster, info in pairs(MONSTER_INFO) do
    if not monster:find("^BlotHand") and not info.researchOnly then
        table.insert(ALERT_MONSTERS, {key = "alert" .. (monster:gsub("Monster$", "")), monster = monster, label = (info.name:gsub("^Twisted ", "")), rarity = info.rarity})
    end
end
table.sort(ALERT_MONSTERS, function(a, b) return a.label < b.label end)

local ALERT_ITEMS = {}
local eventItems = {}
for item, info in pairs(ITEM_INFO) do
    if info.event then
        table.insert(eventItems, item)
    else
        table.insert(ALERT_ITEMS, {key = "itemAlert" .. item, items = {item}, label = info.name, use = info.use})
    end
end
table.insert(ALERT_ITEMS, {key = "itemAlertEvent", items = eventItems, label = "Event", use = "Collectible"})
table.sort(ALERT_ITEMS, function(a, b) return a.label < b.label end)
for index, entry in ipairs(ALERT_ITEMS) do
    if entry.label == "Special" then
        table.insert(ALERT_ITEMS, index + 1, {key = "itemAlertDoors", items = {}, label = "Doors [Halloween]", use = "Collectible"})
        -- tracer only: presents keep their Presents ESP colour and never pop an alert (no alertKey on the visual)
        table.insert(ALERT_ITEMS, index + 2, {key = "itemAlertPresents", items = {}, label = "Presents [Christmas]", use = "Collectible"})
        break
    end
end

local ALERT_BY_MONSTER = {}
for _, entry in ipairs(ALERT_MONSTERS) do
    ALERT_BY_MONSTER[entry.monster] = entry.key
end

local ALERT_BY_ITEM = {}
for _, entry in ipairs(ALERT_ITEMS) do
    for _, item in ipairs(entry.items) do
        ALERT_BY_ITEM[item] = entry.key
    end
end

-- Christmas 2026 floor names. Added after the alert lists are built so they reuse the existing
-- toggles: ChristmasToken (HolidayPickups) = the Special collectible, OrnamentCollectibleItem = Ornament (Event).
ITEM_INFO.ChristmasToken = setmetatable({name = "Christmas Token"}, {__index = ITEM_INFO.CollectablePiece})
ITEM_INFO.OrnamentCollectibleItem = ITEM_INFO.Ornament
ALERT_BY_ITEM.ChristmasToken = ALERT_BY_ITEM.CollectablePiece
ALERT_BY_ITEM.OrnamentCollectibleItem = ALERT_BY_ITEM.Ornament

local SETTINGS = {
    enabled = true,
    maxDistance = 1500,
    showMonsters = true,
    showItems = true,
    showResearchCapsules = true,
    showTapes = true,
    showSpecial = true,
    showDoors = true,
    showPresents = true,
    showGenerators = true,
    showCompletedGenerators = false,
    showInUseGenerators = true,
    showName = true,
    showDistance = true,
    showRoom = false,
    showMachineType = true,
    showTwistedRarity = true,
    showAbilityTimer = true,
    showSquirmWarning = true,
    showItemRarity = true,
    showPlayerHealth = true,
    aggressiveAutoFarm = false,
    hybridMode = false,
    allowFarmWithPlayers = false,
    floorLimit = 15,
    unlimitedFloors = false,
    farmWarningAccepted = false,
    masteryFarm = false,
    masterySelect = true,
    masteryEnd = true,
    farmAutoResume = true,
    farmHideOnTeleport = true,
    farmUseMappings = true,
    farmEventItems = true,
    farmSpecialItems = true,
    farmTrickOrTreat = true,
    farmHealItems = true,
    farmExtractionItems = true,
    farmCapsules = true,
    farmCapsulesResearch = false,
    farmResearchTwisteds = true,
    farmAvoidAura = 2.5,
    farmStartupTime = 15,
    farmDeathDelay = 5,
    farmLeaveAfterDeath = true,
    farmWalkGardenview = true,
    farmWalkLabs = false,
    farmLobbyTeleport = true,
    farmDandyBuy = true,
    farmDandyMood = "3rd (mad)",
    farmDandyKeepSlot = true,
    farmDandyNoBuy = false,
    farmGoLabs = false,
    farmLabsFloor = 75,
    farmDyleOnly = false,
    farmItemHunter = false,
    betaFeatures = false,
    watchdogEnabled = false,
    watchdogRejoinOnEnd = true,
    watchdogRejoinDelay = 5,
    watchdogDisconnect = true,
    watchdogPromptFails = 8,
    watchdogFreezeRestart = true,
    watchdogFreezeSeconds = 20,
    watchdogFreezeMoved = false,
    watchdogStuckRestart = true,
    watchdogStuckMinutes = 10,
    watchdogMatchaRestart = true,
    watchdogAutoRun = true,
    watchdogAutoFarm = true,
    watchdogHaiku = true,
    watchdogHaikuEffort = "Low",
    farmSkipResearched = true,
    farmSpeedMultiplier = 1.32,
    farmTreadmillRun = true,
    farmTreadmillStopAt = 30,
    farmCages = true,
    farmFlasks = true,
    farmAstroPillows = true,
    farmJailbreak = true,
    farmRewire = true,
    farmDessaDodge = true,
    farmDiodaDodge = true,
    farmUseSpared = true,
    farmKeepGoing = true,
    farmSafeCover = true,
    farmMachinePriority = false,
    farmMachineOrder = "Box,Treadmill,Circle,Barnaby",
    farmMachinePreference = true,
    farmMachinePreferenceOrder = "Barnaby,Circle,Box,Treadmill",
    farmMemoryPosition = true,
    farmForceElevatorTeleport = false,
    antiIdle = true,
    farmTurnBody = true,
    farmFakeWalk = true,
    farmHookPrompts = true,
    resumeAutoFarm = false,
    resumeAutoFarmAt = 0,
    showPlayerStamina = true,
    lowStaminaThreshold = 50,
    showDot = true,
    showTracer = false,
    scanInterval = 0.5,
    updateInterval = 0.01,
    maxVisible = 0,
    resolveBudget = 2,
    autoSkillCheck = true,
    skillCheckRandom = true,
    skillCheckAim = 15,
    skillCheckLead = 35,
    treadmillTapRate = 24,
    alwaysGolden = true,
    betterBarnaby = true,
    infiniteStamina = false,
    autoRemap = true,
    autoRemapForced = false,
    debugLog = false,
    traceLoading = false,
    autoBarnaby = true,
    barnabyCollectCoins = true,
    barnabyRiskyCoins = false,
    autoSquirmEscape = true,
    autoAbility = true,
    squirmTapRate = 14,
    alertTracers = true,
    disable3d = false,
    alertDandy = true,
    alertDyle = true,
    alertTwistedDessa = true,
    alertTwistedDioda = true,
    alertGoob = true,
    alertScraps = true,
    alertGigi = true,
    alertSquirm = false,
    alertWaxwell = true,
    alertPebble = true,
    alertVee = true,
    alertAstro = false,
    alertSprout = false,
    alertShelly = false,
    alertGourdy = false,
    alertBobette = false,
    alertBlueBobette = true,
    alertBassie = false,
    itemAlertTracers = true,
    itemAlertTape = false,
    itemAlertBandage = true,
    itemAlertHealthKit = true,
    itemAlertChocolateBox = true,
    itemAlertJumperCable = true,
    itemAlertPopBottle = true,
    itemAlertSmokeBomb = false,
    itemAlertJawbreaker = false,
    itemAlertEjectButton = false,
    itemAlertAirHorn = false,
    itemAlertExtraHeart = true,
    itemAlertEvent = true,
    itemAlertCollectablePiece = true,
    itemAlertDoors = false,
    itemAlertPresents = true,
    webhooksEnabled = false,
    espKey = 0x4C,
    menuKey = 0xA1,
}

for _, entry in ipairs(ALERT_MONSTERS) do
    if SETTINGS[entry.key] == nil then SETTINGS[entry.key] = false end
end
for _, entry in ipairs(ALERT_ITEMS) do
    if SETTINGS[entry.key] == nil then SETTINGS[entry.key] = false end
end

local COLORS = {
    Monsters = Color3.fromRGB(255, 70, 70),
    Items = Color3.fromRGB(70, 255, 120),
    ItemAlert = Color3.fromRGB(255, 20, 147),
    ResearchCapsules = Color3.fromRGB(30, 70, 200),
    Tapes = Color3.fromRGB(255, 255, 255),
    Special = Color3.fromRGB(255, 140, 0),
    Doors = Color3.fromRGB(255, 90, 20),
    Presents = Color3.fromRGB(80, 230, 200),
    Generators = Color3.fromRGB(255, 220, 70),
    CompletedGenerator = Color3.fromRGB(120, 200, 255),
    InUseGenerator = Color3.fromRGB(255, 244, 170),
}

local CONFIG_FOLDER = "DW"
local CONFIG_PATH = "DW/config.json"

local SAVED_KEYS = {}
for key in pairs(SETTINGS) do
    if key ~= "aggressiveAutoFarm" and key ~= "resolveBudget" then table.insert(SAVED_KEYS, key) end
end

local SAVED_COLORS = { "Monsters", "Items", "ItemAlert", "ResearchCapsules", "Tapes", "Special", "Doors", "Presents", "Generators", "CompletedGenerator", "InUseGenerator" }

local SAVE_DEBOUNCE = 1
local configSnapshot = nil
local configDirtyAt = 0

local FOLDERS = {
    { key = "Monsters", enabledKeys = { "showMonsters" } },
    { key = "Items", enabledKeys = { "showItems", "showResearchCapsules", "showTapes" } },
    { key = "Generators", enabledKeys = { "showGenerators" } },
    { key = "HolidayPickups", enabledKeys = { "showSpecial" } },
    { key = "TrickOrTreatDoors", enabledKeys = { "showDoors" } },
    { key = "Christmas26Presents", enabledKeys = { "showPresents" } },
}

FOLDERS.BLOT_ZONE_PREFIX = "BlotHandZone_"
FOLDERS.BLOT_ZONE_MAX = 10
FOLDERS.BLOT_HAND_PREFIX = "BlotHand"

local CATEGORY_ENABLED = {
    Monsters = "showMonsters",
    Items = "showItems",
    ResearchCapsules = "showResearchCapsules",
    Tapes = "showTapes",
    Special = "showSpecial",
    Doors = "showDoors",
    Presents = "showPresents",
    Generators = "showGenerators",
}

local ALERT_DURATION = 5

local DOOR_INFO = setmetatable({name = "Trick or Treat Door"}, {__index = function(Info) return Info end})

local alertSeen = {}

local ITEM_CATEGORIES = {
    ResearchCapsule = "ResearchCapsules",
    Capsule = "ResearchCapsules", -- Christmas 2026 experiment capsule (HM-001-EX-01 = Christmas Bobette research)
    Tape = "Tapes",
    FakeCapsule = false,
    LandingPuddle = false, -- decorative splash under each experiment capsule, harmless
}


local tracked = {}
local activeKeys = {}
local lastScan = 0
local lastUpdate = 0
local currentResolveBudget = 0

local PART_CLASSES = {
    BasePart = true,
    Part = true,
    MeshPart = true,
    UnionOperation = true,
    WedgePart = true,
    CornerWedgePart = true,
    TrussPart = true,
}

local POSITION_CHILD_NAMES = {
    "HumanoidRootPart",
    "Door",
    "RootPart",
    "Head",
    "Handle",
    "Main",
    "Hitbox",
    "Pickup",
    "MeshPart",
    "Part",
    "Base",
    "Root",
    "Ichor",
    "Position",
    "CFrame",
    "WorldPosition",
    "WorldCFrame",
}

local SKILL = {
    RANDOM_MIN = 0.35,
    RANDOM_MAX = 0.65,
    CHECK_GAP = 0.35,
    MOTION_GRACE = 0.25,
    BAR_MAX_SPEED = 3000,
    CIRCLE_MAX_RATE = 20000,
    CIRCLE_FALLBACK_BAND = 12,
    Bar = {Reverses = true, Rate = 0, Aim = 0, Pressed = false, Frame = 0.005},
    Circle = {Rate = 0, Aim = 0, Pressed = false, Frame = 0.005},
    VK_SPACE = 0x20,
    SPACE_HOLD = 0.05,
    SPACE_MIN_HOLD = 0.015,
    PRESS_COOLDOWN = 0.25,
    FIND_INTERVAL = 0.35,
    lastPress = 0,
    lastTap = 0,
    parts = nil,
    lastFind = 0,
    MARKER_NAMES = {
        Marker = true,
        Needle = true,
        Cursor = true,
        Pointer = true,
        Line = true,
        ShrinkingCircle = true,
    },
    GOLD_NAMES = {
        GoldArea = true,
        PerfectArea = true,
        YellowCircle = true,
    },
    GREY_NAMES = {
        GreyCircle = true,
        GrayCircle = true,
    },
    HOLE_NAMES = {
        CenterHole = true,
        BlackCircle = true,
        Center = true,
    },
    REQUIRED_NAMES = {
        RequiredArea = true,
        SuccessArea = true,
        SafeArea = true,
        HitArea = true,
        GoodArea = true,
        Goal = true,
        Zone = true,
    },
}

local GOLDEN = {PressDelay = 1.25, Ready = false, CircleReady = false, TreadReady = false, Busy = false, Slots = {}, NextScan = 0, NextCheck = 0, Sweep = 2, Attempts = 0, MaxAttempts = 3, RetryDelay = 30}
GOLDEN.Offsets = {Tag = 0, Nups = 6, ValueTag = 12, StringTag = 6, FunctionTag = 8, NumberTag = 3, ProtoTag = 15, StringLength = 20, StringText = 24, Upvalues = 0x20, Upvalue = 0x90, Proto = 0x18, Code = 0x28, CodeSize = 0xA8, Constants = 0x20, ConstantCount = 0xAC, Children = 0x48, ChildCount = 0xA0, TweenList = 0xE0, TweenTime = 0xB8, TweenElapsed = 0x124, TweenTarget = 0xE0}
GOLDEN.Offsets.Encoding = {Proto = 0, Code = 0, Constants = 0, Children = 0}
GOLDEN.Counts = {Invoke = 8, Circle = 16, Treadmill = 12}
GOLDEN.Aim = {Gold = nil, WasStart = false, Armed = false, At = 0, Scale = false, Sweep = false, CutAim = nil, FixedTween = nil}
GOLDEN.Pixels = {Stale = false, Bad = 0, Good = 0, Limit = 3, Gap = 0.1}
GOLDEN.TreadWait = 0
GOLDEN.TreadPause = 0.8
GOLDEN.Engine = {Primitive = 0x178, PrimitivePosition = 0xD4, Body = 0x140, BodyLink = 0x68, BodyPosition = 0x98, BodyRotation = 0x74, MoveCheckA = 0x1C8, MoveCheckB = 0x39C, MoveA = 0x134, MoveB = 0x36C, LabelText = 0xA30, RenderSwitch = 0x1D8, RenderCheck = 0x220, EngineGlobal = 0x8896798, EngineVtable = 0x70AFAD8, EngineHolder = 0xBE8, EngineColor = 0x264, Camera = 0xC0, ValueField = 0xA0, GuiPosition = 0xF4, GuiScale = 0x2A8, GuiScaleSize = 0x2C8, GuiVisible = 0x595, GuiState = 0x560, PartTransparency = 0x118, PartShape = 0x1A0, PromptDistance = 0x110, PromptHold = 0x108, FocusMap = 0x278, IdleInput = 0x12A0}
for key, value in pairs(GOLDEN.Engine) do GOLDEN.Offsets[key] = value end
GOLDEN.Status = {Rows = {}, At = 0, Every = 2}
GOLDEN.Status.Colors = {Waiting = Color3.fromRGB(175, 225, 180), Working = Color3.fromRGB(80, 200, 110), Remapped = Color3.fromRGB(45, 200, 235), Partly = Color3.fromRGB(204, 170, 62), Broken = Color3.fromRGB(230, 80, 80)}
GOLDEN.Map = {File = CONFIG_FOLDER .. "/Offsets.json", Loaded = false, Luau = false, Tween = false, Tries = 0, Waits = 0, NextTry = nil, TweenNext = 0, TweenBusy = false, StatusAt = 0}
GOLDEN.Shared = {}
GOLDEN.SharedLife = 20
GOLDEN.Keys = {Golden = {"handleInvoke", "HandleSkillCheck"}, Stamina = {"isSprinting", "MAX_RESENDS"}, Barnaby = {"IsOverlapping", "HasClearedFish"}}

local KEYS = {Held = {}, Timed = {}}

local BARNABY = {
    GRAVITY = 225,
    MAX_FALL = -120,
    JUMP_ADD = 48,
    JUMP_MIN = 60,
    JUMP_RISE = 8,
    SCROLL_SPEED = 30,
    ARENA_HALF = 15,
    FISH_HALF = 0.57,
    COLLISION_PAD = 0.25,
    COIN_REACH_PAD = 0.6,
    STEP = 1 / 60,
    HORIZON_STEPS = 48,
    LATENCY_MIN = 0.003,
    LATENCY_MAX = 0.025,
    PRESS_GAP = 0.1,
    PRESS_HOLD = 0.03,
    HOVER_PAD = 0.8,
    SAFE_MARGIN = 2,
    MARGIN_WEIGHT = 200,
    COIN_REWARD = 300,
    DEATH_COST = 1000000,
    DEFER_OPTIONS = 6,
    DECISION_TOLERANCE = 50,
    STALL_TIMEOUT = 0.25,
    SAFE_PRESS_GAP = 0.1,
    SAFE_COIN_REWARD = 300,
    SAFE_SAFE_MARGIN = 2,
    RISKY_PRESS_GAP = 0.07,
    RISKY_COIN_REWARD = 900,
    RISKY_SAFE_MARGIN = 1.5,
    DECISION_INTERVAL = 0.008,
    DEFER_SPACING = 0.012,
    TRACK_GAIN = 0.15,
    TRACK_THRESHOLD = 0.25,
    TRACK_THRESHOLD_SPEED = 0.004,
    TRACK_JUMP_DV = 30,
    BOX_SLOP = 0.03,
    NARROW_FISH_HALF = 0.45,
    NARROW_PAD_SCALE = 0.08,
    NARROW_PAD_MIN = 0.05,
    NARROW_MARGIN_SCALE = 0.35,
    NARROW_MARGIN_MIN = 0.4,
    track = { y = nil, v = 0, t = 0 },
    lastDecision = 0,
    lastPress = 0,
    obstacleSignature = nil,
    lastMotion = 0,
    focusWarned = false,
}
BARNABY.LATENCY_NOMINAL = (BARNABY.LATENCY_MIN + BARNABY.LATENCY_MAX) * 0.5
BARNABY.sortByX = function(a, b)
    return a.x < b.x
end

local SWIMMER = {Ready = false, Busy = false, Patches = {}, NextScan = 0, Attempts = 0}
local STAMINA = {Ready = false, Busy = false, Applied = false, Patches = {}, Targets = nil, NextScan = 0, Attempts = 0, NextCheck = 0, MachineAt = 0, OnMachine = false, Resends = 1000000000}

local SQUIRM = {
    VK_LEFT = 0x41,
    VK_RIGHT = 0x44,
    HOLD = 0.02,
    MIN_GAP = 0.06,
    nextPressAt = 0,
    lastSide = nil,
    WARN_TEXT = "Squirm is preparing to attack you.",
    WARN_STATES = { ALERT = true, DESCENDING = true, STRIKE = true },
    WARN_RANGE = 35,
    WARN_POLL = 0.05,
    WARN_FIND = 1,
    WARN_SIZE = 28,
    warnModel = nil,
    warnFindAt = 0,
    warnPollAt = 0,
    warnOn = false,
    warnDrawing = nil,
    ALERT_DELAY = 1.5,
    alertAt = 0,
    warnState = nil,
    warnTenths = nil,
    warnTimerText = nil,
    warnShown = nil,
}

local ABILITY = {
    COOLDOWNS = {
        GoobMonster = 12,
        ScrapsMonster = 15,
        GigiMonster = 12,
        SproutMonster = 10,
        SquirmMonster = 8,
        VeeMonster = 10,
        AstroMonster = 15,
        TwistedDessa = 20,
        TwistedDioda = 10,
        BlueBobette = 6,
    },
    -- Experimental Twisted Bobette (BobetteWeeks DEFAULTS): snowball every 6 s, stomp every 8 s (week 3+), x1.5 at stage 3
    BOBETTE_MONSTER = "BlueBobette",
    BOBETTE_COOLDOWN = {Snowball = 6, Stomp = 8, Stage3Scale = 1.5},
    DESSA_MONSTER = "TwistedDessa",
    DIODA_MONSTER = "TwistedDioda",
    DIODA_TELLS = {"DiodaBeamAim", "DiodaDropRingOuter", "DiodaBurstRing", "DiodaSweepRing"},
    DESSA_CHARGE_SPEED = 35,
    SQUIRM_MONSTER = "SquirmMonster",
    DEBUFF_ABILITIES = {
        VeeMonster = { debuff = "Slow", source = "Slow_2", seen = {}, checkedAt = 0, firedAt = 0 },
        AstroMonster = { debuff = "Tired", source = "Tired_3", seen = {}, checkedAt = 0, firedAt = 0 },
    },
    SPROUT_MONSTER = "SproutMonster",
    SPROUT_TENDRIL = "SproutTendril",
    SPROUT_DELAY = 0.5,
    TEXT_SIZE = 20,
    POLL_INTERVAL = 0.05,
    READY_TEXT = "ABILITY",
    WINDUP_SOUND = "_RangedWindupSound",
    REARM_AFTER = 3,
    ICONS = {
        GoobMonster = 109923340631847,
        ScrapsMonster = 101393834079400,
        GigiMonster = 71211709548708,
        SproutMonster = 100944836911887,
        SquirmMonster = 121194601059231,
        VeeMonster = 136371163511611,
        AstroMonster = 93539580280523,
        TwistedDessa = 136725604298212,
        TwistedDioda = 79649518967241,
        BlueBobette = 72916537234115, -- ExperimentResearch HM-001-EX-01 icon (week 2 look: 100482020335962)
        DyleMonster = 124663838417904,
        GlistenMonster = 134527174295505,
    },
    METERS = {
        DyleMonster = {Bar = "DyleBarPercent", Every = 0.2, Hold = 1},
        GlistenMonster = {Gui = {"HumanoidRootPart", "RageGUI", "MaxFrame", "CurrentFrame"}, Done = "GlistenActivated", Plain = true, Calm = 50, Every = 0.2, Hold = 1},
    },
    METER_COLORS = {
        {0, 255, 182, 193}, {20, 255, 160, 170}, {40, 255, 130, 140}, {60, 255, 100, 110},
        {80, 255, 70, 80}, {90, 255, 40, 50}, {100, 255, 20, 30},
    },
    THUMB_URL = "https://thumbnails.roblox.com/v1/assets?returnPolicy=PlaceHolder&size=150x150&format=Png&isCircular=false&assetIds=",
    ICON_RETRY = 10,
    ICON_FOLDER = "DW/cacheIcons",
    LOADED_TIMEOUT = 20,
    MISSING_TEXT = "?",
    MISSING_SIZE = 44,
    downloadEnabled = false,
    loadedNotified = false,
    cacheStartedAt = 0,
    prompt = nil,
    PROMPT = {
        SIZE = Vector2.new(420, 204),
        TITLE = "Would you like to cache Twisted icons?",
        SUBTITLE = "May take some time.",
    },
    PNG_SIGNATURE = string.char(137, 80, 78, 71),
    SCAN_INTERVAL = 0.5,
    PANEL = {
        WIDTH = 260,
        HEIGHT = 72,
        GAP = 10,
        ICON = 58,
        PAD = 8,
        RIGHT = 24,
        TOP = 0.32,
        NAME_SIZE = 18,
        TIMER_SIZE = 26,
        NAME_Y = 10,
        TIMER_Y = 34,
    },
    entries = {},
    list = {},
    seen = {},
    seq = 0,
    scanAt = 0,
    dirty = false,
    panelShown = false,
    iconData = {},
    iconState = {},
    iconsReady = false,
    precacheAt = 0,
    PRECACHE_DELAY = 0.5,
}

local LABEL_LINES = 5
local LABEL_LINE_HEIGHT = 13
local LABEL_GAP = 18

local lineScratch = {}

local NO_RARITY_CATEGORIES = { Tapes = true, Special = true, Doors = true, Presents = true }

local COMPLETION_TTL = 0.5

local STRINGS = {
    OFFSET = 0xA0,
}

local NAME_RETRY_INTERVAL = 5

local MACHINE_TYPE_LABELS = {
    Original = "Bar",
    Circle = "Circle",
    Treadmill = "Treadmill",
    TreadmillTap = "Treadmill",
    MovementTreadmill = "Treadmill",
}

local PLAYERS = {
    entries = {},
    seen = {},
    TEXT_SIZE = 13,
    FOOT_DROP = 3.2,
    LABEL_GAP = 6,
    LOW_HEALTH = 1,
    PRUNE_INTERVAL = 2,
    WHITE = Color3.fromRGB(255, 255, 255),
    LOW = Color3.fromRGB(255, 120, 120),
    pruneAt = 0,
}

local FARM = {
    prompt = nil,
    banner = nil,
    acknowledged = false,
    active = false,
    PAUSE_KEY = 0x50,
    paused = false,
    pauseWanted = false,
    pauseDown = false,
    pausedAt = 0,
    TOGGLE_ID = "dw_farm_aggressive",
    SpeedMeter = {Every = 0.25, At = 0, Value = 0, TrimEvery = 1, TrimStep = 0.05},
    TrustScores = {
        Every = 0.4,
        At = 0,
        Max = 3,
        FullShow = 2,
        FallbackMultiplier = 1.2,
        Fallback = false,
        List = {
            {Key = "KM_SPEED_TRUST_SCORE", Name = "Speed", Speed = true},
            {Key = "KM_TELEPORT_TRUST_SCORE", Name = "Teleport"},
            {Key = "KM_FLY_TRUST_SCORE", Name = "Fly"},
        },
    },
    BANNER = {
        TITLE_SIZE = 40,
        BODY_SIZE = 30,
        STATUS_SIZE = 40,
        LINE_GAP = 8,
        STATUS_GAP = 18,
        LIMIT = 0.10,
        HOLD = 30,
        STARTUP = 15,
    },
    status = nil,
    armedAt = 0,
    forceOffUntil = 0,
    RESUME_MAX_AGE = 300,
    resumeWritten = false,
    resumePending = false,
    FORCE_OFF_WINDOW = 3,
    Debug = {Enabled = _G.DW_DEBUG == true, Forced = _G.DW_DEBUG == true, File = "DW/FarmDebug.txt", Slow = 0.04, Phase = nil, Status = nil, Gap = 0.5, Section = 0.05, SampleEvery = 0.25, SampleAt = 0, TravelEvery = 2, TravelAt = 0, JumpAt = 0, GoalAt = 0, MaxBytes = 2000000, KeepBytes = 1000000},
    RUN = {
        PASSIVE = { RazzleDazzleMonster = true, WaxwellMonster = true, ConnieMonster = true, RodgerMonster = true },
        ARRIVE = 3,
        ELEV_ARRIVE = 6,
        LOST = 14,
        STAND_Y = 3,
        E_KEY = 0x45,
        REPRESS = 3,
        DANGER = 55,
        LETHAL_PANIC = 14,
        DIVE_BUFFER = 8,
        CLOSE_RADIUS = 12,
        CLEAR_TIME = 0.4,
        clearSince = nil,
        SURFACE_BUFFER = 10,
        RAY_RECHECK = 5,
        FREEZE_EVERY = 0.1,
        PrimitiveOffset = 0x178,
        VelocityOffset = 0xE0,
        BodyOffset = 0x140,
        BodyLinkOffset = 0x68,
        BodyPositionOffset = 0x98,
        BodyVelocityOffset = 0xC,
        BodyRotationOffset = 0x74,
        BodySpinOffset = 0xB0,
        PartWritesAlways = true,
        PathDrift = 3,
        PathDriftSteps = 2,
        Stat = {Frames = 0, Time = 0, Capped = 0, Fallback = 0, Steered = 0, Wrote = 0},
        LandEvery = 0.3,
        LandLag = 0.15,
        StoreScanEvery = 0.5,
        LandGap = 1,
        LandOff = 2,
        LandPause = 10,
        LandStrikeMax = 3,
        PathKeep = 0.3,
        MovedByGame = 12,
        MovedByGameMax = 1500,
        WorldLimitXZ = 5000,
        WorldLimitY = 500,
        OriginGuard = 100,
        StallMemoryOff = 1.5,
        ElevatorShutHold = 8,
        GroundUp = 3,
        StepUp = 2.5,
        CoverBurnRadius = 6,
        DiveStuckTime = 0.8,
        DiveStuckGain = 3,
        DiveStuckSkip = 10,
        GroundDown = 30,
        GroundHops = 6,
        GroundEvery = 1.5,
        GroundKeep = 0.25,
        PushNear = 8,
        PushWindow = 4,
        PushLimit = 3,
        PushRest = 6,
        FallCatch = 4,
        SnapBack = 12,
        SinkMax = 2,
        HideSink = 0.5,
        SinkLevel = 1.5,
        FallDrop = 0.5,
        FallGiveUp = 1,
        FallPause = 5,
        SealKeep = 0.5,
        SealMove = 0.5,
        CameraRotationOffset = 0xC8,
        HookKinds = {item = true, capsule = true, rodger = true, event = true, door = true, quest = true, buy = true, jailbreak = true},
        MoveOffsets = {0x130, 0x36C},
        MoveCheck = {0x1C0, 0x39C},
        FakeWalkHold = 0.1,
        VelocityCheckEvery = 2,
        SoftStrikePause = 2,
        SoftStrikeMax = 6,
        SoftStrikeCool = 60,
        ATTR_EVERY = 0.08,
        RAY_DOWN = 50,
        RAY_HOPS = 6,
        rayWorks = false,
        rayCheckAt = 0,
        CHASER_DEFAULTS = { InstantRadius = 30, VisionRadius = 70, LineOfSight = 0.4 },
        SprintDefault = 25,
        SprintMultiplier = 1.32,
        SprintMultiplierMax = 1.42,
        SprintSpeed = 25,
        SprintReadEvery = 0.25,
        SprintReadAt = 0,
        DangerTwisted = {GoobMonster = true, ScrapsMonster = true},
        SpeedTrim = 0.85,
        TrimMin = 0.4,
        TrimMax = 1.3,
        TrimPhases = {tween = true, toElevator = true, research = true},
        AvoidMargin = 2.5,
        AvoidRange = 6,
        SteerLook = 10,
        SteerLean = 0.5,
        SteerHold = 1,
        ItemGuard = 12,
        SteerPush = 1.5,
        SteerDrift = 0.35,
        CollectDodge = 5,
        CollectDodgeGive = 0.3,
        CollectDodgeClose = 0.5,
        FrameTime = 0.016,
        CoverSkip = {Generators = true, Monsters = true, Items = true, Waypoints = true, TriggerZones = true, SpawnPoints = true, MonsterSpawnPoints = true, GeneratorSpawnPoints = true, ItemSpawnPoints = true, GeneratorSpawnPointsCache = true, HolidayPickups = true, Puddles = true, Sounds = true, TrickOrTreatDoors = true, Christmas26Presents = true},
        CoverBatch = 150,
        CoverBatchBudget = 0.006,
        CoverMappingFolder = "DW/Mappings",
        CoverMappingBundle = "DW/autofarmMappings.json",
        CoverMappingUrl = "https://raw.githubusercontent.com/VantaHacker/VantaH-Matcha/refs/heads/main/autofarmMappings.json",
        CoverMappingFormat = 2,
        CoverMappingMinVersion = 8,
        CoverMappingRetry = 60,
        CoverBakeChunk = 40,
        CoverBakeTryEvery = 0.2,
        CoverCustomDelay = 3,
        CoverBakeLoaded = 0.8,
        GalaCheckEvery = 0.25,
        GalaWatchTime = 30,
        CoverMargin = 1.05,
        CoverReach = 60,
        CoverNear = 4,
        CoverSafePass = 10,
        CoverGround = 2,
        CoverChecks = 6,
        CoverRescan = 0.3,
        CoverArrive = 0.6,
        CoverExit = 1.8,
        CoverAt = 0,
        CoverCell = 16,
        CoverMaxSize = 600,
        CoverMaxDistance = 100000,
        CoverStep = 0.3,
        CoverProbe = 6,
        CoverDirections = 16,
        CoverLevelBudget = 0.006,
        CoverPreloadBudget = 0.03,
        CoverLevelTolerance = 1,
        CoverMinParts = 20,
        CoverUpright = 0.97,
        CoverSkipNames = {CylinderCollider = true, WallFiller = true},
        HideMin = 0.55,
        HideHeights = {-1, 0, 0.3},
        HideFamily = 60,
        HideClasses = {Part = true, MeshPart = true, UnionOperation = true},
        ZoneRects = 24,
        ZoneSlack = 0.3,
        EscapeToward = 1,
        EscapeGain = 2,
        EscapeProgress = 0.5,
        HideToward = 0.3,
        CoverRootOffset = 2.85,
        CoverFloorRange = 6,
        ShapeOffset = 0x1A0,
        TransparencyOffset = 0x118,
        InvisibleNames = {NoClip = true, NoClip_Collider = true, Collider = true, HumanoidRootPart = true, RootPart = true},
        ShapeBlock = 1,
        ShapeCylinder = 2,
        ExposedWait = 8,
        WatcherEvery = 0.25,
        PanicGrace = 5,
        PanicGraceUntil = 0,
        ExitProbe = 1.5,
        CoverRetryEvery = 2,
        CoverRetryMax = 3,
        CoverSettleChecks = 2,
        CoverSettleEvery = 1,
        CoverWatchEvery = 3,
        CoverWatchTime = 90,
        CoverGrowth = 10,
        KillRadius = {BassieMonster = 4, BlottMonster = 4, BobetteMonster = 4, BlueBobette = 4, GourdyMonster = 4, ShellyMonster = 4, SproutMonster = 4, VeeMonster = 4, GoobMonster = 3.5, ScrapsMonster = 3.5, GigiMonster = 5, PebbleMonster = 6.5, DandyMonster = 8.5, DyleMonster = 8.5, SquirmMonster = 5, TwistedDessa = 10, TwistedDioda = 10},
        NO_RESEARCH = {TwistedDessa = true, TwistedDioda = true, BlueBobette = true}, -- BlueBobette research = HM-001-EX-01 capsules, not proximity
        KillDefault = 3.33,
        CoverDepth = 1.5,
        CampTime = 4,
        IchorlingCamp = 6,
        IchorlingEvery = 8,
        IchorlingNear = 20,
        IchorlingAway = 60,
        IchorlingClear = 6,
        GourdyWait = 20,
        GourdyCheckEvery = 0.5,
        CampClose = 8,
        BlockBuffer = 2,
        SightLift = 2,
        EscapeEvery = 1,
        EscapeAt = 0,
        EscapeBuffer = 10,
        GuardBuffer = 6,
        GuardWait = 20,
        SneakEvery = 0.5,
        CovertStep = 3,
        CovertRange = 90,
        SneakAt = 0,
        SneakBuffer = 4,
        CoverBuildPhases = {working = true, aim = true, pick = true, collect = true},
        HopReach = 30,
        HopGain = 6,
        HopDirect = 15,
        HIDE_MAX = 30,
        GAIN = 5.5,
        MAX_STEP = 40,
        TOL = 6,
        AIM_MAX = 2.5,
        SACRIFICE_TOUCH = 5,
        WANT_ITEMS = { Bandage = "farmHealItems", HealthKit = "farmHealItems", ExtraHeart = "farmHealItems", JumperCable = "farmExtractionItems" },
        SpecialMaxed = {"HalloweenCollectionMaxed", "ChristmasCollectionMaxed", "EasterCollectionMaxed"},
        SpecialMaxedEvery = 2,
        SpecialHold = 0.6,
        ApproachGap = 3,
        SpecialName = "Special Collectible",
        QuestFolders = {"UniqueLights", "FreeArea", "Ignore", "LoreRoom"},
        QuestSkip = {"Typewriter", "TV"},
        QuestBatch = 10,
        QuestEvery = 1,
        QuestRecheck = 2,
        QuestName = "Gourdy quest prop",
        DoorName = "Trick or Treat Door",
        TravelPhases = {pick = true, tween = true, collect = true, flask = true, pillow = true},
        MachineCover = 20,
        DoorHold = 1,
        HEAL_ORDER = { "HealthKit", "Bandage" },
        HEAL_AT = 1,
        HEALTHKIT_MIN_MAX = 2,
        PREFER_FOR = 30,
        KEEP_ITEMS = { extraheart = true, bandage = true, healthkit = true, jumpercable = true, valve = true, tape = true, instructions = true, extractionspeedcandy = true, bonbon = true, stopwatch = true, skillcheckcandy = true },
        MACHINE_ORDER = { "Instructions", "ExtractionSpeedCandy", "BonBon", "Stopwatch", "SkillCheckCandy" },
        STAMINA_ITEMS = { pop = true, popbottle = true },
        STAMINA_RAZZLE_RANGE = 60,
        staminaSprint = false,
        SPRINT_OFF_EVERY = 0.8,
        SHIFT_HOLD = 0.1,
        sprintOffAt = 0,
        CABLE_MAX_FILL = 0.67,
        USE_COOLDOWN = 1.5,
        KEY_HOLD = 0.12,
        itemKey = nil,
        COLLECT_ARRIVE = 2,
        COLLECT_Y = 2.3,
        COLLECT_RETRY = 1.5,
        COLLECT_TRIES = 3,
        COLLECT_GRACE = 3,
        RESEARCH_NEAR = { WaxwellMonster = 5, ConnieMonster = 8, GlistenMonster = 8 },
        RESEARCH_GRAB_ARRIVE = 6,
        RESEARCH_GRAB_WAIT = 10,
        RESEARCH_BLOT_ARRIVE = 1.5,
        RESEARCH_BLOT_WAIT = 8,
        RESEARCH_BLOT_INSET = 0.5,
        RESEARCH_SEEN_SCALE = 0.5,
        RESEARCH_TRAVEL_MAX = 30,
        RESEARCH_BLOT_ZONES = 10,
        RODGER_LINK = 10,
        RESEARCH_FACE_MAX = 50,
        RESEARCH_FACE_MIN = 10,
        RESEARCH_FACE_GAP = 3,
        RESEARCH_FACE_ARRIVE = 4,
        RESEARCH_FACE_REFRESH = 0.25,
        RESEARCH_RAZZLE_RAYS = 16,
        RESEARCH_RAZZLE_MARGIN = 2,
        RESEARCH_RAZZLE_BACK = 3,
        RESEARCH_RAZZLE_LEAST = 8,
        RESEARCH_RAZZLE_TRAVEL = 0.05,
        RESEARCH_RAZZLE_WALL = 100,
        RESEARCH_RAZZLE_CIRCLE = 3,
        RESEARCH_RAZZLE_STEP = 6,
        RESEARCH_RAZZLE_PATIENCE = 4,
        RESEARCH_RAZZLE_LEAVE = 8,
        RESEARCH_RAZZLE_NEAR = 15,
        RESEARCH_RAZZLE_WAIT = 14,
        BLOT_HAND_RANGE = 12,
        BLOT_HAND_MARGIN = 4,
        BLOT_HAND_RECHECK = 0.25,
        HandUp = {Cooldown = false, Returning = false, Searching = false},
        GalaMultiplier = 1.2,
        SPROUT_RANGE = 18,
        RODGER_ACTIVE_RANGE = 34,
        RODGER_RISE = 3,
        SPROUT_FLEE_MARGIN = 4,
        RollMargin = 8,
        PuddleMargin = 0.5,
        PuddleFinal = 16,
        PuddleRefresh = 0.25,
        SPROUT_RECHECK = 0.2,
        sproutAt = 0,
        sprouts = {},
        FLOOR_UP = 8,
        FLOOR_DOWN = 40,
        SURFACE_TOLERANCE = 6,
        FACE_FLOOR_TOLERANCE = 4,
        AT_MACHINE = 6,
        hipOffset = 3,
        PASSIVE_RANGE = { RodgerMonster = 40 },
        IGNORE_BODY = { BlottMonster = true },
        researched = {},
        researchMap = nil,
        research = nil,
        BUY_ORDER = { "Valve", "ExtraHeart", "HealthKit", "Bandage", "JumperCable" },
        BUY_SETTING = { Valve = "farmExtractionItems", ExtraHeart = "farmHealItems", HealthKit = "farmHealItems", Bandage = "farmHealItems", JumperCable = "farmExtractionItems" },
        PRICES = { Valve = 150, ExtraHeart = 200, HealthKit = 100, Bandage = 60, JumperCable = 65 },
        BUY_ARRIVE = 4,
        bought = {},
        buyTapes = 0,
        BUY_RANGE = 45,
        roomUntil = 0,
        targetKind = "machine",
        collect = nil,
        collectTries = 0,
        useAt = 0,
        skip = {},
        skipMap = nil,
        capsuleNames = {},
        dead = false,
        skipped = false,
        DeathTeleportEvery = 5,
        BUTTON_WAIT = 1.5,
        sacrificeY = 0,
        phase = "idle",
        at = 0,
        current = nil,
        goalPos = nil,
        goalY = 0,
        startY = 0,
        travelStart = nil,
        hideUntil = 0,
        leaveAt = 0,
        rmbDown = false,
        W_KEY = 0x57,
        noCollide = false,
        deathClick = {stage = 0, at = 0},
        readyClick = {stage = 0, at = 0},
        voteClick = {stage = 0, at = 0},
        readyClicked = false,
        readyWidth = 0,
        readySteady = 0,
        READY_STEADY = 0.8,
        CARD_STEADY = 0.8,
        HIDE_RETARGET = 1,
        hideGoal = nil,
        hideGoalAt = 0,
        hideGoalRadius = 0,
        hideGoalLabel = "",
        elevatorHold = "armed",
        voteClicked = false,
        voteSignature = 0,
        voteSteady = 0,
        startLabel = nil,
    },
    LOBBY = {
        THRESHOLD = 0.38,
        ARRIVE = 5,
        STALL_SAMPLE = 1.2,
        STALL_DIST = 2,
        TIMEOUT = 5,
        RESET_WAIT = 7,
        ENTER_TIMEOUT = 10,
        INSIDE_TIMEOUT = 60,
        CLICK_HOLD = 0.32,
        POLL = 1,
        VK = { W = 0x57, A = 0x41, S = 0x53, D = 0x44, ESC = 0x1B, R = 0x52, ENTER = 0x0D },
        SHIFT = 0xA0,
        SPRINT_PROBE = 0.6,
        SPRINT_RETAP = 2,
        sprintMode = nil,
        sprintStage = 0,
        sprintAt = 0,
        sprintNextAt = 0,
        ROUTES = {
            Gardenview = {
                Start = "Hub",
                Wait = "Hub",
                Ring = {"Hub", "NE", "Right", "SE", "Center", "SW", "Left", "NW"},
                Gates = {"Right", "Left", "Center"},
                GateOf = {Right = "RightGate", Left = "LeftGate", Center = "CenterGate"},
                Nodes = {
                    Hub = Vector3.new(14.6, 23.5, -44.2),
                    NE = Vector3.new(53.9, 23.5, -57.7),
                    Right = Vector3.new(71.3, 23.5, -91.2),
                    SE = Vector3.new(56.1, 23.5, -131.5),
                    Center = Vector3.new(16.5, 23.5, -149.3),
                    SW = Vector3.new(-27.3, 23.5, -131.9),
                    Left = Vector3.new(-43.1, 23.5, -88.9),
                    NW = Vector3.new(-24.6, 23.5, -57.0),
                },
            },
            Labs = {
                Start = "Hall",
                Wait = "Fork",
                Links = {{"Hall", "Corner"}, {"Corner", "Bend"}, {"Bend", "Door"}, {"Door", "Stairs"}, {"Stairs", "Fork"}, {"Fork", "North"}, {"Fork", "East"}, {"Fork", "South"}},
                Gates = {"North", "East", "South"},
                GateOf = {North = "North", East = "East", South = "South"},
                Labs = true,
                GateCache = {},
                Spawns = {
                    North = Vector3.new(181.3, -0.6, 40.3),
                    East = Vector3.new(229.9, -0.6, 7.7),
                    South = Vector3.new(186.3, -0.6, -28.9),
                },
                Nodes = {
                    Hall = Vector3.new(12.7, 21.2, 56.1),
                    Corner = Vector3.new(70.5, 21.2, 56.2),
                    Bend = Vector3.new(71.5, 21.2, 66.9),
                    Door = Vector3.new(102.3, 21.1, 63.3),
                    Stairs = Vector3.new(99.5, -0.6, 4.9),
                    Fork = Vector3.new(182.9, -0.6, 4.7),
                    North = Vector3.new(182.9, -0.6, 4.7),
                    East = Vector3.new(182.9, -0.6, 4.7),
                    South = Vector3.new(182.9, -0.6, 4.7),
                },
            },
        },
        route = nil,
        phase = "idle",
        atNode = "Hub",
        target = nil,
        path = nil,
        legIndex = 1,
        at = 0,
        resetStage = 1,
        lastPos = nil,
        lastCheck = 0,
        stallUntil = 0,
        stallFrom = nil,
        stallTick = -1,
        leaveClick = {stage = 0, at = 0},
    },
    PROMPT = {
        SIZE = Vector2.new(640, 296),
        TITLE = "WARNING",
        BODY = {
            "Auto-farm is still in early access, so it may not be 100% ideal.",
            "This was stress-tested on my alt for 7 days and didn't cause any harm.",
            "DEVS CAN BE UNPREDICTABLE WITH THEIR UPDATES, SO STAY CAREFUL!",
            "Tested on version ALPHA 0.28.3.",
            "",
            "Unsafe LuaU and Raycast (at least 1500 ms) are recommended for the best results.",
        },
        CHECK_LABEL = "I understand everything written above. Remember my choice.",
    },
}

FARM.GUI = {positionOffset = 0xF4}
FARM.CURSOR = {Map = nil, At = -math.huge, Viewport = nil, Busy = false, Failures = 0, RetryAt = 0, GuiScale = nil}

FARM.UNSAFE = { interval = 3, checkedAt = -math.huge, probing = false, enabled = false }

FARM.MASTERY = {
    VISIBLE = 0x595,
    TEXT = 0xBA0,
    STATE = 0x560,
    QUESTS = {
        { "ActiveAbilityActivate", "ability", "Active Ability", "Use Active Ability %s times" },
        { "PassiveAbilityActivate", "passive", "Passive Ability", "Activate Passive Ability %s times" },
        { "TravelDistance", true, "^Travel %d+ Meters", "Travel %s Meters" },
        { "PickUpCapsule", true, "Research Capsules", "Pick up %s Research Capsules" },
        { "PickUpItem", true, "^Pick up %d+ Items", "Pick up %s Items" },
        { "UseItem", true, "^Use %d+ Items", "Use %s Items" },
        { "UseItemSpecific", true, "^Use %d+ ", "Use %s specific items" },
        { "SurviveFloorWithParty", false, "other Players", "Survive %s Floors with a party" },
        { "SurviveFloorWithToon", false, "Floors with .+ in your round", "Survive %s Floors with a toon" },
        { "SurviveFloor", true, "^Survive %d+ Floors", "Survive %s Floors" },
        { "CompleteDuoGenerator", false, "Duo Machines", "Complete %s Duo Machines" },
        { "CompleteFloorWithTrinket", false, "equipped", "Complete Floor %s with a trinket" },
        { "CompleteGenerator", true, "Machines", "Finish %s Machines" },
        { "ReachFloor", true, "^Reach Floor", "Reach Floor %s" },
        { "BuyDandyStoreItem", true, "Elevator Shop", "Buy %s items from Dandy's Shop" },
        { "CollectResearch", true, "Twisted Research", "Collect %s%% Twisted Research" },
        { "EncounterMonster", true, "^Encounter", "Encounter %s Twisteds" },
        { "BlackOut", true, "Blackouts", "Experience %s Blackouts" },
        { "IchorSpill", true, "Ichor Spills", "Experience %s Ichor Spills" },
        { "EatBookshelfOnCooldown", false, "Bookshelves", "Eat from %s Bookshelves" },
        { "IcedOver", false, "Iced", "Get Iced Over %s times" },
    },
    SPECIFIC = { Cocoa = "BonBon", Waxwell = "Instructions" },
    PASSIVE = { Eggson = "machines", Poppy = "damage", Looey = "damage" },
    PASSIVE_DOABLE = { machines = true, damage = true },
    RUN_POLL = 2,
    TRAVEL_SPEED = 50,
    runAt = 0,
    runState = nil,
    running = false,
    done = false,
    stop = false,
}

FARM.MASTERY.AUTO = {}
FARM.MASTERY.LABELS = {}
for _, quest in ipairs(FARM.MASTERY.QUESTS) do
    FARM.MASTERY.AUTO[quest[1]] = quest[2]
    FARM.MASTERY.LABELS[quest[1]] = quest[4]
end

FARM.TREADMILL_RECOVER = 30
FARM.MachineOrder = {"Box", "Treadmill", "Circle", "Barnaby"}
FARM.MachineKinds = {Original = "Box", Circle = "Circle", Treadmill = "Treadmill", TreadmillTap = "Treadmill", MovementTreadmill = "Treadmill", Barnaby = "Barnaby"}

FARM.TWISTED = {}
FARM.TWISTED_PRUNE = 0
FARM.RESEARCH = {}

FARM.whitelist = {}

local TOON = {KEY = 0x46, POLL = 0.25, RETRY = 10, SECOND_PRESS = 0.4, CONFIRM = 3, nextAt = 0, usedFloor = {}}

TOON.RULES = {
    Vee = {},
    Gourdy = {},
    Tisha = {},
    Connie = {},
    Astro = {},
    Flyte = {},
    Coal = {},
    Toodles = {machine = true},
    Gigi = {offMachine = true, freeSlot = true},
    Flutter = {offMachine = true},
    Cocoa = {offMachine = true},
    Rudie = {offMachine = true},
    Waxwell = {offMachine = true},
    Brightney = {blackout = true},
    Pebble = {offMachine = true, perFloor = true},
    Bobette = {offMachine = true, perFloor = true},
    Blott = {offMachine = true, perFloor = true, tapes = true},
    Teagan = {perFloor = true, tapes = true, hurt = true},
    Bassie = {perFloor = true, presses = 2, instant = true},
    Soulvester = {solo = true, unguarded = true, minHealth = 2},
    Squirm = {channel = true},
}
TOON.RULES.Blot = TOON.RULES.Blott

TOON.UNSUPPORTED = {Shelly = true, Sprout = true, Goob = true, Glisten = true, Cosmo = true, Scraps = true, Brusha = true, Ginger = true}

TOON.CHANNEL = {MaxFill = 0.6, Start = 1.5, Timeout = 6, Retry = 10, Drift = 4, SkipKinds = {Treadmill = true, Barnaby = true}}

local HYBRID = {Sprint = nil, SprintAt = 0, SprintEvery = 1, SprintSeq = 0, Busy = {}, Timeout = 10, CheckEvery = 60, CheckAt = 0, Checked = false, Checking = false}

local REPORT = {FILE = "DW/session.json", STALE = 1800, BEAT = 15, POLL = 1, WAIT_MAX = 45, queue = {}, queuedAt = 0, COLOR = 3907299, DEATH_COLOR = 16724787, LIMIT_COLOR = 15844367, EMOJI ={Ichor = "<:Ichor:1537419766216794202>", Research = "<:Research:1537425747042639962>", Items = "<:Items:1537454153415008316>", Twisteds = "<:Twisteds:1575567051588771890>", Character = "<:Character:1573051516099502301>", Ambrosia = "<:Ambrosia:1573011400639516732>", Mastery = "<:Mastery:1537206041085747331>"}, nextAt = 0, beatAt = 0}

local RENDER = {Offset = 0x190, CheckOffset = 0x1D8, Applied = false, Wanted = false, NextAt = 0}
RENDER.Clear = {Global = 0x8656E40, VisualEngine = 0x6D6CD48, Holder = 0xBC0, Color = 0x1AC, Saved = nil}

local UI_REFRESH_INTERVAL = 0.1
local lastUiRefresh = 0

local UI = {
    Frame = 0,
    Found = {},
    FoundFrame = {},
    FoundHold = {},
    Roster = {At = 0, Names = {}, Models = {}},
    MapAt = 0,
    PlayerMapAt = 0,
    PlayerMissAt = 0,
    SkillIdleAt = 0,
    SkillBusy = false,
    InfoCache = {},
    Binds = {},
    GetValue = function(id)
        local Option = VantaUI.Options[id]
        return Option and Option.Value
    end,
    SetValue = function(id, value)
        local Option = VantaUI.Options[id]
        if Option then Option:Set(value) end
    end,
}

UI.ValueKinds = {BoolValue = "byte", IntValue = "int64", NumberValue = "double"}

function UI.read(holder)
    if not holder then return nil end
    local Kind = UI.ValueKinds[holder.ClassName]
    if Kind and VantaUI.MemoryAccess() then
        local ok, value = pcall(memory_read, Kind, tonumber(holder.Address) + GOLDEN.Offsets.ValueField)
        if ok and type(value) == "number" then
            if Kind == "byte" then return value ~= 0 end
            return value
        end
    end
    return holder.Value
end

function UI.bool(holder)
    if not holder then return nil end
    if VantaUI.MemoryAccess() then
        local ok, value = pcall(memory_read, "byte", tonumber(holder.Address) + GOLDEN.Offsets.ValueField)
        if ok and (value == 0 or value == 1) then return value == 1 end
    end
    local ok, value = pcall(function() return holder.Value end)
    if ok and type(value) == "boolean" then return value end
    return nil
end

UI.StatNames = {StopInteracting = true, RewardAmount = true, CurrentAmount = true, RequiredAmount = true, ForceStop = true, SkillCheck = true, ActivePlayer = true, ActivePlayer2 = true, ActivePlayer3 = true, ActivePlayer4 = true, Connie = true}

function UI.completed(stats)
    if not stats then return nil end
    local found = stats:FindFirstChild("Completed")
    if found then return found end
    local pick
    for _, child in ipairs(stats:GetChildren()) do
        if not UI.StatNames[child.Name] then
            if pick then return nil end
            pick = child
        end
    end
    return pick
end

function UI.fill(current, required)
    return type(current) == "number" and type(required) == "number" and required >= 1 and required < 1e6 and current >= 0 and current <= required * 2
end


function UI.find(key, resolve)
    local Found = UI.Found[key]
    if Found and UI.FoundFrame[key] == UI.Frame then return Found end
    local now = tick()
    local Hold = UI.FoundHold[key]
    if Found and Hold and now < Hold.Until and FARM.instanceLive and FARM.instanceLive(Hold, "Node") then
        UI.FoundFrame[key] = UI.Frame
        return Found
    end
    if Found and (not FARM.instanceLive or FARM.instanceLive({Node = Found}, "Node")) and Found.Parent then
        UI.FoundFrame[key] = UI.Frame
        UI.FoundHold[key] = {Node = Found, Until = now + 0.25}
        return Found
    end
    Found = resolve()
    UI.Found[key] = Found
    UI.FoundFrame[key] = Found and UI.Frame or nil
    return Found
end

function UI.info()
    return UI.find("Info", function() return Workspace:FindFirstChild("Info") end)
end

function UI.infoValue(name, ttl)
    local now = tick()
    local Cache = UI.InfoCache[name]
    if Cache and now < Cache.At then return Cache.Value end
    local info = UI.info()
    local holder = info and UI.find("Info." .. name, function() return info:FindFirstChild(name) end)
    local ok, value = pcall(UI.read, holder)
    value = ok and value or nil
    UI.InfoCache[name] = {At = now + ttl, Value = value}
    return value
end

function UI.folder(path)
    pcall(function()
        local current = nil
        for part in path:gmatch("[^/]+") do
            current = current and (current .. "/" .. part) or part
            if not isfolder(current) then makefolder(current) end
        end
    end)
end

function UI.clock()
    local ok, value = pcall(os.time)
    return (ok and type(value) == "number") and value or math.floor(tick())
end

function UI.elevators()
    return UI.find("Elevators", function() return Workspace:FindFirstChild("Elevators") end)
end

function UI.playerGui()
    return UI.find("PlayerGui", function() return LocalPlayer:FindFirstChild("PlayerGui") end)
end

function UI.map()
    if UI.MapNow and UI.MapFrame == UI.Frame then return UI.MapNow end
    UI.MapFrame = UI.Frame
    local now = tick()
    local Map = UI.MapNow
    if Map and now < UI.MapAt and (not FARM.instanceLive or FARM.instanceLive(UI, "MapNow")) and Map.Parent then return Map end
    local room = Workspace:FindFirstChild("CurrentRoom")
    UI.MapNow = room and room:GetChildren()[1]
    UI.MapAt = now + 0.5
    return UI.MapNow
end

UI.Sprout = {At = 0, Key = nil, Area = nil, Count = 0, List = {}}

function UI.sproutTendrils(map)
    local S = UI.Sprout
    local now = tick()
    local key = map and tostring(map.Address)
    if key == S.Key and now < S.At then return S.List end
    S.At = now + 0.2
    if key ~= S.Key then
        S.Key, S.Area, S.Count, S.List = key, map and map:FindFirstChild("FreeArea"), 0, {}
    end
    local Alive = {}
    local Known = {}
    for _, Tendril in ipairs(S.List) do
        if Tendril.Parent then
            Alive[#Alive + 1] = Tendril
            Known[tostring(Tendril.Address)] = true
        end
    end
    local function take(Child)
        if Child and Child.Name == "SproutTendril" and not Known[tostring(Child.Address)] then
            Known[tostring(Child.Address)] = true
            Alive[#Alive + 1] = Child
        end
    end
    if S.Area then
        local Kids = S.Area:GetChildren()
        local count = #Kids
        local from = count > S.Count and S.Count + 1 or math.max(count - 1, 1)
        for index = from, count do take(Kids[index]) end
        S.Count = count
    end
    take(map and map:FindFirstChild("SproutTendril"))
    S.List = Alive
    return Alive
end

function UI.roster()
    local Roster = UI.Roster
    local now = tick()
    if now < Roster.At then
        if Roster.CheckFrame ~= UI.Frame and FARM.instanceLive and FARM.liveCheckReady and FARM.liveCheckReady() then
            Roster.CheckFrame = UI.Frame
            local Alive, dropped = {}, false
            for i, Model in ipairs(Roster.Models) do
                local Holder = Roster.Holders[i]
                if Holder and FARM.instanceLive(Holder, "Model") then table.insert(Alive, Model) else dropped = true end
            end
            if dropped then Roster.At = 0 return UI.roster() end
        end
        return Roster
    end
    Roster.At = now + 0.5
    local map = UI.map()
    local folder = map and map:FindFirstChild("Monsters")
    Roster.Models = FARM.monsterList(folder)
    Roster.Names, Roster.Holders, Roster.CheckFrame = {}, {}, UI.Frame
    for i, Model in ipairs(Roster.Models) do
        Roster.Names[Model.Name] = true
        Roster.Holders[i] = {Model = Model}
    end
    return Roster
end

function UI.me()
    if UI.MeFrame == UI.Frame then return UI.Me end
    UI.MeFrame = UI.Frame
    local char = LocalPlayer.Character
    if not char then
        UI.Me = nil
        return nil
    end
    local address = char.Address
    if not (UI.Me and UI.Me.Address == address) then UI.Me = {Address = address, Char = char, Parts = {}, PartFrame = {}, Stats = {}} end
    return UI.Me
end

function UI.myPart(name)
    local Me = UI.me()
    if not Me then return nil end
    local Part = Me.Parts[name]
    if Part and Me.PartFrame[name] == UI.Frame then return Part end
    if Part and Part.Parent then
        Me.PartFrame[name] = UI.Frame
        return Part
    end
    Part = Me.Char:FindFirstChild(name)
    Me.Parts[name] = Part
    Me.PartFrame[name] = Part and UI.Frame or nil
    return Part
end

function UI.myStat(name)
    local Me = UI.me()
    local Stats = Me and UI.myPart("Stats")
    if not Stats then return nil end
    local Stat = Me.Stats[name]
    if Stat and Stat.Parent then return Stat end
    Stat = Stats:FindFirstChild(name)
    Me.Stats[name] = Stat
    return Stat
end

function UI.playerAt(address)
    local now = tick()
    local Map = UI.PlayerMap
    if not Map or now >= UI.PlayerMapAt or (Map[address] == nil and now >= UI.PlayerMissAt) then
        Map = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            local char = plr.Character
            if char then Map[tonumber(char.Address)] = plr.Name end
        end
        UI.PlayerMap = Map
        UI.PlayerMapAt = now + 1
        UI.PlayerMissAt = now + 0.25
    end
    return Map[address]
end

function UI.valuePlayer(holder)
    if not holder then return nil end
    local ok, target = false, nil
    if VantaUI.MemoryAccess() then ok, target = pcall(memory_read, "uintptr_t", tonumber(holder.Address) + GOLDEN.Offsets.ValueField) end
    if ok and type(target) == "number" then
        if target <= 4096 then return nil end
        return UI.playerAt(target)
    end
    local okValue, Value = pcall(function() return holder.Value end)
    if not (okValue and Value and Value.ClassName == "Model") then return nil end
    local address = tonumber(Value.Address)
    for _, plr in ipairs(Players:GetPlayers()) do
        local char = plr.Character
        if char and (tonumber(char.Address) == address or char.Name == Value.Name) then return plr.Name end
    end
    return nil
end

function UI.dialog(title, subtitle, heading, size, onClose)
    local camera = Workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
    local position = Vector2.new(math.floor(viewport.X / 2 - size.X / 2), math.floor(viewport.Y / 2 - size.Y / 2))
    local Dialog = VantaUI:CreateWindow({Title = title, SubTitle = subtitle, Size = size, Position = position, MenuKey = false, Sidebar = false, StayOpen = true, Resizable = false, Layer = 40, OnClose = onClose})
    return Dialog, Dialog:AddTab(title):AddSection(heading, "Full")
end

local function gameTyping()
    local ok, typing = pcall(function()
        return VantaUI.GameTyping and VantaUI.GameTyping()
    end)
    return ok and typing == true
end

local function robloxFocused()
    if type(isrbxactive) ~= "function" then
        return true
    end

    local ok, active = pcall(isrbxactive)
    return not ok or active ~= false
end

function KEYS.allowed()
    return robloxFocused() and not VantaUI.Blocked and not gameTyping()
end

function KEYS.set(code, down)
    local Held = KEYS.Held
    if down then
        if Held[code] then return true end
        if not KEYS.allowed() then return false end
        Held[code] = true
        pcall(keypress, code)
        return true
    end
    KEYS.Timed[code] = nil
    if Held[code] then
        Held[code] = nil
        pcall(keyrelease, code)
    end
    return false
end

function KEYS.tap(code)
    if not KEYS.allowed() then return false end
    pcall(keypress, code)
    pcall(keyrelease, code)
    return true
end

function KEYS.hold(code, seconds)
    KEYS.set(code, false)
    if not KEYS.set(code, true) then return false end
    KEYS.Timed[code] = tick() + seconds
    return true
end

function KEYS.update(now)
    for code, at in pairs(KEYS.Timed) do
        if now >= at then KEYS.set(code, false) end
    end
end

function KEYS.releaseAll()
    for code in pairs(KEYS.Held) do KEYS.set(code, false) end
end

function KEYS.mouse(action, ...)
    if not (robloxFocused() and not VantaUI.Blocked) then return false end
    pcall(action, ...)
    return true
end

function HYBRID.blocked()
    return FARM.Recover ~= nil and FARM.Recover.NoHybrid == true
end

function HYBRID.on()
    return SETTINGS.hybridMode == true and PLACE_MODE == "main" and not HYBRID.blocked()
end

function HYBRID.remote(name)
    local Events = game:GetService("ReplicatedStorage"):FindFirstChild("Events")
    return Events and Events:FindFirstChild(name)
end

function HYBRID.character()
    local Folder = workspace:FindFirstChild("InGamePlayers")
    return Folder and Folder:FindFirstChild(LocalPlayer.Name)
end

function HYBRID.fire(Remote, ...)
    if not Remote or HYBRID.blocked() then return false end
    local Arguments = table.pack(...)
    local ok, result = pcall(function() return Remote:FireServer(table.unpack(Arguments, 1, Arguments.n)) end)
    return ok and result ~= false
end

function HYBRID.invoke(name, ...)
    if HYBRID.blocked() then return false end
    local started = HYBRID.Busy[name]
    if started and tick() - started < HYBRID.Timeout then return false end
    local Remote = HYBRID.remote(name)
    if not Remote then return false end
    HYBRID.Busy[name] = tick()
    local Arguments = table.pack(...)
    task.spawn(function()
        pcall(function() Remote:InvokeServer(table.unpack(Arguments, 1, Arguments.n)) end)
        HYBRID.Busy[name] = nil
    end)
    return true
end

function HYBRID.ready()
    return HYBRID.fire(HYBRID.remote("ReadyUpEvent"), "ReadyUp")
end

function HYBRID.sprint(now, want)
    if HYBRID.Sprint == want and now < HYBRID.SprintAt then return true end
    HYBRID.SprintAt = now + HYBRID.SprintEvery
    if HYBRID.Sprint == want and FARM.isSprinting() == want then return true end
    HYBRID.Sprint = want
    return HYBRID.fire(HYBRID.remote("SprintEvent"), want, HYBRID.sprintSeq())
end

function HYBRID.sprintSeq()
    local ok, on = pcall(function()
        local Info = workspace:FindFirstChild("Info")
        local off = Info and Info:GetAttribute("SnappyOff")
        if type(off) == "string" then
            for word in string.gmatch(off, "[^,%s]+") do
                if word == "Sprint" or word == "All" then return false end
            end
        end
        return LocalPlayer:GetAttribute("SnappySprint") ~= false
    end)
    if not (ok and on) then return nil end
    local char = HYBRID.character()
    local okAck, ack = pcall(function() return char and char:GetAttribute("SprintAckSeq") end)
    ack = okAck and type(ack) == "number" and ack or 0
    HYBRID.SprintSeq = math.max(HYBRID.SprintSeq, ack) + 1
    return HYBRID.SprintSeq
end

function HYBRID.item(slot)
    local char = HYBRID.character()
    local Inventory = char and char:FindFirstChild("Inventory")
    local Slot = Inventory and Inventory:FindFirstChild("Slot" .. slot)
    if not Slot then return false end
    return HYBRID.invoke("ItemEvent", char, Slot)
end

function HYBRID.ability()
    local char = HYBRID.character()
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    return HYBRID.invoke("AbilityEvent", char, root.CFrame, nil, nil)
end

function HYBRID.vote(name)
    local Info = workspace:FindFirstChild("Info")
    local Folder = Info and Info:FindFirstChild("CardVote")
    local Card = Folder and Folder:FindFirstChild(name)
    if not Card then return false end
    return HYBRID.fire(HYBRID.remote("CardVoteEvent"), Card)
end

function HYBRID.struggle(side)
    return HYBRID.fire(HYBRID.remote("TwistedSquirmGrab"), "Struggle", side)
end

function HYBRID.available()
    if type(ishybridenabled) == "function" then
        local ok, enabled = pcall(ishybridenabled)
        if ok and type(enabled) == "boolean" then return enabled end
    end
    local Remote = HYBRID.remote("GetKeybinds")
    if not Remote then return true end
    local ok, result = pcall(function() return Remote:InvokeServer() end)
    return not (ok and result == false)
end

function HYBRID.update(now)
    if UI.HybridBack then UI.HybridBack:SetHidden(not (FARM.Recover and FARM.Recover.NoHybrid)) end
    if not SETTINGS.hybridMode then HYBRID.Checked = false return end
    if HYBRID.Checking or (HYBRID.Checked and now < HYBRID.CheckAt) then return end
    HYBRID.Checking, HYBRID.Checked, HYBRID.CheckAt = true, true, now + HYBRID.CheckEvery
    task.spawn(function()
        local available = HYBRID.available()
        HYBRID.Checking = false
        if available or not SETTINGS.hybridMode then return end
        SETTINGS.hybridMode, HYBRID.Checked = false, false
        pcall(UI.SetValue, "dw_farm_hybrid", false)
        VantaUI:Notify("Hybrid Mode support", "Hybrid mode is off in Matcha.", 6)
    end)
end

function HYBRID.leave(Machine)
    local Stats = Machine.model and Machine.model:FindFirstChild("Stats")
    return HYBRID.fire(Stats and Stats:FindFirstChild("StopInteracting"), "Stop")
end

local function getIdentity(instance)
    if instance.Address then
        return tostring(instance.Address)
    end

    return instance:GetFullName()
end

local function isVector3(value)
    return typeof and typeof(value) == "Vector3"
end

local function isCFrame(value)
    return typeof and typeof(value) == "CFrame"
end

local function safeSet(object, property, value)
    pcall(function()
        object[property] = value
    end)
end

local function makeDrawing(kind, color)
    local object = Drawing.new(kind)
    safeSet(object, "Color", color)
    safeSet(object, "Visible", false)
    safeSet(object, "ZIndex", 50)
    return object
end

local function makeText(size, color, center)
    local text = makeDrawing("Text", color or Color3.fromRGB(255, 255, 255))
    if center ~= false then safeSet(text, "Center", true) end
    safeSet(text, "Outline", true)
    safeSet(text, "Font", Drawing.Fonts.SystemBold)
    safeSet(text, "Size", size)
    safeSet(text, "FontSize", size)
    return text
end

function STRINGS.clean(text)
    if type(text) ~= "string" then
        return nil
    end
    text = text:match("^%s*(.-)%s*$")
    if #text > 0 and #text < 64 and text:match("^[%w%s'%-%.]+$") then
        return text
    end
    return nil
end

function STRINGS.memory(address)
    local ok, text = pcall(function()
        if memory_read("int", address + 24) > 15 then
            return memory_read("string", memory_read("uintptr_t", address))
        end
        return memory_read("string", address)
    end)
    return ok and type(text) == "string" and text or nil
end

function STRINGS.read(instance)
    if not instance then
        return ""
    end

    if VantaUI.MemoryAccess() then
        local ok, address = pcall(function()
            return tonumber(instance.Address)
        end)
        local text = ok and address and address > 4096 and STRINGS.clean(STRINGS.memory(address + STRINGS.OFFSET))
        if text then
            return text
        end
    end

    local ok, value = pcall(function()
        return instance.Value
    end)
    return (ok and type(value) == "string") and value or ""
end

local function saveConfig()
    if type(writefile) ~= "function" then
        return
    end

    UI.folder(CONFIG_FOLDER)
    pcall(function()
        local data = { colors = {} }

        for _, key in ipairs(SAVED_KEYS) do
            data[key] = SETTINGS[key]
        end

        for _, key in ipairs(SAVED_COLORS) do
            local color = COLORS[key]
            data.colors[key] = { r = color.R, g = color.G, b = color.B }
        end

        writefile(CONFIG_PATH, HttpService:JSONEncode(data))
    end)
end

local function loadConfig()
    if RESET_TO_DEFAULT_SETTINGS then
        if type(delfile) == "function" and type(isfile) == "function" then
            pcall(function()
                if isfile(CONFIG_PATH) then
                    delfile(CONFIG_PATH)
                end
            end)
        end
        return
    end

    if type(readfile) ~= "function" or type(isfile) ~= "function" then
        return
    end

    pcall(function()
        if not isfile(CONFIG_PATH) then
            return
        end

        local data = HttpService:JSONDecode(readfile(CONFIG_PATH))
        if type(data) ~= "table" then
            return
        end

        for _, key in ipairs(SAVED_KEYS) do
            local value = data[key]
            if type(value) == type(SETTINGS[key]) then
                SETTINGS[key] = value
            end
        end

        if type(data.colors) == "table" then
            for _, key in ipairs(SAVED_COLORS) do
                local color = data.colors[key]
                if type(color) == "table"
                    and type(color.r) == "number"
                    and type(color.g) == "number"
                    and type(color.b) == "number" then
                    COLORS[key] = Color3.new(color.r, color.g, color.b)
                end
            end
        end
    end)
end

loadConfig()
if not SETTINGS.autoRemapForced then
    SETTINGS.autoRemap = true
    SETTINGS.autoRemapForced = true
end
if not SETTINGS.watchdogFreezeMoved then
    if SETTINGS.watchdogFreezeSeconds == 60 then SETTINGS.watchdogFreezeSeconds = 20 end
    SETTINGS.watchdogFreezeMoved = true
end

if _G.BetaFeatures == true and not SETTINGS.betaFeatures then
    SETTINGS.betaFeatures = true
    saveConfig()
end

local function syncConfigSnapshot()
    local changed = false

    for _, key in ipairs(SAVED_KEYS) do
        local value = SETTINGS[key]
        if configSnapshot[key] ~= value then
            configSnapshot[key] = value
            changed = true
        end
    end

    for _, key in ipairs(SAVED_COLORS) do
        local color = COLORS[key]
        local stored = configSnapshot.colors[key]
        if not stored
            or math.abs(stored.R - color.R) > 0.0005
            or math.abs(stored.G - color.G) > 0.0005
            or math.abs(stored.B - color.B) > 0.0005 then
            configSnapshot.colors[key] = { R = color.R, G = color.G, B = color.B }
            changed = true
        end
    end

    return changed
end

local function autoSaveConfig()
    if configSnapshot == nil then
        configSnapshot = { colors = {} }
        syncConfigSnapshot()
        return
    end

    if syncConfigSnapshot() then
        configDirtyAt = tick()
    elseif configDirtyAt > 0 and tick() - configDirtyAt >= SAVE_DEBOUNCE then
        configDirtyAt = 0
        saveConfig()
    end
end

local function alertKeyFor(category, name)
    if category == "Monsters" then
        return ALERT_BY_MONSTER[name], "twisted"
    end

    if category == "Doors" then
        return "itemAlertDoors", "item"
    end

    if category == "Items" or category == "Tapes" or category == "Special" then
        return ALERT_BY_ITEM[name], "item"
    end

    return nil, nil
end

local function alertEnabledFor(category, name)
    local key = alertKeyFor(category, name)
    return key ~= nil and SETTINGS[key] == true
end

local function anyAlertEnabled(list)
    for _, entry in ipairs(list) do
        if SETTINGS[entry.key] then
            return true
        end
    end

    return false
end

local function anyEnabled(keys)
    for _, key in ipairs(keys) do
        if SETTINGS[key] then
            return true
        end
    end

    return false
end

local function hasScreenRect(instance)
    if not instance then
        return false
    end

    local ok, hasRect = pcall(function()
        return instance.AbsolutePosition ~= nil
    end)
    return ok and hasRect == true
end

local function findNamedScreenObject(root, names)
    if not root then
        return nil
    end

    for name in pairs(names) do
        local direct = root:FindFirstChild(name)
        if direct and hasScreenRect(direct) then
            return direct
        end
    end

    for _, descendant in ipairs(root:GetDescendants()) do
        if names[descendant.Name] and hasScreenRect(descendant) then
            return descendant
        end
    end

    return nil
end

local function findSkillCheckParts(frame)
    if not frame then
        return nil
    end

    local marker = findNamedScreenObject(frame, SKILL.MARKER_NAMES)
    local gold = findNamedScreenObject(frame, SKILL.GOLD_NAMES)
    local required = findNamedScreenObject(frame, SKILL.REQUIRED_NAMES)

    if not marker or not (gold or required) then
        return nil
    end

    return {
        frame = frame,
        marker = marker,
        gold = gold or required,
        required = required,
        grey = findNamedScreenObject(frame, SKILL.GREY_NAMES),
        hole = findNamedScreenObject(frame, SKILL.HOLE_NAMES),
        circle = marker.Name == "ShrinkingCircle" or (gold and gold.Name == "YellowCircle"),
    }
end

local function rollAimFraction()
    if SETTINGS.skillCheckRandom then
        return SKILL.RANDOM_MIN + math.random() * (SKILL.RANDOM_MAX - SKILL.RANDOM_MIN)
    end

    return math.clamp(SETTINGS.skillCheckAim or 15, 0, 100) / 100
end

function SKILL.track(S, value)
    local now = tick()

    if S.Last == nil then
        S.Last, S.LastTime, S.LastMove = value, now, 0
        return false
    end

    local delta = value - S.Last

    if math.abs(delta) > 0.5 then
        local frame = now - S.LastTime

        if now - S.LastMove > SKILL.CHECK_GAP then
            S.Pressed = false
            S.Rate = 0
            S.Aim = rollAimFraction()
            S.StartValue, S.StartTime = value, now
        else
            if S.Reverses and S.Rate ~= 0 and (delta > 0) ~= (S.Rate > 0) then
                S.StartValue, S.StartTime = S.Last, S.LastTime
            end

            local elapsed = now - S.StartTime
            if elapsed >= 0.03 then
                S.Rate = (value - S.StartValue) / elapsed
            elseif frame > 0 then
                S.Rate = delta / frame
            end

            if frame > 0 then
                S.Frame = frame
            end
        end

        S.LastMove = now
        S.Last, S.LastTime = value, now
    end

    return now - S.LastMove <= SKILL.MOTION_GRACE
end

local function sampleBar(marker)
    local pos = marker.AbsolutePosition
    if not pos then
        return false
    end

    return SKILL.track(SKILL.Bar, pos.X)
end

local function circleDiameter(part)
    local size = part.AbsoluteSize
    if size and size.X > 0 then return size.X end
    local container = part.Parent
    local position = part.AbsolutePosition
    if not (container and position) then return nil end
    local corner = container.AbsolutePosition
    if not corner then return nil end
    local shadow = container.Parent and container.Parent:FindFirstChild("Shadow")
    local shadowPosition = shadow and shadow.AbsolutePosition
    local width = shadowPosition and (corner.X - shadowPosition.X) / 0.1 or 280
    if width <= 0 then width = 280 end
    return 2 * (corner.X + width / 2 - position.X)
end

local function sampleCircle(marker)
    local value = circleDiameter(marker)
    if not value then
        return false, 0
    end

    return SKILL.track(SKILL.Circle, value), SKILL.Circle.Frame
end

local function shouldPressCircle(parts, lead)
    local marker, yellow = parts.marker, parts.gold
    local moving, dt = sampleCircle(marker)

    local Circle = SKILL.Circle
    if Circle.Pressed or not moving then
        return false
    end

    local markerSize = circleDiameter(marker)
    local yellowOuter = yellow and circleDiameter(yellow)
    if not (markerSize and yellowOuter) then
        return false
    end

    local yellowInner = 0

    if parts.hole then
        yellowInner = circleDiameter(parts.hole) or 0
    end

    if yellowInner <= 0 or yellowInner >= yellowOuter then
        yellowInner = math.max(0, yellowOuter - SKILL.CIRCLE_FALLBACK_BAND)
    end

    local rate = math.clamp(Circle.Rate, -SKILL.CIRCLE_MAX_RATE, SKILL.CIRCLE_MAX_RATE)
    local predicted = markerSize + rate * (lead / 1000)
    local aim = yellowOuter - Circle.Aim * (yellowOuter - yellowInner)
    local press = predicted <= aim and predicted >= yellowInner

    if not press and parts.grey and dt > 0 and rate < 0 then
        local greySize = circleDiameter(parts.grey)

        if greySize then
            local inGrey = predicted <= greySize and predicted > yellowOuter
            if inGrey and predicted + rate * dt < yellowInner then
                press = true
            end
        end
    end

    if press then
        Circle.Pressed = true
    end

    return press
end

function GOLDEN.heap(pointer)
    return pointer ~= nil and pointer > 0x10000 and pointer < 0x7FF000000000
end

function GOLDEN.pointer(address, mode)
    if not mode or mode == 0 then return memory_read("uintptr_t", address) end
    local low, high = memory_read("int", address) % 4294967296, memory_read("int", address + 4) % 4294967296
    local addressLow, addressHigh = address % 4294967296, math.floor(address / 4294967296)
    if mode == 1 then
        low, high = low + addressLow, high + addressHigh
    elseif mode == 2 then
        low, high = low - addressLow, high - addressHigh
    else
        low, high = addressLow - low, addressHigh - high
    end
    if low >= 4294967296 then
        low, high = low - 4294967296, high + 1
    elseif low < 0 then
        low, high = low + 4294967296, high - 1
    end
    return (high % 4294967296) * 4294967296 + low
end

function GOLDEN.read(object, field)
    return GOLDEN.pointer(object + GOLDEN.Offsets[field], GOLDEN.Offsets.Encoding[field])
end

function GOLDEN.text(pointer)
    local O = GOLDEN.Offsets
    if not pointer or pointer < 0x10000 then return nil end
    if memory_read("byte", pointer + O.Tag) ~= O.StringTag then return nil end
    local length = memory_read("int", pointer + O.StringLength)
    if not length or length < 1 or length > 64 then return nil end
    return memory_read("string", pointer + O.StringText)
end

function GOLDEN.constants(proto)
    local list = {}
    local base = GOLDEN.read(proto, "Constants")
    local count = memory_read("int", proto + GOLDEN.Offsets.ConstantCount)
    if not base or base < 0x10000 or not count or count < 0 or count > 512 then return list end
    for index = 0, count - 1 do
        local slot = base + index * 16
        if memory_read("int", slot + GOLDEN.Offsets.ValueTag) == GOLDEN.Offsets.StringTag then
            local pointer = memory_read("uintptr_t", slot)
            table.insert(list, {Slot = slot, Pointer = pointer, Text = GOLDEN.text(pointer)})
        end
    end
    return list
end

function GOLDEN.named(proto)
    local Names = {}
    for _, Constant in ipairs(GOLDEN.constants(proto)) do
        if Constant.Text and not Names[Constant.Text] then Names[Constant.Text] = Constant end
    end
    return Names
end

function GOLDEN.children(proto)
    local list = {}
    local base = GOLDEN.read(proto, "Children")
    local count = memory_read("int", proto + GOLDEN.Offsets.ChildCount)
    if not base or base < 0x10000 or not count or count < 0 or count > 64 then return list end
    for index = 0, count - 1 do
        local child = memory_read("uintptr_t", base + index * 8)
        if child and child > 0x10000 then table.insert(list, child) end
    end
    return list
end

function GOLDEN.closures(key, upvalues)
    local list = {}
    for _, Entry in ipairs(GOLDEN.entries(key)) do
        local closure = Entry.addr and memory_read("uintptr_t", Entry.addr)
        if closure and closure > 0x10000 and memory_read("byte", closure + GOLDEN.Offsets.Tag) == GOLDEN.Offsets.FunctionTag and memory_read("byte", closure + GOLDEN.Offsets.Nups) == upvalues then
            table.insert(list, closure)
        end
    end
    return list
end

function GOLDEN.patch(List, kind, address, original, value)
    if memory_read(kind, address) ~= value then memory_write(kind, address, value) end
    table.insert(List, {Address = address, Kind = kind, Original = original, Patched = value})
end

function GOLDEN.unpatch(List)
    for _, Patch in ipairs(List or {}) do
        pcall(function()
            if Patch.Original ~= nil and memory_read(Patch.Kind, Patch.Address) == Patch.Patched then memory_write(Patch.Kind, Patch.Address, Patch.Original) end
        end)
    end
end

function GOLDEN.setupBar()
    local O = GOLDEN.Offsets
    for _, closure in ipairs(GOLDEN.closures("handleInvoke", GOLDEN.Counts.Invoke)) do
        if memory_read("int", closure + O.Upvalue + O.ValueTag) == O.FunctionTag then
            local check = memory_read("uintptr_t", closure + O.Upvalue)
            local proto = GOLDEN.heap(check) and GOLDEN.read(check, "Proto")
            local NoInput = proto and proto > 0x10000 and GOLDEN.named(proto)["noinput"]
            if NoInput then
                GOLDEN.NoInput = NoInput.Pointer
                GOLDEN.BarTime = GOLDEN.numberSlot(proto, GOLDEN.Sweep)
                local Found = {}
                local timeout
                local targets = {}
                for _, child in ipairs(GOLDEN.children(proto)) do
                    for _, Constant in ipairs(GOLDEN.constants(child)) do
                        if Constant.Pointer == NoInput.Pointer then
                            timeout = child
                            table.insert(targets, Constant.Slot)
                        elseif Constant.Text and not Found[Constant.Text] then
                            Found[Constant.Text] = Constant.Pointer
                        end
                    end
                    for _, grandchild in ipairs(GOLDEN.children(child)) do
                        for _, Constant in ipairs(GOLDEN.constants(grandchild)) do
                            if Constant.Text and not Found[Constant.Text] then Found[Constant.Text] = Constant.Pointer end
                        end
                    end
                end
                if not timeout and Found["supercomplete"] then
                    for _, child in ipairs(GOLDEN.children(proto)) do
                        local Names = GOLDEN.named(child)
                        local Swapped = Names["supercomplete"]
                        if Swapped and Names["Calibrate"] and not Names["Sounds.UI.SkillCheck.Correct"] then
                            GOLDEN.Slots.Bar = {{Address = Swapped.Slot, Kind = "uintptr_t", Original = NoInput.Pointer, Patched = Swapped.Pointer}}
                            GOLDEN.Ready = true
                            return true
                        end
                    end
                end
                if Found["supercomplete"] and timeout and #targets > 0 then
                    local Group = {}
                    for _, slot in ipairs(targets) do GOLDEN.patch(Group, "uintptr_t", slot, NoInput.Pointer, Found["supercomplete"]) end
                    GOLDEN.Slots.Bar = Group
                    GOLDEN.Ready = true
                    return true
                end
                if #targets == 0 and Found["supercomplete"] then
                    local Group = {}
                    for _, child in ipairs(GOLDEN.children(proto)) do
                        local Names = GOLDEN.named(child)
                        if Names["supercomplete"] and not Names["great"] and (Names["horizontalEnd"] or Names["token"]) then
                            for _, Constant in ipairs(GOLDEN.constants(child)) do
                                if Constant.Pointer == Found["supercomplete"] then
                                    table.insert(Group, {Address = Constant.Slot, Kind = "uintptr_t", Original = NoInput.Pointer, Patched = Constant.Pointer})
                                end
                            end
                        end
                    end
                    if #Group > 0 then
                        GOLDEN.Slots.Bar = Group
                        GOLDEN.Ready = true
                        return true
                    end
                end
            end
        end
    end
    return false
end

function GOLDEN.setupCircle(closure)
    local proto = GOLDEN.read(closure, "Proto")
    if not proto or proto < 0x10000 then return false end
    local Timeout, Press
    for _, child in ipairs(GOLDEN.children(proto)) do
        local Names = GOLDEN.named(child)
        if Names["PlaybackState"] and (Names["noinput"] or Names["supercomplete"]) then Timeout = Names end
        if Names["supercomplete"] and Names["Sounds.UI.SkillCheck.GoldAreaHit"] then Press = Names end
    end
    if Timeout and Press and not Timeout["noinput"] then
        GOLDEN.Slots.Circle = {{Address = Timeout["supercomplete"].Slot, Kind = "uintptr_t", Original = not Timeout["Sounds.UI.SkillCheck.GoldAreaHit"] and GOLDEN.NoInput or nil, Patched = Timeout["supercomplete"].Pointer}}
        GOLDEN.CircleReady = true
        return true
    end
    if not (Timeout and Press) then return false end
    local Group = {}
    GOLDEN.patch(Group, "uintptr_t", Timeout["noinput"].Slot, Timeout["noinput"].Pointer, Press["supercomplete"].Pointer)
    GOLDEN.Slots.Circle = Group
    GOLDEN.CircleReady = true
    return true
end

function GOLDEN.setupTreadmill(closure)
    local O = GOLDEN.Offsets
    local proto = GOLDEN.read(closure, "Proto")
    if not proto or proto < 0x10000 then return false end
    for _, child in ipairs(GOLDEN.children(proto)) do
        local Names = GOLDEN.named(child)
        local code = GOLDEN.read(child, "Code")
        if Names["task"] and Names["wait"] and memory_read("int", child + O.ConstantCount) == 3 and memory_read("int", child + O.CodeSize) == 12 and code and code > 0x10000 then
            local function byte(offset) return memory_read("byte", code + offset) end
            local loads = byte(28) == byte(36) and byte(29) == 0 and byte(30) == 0 and byte(31) == 0 and byte(37) == 0 and (byte(38) == 0 or byte(38) == 1) and byte(39) == 0
            local stores = byte(32) == byte(40) and byte(28) ~= byte(32) and byte(33) == 0 and byte(34) == 0 and byte(41) == 0 and byte(42) == 1 and byte(43) == 0
            local wait = byte(9) == 1 and byte(10) <= 3 and byte(11) == 0
            if loads and stores and wait then
                local Patches = {}
                GOLDEN.patch(Patches, "byte", code + 38, 0, 1)
                GOLDEN.patch(Patches, "byte", code + 10, 3, GOLDEN.TreadWait)
                local pause = GOLDEN.numberSlot(proto, 0.5) or GOLDEN.numberSlot(proto, GOLDEN.TreadPause)
                if pause then GOLDEN.patch(Patches, "double", pause, 0.5, GOLDEN.TreadPause) end
                GOLDEN.Slots.Treadmill = Patches
                GOLDEN.TreadCheck = code + 38
                GOLDEN.TreadReady = true
                return true
            end
        end
    end
    return false
end

function GOLDEN.setupHandlers()
    for _, closure in ipairs(GOLDEN.closures("HandleSkillCheck", GOLDEN.Counts.Circle)) do
        if not GOLDEN.CircleReady then pcall(GOLDEN.setupCircle, closure) end
    end
    for _, closure in ipairs(GOLDEN.closures("HandleSkillCheck", GOLDEN.Counts.Treadmill)) do
        if not GOLDEN.TreadReady then pcall(GOLDEN.setupTreadmill, closure) end
    end
end

function GOLDEN.restore()
    pcall(GOLDEN.unaim)
    GOLDEN.BarTime = nil
    GOLDEN.unpatch(GOLDEN.Slots.Bar)
    GOLDEN.unpatch(GOLDEN.Slots.Circle)
    GOLDEN.unpatch(GOLDEN.Slots.Treadmill)
    GOLDEN.Slots = {}
    GOLDEN.Ready = false
    GOLDEN.CircleReady = false
    GOLDEN.TreadReady = false
end

function GOLDEN.valid(List)
    local Patch = List and List[1]
    if not Patch then return false end
    return memory_read("uintptr_t", Patch.Address) == Patch.Patched and GOLDEN.text(Patch.Patched) == "supercomplete"
end

function GOLDEN.tweenFor(target, wanted)
    local O = GOLDEN.Offsets
    if not GOLDEN.Map.Tween then GOLDEN.queueTween() return nil end
    if not GOLDEN.service() then return nil end
    local first = memory_read("uintptr_t", GOLDEN.Service + O.TweenList)
    local last = memory_read("uintptr_t", GOLDEN.Service + O.TweenList + 8)
    if not first or not last or last < first or last - first > 16 * 512 then return nil end
    for entry = first, last - 16, 16 do
        local tween = memory_read("uintptr_t", entry)
        if tween and tween > 0x10000 and memory_read("uintptr_t", tween + O.TweenTarget) == target then
            local duration = memory_read("float", tween + O.TweenTime)
            local elapsed = memory_read("float", tween + O.TweenElapsed)
            if duration and elapsed and elapsed > 0 and elapsed < duration - 0.02 and (not wanted or math.abs(duration - wanted) < 0.01) then return tween, elapsed, duration end
        end
    end
    return nil
end

function GOLDEN.cut(parts)
    local Marker = parts and parts.marker
    if not Marker then return false end
    local tween, elapsed = GOLDEN.tweenFor(tonumber(Marker.Address), not parts.circle and GOLDEN.Sweep or nil)
    if not tween then return false end
    memory_write("float", tween + GOLDEN.Offsets.TweenTime, elapsed + 0.001)
    return true
end

function GOLDEN.numberSlot(proto, value)
    local O = GOLDEN.Offsets
    local base = GOLDEN.read(proto, "Constants")
    local count = memory_read("int", proto + O.ConstantCount)
    if not base or base < 0x10000 or not count or count < 0 or count > 512 then return nil end
    for index = 0, count - 1 do
        local slot = base + index * 16
        if memory_read("int", slot + O.ValueTag) == O.NumberTag and memory_read("double", slot) == value then return slot end
    end
    return nil
end

function GOLDEN.unaim()
    local slot, Aim = GOLDEN.BarTime, GOLDEN.Aim
    Aim.Armed = false
    if not slot then return end
    local value = memory_read("double", slot)
    if value and value > 0 and value < GOLDEN.Sweep then memory_write("double", slot, GOLDEN.Sweep) end
end

function GOLDEN.scale(gui, field)
    local address = gui and tonumber(gui.Address)
    local offset = GOLDEN.Offsets[field]
    if not (address and offset) then return nil end

    return memory_read("float", address + offset)
end

function GOLDEN.barScales(parts)
    local marker = GOLDEN.scale(parts.marker, "GuiScale")
    local goldLeft = GOLDEN.scale(parts.gold, "GuiScale")
    local goldWidth = GOLDEN.scale(parts.gold, "GuiScaleSize")
    if not (marker and goldLeft and goldWidth) then return nil end
    if marker < -0.05 or marker > 1.05 or goldLeft < -0.05 or goldLeft > 1 or goldWidth < 0.005 or goldWidth > 0.6 then return nil end

    return marker, goldLeft, goldWidth
end

function GOLDEN.aim(parts, now)
    local Aim = GOLDEN.Aim
    local marker, goldLeft, goldWidth = GOLDEN.barScales(parts)
    Aim.Scale = marker ~= nil
    if not marker then return GOLDEN.aimPixels(parts, now) end
    local atStart = math.abs(marker) < 0.002
    if atStart and not Aim.WasStart then Aim.CutAim, Aim.Sweep = rollAimFraction(), false end
    local moved = Aim.Gold ~= nil and math.abs(goldLeft - Aim.Gold) > 0.001
    if Aim.Armed and (not atStart or now - Aim.At > 1.6) then
        Aim.Sweep = not atStart
        GOLDEN.unaim()
    elseif GOLDEN.BarTime and atStart and Aim.Gold and (moved or not (Aim.Armed or Aim.WasStart)) then
        local fraction = math.clamp(goldLeft + Aim.CutAim * goldWidth, 0.05, 0.98)
        memory_write("double", GOLDEN.BarTime, GOLDEN.Sweep * fraction)
        Aim.Armed, Aim.At = true, now
    end

    Aim.Gold, Aim.WasStart = goldLeft, atStart
end

function GOLDEN.fixScale(parts)
    local Aim = GOLDEN.Aim
    local marker, goldLeft, goldWidth = GOLDEN.barScales(parts)
    if not marker or marker < 0.002 then return false end
    local tween, elapsed, duration = GOLDEN.tweenFor(tonumber(parts.marker.Address))
    if not tween or tween == Aim.FixedTween then return false end
    if math.abs(marker - elapsed / duration) > 0.1 then return false end
    Aim.FixedTween = tween
    local target = GOLDEN.Sweep * (goldLeft + (Aim.CutAim or rollAimFraction()) * goldWidth)
    if math.abs(duration - target) < 0.02 then return false end
    memory_write("float", tween + GOLDEN.Offsets.TweenTime, math.max(target, elapsed + 0.001))
    FARM.debugNote(string.format("golden bar backup: sweep %.2f s -> %.2f s (marker %.3f, gold %.3f + %.3f, %.2f s in)", duration, target, marker, goldLeft, goldWidth, elapsed))

    return true
end

function GOLDEN.rect(gui)
    local address = gui and tonumber(gui.Address)
    if not address then return nil end
    local offset = GOLDEN.Offsets.GuiPosition

    return memory_read("float", address + offset), memory_read("float", address + offset + 8)
end

function GOLDEN.pixelsStale(parts)
    local P = GOLDEN.Pixels
    local marker = GOLDEN.barScales(parts)
    if not marker then return false end
    local left, width = GOLDEN.rect(parts.frame)
    local markerLeft, markerWidth = GOLDEN.rect(parts.marker)
    local good = left and width and markerLeft and markerWidth and width >= 50 and math.abs((markerLeft + markerWidth / 2 - left) / width - marker) <= P.Gap
    if good then P.Good, P.Bad = P.Good + 1, 0 else P.Bad, P.Good = P.Bad + 1, 0 end
    if not P.Stale and P.Bad >= P.Limit then
        P.Stale = true
        FARM.debugNote(string.format("golden bar: screen positions stopped matching the bar (marker scale %.3f), using the scale backup", marker))
    elseif P.Stale and P.Good >= P.Limit then
        P.Stale = false
        FARM.debugNote("golden bar: screen positions match the bar again, back to the normal aim")
    end

    return P.Stale
end

function GOLDEN.aimPixels(parts, now)
    local Aim = GOLDEN.Aim
    if not GOLDEN.BarTime then return end
    local rect = GOLDEN.rect
    local left, width = rect(parts.frame)
    local markerLeft, markerWidth = rect(parts.marker)
    local goldLeft, goldWidth = rect(parts.gold)
    if not (left and width and markerLeft and markerWidth and goldLeft and goldWidth) or width < 50 then return end
    local atStart = math.abs(markerLeft + markerWidth / 2 - left) < 2
    if Aim.Armed and (not atStart or now - Aim.At > 1.6) then
        GOLDEN.unaim()
    elseif not Aim.Armed and atStart and Aim.Gold and (math.abs(goldLeft - Aim.Gold) > 1 or not Aim.WasStart) then
        local fraction = math.clamp((goldLeft - left + rollAimFraction() * goldWidth) / width, 0.05, 0.98)
        memory_write("double", GOLDEN.BarTime, GOLDEN.Sweep * fraction)
        Aim.Armed, Aim.At = true, now
    end
    Aim.Gold, Aim.WasStart = goldLeft, atStart
end

function GOLDEN.stretch(parts)
    local Ring = parts and parts.marker
    if not (Ring and parts.gold and parts.hole) then return false end
    local tween, elapsed, duration = GOLDEN.tweenFor(tonumber(Ring.Address))
    if not tween or tween == GOLDEN.Stretched then return false end
    local size, yellow, hole = circleDiameter(Ring), circleDiameter(parts.gold), circleDiameter(parts.hole)
    if not (size and yellow and hole) or size <= 0 or elapsed >= duration * 0.5 then return false end
    local start = size / math.max(0.05, 1 - elapsed / duration)
    if start <= yellow or yellow <= hole then return false end
    local enter, leave = 1 - yellow / start, 1 - hole / start
    local press = duration * (enter + rollAimFraction() * (leave - enter))
    local finish = press + GOLDEN.PressDelay + math.random() * 0.05
    GOLDEN.Stretched = tween
    if finish <= elapsed + 0.05 then return false end
    memory_write("float", tween + GOLDEN.Offsets.TweenTime, finish)
    return true
end

function GOLDEN.active(parts)
    if not SETTINGS.alwaysGolden or not parts then return false end
    if parts.circle then return GOLDEN.CircleReady end
    return GOLDEN.Ready
end

function GOLDEN.snapshot()
    local Copy = {Encoding = {}}
    for key, value in pairs(GOLDEN.Offsets) do
        if type(value) == "number" then Copy[key] = value end
    end
    for key, value in pairs(GOLDEN.Offsets.Encoding) do Copy.Encoding[key] = value end
    return Copy
end

function GOLDEN.apply(Copy)
    for key, value in pairs(Copy) do
        if type(value) == "number" and type(GOLDEN.Offsets[key]) == "number" then GOLDEN.Offsets[key] = value end
    end
    for key, value in pairs(type(Copy.Encoding) == "table" and Copy.Encoding or {}) do
        if type(value) == "number" and GOLDEN.Offsets.Encoding[key] ~= nil then GOLDEN.Offsets.Encoding[key] = value end
    end
end

function GOLDEN.build()
    local Map = GOLDEN.Map
    if Map.Build or not VantaUI.MemoryAccess() then return Map.Build end
    local base = getbase()
    local header = memory_read("int", base + 0x3C)
    Map.Build = tostring(memory_read("int", base + header + 8)) .. ":" .. tostring(memory_read("int", base + header + 0x50))
    return Map.Build
end

function GOLDEN.changed(Before)
    for key, value in pairs(GOLDEN.snapshot()) do
        if key ~= "Encoding" and Before[key] ~= value then return true end
    end
    for key, value in pairs(GOLDEN.Offsets.Encoding) do
        if Before.Encoding[key] ~= value then return true end
    end
    return false
end

function GOLDEN.saveMap(ran, keepBuild)
    local Map = GOLDEN.Map
    if ran or not Map.LastRun then Map.LastRun = os.time() end
    if not keepBuild then Map.Works, Map.SavedBuild = Map.Luau, GOLDEN.build() end
    if type(writefile) ~= "function" then return end
    local Data = GOLDEN.snapshot()
    Data.LastRun, Data.Works, Data.Build = Map.LastRun, Map.Works, Map.SavedBuild
    UI.folder(CONFIG_FOLDER)
    pcall(writefile, Map.File, HttpService:JSONEncode(Data))
end

function GOLDEN.ago(time)
    local seconds = os.time() - time
    local minutes, hours, days = math.floor(seconds / 60), math.floor(seconds / 3600), math.floor(seconds / 86400)
    if days > 0 then return days .. (days == 1 and " day ago" or " days ago") end
    if hours > 0 then return hours .. (hours == 1 and " hour ago" or " hours ago") end
    if minutes > 0 then return minutes .. (minutes == 1 and " minute ago" or " minutes ago") end
    return "just now"
end

function GOLDEN.showStatus()
    local Map = GOLDEN.Map
    local Status = Map.Label
    if not (Status and Status.SetContent) then return end
    local text, color
    if Map.State == "Success" then
        text, color = "Status: Success", Color3.fromRGB(80, 200, 110)
    elseif Map.State == "Lobby" then
        text, color = "Status: Be in the game!", Color3.fromRGB(230, 80, 80)
    elseif Map.State == "Failed" then
        text, color = "Status: Failed (" .. tostring(Map.Reason) .. ")", Color3.fromRGB(230, 80, 80)
    elseif not Map.LastRun then
        text = "Status: Unknown"
    else
        local current = GOLDEN.build()
        local works = Map.Works and (not current or not Map.SavedBuild or current == Map.SavedBuild)
        text = (works and "Status: Works" or "Status: Requires a remap") .. " (ran " .. GOLDEN.ago(Map.LastRun) .. ")"
    end
    Status:SetContent(text)
    if Status.SetColor then Status:SetColor(color) end
end

function GOLDEN.setStatus(state, reason)
    GOLDEN.Map.State, GOLDEN.Map.Reason = state, reason
    GOLDEN.showStatus()
end

function GOLDEN.loadMap()
    GOLDEN.Map.Loaded = true
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
    local ok, Data = pcall(function()
        if not isfile(GOLDEN.Map.File) then return nil end
        return HttpService:JSONDecode(readfile(GOLDEN.Map.File))
    end)
    if not (ok and type(Data) == "table") then return end
    GOLDEN.apply(Data)
    if Data.Build == "-1271071924:152203264" and GOLDEN.Offsets.EngineColor == 0x1A8 then GOLDEN.Offsets.EngineColor = 0x1AC end
    if Data.Build == "-41930363:154238976" and GOLDEN.Offsets.EngineGlobal == 0x8CB32D8 then GOLDEN.Offsets.EngineGlobal, GOLDEN.Offsets.EngineVtable, GOLDEN.Offsets.EngineColor = 0x8CB55C8, 0x71087D8, 0x19C end
    if Data.Build == "1327875843:154566656" and GOLDEN.Offsets.MoveA == 0x158 then GOLDEN.Offsets.MoveCheckA, GOLDEN.Offsets.MoveCheckB, GOLDEN.Offsets.MoveA, GOLDEN.Offsets.MoveB = 0x1C8, 0x39C, 0x134, 0x36C end
    GOLDEN.Map.LastRun, GOLDEN.Map.Works, GOLDEN.Map.SavedBuild = tonumber(Data.LastRun), Data.Works == true, type(Data.Build) == "string" and Data.Build or nil
    GOLDEN.Map.TweenSaved = Data.TweenElapsed ~= nil and Data.TweenList ~= nil and Data.TweenTime ~= nil
    GOLDEN.applyEngine()
end

function GOLDEN.applyEngine()
    local O, R = GOLDEN.Offsets, FARM.RUN
    R.PrimitiveOffset, R.VelocityOffset = O.Primitive, O.PrimitivePosition + 12
    R.BodyOffset, R.BodyLinkOffset, R.BodyPositionOffset = O.Body, O.BodyLink, O.BodyPosition
    R.BodyRotationOffset, R.BodySpinOffset = O.BodyRotation, O.BodyPosition + 0x18
    R.MoveCheck, R.MoveOffsets = {O.MoveCheckA, O.MoveCheckB}, {O.MoveA, O.MoveB}
    R.CameraRotationOffset = O.Camera
    R.BodyRoot, R.BodyAt, R.VelocityRoot, R.VelocityAt = nil, nil, nil, nil
    FARM.MASTERY.TEXT, FARM.MASTERY.VISIBLE, FARM.MASTERY.STATE = O.LabelText, O.GuiVisible, O.GuiState
    STRINGS.OFFSET, FARM.GUI.positionOffset = O.ValueField, O.GuiPosition
    R.TransparencyOffset, R.ShapeOffset, R.TransparencyWorks, R.ShapeBroken = O.PartTransparency, O.PartShape, nil, nil
    VantaUI.FocusMap, VantaUI.InputAddress = O.FocusMap, nil
    RENDER.Offset, RENDER.CheckOffset = O.RenderSwitch, O.RenderCheck
    local Clear = RENDER.Clear
    Clear.Global, Clear.VisualEngine, Clear.Holder, Clear.Color = O.EngineGlobal, O.EngineVtable, O.EngineHolder, O.EngineColor
    local Fire = FireProximityPrompt
    if not (Fire and Fire.Offsets) then return end
    Fire.Offsets.PromptDistance, Fire.Offsets.PromptHold = O.PromptDistance, O.PromptHold
    for _, mode in pairs(O.Encoding) do
        if mode ~= 0 then return end
    end
    local changed = false
    for _, key in ipairs({"Tag", "ValueTag", "StringTag", "FunctionTag", "StringLength", "StringText", "Proto", "Code", "CodeSize", "Constants", "ConstantCount"}) do
        if Fire.Offsets[key] ~= O[key] then Fire.Offsets[key], changed = O[key], true end
    end
    if Fire.Offsets.CameraRotation ~= O.Camera then Fire.Offsets.CameraRotation, changed = O.Camera, true end
    if changed and Fire.State and not Fire.Busy then Fire.State.Ready = false end
end

function GOLDEN.near(address, Position)
    local x, y, z = memory_read("float", address), memory_read("float", address + 4), memory_read("float", address + 8)
    return x ~= nil and y ~= nil and z ~= nil and math.abs(x - Position.X) < 0.5 and math.abs(y - Position.Y) < 0.5 and math.abs(z - Position.Z) < 0.5
end

function GOLDEN.rotationAt(address, CF)
    local Components = {CF:GetComponents()}
    for i = 4, 12 do
        local value = memory_read("float", address + (i - 4) * 4)
        if not value or math.abs(value - Components[i]) > 0.01 then return false end
    end
    return true
end

function GOLDEN.mapBody()
    local O = GOLDEN.Offsets
    local root = UI.myPart("HumanoidRootPart")
    if not root then return false, "no character" end
    local key, position, CF = root.Address, root.Position, root.CFrame
    local function bodyOf(primitive, bodyOffset)
        local body = memory_read("uintptr_t", primitive + bodyOffset)
        if not GOLDEN.heap(body) then return nil end
        local link = memory_read("uintptr_t", body + 8)
        if not link or link < primitive or link - primitive > 0x300 or (link - primitive) % 8 ~= 0 then return nil end
        return body, link - primitive
    end
    local function check(primitiveOffset, primitivePosition, bodyOffset, bodyPosition)
        local primitive = memory_read("uintptr_t", key + primitiveOffset)
        if not GOLDEN.heap(primitive) or not GOLDEN.near(primitive + primitivePosition, position) then return nil end
        local body, link = bodyOf(primitive, bodyOffset)
        if not body or not GOLDEN.near(body + bodyPosition, position) or not GOLDEN.rotationAt(body + bodyPosition - 0x24, CF) then return nil end
        return link
    end
    if check(O.Primitive, O.PrimitivePosition, O.Body, O.BodyPosition) then return true end
    for primitiveOffset = 0x100, 0x280, 8 do
        local primitive = memory_read("uintptr_t", key + primitiveOffset)
        if GOLDEN.heap(primitive) then
            local primitivePosition
            for offset = 0x40, 0x180, 4 do
                if GOLDEN.near(primitive + offset, position) then primitivePosition = offset break end
            end
            if primitivePosition then
                for bodyOffset = 0x80, 0x280, 8 do
                    local body, link = bodyOf(primitive, bodyOffset)
                    if body then
                        for bodyPosition = 0x40, 0x140, 4 do
                            if GOLDEN.near(body + bodyPosition, position) and GOLDEN.rotationAt(body + bodyPosition - 0x24, CF) then
                                O.Primitive, O.PrimitivePosition, O.Body, O.BodyLink, O.BodyPosition, O.BodyRotation = primitiveOffset, primitivePosition, bodyOffset, link, bodyPosition, bodyPosition - 0x24
                                return true
                            end
                        end
                    end
                end
            end
        end
    end
    return false, "character body not found"
end

function GOLDEN.mapWalk()
    local O = GOLDEN.Offsets
    local humanoid = UI.myPart("Humanoid")
    if not humanoid then return false, "no character" end
    local address = humanoid.Address
    local function speed(a, b)
        local value = memory_read("float", address + a)
        return value ~= nil and value > 0 and value <= 100 and value == memory_read("float", address + b)
    end
    if speed(O.MoveCheckA, O.MoveCheckB) then return true end
    local best, bestCost, ties
    for first = -0x80, 0x80, 4 do
        for second = -0x80, 0x80, 4 do
            if speed(O.MoveCheckA + first, O.MoveCheckB + second) then
                local cost = math.abs(first) + math.abs(second) + (first == second and 0 or 0x1000)
                if not bestCost or cost < bestCost then best, bestCost, ties = {first, second}, cost, false
                elseif cost == bestCost then ties = true end
            end
        end
    end
    if not best then return false, "walk speed not found" end
    if ties then return false, "walk speed ambiguous" end
    O.MoveCheckA, O.MoveCheckB = O.MoveCheckA + best[1], O.MoveCheckB + best[2]
    return true
end

function GOLDEN.mapText()
    local O = GOLDEN.Offsets
    local Labels = {}
    local Gui = UI.playerGui()
    for _, Child in ipairs(Gui and Gui:GetDescendants() or {}) do
        if Child.ClassName == "TextLabel" then
            local ok, text = pcall(function() return Child.Text end)
            if ok and type(text) == "string" and #text > 3 and text ~= "failed to fetch text" then
                table.insert(Labels, {Label = Child, Text = text})
                if #Labels >= 5 then break end
            end
        end
    end
    if #Labels == 0 then return false, "no text on screen" end
    local function works(offset)
        for _, Entry in ipairs(Labels) do
            local ok, read = pcall(STRINGS.memory, Entry.Label.Address + offset)
            if not ok or read ~= Entry.Text then return false end
        end
        return true
    end
    if works(O.LabelText) then return true end
    for offset = 0x900, 0x1100, 8 do
        if works(offset) then O.LabelText = offset return true end
    end
    return false, "text field not found"
end

function GOLDEN.mapRender()
    local O = GOLDEN.Offsets
    local service
    for _, Child in ipairs(game:GetChildren()) do
        if Child.ClassName == "RunService" then service = tonumber(Child.Address) break end
    end
    if not service then return false, "RunService not found" end
    local distance = O.RenderCheck - O.RenderSwitch
    local function works(check)
        if memory_read("double", service + check) ~= 0.05 then return false end
        local value = memory_read("byte", service + check - distance)
        return value == 0 or value == 1
    end
    if works(O.RenderCheck) then return true end
    local found
    for check = 0x100, 0x400, 8 do
        if works(check) then
            if found then return false, "render switch ambiguous" end
            found = check
        end
    end
    if not found then return false, "render switch not found" end
    O.RenderCheck, O.RenderSwitch = found, found - distance
    return true
end

function GOLDEN.clearColor(holder)
    for offset = 0x180, 0x300, 4 do
        local white = true
        for index = 0, 3 do
            if memory_read("float", holder + offset + index * 4) ~= 1 then white = false break end
        end
        if white then return memory_read("float", holder + offset + 16) == 1 and offset + 4 or offset end
    end
end

function GOLDEN.engineHolder(engine, current)
    local holder = memory_read("uintptr_t", engine + current)
    local color = GOLDEN.heap(holder) and GOLDEN.clearColor(holder)
    if color then return current, color end
    for offset = 0xB00, 0xD00, 8 do
        holder = memory_read("uintptr_t", engine + offset)
        color = GOLDEN.heap(holder) and GOLDEN.clearColor(holder)
        if color then return offset, color end
    end
end

function GOLDEN.engineScreen(engine)
    local Camera = Workspace.CurrentCamera
    local viewport = Camera and Camera.ViewportSize
    if not viewport then return true end
    for offset = 0x800, 0xD00, 4 do
        if memory_read("float", engine + offset) == viewport.X and memory_read("float", engine + offset + 4) == viewport.Y then return true end
    end
    return false
end

function GOLDEN.mapEngine()
    local O = GOLDEN.Offsets
    pcall(RENDER.setClear, false)
    local base = getbase()
    local function valid(global, vtable, holderOffset, color)
        local engine = memory_read("uintptr_t", base + global)
        if not GOLDEN.heap(engine) or memory_read("uintptr_t", engine) - base ~= vtable then return false end
        local holder = memory_read("uintptr_t", engine + holderOffset)
        if not GOLDEN.heap(holder) then return false end
        local r, g, b, a = memory_read("float", holder + color), memory_read("float", holder + color + 4), memory_read("float", holder + color + 8), memory_read("float", holder + color + 12)
        return a == 1 and r == g and g == b and r >= 0 and r <= 1 and memory_read("float", holder + color + 16) ~= 1
    end
    if valid(O.EngineGlobal, O.EngineVtable, O.EngineHolder, O.EngineColor) then return true end
    local header = base + memory_read("int", base + 0x3C)
    local count = memory_read("int", header + 4) // 65536 % 65536
    local sections = header + 24 + memory_read("int", header + 20) % 65536
    local Sections = {}
    for index = 0, count - 1 do
        local section = sections + index * 40
        local name = ""
        for offset = 0, 7 do
            local character = memory_read("byte", section + offset)
            if character == 0 then break end
            name = name .. string.char(character)
        end
        Sections[name] = {Start = memory_read("int", section + 12), Size = memory_read("int", section + 8)}
    end
    local Data, Read = Sections[".data"], Sections[".rdata"]
    if not (Data and Read) then return false, "module sections not found" end
    local steps = 0
    local function scan(from, to)
        local Found = {}
        from = math.max(from - from % 8, Data.Start)
        to = math.min(to, Data.Start + Data.Size - 8)
        for offset = from, to, 8 do
            steps = steps + 1
            if steps % 8192 == 0 then task.wait(1 / 60) end
            local engine = memory_read("uintptr_t", base + offset)
            if GOLDEN.heap(engine) and (engine < base or engine > base + Data.Start + Data.Size) then
                local vtable = memory_read("uintptr_t", engine)
                local relative = vtable and vtable - base
                if relative and relative >= Read.Start and relative < Read.Start + Read.Size then
                    local holderOffset, color = GOLDEN.engineHolder(engine, O.EngineHolder)
                    if color and GOLDEN.engineScreen(engine) then table.insert(Found, {Global = offset, Vtable = relative, Holder = holderOffset, Color = color}) end
                end
            end
        end
        return Found
    end
    local Found = scan(O.EngineGlobal - 0x400000, O.EngineGlobal + 0x400000)
    if #Found ~= 1 then Found = scan(Data.Start, Data.Start + Data.Size) end
    if #Found ~= 1 then return false, #Found == 0 and "render engine not found" or "render engine ambiguous" end
    O.EngineGlobal, O.EngineVtable, O.EngineHolder, O.EngineColor = Found[1].Global, Found[1].Vtable, Found[1].Holder, Found[1].Color
    return true
end

function GOLDEN.mapCamera()
    local O = GOLDEN.Offsets
    local Camera = Workspace.CurrentCamera
    local address = Camera and Camera.Address
    if not address then return false, "no camera" end
    local CF = Camera.CFrame
    if GOLDEN.rotationAt(address + O.Camera, CF) then return true end
    for offset = 0x40, 0x300, 4 do
        if GOLDEN.rotationAt(address + offset, CF) then O.Camera = offset return true end
    end
    return false, "camera rotation not found"
end

function GOLDEN.valueSamples()
    local List = {}
    local Data = game:GetService("ReplicatedStorage"):FindFirstChild("PlayerData")
    Data = Data and LocalPlayer and Data:FindFirstChild(tostring(LocalPlayer.UserId))
    for _, Root in ipairs({UI.myPart("Stats"), Data}) do
        for _, Item in ipairs(Root and Root:GetDescendants() or {}) do
            if Item.ClassName == "NumberValue" then
                local ok, value = pcall(function() return Item.Value end)
                if ok and type(value) == "number" and value ~= 0 and value == value then table.insert(List, {Address = tonumber(Item.Address), Value = value, Item = Item}) end
            end
            if #List >= 12 then return List end
        end
    end
    return List
end

function GOLDEN.guiSamples()
    local Gui, Placed, Buttons = {}, {}, {}
    local Root = UI.playerGui()
    for index, Item in ipairs(Root and Root:GetDescendants() or {}) do
        local class = Item.ClassName
        local button = class == "TextButton" or class == "ImageButton"
        if #Gui < 60 and (button or class == "Frame" or class == "TextLabel" or class == "ImageLabel") then
            local Entry = {Address = tonumber(Item.Address), Item = Item}
            local ok, position = pcall(function() return Item.AbsolutePosition end)
            if ok and position and (position.X ~= 0 or position.Y ~= 0) then
                Entry.Position = position
                table.insert(Placed, Entry)
            end
            table.insert(Gui, Entry)
            if button then table.insert(Buttons, Entry) end
        elseif button and #Buttons < 3 then
            table.insert(Buttons, {Address = tonumber(Item.Address), Item = Item})
        end
        if #Gui >= 60 and #Buttons >= 3 or index >= 3000 then break end
    end
    return Gui, Placed, Buttons
end

function GOLDEN.promptSamples(light)
    local List = {}
    local Room = Workspace:FindFirstChild("CurrentRoom") or not light and Workspace
    for index, Item in ipairs(Room and Room:GetDescendants() or {}) do
        if Item.ClassName == "ProximityPrompt" then table.insert(List, {Address = tonumber(Item.Address), Item = Item}) end
        if #List >= 10 then break end
        if light and index % 1000 == 0 then task.wait() end
    end
    return List
end

function GOLDEN.idleClock()
    local engine = RENDER.engine()
    local clock = engine and memory_read("double", engine + WATCH.ClockOffset)
    if type(clock) ~= "number" or clock ~= clock or clock <= 0 or clock > 1e7 then return nil end
    return clock
end

function GOLDEN.idleFits(address, offset, clock)
    local I = FARM.IDLE
    local value = memory_read("double", address + offset)
    if type(value) ~= "number" or value ~= value or value > clock + I.Slack or value < clock - I.Window then return false end
    local near, far = memory_read("double", address + offset + 0x10), memory_read("double", address + offset + 0x38)
    return type(near) == "number" and near == far and near > 0 and near < clock
end

function GOLDEN.instanceChecks(light)
    local O = GOLDEN.Offsets
    local Checks = {}
    local Values = GOLDEN.valueSamples()
    if #Values >= 3 then
        Checks.ValueField = function(offset)
            local Seen, count = {}, 0
            for _, Item in ipairs(Values) do
                local ok, value = pcall(function() return Item.Item.Value end)
                if not ok or type(value) ~= "number" then value = Item.Value end
                if memory_read("double", Item.Address + offset) ~= value then return false end
                if not Seen[value] then Seen[value], count = true, count + 1 end
            end
            return count >= 2
        end
    end
    if light then task.wait() end
    local Gui, Placed, Buttons = GOLDEN.guiSamples()
    if light then task.wait() end
    if #Placed >= 3 then
        Checks.GuiPosition = function(offset)
            for _, Item in ipairs(Placed) do
                if not FARM.guiMatches(Item.Address, offset, Item.Position) then return false end
            end
            return true
        end
    end
    if #Gui >= 5 then
        Checks.GuiVisible = function(offset)
            local shown = false
            for _, Item in ipairs(Gui) do
                local value = memory_read("byte", Item.Address + offset)
                if value ~= 0 and value ~= 1 then return false end
                if value == 1 then shown = true end
            end
            return shown
        end
    end
    if #Buttons >= 1 then
        Checks.GuiState = function(offset)
            for _, Item in ipairs(Buttons) do
                local value = memory_read("byte", Item.Address + offset)
                if not value or value > 3 then return false end
            end
            return true
        end
    end
    local root = UI.myPart("HumanoidRootPart")
    local Me = UI.me()
    local Parts = {}
    if root and Me then
        local rootAddress = tonumber(root.Address)
        local Room = Workspace:FindFirstChild("CurrentRoom")
        for _, List in ipairs({Me.Char:GetChildren(), Room and Room:GetDescendants() or {}}) do
            for _, Item in ipairs(List) do
                if Item ~= root and (Item.ClassName == "Part" or Item.ClassName == "MeshPart") then table.insert(Parts, {Address = tonumber(Item.Address), Part = Item.ClassName == "Part", Item = Item}) end
                if #Parts >= 40 then break end
            end
        end
        if light then task.wait() end
        Checks.PartTransparency = function(offset)
            if memory_read("float", rootAddress + offset) ~= 1 then return false end
            local visible = false
            for _, Item in ipairs(Parts) do
                local value = memory_read("float", Item.Address + offset)
                if not value or value < 0 or value > 1 then return false end
                if value == 0 then visible = true end
            end
            return visible
        end
        Checks.PartShape = function(offset)
            if memory_read("byte", rootAddress + offset) ~= 1 then return false end
            for _, Item in ipairs(Parts) do
                local value = Item.Part and memory_read("byte", Item.Address + offset)
                if value and value > 4 then return false end
            end
            return true
        end
        Checks.Primitive = function(offset)
            local primitive = memory_read("uintptr_t", rootAddress + offset)
            return GOLDEN.heap(primitive) and GOLDEN.near(primitive + O.PrimitivePosition, root.Position)
        end
        Checks.PrimitivePosition = function(offset)
            local primitive = memory_read("uintptr_t", rootAddress + O.Primitive)
            return GOLDEN.heap(primitive) and GOLDEN.near(primitive + offset, root.Position)
        end
    end
    local humanoid = UI.myPart("Humanoid")
    if humanoid then
        local address = tonumber(humanoid.Address)
        local function walk(first, second)
            local value = memory_read("float", address + first)
            return value ~= nil and value > 0 and value <= 100 and value == memory_read("float", address + second)
        end
        Checks.MoveCheckA = function(offset) return walk(offset, O.MoveCheckB) end
        Checks.MoveCheckB = function(offset) return walk(O.MoveCheckA, offset) end
    end
    local Prompts = GOLDEN.promptSamples(light)
    if light then
        local idle = true
        for _, Prompt in ipairs(Prompts) do
            if memory_read("float", Prompt.Address + O.PromptDistance) ~= 0 then idle = false break end
        end
        if idle then Prompts = {} end
    end
    if #Prompts >= 1 then
        Checks.PromptDistance = function(offset)
            local reach = false
            for _, Prompt in ipairs(Prompts) do
                local value = memory_read("float", Prompt.Address + offset)
                if not value or value < 0 or value > 500 then return false end
                if value > 0 then reach = true end
            end
            return reach
        end
        Checks.PromptHold = function(offset)
            if offset ~= O.PromptDistance - 8 then return false end
            for _, Prompt in ipairs(Prompts) do
                local value = memory_read("float", Prompt.Address + offset)
                if not value or value < 0 or value > 60 then return false end
            end
            return true
        end
    end
    local Camera = Workspace.CurrentCamera
    if Camera then
        Checks.Camera = function(offset) return GOLDEN.rotationAt(Camera.Address + offset, Camera.CFrame) end
    end
    Checks.Alive = function()
        if root and root.Parent == nil then return false end
        for _, List in ipairs({Values, Gui, Parts, Prompts}) do
            for _, Entry in ipairs(List) do
                if Entry.Item.Parent == nil then return false end
            end
        end
        return true
    end
    for _, Service in ipairs(game:GetChildren()) do
        if Service.ClassName == "UserInputService" then
            local input = tonumber(Service.Address)
            Checks.FocusMap = function(offset)
                local head = memory_read("uintptr_t", input + offset)
                if not GOLDEN.heap(head) or memory_read("byte", head + 0x19) ~= 1 then return false end
                local node = memory_read("uintptr_t", head)
                if node == head then return true end
                return GOLDEN.heap(node) and memory_read("byte", node + 0x19) == 0 and memory_read("uintptr_t", node + 0x30) == 0
            end
        end
    end
    local player = LocalPlayer and tonumber(tostring(LocalPlayer.Address))
    if player then
        Checks.IdleInput = function(offset)
            local clock = GOLDEN.idleClock()
            return clock ~= nil and GOLDEN.idleFits(player, offset, clock)
        end
    end
    return Checks
end

function GOLDEN.findOffset(current, shift, from, to, step, works)
    if shift ~= 0 and works(current + shift) then return current + shift end
    if works(current) then return current end
    for offset = from or 0, to or -1, step or 4 do
        if works(offset) then return offset end
    end
end

function GOLDEN.mapKeys(Keys, shift)
    local O = GOLDEN.Offsets
    local Checks = GOLDEN.instanceChecks()
    for _, Entry in ipairs(Keys) do
        local key = Entry[1]
        local works = Checks[key]
        if not works then return false, key .. " has nothing to compare" end
        local ok, found = pcall(GOLDEN.findOffset, O[key], shift, Entry[2], Entry[3], Entry[4], works)
        if not (ok and found) then return false, key .. " not found" end
        O[key] = found
    end
    return true
end

function GOLDEN.mapValue()
    local old = GOLDEN.Offsets.ValueField
    local found, reason = GOLDEN.mapKeys({{"ValueField", 0x60, 0x140, 8}}, 0)
    GOLDEN.Map.Shift = GOLDEN.Offsets.ValueField - old
    return found, reason
end

function GOLDEN.mapGui()
    local old = GOLDEN.Offsets.GuiPosition
    local found, reason = GOLDEN.mapKeys({{"GuiPosition", 0x40, 0x400, 4}}, 0)
    if not found then return found, reason end
    local O, shift = GOLDEN.Offsets, GOLDEN.Offsets.GuiPosition - old
    O.GuiScale, O.GuiScaleSize = O.GuiScale + shift, O.GuiScaleSize + shift

    return GOLDEN.mapKeys({{"GuiVisible"}, {"GuiState"}}, shift)
end

function GOLDEN.mapParts()
    return GOLDEN.mapKeys({{"PartTransparency"}, {"PartShape"}}, GOLDEN.Map.Shift or 0)
end

function GOLDEN.mapPrompts()
    return GOLDEN.mapKeys({{"PromptDistance"}, {"PromptHold"}}, GOLDEN.Map.Shift or 0)
end

function GOLDEN.mapFocus()
    return GOLDEN.mapKeys({{"FocusMap", 0x200, 0x380, 8}}, GOLDEN.Map.Shift or 0)
end

function GOLDEN.mapIdle()
    local I = FARM.IDLE
    return GOLDEN.mapKeys({{"IdleInput", I.ScanFrom, I.ScanTo, 8}}, 0)
end

GOLDEN.Theo = {Url = "https://offsets.imtheo.lol/offsets.json", Keys = {
    {"ValueField", "Misc", "Value", "values"},
    {"GuiPosition", "GuiBase2D", "AbsolutePosition", "gui position"},
    {"GuiVisible", "GuiObject", "Visible", "gui visible"},
    {"PartTransparency", "BasePart", "Transparency", "part transparency"},
    {"PartShape", "BasePart", "Shape", "part shape"},
    {"Primitive", "BasePart", "Primitive", "character body"},
    {"PrimitivePosition", "Primitive", "Position", "body position"},
    {"PromptDistance", "ProximityPrompt", "MaxActivationDistance", "prompt distance"},
    {"PromptHold", "ProximityPrompt", "HoldDuration", "prompt hold"},
    {"Camera", "Camera", "Rotation", "camera"},
    {"MoveCheckA", "Humanoid", "Walkspeed", "walk speed"},
    {"MoveCheckB", "Humanoid", "WalkspeedCheck", "walk speed check"},
}}

function GOLDEN.theoEngine(Dump)
    local O = GOLDEN.Offsets
    local Engine = Dump.VisualEngine
    local global = type(Engine) == "table" and tonumber(Engine.Pointer)
    if not global then return nil end
    pcall(RENDER.setClear, false)
    local ok, found = pcall(function()
        local base = getbase()
        local engine = memory_read("uintptr_t", base + global)
        if not GOLDEN.heap(engine) or not GOLDEN.engineScreen(engine) then return false end
        local holder, color = GOLDEN.engineHolder(engine, O.EngineHolder)
        if not color then return false end
        O.EngineGlobal, O.EngineVtable, O.EngineHolder, O.EngineColor = global, memory_read("uintptr_t", engine) - base, holder, color
        return true
    end)
    return ok and found
end

function GOLDEN.theo()
    if not VantaUI.MemoryAccess() then VantaUI:Notify("Memory offsets", "Memory access is off.", 4) return end
    if GOLDEN.Busy or SWIMMER.Busy or GOLDEN.Map.TweenBusy then VantaUI:Notify("Memory offsets", "Busy, try again in a few seconds.", 4) return end
    if type(httpget) ~= "function" then VantaUI:Notify("Memory offsets", "This Matcha can't download files.", 4) return end
    if not GOLDEN.Map.Loaded then GOLDEN.loadMap() end
    GOLDEN.Busy = true
    VantaUI:Notify("Memory offsets", "Downloading imtheo's offsets.", 4)
    task.spawn(function()
        local ok, body = pcall(httpget, GOLDEN.Theo.Url .. "?v=" .. tostring(os.time()))
        local okJson, Data = pcall(function() return HttpService:JSONDecode(body) end)
        local Dump = ok and okJson and type(Data) == "table" and type(Data.Offsets) == "table" and Data.Offsets
        if not Dump then
            GOLDEN.Busy = false
            GOLDEN.setStatus("Failed", "could not download imtheo's offsets")
            VantaUI:Notify("Memory offsets", "Could not download imtheo's offsets. The site may be down or blocked.", 6)
            return
        end
        local O = GOLDEN.Offsets
        local Before = GOLDEN.snapshot()
        for _, Entry in ipairs(GOLDEN.Theo.Keys) do
            local Group = Dump[Entry[2]]
            local value = type(Group) == "table" and tonumber(Group[Entry[3]])
            if value and value > 0 then O[Entry[1]] = value end
        end
        local Checks = GOLDEN.instanceChecks()
        local used, Rejected = 0, {}
        for _, Entry in ipairs(GOLDEN.Theo.Keys) do
            local key = Entry[1]
            local works = Checks[key]
            local okCheck, good = pcall(function() return works and works(O[key]) end)
            if okCheck and good then
                if O[key] ~= Before[key] then used = used + 1 end
            else
                O[key] = Before[key]
                table.insert(Rejected, Entry[4])
            end
        end
        if GOLDEN.theoEngine(Dump) == false then table.insert(Rejected, "black background") end
        GOLDEN.applyEngine()
        GOLDEN.saveMap(true, true)
        GOLDEN.Busy = false
        GOLDEN.setStatus(#Rejected == 0 and "Success" or "Failed", "not confirmed: " .. table.concat(Rejected, ", "))
        local version = type(Data["Roblox Version"]) == "string" and Data["Roblox Version"] or "unknown version"
        local result = #Rejected == 0 and "Every offset confirmed in game." or ("Not confirmed, kept the old ones: " .. table.concat(Rejected, ", ") .. ".")
        VantaUI:Notify("Memory offsets", "imtheo (" .. version .. "): " .. used .. " offsets changed. " .. result, 9)
    end)
end

function GOLDEN.findOffsets()
    if not VantaUI.MemoryAccess() then VantaUI:Notify("Memory offsets", "Memory access is off.", 4) return end
    if GOLDEN.Busy or SWIMMER.Busy or GOLDEN.Map.TweenBusy then VantaUI:Notify("Memory offsets", "Busy, try again in a few seconds.", 4) return end
    if not GOLDEN.Map.Loaded then GOLDEN.loadMap() end
    GOLDEN.Busy = true
    VantaUI:Notify("Memory offsets", "Finding the offsets, Roblox may freeze for a few seconds.", 4)
    task.spawn(function()
        local Failures = GOLDEN.mapEngineAll(GOLDEN.CoreMaps)
        GOLDEN.saveMap(true, true)
        GOLDEN.Busy = false
        GOLDEN.setStatus(#Failures == 0 and "Success" or "Failed", table.concat(Failures, "; "))
        VantaUI:Notify("Memory offsets", #Failures == 0 and "Every offset found." or ("Not found: " .. table.concat(Failures, ", ") .. "."), 9)
    end)
end

GOLDEN.EngineMaps = {
    {Name = "values", Map = GOLDEN.mapValue},
    {Name = "gui", Map = GOLDEN.mapGui},
    {Name = "parts", Map = GOLDEN.mapParts},
    {Name = "prompts", Map = GOLDEN.mapPrompts},
    {Name = "typing check", Map = GOLDEN.mapFocus},
    {Name = "idle kick", Map = GOLDEN.mapIdle},
    {Name = "character body", Map = GOLDEN.mapBody},
    {Name = "walking", Map = GOLDEN.mapWalk},
    {Name = "quest text", Map = GOLDEN.mapText},
    {Name = "3D switch", Map = GOLDEN.mapRender},
    {Name = "camera", Map = GOLDEN.mapCamera},
    {Name = "black background", Map = GOLDEN.mapEngine},
}

GOLDEN.CoreMaps = {
    {Name = "values", Map = GOLDEN.mapValue},
    {Name = "gui", Map = GOLDEN.mapGui},
    {Name = "parts", Map = GOLDEN.mapParts},
    {Name = "prompts", Map = GOLDEN.mapPrompts},
    {Name = "typing check", Map = GOLDEN.mapFocus},
    {Name = "idle kick", Map = GOLDEN.mapIdle},
    {Name = "quest text", Map = GOLDEN.mapText},
    {Name = "3D switch", Map = GOLDEN.mapRender},
    {Name = "black background", Map = GOLDEN.mapEngine},
}

function GOLDEN.mapEngineAll(Maps)
    local Failures = {}
    for _, Entry in ipairs(Maps or GOLDEN.EngineMaps) do
        local ok, found, reason = pcall(Entry.Map)
        if not (ok and found) then table.insert(Failures, Entry.Name .. ": " .. tostring(ok and reason or found)) end
    end
    GOLDEN.applyEngine()
    return Failures
end

function GOLDEN.entries(key)
    GOLDEN.Cache = GOLDEN.Cache or {}
    GOLDEN.Cache[key] = GOLDEN.Cache[key] or GOLDEN.shared(key)
    return GOLDEN.Cache[key]
end

function GOLDEN.fields(current, mode, full, last)
    local List = {{Offset = current, Mode = mode or 0}}
    if not full then return List end
    for offset = 0x08, last or 0xC8, 8 do
        for encoding = 0, 3 do table.insert(List, {Offset = offset, Mode = encoding}) end
    end
    return List
end

function GOLDEN.counts(current, full)
    local List = {current}
    if not full then return List end
    for offset = 0x08, 0xFC, 4 do table.insert(List, offset) end
    return List
end

function GOLDEN.ints(proto)
    local Values = {}
    for offset = 0x08, 0xFC, 4 do Values[offset] = memory_read("int", proto + offset) end
    return Values
end

function GOLDEN.scanConstants(base, limit)
    local O = GOLDEN.Offsets
    local found
    for index = 0, limit - 1 do
        local slot = base + index * 16
        local tag = memory_read("int", slot + O.ValueTag)
        if not tag or tag < 0 or tag > 31 then return index, found end
        if tag == O.StringTag or tag == O.FunctionTag then
            local value = memory_read("uintptr_t", slot)
            if not GOLDEN.heap(value) or memory_read("byte", value + O.Tag) ~= tag then return index, found end
            if not found and tag == O.StringTag and GOLDEN.text(value) == "noinput" then found = index end
        end
    end
    return limit, found
end

function GOLDEN.mapConstants(Protos, Ints, full)
    local O = GOLDEN.Offsets
    local Best
    for _, Field in ipairs(GOLDEN.fields(O.Constants, O.Encoding.Constants, full)) do
        local Lengths = {}
        for index, proto in ipairs(Protos) do
            local base = GOLDEN.pointer(proto + Field.Offset, Field.Mode)
            if not GOLDEN.heap(base) then Lengths = nil break end
            local length, found = GOLDEN.scanConstants(base, 1024)
            if index <= 2 and not found then Lengths = nil break end
            Lengths[index] = {Length = length, Minimum = index <= 2 and found + 1 or 1}
        end
        for _, offset in ipairs(Lengths and GOLDEN.counts(O.ConstantCount, full) or {}) do
            local total = 0
            for index = 1, #Protos do
                local count = Ints[index][offset]
                if not count or count < Lengths[index].Minimum or count > Lengths[index].Length then total = nil break end
                total = total + count
            end
            if total and (not Best or total > Best.Total) then Best = {Total = total, Offset = Field.Offset, Mode = Field.Mode, Count = offset} end
        end
        if full then task.wait() end
    end
    if not Best then return false end
    O.Constants, O.Encoding.Constants, O.ConstantCount = Best.Offset, Best.Mode, Best.Count
    return true
end

function GOLDEN.mapChildren(Protos, Ints, full)
    local O = GOLDEN.Offsets
    local Best
    for _, Field in ipairs(GOLDEN.fields(O.Children, O.Encoding.Children, full)) do
        local Lengths = {}
        for index, proto in ipairs(Protos) do
            local base = GOLDEN.pointer(proto + Field.Offset, Field.Mode)
            local length = 0
            if not GOLDEN.heap(base) and index == 2 then Lengths = nil break end
            while GOLDEN.heap(base) and length < 256 do
                local child = memory_read("uintptr_t", base + length * 8)
                if not GOLDEN.heap(child) or memory_read("byte", child + O.Tag) ~= O.ProtoTag then break end
                length = length + 1
            end
            Lengths[index] = length
        end
        for _, offset in ipairs(Lengths and Lengths[2] >= 2 and GOLDEN.counts(O.ChildCount, full) or {}) do
            local total = offset ~= O.ConstantCount and 0 or nil
            for index = 1, total and #Protos or 0 do
                local count = Ints[index][offset]
                if not count or count < 0 or count > Lengths[index] or (index == 2 and count < 2) then total = nil break end
                total = total + count
            end
            if total and (not Best or total > Best.Total) then Best = {Total = total, Offset = Field.Offset, Mode = Field.Mode, Count = offset} end
        end
        if full then task.wait() end
    end
    if not Best then return false end
    O.Children, O.Encoding.Children, O.ChildCount = Best.Offset, Best.Mode, Best.Count
    return true
end

function GOLDEN.mapCode(Protos, Ints, full)
    local O = GOLDEN.Offsets
    local Found = {}
    for _, Field in ipairs(GOLDEN.fields(O.Code, O.Encoding.Code, full)) do
        local Bases = {}
        for index, proto in ipairs(Protos) do
            local base = GOLDEN.pointer(proto + Field.Offset, Field.Mode)
            if not GOLDEN.heap(base) or (base >= proto and base < proto + 0x200) then Bases = nil break end
            Bases[index] = base
        end
        for _, offset in ipairs(Bases and GOLDEN.counts(O.CodeSize, full) or {}) do
            local last = offset ~= O.ConstantCount and offset ~= O.ChildCount and -1 or nil
            local Sizes, distinct = {}, 0
            for index = 1, last and #Protos or 0 do
                local size = Ints[index][offset]
                local word = size and size >= 1 and size <= 65536 and memory_read("int", Bases[index] + (size - 1) * 4)
                local operation = word and word ~= 0 and word % 256
                if not operation or (last ~= -1 and operation ~= last) then last = nil break end
                last = operation
                if not Sizes[size] then Sizes[size], distinct = true, distinct + 1 end
            end
            if last and distinct >= 3 then table.insert(Found, {Offset = Field.Offset, Mode = Field.Mode, Size = offset}) end
        end
        if full then task.wait() end
    end
    local Choice = Found[1]
    if not Choice then return false end
    for _, Candidate in ipairs(Found) do
        for index = 1, #Protos do
            if Ints[index][Candidate.Size] ~= Ints[index][Choice.Size] then return false end
        end
    end
    O.Code, O.Encoding.Code, O.CodeSize = Choice.Offset, Choice.Mode, Choice.Size
    return true
end

function GOLDEN.mapProto(Protos, full)
    local Ints = {}
    for index, proto in ipairs(Protos) do Ints[index] = GOLDEN.ints(proto) end
    if not GOLDEN.mapConstants(Protos, Ints, full) then return false end
    if not GOLDEN.mapChildren(Protos, Ints, full) then return false end
    local All, AllInts = {}, {}
    for index, proto in ipairs(Protos) do
        table.insert(All, proto)
        table.insert(AllInts, Ints[index])
    end
    for index = 2, #Protos do
        for _, child in ipairs(GOLDEN.children(Protos[index])) do
            if #All < 40 then
                table.insert(All, child)
                table.insert(AllInts, GOLDEN.ints(child))
            end
        end
    end
    return GOLDEN.mapCode(All, AllInts, full)
end

function GOLDEN.findLuau(force)
    local reason = "skill check scripts not found"
    for _, Invoke in ipairs(GOLDEN.entries("handleInvoke")) do
        local found, why = GOLDEN.findLuauFrom(Invoke, force)
        if found then return true end
        if reason == "skill check scripts not found" then reason = why end
    end
    return false, reason
end

function GOLDEN.findLuauFrom(Invoke, force)
    local O = GOLDEN.Offsets
    if not (Invoke and Invoke.addr and Invoke.vtt) then return false, "skill check scripts not found" end
    local functionTag = Invoke.vtt
    local Entries = {Invoke}
    for _, Entry in ipairs(GOLDEN.entries("HandleSkillCheck")) do
        if Entry.vtt == functionTag and Entry.addr then table.insert(Entries, Entry) end
    end
    if #Entries < 3 then return false, "skill check scripts not found" end
    local Closures = {}
    for index, Entry in ipairs(Entries) do
        Closures[index] = memory_read("uintptr_t", Entry.addr)
        if not GOLDEN.heap(Closures[index]) then return false, "Luau object layout not recognised" end
    end
    local valueTag
    for _, offset in ipairs({12, 8}) do
        local match = true
        for _, Entry in ipairs(Entries) do
            if memory_read("int", Entry.addr + offset) ~= functionTag then match = false break end
        end
        if match then valueTag = offset break end
    end
    if not valueTag then return false, "Luau object layout not recognised" end
    local tag
    for index = 0, 3 do
        local match = true
        for _, closure in ipairs(Closures) do
            if memory_read("byte", closure + index) ~= functionTag then match = false break end
        end
        if match and tag then return false, "Luau object layout not recognised" end
        if match then tag = index end
    end
    if not tag then return false, "Luau object layout not recognised" end
    local key, other = memory_read("uintptr_t", Invoke.addr + 16), memory_read("uintptr_t", Entries[2].addr + 16)
    if not (GOLDEN.heap(key) and GOLDEN.heap(other)) then return false, "Luau object layout not recognised" end
    local stringTag = memory_read("byte", key + tag)
    local textOffset, lengthOffset
    for offset = 8, 64, 4 do
        if memory_read("string", key + offset) == "handleInvoke" then textOffset = offset break end
    end
    if not textOffset then return false, "Luau object layout not recognised" end
    for offset = textOffset - 4, 4, -4 do
        if memory_read("int", key + offset) == 12 then lengthOffset = offset break end
    end
    if not lengthOffset or memory_read("byte", other + tag) ~= stringTag or memory_read("int", other + lengthOffset) ~= 16 or memory_read("string", other + textOffset) ~= "HandleSkillCheck" then return false, "Luau object layout not recognised" end
    local nups
    for index = tag + 1, 7 do
        if memory_read("byte", Closures[1] + index) == GOLDEN.Counts.Invoke then
            local Seen = {}
            for position = 2, #Closures do Seen[memory_read("byte", Closures[position] + index)] = true end
            if Seen[GOLDEN.Counts.Treadmill] and Seen[GOLDEN.Counts.Circle] then nups = index break end
        end
    end
    if not nups then return false, "Luau object layout not recognised" end
    local upvalues
    for offset = 0x10, 0x48, 8 do
        local match = memory_read("int", Closures[1] + offset + (GOLDEN.Counts.Invoke - 1) * 16 + valueTag) == functionTag
        for _, closure in ipairs(match and Closures or {}) do
            for index = 0, memory_read("byte", closure + nups) - 1 do
                local value = memory_read("int", closure + offset + index * 16 + valueTag)
                if not value or value < 0 or value > 31 then match = false break end
            end
            if not match then break end
        end
        if match then upvalues = offset break end
    end
    if not upvalues then return false, "Luau object layout not recognised" end
    O.Tag, O.ValueTag, O.FunctionTag, O.StringTag, O.StringText, O.StringLength, O.Nups, O.Upvalues, O.Upvalue = tag, valueTag, functionTag, stringTag, textOffset, lengthOffset, nups, upvalues, upvalues + (GOLDEN.Counts.Invoke - 1) * 16
    local check = memory_read("uintptr_t", Closures[1] + O.Upvalue)
    if not GOLDEN.heap(check) or memory_read("byte", check + tag) ~= functionTag then return false, "Luau object layout not recognised" end
    local Owners = {Closures[1], check}
    for position = 2, #Closures do table.insert(Owners, Closures[position]) end
    for _, full in ipairs(force and {true} or {false, true}) do
        for _, Field in ipairs(GOLDEN.fields(O.Proto, O.Encoding.Proto, full, upvalues - 8)) do
            local Protos, protoTag = {}, nil
            for index, owner in ipairs(Owners) do
                local proto = GOLDEN.pointer(owner + Field.Offset, Field.Mode)
                local kind = GOLDEN.heap(proto) and memory_read("byte", proto + tag)
                if not kind or (protoTag and kind ~= protoTag) then Protos = nil break end
                protoTag = kind
                Protos[index] = proto
            end
            if Protos and protoTag ~= functionTag and protoTag ~= stringTag then
                O.ProtoTag = protoTag
                if GOLDEN.mapProto(Protos, full) then
                    O.Proto, O.Encoding.Proto = Field.Offset, Field.Mode
                    return true
                end
            end
        end
    end
    return false, "function layout not found"
end

function GOLDEN.mapLuau(force)
    local Previous, mapped = GOLDEN.snapshot(), GOLDEN.Map.Luau
    local ok, found, reason = pcall(GOLDEN.findLuau, force)
    reason = ok and reason or "error: " .. tostring(found):sub(1, 60)
    found = ok and found == true
    if not found then GOLDEN.apply(Previous) end
    GOLDEN.Map.Luau = found or mapped
    GOLDEN.Map.Verified = found or GOLDEN.Map.Verified
    return found, reason
end

function GOLDEN.service()
    if GOLDEN.Service then return GOLDEN.Service end
    for _, Service in ipairs(game:GetChildren()) do
        if Service.ClassName == "TweenService" then GOLDEN.Service = tonumber(Service.Address) break end
    end
    return GOLDEN.Service
end

function GOLDEN.className(address)
    local descriptor = memory_read("uintptr_t", address + 0x18)
    if not descriptor or descriptor < 0x10000 then return nil end
    local name = memory_read("uintptr_t", descriptor + 8)
    if not name or name < 0x10000 then return nil end
    local text = memory_read("string", name)
    if type(text) ~= "string" or #text < 2 or #text > 40 or not text:match("^%a+$") then return nil end
    return text
end

function GOLDEN.tweens(service, offset)
    local first, last = memory_read("uintptr_t", service + offset), memory_read("uintptr_t", service + offset + 8)
    if not (GOLDEN.heap(first) and GOLDEN.heap(last)) or last <= first or (last - first) % 16 ~= 0 or last - first > 16 * 512 then return nil end
    local List = {}
    for entry = first, last - 16, 16 do
        local tween = memory_read("uintptr_t", entry)
        if not GOLDEN.heap(tween) or GOLDEN.className(tween) ~= "Tween" then return nil end
        table.insert(List, tween)
    end
    return List
end

function GOLDEN.findTween(force)
    local O = GOLDEN.Offsets
    local service = GOLDEN.service()
    if not service then return false, "TweenService not found" end
    local listOffset, Tweens = O.TweenList, GOLDEN.tweens(service, O.TweenList)
    for offset = 0x40, Tweens and 0 or 0x400, 8 do
        Tweens = GOLDEN.tweens(service, offset)
        if Tweens then listOffset = offset break end
    end
    if not Tweens then return false, "no animations playing" end
    local Samples = {}
    for index = 1, math.min(#Tweens, 6) do
        local Floats = {}
        for offset = 0x40, 0x300, 4 do Floats[offset] = memory_read("float", Tweens[index] + offset) end
        Samples[index] = {Tween = Tweens[index], Before = Floats}
    end
    task.wait(0.2)
    local Present, Alive = {}, {}
    for _, tween in ipairs(GOLDEN.tweens(service, listOffset) or {}) do Present[tween] = true end
    for _, Sample in ipairs(Samples) do
        if Present[Sample.Tween] then
            Sample.After = {}
            for offset = 0x40, 0x300, 4 do Sample.After[offset] = memory_read("float", Sample.Tween + offset) end
            table.insert(Alive, Sample)
        end
    end
    if #Alive < 1 then return false, "animations ended while sampling" end
    local function passes(test, offset, share)
        if offset < 0x40 or offset > 0x300 then return false end
        local count = 0
        for _, Sample in ipairs(Alive) do
            if test(Sample, offset) then count = count + 1 end
        end
        return count >= math.max(1, math.ceil(#Alive * (share or 1)))
    end
    local function targets(Sample, offset)
        local pointer = memory_read("uintptr_t", Sample.Tween + offset)
        if not GOLDEN.heap(pointer) or pointer == Sample.Tween then return false end
        local name = GOLDEN.className(pointer)
        return name ~= nil and name ~= "Tween" and name ~= "TweenService"
    end
    local function elapses(Sample, offset)
        local before, after = Sample.Before[offset], Sample.After[offset]
        return before ~= nil and after ~= nil and before >= 0 and after - before >= 0.05 and after - before <= 2 and after < 3600
    end
    local function lasts(elapsed)
        return function(Sample, offset)
            local before, after = Sample.Before[offset], Sample.After[offset]
            return before ~= nil and before == after and before > 0 and before < 3600 and offset ~= elapsed
        end
    end
    local function unique(test, step, share)
        local found
        for offset = 0x40, #Alive >= 2 and 0x300 or 0, step do
            if passes(test, offset, share) then
                if found then return nil end
                found = offset
            end
        end
        return found
    end
    local target, elapsed, duration
    for shift = 0, 0x80, 4 do
        for _, delta in ipairs(shift == 0 and {0} or {shift, -shift}) do
            if not target and (O.TweenTarget + delta) % 8 == 0 and passes(targets, O.TweenTarget + delta) and passes(elapses, O.TweenElapsed + delta, 0.6) and passes(lasts(O.TweenElapsed + delta), O.TweenTime + delta) then
                target, elapsed, duration = O.TweenTarget + delta, O.TweenElapsed + delta, O.TweenTime + delta
            end
        end
    end
    if not target then
        target = passes(targets, O.TweenTarget) and O.TweenTarget or unique(targets, 8)
        elapsed = passes(elapses, O.TweenElapsed, 0.6) and O.TweenElapsed or unique(elapses, 4, 0.6)
        duration = elapsed and (passes(lasts(elapsed), O.TweenTime) and O.TweenTime or unique(lasts(elapsed), 4))
    end
    if not (target and elapsed and duration) then return false, "tween fields not found" end
    O.TweenList, O.TweenTarget, O.TweenElapsed, O.TweenTime = listOffset, target, elapsed, duration
    return true
end

function GOLDEN.mapTween(force)
    local ok, found, reason = pcall(GOLDEN.findTween, force)
    reason = ok and reason or "error: " .. tostring(found):sub(1, 60)
    found = ok and found == true
    GOLDEN.Map.Tween = found or GOLDEN.Map.Tween
    return found, reason
end

function GOLDEN.queueTween()
    local Map, now = GOLDEN.Map, tick()
    if Map.TweenBusy or GOLDEN.Busy or now < Map.TweenNext or (Map.TweenTries or 0) >= 3 or not VantaUI.MemoryAccess() then return end
    Map.TweenTries = (Map.TweenTries or 0) + 1
    Map.TweenNext = now + 20
    Map.TweenBusy = true
    task.spawn(function()
        local started = os.clock()
        FARM.debugNote("TASK golden tween remap start")
        local Before = GOLDEN.snapshot()
        local found = GOLDEN.mapTween(false)
        FARM.debugNote(string.format("TASK golden tween remap end %.0f ms, found=%s", (os.clock() - started) * 1000, tostring(found)))
        if found then
            local changed = GOLDEN.changed(Before)
            GOLDEN.saveMap(changed)
            if changed or Map.State == "Failed" then GOLDEN.setStatus(changed and "Success" or nil) end
        end
        Map.TweenBusy = false
    end)
end

function GOLDEN.needsRemap()
    local Map = GOLDEN.Map
    if PLACE_MODE ~= "main" or not (SETTINGS.alwaysGolden or SETTINGS.betterBarnaby) then return false end
    if SETTINGS.autoRemap then return Map.State == "Failed" end
    if GOLDEN.Busy or Map.State == "Success" or not VantaUI.MemoryAccess() then return false end
    if not Map.Loaded then GOLDEN.loadMap() end
    if not Map.SavedBuild then return false end
    return not Map.Works or Map.SavedBuild ~= GOLDEN.build()
end

function GOLDEN.closeRemapDialog()
    local Dialog = GOLDEN.RemapDialog
    GOLDEN.RemapDialog = false
    if Dialog then pcall(function() Dialog:Destroy() end) end
end

function GOLDEN.warnRemap()
    if GOLDEN.RemapDialog ~= nil or not GOLDEN.needsRemap() then return end
    local Dialog, Body = UI.dialog("Remap Required", "Dandy's World", "ROBLOX UPDATED", Vector2.new(460, 210), GOLDEN.closeRemapDialog)
    GOLDEN.RemapDialog = Dialog
    Body:AddParagraph({Content = "Remapping is required! Go to Memory, press a button \"Full remap (experimental features)\"."})
    Body:AddButton({Title = "Remap now", Primary = true, Callback = function()
        GOLDEN.closeRemapDialog()
        GOLDEN.remap()
    end})
    Body:AddButton({Title = "OK", Callback = GOLDEN.closeRemapDialog})
end

function GOLDEN.remapState()
    local Map = GOLDEN.Map
    if GOLDEN.Busy then return "Waiting", "Remapping the offsets." end
    if Map.State == "Failed" and not Map.Luau then return "Not working", tostring(Map.Reason) end
    if Map.SavedBuild and (not Map.Works or Map.SavedBuild ~= GOLDEN.build()) and Map.State ~= "Success" then return "Requires a remap", "Roblox updated since the last remap." end
    return nil
end

function GOLDEN.goldenStatus()
    if not SETTINGS.alwaysGolden then return "Off", "" end
    if PLACE_MODE ~= "main" then return "Waiting", "Checked in the game." end
    local state, detail = GOLDEN.remapState()
    if state then return state, detail end
    local Found, Missing = {}, {}
    for _, Part in ipairs({{"bar", GOLDEN.Ready}, {"circle", GOLDEN.CircleReady}, {"treadmill", GOLDEN.TreadReady}}) do
        table.insert(Part[2] and Found or Missing, Part[1])
    end
    if #Missing == 0 then return GOLDEN.Map.State == "Success" and "Working (remapped)" or "Working", "Bar, circle and treadmill found." end
    if #Found > 0 then return "Partly working", "Missing: " .. table.concat(Missing, ", ") .. "." end
    if GOLDEN.Attempts >= GOLDEN.MaxAttempts then return "Not working", "Skill check code not found." end
    return "Waiting", "Sets up in the background."
end

function GOLDEN.barnabyStatus()
    if not SETTINGS.betterBarnaby then return "Off", "" end
    local state, detail = GOLDEN.remapState()
    if state then return state, detail end
    if SWIMMER.Ready then return GOLDEN.Map.State == "Success" and "Working (remapped)" or "Working", "Barnaby code found." end
    if SWIMMER.Attempts >= 3 then return "Not working", "Barnaby code not found." end
    return "Waiting", "Sets up when the Barnaby minigame starts."
end

function GOLDEN.staminaStatus()
    if not SETTINGS.infiniteStamina then return "Off", "" end
    if PLACE_MODE ~= "main" then return "Waiting", "Checked in the game." end
    local state, detail = GOLDEN.remapState()
    if state then return state, detail end
    if STAMINA.Ready then
        if FARM.active then return "Waiting", "Paused while auto-farming." end
        if STAMINA.OnMachine then return "Waiting", "Paused while you are on a machine." end
        return GOLDEN.Map.State == "Success" and "Working (remapped)" or "Working", "Sprint code found."
    end
    if STAMINA.Attempts >= 3 then return "Not working", "Sprint code not found." end
    return "Waiting", "Sets up in the background."
end

function GOLDEN.promptStatus()
    if FARM.nativePrompt() then return "Working", "Hybrid Mode uses Matcha's fireproximityprompt." end
    local Fire = FireProximityPrompt
    if not Fire then return "Not working", "FireProximityPrompt.lua did not load." end
    if not SETTINGS.farmHookPrompts then return "Off", "" end
    if PLACE_MODE ~= "main" then return "Waiting", "Checked in the game." end
    if FARM.promptHookReady() then
        local Last = Fire.Last
        if Last and not Last.Success then return "Partly working", "Last use failed: " .. tostring(Last.Problem) end
        return "Working", Last and "Last use worked." or "Prompt handler found."
    end
    if Fire.Preparing then return "Waiting", "Setting up." end
    if Fire.SetupProblem then return "Not working", Fire.SetupProblem end
    return "Waiting", "Sets up on the first prompt."
end

function GOLDEN.bodyStatus(key)
    local root = PLACE_MODE == "main" and UI.myPart("HumanoidRootPart")
    if not root then return "Waiting", "Checked while your character is alive." end
    if FARM.memoryWriteBlocked() then return "Waiting", "Memory writes are paused right now." end
    local ok, address = pcall(FARM.bodyAddress, root)
    if ok and address then return "Working", "Character body found." end
    return "Not working", "Character body layout check failed."
end

function GOLDEN.walkStatus()
    local humanoid = PLACE_MODE == "main" and UI.myPart("Humanoid")
    if not humanoid then return "Waiting", "Checked while your character is alive." end
    local R = FARM.RUN
    local ok, works = pcall(function()
        local address = humanoid.Address
        local first = memory_read("float", address + R.MoveCheck[1])
        return first ~= nil and first == memory_read("float", address + R.MoveCheck[2]) and first >= 0 and first <= 100
    end)
    if ok and works then return "Working", "Movement fields found." end
    return "Not working", "Movement layout check failed."
end

function GOLDEN.renderStatus()
    local okRender, render = pcall(RENDER.address)
    local okClear, clear = pcall(RENDER.clearAddress)
    render, clear = okRender and render, okClear and clear
    if render and clear then return "Working", "Render switch and background found." end
    if render then return "Partly working", "Background colour not found." end
    return "Not working", "Render switch not found."
end

function GOLDEN.textStatus()
    local Status = GOLDEN.Status
    local Label = Status.Label
    if not (Label and Label.Parent) then
        Label = nil
        local Gui = UI.playerGui()
        local Screen = Gui and Gui:FindFirstChild("ScreenGui")
        for _, Child in ipairs(Screen and Screen:GetDescendants() or {}) do
            if Child.ClassName == "TextLabel" then
                local ok, text = pcall(function() return Child.Text end)
                if ok and type(text) == "string" and #text > 3 and text ~= "failed to fetch text" then Label = Child break end
            end
        end
        Status.Label = Label
    end
    if not Label then return "Waiting", "No text found to compare." end
    local ok, text = pcall(function() return Label.Text end)
    local read = FARM.MASTERY.text(Label)
    if ok and read == text then return "Working", "Quest text is readable." end
    return "Not working", "Quest text offset is wrong."
end

GOLDEN.Status.List = {
    {Name = "Always hit Golden", Check = GOLDEN.goldenStatus},
    {Name = "Better Auto Barnaby", Check = GOLDEN.barnabyStatus},
    {Name = "Infinite Stamina", Check = GOLDEN.staminaStatus},
    {Name = "Hook Proximity Prompts", Check = GOLDEN.promptStatus},
    {Name = "Write Position using memory", Check = function() return GOLDEN.bodyStatus("farmMemoryPosition") end},
    {Name = "Turn the character instead of the camera", Check = function() return GOLDEN.bodyStatus("farmTurnBody") end},
    {Name = "Walk using memory", Check = GOLDEN.walkStatus},
}

GOLDEN.Core = {At = 0, Every = 15, Rebuild = 0, Building = false, Text = nil, List = {
    {Name = "Values", Keys = {"ValueField"}},
    {Name = "GUI", Keys = {"GuiPosition", "GuiVisible", "GuiState"}},
    {Name = "Parts", Keys = {"PartTransparency", "PartShape"}},
    {Name = "Prompts", Keys = {"PromptDistance", "PromptHold"}},
    {Name = "Typing check", Keys = {"FocusMap"}},
    {Name = "Disable idle kick", Keys = {"IdleInput"}},
    {Name = "Quest text", Check = GOLDEN.textStatus},
    {Name = "Disable 3D", Check = GOLDEN.renderStatus},
}}

function GOLDEN.updateCore(now)
    local Core = GOLDEN.Core
    if not (Core.Label and Core.Label.SetContent) or now < Core.At or GOLDEN.Busy then return end
    Core.At = now + Core.Every
    local text, color
    if not VantaUI.MemoryAccess() then
        text, color = "Memory access is off.", GOLDEN.Status.Colors.Broken
    else
        local O = GOLDEN.Offsets
        local Checks = Core.Checks
        local okAlive, alive = pcall(function() return Checks and Checks.Alive() end)
        if not (okAlive and alive) or now >= Core.Rebuild then
            if Core.Building then return end
            Core.Building = true
            task.spawn(function()
                local ok, Built = pcall(GOLDEN.instanceChecks, true)
                Core.Checks, Core.Rebuild, Core.Building, Core.At = ok and Built or {Alive = function() return true end}, now + 120, false, 0
            end)
            return
        end
        local Groups = {}
        for _, Entry in ipairs(Core.List) do
            local state = "Working"
            if Entry.Check then
                local ok, result = pcall(Entry.Check)
                state = ok and result or "Not working"
                if state == "Working (remapped)" then state = "Working" end
            else
                for _, key in ipairs(Entry.Keys) do
                    local works = Checks[key]
                    if not works then
                        state = "Waiting"
                    else
                        local ok, good = pcall(works, O[key])
                        if not (ok and good) then state = "Not working" break end
                    end
                end
            end
            if state ~= "Off" then
                Groups[state] = Groups[state] or {}
                table.insert(Groups[state], Entry.Name)
            end
        end
        local Lines = {}
        for _, state in ipairs({"Not working", "Partly working", "Waiting", "Working"}) do
            if Groups[state] then table.insert(Lines, state .. ": " .. table.concat(Groups[state], ", ")) end
        end
        local Colors = GOLDEN.Status.Colors
        text = table.concat(Lines, "\n")
        color = Groups["Not working"] and Colors.Broken or Groups["Partly working"] and Colors.Partly or Groups.Waiting and Colors.Waiting or Colors.Working
    end
    if Core.Text == text then return end
    Core.Text = text
    Core.Label:SetContent(text)
    if Core.Label.SetColor then Core.Label:SetColor(color) end
end

function GOLDEN.updateStatus(now)
    local Status = GOLDEN.Status
    if #Status.Rows == 0 or now < Status.At then return end
    Status.At = now + Status.Every
    local memory = VantaUI.MemoryAccess()
    local counts = {Working = 0, Total = 0}
    for index, Entry in ipairs(Status.List) do
        local Row = Status.Rows[index]
        local ok, state, detail = true, "Not working", "Memory access is off."
        if memory then ok, state, detail = pcall(Entry.Check) end
        if not ok then state, detail = "Not working", "Check failed: " .. tostring(state):sub(1, 60) end
        local text = state .. "\n" .. tostring(detail or "")
        if Row and Row.Text ~= text then
            Row.Text = text
            Row.Element:SetContent(text)
            local Colors = Status.Colors
            local color = (state == "Working" and Colors.Working) or (state == "Working (remapped)" and Colors.Remapped) or ((state == "Partly working" or state == "Requires a remap") and Colors.Partly) or (state == "Not working" and Colors.Broken) or (state == "Waiting" and Colors.Waiting) or nil
            if Row.Element.SetColor then Row.Element:SetColor(color, 1) end
        end
        if state ~= "Off" then
            counts.Total = counts.Total + 1
            if state == "Working" or state == "Working (remapped)" then counts.Working = counts.Working + 1 end
        end
    end
    if Status.Footer then
        local Map = GOLDEN.Map
        local build = memory and GOLDEN.build()
        local match = Map.SavedBuild and build and (Map.SavedBuild ~= build and "Roblox updated since the last remap." or nil) or (not Map.SavedBuild and "No remap saved yet." or nil)
        local footer = counts.Working .. " of " .. counts.Total .. " enabled features working." .. (match and "\n" .. match or "")
        if Status.FooterText ~= footer then
            Status.FooterText = footer
            Status.Footer:SetContent(footer)
        end
    end
end

function GOLDEN.prepare(now)
    local Map = GOLDEN.Map
    GOLDEN.warnRemap()
    GOLDEN.updateStatus(now)
    GOLDEN.updateCore(now)
    if now >= Map.StatusAt then
        Map.StatusAt = now + 30
        GOLDEN.showStatus()
    end
    local lobby = PLACE_MODE == "lobby" and SETTINGS.betterBarnaby
    if not ((SETTINGS.alwaysGolden or SETTINGS.betterBarnaby) and PLACE_MODE == "main" or lobby) then return end
    if GOLDEN.Busy or SWIMMER.Busy or not VantaUI.MemoryAccess() then return end
    if not Map.Loaded then GOLDEN.loadMap() end
    if not SETTINGS.autoRemap then
        Map.Luau, Map.Tween = true, true
        return
    end
    if not Map.Verified and Map.Works and Map.SavedBuild and Map.SavedBuild == GOLDEN.build() then
        Map.Verified, Map.Luau = true, true
        if Map.TweenSaved then Map.Tween = true end
        FARM.debugNote("golden offsets: saved map matches this client build, skipped the scan")
    end
    if Map.Verified then
        if SETTINGS.alwaysGolden and not Map.Tween and not lobby then GOLDEN.queueTween() end
        return
    end
    if lobby then return end
    Map.NextTry = Map.NextTry or now + 10
    if now < Map.NextTry or Map.Tries >= 3 or Map.Waits >= 15 then return end
    Map.NextTry = now + 20
    GOLDEN.Busy = true
    task.spawn(function()
        local started = os.clock()
        FARM.debugNote("TASK golden offset remap start")
        GOLDEN.Cache = {}
        local Before = GOLDEN.snapshot()
        local luau, reason = GOLDEN.mapLuau(false)
        FARM.debugNote(string.format("TASK golden offset remap luau %.0f ms, ok=%s %s", (os.clock() - started) * 1000, tostring(luau), tostring(reason)))
        local missing = reason == "skill check scripts not found"
        if missing then Map.Waits = Map.Waits + 1 else Map.Tries = Map.Tries + 1 end
        if luau then
            local tween, tweenReason = GOLDEN.mapTween(false)
            local Engine = GOLDEN.mapEngineAll()
            if #Engine > 0 then FARM.debugNote("engine offsets not found: " .. table.concat(Engine, ", ")) end
            local changed = GOLDEN.changed(Before)
            GOLDEN.saveMap(changed)
            if tween or tweenReason ~= "tween fields not found" then
                GOLDEN.setStatus(changed and "Success" or nil)
            else
                GOLDEN.setStatus("Failed", "tween offsets: " .. tweenReason .. ", retrying during skill checks")
            end
        elseif not missing then
            GOLDEN.setStatus("Failed", "Golden and Barnaby offsets: " .. reason)
        end
        if not luau and not missing and Map.Tries >= 3 then
            VantaUI:Notify("Memory offsets", "Could not find the memory offsets, so Always hit Golden and Better Barnaby stay off. Press Full remap (experimental features) to try again.", 8)
        end
        if not SETTINGS.alwaysGolden then GOLDEN.Cache = nil end
        GOLDEN.Busy = false
    end)
end

function GOLDEN.remap()
    if PLACE_MODE ~= "main" then GOLDEN.setStatus("Lobby") return end
    if not VantaUI.MemoryAccess() then VantaUI:Notify("Memory offsets", "Memory access is off.", 4) return end
    if GOLDEN.Busy or SWIMMER.Busy or GOLDEN.Map.TweenBusy then VantaUI:Notify("Memory offsets", "Busy, try again in a few seconds.", 4) return end
    if not GOLDEN.Map.Loaded then GOLDEN.loadMap() end
    GOLDEN.Busy = true
    VantaUI:Notify("Memory offsets", "Remapping, Roblox may freeze for a few seconds.", 4)
    task.spawn(function()
        GOLDEN.Cache = {}
        local luau, luauReason = GOLDEN.mapLuau(true)
        local tween, tweenReason = GOLDEN.mapTween(true)
        local Engine = GOLDEN.mapEngineAll()
        GOLDEN.saveMap(true)
        local Failures = {}
        if not luau then table.insert(Failures, "Golden and Barnaby offsets: " .. luauReason) end
        if not tween then table.insert(Failures, "tween offsets: " .. tweenReason) end
        for _, failure in ipairs(Engine) do table.insert(Failures, failure) end
        GOLDEN.setStatus(#Failures == 0 and "Success" or "Failed", table.concat(Failures, "; "))
        GOLDEN.Cache = nil
        GOLDEN.Map.Tries, GOLDEN.Map.Waits, GOLDEN.Map.NextTry, GOLDEN.Map.TweenNext = 0, 0, 0, 0
        GOLDEN.Attempts, GOLDEN.NextScan = 0, 0
        SWIMMER.Attempts, SWIMMER.NextScan = 0, 0
        STAMINA.Attempts, STAMINA.NextScan = 0, 0
        GOLDEN.Busy = false
        local skill = luau and "Skill check and Barnaby offsets found." or "Skill check and Barnaby offsets not found, those features stay off."
        local engine = tween and "Tween offsets found." or "Tween offsets not found yet, retrying during skill checks."
        local others = #Engine == 0 and "Every other offset found." or ("Not found: " .. table.concat(Engine, ", ") .. ".")
        VantaUI:Notify("Memory offsets", skill .. " " .. engine .. " " .. others, 9)
    end)
end

function GOLDEN.update(now)
    if not SETTINGS.alwaysGolden then
        if GOLDEN.Busy then return end
        if GOLDEN.Ready or GOLDEN.CircleReady or GOLDEN.TreadReady then GOLDEN.restore() end
        GOLDEN.Attempts = 0
        GOLDEN.NextScan = 0
        return
    end
    if PLACE_MODE ~= "main" or GOLDEN.Busy then return end
    if not VantaUI.MemoryAccess() then return end
    if (not GOLDEN.Ready or not GOLDEN.CircleReady or not GOLDEN.TreadReady) and GOLDEN.Map.Luau and now >= GOLDEN.NextScan and GOLDEN.Attempts < GOLDEN.MaxAttempts then
        GOLDEN.NextScan = now + GOLDEN.RetryDelay
        GOLDEN.Attempts = GOLDEN.Attempts + 1
        GOLDEN.Busy = true
        task.spawn(function()
            local started = os.clock()
            FARM.debugNote(string.format("TASK golden setup start (attempt %d)", GOLDEN.Attempts))
            FARM.trace("Always hit Golden setup started (heap scan, freezes Matcha while it runs)", true)
            if GOLDEN.Attempts == 1 then
                VantaUI:Notify("Always hit Golden", "Setting up, Matcha may freeze for a few seconds.", 4)
                task.wait(0.3)
            end
            GOLDEN.Cache = GOLDEN.Cache or {}
            if not GOLDEN.Ready then pcall(GOLDEN.setupBar) end
            task.wait(0.1)
            if not GOLDEN.CircleReady or not GOLDEN.TreadReady then pcall(GOLDEN.setupHandlers) end
            FARM.trace(string.format("Always hit Golden setup took %.1f s", os.clock() - started), true)
            GOLDEN.Cache = nil
            if not SETTINGS.alwaysGolden or GOLDEN.Stopped then GOLDEN.restore() end
            GOLDEN.Busy = false
            FARM.debugNote(string.format("TASK golden setup end %.0f ms, bar=%s circle=%s tread=%s", (os.clock() - started) * 1000, tostring(GOLDEN.Ready), tostring(GOLDEN.CircleReady), tostring(GOLDEN.TreadReady)))
        end)
        return
    end
    if now >= GOLDEN.NextCheck then
        GOLDEN.NextCheck = now + 2
        if GOLDEN.Ready then
            local ok, valid = pcall(GOLDEN.valid, GOLDEN.Slots.Bar)
            if not (ok and valid) then GOLDEN.unpatch(GOLDEN.Slots.Bar) GOLDEN.Ready = false GOLDEN.Slots.Bar = nil GOLDEN.Attempts = 0 end
        end
        if GOLDEN.CircleReady then
            local ok, valid = pcall(GOLDEN.valid, GOLDEN.Slots.Circle)
            if not (ok and valid) then GOLDEN.unpatch(GOLDEN.Slots.Circle) GOLDEN.CircleReady = false GOLDEN.Slots.Circle = nil GOLDEN.Attempts = 0 end
        end
        if GOLDEN.TreadReady then
            local ok, value = pcall(memory_read, "byte", GOLDEN.TreadCheck)
            if not (ok and value == 1) then GOLDEN.TreadReady = false GOLDEN.Slots.Treadmill = nil GOLDEN.Attempts = 0 end
        end
    end
end

local function shouldPressBar(parts, lead)
    local marker, gold, required = parts.marker, parts.gold, parts.required
    local moving = sampleBar(marker)

    local Bar = SKILL.Bar
    if Bar.Pressed or not moving then
        return false
    end

    local markerPos = marker.AbsolutePosition
    local goldPos, goldSize = gold.AbsolutePosition, gold.AbsoluteSize
    if not (markerPos and goldPos and goldSize) then
        return false
    end

    local reqPos = required and required.AbsolutePosition
    local goldStart = goldPos.X
    local goldWidth = goldSize.X
    if goldWidth <= 0 and reqPos and required ~= gold then
        goldWidth = goldStart - reqPos.X
    end
    local goldFinish = goldStart + goldWidth
    if goldFinish <= goldStart then
        return false
    end

    local velocity = math.clamp(Bar.Rate, -SKILL.BAR_MAX_SPEED, SKILL.BAR_MAX_SPEED)
    local predicted = markerPos.X + velocity * (lead / 1000)
    local forward = velocity >= 0
    local aim

    if forward then
        aim = goldStart + Bar.Aim * (goldFinish - goldStart)
    else
        aim = goldFinish - Bar.Aim * (goldFinish - goldStart)
    end

    local press = false

    if forward then
        press = predicted >= aim and predicted <= goldFinish
    else
        press = predicted <= aim and predicted >= goldStart
    end

    if not press and required then
        local reqSize = required.AbsoluteSize
        local reqWidth = reqSize and reqSize.X or 0
        if reqWidth <= 0 then
            reqWidth = goldWidth * 3
        end

        if reqPos then
            local pastGold

            if forward then
                pastGold = predicted > goldFinish
            else
                pastGold = predicted < goldStart
            end

            if pastGold and predicted >= reqPos.X and predicted <= reqPos.X + reqWidth then
                press = true
            end
        end
    end

    if press then
        Bar.Pressed = true
    end

    return press
end

local function shouldPressSkillCheck(parts, lead)
    if parts.circle then
        return shouldPressCircle(parts, lead)
    end

    return shouldPressBar(parts, lead)
end

local function clearSkillCheckCache()
    SKILL.parts = nil
end

local function cachedSkillCheckIsValid()
    return SKILL.parts ~= nil
        and SKILL.parts.frame.Parent
        and SKILL.parts.marker.Parent
        and SKILL.parts.gold.Parent
        and hasScreenRect(SKILL.parts.marker)
        and hasScreenRect(SKILL.parts.gold)
end

local function getSkillCheckFrame()
    local playerGui = UI.playerGui()
    if not playerGui then
        clearSkillCheckCache()
        return nil
    end

    local circleGui = playerGui:FindFirstChild("CircleSkillCheckGui")

    if SKILL.parts and (circleGui ~= nil) ~= (SKILL.parts.circle == true) then
        clearSkillCheckCache()
    end

    if cachedSkillCheckIsValid() then
        return SKILL.parts
    end

    clearSkillCheckCache()

    local parts = findSkillCheckParts(circleGui)
    if parts then
        SKILL.parts = parts
        return parts
    end

    local now = tick()
    if now - SKILL.lastFind < SKILL.FIND_INTERVAL then
        return nil
    end

    SKILL.lastFind = now

    local skillchecks = playerGui:FindFirstChild("Skillchecks")
    parts = findSkillCheckParts(skillchecks and skillchecks:FindFirstChild("Horizontal"))
    if parts then
        SKILL.parts = parts
        return parts
    end

    return nil
end

local function pressSpace(hold)
    KEYS.hold(SKILL.VK_SPACE, hold or SKILL.SPACE_HOLD)
end

function SKILL.showing()
    local parts = getSkillCheckFrame()
    if not parts then return false end
    local State = parts.circle and SKILL.Circle or SKILL.Bar
    return State.LastMove ~= nil and tick() - State.LastMove <= SKILL.MOTION_GRACE
end

local function getTreadmillTapGui()
    local playerGui = UI.playerGui()
    return playerGui and playerGui:FindFirstChild("TreadmillTapSkillCheckGui")
end

local function treadmillIsComplete(gui)
    local frame = gui:FindFirstChild("TapSkillCheckFrame")
    local container = frame and frame:FindFirstChild("Container")
    local counter = container and container:FindFirstChild("TapCounter")
    local text = counter and counter.Text

    if type(text) ~= "string" then
        return false
    end

    local done, needed = text:match("^%s*(%d+)%s*/%s*(%d+)%s*$")
    if not done then
        return false
    end

    return tonumber(done) >= tonumber(needed)
end

local function doTreadmillTapSkillCheck(now)
    local gui = getTreadmillTapGui()
    if not gui then
        return false
    end

    if treadmillIsComplete(gui) then
        return true
    end

    local tapDelay = 1 / (SETTINGS.treadmillTapRate or 6)
    if now - SKILL.lastTap >= tapDelay then
        pressSpace(math.clamp(tapDelay * 0.4, SKILL.SPACE_MIN_HOLD, SKILL.SPACE_HOLD))
        SKILL.lastTap = now
    end

    return true
end

local function getBarnabyWorld()
    if PLACE_MODE == "other" then
        return nil
    end

    local playerGui = UI.playerGui()
    if not playerGui then
        return nil
    end

    if PLACE_MODE == "main" then
        local viewport = UI.find("BarnabyViewport", function()
            local clientUi = playerGui:FindFirstChild("ClientUI")
            local window = clientUi and clientUi:FindFirstChild("GameWindow")
            -- Christmas 2026 update: the machine Barnaby ScreenGui is cloned with an EMPTY name (was "ClientUI"),
            -- so fall back to any PlayerGui ScreenGui holding GameWindow (throttled, this runs every frame while closed)
            if not window then
                local now = tick()
                if now >= (UI.BarnabyScanAt or 0) then
                    UI.BarnabyScanAt = now + 0.5
                    for _, Gui in ipairs(playerGui:GetChildren()) do
                        if Gui.ClassName == "ScreenGui" then
                            window = Gui:FindFirstChild("GameWindow")
                            if window then break end
                        end
                    end
                end
            end
            return window and window:FindFirstChild("ViewportFrame")
        end)
        return viewport and viewport:FindFirstChild("WorldModel")
    end

    local viewport = UI.find("BarnabyViewport", function()
        local surface = playerGui:FindFirstChild("SurfaceGui")
        return surface and surface:FindFirstChild("ViewportFrame")
    end)
    return viewport and viewport:FindFirstChild("WorldModel")
end

local function isUnitPart(size)
    return size ~= nil
        and math.abs(size.X - 1) < 0.01
        and math.abs(size.Y - 1) < 0.01
        and math.abs(size.Z - 1) < 0.01
end

local function readBarnabyObstacle(model)
    local obstacle = {}

    for _, part in ipairs(model:GetChildren()) do
        local position = part.Position
        local size = part.Size

        if position and size then
            if part.Name == "BarnabyCoin" then
                obstacle.coinX = position.X
                obstacle.coinY = position.Y
                obstacle.coinRadius = size.Y * 0.5
            elseif size.X > 1.5 then
                local bottomEdge = position.Y - size.Y * 0.5
                local topEdge = position.Y + size.Y * 0.5
                local halfWidth = size.X * 0.5
                local bendy = part:FindFirstChild("BendySeaweed")
                local bendyPosition = bendy and bendy.Position
                local bendySize = bendy and bendy.Size
                local hasBendy = bendyPosition ~= nil and bendySize ~= nil

                if hasBendy then
                    halfWidth = math.max(halfWidth, bendySize.X * 0.5)
                end

                if bottomEdge < -BARNABY.ARENA_HALF + 1 then
                    obstacle.x = position.X
                    obstacle.halfWidth = math.max(obstacle.halfWidth or 0, halfWidth)
                    obstacle.gapBottom = hasBendy and math.max(topEdge, bendyPosition.Y + bendySize.Y * 0.5) or topEdge
                elseif topEdge > BARNABY.ARENA_HALF - 1 then
                    obstacle.x = position.X
                    obstacle.halfWidth = math.max(obstacle.halfWidth or 0, halfWidth)
                    obstacle.gapTop = hasBendy and math.min(bottomEdge, bendyPosition.Y - bendySize.Y * 0.5) or bottomEdge
                end
            end
        end
    end

    if obstacle.x and obstacle.gapBottom and obstacle.gapTop then
        return obstacle
    end

    return nil
end

local function readBarnabyWorld(world)
    local fish = nil
    local obstacles = {}

    for _, child in ipairs(world:GetChildren()) do
        local className = child.ClassName

        if className == "Part" then
            if not fish and isUnitPart(child.Size) then
                fish = child
            end
        elseif className == "Model" and child.Name == "ObstacleSet" then
            local obstacle = readBarnabyObstacle(child)
            if obstacle then
                obstacles[#obstacles + 1] = obstacle
            end
        end
    end

    table.sort(obstacles, BARNABY.sortByX)

    return fish, obstacles
end

local function barnabyHoverFloor(sim, t, coinTaken)
    local fishX = sim.fishX

    for index, obstacle in ipairs(sim.obstacles) do
        local x = obstacle.x - BARNABY.SCROLL_SPEED * t

        if x + obstacle.halfWidth + BARNABY.FISH_HALF > fishX - BARNABY.FISH_HALF then
            local low = obstacle.gapBottom + BARNABY.FISH_HALF + BARNABY.HOVER_PAD
            local high = obstacle.gapTop - BARNABY.FISH_HALF - BARNABY.HOVER_PAD - BARNABY.JUMP_RISE
            local want = (obstacle.gapBottom + obstacle.gapTop) * 0.5 - BARNABY.JUMP_RISE * 0.5

            if sim.collectCoins and obstacle.coinY and not coinTaken[index]
                and obstacle.coinX - BARNABY.SCROLL_SPEED * t > fishX - obstacle.coinReach then
                want = obstacle.coinY - BARNABY.JUMP_RISE + 1
            end

            if high < low then
                return low
            end

            return math.clamp(want, low, high)
        end
    end

    return -BARNABY.JUMP_RISE * 0.5
end

local function barnabyPolicyWantsJump(sim, t, y, velocity, coinTaken)
    if velocity > 0 then
        return false
    end

    local lead = BARNABY.LATENCY_NOMINAL + BARNABY.STEP
    local predicted = y + velocity * lead - 0.5 * BARNABY.GRAVITY * lead * lead
    return predicted <= barnabyHoverFloor(sim, t, coinTaken)
end

local function advanceBarnaby(y, velocity, dt)
    if dt <= 0 then
        return y, velocity
    end

    local nextVelocity = velocity - BARNABY.GRAVITY * dt
    if nextVelocity >= BARNABY.MAX_FALL then
        return y + velocity * dt - 0.5 * BARNABY.GRAVITY * dt * dt, nextVelocity
    end

    local toCap = (velocity - BARNABY.MAX_FALL) / BARNABY.GRAVITY
    if toCap < 0 then
        toCap = 0
    end

    y = y + velocity * toCap - 0.5 * BARNABY.GRAVITY * toCap * toCap
    return y + BARNABY.MAX_FALL * (dt - toCap), BARNABY.MAX_FALL
end

local function barnabyFishHalf(velocity)
    local angle = 1.5707963267948966 * ((velocity / 60 + 2) / 4 - 0.5)
    return 0.4 * (math.abs(math.cos(angle)) + math.abs(math.sin(angle))) + BARNABY.BOX_SLOP
end

local function barnabyRefreshGravity()
    local multiplier = 0.75
    local info = UI.info()

    if info then
        local configured = info:GetAttribute("BarnabyGravity")
        if type(configured) == "number" then
            multiplier = configured
        end

        if info:GetAttribute("BarnabyGravityFromSkillCheck") == true then
            local strength = info:GetAttribute("BarnabyGravityStrength")
            if type(strength) ~= "number" then
                strength = 0.5
            end

            local chanceValue = UI.myStat("SkillCheckChance")
            local chance = chanceValue and UI.read(chanceValue) or 15
            if type(chance) ~= "number" then
                chance = 15
            end

            multiplier = multiplier * (1 - math.clamp(chance, 0, 100) / 100 * math.clamp(strength, 0, 1))
        end
    end

    multiplier = math.max(multiplier, 0.05)
    BARNABY.GRAVITY = 300 * multiplier
    BARNABY.JUMP_RISE = BARNABY.JUMP_MIN * BARNABY.JUMP_MIN / (2 * BARNABY.GRAVITY)
end

local function barnabyTrackUpdate(now, y)
    local track = BARNABY.track

    if track.y == nil then
        track.y = y
        track.v = 0
        track.t = now
        return
    end

    if math.abs(y - track.y) < 0.000001 then
        return
    end

    local dt = now - track.t
    if dt <= 0 then
        return
    end

    local predictedY, predictedV = advanceBarnaby(track.y, track.v, dt)
    local residual = y - predictedY
    local intervalVelocity = (y - track.y) / dt
    local threshold = BARNABY.TRACK_THRESHOLD + math.abs(predictedV) * BARNABY.TRACK_THRESHOLD_SPEED

    if residual > threshold and intervalVelocity > predictedV + BARNABY.TRACK_JUMP_DV then
        local _, midVelocity = advanceBarnaby(track.y, track.v, dt * 0.5)
        local launch = math.max(math.max(0, midVelocity) + BARNABY.JUMP_ADD, BARNABY.JUMP_MIN)
        track.v = math.max(BARNABY.MAX_FALL, launch - BARNABY.GRAVITY * dt * 0.5)
    else
        track.v = math.clamp(predictedV + BARNABY.TRACK_GAIN * residual / math.max(dt, 0.004), BARNABY.MAX_FALL, BARNABY.JUMP_ADD + BARNABY.JUMP_MIN)
    end

    track.y = y
    track.t = now
end

local function simulateBarnaby(sim, jumpDelay, firstFreeJump, latency)
    local y = sim.y
    local velocity = sim.velocity
    local pendingJump = jumpDelay
    local nextFreeJump = jumpDelay and math.huge or firstFreeJump
    local coinTaken = {}
    local cost = 0
    local t = 0

    for step = 1, BARNABY.HORIZON_STEPS do
        if not pendingJump and t >= nextFreeJump and barnabyPolicyWantsJump(sim, t, y, velocity, coinTaken) then
            pendingJump = t + latency
        end

        local stepEnd = t + BARNABY.STEP

        if pendingJump and pendingJump < stepEnd then
            local before = math.max(0, pendingJump - t)
            y, velocity = advanceBarnaby(y, velocity, before)
            velocity = math.max(math.max(0, velocity) + BARNABY.JUMP_ADD, BARNABY.JUMP_MIN)
            y, velocity = advanceBarnaby(y, velocity, BARNABY.STEP - before)
            nextFreeJump = math.max(pendingJump, t) + BARNABY.PRESS_GAP
            pendingJump = nil
        else
            y, velocity = advanceBarnaby(y, velocity, BARNABY.STEP)
        end

        t = stepEnd

        if y > BARNABY.ARENA_HALF or y < -BARNABY.ARENA_HALF then
            return BARNABY.DEATH_COST * (BARNABY.HORIZON_STEPS - step + 1)
        end

        local arenaMargin = BARNABY.ARENA_HALF - math.abs(y)
        if arenaMargin < BARNABY.SAFE_MARGIN then
            local shortfall = BARNABY.SAFE_MARGIN - arenaMargin
            cost = cost + shortfall * shortfall * BARNABY.MARGIN_WEIGHT
        end

        local fishHalf = barnabyFishHalf(velocity)
        local fishLow = y - fishHalf
        local fishHigh = y + fishHalf

        for index, obstacle in ipairs(sim.obstacles) do
            local x = obstacle.x - BARNABY.SCROLL_SPEED * t

            if math.abs(x - sim.fishX) < obstacle.halfWidth + fishHalf then
                local below = fishLow - obstacle.gapBottom
                local above = obstacle.gapTop - fishHigh

                if below <= obstacle.pad or above <= obstacle.pad then
                    return BARNABY.DEATH_COST * (BARNABY.HORIZON_STEPS - step + 1)
                end

                local closest = math.min(below, above)
                if closest < obstacle.wantMargin then
                    local shortfall = obstacle.wantMargin - closest
                    cost = cost + shortfall * shortfall * BARNABY.MARGIN_WEIGHT
                end
            end

            if sim.collectCoins and obstacle.coinY and not coinTaken[index] then
                local dx = obstacle.coinX - BARNABY.SCROLL_SPEED * t - sim.fishX
                local dy = obstacle.coinY - y

                if dx * dx + dy * dy <= obstacle.coinReach * obstacle.coinReach then
                    coinTaken[index] = true
                    cost = cost - BARNABY.COIN_REWARD
                end
            end
        end

    end

    return cost
end

local function worstCaseBarnaby(sim, delayBeforeLatency, firstFreeJump)
    local fast, slow

    if delayBeforeLatency then
        fast = simulateBarnaby(sim, delayBeforeLatency + BARNABY.LATENCY_MIN, nil, BARNABY.LATENCY_MIN)
        slow = simulateBarnaby(sim, delayBeforeLatency + BARNABY.LATENCY_MAX, nil, BARNABY.LATENCY_MAX)
    else
        fast = simulateBarnaby(sim, nil, firstFreeJump, BARNABY.LATENCY_MIN)
        slow = simulateBarnaby(sim, nil, firstFreeJump, BARNABY.LATENCY_MAX)
    end

    return math.max(fast, slow)
end

local function barnabyShouldJump(y, velocity, fishX, fishRadius, obstacles, frameDt, collectCoins)
    for _, obstacle in ipairs(obstacles) do
        if obstacle.coinRadius then
            obstacle.coinReach = fishRadius + obstacle.coinRadius + BARNABY.COIN_REACH_PAD
        end

        local slack = obstacle.gapTop - obstacle.gapBottom - BARNABY.JUMP_RISE - 2 * BARNABY.NARROW_FISH_HALF
        obstacle.pad = math.clamp(slack * BARNABY.NARROW_PAD_SCALE, BARNABY.NARROW_PAD_MIN, BARNABY.COLLISION_PAD)
        obstacle.wantMargin = math.clamp(slack * BARNABY.NARROW_MARGIN_SCALE, BARNABY.NARROW_MARGIN_MIN, BARNABY.SAFE_MARGIN)
    end

    local sim = {
        y = y,
        velocity = velocity,
        fishX = fishX,
        obstacles = obstacles,
        collectCoins = collectCoins,
    }

    local jumpCost = worstCaseBarnaby(sim, 0, nil)
    local bestOther = worstCaseBarnaby(sim, nil, frameDt)

    for option = 1, BARNABY.DEFER_OPTIONS do
        local cost = worstCaseBarnaby(sim, option * frameDt, nil)
        if cost < bestOther then
            bestOther = cost
        end
    end

    if jumpCost >= BARNABY.DEATH_COST and bestOther >= BARNABY.DEATH_COST then
        return jumpCost < bestOther
    end

    if barnabyPolicyWantsJump(sim, 0, y, velocity, {}) then
        return jumpCost <= bestOther + BARNABY.DECISION_TOLERANCE
    end

    return jumpCost + BARNABY.DECISION_TOLERANCE < bestOther
end

local function resetBarnabyTracking()
    BARNABY.track.y = nil
    BARNABY.obstacleSignature = nil
    BARNABY.focusWarned = false
end

function SWIMMER.keyText(slot)
    return GOLDEN.text(memory_read("uintptr_t", slot + 16))
end

function SWIMMER.siblings(slot, name, first)
    local List = {}
    for distance = 0, 40 do
        for _, step in ipairs(distance == 0 and {0} or {distance, -distance}) do
            local candidate = slot + step * 32
            if SWIMMER.keyText(candidate) == name then
                if first then return {candidate} end
                table.insert(List, candidate)
            end
        end
    end
    return List
end

function SWIMMER.sibling(slot, name)
    return SWIMMER.siblings(slot, name, true)[1]
end

function SWIMMER.patch(address, kind, original, value)
    GOLDEN.patch(SWIMMER.Patches, kind, address, original, value)
end

function SWIMMER.setup()
    local found, Seen = 0, {}
    SWIMMER.Patches = {}
    for _, Entry in ipairs(GOLDEN.shared("IsOverlapping")) do
        local slot = Entry.addr
        if slot and Seen[slot] then slot = nil end
        if slot then Seen[slot] = true end
        local gravity = slot and SWIMMER.sibling(slot, "SetGravity")
        local bounds = slot and SWIMMER.sibling(slot, "IsOutOfBounds")
        local new = slot and SWIMMER.sibling(slot, "new")
        local O = GOLDEN.Offsets
        if gravity and bounds and new and memory_read("int", slot + O.ValueTag) == O.FunctionTag and memory_read("int", bounds + O.ValueTag) == O.FunctionTag and memory_read("int", gravity + O.ValueTag) == O.FunctionTag and memory_read("int", new + O.ValueTag) == O.FunctionTag then
            found = found + 1
            local noop = memory_read("uintptr_t", gravity)
            local overlap, outside = memory_read("uintptr_t", slot), memory_read("uintptr_t", bounds)
            if overlap ~= noop then SWIMMER.patch(slot, "uintptr_t", overlap, noop) end
            if outside ~= noop and PLACE_MODE ~= "lobby" then SWIMMER.patch(bounds, "uintptr_t", outside, noop) end
            local closure = memory_read("uintptr_t", new)
            local proto = GOLDEN.heap(closure) and GOLDEN.read(closure, "Proto")
            local base = GOLDEN.heap(proto) and GOLDEN.read(proto, "Constants")
            local count = GOLDEN.heap(proto) and memory_read("int", proto + O.ConstantCount)
            local accelerationKey
            if base and base > 0x10000 and count and count > 0 and count < 128 then
                for index = 0, count - 1 do
                    local constant = base + index * 16
                    local tag = memory_read("int", constant + O.ValueTag)
                    if tag == O.NumberTag then
                        local value = memory_read("double", constant)
                        if math.abs(value + 0.1) < 1e-9 then SWIMMER.patch(constant, "double", value, 0) end
                    elseif tag == O.StringTag and GOLDEN.text(memory_read("uintptr_t", constant)) == "Acceleration_Y" then
                        accelerationKey = index
                    end
                end
            end
            local code = GOLDEN.heap(proto) and GOLDEN.read(proto, "Code")
            local size = GOLDEN.heap(proto) and memory_read("int", proto + O.CodeSize)
            if accelerationKey and code and code > 0x10000 and size and size > 2 and size < 256 then
                for index = 0, size - 3 do
                    local word = code + index * 4
                    local low, high = memory_read("byte", word + 2), memory_read("byte", word + 3)
                    if ((low == 0xFB and high == 0xFF) or (low == 1 and high == 0)) and memory_read("byte", word + 5) == memory_read("byte", word + 1) and memory_read("int", word + 8) == accelerationKey then
                        SWIMMER.patch(word + 2, "byte", low, 0)
                        SWIMMER.patch(word + 3, "byte", high, 0)
                        break
                    end
                end
            end
        end
    end
    if found == 0 then return false end
    local coins = SWIMMER.patchCoinReach()
    if FARM and FARM.debugNote then FARM.debugNote(string.format("Better Barnaby: patched %d game copies, coin pickup in %d", found, coins)) end
    SWIMMER.Ready = true
    return true
end

function SWIMMER.patchCoinReach()
    local count, Seen = 0, {}
    for _, Entry in ipairs(GOLDEN.shared("HasClearedFish")) do
        local slot = Entry.addr
        if slot and Seen[slot] then slot = nil end
        if slot then Seen[slot] = true end
        local tickSlot = slot and SWIMMER.sibling(slot, "tick")
        local O = GOLDEN.Offsets
        if tickSlot and memory_read("int", slot + O.ValueTag) == O.FunctionTag and memory_read("int", tickSlot + O.ValueTag) == O.FunctionTag then
            local closure = memory_read("uintptr_t", tickSlot)
            local proto = GOLDEN.heap(closure) and GOLDEN.read(closure, "Proto")
            local base = GOLDEN.heap(proto) and GOLDEN.read(proto, "Constants")
            local constants = GOLDEN.heap(proto) and memory_read("int", proto + O.ConstantCount)
            if base and base > 0x10000 and constants and constants > 0 and constants < 128 then
                local Names = GOLDEN.named(proto)
                local Magnitude, X = Names["Magnitude"], Names["X"]
                if Magnitude and X then
                    SWIMMER.patch(Magnitude.Slot, "uintptr_t", Magnitude.Pointer, X.Pointer)
                    count = count + 1
                end
            end
        end
    end
    return count
end

function SWIMMER.restore()
    local Safe = {}
    for _, Patch in ipairs(SWIMMER.Patches or {}) do
        if Patch.Kind ~= "uintptr_t" then table.insert(Safe, Patch) end
    end
    GOLDEN.unpatch(Safe)
    SWIMMER.Patches = {}
    SWIMMER.Ready = false
end

function SWIMMER.update()
    if not SETTINGS.betterBarnaby then
        if SWIMMER.Ready and not SWIMMER.Busy then SWIMMER.restore() end
        SWIMMER.Attempts = 0
        return false
    end
    if PLACE_MODE ~= "main" and PLACE_MODE ~= "lobby" then return false end
    local world = getBarnabyWorld()
    if not world then return false end
    if SWIMMER.Busy or not VantaUI.MemoryAccess() then return true end
    if not SWIMMER.Ready then
        local now = tick()
        if not GOLDEN.Map.Luau then return false end
        if now >= SWIMMER.NextScan and SWIMMER.Attempts < 3 then
            SWIMMER.NextScan = now + 10
            SWIMMER.Attempts = SWIMMER.Attempts + 1
            SWIMMER.Busy = true
            task.spawn(function()
                pcall(SWIMMER.setup)
                if not SETTINGS.betterBarnaby or GOLDEN.Stopped then SWIMMER.restore() end
                SWIMMER.Busy = false
            end)
        end
        return true
    end
    return true
end

function GOLDEN.wanted()
    local Keys = {}
    local function add(List) for _, key in ipairs(List) do table.insert(Keys, key) end end
    if not GOLDEN.Map.Luau then return Keys end
    if SETTINGS.alwaysGolden and PLACE_MODE == "main" and not (GOLDEN.Ready and GOLDEN.CircleReady and GOLDEN.TreadReady) and (GOLDEN.Busy or GOLDEN.Attempts < GOLDEN.MaxAttempts) then add(GOLDEN.Keys.Golden) end
    if SETTINGS.infiniteStamina and PLACE_MODE == "main" and not STAMINA.Ready and (STAMINA.Busy or (STAMINA.Attempts < 3 and not (FARM.active and not FARM.paused))) then add(GOLDEN.Keys.Stamina) end
    if SETTINGS.betterBarnaby and not SWIMMER.Ready and (SWIMMER.Busy or SWIMMER.Attempts < 3) and getBarnabyWorld() then add(GOLDEN.Keys.Barnaby) end
    return Keys
end

function GOLDEN.shared(key)
    local now = os.clock()
    local Hit = GOLDEN.Shared[key]
    if Hit and now - Hit.At < GOLDEN.SharedLife then return Hit.List end
    local Keys, Seen = {key}, {[key] = true}
    for _, wanted in ipairs(GOLDEN.wanted()) do
        local Cached = GOLDEN.Shared[wanted]
        if not Seen[wanted] and not (Cached and now - Cached.At < GOLDEN.SharedLife) then
            Seen[wanted] = true
            table.insert(Keys, wanted)
        end
    end
    local Found = (#Keys == 1 and getgc(key) or getgc(Keys)) or {}
    local Lists = {}
    for _, wanted in ipairs(Keys) do Lists[wanted] = {} end
    for _, Entry in ipairs(Found) do
        local List = Lists[#Keys == 1 and key or Entry.key]
        if List then table.insert(List, Entry) end
    end
    local finished = os.clock()
    for wanted, List in pairs(Lists) do GOLDEN.Shared[wanted] = {At = finished, List = List} end
    FARM.debugNote(string.format("heap scan [%s] took %.0f ms", table.concat(Keys, ", "), (finished - now) * 1000))
    return Lists[key]
end

function STAMINA.closure(slot)
    local O = GOLDEN.Offsets
    if memory_read("int", slot + O.ValueTag) ~= O.FunctionTag then return nil end
    local closure = memory_read("uintptr_t", slot)
    if not GOLDEN.heap(closure) or memory_read("byte", closure + O.Tag) ~= O.FunctionTag then return nil end
    return closure
end

function STAMINA.upvalues(closure)
    local List = {}
    local count = memory_read("byte", closure + GOLDEN.Offsets.Nups) or 0
    for index = 0, math.min(count, 40) - 1 do
        local found = STAMINA.closure(closure + GOLDEN.Offsets.Upvalues + index * 16)
        if found then table.insert(List, found) end
    end
    return List
end

function STAMINA.controllerClosures()
    local List, Seen = {}, {}
    local function add(closure)
        if Seen[closure] then return end
        Seen[closure] = true
        table.insert(List, closure)
    end
    for _, Entry in ipairs(GOLDEN.shared("isSprinting")) do
        local own = Entry.addr and memory_read("int", Entry.addr + GOLDEN.Offsets.ValueTag) == GOLDEN.Offsets.FunctionTag
        for _, start in ipairs(own and SWIMMER.siblings(Entry.addr, "start") or {}) do
            local closure = STAMINA.closure(start)
            for _, Up in ipairs(closure and STAMINA.upvalues(closure) or {}) do
                add(Up)
                for _, Deep in ipairs(STAMINA.upvalues(Up)) do add(Deep) end
            end
        end
    end
    return List
end

function STAMINA.findSend()
    local Fire, Swap, Send, SendProto
    for _, closure in ipairs(STAMINA.controllerClosures()) do
        local proto = GOLDEN.read(closure, "Proto")
        if GOLDEN.heap(proto) then
            local Names = GOLDEN.named(proto)
            -- Christmas 2026 update: the "SPRINT: ON/OFF" label moved into a shared setSprintUI helper,
            -- so sendStart is matched by shape (nextSeq + predictor.start + FireServer, no stop) instead.
            local isSend = Names["nextSeq"] and Names["start"] and (Names["SPRINT: ON"] or not Names["stop"])
                and (Names["FireServer"] or Names["GetFullName"])
            if isSend then
                if not Send then Send, SendProto = Names["FireServer"] or Names["GetFullName"], proto end
            elseif Names["FireServer"] and Names["nextSeq"] then
                Fire = Fire or Names["FireServer"].Pointer
            end
            if Names["GetFullName"] and not isSend then Swap = Swap or Names["GetFullName"].Pointer end
            for _, child in ipairs(GOLDEN.children(proto)) do
                local ChildNames = GOLDEN.named(child)
                if ChildNames["GetFullName"] then Swap = Swap or ChildNames["GetFullName"].Pointer end
            end
        end
    end
    if not (Fire and Swap and Send) then return nil, string.format("send=%s fire=%s swap=%s", tostring(Send ~= nil), tostring(Fire ~= nil), tostring(Swap ~= nil)) end
    if Send.Pointer ~= Fire and Send.Pointer ~= Swap then return nil, "send constant is neither FireServer nor GetFullName" end
    return Send.Slot, Fire, Swap, SendProto
end

STAMINA.Methods = {FindFirstChild = true, FireServer = true, SetAttribute = true, GetFullName = true, WaitForChild = true, GetAttribute = true, IsA = true}

function STAMINA.findCall(proto, slot)
    local O = GOLDEN.Offsets
    local base = GOLDEN.read(proto, "Constants")
    local count = memory_read("int", proto + O.ConstantCount)
    local code = GOLDEN.read(proto, "Code")
    local size = memory_read("int", proto + O.CodeSize)
    if not (GOLDEN.heap(base) and GOLDEN.heap(code) and count and size) or size < 2 or size > 4000 then return nil end
    local index = (slot - base) / 16
    if index ~= math.floor(index) or index < 0 or index >= count then return nil end
    local Words = {}
    for position = 0, size - 1 do Words[position] = memory_read("int", code + position * 4) % 4294967296 end
    local Votes, best, bestVotes = {}, nil, 0
    for position = 1, size - 1 do
        local low = Words[position] % 65536
        if low < count and low ~= index then
            local constant = base + low * 16
            if memory_read("int", constant + O.ValueTag) == O.StringTag and STAMINA.Methods[GOLDEN.text(memory_read("uintptr_t", constant))] then
                local opcode = Words[position - 1] % 256
                Votes[opcode] = (Votes[opcode] or 0) + 1
                if Votes[opcode] > bestVotes then best, bestVotes = opcode, Votes[opcode] end
            end
        end
    end
    if not best then return nil end
    local found
    for position = 1, size - 1 do
        if Words[position - 1] % 256 == best and Words[position] % 65536 == index then
            if found then return nil end
            found = code + position * 4
        end
    end
    return found, index
end

function STAMINA.clearCall()
    local Targets = STAMINA.Targets
    if not (Targets and Targets.Call) then return end
    local aux = memory_read("int", Targets.Call) % 4294967296
    if aux % 65536 == Targets.Index and aux ~= Targets.Index then memory_write("int", Targets.Call, Targets.Index) end
end

function STAMINA.findResends()
    local O = GOLDEN.Offsets
    for _, Entry in ipairs(GOLDEN.shared("MAX_RESENDS")) do
        local slot = Entry.addr
        if slot and memory_read("int", slot + O.ValueTag) == O.NumberTag and SWIMMER.sibling(slot, "SERVER_AGREE_SECONDS") and SWIMMER.sibling(slot, "decide") then
            local value = memory_read("double", slot)
            if value == STAMINA.Resends then return slot, 3 end
            if value and value >= 0 and value < 100 then return slot, value end
        end
    end
end

function STAMINA.setup()
    local send, fire, swap, proto = STAMINA.findSend()
    local resends, original = STAMINA.findResends()
    local call, index
    if send then call, index = STAMINA.findCall(proto, send) end
    if not (send and resends and call) then
        FARM.debugNote(string.format("stamina setup missing: %s, resends=%s, call=%s", send and "send ok" or tostring(fire), tostring(resends ~= nil), tostring(call ~= nil)))
        return false
    end
    STAMINA.Targets = {Send = send, Fire = fire, Swap = swap, Resends = resends, Original = original, Call = call, Index = index}
    STAMINA.Ready = true
    if memory_read("uintptr_t", send) == swap or memory_read("double", resends) == STAMINA.Resends then STAMINA.apply() end
    return true
end

function STAMINA.valid()
    local Targets, O = STAMINA.Targets, GOLDEN.Offsets
    if not Targets then return false end
    if memory_read("int", Targets.Send + O.ValueTag) ~= O.StringTag then return false end
    local pointer = memory_read("uintptr_t", Targets.Send)
    if pointer ~= Targets.Fire and pointer ~= Targets.Swap then return false end
    if memory_read("int", Targets.Resends + O.ValueTag) ~= O.NumberTag then return false end
    local value = memory_read("double", Targets.Resends)
    if value ~= Targets.Original and value ~= STAMINA.Resends then return false end
    return memory_read("int", Targets.Call) % 65536 == Targets.Index
end

function STAMINA.apply()
    local Targets = STAMINA.Targets
    if not STAMINA.valid() then STAMINA.drop() return end
    STAMINA.Patches = {}
    GOLDEN.patch(STAMINA.Patches, "double", Targets.Resends, Targets.Original, STAMINA.Resends)
    GOLDEN.patch(STAMINA.Patches, "uintptr_t", Targets.Send, Targets.Fire, Targets.Swap)
    STAMINA.clearCall()
    STAMINA.Applied = true
end

function STAMINA.remove()
    local restore = #STAMINA.Patches > 0
    GOLDEN.unpatch(STAMINA.Patches)
    STAMINA.Patches = {}
    STAMINA.Applied = false
    if restore then pcall(STAMINA.clearCall) end
end

function STAMINA.drop()
    STAMINA.Patches = {}
    STAMINA.Applied = false
    STAMINA.Ready = false
    STAMINA.Targets = nil
    STAMINA.Attempts = 0
end

function STAMINA.onMachine(now)
    if now < STAMINA.MachineAt then return STAMINA.OnMachine end
    STAMINA.MachineAt = now + 0.1
    local Decoding = UI.myPart("Decoding")
    local ok, address = pcall(function()
        local Machine = Decoding and Decoding.Value
        return Machine and Machine.Address
    end)
    STAMINA.OnMachine = ok and address ~= nil and tonumber(address) ~= 0
    return STAMINA.OnMachine
end

function STAMINA.update(now)
    if not SETTINGS.infiniteStamina or PLACE_MODE ~= "main" then
        if STAMINA.Applied and not STAMINA.Busy then STAMINA.remove() end
        if not SETTINGS.infiniteStamina then STAMINA.Attempts = 0 end
        return
    end
    if STAMINA.Busy or not VantaUI.MemoryAccess() or not GOLDEN.Map.Luau then return end
    if not STAMINA.Ready then
        if FARM.active and not FARM.paused then return end
        if now < STAMINA.NextScan or STAMINA.Attempts >= 3 or GOLDEN.Busy or SWIMMER.Busy then return end
        STAMINA.NextScan = now + 30
        STAMINA.Attempts = STAMINA.Attempts + 1
        STAMINA.Busy = true
        task.spawn(function()
            local started = os.clock()
            local ok, found = pcall(STAMINA.setup)
            FARM.debugNote(string.format("TASK stamina setup %.0f ms, ok=%s found=%s", (os.clock() - started) * 1000, tostring(ok), tostring(found)))
            if GOLDEN.Stopped or not SETTINGS.infiniteStamina then STAMINA.remove() end
            STAMINA.Busy = false
        end)
        return
    end
    if now >= STAMINA.NextCheck then
        STAMINA.NextCheck = now + 2
        local ok, valid = pcall(STAMINA.valid)
        if not (ok and valid) then STAMINA.drop() return end
    end
    local farming = FARM.active and not FARM.paused
    local want = not farming and not STAMINA.onMachine(now)
    if want and not STAMINA.Applied then
        pcall(STAMINA.apply)
    elseif not want and STAMINA.Applied then
        STAMINA.remove()
    end
end

-- Christmas 2026 experiment research (HM-001-EX-01 = Experimental Twisted Bobette).
-- The game never replicates the research percent, so the weekly cap is learned from what happens on pickup:
-- LocalPlayer attr ExperimentCapsulesCollected gains an id -> a HUD.Toasts toast "X% HM-001-EX-01 Research Collected!".
-- 0% / a limit-style toast / MissLimit pickups in a row with no research toast = capped until the event week changes.
FARM.EXPERIMENT = {
    File = "DW/Experiment.json", Id = "HM-001-EX-01", MaxGain = 5, CapsuleTimeout = 8, Poll = 0.5, NextPoll = 0, Window = 5, MissLimit = 2,
    State = nil, Pending = nil, Seen = {}, Collected = nil, Holders = {},
    LimitWords = {"limit", "max", "cap", "full", "already", "weekly", "no more", "come back"},
}

-- Display name for a farm target (status text only; target.name stays the model name, it is used as a key).
function FARM.grabLabel(target)
    if target.kind == "capsule" then
        return target.name == "Capsule" and (FARM.EXPERIMENT.Id .. " Capsule") or "Research Capsule"
    end
    local info = ITEM_INFO[target.name]
    return info and info.name or target.name
end

function FARM.experimentAttr(instance, name)
    local E = FARM.EXPERIMENT
    local ok, value = pcall(function()
        local address = tonumber(tostring(instance.Address))
        local Holder = E.Holders[name]
        if not Holder or Holder.Address ~= address then
            Holder = {Model = instance, Address = address}
            E.Holders[name] = Holder
        end
        return FARM.attrRead(Holder, instance, name, Holder.Address)
    end)
    return ok and value or nil
end

function FARM.experimentState()
    local E = FARM.EXPERIMENT
    if not E.State then
        local ok, data = pcall(function() return isfile(E.File) and HttpService:JSONDecode(readfile(E.File)) or nil end)
        E.State = (ok and type(data) == "table") and data or {}
        E.State.week = tonumber(E.State.week) or 0
        E.State.gained = tonumber(E.State.gained) or 0
        E.State.misses = tonumber(E.State.misses) or 0
        E.State.capped = E.State.capped == true
    end
    return E.State
end

function FARM.experimentSave()
    local E = FARM.EXPERIMENT
    pcall(function() writefile(E.File, HttpService:JSONEncode(E.State)) end)
end

function FARM.experimentWeek()
    local Info = Workspace:FindFirstChild("Info")
    return Info and tonumber(FARM.experimentAttr(Info, "Christmas26BobetteWeek")) or nil
end

function FARM.experimentCapped()
    local S = FARM.experimentState()
    local week = FARM.EXPERIMENT.Week
    return S.capped and (week == nil or week == S.week)
end

-- capped message seen live 2026-12-12: "25%/25%, Found all available research, for now."
function FARM.experimentCapText(text)
    local lower = text:lower()
    if lower:find("available research", 1, true) then return true end
    local have, cap = text:match("([%d%.]+)%%%s*/%s*([%d%.]+)%%")
    have, cap = tonumber(have), tonumber(cap)
    return have ~= nil and cap ~= nil and cap > 0 and have >= cap
end

-- a capsule the farm could not pick up (at the cap the capsule just stays): MissLimit of them = capped for the week
function FARM.experimentFailed(reason)
    local E, S = FARM.EXPERIMENT, FARM.experimentState()
    S.misses = S.misses + 1
    FARM.debugNote(string.format("%s capsule not picked up (%s), %d/%d", E.Id, reason, S.misses, E.MissLimit))
    if S.misses >= E.MissLimit and not S.capped then
        S.capped = true
        FARM.debugNote("experiment research capped (capsules can not be picked up), skipping them until next week")
    end
    FARM.experimentSave()
end

-- ScreenGui.TextMessage is a permanent label (never destroyed), so it is safe to read every poll
function FARM.experimentMessage()
    local text
    pcall(function()
        local Gui = LocalPlayer.PlayerGui:FindFirstChild("ScreenGui")
        local Label = Gui and Gui:FindFirstChild("TextMessage")
        text = Label and Label.Text
    end)
    return type(text) == "string" and text or nil
end

function FARM.experimentToasts()
    local List = {}
    local Toasts
    pcall(function()
        Toasts = LocalPlayer.PlayerGui.HUD:FindFirstChild("Toasts")
        for _, Toast in ipairs(Toasts and Toasts:GetChildren() or {}) do
            if Toast.ClassName == "CanvasGroup" then
                local Margin = Toast:FindFirstChild("Margin")
                local Label = Margin and Margin:FindFirstChild("Label")
                local text = Label and Label.Text
                if type(text) == "string" and text ~= "" then List[#List + 1] = text end
            end
        end
    end)
    return List
end

function FARM.experimentUpdate(now)
    local E = FARM.EXPERIMENT
    if now < E.NextPoll then return end
    E.NextPoll = now + E.Poll
    local S = FARM.experimentState()

    local week = FARM.experimentWeek()
    if week then
        E.Week = week
        if week ~= S.week then
            if S.week ~= 0 then FARM.debugNote(string.format("experiment week %d -> %d, research cap reset", S.week, week)) end
            S.week, S.capped, S.gained, S.misses = week, false, 0, 0
            FARM.experimentSave()
        end
    end

    local collected = FARM.experimentAttr(LocalPlayer, "ExperimentCapsulesCollected")
    if type(collected) == "string" then
        local count = select(2, collected:gsub(",%d+", ""))
        if E.Collected and count > E.Collected then E.Pending = {At = now} end
        E.Collected = count
    else
        E.Collected = 0 -- new floor / not collected yet
    end

    -- toasts are created/destroyed all the time; reading one mid-destroy can hang Matcha's safe read
    -- (VirtualQueryEx loop, 2026-12-12 freeze), so only look at them right after a capsule pickup
    local Texts = E.Pending and FARM.experimentToasts() or {}
    local message = FARM.experimentMessage()
    if message then Texts[#Texts + 1] = message end
    for _, text in ipairs(Texts) do
        local last = E.Seen[text]
        E.Seen[text] = now
        if (not last or now - last > 3) and FARM.experimentCapText(text) then
            if not S.capped then FARM.debugNote("experiment research capped (message: " .. text .. ")") end
            S.capped, E.Pending = true, nil
            FARM.experimentSave()
        elseif not last or now - last > 3 then
            local lower = text:lower()
            if text:find(E.Id, 1, true) or (lower:find("research") and lower:find("experiment")) then
                local percent = tonumber(text:match("([%d%.]+)%%"))
                local limited = false
                for _, word in ipairs(E.LimitWords) do
                    if lower:find(word, 1, true) then limited = true break end
                end
                -- one capsule gives 2.5-5%; at the cap the toast shows the capped total instead (e.g. 25%)
                if limited or percent == 0 or (percent and percent > E.MaxGain) then
                    S.capped = true
                    FARM.debugNote("experiment research capped (toast: " .. text .. ")")
                elseif percent then
                    S.gained, S.misses, S.capped = S.gained + percent, 0, false
                    FARM.debugNote(string.format("experiment research +%s%% (this week %.1f%%)", tostring(percent), S.gained))
                end
                E.Pending = nil
                FARM.experimentSave()
            end
        end
    end
    for text, at in pairs(E.Seen) do
        if now - at > 30 then E.Seen[text] = nil end
    end

    if E.Pending and now - E.Pending.At > E.Window then
        E.Pending = nil
        S.misses = S.misses + 1
        FARM.debugNote(string.format("experiment capsule picked up, no research toast (%d/%d)", S.misses, E.MissLimit))
        if S.misses >= E.MissLimit and not S.capped then
            S.capped = true
            FARM.debugNote("experiment research capped (no research from the last pickups)")
        end
        FARM.experimentSave()
    end
end

local function doAutoBarnaby()
    if SETTINGS.betterBarnaby or SWIMMER.Ready then
        local handled = SWIMMER.update()
        if SETTINGS.betterBarnaby and (PLACE_MODE == "main" or handled) then return handled end
    end

    if not SETTINGS.autoBarnaby then
        resetBarnabyTracking()
        return false
    end

    local world = getBarnabyWorld()
    if not world then
        resetBarnabyTracking()
        return false
    end

    local fish, obstacles = readBarnabyWorld(world)
    local fishPosition = fish and fish.Position
    if not fishPosition then
        resetBarnabyTracking()
        return false
    end

    if BARNABY.track.y == nil then
        barnabyRefreshGravity()
    end

    local now = tick()
    barnabyTrackUpdate(now, fishPosition.Y)
    local y, velocity = advanceBarnaby(BARNABY.track.y, BARNABY.track.v, now - BARNABY.track.t)

    local signature = 0
    for _, obstacle in ipairs(obstacles) do
        signature = signature + obstacle.x
    end

    if BARNABY.obstacleSignature ~= nil and math.abs(signature - BARNABY.obstacleSignature) > 0.001 then
        BARNABY.lastMotion = now
    end
    BARNABY.obstacleSignature = signature

    if not SETTINGS.autoBarnaby or #obstacles == 0 or now - BARNABY.lastMotion > BARNABY.STALL_TIMEOUT then
        return true
    end

    if not robloxFocused() then
        if not BARNABY.focusWarned and type(notify) == "function" then
            BARNABY.focusWarned = true
            pcall(notify, "Auto Barnaby", "Roblox is not focused - click its window so jumps go through.", 4)
        end
        return true
    end

    local risky = SETTINGS.barnabyCollectCoins and SETTINGS.barnabyRiskyCoins
    BARNABY.PRESS_GAP = risky and BARNABY.RISKY_PRESS_GAP or BARNABY.SAFE_PRESS_GAP
    BARNABY.COIN_REWARD = risky and BARNABY.RISKY_COIN_REWARD or BARNABY.SAFE_COIN_REWARD
    BARNABY.SAFE_MARGIN = risky and BARNABY.RISKY_SAFE_MARGIN or BARNABY.SAFE_SAFE_MARGIN

    if now - BARNABY.lastPress < BARNABY.PRESS_GAP then
        return true
    end

    if now - BARNABY.lastDecision < BARNABY.DECISION_INTERVAL then
        return true
    end
    BARNABY.lastDecision = now

    local fishSize = fish.Size
    local fishRadius = (fishSize and fishSize.X or 1) * 0.5

    if barnabyShouldJump(y, velocity, fishPosition.X, fishRadius, obstacles, BARNABY.DEFER_SPACING, SETTINGS.barnabyCollectCoins) then
        pressSpace(BARNABY.PRESS_HOLD)
        BARNABY.lastPress = now
    end

    return true
end

local function doAutoSquirmEscape()
    if not SETTINGS.autoSquirmEscape or PLACE_MODE ~= "main" then
        return false
    end

    if not (SQUIRM.lastSide or UI.roster().Names.SquirmMonster) then
        return false
    end

    local character = LocalPlayer and LocalPlayer.Character

    if not (character and character:GetAttribute("GrabbedBySquirm")) then
        SQUIRM.lastSide = nil
        return false
    end

    local now = tick()

    if KEYS.Held[SQUIRM.VK_LEFT] or KEYS.Held[SQUIRM.VK_RIGHT] or now < SQUIRM.nextPressAt then
        return true
    end

    local useLeft = SQUIRM.lastSide ~= "left"
    local key = useLeft and SQUIRM.VK_LEFT or SQUIRM.VK_RIGHT
    if HYBRID.on() then
        if not HYBRID.struggle(useLeft and "left" or "right") then return true end
    elseif not KEYS.hold(key, SQUIRM.HOLD) then
        return true
    end
    SQUIRM.lastSide = useLeft and "left" or "right"
    SQUIRM.nextPressAt = now + math.max(1 / (SETTINGS.squirmTapRate or 14), SQUIRM.MIN_GAP)

    return true
end

local function doAutoSkillCheck()
    local now = os.clock()
    if not UI.SkillBusy and now < UI.SkillIdleAt then
        return
    end
    UI.SkillIdleAt = now + 1 / 60
    UI.SkillBusy = false

    if doAutoBarnaby() then
        UI.SkillBusy = true
        return
    end

    if PLACE_MODE ~= "main" or not (SETTINGS.autoSkillCheck or SETTINGS.alwaysGolden) then
        return
    end

    if SETTINGS.autoSkillCheck and doTreadmillTapSkillCheck(now) then
        UI.SkillBusy = true
        return
    end

    if now - SKILL.lastPress < SKILL.PRESS_COOLDOWN then
        UI.SkillBusy = true
        return
    end

    local parts = getSkillCheckFrame()
    if not parts then
        return
    end
    UI.SkillBusy = true

    local golden = GOLDEN.active(parts)
    if not golden and not SETTINGS.autoSkillCheck then return end
    if golden and parts.circle then
        pcall(GOLDEN.stretch, parts)
        return
    end
    if golden then
        local okStale, stale = pcall(GOLDEN.pixelsStale, parts)
        if okStale and stale then
            pcall(GOLDEN.aim, parts, now)
            pcall(GOLDEN.fixScale, parts)
            return
        end
        pcall(GOLDEN.aimPixels, parts, now)
    end

    local press = shouldPressSkillCheck(parts, golden and 0 or SETTINGS.skillCheckLead)

    if press then
        if golden then
            pcall(GOLDEN.cut, parts)
        else
            pressSpace()
        end
        SKILL.lastPress = now
    end
end

local function isVisualPart(instance)
    if not instance then
        return false
    end

    if PART_CLASSES[instance.ClassName] then
        return true
    end

    local okPosition, position = pcall(function()
        return instance.Position
    end)

    if okPosition and isVector3(position) then
        return true
    end

    local okCFrame, cframe = pcall(function()
        return instance.CFrame
    end)

    return okCFrame and isCFrame(cframe)
end

local function readPosition(instance)
    if not instance then
        return nil
    end

    local ok, position = pcall(function()
        return instance.Position
    end)

    if ok and isVector3(position) then
        return position
    end

    local okCFrame, cframe = pcall(function()
        return instance.CFrame
    end)

    if okCFrame and isCFrame(cframe) then
        return cframe.Position
    end

    local okValue, value = pcall(function()
        return instance.Value
    end)

    if okValue then
        if isVector3(value) then
            return value
        end

        if isCFrame(value) then
            return value.Position
        end

        if typeof and typeof(value) == "Instance" then
            return readPosition(value)
        end
    end

    return nil
end

local function readSize(instance)
    if not instance then
        return nil
    end

    local ok, size = pcall(function()
        return instance.Size
    end)

    if ok and isVector3(size) then
        return size
    end

    return nil
end

local function findVisualPart(instance)
    if isVisualPart(instance) then
        return instance
    end

    local ok, primaryPart = pcall(function()
        return instance.PrimaryPart
    end)

    if ok and primaryPart and isVisualPart(primaryPart) then
        return primaryPart
    end

    for _, name in ipairs(POSITION_CHILD_NAMES) do
        local child = instance:FindFirstChild(name)
        if child and isVisualPart(child) then
            return child
        end
    end

    local best = nil
    local bestScore = -1
    for _, descendant in ipairs(instance:GetDescendants()) do
        if isVisualPart(descendant) then
            local score = 1
            for index, name in ipairs(POSITION_CHILD_NAMES) do
                if descendant.Name == name then
                    score = 100 - index
                    break
                end
            end

            if score > bestScore then
                best = descendant
                bestScore = score
            end
        end
    end

    return best
end

local function resolvePositionSource(instance)
    if readPosition(instance) then
        return instance
    end

    local okMachine, minigame = pcall(function() return instance:GetAttribute("MinigameType") end)
    if okMachine and minigame then
        local Prompt = instance:FindFirstChild("Prompt")
        if Prompt and readPosition(Prompt) then return Prompt end
    end

    local part = findVisualPart(instance)
    if part and readPosition(part) then
        return part
    end

    for _, name in ipairs(POSITION_CHILD_NAMES) do
        local child = instance:FindFirstChild(name)
        if child and readPosition(child) then
            return child
        end
    end

    for _, descendant in ipairs(instance:GetDescendants()) do
        if readPosition(descendant) then
            return descendant
        end
    end

    return nil
end

local function sourceBelongs(source, item)
    local ok, inside = pcall(function()
        return tostring(source.Address) == tostring(item.Address) or source:IsDescendantOf(item)
    end)
    return ok and inside == true
end

local function getVisualPosition(visual)
    local source = visual.positionSource
    if source and tick() >= (visual.sourceCheckAt or 0) then
        visual.sourceCheckAt = tick() + 2.5 + math.random()
        if not sourceBelongs(source, visual.item) then
            source = nil
            visual.positionSource, visual.positionSourceVt = nil, nil
            visual.nextResolveAt = nil
        end
    end
    if source then
        local position

        if visual.positionIsPart then
            position = source.Position
        else
            position = readPosition(source)
        end

        if position then
            return position
        end
    end

    local now = tick()
    if visual.nextResolveAt and now < visual.nextResolveAt then
        return nil
    end

    if currentResolveBudget <= 0 then
        return nil
    end

    currentResolveBudget = currentResolveBudget - 1
    visual.nextResolveAt = now + 2.5
    visual.positionSource, visual.positionSourceVt = resolvePositionSource(visual.item), nil
    visual.positionIsPart = visual.positionSource ~= nil and PART_CLASSES[visual.positionSource.ClassName] == true
    if visual.positionSource then
        return readPosition(visual.positionSource)
    end

    return nil
end

local function createVisual(item, category, roomName)
    local color = COLORS[category]
    local alertKey, alertKind = alertKeyFor(category, item.Name)
    local lines = {}

    for index = 1, LABEL_LINES do
        lines[index] = { drawing = makeText(LABEL_LINE_HEIGHT, color), text = nil, visible = false }
    end

    local dot = makeDrawing("Circle", color)
    safeSet(dot, "NumSides", 18)
    safeSet(dot, "Radius", 4)
    safeSet(dot, "Thickness", 2)

    local tracer = makeDrawing("Line", color)
    safeSet(tracer, "Thickness", 1)
    safeSet(tracer, "Transparency", 0.7)

    local abilityCooldown = category == "Monsters" and (ABILITY.COOLDOWNS[item.Name] or (ABILITY.METERS[item.Name] and 0)) or nil
    local abilityDraw = nil

    if abilityCooldown then
        abilityDraw = makeText(ABILITY.TEXT_SIZE, color)
    end

    return {
        item = item,
        category = category,
        roomName = roomName,
        alertKey = alertKey,
        alertKind = alertKind,
        positionSource = nil,
        nextResolveAt = 0,
        completionCheckedAt = 0,
        completed = false,
        baseName = nil,
        baseNameRetryAt = nil,
        baseRarity = nil,
        baseRarityKind = nil,
        hidden = false,
        dotOn = nil,
        tracerOn = nil,
        lastColor = nil,
        lines = lines,
        dot = dot,
        tracer = tracer,
        abilityCooldown = abilityCooldown,
        abilityDrawing = abilityDraw,
        abilityShown = nil,
        abilityVisible = false,
    }
end

local function removeVisual(visual)
    if visual.lines then
        for _, line in ipairs(visual.lines) do
            line.drawing:Remove()
        end
    end

    if visual.dot then
        visual.dot:Remove()
    end

    if visual.tracer then
        visual.tracer:Remove()
    end

    if visual.abilityDrawing then
        visual.abilityDrawing:Remove()
    end

end

local function hideVisual(visual)
    if visual.hidden then
        return
    end

    visual.hidden = true
    visual.dotOn = false
    visual.tracerOn = false

    for _, line in ipairs(visual.lines) do
        line.visible = false
        line.drawing.Visible = false
    end

    visual.dot.Visible = false
    visual.tracer.Visible = false

    if visual.abilityDrawing and visual.abilityVisible then
        visual.abilityVisible = false
        visual.abilityDrawing.Visible = false
    end
end

local function cameraWorldToScreen(worldPosition)
    if not WorldToScreen then
        return nil, false
    end

    return WorldToScreen(worldPosition)
end

local function visualIsCompleted(visual)
    if visual.category ~= "Generators" then
        return false
    end

    local now = tick()
    if now - visual.completionCheckedAt < COMPLETION_TTL then
        return visual.completed
    end

    visual.completionCheckedAt = now
    if visual.doneHolder and not FARM.instanceLive(visual, "doneHolder") then visual.doneHolder, visual.doneHolderVt = nil, nil end
    if not (visual.doneHolder and visual.doneHolder.Parent) then
        local stats = visual.item:FindFirstChild("Stats")
        visual.doneHolder = UI.completed(stats)
    end
    local ok, value = pcall(UI.bool, visual.doneHolder)
    visual.completed = ok and value == true
    return visual.completed
end

local function isItemAlert(visual)
    return visual.alertKind == "item"
        and visual.alertKey ~= nil
        and SETTINGS[visual.alertKey] == true
end

local function getVisualColor(visual)
    if visualIsCompleted(visual) then
        return COLORS.CompletedGenerator
    end

    if SETTINGS.showInUseGenerators and visual.category == "Generators" then
        local now = tick()
        if now - (visual.inUseCheckedAt or 0) >= 0.25 then
            visual.inUseCheckedAt = now
            visual.inUse = false

            if not visual.useHolders then
                local stats = visual.item:FindFirstChild("Stats")
                local first = stats and stats:FindFirstChild("ActivePlayer")
                if first then
                    visual.useHolders = {first}
                    for slot = 2, 8 do
                        local holder = stats:FindFirstChild("ActivePlayer" .. slot)
                        if not holder then break end
                        table.insert(visual.useHolders, holder)
                    end
                end
            end
            local holders = visual.useHolders
            local localName = LocalPlayer and LocalPlayer.Name

            if holders then
                local slots = #holders
                local taken = 0
                local byOther = false

                for index = 1, slots do
                    local holder = holders[index]
                    local occupantName = UI.valuePlayer(holder)

                    if occupantName then
                        taken = taken + 1
                        if occupantName ~= localName then
                            byOther = true
                        end
                    end
                end

                visual.inUse = byOther and taken >= slots
            end
        end

        if visual.inUse then
            return COLORS.InUseGenerator
        end
    end

    if isItemAlert(visual) then
        return COLORS.ItemAlert
    end

    return COLORS[visual.category]
end

local function researchCapsuleMonster(item)
    if item.Name == "Capsule" then return "BlueBobette" end
    local prompt = item:FindFirstChild("Prompt")
    local holder = prompt and prompt:FindFirstChild("Monster")
    return holder and STRINGS.clean(STRINGS.read(holder)) or nil
end

local function machineTypeLabel(item)
    local value = item:GetAttribute("MinigameType")

    if type(value) ~= "string" or value == "" then
        return nil
    end

    local Labels = {MACHINE_TYPE_LABELS[value] or value}

    for slot = 2, 8 do
        local extra = item:GetAttribute("Prompt" .. slot .. "MinigameType")
        if type(extra) ~= "string" or extra == "" then break end
        table.insert(Labels, MACHINE_TYPE_LABELS[extra] or extra)
    end

    return table.concat(Labels, " & ")
end

local function getVisualName(visual)
    local name = visual.baseName

    if name and visual.baseNameRetryAt and tick() >= visual.baseNameRetryAt then
        name = nil
    end

    if not name then
        name = visual.item.Name
        visual.baseNameRetryAt = nil
        visual.baseRarity = nil
        visual.baseRarityKind = nil

        if visual.category == "Generators" then
            name = "Ichor Extractor"
        elseif visual.category == "ResearchCapsules" then
            local monster = researchCapsuleMonster(visual.item)
            if monster then
                local info = MONSTER_INFO[monster]
                name = ((info and info.name) or (monster:gsub("Monster$", ""))) .. " Research"
                visual.baseRarity = info and info.rarity or nil
                visual.baseRarityKind = "twisted"
            else
                name = "Research Capsule"
                visual.baseNameRetryAt = tick() + NAME_RETRY_INTERVAL
            end
        elseif visual.category == "Doors" then
            name = DOOR_INFO.name
        elseif visual.category == "Presents" then
            name = name == "Christmas26GiftTree" and "Gift Tree" or "Present"
        elseif visual.category == "Monsters" then
            local info = MONSTER_INFO[name]
            if info then
                name = info.name
                visual.baseRarity = info.rarity
                visual.baseRarityKind = "twisted"
            else
                name = name:gsub("Monster$", "")
            end
        else
            local info = ITEM_INFO[name]
            if info then
                name = info.name
                if not NO_RARITY_CATEGORIES[visual.category] then
                    visual.baseRarity = info.rarity
                    visual.baseRarityKind = "item"
                end
            end
        end

        visual.baseName = name
    end

    local percent = nil

    if visual.category == "Generators" then
        if not visual.fillRequired then
            local stats = visual.item:FindFirstChild("Stats")
            visual.fillCurrent = stats and stats:FindFirstChild("CurrentAmount")
            visual.fillRequired = stats and stats:FindFirstChild("RequiredAmount")
        end

        local now = tick()
        if now >= (visual.fillAt or 0) then
            visual.fillAt = now + 0.25
            visual.fillValue = UI.read(visual.fillCurrent)
            visual.fillMax = UI.read(visual.fillRequired)
        end
        local current = visual.fillValue
        local required = visual.fillMax
        if UI.fill(current, required) then
            percent = math.clamp(math.floor(current / required * 100 + 0.5), 0, 100)
        end
    end

    local completed = visualIsCompleted(visual)

    if not percent and not completed then
        return name, visual.baseRarity
    end

    if visual.nameTextBase ~= name or visual.nameTextPercent ~= percent or visual.nameTextCompleted ~= completed then
        visual.nameTextBase = name
        visual.nameTextPercent = percent
        visual.nameTextCompleted = completed

        local text = name
        if percent then
            text = text .. " " .. percent .. "%"
        end
        if completed then
            text = text .. " - COMPLETED"
        end
        visual.nameText = text
    end

    return visual.nameText, visual.baseRarity
end

local function addCandidate(item, category, roomName)
    local key = category .. ":" .. getIdentity(item)
    activeKeys[key] = true

    if not tracked[key] then
        tracked[key] = createVisual(item, category, roomName)
    else
        local visual = tracked[key]
        if visual.category ~= category then
            visual.category = category
            visual.alertKey, visual.alertKind = alertKeyFor(category, item.Name)
            visual.baseName = nil
            visual.baseNameRetryAt = nil
            visual.baseRarity = nil
            visual.baseRarityKind = nil
            visual.completionCheckedAt = 0
        end

        visual.roomName = roomName
    end
end

local function newHitList()
    return { order = {}, byName = {} }
end

local function addHit(hits, display)
    local entry = hits.byName[display]

    if entry then
        entry.count = entry.count + 1
        return
    end

    entry = { name = display, count = 1 }
    hits.byName[display] = entry
    hits.order[#hits.order + 1] = entry
end

local function formatHits(hits)
    local parts = {}

    for _, entry in ipairs(hits.order) do
        parts[#parts + 1] = entry.count > 1 and (entry.name .. " x" .. entry.count) or entry.name
    end

    return table.concat(parts, ", ")
end

local function checkAlert(present, hits, instance, key, infoTable)
    if not key then
        return
    end

    local id = getIdentity(instance)
    present[id] = true

    if not SETTINGS[key] or alertSeen[id] then
        return
    end

    local info = infoTable[instance.Name]
    addHit(hits, (info and info.name) or (instance.Name:gsub("Monster$", "")))
end

local function announceAlerts(monsterHits, itemHits)
    local monsterText = formatHits(monsterHits)
    local itemText = formatHits(itemHits)

    if monsterText == "" and itemText == "" then
        return
    end

    local title, body

    if itemText == "" then
        title, body = "Twisted Spawned", monsterText
    elseif monsterText == "" then
        title, body = "Item Found", itemText
    else
        title = "Twisteds & Items"
        body = "Twisted: " .. monsterText .. "  |  Items: " .. itemText
    end

    if type(notify) == "function" then
        pcall(notify, title, body, ALERT_DURATION)
    end
end

local function doorUsed(door)
    local ok, used = pcall(function()
        return door:GetAttribute("TrickOrTreatUsed")
    end)
    return ok and used == true
end

local function categoryForChild(folderKey, child)
    if folderKey == "HolidayPickups" then return "Special" end
    if folderKey == "TrickOrTreatDoors" then return not doorUsed(child) and "Doors" or nil end
    if folderKey == "Christmas26Presents" then return "Presents" end
    if folderKey == "Items" then
        local special = ITEM_CATEGORIES[child.Name]
        if special == false then
            return nil
        end
        if special then
            return special
        end
    end

    return folderKey
end

local function scanFolder(children, folderKey, roomName)
    for _, child in ipairs(children) do
        local category = categoryForChild(folderKey, child)
        local enabled = category and SETTINGS[CATEGORY_ENABLED[category]]

        if category and not enabled then
            enabled = alertEnabledFor(category, child.Name)
        end

        if enabled then
            addCandidate(child, category, roomName)
        end
    end
end

local function scanVisuals()
    activeKeys = {}
    local currentRoom = Workspace:FindFirstChild("CurrentRoom")

    if not currentRoom then
        return
    end

    local present = {}
    local monsterHits = newHitList()
    local itemHits = newHitList()
    local monsterAlertsOn = anyAlertEnabled(ALERT_MONSTERS)
    local itemAlertsOn = anyAlertEnabled(ALERT_ITEMS)
    local blotOn = SETTINGS.showMonsters or alertEnabledFor("Monsters", "BlottMonster")

    for _, room in ipairs(currentRoom:GetChildren()) do
        local blot = false
        for _, folderInfo in ipairs(FOLDERS) do
            local key = folderInfo.key
            local wanted = anyEnabled(folderInfo.enabledKeys)
                or (monsterAlertsOn and key == "Monsters")
                or (itemAlertsOn and (key == "Items" or key == "HolidayPickups" or key == "TrickOrTreatDoors"))
            if wanted or key == "Monsters" or key == "Items" or key == "HolidayPickups" or key == "TrickOrTreatDoors" then
                local folder = room:FindFirstChild(key)
                if folder then
                    local children = folder:GetChildren()
                    if key == "Monsters" then
                        local models = {}
                        for _, child in ipairs(children) do
                            if not FARM.notMonster(child.Name) then models[#models + 1] = child end
                        end
                        children = models
                        for _, child in ipairs(children) do
                            checkAlert(present, monsterHits, child, ALERT_BY_MONSTER[child.Name], MONSTER_INFO)
                            if child.Name == "BlottMonster" then blot = true end
                        end
                    elseif key == "Items" or key == "HolidayPickups" then
                        for _, child in ipairs(children) do
                            checkAlert(present, itemHits, child, ALERT_BY_ITEM[child.Name], ITEM_INFO)
                        end
                    elseif key == "TrickOrTreatDoors" then
                        for _, child in ipairs(children) do
                            if not doorUsed(child) then checkAlert(present, itemHits, child, "itemAlertDoors", DOOR_INFO) end
                        end
                    end
                    if wanted then
                        scanFolder(children, key, room.Name)
                    end
                end
            end
        end

        if blot and blotOn then
            for index = 1, FOLDERS.BLOT_ZONE_MAX do
                local zone = room:FindFirstChild(FOLDERS.BLOT_ZONE_PREFIX .. index)
                if zone then
                    for _, hand in ipairs(zone:GetChildren()) do
                        if hand.ClassName == "Model" and hand.Name:sub(1, #FOLDERS.BLOT_HAND_PREFIX) == FOLDERS.BLOT_HAND_PREFIX then
                            addCandidate(hand, "Monsters", room.Name)
                        end
                    end
                end
            end
        end
    end

    alertSeen = present
    announceAlerts(monsterHits, itemHits)

    for key, visual in pairs(tracked) do
        if not activeKeys[key] or visual.dead or not visual.item.Parent then
            removeVisual(visual)
            tracked[key] = nil
        end
    end
end

local function uiValue(id, fallback)
    local value = UI.GetValue(id)
    if value == nil then
        return fallback
    end

    return value
end

local function refreshSettingsFromUi()
    for id, Bind in pairs(UI.Binds) do
        local value = UI.GetValue(id)
        if value ~= nil then
            SETTINGS[Bind.Key] = Bind.Map and Bind.Map(value) or value
        end
    end

    local twisteds = uiValue("dw_alert_twisteds", nil)
    if twisteds then
        for _, entry in ipairs(ALERT_MONSTERS) do
            SETTINGS[entry.key] = twisteds[entry.label] == true
        end
    end

    local items = uiValue("dw_alert_items", nil)
    if items then
        for _, entry in ipairs(ALERT_ITEMS) do
            SETTINGS[entry.key] = items[entry.label] == true
        end
    end

    local Keybind = VantaUI.Options.dw_esp_key
    if Keybind and Keybind.Key then SETTINGS.espKey = Keybind.Key end
    if UI.Window then SETTINGS.menuKey = UI.Window.MenuKey end
    FARM.Debug.Enabled = FARM.Debug.Forced or SETTINGS.debugLog == true

    autoSaveConfig()
end

function ABILITY.newSproutTendril(entry)
    local folder = entry.model.Parent
    local map = folder and folder.Parent
    if not map then
        return false
    end

    local Seen = {}
    local fresh = false
    for _, Tendril in ipairs(UI.sproutTendrils(map)) do
        local address = tostring(Tendril.Address)
        Seen[address] = true
        if not (entry.tendrils and entry.tendrils[address]) then fresh = true end
    end
    entry.tendrils = Seen
    return fresh
end

function ABILITY.pollDebuff(spec, now)
    if now - spec.checkedAt < ABILITY.POLL_INTERVAL then
        return
    end

    spec.checkedAt = now
    local seen = spec.seen
    local current = {}
    local prefix = "Debuff_" .. spec.debuff .. "_"
    local pattern = "%d+:([%d%.]+):" .. spec.source

    local Holders, Old = {}, spec.Holders or {}
    for _, player in ipairs(Players:GetPlayers()) do
        local key = player.UserId
        local character = player.Character

        if character then
            local okAddress, address = pcall(function() return tostring(character.Address) end)
            local Holder = okAddress and (Old[address] or {Address = tonumber(address)}) or {}
            Holder.Model = character
            if okAddress then Holders[address] = Holder end
            local marks = {}
            local active = nil
            if ABILITY.characterAttr(Holder, character, prefix .. "Source") == spec.source then
                active = "active:" .. tostring(ABILITY.characterAttr(Holder, character, prefix .. "EndTime"))
                marks[active] = true
            end

            local hadPending = false
            local pending = ABILITY.characterAttr(Holder, character, prefix .. "Pending")
            if type(pending) == "string" then
                for endTime in pending:gmatch(pattern) do
                    marks["pending:" .. endTime] = true
                    hadPending = true
                end
            end

            local previous = seen[key]
            if previous then
                for mark in pairs(marks) do
                    if not previous.marks[mark] and (mark ~= active or not previous.hadPending) then
                        spec.firedAt = now
                    end
                end
            end

            current[key] = { marks = marks, hadPending = hadPending }
        end
    end

    spec.seen = current
    spec.Holders = Holders
end

function ABILITY.characterAttr(Holder, character, name)
    if Holder.Address then return FARM.attrRead(Holder, character, name, Holder.Address) end
    local ok, value = pcall(function() return character:GetAttribute(name) end)
    return ok and value or nil
end

function ABILITY.meterColor(value)
    local Colors = ABILITY.METER_COLORS
    for i = 1, #Colors - 1 do
        local a, b = Colors[i], Colors[i + 1]
        if value <= b[1] then
            local t = math.clamp((value - a[1]) / (b[1] - a[1]), 0, 1)
            return Color3.fromRGB(math.floor(a[2] + (b[2] - a[2]) * t + 0.5), math.floor(a[3] + (b[3] - a[3]) * t + 0.5), math.floor(a[4] + (b[4] - a[4]) * t + 0.5))
        end
    end
    local last = Colors[#Colors]
    return Color3.fromRGB(last[2], last[3], last[4])
end

function ABILITY.pollMeter(entry, now)
    local M = entry.meter
    if now < (entry.meterAt or 0) then return end
    entry.meterAt = now + M.Every
    local T = FARM.twisted(entry.model)
    if not T then return end
    local value
    if M.Done and FARM.twistedAttr(T, M.Done) == true then
        entry.enraged = true
        value = 100
    elseif M.Gui then
        entry.enraged = false
        local Node = entry.model
        for _, name in ipairs(M.Gui) do
            Node = Node and Node:FindFirstChild(name)
        end
        local scale = Node and GOLDEN.scale(Node, "GuiScaleSize")
        value = type(scale) == "number" and scale == scale and math.clamp(math.floor(scale * 100 + 0.5), 0, 100) or (entry.bar or 0)
    else
        value = FARM.twistedAttr(T, M.Bar)
        value = type(value) == "number" and math.clamp(math.floor(value + 0.5), 0, 100) or 0
    end
    local last = entry.bar
    if value <= 0 then
        entry.trend = "calm"
    elseif last and value > last then
        entry.trend, entry.trendAt = "rising", now
    elseif last and value < last then
        entry.trend, entry.trendAt = "calming", now
    elseif not entry.trend or entry.trend == "calm" or now - (entry.trendAt or 0) > M.Hold then
        entry.trend = "steady"
    end
    entry.bar = value
end

function ABILITY.poll(entry, now)
    if now - entry.checkedAt < ABILITY.POLL_INTERVAL then
        return
    end

    entry.checkedAt = now
    local model = entry.model

    if entry.meter then
        ABILITY.pollMeter(entry, now)
        return
    end

    local spec = ABILITY.DEBUFF_ABILITIES[entry.name]
    if spec then
        ABILITY.pollDebuff(spec, now)
        if entry.debuffFired ~= spec.firedAt then
            entry.debuffFired = spec.firedAt
            if entry.readyAt - now < entry.cooldown - ABILITY.REARM_AFTER then
                entry.readyAt = now + entry.cooldown
            end
        end

        return
    end

    if entry.name == ABILITY.SQUIRM_MONSTER then
        local T = FARM.twisted(model)
        local grabbed = T and FARM.twistedAttr(T, "GrabbedPlayer")
        local holding = T ~= nil and (FARM.twistedAttr(T, "SquirmState") == "HOLDING" or (type(grabbed) == "string" and grabbed ~= ""))
        if entry.active and not holding then
            entry.readyAt = now + entry.cooldown
        end

        entry.active = holding
        return
    end

    if entry.name == ABILITY.DESSA_MONSTER then
        if not (entry.root and entry.root.Parent) then
            entry.root = model:FindFirstChild("HumanoidRootPart")
        end
        local ok, position = pcall(function() return entry.root.Position end)
        local charging = false
        if ok and position then
            if entry.lastPosition and now > entry.lastAt then
                local dx, dz = position.X - entry.lastPosition.X, position.Z - entry.lastPosition.Z
                charging = math.sqrt(dx * dx + dz * dz) / (now - entry.lastAt) > ABILITY.DESSA_CHARGE_SPEED
            end
            entry.lastPosition, entry.lastAt = position, now
        end
        if charging and not entry.active and entry.readyAt - now < entry.cooldown - ABILITY.REARM_AFTER then
            entry.readyAt = now + entry.cooldown
        end
        entry.active = charging
        return
    end

    if entry.name == ABILITY.DIODA_MONSTER then
        local Room = UI.map()
        local key
        local Parts = {Workspace:FindFirstChild("DiodaChargeCore")}
        for _, name in ipairs(ABILITY.DIODA_TELLS) do
            local Part = Room and Room:FindFirstChild(name)
            if Part then table.insert(Parts, Part) end
        end
        for _, Part in ipairs(Parts) do
            local ok, address = pcall(function() return Part.Address end)
            key = (key or "") .. tostring(ok and address or Part.Name) .. ";"
        end
        if key and key ~= entry.tellKey and entry.readyAt - now < entry.cooldown - ABILITY.REARM_AFTER then
            entry.readyAt = now + entry.cooldown
        end
        entry.tellKey = key
        return
    end

    if entry.name == ABILITY.BOBETTE_MONSTER then
        local T = FARM.twisted(model)
        if not T then return end
        local C = ABILITY.BOBETTE_COOLDOWN
        local scale = (tonumber(FARM.twistedAttr(T, "BobetteForm")) or 1) >= 3 and C.Stage3Scale or 1
        local snow, stomp = FARM.twistedAttr(T, "SnowballStart"), FARM.twistedAttr(T, "StompStart")
        -- the value already there when the card appears is an old attack, only a change starts the timer
        if entry.seenAttacks then
            if snow ~= nil and snow ~= entry.snowStart then
                entry.cooldown = C.Snowball * scale
                entry.readyAt = now + entry.cooldown
            elseif stomp ~= nil and stomp ~= entry.stompStart then
                entry.cooldown = C.Stomp * scale
                entry.readyAt = now + entry.cooldown
            end
        end
        entry.seenAttacks, entry.snowStart, entry.stompStart = true, snow, stomp
        return
    end

    if entry.name == ABILITY.SPROUT_MONSTER then
        if ABILITY.newSproutTendril(entry) then
            entry.readyAt = now + entry.cooldown - ABILITY.SPROUT_DELAY - 0.1
        end

        return
    end

    if not (entry.root and entry.root.Parent) then
        entry.root = model:FindFirstChild("HumanoidRootPart")
    end
    local root = entry.root
    local active = root ~= nil and root:FindFirstChild(ABILITY.WINDUP_SOUND) ~= nil

    if not active then
        local T = FARM.twisted(model)
        active = T ~= nil and FARM.twistedAttr(T, "UsingAbility") == true
    end

    if not active then
        if not (entry.grabbing and entry.grabbing.Parent) then
            entry.grabbing = model:FindFirstChild("Grabbing")
        end
        active = entry.grabbing ~= nil and UI.bool(entry.grabbing) == true
    end

    if active and not entry.active and entry.readyAt - now < entry.cooldown - ABILITY.REARM_AFTER then
        entry.readyAt = now + entry.cooldown
    end

    entry.active = active
end

function ABILITY.label(entry, now)
    if entry.meter then
        local value, trend = entry.bar or 0, entry.trend or "calm"
        if entry.enraged then trend = "enraged" end
        if entry.textBar ~= value or entry.textTrend ~= trend then
            entry.textBar, entry.textTrend = value, trend
            if entry.enraged then
                entry.text = "ENRAGED"
            elseif entry.meter.Plain then
                entry.text = string.format("%d%%", value)
            else
                entry.text = string.format("%d%% %s", value, string.upper(trend))
            end
        end
        return entry.text
    end

    local remaining = entry.readyAt - now

    if remaining <= 0 then
        return ABILITY.READY_TEXT
    end

    local tenths = math.ceil(remaining * 10)

    if entry.tenths ~= tenths then
        entry.tenths = tenths
        entry.text = string.format("%.1fs", tenths / 10)
    end

    return entry.text
end

local function abilityLabel(visual, now)
    local entry = ABILITY.entries[getIdentity(visual.item)]
    if not entry then
        return visual.abilityCooldown == 0 and "" or ABILITY.READY_TEXT
    end

    return ABILITY.label(entry, now)
end

function ABILITY.iconPath(name)
    return ABILITY.ICON_FOLDER .. "/" .. tostring(ABILITY.ICONS[name]) .. ".dat"
end

function ABILITY.loadCachedIcon(name)
    if ABILITY.iconData[name] then
        return true
    end

    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return false
    end

    local path = ABILITY.iconPath(name)
    local okRead, cached = pcall(function()
        return isfile(path) and readfile(path) or nil
    end)

    if okRead and type(cached) == "string" and cached:sub(1, 4) == ABILITY.PNG_SIGNATURE then
        ABILITY.iconData[name] = cached
        ABILITY.iconState[name] = "done"
        return true
    end

    return false
end

function ABILITY.requestIcon(name)
    local state = ABILITY.iconState[name]
    if state == "loading" or state == "done" or (type(state) == "number" and tick() < state) then
        return
    end

    local id = ABILITY.ICONS[name]
    if not id or type(httpget) ~= "function" then
        ABILITY.iconState[name] = "done"
        return
    end

    if ABILITY.loadCachedIcon(name) then
        return
    end

    local path = ABILITY.iconPath(name)
    ABILITY.iconState[name] = "loading"
    task.spawn(function()
        local ok, body = pcall(httpget, ABILITY.THUMB_URL .. tostring(id))
        local url = ok and type(body) == "string" and body:match('"state":"Completed","imageUrl":"([^"]+)"')

        if url then
            local okImage, data = pcall(httpget, url)
            if okImage and type(data) == "string" and data:sub(1, 4) == ABILITY.PNG_SIGNATURE then
                ABILITY.iconData[name] = data
                ABILITY.iconState[name] = "done"
                UI.folder(ABILITY.ICON_FOLDER)
                pcall(writefile, path, data)
                return
            end
        end

        ABILITY.iconState[name] = tick() + ABILITY.ICON_RETRY
    end)
end

function ABILITY.precacheIcons()
    local ready = true
    for name in pairs(ABILITY.ICONS) do
        ABILITY.requestIcon(name)
        if not ABILITY.iconData[name] then
            ready = false
        end
    end

    ABILITY.iconsReady = ready
    ABILITY.precacheAt = tick() + 1
end

function ABILITY.notifyLoaded()
    ABILITY.loadedNotified = true
    if type(notify) ~= "function" then
        return
    end

    pcall(notify, "Dandy's World", "Loaded. Made by VantaH.", 4)
    if PLACE_MODE == "other" then
        pcall(notify, "Dandy's World", "Unknown place " .. tostring(game.PlaceId) .. " - auto skill check and Auto Barnaby are off here.", 5)
    end
end

function ABILITY.showPrompt()
    local P = ABILITY.PROMPT
    local Dialog, Body = UI.dialog("Twisted Icons", "Dandy's World", "CACHE", P.SIZE, function()
        ABILITY.choosePrompt(false)
    end)
    ABILITY.prompt = {Window = Dialog}
    Body:AddParagraph({Content = P.TITLE .. "\n" .. P.SUBTITLE})
    Body:AddButton({Title = "Yes", Primary = true, Callback = function()
        ABILITY.choosePrompt(true)
    end})
    Body:AddButton({Title = "No", Callback = function()
        ABILITY.choosePrompt(false)
    end})
end

function ABILITY.removePrompt()
    local prompt = ABILITY.prompt
    if not prompt then return end
    ABILITY.prompt = nil
    pcall(function()
        prompt.Window:Destroy()
    end)
end

function ABILITY.choosePrompt(cache)
    if not ABILITY.prompt then return end
    ABILITY.removePrompt()

    if not cache then
        ABILITY.notifyLoaded()
        return
    end

    if type(notify) == "function" then
        pcall(notify, "Dandy's World", "Caching images", 3)
    end

    ABILITY.downloadEnabled = true
    ABILITY.cacheStartedAt = tick()
    ABILITY.precacheAt = ABILITY.cacheStartedAt + ABILITY.PRECACHE_DELAY
end

function ABILITY.startIconCache()
    local ready = true
    for name in pairs(ABILITY.ICONS) do
        if not ABILITY.loadCachedIcon(name) then
            ready = false
        end
    end

    ABILITY.iconsReady = ready
    if ready then
        ABILITY.notifyLoaded()
    else
        ABILITY.showPrompt()
        if not ABILITY.prompt then
            ABILITY.notifyLoaded()
        end
    end
end

function ABILITY.removeCard(entry)
    local card = entry.card
    if not card then
        return
    end

    for _, key in ipairs({ "name", "timer", "icon", "missing" }) do
        if card[key] then
            pcall(function()
                card[key]:Remove()
            end)
        end
    end

    entry.card = nil
end

function ABILITY.scan(now)
    if now < ABILITY.scanAt then
        return
    end

    ABILITY.scanAt = now + ABILITY.SCAN_INTERVAL
    local seen = ABILITY.seen
    for key in pairs(seen) do
        seen[key] = nil
    end

    local room = Workspace:FindFirstChild("CurrentRoom")
    if room then
        for _, child in ipairs(room:GetChildren()) do
            local folder = child:FindFirstChild("Monsters")
            if folder then
                for _, model in ipairs(folder:GetChildren()) do
                    local cooldown = ABILITY.COOLDOWNS[model.Name] or (ABILITY.METERS[model.Name] and 0)
                    if cooldown then
                        local key = getIdentity(model)
                        seen[key] = true

                        if not ABILITY.entries[key] then
                            ABILITY.seq = ABILITY.seq + 1
                            ABILITY.entries[key] = {
                                model = model,
                                name = model.Name,
                                cooldown = cooldown,
                                readyAt = 0,
                                active = false,
                                checkedAt = 0,
                                order = ABILITY.seq,
                                debuffFired = ABILITY.DEBUFF_ABILITIES[model.Name] and ABILITY.DEBUFF_ABILITIES[model.Name].firedAt,
                                meter = ABILITY.METERS[model.Name],
                            }
                            ABILITY.dirty = true
                        end
                    end
                end
            end
        end
    end

    for key, entry in pairs(ABILITY.entries) do
        if not seen[key] or not entry.model.Parent then
            ABILITY.removeCard(entry)
            ABILITY.entries[key] = nil
            ABILITY.dirty = true
        end
    end

    if ABILITY.dirty then
        ABILITY.dirty = false
        local list = ABILITY.list
        for index = #list, 1, -1 do
            list[index] = nil
        end

        for _, entry in pairs(ABILITY.entries) do
            list[#list + 1] = entry
        end

        table.sort(list, function(a, b)
            return a.order < b.order
        end)
    end
end

function ABILITY.drawCard(entry, index, viewport, now)
    local P = ABILITY.PANEL
    local card = entry.card
    local white = Color3.fromRGB(255, 255, 255)

    if not card then
        card = {}
        card.name = makeText(P.NAME_SIZE, white, false)
        local info = MONSTER_INFO[entry.name]
        safeSet(card.name, "Text", (info and info.name) or entry.name)

        card.timer = makeText(P.TIMER_SIZE, white, false)

        entry.card = card
    end

    if not card.icon then
        local data = ABILITY.iconData[entry.name]
        if data then
            card.icon = makeDrawing("Image", white)
            safeSet(card.icon, "Data", data)
            safeSet(card.icon, "Size", Vector2.new(P.ICON, P.ICON))
            safeSet(card.icon, "ZIndex", 51)
            if card.missing then
                pcall(function()
                    card.missing:Remove()
                end)
                card.missing = nil
            end
            card.x = nil
            card.visible = false
        elseif not card.missing then
            card.missing = makeText(ABILITY.MISSING_SIZE, white)
            safeSet(card.missing, "Text", ABILITY.MISSING_TEXT)
            card.x = nil
            card.visible = false
        end
    end

    local text = ABILITY.label(entry, now)
    if card.shown ~= text then
        card.shown = text
        card.timer.Text = text
    end
    if entry.meter and card.colorBar ~= entry.bar then
        card.colorBar = entry.bar
        local bar, calm = entry.bar or 0, entry.meter.Calm
        local color
        if calm then
            color = bar >= calm and ABILITY.meterColor((bar - calm) / (100 - calm) * 100) or white
        else
            color = bar > 1 and ABILITY.meterColor(bar) or white
        end
        safeSet(card.timer, "Color", color)
    end

    local x = viewport.X - P.WIDTH - P.RIGHT
    local y = viewport.Y * P.TOP + (index - 1) * (P.HEIGHT + P.GAP)
    if card.x ~= x or card.y ~= y then
        card.x = x
        card.y = y
        local textX = x + P.PAD + P.ICON + 12
        card.name.Position = Vector2.new(textX, y + P.NAME_Y)
        card.timer.Position = Vector2.new(textX, y + P.TIMER_Y)
        if card.icon then
            card.icon.Position = Vector2.new(x + P.PAD, y + (P.HEIGHT - P.ICON) / 2)
        end
        if card.missing then
            card.missing.Position = Vector2.new(x + P.PAD + P.ICON / 2, y + (P.HEIGHT - ABILITY.MISSING_SIZE) / 2)
        end
    end

    if not card.visible then
        card.visible = true
        card.name.Visible = true
        card.timer.Visible = true
        if card.icon then
            card.icon.Visible = true
        end
        if card.missing then
            card.missing.Visible = true
        end
    end
end

function ABILITY.hidePanel()
    if not ABILITY.panelShown then
        return
    end

    ABILITY.panelShown = false
    for _, entry in pairs(ABILITY.entries) do
        local card = entry.card
        if card and card.visible then
            card.visible = false
            card.name.Visible = false
            card.timer.Visible = false
            if card.icon then
                card.icon.Visible = false
            end
            if card.missing then
                card.missing.Visible = false
            end
        end
    end
end

function ABILITY.update()
    local now = tick()

    if ABILITY.downloadEnabled then
        if not ABILITY.iconsReady and now >= ABILITY.precacheAt then
            ABILITY.precacheIcons()
        end

        if not ABILITY.loadedNotified and (ABILITY.iconsReady or now - ABILITY.cacheStartedAt >= ABILITY.LOADED_TIMEOUT) then
            ABILITY.notifyLoaded()
        end
    end

    local drawing = SETTINGS.showAbilityTimer
    if not drawing then
        ABILITY.hidePanel()
        if not (FARM.active and PLACE_MODE == "main") then return end
    end

    ABILITY.scan(now)

    local camera = Workspace.CurrentCamera
    local viewport = drawing and camera and camera.ViewportSize

    for index, entry in ipairs(ABILITY.list) do
        ABILITY.poll(entry, now)
        if viewport then
            ABILITY.drawCard(entry, index, viewport, now)
            ABILITY.panelShown = true
        end
    end
end

function PLAYERS.makeLine()
    return { drawing = makeText(PLAYERS.TEXT_SIZE, PLAYERS.WHITE), text = nil, low = nil, visible = false }
end

function PLAYERS.entryFor(userId)
    local entry = PLAYERS.entries[userId]

    if not entry then
        entry = { health = PLAYERS.makeLine(), stamina = PLAYERS.makeLine() }
        PLAYERS.entries[userId] = entry
    end

    return entry
end

function PLAYERS.showLine(line, text, low, x, y)
    if line.text ~= text then
        line.text = text
        line.drawing.Text = text
    end

    if line.low ~= low then
        line.low = low
        line.drawing.Color = low and PLAYERS.LOW or PLAYERS.WHITE
    end

    line.drawing.Position = Vector2.new(x, y)

    if not line.visible then
        line.visible = true
        line.drawing.Visible = true
    end
end

function PLAYERS.hideLine(line)
    if line.visible then
        line.visible = false
        line.drawing.Visible = false
    end
end

function PLAYERS.hide(entry)
    PLAYERS.hideLine(entry.health)
    PLAYERS.hideLine(entry.stamina)
end

function PLAYERS.removeEntry(entry)
    pcall(function()
        entry.health.drawing:Remove()
    end)

    pcall(function()
        entry.stamina.drawing:Remove()
    end)
end

function PLAYERS.drawOne(player, cameraPosition)
    local entry = PLAYERS.entryFor(player.UserId)
    local character = player.Character
    if not character then
        PLAYERS.hide(entry)
        return
    end

    local address = character.Address
    if entry.charAddress ~= address or not (entry.maximum and entry.root and entry.root.Parent) then
        entry.charAddress = address
        entry.root = character:FindFirstChild("HumanoidRootPart")
        entry.humanoid = character:FindFirstChild("Humanoid")
        local stats = character:FindFirstChild("Stats")
        entry.current = stats and stats:FindFirstChild("CurrentStamina")
        entry.maximum = stats and stats:FindFirstChild("Stamina")
    end
    local root, humanoid, current, maximum = entry.root, entry.humanoid, entry.current, entry.maximum

    if not (root and humanoid and current and maximum) then
        PLAYERS.hide(entry)
        return
    end

    local health = humanoid.Health or 0
    if health <= 0 then
        PLAYERS.hide(entry)
        return
    end

    local position = root.Position
    if (position - cameraPosition).Magnitude > SETTINGS.maxDistance then
        PLAYERS.hide(entry)
        return
    end

    local screenPosition, onScreen = cameraWorldToScreen(position - Vector3.new(0, PLAYERS.FOOT_DROP, 0))
    if not (screenPosition and onScreen) then
        PLAYERS.hide(entry)
        return
    end

    local top = screenPosition.Y + PLAYERS.LABEL_GAP

    if SETTINGS.showPlayerHealth then
        local hearts = math.max(0, math.floor(health + 0.5))
        local maxHearts = math.max(1, math.floor((humanoid.MaxHealth or 3) + 0.5))
        PLAYERS.showLine(entry.health, hearts .. "/" .. maxHearts .. " HP", hearts <= PLAYERS.LOW_HEALTH, screenPosition.X, top)
        top = top + PLAYERS.TEXT_SIZE
    else
        PLAYERS.hideLine(entry.health)
    end

    if SETTINGS.showPlayerStamina then
        local stamina = UI.read(current) or 0
        local text = math.floor(stamina + 0.5) .. "/" .. math.floor((UI.read(maximum) or 0) + 0.5) .. " SP"
        PLAYERS.showLine(entry.stamina, text, stamina < SETTINGS.lowStaminaThreshold, screenPosition.X, top)
    else
        PLAYERS.hideLine(entry.stamina)
    end
end

function PLAYERS.update(now)
    if not (SETTINGS.enabled and (SETTINGS.showPlayerHealth or SETTINGS.showPlayerStamina)) then
        for _, entry in pairs(PLAYERS.entries) do
            PLAYERS.hide(entry)
        end

        return
    end

    if now < (PLAYERS.drawAt or 0) then
        return
    end
    PLAYERS.drawAt = now + SETTINGS.updateInterval

    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end

    local cameraPosition = camera.CFrame.Position
    local localId = LocalPlayer.UserId
    local prune = now >= PLAYERS.pruneAt

    if prune then
        PLAYERS.pruneAt = now + PLAYERS.PRUNE_INTERVAL

        for userId in pairs(PLAYERS.seen) do
            PLAYERS.seen[userId] = nil
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        local userId = player.UserId

        if userId ~= localId then
            if prune then
                PLAYERS.seen[userId] = true
            end

            pcall(PLAYERS.drawOne, player, cameraPosition)
        end
    end

    if prune then
        for userId, entry in pairs(PLAYERS.entries) do
            if not PLAYERS.seen[userId] then
                PLAYERS.removeEntry(entry)
                PLAYERS.entries[userId] = nil
            end
        end
    end
end

function PLAYERS.cleanup()
    for userId, entry in pairs(PLAYERS.entries) do
        PLAYERS.removeEntry(entry)
        PLAYERS.entries[userId] = nil
    end
end

function FARM.guiMatches(address, offset, position)
    local x, y = memory_read("float", address + offset), memory_read("float", address + offset + 4)
    return type(x) == "number" and type(y) == "number" and math.abs(x - position.X) < 0.01 and math.abs(y - position.Y) < 0.01
end

function FARM.guiSize(gui)
    local size = gui.AbsoluteSize
    if size and size.X > 1 and size.Y > 1 then return size end
    if not VantaUI.MemoryAccess() then return size end
    local position = gui.AbsolutePosition
    local address = tonumber(gui.Address)
    if not (position and address) then return size end
    local G = FARM.GUI
    if not FARM.guiMatches(address, G.positionOffset, position) then
        if position.X == 0 and position.Y == 0 then return size end
        local found = nil
        for offset = 0x40, 0x400, 4 do
            if FARM.guiMatches(address, offset, position) then
                found = offset
                break
            end
        end
        if not found then return size end
        G.positionOffset = found
    end
    local width = memory_read("float", address + G.positionOffset + 8)
    local height = memory_read("float", address + G.positionOffset + 12)
    if type(width) ~= "number" or type(height) ~= "number" or width ~= width or height ~= height then return size end
    if width < 0 or height < 0 or width > 20000 or height > 20000 then return size end
    return Vector2.new(width, height)
end

function FARM.showPrompt()
    local P = FARM.PROMPT
    local Dialog, Body = UI.dialog(P.TITLE, "Auto-farm", "READ BEFORE CONTINUING", P.SIZE, function()
        FARM.choosePrompt(false)
    end)
    FARM.prompt = {Window = Dialog}
    Body:AddParagraph({Content = table.concat(P.BODY, "\n")})
    local Continue
    Body:AddToggle({Title = P.CHECK_LABEL, Default = false, Callback = function(value)
        Continue:SetDisabled(not value)
    end})
    Continue = Body:AddButton({Title = "Continue", Primary = true, Disabled = true, Callback = function()
        FARM.choosePrompt(true)
    end})
    Body:AddButton({Title = "No", Callback = function()
        FARM.choosePrompt(false)
    end})
end

function FARM.removePrompt()
    local prompt = FARM.prompt
    if not prompt then return end
    FARM.prompt = nil
    pcall(function()
        prompt.Window:Destroy()
    end)
end

function FARM.hideMenu()
    local Window = UI.Window
    if not (Window and Window.SetVisible) then return end
    pcall(function()
        Window:SetVisible(false)
        if Window.HideChildren then
            Window:HideChildren()
        end
    end)
end

function FARM.choosePrompt(accept)
    if not FARM.prompt then return end
    FARM.removePrompt()

    if accept then
        FARM.acknowledged = true
        FARM.active = true
        SETTINGS.farmWarningAccepted = true
        FARM.resetBanner(tick())

        if type(notify) == "function" then
            pcall(notify, "Dandy's World", "Auto-farm armed", 3)
        end

        return
    end

    FARM.acknowledged = false
    FARM.active = false
    SETTINGS.aggressiveAutoFarm = false
    pcall(UI.SetValue, FARM.TOGGLE_ID, false)
end

function FARM.makeBanner()
    local B = FARM.BANNER
    local specs = {
        { text = "Auto-farm is active", size = B.TITLE_SIZE },
        { text = "Press [P] to pause it.", size = B.BODY_SIZE },
        { text = "Made by VantaH", size = B.BODY_SIZE },
        { text = "", size = B.STATUS_SIZE, gap = B.STATUS_GAP },
    }
    for _, Score in ipairs(FARM.TrustScores.List) do table.insert(specs, {text = "", size = B.BODY_SIZE, score = Score}) end
    if FARM.Debug.Enabled then table.insert(specs, {text = "", size = B.BODY_SIZE, speed = true}) end

    local banner = { lines = {}, height = 0, x = 0.5, y = 0.5, moveAt = 0, keyText = nil, statusText = nil }

    for index, spec in ipairs(specs) do
        local drawing = makeText(spec.size)
        safeSet(drawing, "ZIndex", 68)
        drawing.Text = spec.text
        banner.lines[index] = {drawing = drawing, size = spec.size, gap = spec.gap or B.LINE_GAP, Text = spec.text, Score = spec.score, Speed = spec.speed}
    end

    banner.titleText = specs[1].text
    banner.keyText = specs[2].text
    FARM.banner = banner
    return banner
end

function FARM.bannerText()
    if FARM.paused then
        return "Auto-farm is paused", "Press [P] to unpause it."
    end
    return "Auto-farm is active", "Press [P] to pause it."
end

function FARM.pollPause()
    if type(iskeypressed) ~= "function" then
        return
    end
    local ok, pressed = pcall(iskeypressed, FARM.PAUSE_KEY)
    local down = ok and pressed == true and robloxFocused()
    if down and not FARM.pauseDown and not gameTyping() then
        FARM.pauseWanted = not FARM.pauseWanted
    end
    FARM.pauseDown = down
end

function FARM.statusText(now)
    if FARM.paused then
        return "Paused"
    end
    if FARM.pauseWanted then
        return "Pausing after leaving cover"
    end
    if FARM.UNSAFE.missing then
        return "Unsafe LuaU is required."
    end
    if not robloxFocused() then
        return "Roblox is not focused"
    end

    local R = FARM.RUN
    local wait = R.CoverCustomUntil and not R.CoverFilled and R.CoverCustomUntil - tick()
    if wait and wait > 0 then
        return string.format("No mapping found for this room. Using a custom method in %ds.", math.ceil(wait))
    end
    if R.Mapping then
        return string.format("Mapping the room %d%%", math.floor(R.Mapping * 100))
    end

    local elapsed = now - FARM.armedAt
    if elapsed < FARM.startupTime() then
        if FARM.SetupHold then return "Setting up memory features first" end
        return "Starts in " .. math.ceil(FARM.startupTime() - elapsed) .. "s"
    end

    return FARM.status or "Working"
end

function FARM.running(now)
    return FARM.active and not FARM.paused and now - FARM.armedAt >= FARM.startupTime()
end

function FARM.setStatus(text)
    if text ~= FARM.status then WATCH.note("status: " .. tostring(text)) end
    FARM.status = text
end

function FARM.unsafeEnabled()
    return VantaUI.MemoryAccess(true)
end

function FARM.updateUnsafeWarning()
    local U = FARM.UNSAFE
    local warning = U.label
    if not warning then
        return
    end
    local active = SETTINGS.masteryFarm and PLACE_MODE == "lobby"
    local now = tick()
    if active and not U.enabled and not U.probing and now - U.checkedAt >= U.interval then
        U.checkedAt = now
        U.probing = true
        task.spawn(function()
            U.enabled = FARM.unsafeEnabled()
            U.probing = false
        end)
    end
    U.missing = active and not U.enabled
    warning:SetHidden(not U.missing)
end

function FARM.MASTERY.questType(name, text)
    if FARM.MASTERY.AUTO[name] ~= nil then return name end
    for _, quest in ipairs(FARM.MASTERY.QUESTS) do
        if text:find(quest[3]) then return quest[1] end
    end
    return name
end

function FARM.MASTERY.wants(questType)
    local M = FARM.MASTERY
    return SETTINGS.masteryFarm and PLACE_MODE == "main" and M.runLeft ~= nil and M.runLeft[questType] == true
end

function FARM.MASTERY.itemMode()
    local M = FARM.MASTERY
    if SETTINGS.farmItemHunter and PLACE_MODE == "main" then return true end
    return M.wants("PickUpItem") or M.wants("UseItem") or M.wants("BuyDandyStoreItem") or M.wants("UseItemSpecific")
end

function FARM.MASTERY.capsuleMode()
    return FARM.MASTERY.wants("PickUpCapsule") or FARM.MASTERY.wants("CollectResearch")
end

function FARM.MASTERY.researchMode()
    return FARM.MASTERY.wants("CollectResearch") or FARM.MASTERY.wants("EncounterMonster")
end

function FARM.MASTERY.specificItem()
    local M = FARM.MASTERY
    if not M.wants("UseItemSpecific") then return nil end
    return M.runToon and M.SPECIFIC[M.runToon] or nil
end

function FARM.MASTERY.abilityMode(name)
    local M = FARM.MASTERY
    local item = M.specificItem()
    local info = item and ITEM_INFO[item]
    return M.wants("ActiveAbilityActivate") or (info ~= nil and info.abilityOnly == true and M.SPECIFIC[name] == item)
end

function FARM.MASTERY.passiveDeath()
    local M = FARM.MASTERY
    if not (SETTINGS.masteryFarm and PLACE_MODE == "main" and M.runLeft and M.runLeft.PassiveAbilityActivate) then return false end
    if not (M.runToon and M.PASSIVE[M.runToon] == "damage") then return false end
    for questType in pairs(M.runLeft) do
        if questType ~= "PassiveAbilityActivate" and questType ~= "TravelDistance" then return false end
    end
    return true
end

function FARM.MASTERY.travelOnly()
    local M = FARM.MASTERY
    if not (SETTINGS.masteryFarm and PLACE_MODE == "main" and M.runLeft) then return false end
    local any = false
    for questType in pairs(M.runLeft) do
        if questType ~= "TravelDistance" then return false end
        any = true
    end
    return any
end

function FARM.MASTERY.itemInfo(key)
    local M = FARM.MASTERY
    if not M.itemKeys then
        M.itemKeys = {}
        for name, info in pairs(ITEM_INFO) do
            M.itemKeys[FARM.runItemKey(name)] = info
        end
    end
    return M.itemKeys[key]
end

function FARM.health()
    local humanoid = UI.myPart("Humanoid")
    local ok, health, maxHealth = pcall(function()
        return humanoid.Health, humanoid.MaxHealth
    end)
    if ok and type(health) == "number" and type(maxHealth) == "number" then return health, maxHealth end
    return nil, nil
end

function FARM.stamina()
    local ok, current, maximum = pcall(function()
        return UI.read(UI.myStat("CurrentStamina")), UI.read(UI.myStat("Stamina"))
    end)
    if ok and type(current) == "number" and type(maximum) == "number" then return current, maximum end
    return nil, nil
end

function FARM.MASTERY.useItems(now, character)
    local M = FARM.MASTERY
    local R = FARM.RUN
    local health, maxHealth = FARM.health()
    local hurt = health ~= nil and health > 0 and health < maxHealth
    local working = R.phase == "working" and R.current ~= nil and FARM.runEngagedBy(R.current) == LocalPlayer.Name
    local inventory = FARM.runInventory(character)
    M.blocked = M.blocked or {}
    local last = M.lastUse
    if last then
        M.lastUse = nil
        for _, slot in ipairs(inventory) do
            if slot.index == last.index and FARM.runItemKey(slot.item) == last.key and not last.charges then
                M.blocked[last.key] = now + 8
            end
        end
    end
    for _, slot in ipairs(inventory) do
        local key = FARM.runItemKey(slot.item)
        if key ~= "" and key ~= "none" and now >= (M.blocked[key] or 0) then
            local info = M.itemInfo(key)
            local heal = info ~= nil and info.use == "Healing" and not info.anyHealth
            local machine = info ~= nil and info.needsMachine == true
            local stamina = R.STAMINA_ITEMS[key] and FARM.runStaminaFull(character)
            if stamina then
                R.staminaSprint = true
            elseif (heal and hurt) or (machine and working) or (not heal and not machine) then
                FARM.runPressItem(now, slot.index)
                R.useAt = now + R.USE_COOLDOWN
                M.lastUse = {index = slot.index, key = key, charges = info ~= nil and info.charges ~= nil}
                FARM.setStatus((SETTINGS.farmItemHunter and "Item Hunter: using " or "Mastery: using ") .. slot.item)
                return true
            end
        end
    end
    return false
end

function FARM.MASTERY.itemOnMap()
    local R = FARM.RUN
    local map = UI.map()
    local folder = map and map:FindFirstChild("Items")
    for _, model in ipairs(folder and folder:GetChildren() or {}) do
        local info = ITEM_INFO[model.Name]
        if info and info.use ~= "Collectible" then
            local prompt = model:FindFirstChild("Prompt")
            local ok, position = pcall(function() return prompt.Position end)
            if ok and position and not R.skip[FARM.runSpotKey(position)] and not FARM.runInBlotHand(position) then return true end
        end
    end
    return false
end

function FARM.MASTERY.needHit(now, character)
    local M = FARM.MASTERY
    if not M.itemMode() or now < (M.hitBlockUntil or 0) or FARM.runHasFreeSlot(character) then return false end
    local health, maxHealth = FARM.health()
    if not health or health <= 0 or health < maxHealth then return false end
    local heals = false
    for _, slot in ipairs(FARM.runInventory(character)) do
        local info = M.itemInfo(FARM.runItemKey(slot.item))
        if info and info.use == "Healing" and not info.anyHealth then heals = true end
    end
    return heals and M.itemOnMap()
end

function FARM.MASTERY.wanderPoint(root)
    local M = FARM.MASTERY
    local map = UI.map()
    local here = root.Position
    local goal = M.wanderGoal
    if goal and M.wanderMap == map and Vector3.new(goal.X - here.X, 0, goal.Z - here.Z).Magnitude > 8 then
        return goal
    end
    local points = {}
    local folder = map and map:FindFirstChild("Waypoints")
    for _, Waypoint in ipairs(folder and folder:GetChildren() or {}) do
        local ok, position = pcall(function() return Waypoint.Position end)
        if ok and position then table.insert(points, position) end
    end
    if #points == 0 then
        for _, machine in ipairs(FARM.runMachines()) do
            local ok, position = pcall(function() return machine.stand.Position end)
            if ok and position then table.insert(points, position) end
        end
    end
    if #points == 0 then return nil end
    table.sort(points, function(a, b)
        return Vector3.new(a.X - here.X, 0, a.Z - here.Z).Magnitude > Vector3.new(b.X - here.X, 0, b.Z - here.Z).Magnitude
    end)
    M.wanderGoal = points[math.random(1, math.max(1, math.floor(#points / 3)))]
    M.wanderMap = map
    return M.wanderGoal
end

function FARM.MASTERY.byte(gui, offset)
    local ok, value = pcall(memory_read, "byte", gui.Address + offset)
    return ok and value or 0
end

function FARM.MASTERY.shown(gui)
    local M = FARM.MASTERY
    while gui and gui.ClassName ~= "ScreenGui" and gui.ClassName ~= "PlayerGui" and gui.ClassName ~= "CoreGui" do
        if M.byte(gui, M.VISIBLE) == 0 then return false end
        gui = gui.Parent
    end
    return true
end

function FARM.MASTERY.text(label)
    local ok, address = pcall(function()
        return tonumber(label.Address)
    end)
    return ok and address and STRINGS.memory(address + FARM.MASTERY.TEXT) or ""
end

function FARM.MASTERY.waitFor(check, timeout)
    local deadline = tick() + timeout
    while tick() < deadline do
        if FARM.MASTERY.stop then return false end
        if check() then return true end
        task.wait(0.05)
    end
    return check()
end

function FARM.MASTERY.waitFocus()
    if robloxFocused() then return true end
    FARM.setStatus("Mastery: waiting for Roblox focus")
    local focused = FARM.MASTERY.waitFor(robloxFocused, 600)
    FARM.setStatus("Checking mastery")
    return focused
end

function FARM.cursorCalibrate()
    local C = FARM.CURSOR
    local Mouse = LocalPlayer and LocalPlayer:GetMouse()
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize
    if not (Mouse and viewport) or not robloxFocused() then return false end
    local Samples = {}
    for _, point in ipairs({{0.3, 0.3}, {0.7, 0.7}, {0.5, 0.45}}) do
        local x, y = math.floor(viewport.X * point[1]), math.floor(viewport.Y * point[2])
        mousemoveabs(x, y)
        task.wait(0.2)
        local mouseX, mouseY = Mouse.X, Mouse.Y
        if not robloxFocused() or type(mouseX) ~= "number" or type(mouseY) ~= "number" then return false end
        table.insert(Samples, {X = x, Y = y, MouseX = mouseX, MouseY = mouseY})
    end
    local first, second, third = Samples[1], Samples[2], Samples[3]
    local scaleX = (second.MouseX - first.MouseX) / (second.X - first.X)
    local scaleY = (second.MouseY - first.MouseY) / (second.Y - first.Y)
    if scaleX < 0.3 or scaleX > 3 or scaleY < 0.3 or scaleY > 3 then return false end
    local offsetX, offsetY = first.MouseX - scaleX * first.X, first.MouseY - scaleY * first.Y
    if math.abs(scaleX * third.X + offsetX - third.MouseX) > 4 or math.abs(scaleY * third.Y + offsetY - third.MouseY) > 4 then return false end
    C.Map = {ScaleX = scaleX, ScaleY = scaleY, OffsetX = offsetX, OffsetY = offsetY}
    C.At, C.Viewport = tick(), viewport
    return true
end

function FARM.cursorReady()
    local C = FARM.CURSOR
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize
    if C.Map and tick() - C.At < 300 and viewport and C.Viewport and viewport.X == C.Viewport.X and viewport.Y == C.Viewport.Y then return true end
    if tick() < C.RetryAt then return true end
    if C.Busy or not KEYS.allowed() then return false end
    C.Busy = true
    task.spawn(function()
        if FARM.cursorCalibrate() then
            C.Failures = 0
        else
            C.Failures = C.Failures + 1
            if C.Failures >= 3 then C.Failures, C.RetryAt = 0, tick() + 60 end
        end
        C.Busy = false
    end)
    return false
end

function FARM.guiScale(gui)
    local C = FARM.CURSOR
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize
    local Root = gui
    for _ = 1, 40 do
        if not Root or Root.ClassName == "ScreenGui" then break end
        Root = Root.Parent
    end
    if viewport and Root and VantaUI.MemoryAccess() then
        local ok, width, height = pcall(function()
            local address = tonumber(Root.Address) + FARM.GUI.positionOffset + 8
            return memory_read("float", address), memory_read("float", address + 4)
        end)
        local scale = ok and type(width) == "number" and type(height) == "number" and width > 0 and height > 0 and viewport.X / width
        if scale and scale >= 0.5 and scale <= 4 then
            C.GuiScale = scale
            return scale, viewport.Y - height * scale
        end
    end
    return C.GuiScale or 1, 0
end

function FARM.cursorPoint(gui, x, y)
    local Map = FARM.CURSOR.Map
    if not Map then return math.floor(x) + 1, math.floor(y) + 24 end
    local scale, inset = FARM.guiScale(gui)
    local mouseX, mouseY = x * scale, y * scale + inset
    return math.floor((mouseX - Map.OffsetX) / Map.ScaleX + 0.5), math.floor((mouseY - Map.OffsetY) / Map.ScaleY + 0.5)
end

function FARM.MASTERY.centre(gui)
    local position, size = gui.AbsolutePosition, FARM.guiSize(gui)
    return math.floor(position.X + size.X / 2 + 0.5), math.floor(position.Y + size.Y / 2 + 0.5)
end

function FARM.MASTERY.moveTo(gui, x, y)
    mousemoveabs(FARM.cursorPoint(gui, x, y))
end

function FARM.MASTERY.calibrate()
    for _ = 1, 3 do
        if FARM.cursorCalibrate() then return true end
        task.wait(0.2)
    end
    return false
end

function FARM.MASTERY.box(gui)
    local ok, x, y, w, h = pcall(function()
        local position, size = gui.AbsolutePosition, FARM.guiSize(gui)
        return position.X, position.Y, size.X, size.Y
    end)
    if not ok or type(x) ~= "number" or type(w) ~= "number" then return nil end
    return string.format("%.1f,%.1f,%.1f,%.1f", x, y, w, h)
end

function FARM.MASTERY.settle(gui)
    local M = FARM.MASTERY
    local last, steady = M.box(gui), 0
    local deadline = tick() + 2
    while tick() < deadline do
        task.wait(0.08)
        local now = M.box(gui)
        steady = (now ~= nil and now == last) and steady + 1 or 0
        last = now
        if steady >= 2 then return true end
    end
    return false
end

function FARM.MASTERY.hover(gui)
    local M = FARM.MASTERY
    return M.waitFor(function()
        local state = M.byte(gui, M.STATE)
        return state == 1 or state == 2
    end, 0.3)
end

function FARM.MASTERY.click(gui, delay)
    local M = FARM.MASTERY
    if not M.waitFocus() then return false end
    if not M.shown(gui) then return false end
    M.settle(gui)
    local x, y = M.centre(gui)
    M.moveTo(gui, x, y)
    task.wait(0.03)
    mousemoverel(1, 0)
    local hovered = M.hover(gui)
    if not hovered then
        M.settle(gui)
        x, y = M.centre(gui)
        M.moveTo(gui, x, y)
        task.wait(0.03)
        mousemoverel(1, 0)
        hovered = M.hover(gui)
    end
    if not hovered then return false end
    if delay then task.wait(delay) end
    mouse1click()
    task.wait(0.15)
    return true
end

function FARM.MASTERY.clickUntil(gui, check, timeout, tries, delay)
    local M = FARM.MASTERY
    for _ = 1, tries or 3 do
        if M.stop then return false end
        if not M.click(gui, delay) then
            task.wait(0.3)
        elseif M.waitFor(check, timeout) then
            return true
        end
    end
    return false
end

function FARM.MASTERY.chat()
    local CoreGui = game:GetService("CoreGui")
    local Chat = CoreGui:FindFirstChild("ExperienceChat")
    local Layout = Chat and Chat:FindFirstChild("appLayout")
    local TopBar = CoreGui:FindFirstChild("TopBarApp")
    local Icon
    for _, Item in ipairs(TopBar and TopBar:GetDescendants() or {}) do
        if Item.Name == "IconHitArea_chat" then
            Icon = Item
            break
        end
    end
    return Layout, Icon
end

function FARM.MASTERY.chatOpen()
    local M = FARM.MASTERY
    local Layout = M.chat()
    if not Layout then return false end
    if Layout:FindFirstChild("chatWindow") then return true end
    local InputRow = Layout:FindFirstChild("chatInputRow")
    return InputRow ~= nil and M.byte(InputRow, M.VISIBLE) == 1
end

function FARM.MASTERY.closeChat()
    local M = FARM.MASTERY
    if not M.chatOpen() then return true end
    local _, Icon = M.chat()
    if not Icon then return false end
    return M.clickUntil(Icon, function() return not M.chatOpen() end, 1.5)
end

function FARM.MASTERY.ui()
    local MainGui = UI.playerGui():FindFirstChild("MainGui")
    if not MainGui then return nil end
    local ok, ui = pcall(function()
        return {
            toonsButton = MainGui.Menu.LeftSide.CharacterButton,
            toons = MainGui.CharacterFrame,
            cards = MainGui.CharacterFrame.ScrollingFrame,
            selectedName = MainGui.CharacterFrame.DescribeFrame.CharacterName,
            masteryButton = MainGui.CharacterFrame.MasteryFrame.SelectCharacter,
            selectButton = MainGui.CharacterFrame.DescribeFrame.SelectCharacter,
            toonsExit = MainGui.CharacterFrame.ExitButton,
            mastery = MainGui.MasteryFrame,
            holder = MainGui.MasteryFrame.HolderFrame,
            masteryExit = MainGui.MasteryFrame.ExitButton,
        }
    end)
    return ok and ui or nil
end

function FARM.MASTERY.openToons(ui)
    local M = FARM.MASTERY
    if M.shown(ui.toons) then return true end
    return M.clickUntil(ui.toonsButton, function() return M.shown(ui.toons) end, 2)
end

function FARM.MASTERY.owned(ui)
    local M = FARM.MASTERY
    local toons = {}
    for _, Card in ipairs(ui.cards:GetChildren()) do
        if Card.ClassName == "TextButton" and Card.Name ~= "Template" and M.byte(Card, M.VISIBLE) == 1 then
            local Star = Card:FindFirstChild("MasteryStar")
            table.insert(toons, {
                name = Card.Name,
                label = M.text(Card:FindFirstChild("CharacterName")),
                card = Card,
                mastered = Star ~= nil and M.byte(Star, M.VISIBLE) == 1,
            })
        end
    end
    table.sort(toons, function(a, b)
        local pa, pb = a.card.AbsolutePosition, b.card.AbsolutePosition
        if math.abs(pa.Y - pb.Y) > 5 then return pa.Y < pb.Y end
        return pa.X < pb.X
    end)
    return toons
end

function FARM.MASTERY.offView(ui, card)
    local ok, cardTop, cardBottom, top, bottom = pcall(function()
        local cardTop = card.AbsolutePosition.Y
        local top = ui.cards.AbsolutePosition.Y
        return cardTop, cardTop + FARM.guiSize(card).Y, top, top + FARM.guiSize(ui.cards).Y
    end)
    if not ok then return nil end
    if cardTop < top - 1 then return -1 end
    if cardBottom > bottom + 1 then return 1 end
    return 0
end

function FARM.MASTERY.scrollTo(ui, card)
    local M = FARM.MASTERY
    local direction = M.offView(ui, card)
    if direction == nil then
        task.wait(0.1)
        direction = M.offView(ui, card) or 0
    end
    if direction == 0 then return true end
    local stuck = 0
    for _ = 1, 30 do
        if M.stop or not M.waitFocus() then return false end
        local x, y = M.centre(ui.cards)
        M.moveTo(ui.cards, x, y)
        task.wait(0.03)
        local okBefore, before, notches = pcall(function()
            local before = card.AbsolutePosition.Y
            local top = ui.cards.AbsolutePosition.Y
            local edge = direction > 0 and (top + FARM.guiSize(ui.cards).Y) or top
            local cardEdge = direction > 0 and (before + FARM.guiSize(card).Y) or before
            return before, math.clamp(math.ceil(math.abs(cardEdge - edge) / 100), 1, 5)
        end)
        if not okBefore then before, notches = nil, 1 end
        mousescroll(-direction * notches)
        task.wait(0.35)
        local okAfter, after = pcall(function() return card.AbsolutePosition.Y end)
        local moved = (okAfter and before) and (after - before) or 100
        stuck = math.abs(moved) < 1 and stuck + 1 or 0
        direction = M.offView(ui, card) or direction
        if direction == 0 then return true end
        if stuck >= 3 then
            local okCentre, inside = pcall(function()
                local _, y = M.centre(card)
                return y > ui.cards.AbsolutePosition.Y and y < ui.cards.AbsolutePosition.Y + FARM.guiSize(ui.cards).Y
            end)
            return okCentre and inside
        end
    end
    return false
end

function FARM.MASTERY.entries(ui)
    local entries = {}
    for _, Entry in ipairs(ui.holder:GetChildren()) do
        if Entry.Name ~= "Template" and Entry:FindFirstChild("CharacterAmount") then table.insert(entries, Entry) end
    end
    return entries
end

function FARM.MASTERY.signature(ui)
    local M = FARM.MASTERY
    local parts = {}
    for _, Entry in ipairs(M.entries(ui)) do
        table.insert(parts, tostring(Entry.Address) .. M.text(Entry.CharacterName) .. M.text(Entry.CharacterAmount))
    end
    table.sort(parts)
    return table.concat(parts, ";")
end

function FARM.MASTERY.quests(ui)
    local M = FARM.MASTERY
    local quests = {}
    for _, Entry in ipairs(M.entries(ui)) do
        local progress = M.text(Entry.CharacterAmount)
        local text = M.text(Entry.CharacterName)
        local current, amount = progress:gsub(",", ""):match("(%d+)%s*/%s*(%d+)")
        local quest = {
            type = M.questType(Entry.Name, text),
            text = text,
            progress = progress,
            current = tonumber(current),
            amount = tonumber(amount),
            row = Entry.AbsolutePosition.Y,
            column = Entry.AbsolutePosition.X,
        }
        quest.done = progress:upper():find("COMPLETE") ~= nil or (quest.current ~= nil and quest.amount ~= nil and quest.current >= quest.amount)
        table.insert(quests, quest)
    end
    table.sort(quests, function(a, b)
        if math.abs(a.row - b.row) > 5 then return a.row < b.row end
        return a.column < b.column
    end)
    for _, quest in ipairs(quests) do
        quest.row = nil
        quest.column = nil
    end
    return quests
end

function FARM.MASTERY.canDo(questType, toonName)
    local auto = FARM.MASTERY.AUTO[questType]
    if auto == "passive" then
        local trigger = toonName and FARM.MASTERY.PASSIVE[toonName]
        return trigger ~= nil and FARM.MASTERY.PASSIVE_DOABLE[trigger] == true
    end
    if auto == "ability" then
        return toonName ~= nil and TOON.RULES[toonName] ~= nil
    end
    return auto == true
end

function FARM.MASTERY.equipped()
    local char = LocalPlayer.Character
    local ok, name = pcall(function() return char and char:GetAttribute("ToonName") end)
    return ok and name or nil
end

function FARM.MASTERY.select(ui, toon)
    local M = FARM.MASTERY
    if M.equipped() == toon.name then return true end
    if not M.openToons(ui) then return false end
    if not M.scrollTo(ui, toon.card) then return false end
    if not M.clickUntil(toon.card, function() return M.text(ui.selectedName) == toon.label end, 1.5) then return false end
    return M.clickUntil(ui.selectButton, function() return M.equipped() == toon.name end, 3, 3, 0.2)
end

function FARM.MASTERY.readToon(ui, toon)
    local M = FARM.MASTERY
    if not M.openToons(ui) then return nil, "toons menu did not open" end
    if not M.scrollTo(ui, toon.card) then return nil, "could not scroll to the card" end
    if not M.clickUntil(toon.card, function() return M.text(ui.selectedName) == toon.label end, 1.5) then return nil, "card did not select" end
    local before = M.signature(ui)
    if not M.clickUntil(ui.masteryButton, function() return M.shown(ui.mastery) end, 2, 3, 0.2) then return nil, "mastery window did not open" end
    M.waitFor(function()
        local now = M.signature(ui)
        return now ~= "" and now ~= before
    end, 2)
    task.wait(0.3)
    local quests = M.quests(ui)
    M.clickUntil(ui.masteryExit, function() return not M.shown(ui.mastery) end, 1.5)
    if #quests == 0 then return nil, "no quests read" end
    return quests
end

function FARM.MASTERY.scan()
    local M = FARM.MASTERY
    local ui = M.ui()
    if not ui then return end
    FARM.setStatus("Checking mastery")
    if not M.waitFocus() then return end
    M.calibrate()
    M.closeChat()
    if not M.openToons(ui) then return end
    task.wait(0.3)
    local chosen
    local current = M.equipped()
    local ordered = {}
    for _, toon in ipairs(M.owned(ui)) do
        if toon.name == current then
            table.insert(ordered, 1, toon)
        elseif SETTINGS.masterySelect then
            table.insert(ordered, toon)
        end
    end
    for _, toon in ipairs(ordered) do
        if M.stop then return end
        if not toon.mastered then
            FARM.setStatus("Checking mastery: " .. toon.label)
            local quests
            for _ = 1, 2 do
                quests = M.readToon(ui, toon)
                if quests or M.stop then break end
            end
            if quests then
                local left = {}
                for _, quest in ipairs(quests) do
                    if not quest.done and M.canDo(quest.type, toon.name) then
                        table.insert(left, quest.text .. " " .. quest.progress)
                    end
                end
                if #left > 0 then
                    chosen = toon
                    break
                end
            end
        end
    end
    if M.stop then return end
    if chosen then
        FARM.setStatus("Selecting " .. chosen.label)
        M.select(ui, chosen)
    else
        SETTINGS.masteryFarm = false
        pcall(UI.SetValue, "dw_mastery_farm", false)
        pcall(notify, "Dandy's World", SETTINGS.masterySelect and "Mastery farm finished every toon." or "Mastery farm finished this toon.", 4)
    end
    if M.shown(ui.mastery) then M.clickUntil(ui.masteryExit, function() return not M.shown(ui.mastery) end, 1.5) end
    if M.shown(ui.toons) then M.clickUntil(ui.toonsExit, function() return not M.shown(ui.toons) end, 1.5) end
end

function FARM.MASTERY.runUpdate()
    local M = FARM.MASTERY
    if PLACE_MODE ~= "main" or not SETTINGS.masteryFarm then
        M.runState = nil
        M.runLeft = nil
        return
    end
    local now = tick()
    if now < M.runAt then return end
    M.runAt = now + M.RUN_POLL
    local ok, state = pcall(function()
        local char = LocalPlayer.Character
        local toonName = TOON.character(char)
        if not toonName then return nil end
        local Folder = game:GetService("ReplicatedStorage").PlayerData[tostring(LocalPlayer.UserId)].Mastery:FindFirstChild(toonName)
        if not Folder then return nil end
        local left, total, types, reach = 0, 0, {}, nil
        for _, Quest in ipairs(Folder:GetChildren()) do
            local Current, Amount = Quest:FindFirstChild("Current"), Quest:FindFirstChild("Amount")
            if Current and Amount then
                total = total + 1
                local questType = M.questType(Quest.Name, "")
                if M.canDo(questType, toonName) and UI.read(Current) < UI.read(Amount) then
                    types[questType] = true
                    if questType == "ReachFloor" then reach = UI.read(Amount) end
                    left = left + 1
                end
            end
        end
        if total == 0 then return nil end
        M.runLeft = types
        M.reachFloor = reach
        M.runToon = toonName
        return left == 0 and "done" or "working"
    end)
    local newState = ok and state or nil
    if not newState then M.runLeft = nil end
    M.runState = newState
end

function FARM.MASTERY.update()
    local M = FARM.MASTERY
    local wanted = SETTINGS.masteryFarm and PLACE_MODE == "lobby" and FARM.running(tick()) and not FARM.pauseWanted
    if not wanted then
        M.done = false
        if M.running then M.stop = true end
        return
    end
    if M.running or M.done or not FARM.UNSAFE.enabled then return end
    M.running = true
    M.done = true
    M.stop = false
    task.spawn(function()
        pcall(M.scan)
        M.running = false
        FARM.setStatus(nil)
    end)
end

function FARM.resetBanner(now)
    FARM.status = nil
    FARM.armedAt = now
    FARM.paused = false
    FARM.pauseWanted = false
    FARM.RUN.DeathSince = nil

    local banner = FARM.banner
    if banner then
        banner.x = 0.5
        banner.y = 0.5
        banner.moveAt = now + FARM.BANNER.HOLD
    end
end

function FARM.hideBanner()
    local banner = FARM.banner
    if not banner then
        return
    end

    for _, line in ipairs(banner.lines) do
        line.drawing.Visible = false
    end
end

function FARM.measureSpeed(now)
    local Meter = FARM.SpeedMeter
    if now < Meter.At then return Meter.Value end
    Meter.At = now + Meter.Every
    local root = UI.myPart("HumanoidRootPart")
    local ok, p = pcall(function()
        return root.Position
    end)
    if not ok or not p then return Meter.Value end
    local R = FARM.RUN
    if Meter.Position and now > Meter.Time then
        Meter.Value = FARM.flatDistance(Meter.Position, p) / (now - Meter.Time)
    end
    Meter.Position, Meter.Time = p, now
    if not R.TrimPhases[R.phase] or Meter.TrimPhase ~= R.phase or not Meter.TrimPosition then
        Meter.TrimPosition, Meter.TrimTime, Meter.TrimPhase = p, now, R.phase
    elseif now - Meter.TrimTime >= Meter.TrimEvery then
        local speed = FARM.flatDistance(Meter.TrimPosition, p) / (now - Meter.TrimTime)
        local target = FARM.travelSpeed(now)
        if speed > target * 0.6 and speed < target * 2 and not (FARM.memoryMove() and R.BodyAt) then
            R.SpeedTrim = math.clamp(R.SpeedTrim * math.clamp(target / speed, 1 - Meter.TrimStep, 1 + Meter.TrimStep), R.TrimMin, R.TrimMax)
        end
        Meter.TrimPosition, Meter.TrimTime = p, now
    end
    return Meter.Value
end

function FARM.speedText(now)
    return string.format("Speed %.1f / target %.1f / limit %.1f", FARM.measureSpeed(now), FARM.travelSpeed(now), FARM.runSprintSpeed(now))
end

function FARM.updateBanner(now)
    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end

    local banner = FARM.banner
    if not banner then
        banner = FARM.makeBanner()
        banner.moveAt = now + FARM.BANNER.HOLD
    end

    local B = FARM.BANNER
    local titleText, keyText = FARM.bannerText()

    if banner.titleText ~= titleText then
        banner.titleText = titleText
        banner.lines[1].drawing.Text = titleText
    end

    if banner.keyText ~= keyText then
        banner.keyText = keyText
        banner.lines[2].drawing.Text = keyText
    end

    local statusText = FARM.statusText(now)
    if banner.statusText ~= statusText then
        banner.statusText = statusText
        banner.lines[4].drawing.Text = statusText
    end

    FARM.measureSpeed(now)
    FARM.updateTrustScores(now)
    for _, line in ipairs(banner.lines) do
        local text = line.Score and line.Score.Text or (line.Speed and FARM.speedText(now)) or nil
        if text and line.Text ~= text then
            line.Text = text
            line.drawing.Text = text
        end
    end

    if now >= banner.moveAt then
        banner.moveAt = now + B.HOLD
        banner.x = 0.5 + (math.random() * 2 - 1) * B.LIMIT
        banner.y = 0.5 + (math.random() * 2 - 1) * B.LIMIT
    end

    local Shown = {}
    local height = 0
    for _, line in ipairs(banner.lines) do
        if (line.Score or line.Speed) and line.Text == "" then
            line.drawing.Visible = false
        else
            line.Before = #Shown == 0 and 0 or ((line.Score and B.LINE_GAP) or (line.Speed and B.STATUS_GAP) or Shown[#Shown].gap)
            table.insert(Shown, line)
            height = height + line.Before + line.size
        end
    end

    local viewport = camera.ViewportSize
    local px = viewport.X * banner.x
    local py = viewport.Y * banner.y - height / 2

    for _, line in ipairs(Shown) do
        py = py + line.Before
        line.drawing.Position = Vector2.new(px, py)
        line.drawing.Visible = true
        py = py + line.size
    end
end

function FARM.updateTrustScores(now)
    local Scores = FARM.TrustScores
    if now < Scores.At then return end
    Scores.At = now + Scores.Every
    local fallback = false
    for _, Score in ipairs(Scores.List) do
        local ok, value = pcall(function() return LocalPlayer:GetAttribute(Score.Key) end)
        value = ok and tonumber(value) or nil
        if value == nil then
            Score.Previous, Score.Dropped, Score.Text = nil, false, ""
        else
            if Score.Previous and value < Score.Previous then Score.Dropped = true end
            if value >= 2 then Score.Dropped = false end
            if value >= Scores.Max and Score.Previous and Score.Previous < Scores.Max then Score.FullUntil = now + Scores.FullShow end
            Score.Previous = value
            local slow = Score.Speed and (value <= 0 or (value == 1 and Score.Dropped))
            if slow then fallback = true end
            local text = string.format("%s Score: %d/%d", Score.Name, value, Scores.Max)
            if value >= Scores.Max then
                Score.Text = now < (Score.FullUntil or 0) and text or ""
            elseif slow then
                Score.Text = text .. string.format(" (Travel Speed is x%g)", math.min(tonumber(SETTINGS.farmSpeedMultiplier) or FARM.RUN.SprintMultiplier, Scores.FallbackMultiplier))
            elseif Score.Speed and value == 1 then
                Score.Text = text .. " (The game only started)"
            else
                Score.Text = text
            end
        end
    end
    if fallback ~= Scores.Fallback then
        Scores.Fallback = fallback
        FARM.debugNote(fallback and "SPEED FALLBACK on (speed score low)" or "SPEED FALLBACK off")
    end
end

function FARM.writeResume()
    if FARM.resumeWritten or not SETTINGS.farmAutoResume then
        return
    end

    SETTINGS.resumeAutoFarm = true
    SETTINGS.resumeAutoFarmAt = UI.clock()
    saveConfig()
    FARM.resumeWritten = true
end

function FARM.clearResume()
    if not FARM.resumeWritten and not SETTINGS.resumeAutoFarm then
        return
    end

    FARM.resumeWritten = false
    SETTINGS.resumeAutoFarm = false
    SETTINGS.resumeAutoFarmAt = 0
    saveConfig()
end

function FARM.consumeResume()
    local armed = SETTINGS.resumeAutoFarm == true
    local age = UI.clock() - (SETTINGS.resumeAutoFarmAt or 0)

    if armed then
        SETTINGS.resumeAutoFarm = false
        SETTINGS.resumeAutoFarmAt = 0
        saveConfig()
    end

    return armed and age >= 0 and age <= FARM.RESUME_MAX_AGE
end

function FARM.debugState(now)
    local Debug = FARM.Debug
    if not Debug.Enabled then return end
    local state
    if now < FARM.forceOffUntil then
        state = "forced off"
    elseif not FARM.active then
        state = SETTINGS.aggressiveAutoFarm and "waiting for the warning prompt" or "off"
    elseif FARM.paused then
        state = "paused by user"
    elseif now - FARM.armedAt < FARM.startupTime() then
        state = "startup countdown"
    elseif PLACE_MODE == "lobby" and FARM.MASTERY.running then
        state = "running (mastery toon select)"
    else
        state = "running"
    end
    local focused = robloxFocused() and "yes" or "no"
    local menu = VantaUI.Blocked and "open" or "closed"
    local key = state .. focused .. menu
    if key == Debug.StateKey then return end
    Debug.StateKey = key
    FARM.debugNote(string.format("FARM STATE %s | place %s, roblox focused %s, menu %s, status %s", state, tostring(PLACE_MODE), focused, menu, tostring(FARM.status)))
end

function FARM.update(now)
    FARM.debugState(now)
    if now >= FARM.forceOffUntil and FARM.resumePending then
        FARM.resumePending = false

        if SETTINGS.farmAutoResume and SETTINGS.farmWarningAccepted and PLACE_MODE ~= "other" then
            SETTINGS.aggressiveAutoFarm = true
            pcall(UI.SetValue, FARM.TOGGLE_ID, true)
            if type(notify) == "function" then
                pcall(notify, "Dandy's World", "Auto-farm resumed after teleport", 3)
            end
            if SETTINGS.farmHideOnTeleport then
                FARM.hideMenu()
            end
        end
    end

    if now < FARM.forceOffUntil then
        if SETTINGS.aggressiveAutoFarm then
            SETTINGS.aggressiveAutoFarm = false
            pcall(UI.SetValue, FARM.TOGGLE_ID, false)
        end

        FARM.acknowledged = false
        FARM.active = false
        return
    end

    if SETTINGS.aggressiveAutoFarm then
        if not (FARM.active or FARM.prompt or FARM.acknowledged) then
            if SETTINGS.farmWarningAccepted then
                FARM.acknowledged = true
                FARM.active = true
                FARM.resetBanner(now)
            else
                FARM.showPrompt()
            end
        end
    else
        if FARM.prompt then
            FARM.removePrompt()
        end

        FARM.clearResume()
        FARM.acknowledged = false
        FARM.active = false
        FARM.paused = false
        FARM.pauseWanted = false
    end

    if PLACE_MODE == "main" and FARM.active then pcall(FARM.coverPreload) end

    if FARM.active then
        FARM.pollPause()

        if FARM.pauseWanted and not FARM.paused then
            FARM.paused = true
            FARM.pausedAt = now
            FARM.status = nil
            FARM.lobbyStop()
            FARM.runStop()
        elseif not FARM.pauseWanted and FARM.paused then
            FARM.paused = false
            FARM.RUN.DeathSince = nil
            if FARM.pausedAt - FARM.armedAt < FARM.startupTime() then
                FARM.armedAt = FARM.armedAt + (now - FARM.pausedAt)
            end
        end

        FARM.updateBanner(now)

        if PLACE_MODE == "main" and FARM.Recover.Pending and FARM.Recover.CrumbUntil == 0 then FARM.recoverCrumbs("auto-farm armed after a Matcha crash, counting down") end

        FARM.recoverBeat(now)
        FARM.recoverWatchMatcha(now)

        if FARM.running(now) then
            if PLACE_MODE == "lobby" and (FARM.MASTERY.running or (SETTINGS.masteryFarm and FARM.UNSAFE.enabled and not FARM.MASTERY.done)) then
                FARM.lobbyStop()
            elseif PLACE_MODE == "lobby" and not (SETTINGS.farmWalkGardenview or SETTINGS.farmWalkLabs) then
                FARM.lobbyStop()
                FARM.setStatus("No autowalk set")
            elseif PLACE_MODE == "lobby" then
                FARM.lobbyUpdate(now)
                FARM.debugLobby(now)
            elseif PLACE_MODE == "main" and FARM.Recover.Pending then
                FARM.recoverStart(now)
            elseif PLACE_MODE == "main" and now < FARM.Recover.HoldUntil then
                FARM.setStatus("Recovering after a Matcha crash, Hybrid off")
            elseif PLACE_MODE == "main" then
                local started = os.clock()
                FARM.runUpdate(now)
                FARM.debugTrace(os.clock() - started)
            end
        end
    else
        FARM.hideBanner()
        FARM.lobbyStop()
        FARM.runStop()
    end
end

function FARM.cleanup()
    FARM.removePrompt()
    FARM.lobbyStop()
    FARM.runStop()

    local banner = FARM.banner
    if banner then
        for _, line in ipairs(banner.lines) do
            pcall(function()
                line.drawing:Remove()
            end)
        end

        FARM.banner = nil
    end

    FARM.active = false
    FARM.acknowledged = false
    if FARM.Recover and FARM.Recover.Alive then
        FARM.Recover.Alive = false
        pcall(writefile, FARM.Recover.File, "")
    end
end

function FARM.lobbyRoute()
    return FARM.LOBBY.ROUTES[SETTINGS.farmWalkLabs and "Labs" or "Gardenview"]
end

function FARM.lobbyEdges()
    local Route = FARM.LOBBY.route or FARM.lobbyRoute()
    if Route.Edges then
        return Route.Edges
    end

    local links = Route.Links
    if not links then
        links = {}
        for i=1,#Route.Ring do
            links[i] = {Route.Ring[i], Route.Ring[i % #Route.Ring + 1]}
        end
    end

    local edges = {}
    for _, Link in ipairs(links) do
        local a, b = Link[1], Link[2]
        local d = (Route.Nodes[a] - Route.Nodes[b]).Magnitude
        edges[a] = edges[a] or {}
        edges[b] = edges[b] or {}
        edges[a][b] = d
        edges[b][a] = d
    end

    Route.Edges = edges
    return edges
end

function FARM.lobbyGate(gateName)
    local Route = FARM.LOBBY.route or FARM.lobbyRoute()
    if not Route.Labs then
        local folder = UI.elevators()
        return folder and folder:FindFirstChild(gateName)
    end

    local Cached = Route.GateCache[gateName]
    if Cached and Cached.Parent then return Cached end
    local Area = Workspace:FindFirstChild("LabsElevatorArea")
    local Free = Area and Area:FindFirstChild("FreeArea")
    local node = Route.Spawns[gateName]
    if not (Free and node) then return nil end
    for _, Gate in ipairs(Free:GetChildren()) do
        local Spawn = Gate.Name == "CenterGate" and Gate:FindFirstChild("spawn")
        if Spawn and (Spawn.Position - node).Magnitude < 8 then
            Route.GateCache[gateName] = Gate

            return Gate
        end
    end

    return nil
end

function FARM.shortest(from, to)
    local edges = FARM.lobbyEdges()
    local dist, prev, done = {}, {}, {}

    for node in pairs(edges) do
        dist[node] = math.huge
    end
    dist[from] = 0

    while true do
        local cur, best = nil, math.huge
        for node, d in pairs(dist) do
            if not done[node] and d < best then
                cur, best = node, d
            end
        end

        if not cur or cur == to then
            break
        end

        done[cur] = true
        for nb, w in pairs(edges[cur]) do
            if dist[cur] + w < dist[nb] then
                dist[nb] = dist[cur] + w
                prev[nb] = cur
            end
        end
    end

    local path, node = {}, to
    while node do
        table.insert(path, 1, node)
        node = prev[node]
    end

    if path[1] ~= from then
        return { from, to }, 9999
    end

    return path, dist[to]
end

function FARM.gateLabel(gateName, which)
    local gate = FARM.lobbyGate(gateName)
    local billboard = gate and gate:FindFirstChild("billboardPart")
    local gui = billboard and billboard:FindFirstChild("billboardGui")
    local frame = gui and gui:FindFirstChild("Frame")
    local label = frame and frame:FindFirstChild(which)
    if not label then
        return nil
    end

    local ok, text = pcall(function()
        return label.Text
    end)

    return ok and text or nil
end

function FARM.gateCount(gateName)
    local text = FARM.gateLabel(gateName, "players")
    if not text then
        return -1
    end

    return tonumber(string.match(text, "^(%d+)")) or -1
end

function FARM.gateOpen(gateName)
    local gate = FARM.lobbyGate(gateName)
    local elevator = gate and gate:FindFirstChild("Elevator")
    local opened = elevator and elevator:FindFirstChild("Opened")
    return (opened and UI.bool(opened)) or false
end

function FARM.gateInside(gateName)
    local root = UI.myPart("HumanoidRootPart")
    local gate = FARM.lobbyGate(gateName)
    local elevator = gate and gate:FindFirstChild("Elevator")
    local base = elevator and elevator:FindFirstChild("Base")
    if not (root and base) then
        return false
    end

    local d = root.Position - base.Position
    return math.abs(d.X) <= 20 and math.abs(d.Z) <= 20
end

function FARM.pickGate(from)
    local Route = FARM.LOBBY.route or FARM.lobbyRoute()
    local best, bestCost

    for _, node in ipairs(Route.Gates) do
        local gateName = Route.GateOf[node]
        if FARM.gateOpen(gateName) and FARM.gateCount(gateName) == 0 then
            local _, cost = FARM.shortest(from, node)
            if not bestCost or cost < bestCost then
                best, bestCost = node, cost
            end
        end
    end

    return best
end

function FARM.releaseKeys()
    local VK = FARM.LOBBY.VK
    for _, code in ipairs({VK.W, VK.A, VK.S, VK.D}) do
        KEYS.set(code, false)
    end
end

function FARM.steer(root, camera, targetPosition)
    local L = FARM.LOBBY
    local position = root.Position
    local flat = Vector3.new(targetPosition.X - position.X, 0, targetPosition.Z - position.Z)
    local distance = flat.Magnitude
    if distance < 0.01 then
        return 0
    end

    local direction = flat.Unit
    local look = camera.CFrame.LookVector
    local lookFlat = Vector3.new(look.X, 0, look.Z)
    if lookFlat.Magnitude < 0.001 then
        return distance
    end

    lookFlat = lookFlat.Unit
    local right = Vector3.new(-lookFlat.Z, 0, lookFlat.X)
    local forward = direction.X * lookFlat.X + direction.Z * lookFlat.Z
    local side = direction.X * right.X + direction.Z * right.Z

    KEYS.set(L.VK.W, forward > L.THRESHOLD)
    KEYS.set(L.VK.S, forward < -L.THRESHOLD)
    KEYS.set(L.VK.D, side > L.THRESHOLD)
    KEYS.set(L.VK.A, side < -L.THRESHOLD)
    return distance
end

function FARM.lobbyPlan(dest, from)
    local L = FARM.LOBBY
    L.target = dest
    L.path = FARM.shortest(from, dest)
    L.legIndex = 1
    L.lastPos = nil
end

function FARM.lobbyGoHub()
    local L = FARM.LOBBY
    local Route = L.route or FARM.lobbyRoute()
    if L.atNode == Route.Wait then
        L.phase = "waitHub"
        L.at = 0
        return
    end

    FARM.lobbyPlan(Route.Wait, L.atNode)
    L.phase = "walk"
end

function FARM.isSprinting()
    local flag = UI.myStat("HoldingSprint") or UI.myStat("Sprinting")
    if not flag then
        return false
    end

    local ok, value = pcall(function()
        return UI.bool(flag)
    end)

    return ok and value == true
end

function FARM.sprintSetting()
    local ok, value = pcall(function()
        return UI.bool(game:GetService("ReplicatedStorage").PlayerData[tostring(LocalPlayer.UserId)].SprintToggle)
    end)
    if ok and type(value) == "boolean" then
        return value and "toggle" or "hold"
    end
    return nil
end

function FARM.sprintUpdate(now, want)
    local L = FARM.LOBBY
    if HYBRID.on() then
        KEYS.set(FARM.LOBBY.SHIFT, false)
        HYBRID.sprint(now, want)
        return
    end

    if L.sprintMode == nil then
        L.sprintMode = FARM.sprintSetting()
    end

    if not want then
        if L.sprintMode == "hold" then
            KEYS.set(FARM.LOBBY.SHIFT, false)
        end
        return
    end

    if L.sprintMode == nil then
        if L.sprintStage == 0 then
            if FARM.isSprinting() then
                return
            end

            KEYS.set(FARM.LOBBY.SHIFT, true)
            L.sprintStage = 1
            L.sprintAt = now + L.SPRINT_PROBE
        elseif L.sprintStage == 1 and now >= L.sprintAt then
            KEYS.set(FARM.LOBBY.SHIFT, false)
            L.sprintStage = 2
            L.sprintAt = now + L.SPRINT_PROBE
        elseif L.sprintStage == 2 and now >= L.sprintAt then
            L.sprintMode = FARM.isSprinting() and "toggle" or "hold"
            L.sprintStage = 3
        end

        return
    end

    if L.sprintMode == "hold" then
        KEYS.set(FARM.LOBBY.SHIFT, true)
        return
    end

    if not FARM.isSprinting() and now >= L.sprintNextAt then
        L.sprintNextAt = now + L.SPRINT_RETAP
        KEYS.tap(L.SHIFT)
    end
end

function FARM.lobbyNext()
    local L = FARM.LOBBY
    local best = FARM.pickGate(L.atNode)

    if not best then
        FARM.setStatus("All elevators busy")
        FARM.lobbyGoHub()
        return
    end

    if best == L.atNode then
        L.target = best
        L.phase = "enter"
        L.at = tick() + L.ENTER_TIMEOUT
        FARM.setStatus("Entering " .. best)
        return
    end

    FARM.lobbyPlan(best, L.atNode)
    L.phase = "walk"
end

function FARM.lobbyReset()
    local L = FARM.LOBBY
    FARM.releaseKeys()
    L.phase = "reset"
    L.resetStage = 1
    L.lastPos = nil
    L.stallFrom = nil
    FARM.setStatus("Resetting")
end

function FARM.moveGuard(root, now, restore)
    local L = FARM.LOBBY

    if not L.lastPos then
        L.lastPos = root.Position
        L.lastCheck = now
        return false
    end

    local moved = (root.Position - L.lastPos).Magnitude

    if L.stallFrom then
        if moved >= L.STALL_DIST then
            L.stallFrom = nil
            L.stallTick = -1
            L.lastPos = root.Position
            L.lastCheck = now
            FARM.setStatus(restore)
            return false
        end

        local left = math.ceil(L.stallUntil - now)
        if left ~= L.stallTick then
            L.stallTick = left
            FARM.setStatus("Timeout " .. math.max(left, 0) .. "s")
        end

        if now >= L.stallUntil then
            L.stallFrom = nil
            L.stallTick = -1
            FARM.lobbyReset()
            return true
        end

        return false
    end

    if now - L.lastCheck >= L.STALL_SAMPLE then
        if moved < L.STALL_DIST then
            FARM.debugNote(string.format("lobby stalled during %s: moved %.1f studs in %.1f s at (%.1f, %.1f, %.1f)", tostring(restore), moved, now - L.lastCheck, root.Position.X, root.Position.Y, root.Position.Z))
            L.stallFrom = restore
            L.stallUntil = now + L.TIMEOUT
            L.stallTick = -1
        else
            L.lastPos = root.Position
            L.lastCheck = now
        end
    end

    return false
end

function FARM.lobbyRespawned(character, root)
    local L = FARM.LOBBY
    if not (character and root and L.resetFrom) then return false end
    if getIdentity(character) == L.resetFrom then return false end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local ok, health = pcall(function() return humanoid.Health end)
    return ok and type(health) == "number" and health > 0
end

function FARM.lobbyTeleport(now, root)
    local L = FARM.LOBBY
    if not SETTINGS.farmLobbyTeleport or now < (L.TeleportAt or 0) then return false end
    local ready = (L.phase == "reset" and L.resetStage == 1) or (L.phase == "spawnLeg" and now >= L.at) or L.phase == "walk" or L.phase == "waitHub"
    if not ready or #Players:GetPlayers() ~= 1 then return false end
    L.TeleportAt = now + 3

    local best = FARM.pickGate(L.route.Wait)
    local Gate = best and FARM.lobbyGate(L.route.GateOf[best])
    local Spawn = Gate and Gate:FindFirstChild("spawn")
    local Door = Gate and Gate:FindFirstChild("Gate")
    if not (Spawn and Door) then return false end
    local spawnPosition, doorPosition = Spawn.Position, Door.Position
    local target = Vector3.new(doorPosition.X, spawnPosition.Y + 3, doorPosition.Z)
    FARM.releaseKeys()
    local ok = pcall(function() root.Position = target end)
    FARM.debugNote(string.format("lobby: alone, teleport onto the %s gate %s", best, ok and "written" or "FAILED"))
    if not ok then return false end
    L.target, L.atNode = best, best
    L.lastPos, L.stallFrom = nil, nil
    L.TouchInside = spawnPosition + Vector3.new(0,3,0)
    L.TouchAt = now + 0.4
    L.phase = "touch"
    FARM.setStatus("Entering " .. best)

    return true
end

function FARM.lobbyTouch(now, root)
    local L = FARM.LOBBY
    FARM.releaseKeys()
    if now < L.TouchAt then return end
    local inside = L.TouchInside
    pcall(function() root.Position = inside end)
    L.phase = "enter"
    L.at = now + L.ENTER_TIMEOUT
end

function FARM.lobbyUpdate(now)
    local L = FARM.LOBBY

    if not UI.elevators() then
        FARM.releaseKeys()
        FARM.setStatus("Not in the lobby")
        return
    end

    local character = LocalPlayer.Character
    local root = character and UI.myPart("HumanoidRootPart")
    local camera = Workspace.CurrentCamera

    if L.route and L.route ~= FARM.lobbyRoute() then FARM.lobbyStop() end
    if L.phase == "idle" then
        L.route = FARM.lobbyRoute()
        L.phase = "reset"
        L.resetStage = 1
        L.atNode = L.route.Start
        L.lastPos = nil
        L.stallFrom = nil
    end

    if root and FARM.lobbyTeleport(now, root) then return end
    if L.phase == "touch" then
        if root then FARM.lobbyTouch(now, root) end
        return
    end

    if L.phase == "reset" then
        FARM.releaseKeys()
        if L.resetStage == 1 then
            FARM.setStatus("Resetting")
            if KEYS.tap(L.VK.ESC) then
                L.resetStage = 2
                L.at = now + 0.4
            end
        elseif L.resetStage == 2 and now >= L.at then
            if KEYS.tap(L.VK.R) then
                L.resetStage = 3
                L.at = now + 0.4
            end
        elseif L.resetStage == 3 and now >= L.at and KEYS.tap(L.VK.ENTER) then
            L.resetFrom = character and getIdentity(character)
            L.phase = "spawnLeg"
            L.at = now + L.RESET_WAIT
            L.atNode = L.route.Start
            L.lastPos = nil
            FARM.setStatus("Respawning")
        end
        return
    end

    if not (root and camera) then
        FARM.releaseKeys()
        return
    end

    local moving = L.phase == "walk" or L.phase == "enter" or (L.phase == "spawnLeg" and now >= L.at)
    FARM.sprintUpdate(now, moving)

    if L.phase == "spawnLeg" then
        if now < L.at and FARM.lobbyRespawned(character, root) then
            L.at = now
        end
        if now < L.at then
            FARM.releaseKeys()
            L.lastPos = root.Position
            L.lastCheck = now
            return
        end

        local Route = L.route
        local label = "Moving to " .. (Route.Labs and "the Labs" or "Hub")
        FARM.setStatus(L.stallFrom and FARM.status or label)
        local d = FARM.steer(root, camera, Route.Nodes[Route.Start])
        if d <= L.ARRIVE then
            FARM.releaseKeys()
            L.atNode = Route.Start
            L.phase = "waitHub"
            L.at = 0
            L.lastPos = nil
            L.stallFrom = nil
        else
            FARM.moveGuard(root, now, label)
        end
        return
    end

    if L.phase == "waitHub" then
        FARM.releaseKeys()
        if now < L.at then
            return
        end

        L.at = now + L.POLL
        local best = FARM.pickGate(L.atNode)
        if best then
            FARM.lobbyPlan(best, L.atNode)
            L.phase = "walk"
        elseif L.atNode ~= L.route.Wait then
            FARM.lobbyGoHub()
        else
            FARM.setStatus("All elevators busy")
        end
        return
    end

    if L.phase == "walk" then
        local nextNode = L.path[L.legIndex + 1]
        if not nextNode then
            FARM.lobbyGoHub()
            return
        end

        local label = "Moving to " .. (nextNode == L.target and nextNode or (L.target .. " via " .. nextNode))
        if not L.stallFrom then
            FARM.setStatus(label)
        end

        local d = FARM.steer(root, camera, L.route.Nodes[nextNode])

        if d <= L.ARRIVE then
            FARM.releaseKeys()
            L.atNode = nextNode
            L.legIndex = L.legIndex + 1
            L.lastPos = nil
            L.stallFrom = nil

            if L.atNode == L.target then
                if L.target == L.route.Wait and not L.route.GateOf[L.target] then
                    L.phase = "waitHub"
                    L.at = 0
                else
                    local gateName = L.route.GateOf[L.target]
                    if FARM.gateCount(gateName) ~= 0 or not FARM.gateOpen(gateName) then
                        FARM.lobbyNext()
                    else
                        L.phase = "enter"
                        L.at = now + L.ENTER_TIMEOUT
                        FARM.setStatus("Entering " .. L.target)
                    end
                end
            elseif L.target ~= L.route.Wait then
                local best = FARM.pickGate(L.atNode)
                if best and best ~= L.target then
                    FARM.lobbyPlan(best, L.atNode)
                end
            end
            return
        end

        FARM.moveGuard(root, now, label)
        return
    end

    if L.phase == "enter" then
        local gateName = L.route.GateOf[L.target]
        if FARM.gateInside(gateName) or FARM.gateCount(gateName) >= 1 then
            FARM.releaseKeys()
            L.phase = "inside"
            L.insideAt = now
            FARM.setStatus("Waiting")
            return
        end

        local gate = FARM.lobbyGate(gateName)
        local spawnPart = gate and gate:FindFirstChild("spawn")
        if spawnPart then
            FARM.steer(root, camera, spawnPart.Position)
        end

        if now >= L.at then
            FARM.releaseKeys()
            FARM.lobbyNext()
        end
        return
    end

    FARM.releaseKeys()

    if L.phase == "inside" then
        local gateName = L.route.GateOf[L.target]
        local count = FARM.gateCount(gateName)

        L.insideAt = L.insideAt or now
        if now - L.insideAt > L.INSIDE_TIMEOUT then
            FARM.debugNote(string.format("lobby: still waiting in %s after %.0f s (players %s, time %s, open %s), entering it again", tostring(gateName), now - L.insideAt, tostring(count), tostring(FARM.gateLabel(gateName, "time")), tostring(FARM.gateOpen(gateName))))
            L.insideAt = nil
            FARM.lobbyStop()
            FARM.setStatus("Elevator did not start, entering again")
            return
        end

        if count == 1 and not FARM.resumeWritten then
            local seconds = tonumber(FARM.gateLabel(gateName, "time") or "")
            if not FARM.gateOpen(gateName) or (seconds and seconds <= 5) then
                FARM.writeResume()
            end
        end

        if count > 1 then
            FARM.clearResume()
            L.phase = "leave"
            L.at = now
            L.leaveClick.stage = 0
            FARM.setStatus("Leaving, someone joined")
        elseif count == 0 and not FARM.gateInside(gateName) then
            FARM.lobbyNext()
        end
        return
    end

    if L.phase == "leave" and now >= L.at then
        local gui = UI.playerGui()
        local main = gui and gui:FindFirstChild("MainGui")
        local button = main and main:FindFirstChild("leaveButton")
        if not button then
            L.leaveClick.stage = 0
            FARM.lobbyGoHub()
            return
        end
        if FARM.clickStep(L.leaveClick, now, button, 1.2, 0.1, L.CLICK_HOLD) then
            local gateName = L.route.GateOf[L.target]
            if FARM.gateCount(gateName) == 0 or not FARM.gateInside(gateName) then
                L.atNode = L.target
                FARM.lobbyNext()
            else
                L.at = now + 0.3
            end
        end
    end
end

function FARM.lobbyStop()
    local L = FARM.LOBBY
    KEYS.set(FARM.LOBBY.SHIFT, false)
    FARM.releaseKeys()
    L.phase = "idle"
    L.stallFrom = nil
    L.lastPos = nil
    L.sprintStage = 0
end

function FARM.runRmb(down)
    local R = FARM.RUN
    if down == R.rmbDown then
        return
    end

    if down then
        if KEYS.mouse(mouse2press) then R.rmbDown = true end
    else
        R.rmbDown = false
        pcall(mouse2release)
    end
end

function FARM.runHoldW(down)
    local R = FARM.RUN
    if down and SETTINGS.farmFakeWalk and R.FakeWalkOk and tick() - (R.FakeWalkAt or 0) < R.FakeWalkHold then
        KEYS.set(R.W_KEY, false)
        return
    end
    if down and KEYS.Held[R.W_KEY] and type(iskeypressed) == "function" then
        local ok, pressed = pcall(iskeypressed, R.W_KEY)
        local now = tick()
        if ok and pressed == false and now >= (R.wRepressAt or 0) and KEYS.allowed() then
            R.wRepressAt = now + 0.2
            pcall(keypress, R.W_KEY)
        end
        return
    end

    KEYS.set(R.W_KEY, down)
end

function FARM.runCollide(on)
    local R = FARM.RUN
    if not UI.me() then
        return
    end

    R.noCollide = not on
    if on then R.InCover = nil end
    for _, name in ipairs({ "HumanoidRootPart", "Torso" }) do
        local part = UI.myPart(name)
        if part then
            pcall(function()
                part.CanCollide = on
            end)
        end
    end
end

function FARM.velocityAddress(root)
    local R = FARM.RUN
    local now = tick()
    local ok, key = pcall(function() return root.Address end)
    if not ok or not key then return nil end
    if FARM.memoryWriteBlocked() then return nil end
    if R.VelocityRoot == key and now < R.VelocityCheckAt then
        if R.VelocityAt and PLACE_MODE == "main" then
            local okPrimitive, primitive = pcall(memory_read, "uintptr_t", key + R.PrimitiveOffset)
            if not okPrimitive or not primitive or primitive + R.VelocityOffset ~= R.VelocityAt then
                FARM.memoryStrike("velocity address moved")
                R.VelocityAt = nil
                return nil
            end
        end
        return R.VelocityAt
    end
    R.VelocityRoot, R.VelocityCheckAt = key, now + R.VelocityCheckEvery
    local found, address = pcall(function()
        local primitive = memory_read("uintptr_t", key + R.PrimitiveOffset)
        if not primitive or primitive < 0x10000 then return nil end
        local base = primitive + R.VelocityOffset
        local p, v = root.Position, root.AssemblyLinearVelocity
        if math.abs(memory_read("float", base - 12) - p.X) > 3 or math.abs(memory_read("float", base - 8) - p.Y) > 3 or math.abs(memory_read("float", base - 4) - p.Z) > 3 then return nil end
        if math.abs(memory_read("float", base) - v.X) > 2 or math.abs(memory_read("float", base + 4) - v.Y) > 2 or math.abs(memory_read("float", base + 8) - v.Z) > 2 then return nil end
        return base
    end)
    local result = found and address or nil
    if (result ~= nil) ~= (R.VelocityAt ~= nil) or R.VelocityNoted == nil then
        R.VelocityNoted = true
        FARM.debugNote(result and "velocity reset: memory write" or "velocity reset: property write (memory layout check failed)")
    end
    R.VelocityAt = result
    return result
end

function FARM.memoryWriteBlocked()
    local R = FARM.RUN
    return PLACE_MODE == "main" and (R.MemoryStrike ~= nil or tick() < (R.MemoryOffUntil or 0))
end

function FARM.safeBodyAddress(root)
    if FARM.memoryWriteBlocked() then return nil end
    local address = FARM.bodyAddress(root)
    if not address or PLACE_MODE ~= "main" then return address end
    local valid, why = FARM.bodyStillValid(root, address)
    if valid then return address end
    FARM.memoryStrike("address check before a write failed (" .. tostring(why) .. ")")
    return nil
end

function FARM.bodyVelocity(root, velocity)
    local address = FARM.safeBodyAddress(root)
    if not address then return end
    address = address + FARM.RUN.BodyVelocityOffset
    pcall(function()
        memory_write("float", address, velocity.X)
        memory_write("float", address + 4, velocity.Y)
        memory_write("float", address + 8, velocity.Z)
    end)
end

function FARM.runFreeze(root)
    local R = FARM.RUN
    FARM.bodyVelocity(root, Vector3.new(0, 0, 0))
    local address = FARM.velocityAddress(root)
    if address then
        local ok = pcall(function()
            memory_write("float", address, 0)
            memory_write("float", address + 4, 0)
            memory_write("float", address + 8, 0)
        end)
        if ok then return end
        R.VelocityAt, R.VelocityCheckAt = nil, tick() + R.VelocityCheckEvery
    end
    local now = tick()
    if now < (R.freezeAt or 0) then
        return
    end
    pcall(function()
        local v = root.AssemblyLinearVelocity
        if math.abs(v.X) + math.abs(v.Y) + math.abs(v.Z) > 0.05 then
            R.freezeAt = now + R.FREEZE_EVERY
            root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        end
    end)
end

function FARM.bodyAddress(root)
    local R = FARM.RUN
    local now = tick()
    local ok, key = pcall(function() return root.Address end)
    if not ok or not key then return nil end
    if R.BodyRoot == key and now < R.BodyCheckAt then return R.BodyAt end
    R.BodyRoot, R.BodyCheckAt = key, now + R.VelocityCheckEvery
    local why = "no memory access"
    local found, address = pcall(function()
        if not VantaUI.MemoryAccess() then return nil end
        local primitive = memory_read("uintptr_t", key + R.PrimitiveOffset)
        why = "no primitive"
        if not primitive or primitive < 0x10000 then return nil end
        local body = memory_read("uintptr_t", primitive + R.BodyOffset)
        why = "body is not linked to this part"
        if not body or body < 0x10000 or memory_read("uintptr_t", body + 8) ~= primitive + R.BodyLinkOffset then return nil end
        local base = body + R.BodyPositionOffset
        local p = root.Position
        local x, y, z = memory_read("float", base), memory_read("float", base + 4), memory_read("float", base + 8)
        why = string.format("body at (%.1f, %.1f, %.1f) but the part reads (%.1f, %.1f, %.1f)", x, y, z, p.X, p.Y, p.Z)
        if math.abs(x - p.X) > 3 or math.abs(y - p.Y) > 3 or math.abs(z - p.Z) > 3 then return nil end
        return base
    end)
    local result = found and address or nil
    if R.BodyAt and not result then FARM.memoryStrike("memory layout check failed (" .. (found and why or tostring(address)) .. ")") end
    if (result ~= nil) ~= (R.BodyAt ~= nil) or R.BodyNoted == nil then
        R.BodyNoted = true
        FARM.debugNote(result and (R.PartWritesAlways and "position write: memory body + part CFrame" or "position write: memory") or "position write: property (memory layout check failed: " .. (found and why or tostring(address)) .. ")")
    end
    R.BodyAt = result
    return result
end

function FARM.realPosition(root)
    local ok, property = pcall(function() return root.Position end)
    if ok and FARM.inWorld(property) then return property end
    return FARM.rootPosition(root)
end

function FARM.setRootPosition(root, position)
    local R = FARM.RUN
    if FARM.blockedWrite(position, "farm") then return end
    local now = tick()
    local Land = R.Land
    if not Land or now - Land.At > 1 then
        R.Land = {At = now, Real = FARM.realPosition(root), Want = position, Trail = {}}
    elseif now - Land.At >= R.LandEvery then
        local real = FARM.realPosition(root)
        local Old
        for i = #Land.Trail, 1, -1 do
            if now - Land.Trail[i].At >= R.LandLag then
                Old = Land.Trail[i]
                break
            end
        end
        local missed, wanted, moved, gap = false, 0, 0, 0
        if Old then
            local previous = Land.Last or Old.Position
            wanted, moved = FARM.flatDistance(Old.Position, Land.Real), FARM.flatDistance(real, Land.Real)
            gap = math.min(FARM.flatDistance(real, Old.Position), FARM.flatDistance(real, previous))
            local standing = wanted <= 0.5 and FARM.flatDistance(previous, Old.Position) <= 0.5
            missed = gap > R.LandGap and ((wanted > 2 and moved < wanted * 0.3) or standing)
        end
        if missed and R.BodyAt and now >= (R.MemoryOffUntil or 0) then
            R.LandStrikes = (R.LandStrikes or 0) + 1
            R.BodyCheckAt, R.VelocityCheckAt = 0, 0
            if R.LandStrikes < R.LandStrikeMax then
                R.MemoryOffUntil = now + R.LandPause
                R.BodyAt, R.Path = nil, nil
                FARM.debugNote(string.format("position write did not land in phase %s: wanted to move %.1f studs, moved %.1f, now %.1f from the target, normal position write for %d s (%d/%d this floor)", tostring(R.phase), wanted, moved, gap, R.LandPause, R.LandStrikes, R.LandStrikeMax))
            else
                R.MemoryOffUntil = now + R.LandOff
                FARM.debugNote(string.format("position write did not land in phase %s: wanted to move %.1f studs, moved %.1f, now %.1f from the target (%d/%d this floor)", tostring(R.phase), wanted, moved, gap, R.LandStrikes, R.LandStrikeMax))
                FARM.memoryStrike(string.format("a write did not land in phase %s", tostring(R.phase)))
            end
        end
        R.Land = {At = now, Real = real, Want = position, Trail = {}}
    end
    R.Land.Last = position
    local Trail = R.Land.Trail
    Trail[#Trail + 1] = {At = now, Position = position}
    if #Trail > 40 then table.remove(Trail, 1) end
    if FARM.memoryMove() and root.Parent and tick() >= (R.MemoryOffUntil or 0) then
        local address = FARM.safeBodyAddress(root)
        if address then
            local ok = pcall(function()
                memory_write("float", address, position.X)
                memory_write("float", address + 4, position.Y)
                memory_write("float", address + 8, position.Z)
            end)
            if ok then
                FARM.primitiveWrite(root, position)
                FARM.runPathVelocity(root, position)
                return
            end
            R.BodyAt, R.BodyCheckAt = nil, tick() + R.VelocityCheckEvery
        end
    end
    R.Path = nil
    root.Position = position
    R.PropLast, R.PropAt = position, now
end

function FARM.sealPosition(root, position)
    local R = FARM.RUN
    if FARM.blockedWrite(position, "final") then return end
    local now = tick()
    if R.Sealed and now - R.SealedAt < R.SealKeep and (R.Sealed - position).Magnitude < R.SealMove then
        R.SealedAt = now
        return
    end
    R.Sealed, R.SealedAt = position, now
    local ok = pcall(function() root.Position = position end)
    FARM.debugNote(string.format("final position %s at (%.1f, %.1f, %.1f)", ok and "written" or "write FAILED", position.X, position.Y, position.Z))
end

function FARM.rigidCharacter()
    local Me = UI.me()
    if not Me then return false end
    local now = tick()
    if Me.RigidAt and now < Me.RigidAt then return Me.Rigid ~= nil end
    Me.RigidAt = now + 5
    local found
    pcall(function()
        for _, Item in ipairs(Me.Char:GetDescendants()) do
            if Item.ClassName == "RigidConstraint" then
                local Holder = Item.Parent
                found = Holder and Holder.Name or "?"
                local Owner = Holder and Holder.Parent
                if Owner and Owner ~= Me.Char then found = Owner.Name .. "." .. found end
                break
            end
        end
    end)
    if found ~= Me.Rigid or Me.RigidNoted == nil then
        Me.RigidNoted = true
        if found then
            FARM.debugNote(string.format("position write: memory body + part CFrame (%s is attached with a RigidConstraint, the game rebuilds the body from the parts every step)", found))
        elseif Me.Rigid then
            FARM.debugNote("position write: memory body only (no RigidConstraint on the character any more)")
        end
    end
    Me.Rigid = found
    return found ~= nil
end

function FARM.memoryMove()
    return SETTINGS.farmMemoryPosition and not FARM.RUN.MemoryStrike
end

function FARM.partWrites()
    if FARM.RUN.PartWritesAlways then return true end
    return FARM.RUN.GalaFloor or FARM.rigidCharacter()
end

function FARM.primitiveWrite(root, position, components)
    if not FARM.partWrites() then return end
    local velocity = FARM.velocityAddress(root)
    if not velocity then return end
    local base = velocity - 12
    pcall(function()
        for _, at in ipairs({base, base + 0x48}) do
            if position then
                memory_write("float", at, position.X)
                memory_write("float", at + 4, position.Y)
                memory_write("float", at + 8, position.Z)
            end
            if components then
                for i = 4, 12 do memory_write("float", at - 0x24 + (i - 4) * 4, components[i]) end
            end
        end
    end)
end

FARM.SOFT_STRIKES = {["body moved"] = true, ["body is not linked to this part"] = true}

function FARM.memoryStrike(reason)
    local R = FARM.RUN
    if R.MemoryStrike or PLACE_MODE ~= "main" then return end
    local cause = reason:match("%((.-)%)$")
    R.BodyAt, R.Path, R.BodyCheckAt = nil, nil, 0
    if R.SoftStrikeAt and tick() - R.SoftStrikeAt > R.SoftStrikeCool then R.SoftStrikes = 0 end
    local partMismatch = cause and cause:find("^body at ") and not cause:find("^body at %(0%.0, 0%.0, 0%.0%)") and FARM.partWrites()
    if cause and (FARM.SOFT_STRIKES[cause] or partMismatch) and (R.SoftStrikes or 0) < R.SoftStrikeMax then
        R.SoftStrikeAt = tick()
        if R.phase ~= "working" and R.phase ~= "aim" then R.SoftStrikes = (R.SoftStrikes or 0) + 1 end
        R.MemoryOffUntil = math.max(R.MemoryOffUntil or 0, tick() + R.SoftStrikePause)
        FARM.debugNote(string.format("memory position writes paused %.0f s (%d/%d this floor): %s, the game rebuilt the body, checking it again after", R.SoftStrikePause, R.SoftStrikes, R.SoftStrikeMax, reason))
        return
    end
    R.MemoryStrike = reason
    FARM.debugNote("memory position writes OFF for the rest of this floor: " .. reason)
end

function FARM.bodyStillValid(root, address)
    local R = FARM.RUN
    local ok, valid, why = pcall(function()
        local primitive = memory_read("uintptr_t", root.Address + R.PrimitiveOffset)
        if not primitive or primitive < 0x10000 then return false, "no primitive" end
        local body = memory_read("uintptr_t", primitive + R.BodyOffset)
        if not body or body < 0x10000 or body + R.BodyPositionOffset ~= address then return false, "body moved" end
        if memory_read("uintptr_t", body + 8) ~= primitive + R.BodyLinkOffset then return false, "body is not linked to this part" end
        local p = root.Position
        local x, y, z = memory_read("float", address), memory_read("float", address + 4), memory_read("float", address + 8)
        local Path = R.Path
        local mine = Path and math.abs(x - Path.X) < 0.75 and math.abs(y - Path.Y) < 0.75 and math.abs(z - Path.Z) < 0.75
        local fresh = mine and tick() - (R.PathAt or 0) < 0.25
        local own = mine and (fresh or (math.abs(x - p.X) < 12 and math.abs(y - p.Y) < 12 and math.abs(z - p.Z) < 12))
        if not own and (math.abs(x - p.X) > 3 or math.abs(y - p.Y) > 3 or math.abs(z - p.Z) > 3) then
            return false, string.format("body at (%.1f, %.1f, %.1f) but the part reads (%.1f, %.1f, %.1f)", x, y, z, p.X, p.Y, p.Z)
        end
        return true
    end)
    if not ok then return false, tostring(valid) end
    return valid, why
end

function FARM.inWorld(position)
    local R = FARM.RUN
    if typeof(position) ~= "Vector3" then return false end
    local x, y, z = position.X, position.Y, position.Z
    if x ~= x or y ~= y or z ~= z then return false end
    if x == 0 or y == 0 or z == 0 then return false end
    if PLACE_MODE == "main" and x * x + z * z < R.OriginGuard * R.OriginGuard then return false end
    return math.abs(x) <= R.WorldLimitXZ and math.abs(z) <= R.WorldLimitXZ and math.abs(y) <= R.WorldLimitY
end

function FARM.blockedWrite(position, kind)
    if FARM.inWorld(position) then return false end
    local R = FARM.RUN
    local now = tick()
    if now - (R.BlockedWriteAt or 0) > 2 then
        R.BlockedWriteAt = now
        FARM.debugNote(string.format("BLOCKED %s position write to (%s, %s, %s), outside +-%d XZ / +-%d Y or within %d of 0,0", kind, tostring(position and position.X), tostring(position and position.Y), tostring(position and position.Z), R.WorldLimitXZ, R.WorldLimitY, R.OriginGuard))
    end
    return true
end

function FARM.rootPosition(root)
    local R = FARM.RUN
    local now = tick()
    local address = R.BodyAt
    if address and FARM.memoryMove() then
        local ok, x, y, z = pcall(function()
            return memory_read("float", address), memory_read("float", address + 4), memory_read("float", address + 8)
        end)
        if ok and type(x) == "number" and x == x and y == y and z == z and math.abs(x) < 1e5 and math.abs(y) < 1e5 and math.abs(z) < 1e5 and x ~= 0 and y ~= 0 and z ~= 0 then
            local read = Vector3.new(x, y, z)
            if PLACE_MODE ~= "main" or FARM.inWorld(read) then
                R.LastGoodPosition = read
                return read
            end
            R.BodyCheckAt = 0
            if now - (R.OutsideNotedAt or 0) > 5 then
                R.OutsideNotedAt = now
                FARM.debugNote(string.format("own position read (%.1f, %.1f, %.1f) is outside the world, ignoring it", x, y, z))
            end
        end
        if ok and (x == 0 or y == 0 or z == 0) then
            R.BodyCheckAt = 0
            if now - (R.ZeroNotedAt or 0) > 5 then
                R.ZeroNotedAt = now
                FARM.debugNote(string.format("own position read from memory had a 0 (%s, %s, %s), using the property and checking the body again", tostring(x), tostring(y), tostring(z)))
            end
        end
    end
    local property = root.Position
    if PLACE_MODE == "main" and R.LastGoodPosition and not FARM.inWorld(property) then
        return R.LastGoodPosition
    end
    if typeof(property) == "Vector3" and (property.X == 0 or property.Y == 0 or property.Z == 0) then
        R.BodyCheckAt = 0
        if now - (R.ZeroPropertyNotedAt or 0) > 5 then
            R.ZeroPropertyNotedAt = now
            FARM.debugNote(string.format("own position property read had a 0 (%.1f, %.1f, %.1f), using the last good position", property.X, property.Y, property.Z))
        end
        if R.LastGoodPosition then return R.LastGoodPosition end
        return property
    end
    if PLACE_MODE == "main" and FARM.inWorld(property) then R.LastGoodPosition = property end
    return property
end

function FARM.runPathPosition(root)
    local R = FARM.RUN
    local p = FARM.rootPosition(root)
    if not FARM.memoryMove() then
        local Last = R.PropLast
        if not Last or tick() - R.PropAt > R.PathKeep then return p end
        if FARM.flatDistance(p, Last) > math.max(R.PathDrift, FARM.stepLength(tick()) * R.PathDriftSteps + 1) then
            R.Stat.Fallback = R.Stat.Fallback + 1
            return p
        end
        return Vector3.new(Last.X, p.Y, Last.Z)
    end
    if not (R.BodyAt and R.Path) then return p end
    if R.PathRoot ~= R.BodyRoot or tick() - R.PathAt > R.PathKeep then return p end
    if FARM.flatDistance(p, R.Path) > math.max(R.PathDrift, FARM.stepLength(tick()) * R.PathDriftSteps + 1) then
        R.Stat.Fallback = R.Stat.Fallback + 1
        return p
    end
    return Vector3.new(R.Path.X, p.Y, R.Path.Z)
end

function FARM.runPathVelocity(root, position)
    local R = FARM.RUN
    local now = tick()
    local velocity = Vector3.new(0, 0, 0)
    if R.Path and R.PathRoot == R.BodyRoot and now - R.PathAt <= R.PathKeep and now > R.PathAt then
        local delta = Vector3.new(position.X - R.Path.X, 0, position.Z - R.Path.Z)
        local goal = (R.phase == "tween" or R.phase == "toElevator") and R.goalPos or nil
        local backwards = goal ~= nil and delta.X * (goal.X - R.Path.X) + delta.Z * (goal.Z - R.Path.Z) < 0
        if delta.Magnitude > 0.001 and not backwards then
            velocity = delta.Unit * math.min(delta.Magnitude / (now - R.PathAt), FARM.travelSpeed(now) * 1.2)
        end
    end
    R.Path, R.PathAt, R.PathRoot = position, now, R.BodyRoot
    FARM.bodyVelocity(root, Vector3.new(velocity.X, 0, velocity.Z))
    local address = FARM.velocityAddress(root)
    if not address then return end
    pcall(function()
        memory_write("float", address, velocity.X)
        memory_write("float", address + 4, 0)
        memory_write("float", address + 8, velocity.Z)
    end)
end

function FARM.cameraAddress(camera)
    local R = FARM.RUN
    local now = tick()
    local ok, key = pcall(function() return camera.Address end)
    if not ok or not key then return nil end
    if R.CameraRoot == key and now < R.CameraCheckAt then return R.CameraAt end
    R.CameraRoot, R.CameraCheckAt = key, now + R.VelocityCheckEvery
    local found, address = pcall(function()
        if not VantaUI.MemoryAccess() then return nil end
        local base = key + R.CameraRotationOffset
        local components = {camera.CFrame:GetComponents()}
        for i = 4, 12 do
            if math.abs(memory_read("float", base + (i - 4) * 4) - components[i]) > 0.01 then return nil end
        end
        return base
    end)
    local result = found and address or nil
    if (result ~= nil) ~= (R.CameraAt ~= nil) or R.CameraNoted == nil then
        R.CameraNoted = true
        FARM.debugNote(result and "camera turn: memory" or "camera turn: mouse (memory layout check failed)")
    end
    R.CameraAt = result
    return result
end

function FARM.runTurnBody(root, goal)
    local R = FARM.RUN
    local address = FARM.safeBodyAddress(root)
    if not address then return false end
    local flat = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
    if flat.Magnitude < 0.01 then return true end
    local components = {CFrame.lookAt(Vector3.new(0, 0, 0), flat.Unit):GetComponents()}
    local rotation = address - R.BodyPositionOffset + R.BodyRotationOffset
    local spin = address - R.BodyPositionOffset + R.BodySpinOffset
    local ok = pcall(function()
        for i = 4, 12 do memory_write("float", rotation + (i - 4) * 4, components[i]) end
        for i = 0, 2 do memory_write("float", spin + i * 4, 0) end
    end)
    if ok then FARM.primitiveWrite(root, nil, components) end
    return ok
end

function FARM.runMoveField(address, offset)
    local R = FARM.RUN
    for _, check in ipairs(R.MoveCheck) do
        if check >= offset and check < offset + 12 then return false end
    end
    local x, y, z = memory_read("float", address + offset), memory_read("float", address + offset + 4), memory_read("float", address + offset + 8)
    if not (x and y and z) or math.abs(y) > 0.01 then return false end
    local length = x * x + z * z
    return length < 0.0001 or math.abs(length - 1) < 0.02
end

function FARM.runFakeWalk(direction)
    local R = FARM.RUN
    local char = LocalPlayer.Character
    local Humanoid = char and char:FindFirstChildOfClass("Humanoid")
    local called, ok = pcall(function()
        if not Humanoid or not VantaUI.MemoryAccess() then return false end
        local address = Humanoid.Address
        local first = memory_read("float", address + R.MoveCheck[1])
        if not (first and first == memory_read("float", address + R.MoveCheck[2]) and first > 0 and first <= 100) then return false end
        for _, offset in ipairs(R.MoveOffsets) do
            if not FARM.runMoveField(address, offset) then return false end
        end
        for _, offset in ipairs(R.MoveOffsets) do
            memory_write("float", address + offset, direction.X)
            memory_write("float", address + offset + 4, 0)
            memory_write("float", address + offset + 8, direction.Z)
        end
        return true
    end)
    ok = called and ok == true
    if ok ~= R.FakeWalkOk then FARM.debugNote(ok and "walking: memory" or "walking: W key (memory layout check failed)") end
    R.FakeWalkOk = ok
    return ok
end

function FARM.runLook(camera, root, goal)
    if SETTINGS.farmFakeWalk then
        local flat = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
        if flat.Magnitude > 0.01 and FARM.runFakeWalk(flat.Unit) then
            FARM.RUN.FakeWalkAt = tick()
            FARM.runRmb(false)
            KEYS.set(FARM.RUN.W_KEY, false)
            return true
        end
    end
    if not FARM.memoryMove() then return FARM.runFace(camera, root, goal) end
    if SETTINGS.farmTurnBody and FARM.runTurnBody(root, goal) then
        FARM.runRmb(false)
        return true
    end
    local address = FARM.cameraAddress(camera)
    if not address then return FARM.runFace(camera, root, goal) end
    local cf = camera.CFrame
    local look = cf.LookVector
    local flat = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
    FARM.runRmb(false)
    if flat.Magnitude < 0.01 then return true end
    flat = flat.Unit
    local level = math.sqrt(math.max(1 - look.Y * look.Y, 0))
    local components = {CFrame.lookAt(cf.Position, cf.Position + Vector3.new(flat.X * level, look.Y, flat.Z * level)):GetComponents()}
    local ok = pcall(function()
        for i = 4, 12 do memory_write("float", address + (i - 4) * 4, components[i]) end
    end)
    if not ok then
        FARM.RUN.CameraAt = nil
        return FARM.runFace(camera, root, goal)
    end
    return true
end

function FARM.runYawError(camera, root, goal)
    local look = camera.CFrame.LookVector
    local flat = Vector3.new(look.X, 0, look.Z)
    if flat.Magnitude < 0.001 then
        return 0
    end

    flat = flat.Unit
    local to = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
    if to.Magnitude < 0.001 then
        return 0
    end

    to = to.Unit
    local angle = math.deg(math.acos(math.clamp(flat.X * to.X + flat.Z * to.Z, -1, 1)))
    if flat.X * to.Z - flat.Z * to.X < 0 then
        angle = -angle
    end

    return angle
end

function FARM.runFace(camera, root, goal)
    local R = FARM.RUN
    local err = FARM.runYawError(camera, root, goal)

    if math.abs(err) <= R.TOL then
        FARM.runRmb(false)
        return true, err
    end

    FARM.runRmb(true)
    KEYS.mouse(mousemoverel, math.floor(math.clamp(err * R.GAIN, -R.MAX_STEP, R.MAX_STEP)), 0)
    return false, err
end

function FARM.currentFloor()
    local info = UI.info()
    local value = info and info:FindFirstChild("Floor")
    local ok, floor = pcall(function()
        return UI.read(value)
    end)

    return (ok and floor) or 0
end

function FARM.floorNote(Room)
    local info = UI.info()
    local active, mode, decor = false, nil, false
    pcall(function()
        active = info:GetAttribute("HauntedGalaActive") == true
        mode = info:GetAttribute("HauntedGalaMode")
    end)
    pcall(function()
        decor = Room:FindFirstChild("HauntedGalaDecor") ~= nil
    end)
    local R = FARM.RUN
    if decor and not R.GalaFloor then R.SpeedTrim = math.min(R.SpeedTrim, 1) end
    R.GalaFloor = decor
    R.MemoryStrike, R.SoftStrikes, R.LandStrikes = nil, 0, 0
    if Room and Room.Name == "DyleMap" then FARM.dyleOnlyDone() end
    FARM.debugNote(string.format("FLOOR %s map %s | gala floor %s (decor folder), event flag %s, mode %s, position writes %s%s", tostring(FARM.currentFloor()), tostring(Room and Room.Name), decor and "yes" or "no", active and "on" or "off", tostring(mode), FARM.memoryMove() and "memory" or "normal", SETTINGS.farmUseMappings and "" or ", PRE-MAPPED ROOMS OFF"))
end

function FARM.travelSpeed(now)
    local R = FARM.RUN
    local multiplier = tonumber(SETTINGS.farmSpeedMultiplier) or R.SprintMultiplier
    FARM.updateTrustScores(now)
    if FARM.TrustScores.Fallback then multiplier = math.min(multiplier, FARM.TrustScores.FallbackMultiplier) end
    if R.GalaFloor then multiplier = math.min(multiplier, R.GalaMultiplier) end
    local speed = FARM.runSprintSpeed(now) * math.clamp(multiplier, 1, R.SprintMultiplierMax)
    if FARM.MASTERY.travelOnly() then
        speed = math.min(speed, FARM.MASTERY.TRAVEL_SPEED)
    end
    return speed
end

function FARM.floorLimitTwisted()
    local now = tick()
    local floor = FARM.currentFloor()
    local L = FARM.LIMIT_TWISTED
    if not L or L.Floor ~= floor then
        L = {At = 0, Found = nil, Floor = floor, SeenAt = nil}
        FARM.LIMIT_TWISTED = L
    end
    if now < L.At then return L.Found == true end
    L.At = now + 0.5
    local skipLethal = FARM.MASTERY.passiveDeath()
    local Map = UI.map()
    local Monsters = Map and Map:FindFirstChild("Monsters")
    local seen = false
    if Monsters then
        for _, Monster in ipairs(FARM.monsterList(Monsters)) do
            local Info = MONSTER_INFO[Monster.Name]
            local lethal = skipLethal and Info ~= nil and Info.rarity == "Lethal"
            if not lethal and not FARM.runPassive(Monster) then
                local T = FARM.twisted(Monster)
                local Part = T and T.Part
                local ok, position = pcall(function()
                    return Part.Position
                end)
                if ok and position then
                    seen = true
                    break
                end
            end
        end
    end
    if seen then L.SeenAt = now end
    local found = seen or (L.Found == true and L.SeenAt ~= nil and now - L.SeenAt < 3)
    if L.Found ~= found then
        FARM.debugNote(string.format("floor limit on floor %s: %s", tostring(floor), found and "twisted on the floor, ending the run" or "no twisteds on the floor, farming on until one spawns or the next floor"))
        if not found then FARM.setStatus("Floor limit reached, no twisteds here, farming on") end
    end
    L.Found = found
    return found
end

FARM.DYLE_ONLY = {Floor = 0, Seen = nil}

function FARM.dyleOnlyDone()
    local D = FARM.DYLE_ONLY
    local floor = FARM.currentFloor()
    if floor < D.Floor then D.Seen = nil end
    D.Floor = floor
    local Map = UI.map()
    if Map and Map.Name == "DyleMap" and D.Seen ~= floor then
        D.Seen = floor
        FARM.debugNote(string.format("Dyle's Floor on floor %s, ending the run once it is beaten", tostring(floor)))
    end
    return D.Seen ~= nil and floor > D.Seen
end

function FARM.floorLimitHit()
    local floor = FARM.currentFloor()
    local M = FARM.MASTERY
    local hit = false
    if SETTINGS.masteryFarm and M.runState ~= nil then
        if (M.runState == "done" and SETTINGS.masteryEnd) or M.passiveDeath() then
            hit = true
        elseif M.reachFloor and floor < M.reachFloor then
            return false
        end
    end
    if not hit and SETTINGS.farmDyleOnly then
        if not FARM.dyleOnlyDone() then return false end
        hit = true
    end
    if not hit then
        if SETTINGS.unlimitedFloors then return false end
        hit = floor > 0 and floor >= SETTINGS.floorLimit
    end

    return hit and FARM.floorLimitTwisted()
end

function FARM.runMachines()
    local map = UI.map()
    local now = tick()
    local address = map and tostring(map.Address)
    local Cache = FARM.MACHINES
    if Cache and Cache.Address == address and now < Cache.At then
        if now < (Cache.CheckAt or 0) then return Cache.List end
        Cache.CheckAt = now + 0.1
        local alive = true
        if FARM.instanceLive and FARM.liveCheckReady and FARM.liveCheckReady() then
            for _, Entry in ipairs(Cache.List) do
                if not (FARM.instanceLive(Entry, "model") and FARM.instanceLive(Entry, "prompt") and FARM.instanceLive(Entry, "stand")) then
                    alive = false
                    break
                end
            end
        end
        if alive then return Cache.List end
        FARM.debugNote("a cached machine part was freed by the game, rebuilding the machine list")
    end
    local out = FARM.runMachinesRead(map)
    FARM.MACHINES = {Address = address, At = now + 3, List = out}
    return out
end

function FARM.runMachinesRead(map)
    local gens = map and map:FindFirstChild("Generators")
    local out = {}
    if not gens then
        return out
    end

    for _, model in ipairs(gens:GetChildren()) do
        local prompt = model:FindFirstChild("Prompt")
        local stats = model:FindFirstChild("Stats")
        local folder = model:FindFirstChild("TeleportPositions")
        local stand = folder and folder:FindFirstChild("TeleportPosition")

        if prompt and stats then
            local cur = stats:FindFirstChild("CurrentAmount")
            local req = stats:FindFirstChild("RequiredAmount")
            local done = UI.completed(stats)
            local connie = stats:FindFirstChild("Connie")

            out[#out + 1] = {
                model = model,
                slot = 1,
                prompt = prompt,
                stand = stand or prompt,
                cur = cur,
                req = req,
                done = done,
                active = stats:FindFirstChild("ActivePlayer"),
                connie = connie,
            }

            for slot = 2, 8 do
                local slotPrompt = model:FindFirstChild("Prompt" .. slot)
                local slotFolder = model:FindFirstChild(slot == 2 and "TeleportPositions_Mirror" or "TeleportPositions_S" .. slot)
                local slotStand = slotFolder and slotFolder:FindFirstChild("TeleportPosition")
                local slotActive = stats:FindFirstChild("ActivePlayer" .. slot)
                if not (slotPrompt and slotStand and slotActive) then break end
                out[#out + 1] = {
                    model = model,
                    slot = slot,
                    prompt = slotPrompt,
                    stand = slotStand,
                    cur = cur,
                    req = req,
                    done = done,
                    active = slotActive,
                    connie = connie,
                }
            end
        end
    end

    return out
end

function FARM.runFill(machine)
    local okCur, cur = pcall(function()
        return UI.read(machine.cur)
    end)
    local okReq, req = pcall(function()
        return UI.read(machine.req)
    end)
    if not (okCur and okReq and UI.fill(cur, req)) then return 0, 1, false end
    return cur, req, true
end

function FARM.runConnie(machine)
    local ok, value = pcall(function()
        return UI.bool(machine.connie)
    end)
    return ok and value == true
end

FARM.ELEVATOR = {LabKeys = {}, LabSpots = {}, LabNear = 10, CheckAt = 0, Every = 0.5, Count = 0, List = {}, Track = {}, Wrong = {}, Map = nil, Seen = "", Real = nil, Reopened = false, InsideSince = nil, WrongAfter = 4, Box = 20}

function FARM.elevatorBaseOf(Elevator)
    for _, child in ipairs(Elevator:GetChildren()) do
        if child.Name == "Base" and (child.ClassName == "Part" or child.ClassName == "MeshPart") then return child end
    end
    return Elevator:FindFirstChild("SpawnZones") or Elevator:FindFirstChild("ElevatorHitBox")
end

function FARM.elevatorInside(Elevator, root)
    local base = Elevator and FARM.elevatorBaseOf(Elevator)
    local ok, position = pcall(function() return base.Position end)
    if not (ok and position and root) then return false, nil end
    local d = root.Position - position
    return math.abs(d.X) <= FARM.ELEVATOR.Box and math.abs(d.Z) <= FARM.ELEVATOR.Box, position
end

function FARM.inElevatorFlag()
    local ok, flagged = pcall(function() return UI.bool(UI.myStat("InElevator")) end)
    return ok and flagged == true
end

function FARM.elevatorIsLabs(Elevator, key)
    local E = FARM.ELEVATOR
    if Elevator:FindFirstChild("Otherside") or E.InMap[key] or E.LabKeys[key] then return true end
    if #E.LabSpots == 0 then return false end
    local base = FARM.elevatorBaseOf(Elevator)
    local ok, position = pcall(function() return base.Position end)
    if not (ok and position) then return false end
    for _, spot in ipairs(E.LabSpots) do
        if (spot - position).Magnitude <= E.LabNear then return true end
    end
    return false
end

function FARM.realElevator()
    local E = FARM.ELEVATOR
    local now = tick()
    if now < E.CheckAt and E.Real and FARM.instanceLive(E, "Real") and E.Real.Name == E.RealName then return E.Real end
    E.CheckAt = now + E.Every
    local folder = UI.elevators()
    if not folder then
        E.Real, E.Count, E.List = nil, 0, {}
        return nil
    end
    local map = UI.map()
    local mapKey = map and tostring(map.Address) or ""
    if E.Map ~= mapKey then
        E.Map = mapKey
        E.Track, E.Wrong, E.Reopened, E.InsideSince, E.MapScanAt, E.MapNames, E.LabKeys, E.LabSpots = {}, {}, false, nil, 0, {}, {}, {}
    end
    local List = {}
    local Drops = UI.find("ElevatorDrops", function() return Workspace:FindFirstChild("ElevatorDrops") end)
    local dropNames = {}
    for _, Folder in ipairs({folder, Drops}) do
        for _, Child in ipairs(Folder:GetChildren()) do
            if Folder == Drops then table.insert(dropNames, Child.Name .. ":" .. Child.ClassName) end
            if Child.ClassName == "Model" and (Child:FindFirstChild("ElevatorHitBox") or Child:FindFirstChild("Opened")) then
                table.insert(List, Child)
            end
        end
    end
    local Free = map and map:FindFirstChild("FreeArea")
    if Free and now >= (E.MapScanAt or 0) then
        E.MapScanAt = now + 2
        E.MapNames = {}
        for _, Child in ipairs(Free:GetChildren()) do
            if Child.ClassName == "Model" and string.find(string.lower(Child.Name), "elevator") then table.insert(E.MapNames, Child.Name) end
        end
    end
    E.InMap = {}
    E.LabKeys = E.LabKeys or {}
    for _, name in ipairs(Free and E.MapNames or {}) do
        local Child = Free:FindFirstChild(name)
        if Child and not E.LabKeys[tostring(Child.Address)] then
            E.LabKeys[tostring(Child.Address)] = true
            local base = FARM.elevatorBaseOf(Child)
            local ok, position = pcall(function() return base.Position end)
            if ok and position then table.insert(E.LabSpots, position) end
            FARM.debugNote(string.format("elevator: %s in the map counts as the Labs elevator%s", Child.Name, ok and position and string.format(" at (%.0f, %.0f, %.0f)", position.X, position.Y, position.Z) or ""))
        end
        if Child and Child:FindFirstChild("ElevatorHitBox") and Child:FindFirstChild("Opened") then
            table.insert(List, Child)
            E.InMap[tostring(Child.Address)] = true
        end
    end
    local drops = table.concat(dropNames, ", ")
    if drops ~= (E.Drops or "") then
        E.Drops = drops
        if drops ~= "" then FARM.debugNote("elevator drops: " .. drops) end
    end
    E.List, E.Count = List, #List
    if #List <= 1 then
        E.Real = List[1] or folder:FindFirstChild("Elevator")
        E.RealName = E.Real and E.Real.Name
        return E.Real
    end

    local active = UI.infoValue("FloorActive", 0.25) == true
    local root = UI.myPart("HumanoidRootPart")
    local flagged = FARM.inElevatorFlag()
    local best, bestScore, why = nil, nil, nil
    local Parts = {}
    local Open, labsPresent = {}, false
    for _, Elevator in ipairs(List) do
        local key = tostring(Elevator.Address)
        local T = E.Track[key] or {}
        E.Track[key] = T
        local okOpen, opened = pcall(function() return UI.bool(Elevator:FindFirstChild("Opened")) end)
        if not okOpen then opened = nil end
        Open[key] = opened
        local labs = FARM.elevatorIsLabs(Elevator, key)
        if labs then labsPresent = true end
    end
    for index, Elevator in ipairs(List) do
        local key = tostring(Elevator.Address)
        local T = E.Track[key]
        local opened = Open[key]
        if active and opened == false then
            T.ShutSince = T.ShutSince or now
            if now - T.ShutSince >= FARM.RUN.ElevatorShutHold then T.Shut = true end
        else
            T.ShutSince = nil
        end
        if T.Shut and opened == true and not T.ReopenAt then
            T.ReopenAt = now
            E.Reopened = true
        end
        local inside, position = FARM.elevatorInside(Elevator, root)
        local score, reason = -index, "first in the folder"
        if Elevator.Name == "Elevator" then score, reason = score + 5, "named Elevator" end
        if flagged and inside then score, reason = score + 300, "the game counts you inside it" end
        if T.ReopenAt then score, reason = score + 500, "it reopened this floor" end
        if E.Wrong[key] then score, reason = score - 1000, "marked wrong" end
        if string.find(Elevator.Name, "^Retired") and opened ~= true then score, reason = score - 5000, "retired and closed, it will not take you anywhere" end
        local labs = FARM.elevatorIsLabs(Elevator, key)
        if labs and not FARM.labsMap() then score, reason = score - 3000, "Labs elevator, used only when the normal one is closed" end
        if not bestScore or score > bestScore then best, bestScore, why = Elevator, score, reason end
        table.insert(Parts, string.format("%s%s%s%s at %s open %s%s%s", Elevator.Name, Elevator:FindFirstChild("DandyStore") and " [DandyStore]" or "", E.InMap[key] and " [map]" or "", labs and " [Labs]" or "", position and string.format("(%.0f, %.0f, %.0f)", position.X, position.Y, position.Z) or "?", tostring(opened), T.ReopenAt and " reopened" or "", E.Wrong[key] and " wrong" or ""))
    end
    E.Real = best
    E.RealName = best and best.Name
    local seen = table.concat(Parts, ", ") .. " | " .. tostring(best and best.Address)
    if seen ~= E.Seen then
        E.Seen = seen
        FARM.debugNote(string.format("elevators: %d found: %s | following %s (%s)", #List, table.concat(Parts, ", "), best and best.Name or "none", why or "?"))
    end
    return best
end

function FARM.elevatorWrong(now, root)
    local E = FARM.ELEVATOR
    local Real = FARM.realElevator()
    if not Real or UI.infoValue("FloorActive", 0.25) ~= true then
        E.InsideSince = nil
        return false
    end
    local inside, position = FARM.elevatorInside(Real, root)
    if inside and (E.Count < 2 or FARM.inElevatorFlag()) then
        E.InsideSince = nil
        return false
    end
    if not inside then
        E.InsideSince = nil
        if not position or now < (E.MoveAt or 0) then return false end
        if E.Count < 2 and not FARM.floorDone() then return false end
        E.MoveAt = now + 1
        FARM.debugNote(string.format("elevator: waiting outside %s at (%.1f, %.1f, %.1f), you are at (%.1f, %.1f, %.1f), moving to it", Real.Name, position.X, position.Y, position.Z, root.Position.X, root.Position.Y, root.Position.Z))
        return FARM.runRushElevator(root, "Wrong elevator, moving to the real one")
    end
    E.InsideSince = E.InsideSince or now
    if now - E.InsideSince < E.WrongAfter then return false end
    local key = tostring(Real.Address)
    E.Wrong[key] = true
    E.InsideSince, E.CheckAt, E.Real = nil, 0, nil
    FARM.debugNote(string.format("elevator: standing in %s at (%.1f, %.1f, %.1f) for %d s but the game says you are not in an elevator, switching to another one", Real.Name, position.X, position.Y, position.Z, E.WrongAfter))
    local Next = FARM.realElevator()
    if not Next or tostring(Next.Address) == key then return false end
    return FARM.runRushElevator(root, "Wrong elevator, moving to the real one")
end

FARM.LABS_MAPS = {"^Lab", "^TapeFactory", "^IchorFacility", "^TheCenter"}

function FARM.labsMap()
    local map = UI.map()
    local name = map and map.Name
    if type(name) ~= "string" then return false end
    for _, pattern in ipairs(FARM.LABS_MAPS) do
        if string.find(name, pattern) then return true end
    end
    return false
end

function FARM.labsWanted()
    if not SETTINGS.farmGoLabs then return false end
    local floor = FARM.currentFloor()
    return type(floor) == "number" and floor >= (SETTINGS.farmLabsFloor or 75)
end

function FARM.labsRun()
    local Elevator = FARM.realElevator()
    return Elevator ~= nil and Elevator:FindFirstChild("Otherside") ~= nil
end

function FARM.dandyMood()
    local info = UI.info()
    local tracker = info and info:FindFirstChild("DandyTracker")
    local noBuy = tracker and tracker:FindFirstChild("NoBuy")
    local ok, value = pcall(function() return UI.read(noBuy) end)
    if not ok or type(value) ~= "number" then return nil end
    if value <= 0 then return 1 end
    if value == 1 then return 2 end
    return 3
end

FARM.DANDY_MOODS = {"1st (normal)", "2nd (semi mad)", "3rd (mad)"}

function FARM.dandyMoodWanted(mood)
    if not SETTINGS.farmDandyBuy then return false end
    local from = 3
    for index, name in ipairs(FARM.DANDY_MOODS) do
        if name == SETTINGS.farmDandyMood then from = index end
    end
    return mood >= from
end

function FARM.keepSlotOn()
    return SETTINGS.farmDandyKeepSlot == true and PLACE_MODE == "main" and not FARM.labsMap() and not FARM.labsRun()
end

function FARM.runFreeSlots(character)
    local free = 0
    for _, slot in ipairs(FARM.runInventory(character)) do
        local key = FARM.runItemKey(slot.item)
        if key == "" or key == "none" then free = free + 1 end
    end
    return free
end

function FARM.dandyKeepSlot(character)
    return FARM.keepSlotOn() and FARM.runFreeSlots(character) <= 1
end

function FARM.bagFullKept(character)
    return FARM.keepSlotOn() and not FARM.runHasFreeSlot(character)
end

FARM.SLOT_HIT = {LethalRange = 60, Timeout = 25, Block = 30, BlockUntil = 0}

function FARM.lethalNear(root, range)
    local map = UI.map()
    local monsters = map and map:FindFirstChild("Monsters")
    for _, monster in ipairs(FARM.monsterList(monsters)) do
        if FARM.runDangerous(monster) then
            local T = FARM.twisted(monster)
            local ok, position = pcall(function() return T.Part.Position end)
            if ok and position and (position - root.Position).Magnitude <= range then return monster.Name end
        end
    end
    return nil
end

function FARM.dandySlotHit(now, root, character)
    local S = FARM.SLOT_HIT
    if now < S.BlockUntil or not SETTINGS.farmHealItems or SETTINGS.farmDandyNoBuy or FARM.labsWanted() then return false end
    if not SETTINGS.farmDandyKeepSlot or PLACE_MODE ~= "main" or FARM.labsMap() or FARM.labsRun() then return false end
    if FARM.runHasFreeSlot(character) then return false end
    if not (FARM.runSlotOf(character, "Bandage") or FARM.runSlotOf(character, "HealthKit")) then return false end
    local health, maxHealth = FARM.health()
    if not health or health < 2 or health < maxHealth then return false end
    if TOON.guarded(character) then return false end
    if FARM.lethalNear(root, S.LethalRange) then return false end
    local monster = FARM.runNearestTwisted(root, true)
    if not monster or FARM.runDangerous(monster) then return false end
    return true
end

function FARM.elevatorReopened()
    local R = FARM.RUN
    local now = tick()
    if R.ReopenCheckAt and now - R.ReopenCheckAt < 0.25 then return R.ReopenResult end
    R.ReopenCheckAt = now
    local map = UI.map()
    local key = map and map.Address
    if R.ReopenMap ~= key then
        R.ReopenMap = key
        R.ElevatorShut = false
        R.ShutSince = nil
        R.ReopenNoted = false
        R.ExperimentExitNoted = false
    end
    local Elevator = FARM.realElevator()
    local okOpen, opened = pcall(function() return UI.bool(Elevator:FindFirstChild("Opened")) end)
    local active = UI.infoValue("FloorActive", 0.25) == true
    local result = false
    if key and okOpen and opened == false and active then
        R.ShutSince = R.ShutSince or now
        if now - R.ShutSince >= R.ElevatorShutHold then R.ElevatorShut = true end
    else
        R.ShutSince = nil
    end
    if key and okOpen and opened == true and R.ElevatorShut then
        result = true
    end
    if key and FARM.ELEVATOR.Count > 1 and FARM.ELEVATOR.Reopened then
        result = true
    end
    if not result and key and UI.infoValue("Panic", 0.25) == true then result = true end
    if result and not R.ReopenNoted then
        R.ReopenNoted = true
        FARM.debugNote(string.format("floor over: elevator %s, panic %s, machines %s/%s, going to the elevator", tostring(opened), tostring(UI.infoValue("Panic", 0.25)), tostring(UI.infoValue("GeneratorsCompleted", 0.25)), tostring(UI.infoValue("RequiredGenerators", 0.25))))
    end
    R.ReopenResult = result
    return result
end

function FARM.floorDone()
    if FARM.elevatorReopened() then return true end
    local need = UI.infoValue("RequiredGenerators", 0.25)
    local done = UI.infoValue("GeneratorsCompleted", 0.25)
    return type(need) == "number" and type(done) == "number" and need >= 1 and need < 100 and done >= need
end

function FARM.runDone(machine)
    if FARM.floorDone() then return true end
    local ok, value = pcall(function()
        return UI.bool(machine.done)
    end)
    return ok and value == true
end

function FARM.runEngagedBy(machine)
    if not machine.active then
        return "none"
    end

    return UI.valuePlayer(machine.active) or "none"
end

function FARM.runTaken(machine)
    local who = FARM.runEngagedBy(machine)
    return who ~= "none" and who ~= LocalPlayer.Name
end

function FARM.runItemKey(value)
    return string.lower((string.gsub(tostring(value or ""), "[^%w]", "")))
end

function FARM.runInventory(character)
    local Last = UI.Me
    local now = tick()
    if Last and Last.Inventory and now < (Last.InventoryUntil or 0) and Last.InventoryFor == character then return Last.Inventory end
    local Me = UI.me()
    local mine = Me ~= nil and Me.Address == character.Address
    if mine and Me.Inventory and now < (Me.InventoryUntil or 0) then return Me.Inventory end
    local folder = mine and UI.myPart("Inventory") or character:FindFirstChild("Inventory")
    local slots = {}
    if folder then
        for _, child in ipairs(folder:GetChildren()) do
            local index = tonumber(string.match(child.Name, "^Slot(%d+)$"))
            if index then
                slots[#slots + 1] = { index = index, item = STRINGS.read(child) }
            end
        end
    end
    if mine then
        Me.InventoryUntil = now + 0.1
        Me.InventoryFor = character
        Me.Inventory = slots
    end
    return slots
end

function FARM.runPressItem(now, slot)
    local R = FARM.RUN
    if not slot or (R.itemKey and KEYS.Held[R.itemKey]) then
        return
    end

    FARM.hitWatchNow()

    if HYBRID.on() then
        HYBRID.item(slot)
        return
    end

    R.itemKey = 0x30 + slot
    local pressed = KEYS.hold(R.itemKey, R.KEY_HOLD)
    FARM.keyCheckPress(now, slot, pressed)
end

FARM.KEYCHECK = {Need = 3, Wait = 1.2, Fails = 0, Slot = nil, Item = nil, At = 0, Pressed = false, Dead = false, Signalled = false}

function FARM.runSlotItem(character, slot)
    if not character then return nil end
    for _, held in ipairs(FARM.runInventory(character)) do
        if held.index == slot then return held.item end
    end
    return nil
end

function FARM.keyCheckPress(now, slot, pressed)
    local K = FARM.KEYCHECK
    if K.Slot then return end
    local item = FARM.runSlotItem(FARM.RUN.PressChar, slot)
    local key = item and FARM.runItemKey(item)
    if key ~= FARM.runItemKey("Bandage") and key ~= FARM.runItemKey("HealthKit") then return end
    local health, maxHealth = FARM.health()
    if not (health and maxHealth and health > 0 and health < maxHealth) then return end
    K.Slot, K.Item, K.At, K.Pressed = slot, item, now, pressed
end

function FARM.keyCheck(now, character)
    local K = FARM.KEYCHECK
    if not K.Slot or now < K.At + K.Wait then return end
    local item = FARM.runSlotItem(character, K.Slot)
    local slot, wanted, pressed = K.Slot, K.Item, K.Pressed
    K.Slot = nil
    if item ~= wanted then
        if K.Dead then FARM.debugNote("item keys work again: " .. tostring(wanted) .. " left slot " .. slot) end
        K.Fails, K.Dead = 0, false
        return
    end
    K.Fails = K.Fails + 1
    if K.Fails < K.Need or K.Dead then return end
    K.Dead = true
    local how = pressed and "the key press did not reach Roblox" or "Roblox is not focused, the key was not pressed"
    FARM.debugNote(string.format("item keys do not work: %s stayed in slot %d after %d presses (%s), Hybrid %s", tostring(wanted), slot, K.Fails, how, HYBRID.blocked() and "is blocked after a Matcha restart" or (SETTINGS.hybridMode and "is on" or "is off in the menu")))
    if HYBRID.blocked() and SETTINGS.hybridMode and not K.Signalled then
        K.Signalled = true
        WDOG.signal("restart", "item keys do not reach Roblox and Hybrid is off after a Matcha restart, restarting Roblox brings Hybrid back")
    end
end

function FARM.runReleaseItemKey(now, force)
    local R = FARM.RUN
    if R.itemKey and force then
        KEYS.set(R.itemKey, false)
    end
end

function FARM.runSlotOf(character, name)
    local want = FARM.runItemKey(name)
    for _, slot in ipairs(FARM.runInventory(character)) do
        if FARM.runItemKey(slot.item) == want then
            return slot.index
        end
    end
    return nil
end

function FARM.runTrinketReady(character, name)
    local Trinkets = character:FindFirstChild("Trinkets")
    if not Trinkets then return false end
    for _, Trinket in ipairs(Trinkets:GetChildren()) do
        if STRINGS.read(Trinket) == name then return UI.bool(Trinket:FindFirstChild("Active")) == true end
    end
    return false
end

function FARM.runHasFreeSlot(character)
    for _, slot in ipairs(FARM.runInventory(character)) do
        local key = FARM.runItemKey(slot.item)
        if key == "" or key == "none" then
            return true
        end
    end
    return false
end

function FARM.runSpotKey(position)
    return string.format("%d,%d,%d", math.floor(position.X), math.floor(position.Y), math.floor(position.Z))
end

function FARM.runTapes()
    local info = UI.info()
    local stats = info and info:FindFirstChild("PlayerStats")
    local mine = stats and stats:FindFirstChild(LocalPlayer.Name)
    local points = mine and mine:FindFirstChild("SurvivalPoints")
    local ok, value = pcall(function()
        return UI.read(points)
    end)
    return (ok and type(value) == "number") and value or 0
end

function FARM.runStoreDiscount()
    local info = UI.info()
    local modifiers = info and info:FindFirstChild("CardModifiers")
    local card = modifiers and modifiers:FindFirstChild("DandyDiscount")
    local ok, value = pcall(function()
        return UI.read(card)
    end)
    if ok and type(value) == "number" and value > 0 and value < 1 then
        return value
    end
    return 1
end

function FARM.runPromptShows(name)
    local Gui = UI.playerGui():FindFirstChild("ProximityPrompts")
    if not Gui then return nil end
    local info = ITEM_INFO[name]
    local wanted = { FARM.runItemKey(name), info and FARM.runItemKey(info.name) or nil }
    local readable = false
    for _, Prompt in ipairs(Gui:GetChildren()) do
        local Frame = Prompt:FindFirstChild("Frame")
        local TextFrame = Frame and Frame:FindFirstChild("TextFrame")
        for _, Label in ipairs(TextFrame and TextFrame:GetChildren() or {}) do
            if Label.ClassName == "TextLabel" then
                local key = FARM.runItemKey(FARM.MASTERY.text(Label))
                if key ~= "" then readable = true end
                for _, want in ipairs(wanted) do
                    if want and key == want then return true end
                end
            end
        end
    end
    if not readable then return nil end
    return false
end

function FARM.runStoreTarget(root, character)
    local R = FARM.RUN
    local now = tick()
    if now < (R.StoreScanAt or 0) then return nil end
    R.StoreScanAt = now + R.StoreScanEvery
    local elevator = FARM.realElevator()
    local otherside = elevator and elevator:FindFirstChild("Otherside")
    local Stores = {}
    if UI.infoValue("DandyStoreOpen", 0.1) == true then
        local dandy = elevator and elevator:FindFirstChild("DandyStore")
        for _, Other in ipairs(dandy and {} or FARM.ELEVATOR.List) do
            if not dandy and FARM.instanceLive({Node = Other}, "Node") and Other.Parent then dandy = Other:FindFirstChild("DandyStore") end
        end
        if dandy and not SETTINGS.farmDandyNoBuy and not FARM.labsWanted() then table.insert(Stores, {Model = dandy, Dandy = true}) end
    end
    local shop = otherside and otherside:FindFirstChild("Shop")
    if shop then table.insert(Stores, {Model = shop, Dandy = false}) end
    if #Stores == 0 then
        R.bought = {}
        R.DandyNames = {}
        return nil
    end

    local map = UI.map()
    local mapKey = map and map.Address
    if R.BoughtMap ~= mapKey then
        R.BoughtMap = mapKey
        R.bought = {}
        R.DandyNames = {}
    end
    R.DandyNames = R.DandyNames or {}

    if not FARM.runHasFreeSlot(character) then
        if R.BagFullNoted ~= mapKey and FARM.keepSlotOn() then
            R.BagFullNoted = mapKey
            FARM.debugNote("dandy shop: bag is full, nothing can be bought this visit (Dandy gets madder)")
        end
        return nil
    end

    local lastSlot = FARM.dandyKeepSlot(character)
    local masteryBuy = FARM.MASTERY.wants("BuyDandyStoreItem")
    local specific = FARM.MASTERY.specificItem()

    local offers, dandyOffers = {}, {}
    for _, Store in ipairs(Stores) do
        for _, slot in ipairs(Store.Model:GetChildren()) do
            if string.match(slot.Name, "^Slot%d+$") then
                for _, model in ipairs(slot:GetChildren()) do
                    local prompt = model:FindFirstChild("Prompt")
                    local ok, position = pcall(function()
                        return prompt.Position
                    end)
                    if ok and position and not R.skip[FARM.runSpotKey(position)] and (position - root.Position).Magnitude <= R.BUY_RANGE and not offers[model.Name] then
                        local okCost, cost = false, nil
                        if not Store.Dandy then okCost, cost = pcall(UI.read, model:FindFirstChild("Cost")) end
                        local offer = { model = model, prompt = prompt, kind = "buy", name = model.Name, spot = FARM.runSpotKey(position), cost = (okCost and type(cost) == "number" and cost > 0) and cost or nil }
                        if Store.Dandy or offer.cost then
                            offers[model.Name] = offer
                            if Store.Dandy then
                                dandyOffers[model.Name] = offer
                                R.DandyNames[model.Name] = true
                            end
                        end
                    end
                end
            end
        end
    end

    local tapes = FARM.runTapes()
    local discount = FARM.runStoreDiscount()

    local function priceOf(name, offer)
        if offer.cost then return math.ceil(offer.cost - 0.001) end
        local info = ITEM_INFO[name]
        local cost = R.PRICES[name] or (info and info.cost and info.cost > 0 and info.cost)
        return cost and math.ceil(cost * discount - 0.001)
    end

    if specific and dandyOffers[specific] and not R.bought[specific] then
        local price = priceOf(specific, dandyOffers[specific])
        if price and tapes >= price then
            dandyOffers[specific].price = price
            return dandyOffers[specific]
        end
    end

    if masteryBuy then
        for name, offer in pairs(dandyOffers) do
            local price = priceOf(name, offer)
            if price and not R.bought[name] then
                if tapes >= price then
                    offer.price = price
                    return offer
                end
            end
        end
        return nil
    end

    for _, name in ipairs(R.BUY_ORDER) do
        local offer = offers[name]
        if offer and not R.bought[name] and SETTINGS[R.BUY_SETTING[name]] then
            local price = priceOf(name, offer)
            if price and tapes >= price then
                if not lastSlot or name == "ExtraHeart" then
                    offer.price = price
                    return offer
                end
                if R.LastSlotNoted ~= mapKey then
                    R.LastSlotNoted = mapKey
                    FARM.debugNote(string.format("dandy shop: only one free slot left, not buying %s so the slot stays free", name))
                end
            end
        end
    end

    local mood = next(dandyOffers) and FARM.dandyMood()
    if mood and FARM.dandyMoodWanted(mood) then
        for name in pairs(R.DandyNames) do
            if R.bought[name] then return nil end
        end
        local cheapest, cheapestPrice = nil, nil
        for name, offer in pairs(dandyOffers) do
            local price = priceOf(name, offer)
            if price and not R.bought[name] and tapes >= price and (not cheapestPrice or price < cheapestPrice) then
                cheapest, cheapestPrice = offer, price
            end
        end
        if cheapest then
            cheapest.price = cheapestPrice
            if R.DandyCalmNoted ~= mapKey then
                R.DandyCalmNoted = mapKey
                FARM.debugNote(string.format("dandy shop: expression %d of 3 reached the chosen one, buying the cheapest item %s for %d tapes (%d tapes)", mood, cheapest.name, cheapestPrice, tapes))
            end
            return cheapest
        end
    end

    return nil
end

function FARM.runMapItems()
    local R = FARM.RUN
    local map = UI.map()
    local folder = map and map:FindFirstChild("Items")
    local found = {}
    if not folder then
        return found
    end

    for _, model in ipairs(folder:GetChildren()) do
        if R.WANT_ITEMS[model.Name] then
            local prompt = model:FindFirstChild("Prompt")
            local ok, position = pcall(function()
                return prompt.Position
            end)
            if ok and position and not R.skip[FARM.runSpotKey(position)] then
                found[model.Name] = true
            end
        end
    end

    return found
end

function FARM.runMakeRoom(now, character)
    local R = FARM.RUN
    R.PressChar = character
    if not SETTINGS.farmHealItems or now < R.useAt or FARM.KEYCHECK.Dead then
        return false
    end
    local keep = FARM.runHasFreeSlot(character) and FARM.dandyKeepSlot(character)
    if FARM.runHasFreeSlot(character) and not keep then
        return false
    end

    local health, maxHealth = FARM.health()

    if not health or health <= 0 or health >= maxHealth then
        return false
    end

    local onMap = FARM.runMapItems()
    if keep then onMap.ExtraHeart = nil end
    if onMap.HealthKit and not FARM.healthKitWorth(maxHealth) then onMap.HealthKit = nil end
    local burn = nil
    if (onMap.Bandage or onMap.HealthKit or onMap.ExtraHeart) and FARM.runSlotOf(character, "Bandage") then
        burn = "Bandage"
    elseif (onMap.HealthKit or onMap.ExtraHeart) and FARM.runSlotOf(character, "HealthKit") then
        burn = "HealthKit"
    end

    if not burn then
        return false
    end

    local want = onMap.HealthKit and "HealthKit" or (onMap.ExtraHeart and "ExtraHeart") or "Bandage"
    FARM.runPressItem(now, FARM.runSlotOf(character, burn))
    R.useAt = now + R.USE_COOLDOWN
    R.roomUntil = now + R.USE_COOLDOWN
    R.CollectPrefer, R.CollectPreferUntil = want, now + R.PREFER_FOR
    FARM.setStatus("Using " .. burn .. " to make room for " .. ((ITEM_INFO[want] and ITEM_INFO[want].name) or want))
    return true
end

function FARM.realBonusHearts()
    local ok, bonus = pcall(FARM.myAttr, "BonusHearts")
    if not ok or type(bonus) ~= "number" then return 0 end
    return math.floor(bonus + 0.5)
end

function FARM.healthKitWorth(maxHealth)
    return maxHealth ~= nil and maxHealth > FARM.RUN.HEALTHKIT_MIN_MAX and FARM.realBonusHearts() == 0
end

function FARM.runSpecialMaxed()
    local R = FARM.RUN
    local now = tick()
    if R.SpecialMaxedAt and now < R.SpecialMaxedAt then return R.SpecialMaxedValue end
    R.SpecialMaxedAt = now + R.SpecialMaxedEvery
    local maxed = false
    for _, attribute in ipairs(R.SpecialMaxed) do
        local ok, value = pcall(function()
            return LocalPlayer:GetAttribute(attribute)
        end)
        if ok and value == true then
            maxed = true
            break
        end
    end
    R.SpecialMaxedValue = maxed
    return maxed
end

function FARM.runQuestCounts(Room)
    local R = FARM.RUN
    local Counts = {}
    for _, name in ipairs(R.QuestFolders) do
        local Folder = Room:FindFirstChild(name)
        Counts[name] = Folder and #Folder:GetChildren() or 0
    end
    return Counts
end

function FARM.runQuestScan(Room)
    local R = FARM.RUN
    local key = FARM.runKey(Room)
    if not key then return end
    if R.QuestMap == key and not R.QuestQueue and tick() >= (R.QuestCheckAt or 0) then
        R.QuestCheckAt = tick() + R.QuestRecheck
        local Counts = FARM.runQuestCounts(Room)
        for name, count in pairs(Counts) do
            if count ~= (R.QuestCounts and R.QuestCounts[name]) then
                R.QuestMap = nil
                break
            end
        end
    end
    if R.QuestMap ~= key then
        R.QuestMap = key
        R.QuestProps = {}
        R.QuestPrompts = {}
        R.QuestAt = 0
        R.QuestQueue = {}
        R.QuestIndex = 1
        R.QuestCounts = FARM.runQuestCounts(Room)
        R.QuestCheckAt = tick() + R.QuestRecheck
        for _, name in ipairs(R.QuestFolders) do
            local Folder = Room:FindFirstChild(name)
            for _, Child in ipairs(Folder and Folder:GetChildren() or {}) do
                table.insert(R.QuestQueue, Child)
            end
        end
    end
    local Queue = R.QuestQueue
    if Queue then
        local last = math.min(R.QuestIndex + R.QuestBatch - 1, #Queue)
        for i = R.QuestIndex, last do
            local Item = Queue[i]
            pcall(function()
                if Item.ClassName ~= "Model" or Item:GetAttribute("GourdyQuestStep") == nil then return end
                for _, word in ipairs(R.QuestSkip) do
                    if Item.Name:find(word) then return end
                end
                table.insert(R.QuestProps, Item)
            end)
        end
        R.QuestIndex = last + 1
        if R.QuestIndex > #Queue then
            R.QuestQueue = nil
            FARM.debugNote(string.format("quest props scanned: %d found in %d children", #R.QuestProps, #Queue))
        end
    end
    local now = tick()
    if now < R.QuestAt then return end
    R.QuestAt = now + R.QuestEvery
    local Prompts = {}
    for _, Prop in ipairs(R.QuestProps) do
        pcall(function()
            for _, Descendant in ipairs(Prop:GetDescendants()) do
                if Descendant.Name == "GourdyQuestPrompt" then
                    table.insert(Prompts, Descendant)
                    break
                end
            end
        end)
    end
    if #Prompts ~= #(R.QuestPrompts or {}) then FARM.debugNote(string.format("quest prompts live: %d of %d props", #Prompts, #R.QuestProps)) end
    R.QuestPrompts = Prompts
end

function FARM.runSpecialPart(Model)
    for _, Child in ipairs(Model:GetChildren()) do
        local name = Child.ClassName
        if name == "MeshPart" or name == "Part" or name == "UnionOperation" then return Child end
    end
    -- Christmas 2026 ChristmasToken keeps its parts one level down (TapeHolder.Core)
    for _, Child in ipairs(Model:GetChildren()) do
        if Child.ClassName == "Model" then
            local Core = Child:FindFirstChild("Core")
            if Core then return Core end
            for _, Inner in ipairs(Child:GetChildren()) do
                local name = Inner.ClassName
                if name == "MeshPart" or name == "Part" or name == "UnionOperation" then return Inner end
            end
        end
    end
    return nil
end

function FARM.jailbreakTarget(root)
    local map = UI.map()
    local best, bestDistance
    for _, Cage in ipairs(map and map:GetChildren() or {}) do
        if Cage.Name == "IchorlingCage" then
            local Anchor = Cage:FindFirstChild("PromptAnchor")
            local Prompt = Anchor and Anchor:FindFirstChild("FreeIchorlingPrompt")
            local ok, position = pcall(function() return Anchor.Position end)
            if Prompt and ok and position then
                local spot = FARM.runSpotKey(position)
                local d = (position - root.Position).Magnitude
                if not FARM.RUN.skip[spot] and (not bestDistance or d < bestDistance) then
                    best, bestDistance = {model = Prompt, prompt = Anchor, kind = "jailbreak", name = "the Ichorling", spot = spot}, d
                end
            end
        end
    end
    return best
end

function FARM.runInBlotHand(position)
    local R = FARM.RUN
    local Spots = FARM.runBlotHandSpots(tick())
    if #Spots == 0 then return false end
    local keep = R.BLOT_HAND_MARGIN + (SETTINGS.farmAvoidAura or R.AvoidMargin)
    for _, Spot in ipairs(Spots) do
        if FARM.flatDistance(position, FARM.runHandThreat(Spot, position).Position) <= keep then return true end
    end
    return false
end

function FARM.runCollectTarget(root, character, itemsOnly)
    local R = FARM.RUN
    if SETTINGS.farmJailbreak and not itemsOnly then
        local Free = FARM.jailbreakTarget(root)
        if Free then return Free end
    end
    local map = UI.map()
    local folder = map and map:FindFirstChild("Items")
    if not folder then
        return nil
    end

    local mapKey = tostring(map.Address)
    if R.skipMap ~= mapKey then
        R.skipMap = mapKey
        R.skip = {}
        R.capsuleNames = {}
    end

    local canCarry = FARM.runHasFreeSlot(character)
    local keepSlot = canCarry and FARM.dandyKeepSlot(character)
    local bestItem, itemDistance, bestCapsule, capsuleDistance
    local M = FARM.MASTERY
    local masteryItems = M.itemMode()
    local specificInfo = ITEM_INFO[M.specificItem() or ""]
    local masteryTapes = M.wants("BuyDandyStoreItem") or (specificInfo ~= nil and specificInfo.store == true)
    local masteryCapsules = M.capsuleMode()

    for _, model in ipairs(folder:GetChildren()) do
        local kind = nil
        local setting = R.WANT_ITEMS[model.Name]
        local info = ITEM_INFO[model.Name]
        if keepSlot and model.Name ~= "ExtraHeart" and (setting or (masteryItems and info and info.use ~= "Collectible")) then
            kind = nil
        elseif canCarry and setting and SETTINGS[setting] then
            kind = "item"
        elseif canCarry and masteryItems and info and info.use ~= "Collectible" then
            kind = "item"
        elseif masteryTapes and model.Name == "Tape" then
            kind = "item"
        elseif info and info.event and not itemsOnly and SETTINGS.farmEventItems then
            kind = "event"
        elseif model.Name == "Capsule" and not itemsOnly and (SETTINGS.farmCapsules or SETTINGS.farmCapsulesResearch or masteryCapsules) and not FARM.experimentCapped() then
            kind = "capsule"
        elseif model.Name == "ResearchCapsule" and not itemsOnly and (SETTINGS.farmCapsules or masteryCapsules or (SETTINGS.farmCapsulesResearch and FARM.capsuleForResearch(model))) then
            kind = "capsule"
        end

        if kind then
            local prompt = model:FindFirstChild("Prompt")
            local ok, position = pcall(function()
                return prompt.Position
            end)

            if ok and position and not R.skip[FARM.runSpotKey(position)] and FARM.hasPrompt(prompt) and not FARM.runInBlotHand(position) then
                local d = (position - root.Position).Magnitude
                if kind == "item" and R.CollectPrefer == model.Name and tick() < (R.CollectPreferUntil or 0) then d = 0 end
                local entry = { model = model, prompt = prompt, kind = kind, name = model.Name, spot = FARM.runSpotKey(position) }
                if kind == "item" then
                    if not itemDistance or d < itemDistance then
                        bestItem, itemDistance = entry, d
                    end
                elseif not capsuleDistance or d < capsuleDistance then
                    bestCapsule, capsuleDistance = entry, d
                end
            end
        end
    end

    if not itemsOnly and SETTINGS.farmSpecialItems then
        for _, Prompt in ipairs(R.QuestPrompts or {}) do
            local ok, Part, position = pcall(function()
                return Prompt.Parent, Prompt.Parent.Position
            end)
            if ok and Part and position and not R.skip[FARM.runSpotKey(position)] and not FARM.runInBlotHand(position) then
                local d = (position - root.Position).Magnitude
                if not capsuleDistance or d < capsuleDistance then
                    bestCapsule, capsuleDistance = {model = Prompt, prompt = Part, kind = "quest", name = R.QuestName, spot = FARM.runSpotKey(position), standY = root.Position.Y}, d
                end
            end
        end
    end

    local Pickups = not itemsOnly and SETTINGS.farmSpecialItems and map:FindFirstChild("HolidayPickups")
    if Pickups and not FARM.runSpecialMaxed() then
        for _, Piece in ipairs(Pickups:GetChildren()) do
            local Part = FARM.runSpecialPart(Piece)
            local ok, position = pcall(function()
                return Part.Position
            end)
            if ok and position and not R.skip[FARM.runSpotKey(position)] and not FARM.runInBlotHand(position) then
                local d = (position - root.Position).Magnitude
                if not capsuleDistance or d < capsuleDistance then
                    bestCapsule, capsuleDistance = {model = Piece, prompt = Part, kind = "special", name = R.SpecialName, spot = FARM.runSpotKey(position), standY = root.Position.Y}, d
                end
            end
        end
    end

    local Doors = not itemsOnly and SETTINGS.farmTrickOrTreat and map:FindFirstChild("TrickOrTreatDoors")
    for _, Door in ipairs(Doors and Doors:GetChildren() or {}) do
        local Ground = Door:FindFirstChild("Ground")
        local ok, position = pcall(function()
            return Ground.Position
        end)
        if ok and position and not doorUsed(Door) and not R.skip[FARM.runSpotKey(position)] and not FARM.runInBlotHand(position) then
            local d = (position - root.Position).Magnitude
            if not capsuleDistance or d < capsuleDistance then
                bestCapsule, capsuleDistance = {model = Door, prompt = Ground, kind = "door", name = R.DoorName, spot = FARM.runSpotKey(position), standY = root.Position.Y}, d
            end
        end
    end

    if (masteryItems or masteryCapsules) and bestItem and bestCapsule then
        return capsuleDistance < itemDistance and bestCapsule or bestItem
    end
    return bestItem or bestCapsule
end

function FARM.runUseItems(now, character)
    local R = FARM.RUN
    R.PressChar = character
    FARM.keyCheck(now, character)
    if now < R.useAt then
        return
    end

    if FARM.MASTERY.itemMode() then
        R.staminaSprint = false
        FARM.MASTERY.useItems(now, character)
        return
    end

    local health, maxHealth = FARM.health()

    if R.SlotHeal then
        if not health or not maxHealth or health <= 0 or health >= maxHealth then
            R.SlotHeal = nil
        else
            local name = FARM.runSlotOf(character, "Bandage") and "Bandage" or (FARM.runSlotOf(character, "HealthKit") and "HealthKit")
            R.SlotHeal = nil
            if name then
                FARM.runPressItem(now, FARM.runSlotOf(character, name))
                R.useAt = now + R.USE_COOLDOWN
                FARM.setStatus("Using " .. name .. " to free a slot for Dandy")
                return
            end
        end
    end

    if SETTINGS.farmHealItems and health and health > 0 then
        local slot = FARM.runSlotOf(character, "ExtraHeart")
        if slot then
            FARM.runPressItem(now, slot)
            R.useAt = now + R.USE_COOLDOWN
            FARM.setStatus("Using Extra Heart")
            return
        end
    end

    local full = FARM.bagFullKept(character)

    if full and SETTINGS.farmHealItems and health and maxHealth and health > 0 and health < maxHealth then
        local name = FARM.runSlotOf(character, "Bandage") and "Bandage" or (FARM.runSlotOf(character, "HealthKit") and "HealthKit")
        if name then
            FARM.runPressItem(now, FARM.runSlotOf(character, name))
            R.useAt = now + R.USE_COOLDOWN
            FARM.setStatus("Using " .. name .. " to free a slot for Dandy")
            return
        end
    end

    if SETTINGS.farmHealItems and health and health > 0 and health <= R.HEAL_AT then
        for _, name in ipairs(R.HEAL_ORDER) do
            local slot = FARM.runSlotOf(character, name)
            if slot then
                FARM.runPressItem(now, slot)
                R.useAt = now + R.USE_COOLDOWN
                FARM.setStatus("Using " .. name)
                return
            end
        end
    end

    if SETTINGS.farmExtractionItems and R.phase == "working" and R.current and FARM.runEngagedBy(R.current) == LocalPlayer.Name and not FARM.runTrinketReady(character, "VeeRemote") then
        local cur, req, valid = FARM.runFill(R.current)
        local valve = FARM.runSlotOf(character, "Valve")
        if valve and valid and cur < req then
            FARM.runPressItem(now, valve)
            R.useAt = now + R.USE_COOLDOWN
            FARM.setStatus("Using Valve")
            return
        end

        if valid and (cur / req <= R.CABLE_MAX_FILL or (full and cur < req)) then
            local slot = FARM.runSlotOf(character, "JumperCable")
            if slot then
                FARM.runPressItem(now, slot)
                R.useAt = now + R.USE_COOLDOWN
                FARM.setStatus("Using JumperCable")
                return
            end

            for _, name in ipairs(R.MACHINE_ORDER) do
                local held = FARM.runSlotOf(character, name)
                if held then
                    FARM.runPressItem(now, held)
                    R.useAt = now + R.USE_COOLDOWN
                    FARM.setStatus("Using " .. ((ITEM_INFO[name] and ITEM_INFO[name].name) or name))
                    return
                end
            end
        end
    end

    R.staminaSprint = false
    for _, slot in ipairs(FARM.runInventory(character)) do
        local key = FARM.runItemKey(slot.item)
        if key ~= "" and key ~= "none" and not R.KEEP_ITEMS[key] then
            if R.STAMINA_ITEMS[key] and FARM.runStaminaFull(character) then
                R.staminaSprint = true
            else
                FARM.runPressItem(now, slot.index)
                R.useAt = now + R.USE_COOLDOWN
                FARM.setStatus("Using " .. slot.item)
                return
            end
        end
    end
end

function FARM.runStaminaFull(character)
    local current, maximum = FARM.stamina()
    return current ~= nil and current >= maximum
end

function FARM.runNearRazzle(root)
    local R = FARM.RUN
    if not UI.roster().Names.RazzleDazzleMonster then
        return false
    end
    local map = UI.map()
    local monsters = map and map:FindFirstChild("Monsters")
    local razzle = monsters and monsters:FindFirstChild("RazzleDazzleMonster")
    local T = razzle and FARM.twisted(razzle)
    if not T then
        return false
    end
    local part = T.Part
    local ok, position = pcall(function()
        return part.Position
    end)
    return not ok or not position or Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z).Magnitude <= R.STAMINA_RAZZLE_RANGE
end

function FARM.runOnTreadmill(machine)
    if machine.minigame == nil then
        local ok, kind = pcall(function()
            local extra = (machine.slot or 1) > 1 and machine.model:GetAttribute("Prompt" .. machine.slot .. "MinigameType")
            return extra or machine.model:GetAttribute("MinigameType")
        end)
        machine.minigame = ok and kind or false
    end
    return machine.minigame == "MovementTreadmill"
end

function FARM.runMachineKind(machine)
    if machine.kind == nil then
        local ok, value = pcall(function()
            local extra = machine.slot > 1 and machine.model:GetAttribute("Prompt" .. machine.slot .. "MinigameType")
            return extra or machine.model:GetAttribute("MinigameType")
        end)
        machine.kind = ok and FARM.MachineKinds[value] or false
    end
    return machine.kind
end

function FARM.runMachineRanks()
    if not SETTINGS.farmMachinePriority then return nil end
    local order = SETTINGS.farmMachineOrder
    if FARM.Ranks and FARM.Ranks.Order == order then return FARM.Ranks.List end
    local List, count = {}, 0
    for kind in string.gmatch(order, "[^,]+") do
        count += 1
        List[kind] = count
    end
    FARM.Ranks = {Order = order, List = List}
    return List
end

function FARM.runMachineRank(machine, Ranks)
    if not Ranks then return 0 end
    return Ranks[FARM.runMachineKind(machine)] or #FARM.MachineOrder + 1
end

function FARM.runMachinePrefs()
    if SETTINGS.farmMachinePriority or not SETTINGS.farmMachinePreference then return nil end
    local order = SETTINGS.farmMachinePreferenceOrder
    if FARM.Prefs and FARM.Prefs.Order == order then return FARM.Prefs.List end
    local List, count = {}, 0
    for kind in string.gmatch(order, "[^,]+") do
        count += 1
        List[kind] = count
    end
    FARM.Prefs = {Order = order, List = List}
    return List
end

function FARM.runPreferSlot(best, root, now)
    local Prefs = FARM.runMachinePrefs()
    if not (best and Prefs) then return best end
    local unranked = #FARM.MachineOrder + 1
    local pick, pickRank = best, Prefs[FARM.runMachineKind(best)] or unranked
    for _, machine in ipairs(FARM.runMachines()) do
        if machine ~= best and machine.model == best.model and not FARM.runDone(machine) and not FARM.runConnie(machine) and not FARM.runTaken(machine) and not FARM.runBlotMachine(machine, root, now) then
            local rank = Prefs[FARM.runMachineKind(machine)] or unranked
            if rank < pickRank then pick, pickRank = machine, rank end
        end
    end
    return pick
end

function FARM.runStaminaSprint(now, root)
    local R = FARM.RUN
    local L = FARM.LOBBY

    local moving = R.phase == "tween" or R.phase == "toElevator" or (R.phase == "research" and R.research and R.research.kind ~= "razzle" and not R.researchArrived)
    if R.phase == "research" and R.research and R.research.kind == "razzle" then
        return
    end

    if R.phase == "working" and R.current and SETTINGS.farmTreadmillRun and FARM.runOnTreadmill(R.current) then
        local stamina, maximum = FARM.stamina()
        if stamina then
            if stamina <= SETTINGS.farmTreadmillStopAt then
                R.treadmillResting = true
            elseif stamina >= math.min(SETTINGS.farmTreadmillStopAt + FARM.TREADMILL_RECOVER, maximum) then
                R.treadmillResting = false
            end
        end
        if not R.treadmillResting then
            FARM.sprintUpdate(now, true)
            return
        end
    else
        R.treadmillResting = false
    end

    if R.staminaSprint and moving and not FARM.runNearRazzle(root) then
        FARM.sprintUpdate(now, true)
        return
    end

    if HYBRID.on() then
        FARM.sprintUpdate(now, false)
        return
    end

    if KEYS.Held[L.SHIFT] then
        KEYS.set(FARM.LOBBY.SHIFT, false)
        return
    end

    if L.sprintMode == nil then
        L.sprintMode = FARM.sprintSetting()
    end

    if L.sprintMode == "toggle" and not KEYS.Timed[L.SHIFT] and now >= R.sprintOffAt and FARM.isSprinting() then
        R.sprintOffAt = now + R.SPRINT_OFF_EVERY
        KEYS.hold(L.SHIFT, R.SHIFT_HOLD)
    end
end

function FARM.runElevatorBase()
    local E = FARM.ELEVATOR
    local Elevator = FARM.realElevator()
    if not Elevator then return nil end
    if rawequal(E.BaseOf, Elevator) and E.Base and E.Base.Parent and FARM.instanceLive(E, "Base") then return E.Base end
    E.BaseOf, E.Base = Elevator, FARM.elevatorBaseOf(Elevator)
    return E.Base
end

function FARM.runElevatorState(character, root)
    local elevator = FARM.realElevator()
    local opened = elevator and elevator:FindFirstChild("Opened")
    local okOpen, isOpen = pcall(function()
        return UI.bool(opened)
    end)
    if not okOpen or type(isOpen) ~= "boolean" then
        isOpen = nil
    end

    local flag = UI.myStat("InElevator")
    local okFlag, flagged = pcall(function()
        return UI.bool(flag)
    end)

    if okFlag and flagged == true then
        return true, isOpen
    end

    local base = FARM.runElevatorBase()
    local okBase, position = pcall(function()
        return base.Position
    end)

    if not okBase or not position then
        return false, isOpen
    end

    local d = root.Position - position
    return math.abs(d.X) <= 20 and math.abs(d.Z) <= 20, isOpen
end

function FARM.runSafeInElevator(character)
    local R = FARM.RUN
    local ok, flagged = pcall(function()
        return character and UI.bool(UI.myStat("InElevator"))
    end)
    if ok and flagged == true then
        return true
    end
    return R.phase == "waitFloor" and R.elevatorHold ~= "none"
end

FARM.SPARED = {CheckedAt = 0, Active = false}

function FARM.spared()
    local S = FARM.SPARED
    if not SETTINGS.farmUseSpared then
        return false
    end
    local now = tick()
    if now - S.CheckedAt < 0.5 then
        return S.Active
    end
    S.CheckedAt = now
    local ok, value, expires = pcall(function()
        local character = LocalPlayer.Character
        local spared = character and character:GetAttribute("DessaSpared")
        return spared, spared == true and character:GetAttribute("DessaSparedExpiresAt") or nil
    end)
    local active = ok and value == true and type(expires) == "number" and expires - os.time() > 0.5
    if active ~= S.Active then
        S.Active = active
        FARM.debugNote(active and "Spared buff on: non-lethal twisteds ignored" or "Spared buff over")
    end
    return active
end

FARM.IGNORED_TWISTEDS = {TwistedDessa = true, TwistedDioda = true}

function FARM.astroSafe(name)
    if name ~= "AstroMonster" then return false end
    local P = FARM.PILLOW
    if not P then return false end
    local safe = P.Committed == true
    if safe ~= (P.AstroSafeNoted or false) then
        P.AstroSafeNoted = safe
        FARM.debugNote(safe and "star pillows: Twisted Astro cannot hurt you now, ignoring him (no aura avoid, no hiding) until the pillows are done" or "star pillows done: Twisted Astro is dangerous again")
    end
    return safe
end

function FARM.runPassive(monster, ignoreSpared)
    local name = monster.Name
    if FARM.RUN.PASSIVE[name] or FARM.IGNORED_TWISTEDS[name] or FARM.astroSafe(name) then
        return true
    end
    if not ignoreSpared and FARM.spared() and not FARM.runDangerous(monster, name) then
        local T = FARM.twisted(monster)
        if not (T and FARM.twistedTarget(T) == LocalPlayer.Name) then return true end
    end
    if name == "GourdyMonster" then
        local T = FARM.twisted(monster)
        return T ~= nil and FARM.twistedAttr(T, "IsStationary") ~= false
    end
    if name ~= "GlistenMonster" then
        return false
    end
    local T = FARM.twisted(monster)
    return T ~= nil and FARM.twistedAttr(T, "GlistenActivated") ~= true
end

function FARM.runThreat(root, ignore)
    local R = FARM.RUN
    local map = UI.map()
    if not rawequal(R.ThreatMap, map) or not (R.ThreatMonsters and R.ThreatMonsters.Parent) then
        R.ThreatMap = map
        R.ThreatMonsters = map and map:FindFirstChild("Monsters")
        R.ThreatGenerators = map and map:FindFirstChild("Generators")
    end
    local monsters = R.ThreatMonsters
    if not monsters then
        return 9999, false
    end
    FARM.runResearchMap(map)

    local nearest, chasing, panic, seen, danger = 9999, false, false, false, false
    local hidden = R.phase == "hide"
    local eye = root.Position
    local walls = FARM.runRayWorks(root, hidden)
    local generators = R.ThreatGenerators
    local p = eye

    local myName = LocalPlayer.Name
    local research = SETTINGS.farmResearchTwisteds or FARM.MASTERY.researchMode()
    for _, monster in ipairs(FARM.monsterList(monsters)) do
        local wasPanic, wasSeen, wasChasing = panic, seen, chasing
        panic, seen, chasing = false, false, false
        local T = FARM.twisted(monster)
        local part = T and T.Part
        local ok, position = pcall(function()
            return part.Position
        end)

        if ok and position and (R.IGNORE_BODY[monster.Name] or FARM.astroSafe(monster.Name)) then
            ok = false
        end

        if ok and position and research then
            local key = T.Key or FARM.runKey(monster)
            local now = tick()
            if key and not R.researched[key] and (now >= (T.SawAt or 0) or (position - p).Magnitude < R.DANGER) then
                T.SawAt = now + 0.25
                if FARM.runSawYou(monster) and not (R.phase == "research" and key == ignore) then
                    R.researched[key] = true
                end
            end
        end

        if ok and position and ignore and (T.Key or FARM.runKey(monster)) == ignore and not R.researched[ignore] then
            ok = false
        end

        if ok and position and R.PASSIVE_RANGE[monster.Name] and (position - p).Magnitude > R.PASSIVE_RANGE[monster.Name] then
            ok = false
        end

        if ok and position then
            local distance = (position - p).Magnitude
            local passive = FARM.runPassive(monster)

            if not passive then
                local instant, vision, sight = FARM.runChaser(monster)
                local flat = Vector3.new(p.X - position.X, 0, p.Z - position.Z)
                local reach = flat.Magnitude

                local blocked = walls and reach >= R.CLOSE_RADIUS and reach < vision + R.SURFACE_BUFFER and FARM.runWallBetween(monster, part, eye, generators)

                if not blocked and reach < instant + R.DIVE_BUFFER then
                    panic = true
                end
                if not blocked and FARM.runDangerous(monster) and reach < (R.KillRadius[monster.Name] or R.KillDefault) + R.LETHAL_PANIC then
                    panic = true
                end

                if blocked then
                elseif reach < instant + R.SURFACE_BUFFER then
                    seen = true
                elseif reach < vision + R.SURFACE_BUFFER then
                    local okLook, look = pcall(function()
                        return part.CFrame.LookVector
                    end)
                    if not okLook or not look then
                        seen = true
                    else
                        local facing = Vector3.new(look.X, 0, look.Z)
                        if facing.Magnitude < 0.01 or reach < 0.01 or facing.Unit:Dot(flat.Unit) >= sight then
                            seen = true
                        end
                    end
                end
            end

            local razzle = monster.Name == "RazzleDazzleMonster"
            if razzle then
                if FARM.runRazzleSees(eye) then
                    panic = true
                    seen = true
                end
            elseif not chasing and not FARM.IGNORED_TWISTEDS[monster.Name] and FARM.twistedTarget(T) == myName then
                chasing = true
                R.ChaseWhy = string.format("%s targets you at %.0f studs", monster.Name, distance)
            end

            if chasing or razzle then
            elseif passive then
                if not FARM.IGNORED_TWISTEDS[monster.Name] and FARM.twistedAttr(T, "Attacking") == true then
                    chasing = true
                    R.ChaseWhy = string.format("passive %s attacking at %.0f studs", monster.Name, distance)
                end
            elseif (not T.Holder or not VantaUI.MemoryAccess()) and distance < math.min(R.DANGER, (T.Instant or R.CHASER_DEFAULTS.InstantRadius) + R.DIVE_BUFFER) and not FARM.twistedTarget(T) and FARM.twistedChasing(T) then
                chasing = true
                R.ChaseWhy = string.format("%s in chase state, target unreadable, at %.0f studs", monster.Name, distance)
            end

            if distance < nearest and not passive then
                nearest = distance
            end
        end
        if (panic or seen or chasing) and FARM.runDangerous(monster) then danger = true end
        panic, seen, chasing = panic or wasPanic, seen or wasSeen, chasing or wasChasing
    end

    local Ranged = FARM.rangedSight(root, tick())
    if Ranged then
        panic, seen, danger = true, true, true
        if not chasing then R.ChaseWhy = string.format("%s can use its ability on you at %.0f studs", Ranged.Name, Ranged.Distance) end
    end

    return nearest, chasing, panic, seen, danger
end

function FARM.runRayWorks(root, underground)
    local R = FARM.RUN
    local now = tick()
    if underground or now < R.rayCheckAt then
        return R.rayWorks
    end
    R.rayCheckAt = now + R.RAY_RECHECK

    local ok, hit = pcall(function()
        return workspace:Raycast(root.Position, Vector3.new(0, -R.RAY_DOWN, 0))
    end)
    R.rayWorks = ok and hit ~= nil
    return R.rayWorks
end

function FARM.runIsInside(instance, folder)
    if not folder then
        return false
    end
    local ok, result = pcall(function()
        return instance:IsDescendantOf(folder) or instance.Address == folder.Address
    end)
    return ok and result == true
end

function FARM.hitPart(hit)
    local Part = hit and hit.Instance
    if not Part then return nil end
    if FARM.instanceLive and FARM.liveCheckReady and FARM.liveCheckReady() and not FARM.instanceLive({Node = Part}, "Node") then return nil end
    return Part
end

function FARM.rayFirst(from, to, Ignore, gap)
    local point = from
    for _ = 1, FARM.RUN.RAY_HOPS do
        local offset = to - point
        if offset.Magnitude < (gap or 1) then
            return nil
        end
        local hit = workspace:Raycast(point, offset)
        local Part = FARM.hitPart(hit)
        if not Part then
            return nil
        end
        local ignored = false
        for _, Folder in pairs(Ignore) do
            if FARM.runIsInside(Part, Folder) then
                ignored = true
                break
            end
        end
        if not ignored then
            return hit.Position
        end
        point = hit.Position + offset.Unit * 0.05
    end
    return nil
end

function FARM.runRayBlocked(from, to, generators)
    local ok, hit = pcall(FARM.rayFirst, from, to, {generators})
    return ok and hit ~= nil and (hit - from).Magnitude < (to - from).Magnitude - 1
end

function FARM.runWallBetween(monster, part, eye, generators)
    local T = FARM.twisted(monster)
    local origin = (T and T.Origin) or part
    local ok, from = pcall(function()
        return origin.Position
    end)
    if not ok or not from then
        return false
    end
    return FARM.runRayBlocked(from, eye, generators) and FARM.runRayBlocked(eye, from, generators)
end

function FARM.runKey(instance)
    local ok, address = pcall(function()
        return tostring(instance.Address)
    end)
    return ok and address or nil
end

function FARM.runResearchCount()
    local ok, value = pcall(function()
        return UI.read(UI.info().PlayerStats[LocalPlayer.Name].Monsters)
    end)
    return (ok and type(value) == "number") and value or nil
end

function FARM.runHandWall(zone, from, eye, generators)
    local start = from + Vector3.new(0, 2, 0)
    local ok, hit = pcall(FARM.rayFirst, start, eye, {zone, generators, LocalPlayer.Character})
    return ok and hit ~= nil and (hit - start).Magnitude < (eye - start).Magnitude - 1
end

function FARM.runHandEdge(zone, point)
    local R = FARM.RUN
    local ok, cf, size = pcall(function() return zone.CFrame, zone.Size end)
    if not ok or not cf or not size then return nil end
    local offset = FARM.objectSpace(cf, point)
    local halfX, halfZ = size.X / 2, size.Z / 2
    local x, z = math.clamp(offset.X, -halfX, halfX), math.clamp(offset.Z, -halfZ, halfZ)
    if math.abs(offset.X) <= halfX and math.abs(offset.Z) <= halfZ then
        if halfX - math.abs(offset.X) < halfZ - math.abs(offset.Z) then
            x = (offset.X >= 0 and 1 or -1) * halfX
        else
            z = (offset.Z >= 0 and 1 or -1) * halfZ
        end
    end
    local inward = Vector3.new(-x, 0, -z)
    if inward.Magnitude > 0.01 then
        local step = inward.Unit * math.min(R.RESEARCH_BLOT_INSET, inward.Magnitude)
        x, z = x + step.X, z + step.Z
    end
    local world = cf.Position + cf.RightVector * x - cf.LookVector * z
    return Vector3.new(world.X, cf.Position.Y, world.Z)
end

function FARM.objectSpace(cf, point)
    local offset = point - cf.Position
    return Vector3.new(offset:Dot(cf.RightVector), offset:Dot(cf.UpVector), -offset:Dot(cf.LookVector))
end

function FARM.runInHandZone(zone, position, point)
    local R = FARM.RUN
    local ok, offset, size = pcall(function()
        return FARM.objectSpace(zone.CFrame, point), zone.Size
    end)
    if ok and offset and size then
        return math.abs(offset.X) <= size.X / 2 + R.BLOT_HAND_MARGIN and math.abs(offset.Z) <= size.Z / 2 + R.BLOT_HAND_MARGIN
    end
    return Vector3.new(point.X - position.X, 0, point.Z - position.Z).Magnitude <= R.BLOT_HAND_RANGE
end

function FARM.runBlotHandNear(point, root)
    local R = FARM.RUN
    local map = UI.map()
    if not map or not UI.roster().Names.BlottMonster then
        return false
    end
    local generators = map:FindFirstChild("Generators")
    local walls = FARM.runRayWorks(root, R.phase == "dive" or R.phase == "hide")
    for index = 1, R.RESEARCH_BLOT_ZONES do
        local zone = map:FindFirstChild("BlotHandZone_" .. index)
        if zone then
            local hand = false
            for _, child in ipairs(zone:GetChildren()) do
                if child.ClassName == "Model" and child.Name:sub(1, 8) == "BlotHand" then
                    hand = true
                end
            end
            local ok, position = pcall(function()
                return zone.Position
            end)
            if hand and ok and position and FARM.runInHandZone(zone, position, point) and not (walls and FARM.runHandWall(zone, position, point, generators)) then
                return true
            end
        end
    end
    return false
end

function FARM.runHazards(now)
    local R = FARM.RUN
    if now < R.sproutAt then
        return R.sprouts
    end
    R.sproutAt = now + R.SPROUT_RECHECK
    local list = {}
    local map = UI.map()
    local Roster = UI.roster()
    if map and Roster.Names.SproutMonster then
        for _, child in ipairs(UI.sproutTendrils(map)) do
            local part = child:FindFirstChild("Puddle") or child:FindFirstChild("HumanoidRootPart")
            local ok, position = pcall(function()
                return part.Position
            end)
            if ok and position then
                list[#list + 1] = { position = position, range = R.SPROUT_RANGE }
            end
        end
    end
    if map and Roster.Names.RodgerMonster then
        local capsules = {}
        local items = map:FindFirstChild("Items")
        for _, model in ipairs(items and items:GetChildren() or {}) do
            if model.Name == "FakeCapsule" then
                local prompt = model:FindFirstChild("Prompt")
                local ok, position = pcall(function()
                    return prompt.Position
                end)
                if ok and position then
                    capsules[#capsules + 1] = position
                end
            end
        end
        for _, monster in ipairs(Roster.Models) do
            if monster.Name == "RodgerMonster" then
                local part = monster:FindFirstChild("HumanoidRootPart") or monster:FindFirstChild("RootPart")
                local ok, position = pcall(function()
                    return part.Position
                end)
                if ok and position then
                    local active = monster:GetAttribute("Attacking") == true
                    for _, capsule in ipairs(capsules) do
                        if Vector3.new(capsule.X - position.X, 0, capsule.Z - position.Z).Magnitude <= R.RODGER_LINK and position.Y >= capsule.Y - R.RODGER_RISE then
                            active = true
                        end
                    end
                    if active then
                        list[#list + 1] = { position = position, range = R.RODGER_ACTIVE_RANGE }
                    end
                end
            end
        end
    end
    for _, Roller in ipairs(map and FARM.runRollingPumpkins(map) or {}) do
        list[#list + 1] = Roller
    end
    for _, Puddle in ipairs(map and FARM.runIchorPuddles(map) or {}) do
        list[#list + 1] = Puddle
    end
    for _, Snow in ipairs(Roster.Names[FARM.SNOWBALL.Monster] and FARM.runSnowballs(now) or {}) do
        list[#list + 1] = Snow
    end
    R.sprouts = list
    return list
end

-- Christmas 2026 Experimental Twisted Bobette (BlueBobette): while she chases you she stops and throws a snowball
-- (1 heart, slow, smashes a prop). The server writes the throw on her model: SnowballStart/Lock/Release/Land
-- (server time, Land ~1.6 s after Start), SnowballRadius (5) and SnowballTarget (landing point; Matcha memory reads
-- give {x, y, z} strings, GetAttribute {x, y, z} numbers). Matcha has no GetServerTimeNow, so a throw is timed from
-- the moment a NEW SnowballStart is seen, for (Land - Start) seconds.
FARM.SNOWBALL = {Monster = "BlueBobette", Range = 70, Margin = 1.5, Extra = 0.3, Seen = {}}

function FARM.snowballPoint(value)
    if typeof(value) == "Vector3" then return value end
    if type(value) ~= "table" then return nil end
    local x = tonumber(value.x or value.X)
    local y = tonumber(value.y or value.Y)
    local z = tonumber(value.z or value.Z)
    return x and y and z and Vector3.new(x, y, z) or nil
end

function FARM.runSnowballs(now)
    local S = FARM.SNOWBALL
    local list = {}
    for _, Monster in ipairs(UI.roster().Models) do
        if Monster.Name == S.Monster then
            local T = FARM.twisted(Monster)
            local start = T and tonumber(FARM.twistedAttr(T, "SnowballStart"))
            local key = tostring(T and T.Address or Monster)
            local Seen = S.Seen[key]
            if start and (not Seen or Seen.Start ~= start) then
                local land = tonumber(FARM.twistedAttr(T, "SnowballLand"))
                local fresh = Seen ~= nil -- the value already there when DW first looks is an old throw
                Seen = {Start = start, Until = fresh and land and land > start and now + (land - start) + S.Extra or 0}
                S.Seen[key] = Seen
                if fresh then
                    Seen.Point = FARM.snowballPoint(FARM.twistedAttr(T, "SnowballTarget"))
                    Seen.Range = (tonumber(FARM.twistedAttr(T, "SnowballRadius")) or 5) + S.Margin
                    if Seen.Point then FARM.debugNote(string.format("Bobette snowball incoming at (%.1f, %.1f, %.1f), lands in %.1f s", Seen.Point.X, Seen.Point.Y, Seen.Point.Z, Seen.Until - now)) end
                end
            elseif not start and not Seen then
                S.Seen[key] = {Start = false, Until = 0}
            end
            if Seen and Seen.Point and now < Seen.Until then
                list[#list + 1] = {position = Seen.Point, range = Seen.Range, Snowball = true}
            end
        end
    end
    return list
end

function FARM.runIchorPuddles(map)
    local R = FARM.RUN
    local now = tick()
    local key = FARM.runKey(map)
    local Cache = R.PuddleCache
    if Cache and Cache.Key == key and now - Cache.At < R.PuddleRefresh then return Cache.List end
    local list = {}
    R.PuddleCache = {Key = key, At = now, List = list}
    local Puddles = map:FindFirstChild("Puddles")
    local Children = Puddles and Puddles:GetChildren() or {}
    local Fish = {}
    for _, Model in ipairs(Children) do
        local ok, position = pcall(function()
            if not Model.Name:find("Barnaby") then return nil end
            local Part = Model:FindFirstChildWhichIsA("BasePart")
            return Part and Part.Position
        end)
        if ok and position then table.insert(Fish, position) end
    end
    if #Fish == 0 then return list end
    for _, Model in ipairs(Children) do
        pcall(function()
            if Model.ClassName ~= "Model" or not Model.Name:find("Ichor") then return end
            local Part = Model:FindFirstChild("ManualZone") or Model:FindFirstChild("Ichor_Puddle_S")
            if not Part then return end
            local frame, size = Part.CFrame, Part.Size
            local px, py, pz, r00, r01, r02, r10, r11, r12, r20, r21, r22 = frame:GetComponents()
            local found = false
            for _, position in ipairs(Fish) do
                local dx, dy, dz = position.X - px, position.Y - py, position.Z - pz
                local x = r00 * dx + r10 * dy + r20 * dz
                local z = r02 * dx + r12 * dy + r22 * dz
                if math.abs(x) <= size.X / 2 and math.abs(z) <= size.Z / 2 then found = true end
            end
            if not found then return end
            if Model:GetAttribute("Stage") == 0 or Model:GetAttribute("FadingOut") or Model:GetAttribute("ShrinkingOut") then return end
            local long, short, axis = size.X, size.Z, frame.RightVector
            if size.Z > size.X then long, short, axis = size.Z, size.X, frame.LookVector end
            axis = Vector3.new(axis.X, 0, axis.Z).Unit
            local count = math.ceil(long / short) + 1
            local step = long / count
            local range = math.sqrt((step / 2) ^ 2 + (short / 2) ^ 2) + R.PuddleMargin
            local centre = Part.Position
            local key = FARM.runKey(Model) or tostring(centre)
            for i = 1, count do
                list[#list + 1] = {position = centre + axis * (step * (i - 0.5) - long / 2), range = range, Puddle = key}
            end
        end)
    end
    return list
end

function FARM.runRollingPumpkins(map)
    local R = FARM.RUN
    local key = FARM.runKey(map)
    if R.RollMap ~= key then
        R.RollMap, R.RollSeen, R.Rollers = key, {}, {}
    end
    local Parents = {Workspace, map}
    local Doors = map:FindFirstChild("TrickOrTreatDoors")
    for _, Door in ipairs(Doors and Doors:GetChildren() or {}) do table.insert(Parents, Door) end
    for _, Parent in ipairs(Parents) do
        for _, Child in ipairs(Parent:GetChildren()) do
            local address = FARM.runKey(Child)
            if address and not R.RollSeen[address] then
                R.RollSeen[address] = true
                local ok, width = pcall(function()
                    return Child.ClassName == "Model" and Child:GetAttribute("FullWidth")
                end)
                if ok and type(width) == "number" then
                    table.insert(R.Rollers, {Model = Child, Width = width})
                    FARM.debugNote(string.format("rolling pumpkin found: %s (full width %.1f)", Child:GetFullName(), width))
                end
            end
        end
    end
    local list = {}
    for i = #R.Rollers, 1, -1 do
        local Roller = R.Rollers[i]
        local ok, position = pcall(function()
            if not Roller.Model.Parent then return nil end
            for _, Child in ipairs(Roller.Model:GetChildren()) do
                if Child.ClassName == "ObjectValue" and Child.Value and Child.Value:IsA("BasePart") then return Child.Value.Position end
            end
            local Part = Roller.Model.PrimaryPart or Roller.Model:FindFirstChildWhichIsA("BasePart")
            return Part and Part.Position
        end)
        if ok and position then
            list[#list + 1] = {position = position, range = Roller.Width / 2 + R.RollMargin}
        elseif not (ok and Roller.Model.Parent) then
            table.remove(R.Rollers, i)
        end
    end
    return list
end

function FARM.runHazardNear(point, now, extra, skipPuddles)
    local best, bestDistance
    for _, hazard in ipairs(FARM.runHazards(now)) do
        local position = hazard.position
        local d = Vector3.new(point.X - position.X, 0, point.Z - position.Z).Magnitude
        if not (skipPuddles and hazard.Puddle) and d <= hazard.range + (extra or 0) and (not bestDistance or d < bestDistance) then
            best, bestDistance = position, d
        end
    end
    return best
end

function FARM.runFlag(model, name, T)
    local holder
    if T then
        local now = tick()
        T.Flags = T.Flags or {}
        local Flag = T.Flags[name]
        if not Flag or now >= Flag.At or (Flag.Holder and not FARM.instanceLive(Flag, "Holder")) then
            Flag = {Holder = model:FindFirstChild(name), At = now + 2}
            T.Flags[name] = Flag
        end
        holder = Flag.Holder
        if not holder then return false end
    else
        holder = model:FindFirstChild(name)
    end
    local ok, value = pcall(function()
        return UI.bool(holder)
    end)
    return ok and value == true
end

function FARM.runAttr(model, name)
    local ok, value = pcall(function()
        return model:GetAttribute(name)
    end)
    return ok and value == true
end

function FARM.runRazzleSpot(target, root)
    local R = FARM.RUN
    local T = FARM.twisted(target.model)
    local ok, origin = pcall(function() return ((T and T.Origin) or target.part).Position end)
    if not ok or not origin then return nil end
    local instant = FARM.runChaser(target.model)
    local reach = math.max(instant - R.RESEARCH_RAZZLE_MARGIN, R.RESEARCH_RAZZLE_LEAST)
    local Room = UI.map()
    local Ignore = {Room and Room:FindFirstChild("Generators"), Room and Room:FindFirstChild("Monsters"), workspace:FindFirstChild("InGamePlayers")}
    local p = root.Position
    local best, bestScore, bestFree, bestWall
    for i = 0, R.RESEARCH_RAZZLE_RAYS - 1 do
        local angle = i * 2 * math.pi / R.RESEARCH_RAZZLE_RAYS
        local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
        local okRay, hit = pcall(FARM.rayFirst, origin, origin + direction * reach, Ignore, 0.5)
        local free = okRay and (hit and (hit - origin).Magnitude - R.RESEARCH_RAZZLE_BACK or reach) or 0
        if free >= R.RESEARCH_RAZZLE_LEAST then
            local x, z = origin.X + direction.X * free, origin.Z + direction.Z * free
            local ground = FARM.runGroundY(x, origin.Y, z)
            if ground and math.abs(ground - origin.Y) < 6 then
                local score = free - FARM.flatDistance(p, Vector3.new(x, p.Y, z)) * R.RESEARCH_RAZZLE_TRAVEL + (hit and R.RESEARCH_RAZZLE_WALL or 0)
                if not bestScore or score > bestScore then best, bestScore, bestFree, bestWall = Vector3.new(x, ground, z), score, free, hit ~= nil end
            end
        end
    end
    return best, bestFree, origin, bestWall
end

function FARM.runRazzleLeave(root, now, target, label)
    local R = FARM.RUN
    local ok, origin = pcall(function() return target.part.Position end)
    local p = root.Position
    local instant = FARM.runChaser(target.model)
    local out = ok and origin and Vector3.new(p.X - origin.X, 0, p.Z - origin.Z)
    local need = out and instant + R.RESEARCH_RAZZLE_LEAVE - out.Magnitude or 0
    if need <= 0 then
        FARM.setStatus("Got research from " .. label .. ", moving on")
        return
    end
    local away = out.Magnitude > 0.1 and out.Unit or Vector3.new(1, 0, 0)
    local exit
    for _, turn in ipairs({0, 0.6, -0.6, 1.2, -1.2}) do
        local c, n = math.cos(turn), math.sin(turn)
        local direction = Vector3.new(away.X * c - away.Z * n, 0, away.X * n + away.Z * c)
        local point = Vector3.new(p.X + direction.X * need, p.Y, p.Z + direction.Z * need)
        if FARM.runGroundY(point.X, p.Y, point.Z) and FARM.runGroundY(p.X + direction.X * need / 2, p.Y, p.Z + direction.Z * need / 2) then
            exit = point
            break
        end
    end
    local Threats = FARM.runCoverThreats(root, true)
    table.insert(Threats, {Position = origin, Kill = instant, Instant = instant, Name = label})
    local okCover, cover = pcall(FARM.runFindCover, root, Threats, nil, R.CoverReach, 0)
    cover = okCover and cover or nil
    FARM.debugNote(string.format("razzle research done %.0f studs from it: %.0f studs to leave its range%s, cover %s", out.Magnitude, need, exit and "" or " (no open floor that way)", cover and string.format("%.0f studs away", FARM.flatDistance(p, cover)) or "none"))
    if cover and (not exit or FARM.flatDistance(p, cover) < need) then
        FARM.runDive(root, now, "Got research from " .. label .. ", hiding")
        return
    end
    if not exit then
        FARM.setStatus("Got research from " .. label .. ", moving on")
        return
    end
    R.current, R.collect = nil, nil
    R.targetKind = "wander"
    FARM.runTravelTo(root, exit, p.Y)
    R.phase = "tween"
    FARM.setStatus("Got research from " .. label .. ", leaving its range")
end

function FARM.runRazzleSees(point)
    local map = UI.map()
    local Roster = UI.roster()
    if not (map and Roster.Names.RazzleDazzleMonster) then
        return false
    end
    local R = FARM.RUN
    local generators = rawequal(R.ThreatMap, map) and R.ThreatGenerators or map:FindFirstChild("Generators")
    for _, monster in ipairs(Roster.Models) do
        if monster.Name == "RazzleDazzleMonster" then
            local T = FARM.twisted(monster)
            local part = T and T.Part
            local ok, position = pcall(function()
                return part.Position
            end)
            local awake = T ~= nil and (FARM.twistedAttr(T, "Awake") == true or FARM.twistedAttr(T, "Attacking") == true
                or FARM.runFlag(monster, "Awake", T) or FARM.runFlag(monster, "Attacking", T) or FARM.runFlag(monster, "BeamActive", T))
            if ok and position and awake then
                local instant = FARM.runChaser(monster)
                local reach = Vector3.new(point.X - position.X, 0, point.Z - position.Z).Magnitude
                if reach <= instant + FARM.RUN.DIVE_BUFFER and not FARM.runWallBetween(monster, part, point, generators) then
                    return true
                end
            end
        end
    end
    return false
end

function FARM.runBlotMachine(machine, root, now)
    local R = FARM.RUN
    if machine.blotAt and now < machine.blotAt then
        return machine.blotNear
    end
    machine.blotAt = now + R.BLOT_HAND_RECHECK
    local ok, stand = pcall(function()
        return machine.stand.Position
    end)
    local eye = ok and stand and (stand + Vector3.new(0, R.STAND_Y, 0)) or nil
    machine.blotNear = (eye and (FARM.runHazardNear(stand, now, nil, true) ~= nil or FARM.runBlotHandNear(eye, root) or FARM.runRazzleSees(eye))) or false
    return machine.blotNear
end

function FARM.runResearchName(name)
    local info = MONSTER_INFO[name]
    return (info and info.name) or name
end

function FARM.runResearchMap(map)
    local R = FARM.RUN
    local mapKey = tostring(map.Address)
    if R.researchMap ~= mapKey then
        R.researchMap = mapKey
        R.researched = {}
    end
end

function FARM.runFloorY(x, y, z)
    local R = FARM.RUN
    local ok, hit = pcall(function()
        return workspace:Raycast(Vector3.new(x, y + R.FLOOR_UP, z), Vector3.new(0, -R.FLOOR_DOWN, 0))
    end)
    if not ok or not hit then
        return nil
    end
    local okY, hitY = pcall(function()
        return hit.Position.Y
    end)
    return okY and hitY or nil
end

function FARM.runGroundY(x, y, z, reach)
    local R = FARM.RUN
    local now = tick()
    local Last = R.Ground
    reach = reach or 0
    if Last and now - Last.At <= R.GroundKeep and math.abs(y - Last.From) < 1 and math.abs(reach - Last.Reach) < 1 and math.abs(x - Last.X) + math.abs(z - Last.Z) < R.GroundEvery then return Last.Y end
    local found
    pcall(function()
        local Room = UI.map()
        local Ignore = {Room and Room:FindFirstChild("Monsters"), workspace:FindFirstChild("InGamePlayers")}
        local feet = y - R.hipOffset
        local from = Vector3.new(x, feet + R.GroundUp + reach, z)
        local bottom = feet - R.GroundDown
        for _ = 1, R.GroundHops do
            local length = from.Y - bottom
            if length <= 0.5 then return end
            FARM.crumb("ground ray")
            local hit = workspace:Raycast(from, Vector3.new(0, -length, 0))
            local Part = FARM.hitPart(hit)
            if not Part then return end
            FARM.crumb("ground hit read")
            local solid = Part.CanCollide == true
            FARM.crumb("ground hit solid " .. tostring(solid))
            if solid then
                for _, Folder in pairs(Ignore) do
                    if FARM.runIsInside(Part, Folder) then
                        solid = false
                        break
                    end
                end
            end
            if solid then
                found = hit.Position.Y + R.hipOffset
                return
            end
            from = Vector3.new(x, hit.Position.Y - 0.05, z)
        end
    end)
    FARM.crumb("ground done")
    R.Ground = {X = x, Z = z, From = y, Reach = reach, Y = found, At = now}
    return found
end

function FARM.runLowestFloorY(x, y, z)
    local R = FARM.RUN
    local lowest
    pcall(function()
        local from = Vector3.new(x, y + R.FLOOR_UP, z)
        local bottom = y + R.FLOOR_UP - R.FLOOR_DOWN
        for _ = 1, 6 do
            local length = from.Y - bottom
            if length <= 0.5 then
                return
            end
            local hit = workspace:Raycast(from, Vector3.new(0, -length, 0))
            if not hit then
                return
            end
            lowest = hit.Position.Y
            from = Vector3.new(x, hit.Position.Y - 0.05, z)
        end
    end)
    return lowest
end

function FARM.runFacePoint(target)
    local R = FARM.RUN
    local ok, origin, look = pcall(function()
        local T = FARM.twisted(target.model)
        local head = (T and T.Origin) or target.part
        return head.Position, head.CFrame.LookVector
    end)
    if not ok or not origin or not look then
        return nil
    end

    local facing = Vector3.new(look.X, 0, look.Z)
    if facing.Magnitude < 0.01 then
        return nil
    end
    facing = facing.Unit

    local _, vision = FARM.runChaser(target.model)
    local reach = math.min(R.RESEARCH_FACE_MAX, math.max(vision - 5, 0))
    if reach < R.RESEARCH_FACE_MIN then
        return nil
    end

    local map = UI.map()
    local generators = map and map:FindFirstChild("Generators")
    local okRay, hit = pcall(FARM.rayFirst, origin, origin + facing * reach, {generators}, 0.5)
    if not okRay then
        return nil
    end
    local free = hit and (hit - origin).Magnitude or reach

    local stand = math.min(free - R.RESEARCH_FACE_GAP, reach)
    if stand < R.RESEARCH_FACE_MIN then
        return nil
    end

    local point = origin + facing * stand
    local floor = FARM.runFloorY(point.X, origin.Y, point.Z)
    local under = FARM.runFloorY(origin.X, origin.Y, origin.Z)
    if not floor or not under or math.abs(floor - under) > R.FACE_FLOOR_TOLERANCE then
        return nil
    end
    return Vector3.new(point.X, floor + R.hipOffset, point.Z)
end

function FARM.runRodgerAt(monsters, position)
    local R = FARM.RUN
    for _, monster in ipairs(FARM.monsterList(monsters)) do
        if monster.Name == "RodgerMonster" then
            local part = monster:FindFirstChild("HumanoidRootPart") or monster:FindFirstChild("RootPart")
            local ok, spot = pcall(function()
                return part.Position
            end)
            if ok and spot and Vector3.new(spot.X - position.X, 0, spot.Z - position.Z).Magnitude <= R.RODGER_LINK then
                return monster
            end
        end
    end
    return nil
end

function FARM.researchDone(name)
    local now = tick()
    local Cache = FARM.RESEARCH[name]
    if not Cache or now >= Cache.At then
        local ok, value = pcall(function()
            return UI.read(game:GetService("ReplicatedStorage").PlayerData[tostring(LocalPlayer.UserId)].Research[name])
        end)
        Cache = {At = now + 2, Done = ok and type(value) == "number" and value >= 100}
        FARM.RESEARCH[name] = Cache
    end
    return Cache.Done
end

function FARM.runFullyResearched(name)
    if FARM.MASTERY.wants("EncounterMonster") then
        return false
    end
    if not SETTINGS.farmSkipResearched then
        return false
    end
    return FARM.researchDone(name)
end

function FARM.capsuleForResearch(model)
    local R = FARM.RUN
    local key = FARM.runKey(model)
    local name = key and R.capsuleNames[key]
    if not name then
        name = researchCapsuleMonster(model)
        if key and name then R.capsuleNames[key] = name end
    end
    return name ~= nil and MONSTER_INFO[name] ~= nil and not FARM.researchDone(name)
end

function FARM.runResearchTarget(root)
    local R = FARM.RUN
    if not SETTINGS.farmResearchTwisteds and not FARM.MASTERY.researchMode() then
        return nil
    end

    local map = UI.map()
    local monsters = map and map:FindFirstChild("Monsters")
    if not monsters then
        return nil
    end

    FARM.runResearchMap(map)

    local best, bestDistance
    local function consider(entry, position)
        local d = Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z).Magnitude
        if not bestDistance or d < bestDistance then
            best, bestDistance = entry, d
        end
    end

    for _, monster in ipairs(FARM.monsterList(monsters)) do
        local key = FARM.runKey(monster)
        if key and monster.Name == "RodgerMonster" and FARM.runSawYou(monster) then
            R.researched[key] = true
        end
        if key and not R.researched[key] and monster.Name ~= "RodgerMonster" and not R.NO_RESEARCH[monster.Name] and not FARM.runFullyResearched(monster.Name) then
            if monster.Name == "BlottMonster" then
                for index = 1, R.RESEARCH_BLOT_ZONES do
                    local zone = map:FindFirstChild("BlotHandZone_" .. index)
                    local ok, position = pcall(function()
                        return zone.Position
                    end)
                    if ok and position then
                        consider({ kind = "blot", key = key, model = monster, part = zone, name = monster.Name }, position)
                    end
                end
            else
                local T = FARM.twisted(monster)
                local unavailable = T ~= nil and monster.Name == "GlistenMonster" and FARM.twistedAttr(T, "GlistenActivated") == true
                if T ~= nil and monster.Name == "GourdyMonster" and FARM.twistedAttr(T, "IsStationary") ~= false then unavailable = true end
                local part = T and T.Part
                local ok, position = pcall(function()
                    return part.Position
                end)
                if ok and position and not unavailable then
                    local kind = R.RESEARCH_NEAR[monster.Name] and "near" or (monster.Name == "SquirmMonster" and "grab") or (monster.Name == "RazzleDazzleMonster" and "razzle") or "seen"
                    consider({ kind = kind, key = key, model = monster, part = part, name = monster.Name }, position)
                end
            end
        end
    end

    local items = map:FindFirstChild("Items")
    if items then
        for _, model in ipairs(items:GetChildren()) do
            if model.Name == "FakeCapsule" and not FARM.runFullyResearched("RodgerMonster") then
                local prompt = model:FindFirstChild("Prompt")
                local ok, position = pcall(function()
                    return prompt.Position
                end)
                local rodger = ok and position and FARM.runRodgerAt(monsters, position)
                local rodgerKey = rodger and FARM.runKey(rodger)
                local done = (rodgerKey and R.researched[rodgerKey]) or (rodger and FARM.runSawYou(rodger))
                if ok and position and not done and not R.skip[FARM.runSpotKey(position)] then
                    consider({ kind = "rodger", model = model, prompt = prompt, name = "Twisted Rodger", spot = FARM.runSpotKey(position), key = rodgerKey }, position)
                end
            end
        end
    end

    return best
end

function FARM.runSawYou(monster)
    local T = FARM.twisted(monster)
    if not T then
        return false
    end
    return FARM.twistedTarget(T) == LocalPlayer.Name or FARM.twistedChasing(T)
end

function FARM.runSprintOff()
    local L = FARM.LOBBY
    if HYBRID.on() then HYBRID.sprint(tick(), false) end
    if KEYS.Held[L.SHIFT] then
        KEYS.set(FARM.LOBBY.SHIFT, false)
    end
end

function FARM.runLeaveMachine(now)
    local R = FARM.RUN
    FARM.rewireQuit("leaving")
    if now < R.leaveAt then return end
    R.leaveAt = now + 0.2
    for _, machine in ipairs(FARM.runMachines()) do
        if FARM.runEngagedBy(machine) == LocalPlayer.Name then
            if HYBRID.on() and HYBRID.leave(machine) then R.leaveAt = now + 0.5 return end
            local playerGui = UI.playerGui()
            local circle = playerGui and playerGui:FindFirstChild("CircleSkillCheckGui") ~= nil
            if SKILL.showing() or circle then
                pressSpace()
                SKILL.lastPress = os.clock()
                R.leaveAt = now + 0.15
                return
            end
            if KEYS.hold(R.E_KEY, R.KEY_HOLD) then R.leaveAt = now + 0.5 end
            return
        end
    end
end

function FARM.runLeaveDecoding(now)
    local R = FARM.RUN
    if now < R.leaveAt then return end
    for _, machine in ipairs(FARM.runMachines()) do
        if FARM.runEngagedBy(machine) == LocalPlayer.Name then return FARM.runLeaveMachine(now) end
    end
    R.leaveAt = now + 0.3
    local okOwn, own = pcall(function() return tostring(UI.myPart("Decoding").Value.Address) end)
    local okParent, parent = pcall(function() return tostring(UI.myPart("Decoding").Value.Parent.Address) end)
    if not okOwn then own = nil end
    if not okParent then parent = nil end
    for _, machine in ipairs(FARM.runMachines()) do
        local okKey, key = pcall(function() return tostring(machine.model.Address) end)
        if okKey and (key == own or key == parent) then
            if HYBRID.on() and HYBRID.leave(machine) then R.leaveAt = now + 0.5 return end
            break
        end
    end
    if KEYS.hold(R.E_KEY, R.KEY_HOLD) then R.leaveAt = now + 0.5 end
end

function FARM.runDive(root, now, status)
    local R = FARM.RUN
    local floor = FARM.runFloorY(root.Position.X, root.Position.Y, root.Position.Z)
    local standing = floor ~= nil and root.Position.Y - floor >= 2 and root.Position.Y - floor <= 5
    if standing then
        R.hipOffset = root.Position.Y - floor
    end
    R.hideUntil = now + R.HIDE_MAX
    R.AwayY = root.Position.Y
    if standing or not floor then
        R.DiveFloorY, R.DiveFloorSpot = root.Position.Y, root.Position
    elseif not FARM.sunkStand(root.Position, R.HideSink) then
        R.DiveFloorY, R.DiveFloorSpot = nil, nil
    end
    R.HideTrack, R.DiveWrote = nil, nil
    R.leaveAt = 0
    R.clearSince = nil
    R.elevatorDive = nil
    R.hideGoal = nil
    R.hideGoalY = nil
    R.hideGoalAt = 0
    R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil
    R.CoverAt = 0
    R.DiveCheck = nil
    R.DiveStat = {Start = now, From = root.Position, Machine = (R.current and (R.phase == "working" or R.phase == "aim" or FARM.runEngagedBy(R.current) == LocalPlayer.Name)) and R.current or nil, Snaps = 0, Pulled = 0}
    R.phase = "dive"
    R.at = now
    FARM.setStatus(status)
end

function FARM.recoverStartTime()
    local ok, clock = pcall(function()
        local engine = RENDER.engine()
        return engine and memory_read("double", engine + WATCH.ClockOffset)
    end)
    if not ok or type(clock) ~= "number" or clock <= 0 or clock > 1e7 then return nil end
    return os.time() - clock
end

function FARM.recoverSameRoblox(saved)
    local V = FARM.Recover
    saved = tonumber(saved)
    return saved ~= nil and V.Start ~= nil and math.abs(saved - V.Start) < V.SameWithin
end

function FARM.recoverHybridOn()
    local V = FARM.Recover
    if not V then return end
    V.NoHybrid = false
    V.ManualHybrid = true
    pcall(writefile, V.BlockFile, "")
    pcall(appendfile, V.Log, os.date("%Y-%m-%d %H:%M:%S") .. " Hybrid turned back on from the menu\n")
    if UI.HybridBack then UI.HybridBack:SetHidden(true) end
    pcall(function() VantaUI:Notify("Crash recovery", "Hybrid calls are back on", 5) end)
end

function FARM.recoverCheck()
    local V = FARM.Recover
    V.Start = FARM.recoverStartTime()
    local okBlock, block = pcall(readfile, V.BlockFile)
    if okBlock and type(block) == "string" and FARM.recoverSameRoblox(block:match("^(%-?[%d%.]+)")) then V.NoHybrid = true end
    local ok, text = pcall(readfile, V.File)
    if not ok or type(text) ~= "string" then return end
    local job, at, start = text:match("^(%S+)\n(%d+)\n?(%-?[%d%.]*)")
    at = tonumber(at)
    if not job or not at then return end
    local sameServer = job == game.JobId and os.time() - at <= V.MaxAge
    local sameRoblox = FARM.recoverSameRoblox(start)
    if not (sameServer or sameRoblox) then return end
    pcall(writefile, V.File, "")
    local gap = os.time() - at
    V.Crashed = gap >= V.VmGap
    if gap < V.VmGap then
        pcall(appendfile, V.Log, os.date("%Y-%m-%d %H:%M:%S") .. " loaded " .. gap .. " s after the last farm beat = luavm restart, not a Matcha crash, Hybrid stays on\n")
    elseif not V.NoHybrid then
        V.NoHybrid = true
        pcall(writefile, V.BlockFile, tostring(V.Start or start or "") .. "\n")
        pcall(appendfile, V.Log, os.date("%Y-%m-%d %H:%M:%S") .. " loaded after an unclean shutdown (last farm beat " .. (os.time() - at) .. " s ago, same " .. (sameRoblox and "Roblox" or "server") .. "), Hybrid calls off until Roblox restarts\n")
        pcall(function() VantaUI:Notify("Crash recovery", "Matcha crashed during the last farm run: Hybrid calls are off until you restart Roblox", 8) end)
    end
    if not (sameServer and PLACE_MODE == "main") then return end
    V.Pending = true
    local okSteps, steps = pcall(readfile, FARM.Crumb.File)
    if okSteps and type(steps) == "string" and steps ~= "" then pcall(writefile, V.CrashSteps, steps) end
    pcall(appendfile, V.Log, os.date("%Y-%m-%d %H:%M:%S") .. " same server as the crashed run, recovery armed\n")
end

function FARM.logRotate()
    local Logs = FARM.Logs
    local ok, job = pcall(readfile, Logs.File)
    if ok and type(job) == "string" and job:match("^%S+") == game.JobId then return end
    pcall(writefile, Logs.File, game.JobId .. "\n")
    local suffix = FARM.Recover.Crashed and ".crash.txt" or ".prev.txt"
    for _, path in ipairs(Logs.Rotate) do
        local okRead, content = pcall(readfile, path)
        if okRead and type(content) == "string" and content ~= "" then
            if suffix == ".prev.txt" then
                for i=Logs.Keep,2,-1 do
                    local okOlder, older = pcall(readfile, (path:gsub("%.txt$", i == 2 and ".prev.txt" or ".prev" .. (i - 1) .. ".txt")))
                    if okOlder and type(older) == "string" and older ~= "" then pcall(writefile, (path:gsub("%.txt$", ".prev" .. i .. ".txt")), older) end
                end
            end
            pcall(writefile, (path:gsub("%.txt$", suffix)), content)
            pcall(writefile, path, "")
        end
    end
    FARM.Debug.Bytes = nil
end

function FARM.recoverBeat(now)
    local V = FARM.Recover
    if PLACE_MODE == "main" and FARM.running(now) then
        if now < V.BeatAt then return end
        V.BeatAt = now + V.Beat
        if not V.Start then
            V.Start = FARM.recoverStartTime()
            if V.Start and V.NoHybrid then pcall(writefile, V.BlockFile, tostring(V.Start) .. "\n") end
        end
        V.Alive = pcall(writefile, V.File, game.JobId .. "\n" .. os.time() .. "\n" .. tostring(V.Start or ""))
    elseif V.Alive then
        V.Alive = false
        pcall(writefile, V.File, "")
    end
end

function FARM.recoverWatchMatcha(now)
    local V = FARM.Recover
    if V.NoHybrid or V.ManualHybrid or now < (V.MatchaAt or 0) then return end
    V.MatchaAt = now + V.MatchaEvery
    if not V.Start then V.Start = FARM.recoverStartTime() end
    local ok, text = pcall(readfile, V.MatchaFile)
    if not ok or type(text) ~= "string" then return end
    local start, count = text:match("^(%-?[%d%.]+)|(%d+)")
    count = tonumber(count)
    if not (count and count >= 2 and FARM.recoverSameRoblox(start)) then return end
    V.NoHybrid = true
    pcall(writefile, V.BlockFile, tostring(V.Start) .. "\n")
    pcall(appendfile, V.Log, os.date("%Y-%m-%d %H:%M:%S") .. " the watchdog saw " .. count .. " Matcha processes on this Roblox, Hybrid calls off until Roblox restarts\n")
    FARM.debugNote("crash recovery: Matcha was restarted on this Roblox (" .. count .. " Matcha processes), Hybrid calls off until Roblox restarts")
    pcall(function() VantaUI:Notify("Crash recovery", "Matcha was restarted on this Roblox: Hybrid calls are off until Roblox restarts", 8) end)
end

function FARM.recoverCrumbs(text)
    local V, Crumb = FARM.Recover, FARM.Crumb
    V.CrumbUntil = os.clock() + V.CrumbFor
    Crumb.Job = game.JobId
    Crumb.Until = V.CrumbUntil
    pcall(writefile, Crumb.File, os.date("%H:%M:%S") .. " " .. text .. "\n")
end

function FARM.recovering()
    local R = FARM.RUN
    local Map = R.RecoverMap
    if not Map then return false end
    if Map == true then
        if R.CoverMap then R.RecoverMap = R.CoverMap end
        return true
    end
    if R.CoverMap and R.CoverMap ~= Map then
        R.RecoverMap = nil
        FARM.debugNote("crash recovery: new floor, memory writes back on")
        pcall(appendfile, FARM.Recover.Log, os.date("%Y-%m-%d %H:%M:%S") .. " new floor, memory writes back on\n")
        return false
    end
    return true
end

function FARM.recoverStart(now)
    local V, R = FARM.Recover, FARM.RUN
    V.Pending = false
    V.HoldUntil = now + V.Hold
    for _, code in ipairs({R.W_KEY, R.E_KEY, FARM.LOBBY.SHIFT}) do
        KEYS.Held[code] = nil
        KEYS.Timed[code] = nil
        pcall(keyrelease, code)
    end
    pcall(mouse2release)
    pcall(FARM.runReleaseItemKey, 0, true)
    pcall(FARM.runCollide, true)
    R.RecoverMap = R.CoverMap or true
    R.BodyAt, R.VelocityAt, R.CameraAt, R.Path = nil, nil, nil, nil
    local state = "no character"
    local root = UI.myPart("HumanoidRootPart")
    if root then
        pcall(function() root.AssemblyLinearVelocity = Vector3.new(0, 0, 0) end)
        pcall(function()
            local p, v = root.Position, root.AssemblyLinearVelocity
            state = string.format("position (%.1f, %.1f, %.1f), velocity (%.1f, %.1f, %.1f), collide %s, anchored %s", p.X, p.Y, p.Z, v.X, v.Y, v.Z, tostring(root.CanCollide), tostring(root.Anchored))
        end)
    end
    local text = "crash recovery start: keys released, collision on, Hybrid off (memory writes stay on), " .. state
    FARM.recoverCrumbs(text)
    FARM.debugNote(text)
    pcall(appendfile, V.Log, os.date("%Y-%m-%d %H:%M:%S") .. " " .. text .. "\n")
    FARM.setStatus("Recovering after a Matcha crash, Hybrid off")
    pcall(function() VantaUI:Notify("Auto-farm", "Recovering after a Matcha crash, Hybrid off", 5) end)
end

function FARM.startupTime()
    return math.clamp(tonumber(SETTINGS.farmStartupTime) or FARM.BANNER.STARTUP, 3, FARM.BANNER.STARTUP)
end

function FARM.crumb(text)
    WATCH.note(text)
    local Crumb = FARM.Crumb
    if Crumb and Crumb.On then pcall(appendfile, Crumb.File, "  " .. text .. "\n") end
end

function FARM.crumbTravel()
    local Crumb = FARM.Crumb
    if not Crumb then return end
    if Crumb.Arm then
        Crumb.Arm = false
        Crumb.TravelUntil = os.clock() + Crumb.TravelLength
        Crumb.Frames = 0
        pcall(writefile, Crumb.File, os.date("%H:%M:%S") .. " first travel after a room change\n")
    end
    if Crumb.TravelUntil and os.clock() < Crumb.TravelUntil then Crumb.On = true end
end

function FARM.trace(text, late)
    local Trace = FARM.Trace or (late and (FARM.TraceLate or (SETTINGS.traceLoading and {File = "DW/LoadTrace.txt", Start = FARM.LoadedAt})))
    if not Trace or type(appendfile) ~= "function" then return end
    pcall(appendfile, Trace.File, string.format("%7.2f s  %s\n", os.clock() - Trace.Start, text))
end

function FARM.traceEnd()
    local Trace = FARM.Trace
    if not Trace then return end
    local Lines = {}
    for name, Entry in pairs(Trace.Sections) do
        table.insert(Lines, string.format("%s total %.0f ms, worst %.0f ms", name, Entry.Total * 1000, Entry.Worst * 1000))
    end
    table.sort(Lines)
    local seconds = os.clock() - Trace.Start
    FARM.trace(string.format("summary: %d frames in %.1f s (%.1f fps), %d freezes", Trace.Frames, seconds, Trace.Frames / math.max(seconds, 0.001), Trace.Freezes))
    for _, line in ipairs(Lines) do FARM.trace("  " .. line) end
    pcall(function()
        local Room = UI.map()
        local Monsters = Room and Room:FindFirstChild("Monsters")
        local Folder = workspace:FindFirstChild("InGamePlayers")
        local ok, hit = pcall(function() return workspace:Raycast(UI.myPart("HumanoidRootPart").Position, Vector3.new(0, -50, 0)) end)
        FARM.trace(string.format("  memory access %s, room %s with %d instances, %d twisteds, %d players, raycast %s", tostring(VantaUI.MemoryAllowed), Room and Room.Name or "none", Room and #Room:GetDescendants() or 0, Monsters and #Monsters:GetChildren() or 0, Folder and #Folder:GetChildren() or 0, ok and hit ~= nil and "works" or "sees nothing"))
        local On = {}
        for key, value in pairs(SETTINGS) do
            if value == true then table.insert(On, key) end
        end
        table.sort(On)
        FARM.trace("  enabled: " .. table.concat(On, ", "))
    end)
    FARM.TraceLate = {File = Trace.File, Start = Trace.Start}
    FARM.Trace = nil
end

function FARM.debugNote(text)
    WATCH.note("note: " .. tostring(text))
    if not FARM.Debug.Enabled or type(appendfile) ~= "function" then return end
    local Debug = FARM.Debug
    local now = tick()
    local line = os.date("%H:%M:%S", math.floor(now)) .. string.format(".%03d ", math.floor((now % 1) * 1000)) .. text .. "\n"
    if not Debug.Bytes then
        local ok, content = pcall(readfile, Debug.File)
        Debug.Bytes = ok and type(content) == "string" and #content or 0
    end
    Debug.Bytes = Debug.Bytes + #line
    if Debug.Bytes > Debug.MaxBytes then
        local ok, content = pcall(readfile, Debug.File)
        local kept = ok and type(content) == "string" and content:sub(-Debug.KeepBytes) or ""
        kept = kept:sub((kept:find("\n") or 0) + 1)
        pcall(writefile, Debug.File, kept .. line)
        Debug.Bytes = #kept + #line
        return
    end
    pcall(appendfile, Debug.File, line)
end

function FARM.debugTrust(now)
    local Debug = FARM.Debug
    if now < (Debug.TrustAt or 0) then return end
    Debug.TrustAt = now + 0.2
    Debug.Trust = Debug.Trust or {}
    for _, name in ipairs({"KM_TELEPORT_TRUST_SCORE", "KM_SPEED_TRUST_SCORE", "KM_FLY_TRUST_SCORE", "KM_IGNORE_PLAYER_SPEED_CHEAT"}) do
        local ok, value = pcall(function()
            return LocalPlayer:GetAttribute(name)
        end)
        local text = ok and tostring(value) or "?"
        if Debug.Trust[name] ~= nil and Debug.Trust[name] ~= text then
            FARM.debugNote(string.format("ANTICHEAT %s %s -> %s (speed %.1f)", name, Debug.Trust[name], text, FARM.SpeedMeter.Value))
        end
        Debug.Trust[name] = text
    end
end

function FARM.debugTrace(spent)
    if not FARM.Debug.Enabled then return end
    local R = FARM.RUN
    local Debug = FARM.Debug
    FARM.debugTrust(tick())
    local goal = (R.phase == "tween" or R.phase == "toElevator") and R.goalPos or ((R.phase == "dive" or R.phase == "hide") and R.Cover) or nil
    FARM.debugTravel(tick(), R.phase, goal)
    local status = FARM.status or ""
    if R.phase == Debug.Phase and status == Debug.Status and spent < Debug.Slow then return end
    local slow = spent >= Debug.Slow and "SLOW " or ""
    Debug.Phase, Debug.Status = R.phase, status
    local root = UI.myPart("HumanoidRootPart")
    local ok, p = pcall(function()
        return root.Position
    end)
    local threat = "?"
    if ok and p then
        local nearest = FARM.runNearestThreat(p, FARM.runCoverThreats(root))
        threat = nearest and string.format("%.1f", FARM.flatDistance(p, nearest)) or "none"
    end
    local cover = R.CoverSpot and string.format("exp %.1f hid %.1f", R.CoverSpot.Exposure, R.CoverSpot.Hidden or 0) or "-"
    FARM.debugNote(string.format("%s%-9s %6.1fms spd=%.1f/%.1f pos=%s twisted=%s cover=%s | %s", slow, tostring(R.phase), spent * 1000, FARM.SpeedMeter.Value, R.SprintSpeed, ok and p and string.format("(%.1f,%.1f,%.1f)", p.X, p.Y, p.Z) or "?", threat, cover, status))
end

function FARM.debugTravel(now, phase, goal)
    local Debug = FARM.Debug
    if not Debug.Enabled or now < Debug.SampleAt then return end
    Debug.SampleAt = now + Debug.SampleEvery
    local root = UI.myPart("HumanoidRootPart")
    local ok, p = pcall(function()
        return root.Position
    end)
    if not (ok and p) then Debug.TravelPosition = nil return end
    local R = FARM.RUN
    local target = FARM.travelSpeed(now)
    local speed = 0
    if Debug.TravelPosition and now > Debug.TravelTime then
        local spent = now - Debug.TravelTime
        local moved = (p - Debug.TravelPosition).Magnitude
        speed = FARM.flatDistance(Debug.TravelPosition, p) / spent
        if moved > math.max(10, math.max(target, R.SprintSpeed) * spent * 3) and now >= Debug.JumpAt then
            Debug.JumpAt = now + 1
            FARM.debugNote(string.format("position jump %.1f studs in %.2f s (%s): (%.1f, %.1f, %.1f) -> (%.1f, %.1f, %.1f)", moved, spent, tostring(phase), Debug.TravelPosition.X, Debug.TravelPosition.Y, Debug.TravelPosition.Z, p.X, p.Y, p.Z))
        end
    end
    Debug.TravelPosition, Debug.TravelTime = p, now
    if Debug.Target and math.abs(target - Debug.Target) >= 0.5 then
        FARM.debugNote(string.format("travel speed target %.1f -> %.1f (limit %.1f, multiplier %s, fallback %s)", Debug.Target, target, R.SprintSpeed, tostring(SETTINGS.farmSpeedMultiplier), tostring(FARM.TrustScores.Fallback)))
    end
    Debug.Target = target
    if speed < 1 or now < Debug.TravelAt then return end
    Debug.TravelAt = now + Debug.TravelEvery
    local left = goal and string.format(" goal=(%.1f,%.1f,%.1f) left=%.1f", goal.X, goal.Y, goal.Z, FARM.flatDistance(p, goal)) or ""
    local Stat = R.Stat
    local frames = Stat.Frames
    local stats = string.format(" | frames %d avg %.0f ms, capped %d, fallback %d, steered %d, wrote %.1f studs", frames, frames > 0 and Stat.Time / frames * 1000 or 0, Stat.Capped, Stat.Fallback, Stat.Steered, Stat.Wrote)
    R.Stat = {Frames = 0, Time = 0, Capped = 0, Fallback = 0, Steered = 0, Wrote = 0}
    FARM.debugNote(string.format("moving %-9s spd=%.1f target=%.1f limit=%.1f trim=%.2f memory=%s pos=(%.1f,%.1f,%.1f)%s%s", tostring(phase), speed, target, R.SprintSpeed, R.SpeedTrim, tostring(R.BodyAt ~= nil), p.X, p.Y, p.Z, left, stats))
end

function FARM.debugLobby(now)
    local Debug = FARM.Debug
    if not Debug.Enabled then return end
    local L = FARM.LOBBY
    local status = FARM.status or ""
    if L.phase ~= Debug.LobbyPhase or (status ~= Debug.LobbyStatus and not status:find("^Timeout")) then
        Debug.LobbyPhase, Debug.LobbyStatus = L.phase, status
        FARM.debugNote(string.format("lobby %-9s node=%s | %s", tostring(L.phase), tostring(L.atNode), status))
    end
    FARM.debugTravel(now, "lobby " .. tostring(L.phase), nil)
end

function FARM.noteFall(real, good, phase)
    local Debug = FARM.Debug
    local now = tick()
    if now < (Debug.FallAt or 0) then return end
    Debug.FallAt = now + 1
    FARM.debugNote(string.format("falling caught (%s): dropped to (%.1f, %.1f, %.1f), put back at (%.1f, %.1f, %.1f)", tostring(phase), real.X, real.Y, real.Z, good.X, good.Y, good.Z))
end

function FARM.flatDistance(from, to)
    return Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude
end

function FARM.runSprintSpeed(now)
    local R = FARM.RUN
    if now < R.SprintReadAt then return R.SprintSpeed end
    R.SprintReadAt = now + R.SprintReadEvery
    local ok, value = pcall(function()
        return LocalPlayer:GetAttribute("KM_MAX_PLAYER_SPEED")
    end)
    R.SprintSpeed = (ok and type(value) == "number" and value > 0) and value or R.SprintDefault
    return R.SprintSpeed
end

function FARM.stepLength(now)
    local R = FARM.RUN
    local trim = (FARM.memoryMove() and R.BodyAt) and 1 or R.SpeedTrim
    return FARM.travelSpeed(now) * R.FrameTime * trim
end

function FARM.frameThreats(root, now)
    local R = FARM.RUN
    if R.ThreatFrame ~= now then
        R.ThreatFrame = now
        R.ThreatList = FARM.runCoverThreats(root)
    end
    return R.ThreatList
end

function FARM.runBlotHandSpots(now)
    local R = FARM.RUN
    if R.HandSpots and now < (R.HandSpotsAt or 0) then return R.HandSpots end
    R.HandSpotsAt = now + R.BLOT_HAND_RECHECK
    local Spots = {}
    R.HandSpots = Spots
    local map = UI.map()
    if not map or not UI.roster().Names.BlottMonster then return Spots end
    local Target = R.phase == "research" and R.research and R.research.kind == "blot" and R.research.part or nil
    for index = 1, R.RESEARCH_BLOT_ZONES do
        local zone = map:FindFirstChild("BlotHandZone_" .. index)
        if zone and zone ~= Target then
            for _, child in ipairs(zone:GetChildren()) do
                if child.ClassName == "Model" and child.Name:sub(1, 8) == "BlotHand" and R.HandUp[tostring(child:GetAttribute("HandState"))] ~= false then
                    pcall(function()
                        local cf, size = zone.CFrame, zone.Size
                        table.insert(Spots, {CFrame = cf, HalfX = size.X / 2, HalfZ = size.Z / 2})
                    end)
                    break
                end
            end
        end
    end
    return Spots
end

function FARM.runHandThreat(Spot, p)
    local R = FARM.RUN
    local cf = Spot.CFrame
    local offset = FARM.objectSpace(cf, p)
    local x, z = offset.X, offset.Z
    local gapX, gapZ = Spot.HalfX - math.abs(x), Spot.HalfZ - math.abs(z)
    local near
    if gapX > 0 and gapZ > 0 then
        local out = gapX < gapZ and cf.RightVector * (x >= 0 and 1 or -1) or cf.LookVector * (z >= 0 and -1 or 1)
        near = p - out * 0.05
    else
        near = cf.Position + cf.RightVector * math.clamp(x, -Spot.HalfX, Spot.HalfX) - cf.LookVector * math.clamp(z, -Spot.HalfZ, Spot.HalfZ)
    end
    return {Position = Vector3.new(near.X, p.Y, near.Z), Kill = R.BLOT_HAND_MARGIN, Name = "BlotHand"}
end

function FARM.runSteer(root, direction, now, goal)
    local R = FARM.RUN
    local p = root.Position
    local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
    local Best, bestDistance
    local pushX, pushZ = 0, 0
    local Threats = FARM.frameThreats(root, now)
    local Spots = FARM.runBlotHandSpots(now)
    local Hazards = FARM.runHazards(now)
    if #Spots > 0 or #Hazards > 0 then
        Threats = table.clone(Threats)
        local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
        for _, Spot in ipairs(Spots) do
            local inside = goal and FARM.flatDistance(goal, FARM.runHandThreat(Spot, goal).Position) <= R.BLOT_HAND_MARGIN + aura
            if not inside then table.insert(Threats, FARM.runHandThreat(Spot, p)) end
        end
        local Inside = {}
        for _, Hazard in ipairs(Hazards) do
            if Hazard.Puddle and goal and FARM.flatDistance(goal, Hazard.position) <= Hazard.range + aura then Inside[Hazard.Puddle] = true end
        end
        local final = goal and FARM.flatDistance(p, goal) < R.PuddleFinal
        for _, Hazard in ipairs(Hazards) do
            if not (Inside[Hazard.Puddle or false] or goal and FARM.flatDistance(goal, Hazard.position) <= Hazard.range + aura) then
                local kill = Hazard.range
                if Hazard.Puddle and final then
                    kill = FARM.runPassDistance(p, goal, Hazard.position) <= Hazard.range and math.max(Hazard.range - aura, 0.1) or nil
                end
                if kill then table.insert(Threats, {Position = Hazard.position, Kill = kill, Name = "Hazard"}) end
            end
        end
    end
    for _, Threat in ipairs(Threats) do
        local dx, dz = p.X - Threat.Position.X, p.Z - Threat.Position.Z
        local distance = math.sqrt(dx * dx + dz * dz)
        local keep = Threat.Kill + aura
        if distance > 0.01 and distance < keep + R.AvoidRange + R.SteerLook then
            local ahead = -(dx * direction.X + dz * direction.Z)
            local lateral = math.abs(dx * direction.Z - dz * direction.X)
            local blocking = distance < keep or (ahead > 0 and (distance < keep + R.AvoidRange or lateral < keep + 1))
            if blocking and (not bestDistance or distance < bestDistance) then
                Best, bestDistance = {Name = Threat.Name, X = dx / distance, Z = dz / distance, Keep = keep}, distance
            end
            if distance < keep then
                pushX += dx / distance * R.SteerPush
                pushZ += dz / distance * R.SteerPush
            end
        end
    end
    if not Best then
        if R.SteerSide and now - (R.SteerAt or 0) > R.SteerHold then R.SteerSide = nil end
        return direction
    end
    R.SteerAt = now
    R.Stat.Steered = R.Stat.Steered + 1
    local lateralX, lateralZ = direction.Z, -direction.X
    if not R.SteerSide then R.SteerSide = Best.X * lateralX + Best.Z * lateralZ >= 0 and 1 or -1 end
    local wantX, wantZ = direction.X + lateralX * R.SteerSide * R.SteerLean, direction.Z + lateralZ * R.SteerSide * R.SteerLean
    local sideX, sideZ = -Best.Z, Best.X
    if sideX * wantX + sideZ * wantZ < 0 then sideX, sideZ = -sideX, -sideZ end
    local drift = bestDistance < Best.Keep and 0 or R.SteerDrift
    local weight = math.clamp((Best.Keep + R.AvoidRange + R.SteerLook - bestDistance) / R.SteerLook, 0, 1)
    local x = (sideX + Best.X * drift) * weight + direction.X * (1 - weight) + pushX
    local z = (sideZ + Best.Z * drift) * weight + direction.Z * (1 - weight) + pushZ
    if x * x + z * z < 0.0001 then return Vector3.new(sideX, 0, sideZ) end
    return Vector3.new(x, 0, z).Unit
end

function FARM.runDangerous(monster, name)
    name = name or monster.Name
    local info = MONSTER_INFO[name]
    return FARM.RUN.DangerTwisted[name] == true or (info ~= nil and info.rarity == "Lethal")
end

function FARM.partShape(Item)
    local R = FARM.RUN
    if Item.ClassName ~= "Part" then return nil end
    if R.ShapeBroken or not VantaUI.MemoryAccess() then return nil end
    local ok, value = pcall(memory_read, "byte", tonumber(Item.Address) + R.ShapeOffset)
    if not ok or type(value) ~= "number" then return nil end
    if value > 4 then
        R.ShapeBroken = true
        FARM.debugNote(string.format("part shape offset 0x%X read %d, shape checks off", R.ShapeOffset, value))
        return nil
    end
    return value
end

function FARM.coverEntry(Item)
    local shape = FARM.partShape(Item)
    if shape and shape ~= FARM.RUN.ShapeBlock then return nil end
    local Entry = FARM.coverEntryData(Item.CFrame, Item.Size, shape, Item.Name)
    if Entry then Entry.Part = Item end
    return Entry
end

function FARM.coverEntryData(cf, size, shape, name)
    local R = FARM.RUN
    if shape and shape ~= R.ShapeBlock then return nil end
    local smallest = R.CoverMargin * 2
    if size.X < smallest or size.Y < smallest or size.Z < smallest then return nil end
    local largest = R.CoverMaxSize
    if not (size.X <= largest and size.Y <= largest and size.Z <= largest) then
        if not R.CoverHugeNoted then
            R.CoverHugeNoted = true
            FARM.debugNote(string.format("cover skipped an oversized part %s (%.0f, %.0f, %.0f)", tostring(name), size.X, size.Y, size.Z))
            FARM.trace(string.format("cover skipped an oversized part %s (%.0f, %.0f, %.0f)", tostring(name), size.X, size.Y, size.Z), true)
        end
        return nil
    end
    local origin = cf.Position
    local far = R.CoverMaxDistance
    if not (math.abs(origin.X) <= far and math.abs(origin.Y) <= far and math.abs(origin.Z) <= far) then return nil end
    local axisX = cf.RightVector
    local axisY = cf.UpVector
    local axisZ = -cf.LookVector
    if math.max(math.abs(axisX.Y), math.abs(axisY.Y), math.abs(axisZ.Y)) < R.CoverUpright then return nil end
    return {
        Ox = origin.X, Oy = origin.Y, Oz = origin.Z,
        Xx = axisX.X, Xy = axisX.Y, Xz = axisX.Z,
        Yx = axisY.X, Yy = axisY.Y, Yz = axisY.Z,
        Zx = axisZ.X, Zy = axisZ.Y, Zz = axisZ.Z,
        Hx = size.X / 2, Hy = size.Y / 2, Hz = size.Z / 2,
        Radius = size.Magnitude / 2,
    }
end

FARM.BREAKERS = {TwistedDessa = true, TwistedDioda = true}
FARM.NOT_MONSTERS = {LethalSoundAnchor = true, DessaThrowRing = true, DessaThrowRingFill = true, BobetteSound = true}

-- Monsters also holds attack/sound helpers (Dessa rings, Experimental Bobette's BobetteSound...): not twisteds
function FARM.notMonster(name)
    name = tostring(name)
    return FARM.NOT_MONSTERS[name] == true or (name ~= "BobetteMonster" and name:sub(1, 7) == "Bobette")
end

function FARM.monsterList(folder)
    local List = {}
    for _, Child in ipairs(folder and folder:GetChildren() or {}) do
        if not FARM.notMonster(Child.Name) then List[#List + 1] = Child end
    end
    return List
end

function FARM.breakerPresent()
    local R = FARM.RUN
    local now = tick()
    if R.BreakerAt and now - R.BreakerAt < 1 then return R.Breaker end
    R.BreakerAt = now
    local Room = UI.map()
    local Monsters = Room and Room:FindFirstChild("Monsters")
    local found = false
    for name in pairs(FARM.BREAKERS) do
        if Monsters and Monsters:FindFirstChild(name) then found = true end
    end
    R.Breaker = found
    return found
end

function FARM.coverMapRooted(Entry)
    if Entry.MapRooted ~= nil then return Entry.MapRooted end
    local rooted = false
    pcall(function()
        local Parent = not Entry.Part and Entry.Root and Entry.Root.Parent
        rooted = Parent ~= nil and Parent.Name == "CurrentRoom"
    end)
    Entry.MapRooted = rooted
    return rooted
end

FARM.LIVE_CHECK = {Ready = nil, Base = 0, Span = 0x20000000}

function FARM.vtableOk(value)
    local L = FARM.LIVE_CHECK
    return type(value) == "number" and value >= L.Base and value < L.Base + L.Span
end

function FARM.liveCheckReady()
    local L = FARM.LIVE_CHECK
    if L.Ready ~= nil then return L.Ready end
    if not VantaUI.MemoryAccess() then return false end
    L.Ready = false
    pcall(function()
        L.Base = getbase()
        local header = memory_read("int", L.Base + 0x3C)
        local size = memory_read("int", L.Base + header + 0x50)
        if type(size) == "number" and size > 0 then L.Span = size end
        local okA, a = pcall(memory_read, "uintptr_t", tonumber(workspace.Address))
        local okB, b = pcall(memory_read, "uintptr_t", tonumber(game.Address))
        L.Ready = okA and okB and FARM.vtableOk(a) and FARM.vtableOk(b)
    end)
    FARM.debugNote(L.Ready and "instance live check on (vtable reads)" or "instance live check off (vtable reads did not look right)")
    return L.Ready
end

function FARM.instanceLive(Holder, field)
    local Node = Holder[field]
    if not Node then return false end
    if not FARM.liveCheckReady() then return true end
    local key, refKey, addressKey = field .. "Vt", field .. "Ref", field .. "Addr"
    local address = Holder[addressKey]
    if not rawequal(Holder[refKey], Node) or not address then
        local okAddress, read = pcall(function() return tonumber(Node.Address) end)
        if not okAddress or not read or read == 0 then return false end
        address = read
        Holder[refKey], Holder[addressKey], Holder[key] = Node, address, nil
    end
    local ok, value = pcall(memory_read, "uintptr_t", address)
    if not ok or not FARM.vtableOk(value) then return false end
    if Holder[key] == nil then Holder[key] = value end
    return Holder[key] == value
end

function FARM.coverLive(Entry)
    if Entry.Dead then return false end
    if Entry.Part and not FARM.instanceLive(Entry, "Part") then return false end
    if Entry.Root and not FARM.instanceLive(Entry, "Root") then return false end
    return true
end

function FARM.coverKill(Entry)
    Entry.Dead = true
    Entry.Part, Entry.Root, Entry.ColliderPath = nil, nil, nil
end

function FARM.coverCollider(Entry)
    if FARM.coverMapRooted(Entry) then return nil end
    if not FARM.coverLive(Entry) then return nil end
    local now = tick()
    if Entry.ColliderAt and now < Entry.ColliderAt then return Entry.ColliderPath end
    local S = FARM.COVER_SCAN
    if now >= S.BudgetAt then S.BudgetAt, S.BudgetLeft = now + 1, S.Budget end
    if S.BudgetLeft <= 0 then return nil end
    S.BudgetLeft = S.BudgetLeft - 1
    Entry.ColliderAt = now + S.ColliderRetry
    local path
    pcall(function()
        local Root = Entry.Root
        local rootAddress = Root.Address
        local best, gap
        for _, Part in ipairs(Root:GetDescendants()) do
            local class = Part.ClassName
            if class == "Part" or class == "MeshPart" or class == "UnionOperation" then
                local position = Part.Position
                local d = math.abs(position.X - Entry.Ox) + math.abs(position.Y - Entry.Oy) + math.abs(position.Z - Entry.Oz)
                if d < FARM.COVER_SCAN.ColliderMatch and (not gap or d < gap) then best, gap = Part, d end
            end
        end
        if not best then return end
        local names, node = {}, best
        for _ = 1, 8 do
            if not node or node.Address == rootAddress then break end
            table.insert(names, 1, node.Name)
            node = node.Parent
        end
        if node and node.Address == rootAddress and #names > 0 then path = names end
    end)
    if path then Entry.ColliderAt = math.huge end
    Entry.ColliderPath = path
    return path
end

function FARM.coverColliderFind(Entry)
    local Node = Entry.Root
    for _, name in ipairs(Entry.ColliderPath) do
        Node = Node and Node:FindFirstChild(name)
    end
    return Node
end

function FARM.coverAlive(Entry, deep)
    if Entry and Entry.Dead then return false end
    if not Entry or not (FARM.breakerPresent() or FARM.lethalBreakerPresent()) then return true end
    local now = tick()
    local resolve = deep and Entry.Root and not Entry.Part and not Entry.ColliderPath and now >= (Entry.ColliderAt or 0)
    if not resolve and Entry.AliveAt and now - Entry.AliveAt < 0.5 then return Entry.Alive end
    Entry.AliveAt = now
    local alive = true
    local path = Entry.ColliderPath or (resolve and FARM.coverCollider(Entry))
    if not FARM.coverLive(Entry) then
        alive = false
    elseif Entry.Part then
        local Part = Entry.Part
        local ok, parent, collide = pcall(function() return Part.Parent, Part.CanCollide end)
        alive = ok and parent ~= nil and collide ~= false
    elseif path and Entry.Root then
        local ok, collide = pcall(function()
            local Part = Entry.Root.Parent and FARM.coverColliderFind(Entry)
            if not Part then return false end
            return Part.CanCollide
        end)
        alive = ok and collide ~= false
    elseif Entry.Root then
        local ok, kids = pcall(function() return Entry.Root.Parent and #Entry.Root:GetChildren() end)
        alive = ok and type(kids) == "number" and (not Entry.RootKids or kids >= Entry.RootKids)
    end
    if not alive and Entry.Alive ~= false then
        FARM.debugNote(string.format("cover prop broke at (%.1f, %.1f, %.1f), not hiding there", Entry.Ox, Entry.Oy, Entry.Oz))
    end
    if not alive then FARM.coverKill(Entry) end
    Entry.Alive = alive
    return alive
end

FARM.PROP_SAFE_LETHALS = {DyleMonster = true}

function FARM.lethalBreakerPresent()
    local R = FARM.RUN
    if not SETTINGS.farmSafeCover then return false end
    local now = tick()
    if R.LethalCoverAt and now - R.LethalCoverAt < 1 then return R.LethalCover end
    R.LethalCoverAt = now
    local Room = UI.map()
    local Monsters = Room and Room:FindFirstChild("Monsters")
    local found = false
    for _, Monster in ipairs(FARM.monsterList(Monsters)) do
        local info = MONSTER_INFO[Monster.Name]
        if not FARM.PROP_SAFE_LETHALS[Monster.Name] and (FARM.BREAKERS[Monster.Name] or (not FARM.IGNORED_TWISTEDS[Monster.Name] and info ~= nil and info.rarity == "Lethal")) then found = true break end
    end
    if found ~= R.LethalCover then FARM.debugNote(found and "lethal twisted on the floor, hiding only in walls (no FreeArea props)" or "no prop-breaking lethal on the floor, props allowed again") end
    R.LethalCover = found
    return found
end

FARM.PROP_FLEE = {Near = 22, Targeted = 36, Every = 0.2}

function FARM.propBreakerNear(p)
    local R, F = FARM.RUN, FARM.PROP_FLEE
    local Room = UI.map()
    local Monsters = Room and Room:FindFirstChild("Monsters")
    if not Monsters then return nil end
    local best
    for _, Monster in ipairs(FARM.monsterList(Monsters)) do
        local info = MONSTER_INFO[Monster.Name]
        if not FARM.PROP_SAFE_LETHALS[Monster.Name] and (FARM.BREAKERS[Monster.Name] or (not FARM.IGNORED_TWISTEDS[Monster.Name] and info ~= nil and info.rarity == "Lethal")) then
            local T = FARM.twisted(Monster)
            local ok, position = pcall(function() return T.Part.Position end)
            if ok and position then
                local kill = R.KillRadius[Monster.Name] or R.KillDefault
                local targeting = FARM.twistedTarget(T) == LocalPlayer.Name
                local distance = FARM.flatDistance(p, position)
                if distance < kill + (targeting and F.Targeted or F.Near) and (not best or distance < best.Distance) then
                    best = {Position = position, Distance = distance, Targeting = targeting, Label = FARM.twistedLabel(Monster.Name)}
                end
            end
        elseif Monster.Name == FARM.SNOWBALL.Monster and FARM.runSawYou(Monster) then
            -- she only throws (and smashes the prop you hide behind) while she sees you, from up to Range studs
            local T = FARM.twisted(Monster)
            local ok, position = pcall(function() return T.Part.Position end)
            if ok and position then
                local distance = FARM.flatDistance(p, position)
                if distance <= FARM.SNOWBALL.Range and (not best or distance < best.Distance) then
                    best = {Position = position, Distance = distance, Targeting = true, Label = FARM.twistedLabel(Monster.Name)}
                end
            end
        end
    end
    return best
end

FARM.SAFE_PROPS = {"IchorVat", "Group_FermentationTank", "FermentationTank", "TVCart", "Group_AssemblyConveyor"}

function FARM.safePropName(name)
    for _, prefix in ipairs(FARM.SAFE_PROPS) do
        if name:sub(1, #prefix) == prefix then return true end
    end
    return false
end

function FARM.coverSafeInside(Model, Entry)
    local Cache = FARM.RUN.SafeMeshes
    if not Cache or Cache.Room ~= Model.Parent then
        Cache = {Room = Model.Parent}
        FARM.RUN.SafeMeshes = Cache
    end
    local Meshes = Cache[Model]
    if not Meshes then
        Meshes = {}
        for _, Part in ipairs(Model:GetDescendants()) do
            if Part:IsA("BasePart") and FARM.safePropName(Part.Name) then table.insert(Meshes, Part.Position) end
        end
        Cache[Model] = Meshes
    end
    local reach = math.max(Entry.Hx or 0, Entry.Hz or 0) + 1
    for _, position in ipairs(Meshes) do
        if math.abs(position.Y - Entry.Oy) < (Entry.Hy or 0) + 2 and (position.X - Entry.Ox) ^ 2 + (position.Z - Entry.Oz) ^ 2 <= reach * reach then return true end
    end
    return false
end

function FARM.coverSafeProp(Entry)
    if Entry.SafeProp ~= nil then return Entry.SafeProp end
    local safe = false
    pcall(function()
        local Node = Entry.Part or Entry.Root
        local Model
        for _ = 1, 10 do
            if not Node then break end
            local name = Node.Name
            if name == "Breakables" or name == "Breakable_Walls" then
                safe = false
                return
            end
            if name == "FreeArea" or name == "CurrentRoom" or name == "Workspace" then break end
            if not safe and FARM.safePropName(name) then safe = true end
            Model = Node
            Node = Node.Parent
        end
        if not safe and Model and Model.Parent and Model.Parent.Name == "FreeArea" and Entry.Ox then
            safe = FARM.coverSafeInside(Model, Entry)
        end
    end)
    Entry.SafeProp = safe
    return safe
end

function FARM.coverBreakable(Entry)
    if Entry.Breakable ~= nil then return Entry.Breakable end
    local breakable = false
    pcall(function()
        local Node = Entry.Part or Entry.Root
        for _ = 1, 10 do
            if not Node then break end
            local name = Node.Name
            if name == "FreeArea" or name == "Breakable_Walls" then breakable = not FARM.coverSafeProp(Entry) break end
            if name == "CurrentRoom" or name == "Workspace" then break end
            Node = Node.Parent
        end
    end)
    Entry.Breakable = breakable
    return breakable
end

function FARM.coverEdge(Entry)
    if Entry.Edge ~= nil then return Entry.Edge end
    local edge = false
    pcall(function()
        local Part = Entry.Part
        local Model = Part and Part.Parent
        edge = Part ~= nil and Part.Name == "NoClip_Collider" and Model ~= nil and Model.Name == "Wall" and Model.Parent ~= nil and Model.Parent.Name == "Walls"
    end)
    if not edge and FARM.coverSafeProp(Entry) then edge = true end
    Entry.Edge = edge
    return edge
end

function FARM.coverUsable(Entry)
    if Entry and FARM.RUN.CoverLedgeOnly and not Entry.Ledge then return false, "ledge" end
    if Entry and FARM.RUN.CoverEdgeOnly and Entry.Edge == false then return false, "edge" end
    if Entry and FARM.coverMapRooted(Entry) and (FARM.breakerPresent() or FARM.lethalBreakerPresent()) then return false, "unverified" end
    if not FARM.coverAlive(Entry, true) then return false, "broke" end
    if Entry and FARM.RUN.CoverEdgeOnly and not FARM.coverEdge(Entry) then return false, "edge" end
    if Entry and FARM.coverInLane(Entry) then return false, "lane" end
    if Entry and not FARM.RUN.CoverAllowProps and FARM.lethalBreakerPresent() and FARM.coverBreakable(Entry) then return false, "prop" end
    return true
end

FARM.COVER_SCAN = {Batch = 15, Index = 1, LaneMargin = 2, LaneReach = 3, ColliderMatch = 0.6, ColliderRetry = 10, Budget = 4, BudgetLeft = 4, BudgetAt = 0}

function FARM.coverInLane(Entry)
    if not FARM.coverBreakable(Entry) then return false end
    local Lane = FARM.dessaLane(tick())
    if not Lane then return false end
    local S = FARM.COVER_SCAN
    local x, z = FARM.dessaLaneOffset(Lane, Vector3.new(Entry.Ox, 0, Entry.Oz))
    local half = math.max(Entry.Hx or 0, Entry.Hz or 0)
    local inside = math.abs(x) <= Lane.Width / 2 + half + S.LaneMargin and math.abs(z) <= Lane.Length / 2 + half + S.LaneReach
    if inside and Entry.LaneNoted ~= Lane then
        Entry.LaneNoted = Lane
        FARM.debugNote(string.format("cover prop at (%.1f, %.1f, %.1f) is in Dessa's lunge lane, treating it as broken", Entry.Ox, Entry.Oy, Entry.Oz))
    end
    return inside
end

function FARM.coverBreakScan()
    local R, S = FARM.RUN, FARM.COVER_SCAN
    local Parts = R.CoverParts
    if not Parts or #Parts == 0 then return end
    if not (FARM.breakerPresent() or FARM.lethalBreakerPresent()) then return end
    for _ = 1, math.min(S.Batch, #Parts) do
        if S.Index > #Parts then S.Index = 1 end
        FARM.coverAlive(Parts[S.Index])
        S.Index = S.Index + 1
    end
end

function FARM.coverIndex(Entry)
    local R = FARM.RUN
    local cell = R.CoverCell
    local reach = math.sqrt(Entry.Hx * Entry.Hx + Entry.Hz * Entry.Hz + Entry.Hy * Entry.Hy)
    for cx = math.floor((Entry.Ox - reach) / cell), math.floor((Entry.Ox + reach) / cell) do
        for cz = math.floor((Entry.Oz - reach) / cell), math.floor((Entry.Oz + reach) / cell) do
            local key = cx .. ":" .. cz
            local List = R.CoverCells[key]
            if not List then
                List = {}
                R.CoverCells[key] = List
            end
            table.insert(List, Entry)
        end
    end
end

function FARM.coverCount(Room)
    local R = FARM.RUN
    local count = 0
    for _, Child in ipairs(Room:GetChildren()) do
        if not R.CoverSkip[Child.Name] then count += #Child:GetChildren() + 1 end
    end
    return count
end

function FARM.coverReset()
    local R = FARM.RUN
    R.CoverParts = {}
    R.CoverCells = {}
    R.LeadCells = {}
    R.CoverLevels = {}
    R.CoverFamilies = {}
    R.CoverHeights = nil
    R.CoverPreloaded = nil
    R.CoverQueue = {}
    R.CoverIndex = 1
    R.CoverFilled = true
    R.CoverBuiltCount = R.CoverCount
    R.CoverBakeMissed = 0
    R.CoverBakeMatched = 0
    R.CoverBakeUnknown = 0
    R.CoverBakeRoom = nil
    R.CoverBakeLevels = {}
end

function FARM.coverQueueLive(Root)
    local Queue = FARM.RUN.CoverQueue
    if Root.ClassName == "Part" then table.insert(Queue, Root) end
    for _, Descendant in ipairs(Root:GetDescendants()) do
        table.insert(Queue, Descendant)
    end
end

function FARM.coverFill(Room)
    local R = FARM.RUN
    FARM.coverReset()
    for _, Child in ipairs(Room:GetChildren()) do
        if not R.CoverSkip[Child.Name] then table.insert(R.CoverQueue, {Task = true, Live = Child}) end
    end
end

FARM.Mapping = {}

function FARM.coverBake(name)
    local R = FARM.RUN
    local Cache = R.CoverBakeCache
    if Cache and Cache.Name == name then return Cache.Data or nil end
    if not FARM.mappingUsable() then
        R.CoverBakeCache = {Name = name, Data = false}
        local version = FARM.mappingVersion()
        FARM.debugNote(version and string.format("pre-mapped rooms are version %d, this script needs %d or newer, mapping %s live", version, R.CoverMappingMinVersion, tostring(name)) or "no pre-mapped rooms downloaded, mapping " .. tostring(name) .. " live")
        return nil
    end
    local path = R.CoverMappingFolder .. "/" .. tostring(name) .. ".json"
    local started = os.clock()
    local ok, Data = pcall(function()
        if not isfile(path) then return nil end
        return HttpService:JSONDecode(readfile(path))
    end)
    Data = ok and type(Data) == "table" and type(Data.Static) == "table" and Data or false
    R.CoverBakeCache = {Name = name, Data = Data}
    FARM.debugNote(Data and string.format("pre-mapped room %s loaded in %.0f ms", tostring(name), (os.clock() - started) * 1000) or "no pre-mapped file for " .. tostring(name))
    return Data or nil
end

function FARM.mappingVersion()
    local Mapping = FARM.Mapping
    if Mapping.Version == nil then
        local ok, text = pcall(function()
            local path = FARM.RUN.CoverMappingFolder .. "/version.txt"
            return isfile(path) and readfile(path) or nil
        end)
        Mapping.Version = ok and tonumber(text) or false
    end
    return Mapping.Version or nil
end

function FARM.mappingUsable()
    local version = FARM.mappingVersion()
    return version ~= nil and version >= FARM.RUN.CoverMappingMinVersion
end

function FARM.mappingEnsure()
    local R = FARM.RUN
    local Mapping = FARM.Mapping
    if not SETTINGS.farmUseMappings or Mapping.Busy or FARM.mappingUsable() then return end
    local now = tick()
    if now < (Mapping.RetryAt or 0) then return end
    Mapping.RetryAt = now + R.CoverMappingRetry
    FARM.mappingDownload(true)
end

function FARM.mappingStatus(text)
    local Label = FARM.Mapping.Label
    if Label then pcall(Label.SetText, Label, text) end
end

function FARM.mappingShowVersion()
    local version = FARM.mappingVersion()
    local minimum = FARM.RUN.CoverMappingMinVersion
    if not version then
        FARM.mappingStatus("Version: none")
    elseif version < minimum then
        FARM.mappingStatus(string.format("Version: %d (needs %d, updating)", version, minimum))
    else
        FARM.mappingStatus("Version: " .. version)
    end
end

function FARM.mappingSplit(text, minimum)
    local R = FARM.RUN
    local head = text:sub(1, 300)
    local format = tonumber(head:match('"Format"%s*:%s*(%d+)'))
    local version = tonumber(head:match('"Version"%s*:%s*(%d+)'))
    if format ~= R.CoverMappingFormat or not version then return nil, "unknown file format" end
    if minimum and version < minimum then return nil, string.format("version %d is older than %d", version, minimum) end
    local stop = text:find("\n  }\n}%s*$")
    if not stop then return nil, "file is cut off" end
    local Rooms = {}
    local at = 1
    while true do
        local first, last, name = text:find('\n    "([%w_]+)": {', at)
        if not first or first > stop then break end
        table.insert(Rooms, {Name = name, First = first, Start = last})
        at = last
    end
    if #Rooms == 0 then return nil, "no rooms in the file" end
    UI.folder(R.CoverMappingFolder)
    local Saved = {}
    for i, Room in ipairs(Rooms) do
        local finish = (Rooms[i + 1] and Rooms[i + 1].First or stop) - 1
        while finish > Room.Start do
            local char = text:sub(finish, finish)
            if char == "," or char == " " or char == "\n" or char == "\r" then finish -= 1 else break end
        end
        writefile(R.CoverMappingFolder .. "/" .. Room.Name .. ".json", text:sub(Room.Start, finish))
        Saved[Room.Name .. ".json"] = true
        FARM.mappingStatus(string.format("Saving rooms %d/%d", i, #Rooms))
        if coroutine.isyieldable() then task.wait() end
    end
    pcall(function()
        for _, path in ipairs(listfiles(R.CoverMappingFolder)) do
            local file = path:match("([^/\\]+)$")
            if file and file:match("%.json$") and not Saved[file] then delfile(path) end
        end
    end)
    writefile(R.CoverMappingFolder .. "/version.txt", tostring(version))
    FARM.Mapping.Version = version
    return version, #Rooms
end

function FARM.mappingDownload(auto)
    local R = FARM.RUN
    local Mapping = FARM.Mapping
    if Mapping.Busy then return end
    Mapping.Busy = true
    task.spawn(function()
        FARM.mappingStatus("Downloading from GitHub...")
        local minimum = auto and R.CoverMappingMinVersion or nil
        local ok, body = pcall(httpget, R.CoverMappingUrl .. "?v=" .. tostring(UI.clock()))
        local source = "GitHub"
        local version, result
        if ok and type(body) == "string" and #body > 0 then
            version, result = FARM.mappingSplit(body, minimum)
        end
        if not version then
            FARM.debugNote("pre-mapped rooms: GitHub download failed (" .. tostring(result or body) .. ")")
            local okLocal, Bundle = pcall(function()
                return isfile(R.CoverMappingBundle) and readfile(R.CoverMappingBundle) or nil
            end)
            if okLocal and type(Bundle) == "string" then
                source = R.CoverMappingBundle
                version, result = FARM.mappingSplit(Bundle, minimum)
            end
        end
        Mapping.Busy = false
        if version then
            R.CoverBakeCache = nil
            R.CoverMap = nil
            FARM.debugNote(string.format("pre-mapped rooms version %d saved from %s: %d rooms", version, source, result))
            FARM.mappingShowVersion()
            if not auto then VantaUI:Notify("Pre-mapped rooms", string.format("Version %d, %d rooms", version, result), 4) end
        else
            if FARM.mappingVersion() then FARM.mappingShowVersion() else FARM.mappingStatus("Download failed") end
            if not FARM.mappingUsable() then FARM.debugNote(string.format("pre-mapped rooms still below version %d, retrying in %d s", R.CoverMappingMinVersion, R.CoverMappingRetry)) end
            if not auto then VantaUI:Notify("Pre-mapped rooms", "Download failed: " .. tostring(result or "no response"), 5) end
        end
    end)
end

function FARM.coverBakeNodes(Root, path)
    local Found = {Root}
    for name in string.gmatch(path, "[^/]+") do
        local Next = {}
        for _, Node in ipairs(Found) do
            for _, Child in ipairs(Node:GetChildren()) do
                if Child.Name == name then table.insert(Next, Child) end
            end
        end
        Found = Next
    end
    local Nodes = {}
    for _, Node in ipairs(Found) do
        local ok, size = pcall(function()
            return Node.Size
        end)
        if ok and size then table.insert(Nodes, {Part = Node, Size = size}) end
    end
    return Nodes
end

function FARM.coverBakeFits(Node, Key)
    local Size = type(Key) == "table" and Key.Size
    if type(Size) ~= "table" then return false end
    return math.abs(Node.Size.X - Size[1]) < 0.05 and math.abs(Node.Size.Y - Size[2]) < 0.05 and math.abs(Node.Size.Z - Size[3]) < 0.05
end

function FARM.coverBakeKey(Root, Key)
    if type(Key) ~= "table" then return nil end
    for _, Node in ipairs(FARM.coverBakeNodes(Root, tostring(Key.Path))) do
        if FARM.coverBakeFits(Node, Key) then return Node.Part end
    end
    return nil
end

function FARM.coverBakeMatch(Prop)
    local R = FARM.RUN
    local List = R.CoverBakePool[Prop.Name .. "|" .. #Prop:GetChildren()]
    local Live = {}
    for i, Group in ipairs(List or {}) do
        local Key = Group.Key
        local path = tostring(Key.Path)
        local Match
        if #Group.Entries == 0 and path == "" and Key.Size[1] == 0 then
            Match = true
        else
            Live[path] = Live[path] or FARM.coverBakeNodes(Prop, path)
            for _, Node in ipairs(Live[path]) do
                if FARM.coverBakeFits(Node, Key) then
                    Match = Node.Part
                    break
                end
            end
        end
        if Match then
            table.remove(List, i)
            R.CoverBakeMatched += 1
            if #Group.Entries > 0 then FARM.coverBakeGroup({Group = Group, Root = Prop, Key = Match}) end
            return
        end
    end
    R.CoverBakeUnknown += 1
    FARM.coverQueueLive(Prop)
end

function FARM.coverBakeGroup(Task)
    local R = FARM.RUN
    local Group, Root = Task.Group, Task.Root
    local Key = Task.Key or FARM.coverBakeKey(Root, Group.Key)
    if not Key then
        R.CoverBakeMissed += 1
        FARM.coverQueueLive(Root)
        return
    end
    local kx, ky, kz, a00, a01, a02, a10, a11, a12, a20, a21, a22 = Key.CFrame:GetComponents()
    local Rows = Group.Parts
    local function world(index)
        local Row = Rows[index]
        local x, y, z = Row[1], Row[2], Row[3]
        local b00, b01, b02, b10, b11, b12, b20, b21, b22 = Row[4], Row[5], Row[6], Row[7], Row[8], Row[9], Row[10], Row[11], Row[12]
        local cf = CFrame.new(
            kx + a00 * x + a01 * y + a02 * z,
            ky + a10 * x + a11 * y + a12 * z,
            kz + a20 * x + a21 * y + a22 * z,
            a00 * b00 + a01 * b10 + a02 * b20, a00 * b01 + a01 * b11 + a02 * b21, a00 * b02 + a01 * b12 + a02 * b22,
            a10 * b00 + a11 * b10 + a12 * b20, a10 * b01 + a11 * b11 + a12 * b21, a10 * b02 + a11 * b12 + a12 * b22,
            a20 * b00 + a21 * b10 + a22 * b20, a20 * b01 + a21 * b11 + a22 * b21, a20 * b02 + a21 * b12 + a22 * b22
        )
        return cf, Vector3.new(Row[13], Row[14], Row[15]), Row[16] >= 0 and Row[16] or nil
    end
    local Families, Made = {}, {}
    local okKids, rootKids = pcall(function() return #Root:GetChildren() end)
    local from, to = Task.From or 1, Task.To or #Group.Entries
    for i = from, to do
        local Pair = Group.Entries[i]
        local cf, size, shape = world(Pair[1])
        FARM.leadObstacle(cf, size)
        local Entry = FARM.coverEntryData(cf, size, shape, Root.Name)
        if Entry then
            Entry.Index = i
            Entry.Root = Root
            Entry.RootKids = okKids and rootKids or nil
            Made[i] = Entry
            for _, Level in pairs(R.CoverBakeLevels) do Level.Done[Entry] = true end
            local Visuals = Families[Pair[2]]
            if not Visuals then
                Visuals = {}
                for _, index in ipairs(Group.Families[Pair[2]] or {}) do
                    local visualCf, visualSize, visualShape = world(index)
                    FARM.coverVisualData(visualCf, visualSize, visualShape, Visuals)
                end
                Families[Pair[2]] = Visuals
            end
            Entry.Visuals = Visuals
            table.insert(R.CoverParts, Entry)
            FARM.coverIndex(Entry)
        end
    end
    for _, Row in ipairs(Group.Zones or {}) do
        local Entry, Level = Made[Row[2]], R.CoverBakeLevels[Row[1]]
        if Entry and Level then
            local x, y, z = Row[3], Row[4], Row[5]
            local ax = a00 * Row[6] + a01 * Row[7] + a02 * Row[8]
            local az = a20 * Row[6] + a21 * Row[7] + a22 * Row[8]
            local bx = a00 * Row[9] + a01 * Row[10] + a02 * Row[11]
            local bz = a20 * Row[9] + a21 * Row[10] + a22 * Row[11]
            local lengthA, lengthB = math.sqrt(ax * ax + az * az), math.sqrt(bx * bx + bz * bz)
            local Rects = {}
            for k = 14, #Row - 3, 4 do table.insert(Rects, {Row[k], Row[k + 1], Row[k + 2], Row[k + 3]}) end
            if lengthA > 0 and lengthB > 0 and #Rects > 0 then
                FARM.coverAddZone(Level, {
                    Entry = Entry,
                    X = kx + a00 * x + a01 * y + a02 * z,
                    Z = kz + a20 * x + a21 * y + a22 * z,
                    Ax = ax / lengthA, Az = az / lengthA,
                    Bx = bx / lengthB, Bz = bz / lengthB,
                    Ha = Row[12], Hb = Row[13],
                    Rects = Rects,
                })
            end
        end
    end
end

function FARM.coverBaked(Room)
    local R = FARM.RUN
    if not SETTINGS.farmUseMappings then return false end
    local Bake = FARM.coverBake(Room.Name)
    if not Bake then return false end
    local Key = FARM.coverBakeKey(Room, Bake.Static.Key)
    if not Key then
        FARM.debugNote(string.format("cover bake for %s found no anchor, mapping live", Room.Name))
        return false
    end
    FARM.coverReset()
    local keyY = Key.CFrame.Position.Y
    for i, height in ipairs(Bake.Heights or {}) do
        local Level = {Y = keyY + height, Zones = {}, Cells = {}, Index = 1, Done = {}}
        table.insert(R.CoverLevels, Level)
        R.CoverBakeLevels[i] = Level
    end
    FARM.coverLedges(Bake, Key)
    local count = #Bake.Static.Entries
    for from = 1, count, R.CoverBakeChunk do
        table.insert(R.CoverQueue, {Task = true, Group = Bake.Static, Root = Room, Key = Key, From = from, To = math.min(from + R.CoverBakeChunk - 1, count)})
    end
    local Known = {}
    for _, name in ipairs(Bake.Static.Folders or {}) do Known[name] = true end
    R.CoverBakePool = {}
    for _, Group in ipairs(Bake.Props or {}) do
        local key = tostring(Group.Name) .. "|" .. tostring(Group.Children)
        R.CoverBakePool[key] = R.CoverBakePool[key] or {}
        table.insert(R.CoverBakePool[key], Group)
    end
    local props, folders = 0, 0
    for _, Child in ipairs(Room:GetChildren()) do
        if not R.CoverSkip[Child.Name] then
            if Child.Name == "FreeArea" then
                for _, Prop in ipairs(Child:GetChildren()) do
                    props += 1
                    table.insert(R.CoverQueue, {Task = true, Match = Prop})
                end
            elseif not Known[Child.Name] then
                folders += 1
                table.insert(R.CoverQueue, {Task = true, Live = Child})
            end
        end
    end
    R.CoverBakeRoom = Room.Name
    FARM.debugNote(string.format("cover bake %s: matching %d props, %d new folders mapped live", Room.Name, props, folders))
    return true
end

function FARM.coverLedges(Bake, Key)
    local R = FARM.RUN
    local kx, ky, kz, a00, a01, a02, a10, a11, a12, a20, a21, a22 = Key.CFrame:GetComponents()
    local count = 0
    for _, Row in ipairs(Bake.Ledges or {}) do
        local Level = R.CoverBakeLevels[Row[1]]
        if Level then
            local x, y, z = Row[2], Row[3], Row[4]
            local ax = a00 * Row[5] + a01 * Row[6] + a02 * Row[7]
            local az = a20 * Row[5] + a21 * Row[6] + a22 * Row[7]
            local bx = a00 * Row[8] + a01 * Row[9] + a02 * Row[10]
            local bz = a20 * Row[8] + a21 * Row[9] + a22 * Row[10]
            local lengthA, lengthB = math.sqrt(ax * ax + az * az), math.sqrt(bx * bx + bz * bz)
            local Rects = {}
            for k = 13, #Row - 3, 4 do table.insert(Rects, {Row[k], Row[k + 1], Row[k + 2], Row[k + 3]}) end
            if lengthA > 0 and lengthB > 0 and #Rects > 0 then
                local wx, wy, wz = kx + a00 * x + a01 * y + a02 * z, ky + a10 * x + a11 * y + a12 * z, kz + a20 * x + a21 * y + a22 * z
                local Entry = {Ledge = true, Edge = true, SafeProp = true, Breakable = false, MapRooted = false, Ox = wx, Oy = wy, Oz = wz, Hx = Row[11], Hy = 3, Hz = Row[12]}
                FARM.coverAddZone(Level, {
                    Entry = Entry,
                    X = wx, Z = wz,
                    Ax = ax / lengthA, Az = az / lengthA,
                    Bx = bx / lengthB, Bz = bz / lengthB,
                    Ha = Row[11], Hb = Row[12],
                    Rects = Rects,
                    Ledge = true,
                })
                count += 1
            end
        end
    end
    if count > 0 then FARM.debugNote(string.format("cover bake: %d outside-wall ledge spots loaded", count)) end
end

function FARM.coverUnmapped(Room)
    if not SETTINGS.farmUseMappings or FARM.Mapping.Busy then return false end
    return FARM.coverBake(Room.Name) == nil
end

function FARM.coverBakeReady(Room)
    if not SETTINGS.farmUseMappings then return false end
    local Bake = FARM.coverBake(Room.Name)
    if not Bake then return false end
    local FreeArea = Room:FindFirstChild("FreeArea")
    if not FreeArea or #FreeArea:GetChildren() < #(Bake.Props or {}) * FARM.RUN.CoverBakeLoaded then return false end
    return FARM.coverBakeKey(Room, Bake.Static.Key) ~= nil
end

function FARM.galaCheck(Room, now)
    local R = FARM.RUN
    if R.GalaFloor or now < (R.GalaCheckAt or 0) or now - R.CoverStart > R.GalaWatchTime then return end
    R.GalaCheckAt = now + R.GalaCheckEvery
    local ok, decor = pcall(function()
        return Room:FindFirstChild("HauntedGalaDecor") ~= nil
    end)
    if ok and decor then
        FARM.debugNote(string.format("gala decor appeared %.1f s after the room, switching to normal position writes", now - R.CoverStart))
        FARM.floorNote(Room)
    end
end

function FARM.coverBuild(Room)
    if not FARM.coverBaked(Room) then FARM.coverFill(Room) end
end

function FARM.runCoverCache(Room)
    local R = FARM.RUN
    local key = FARM.runKey(Room)
    if not key then return end
    local now = tick()
    if R.CoverRetryKey ~= key then
        R.CoverRetryKey, R.CoverRetryCount = key, 0
    end
    if R.CoverMap == key and R.CoverFilled and not R.CoverQueue and #R.CoverParts < R.CoverMinParts and now >= (R.CoverRetryAt or 0) and R.CoverRetryCount < R.CoverRetryMax then
        R.CoverRetryAt = now + R.CoverRetryEvery
        R.CoverRetryCount += 1
        if R.CoverRetryCount >= R.CoverRetryMax then
            FARM.debugNote(string.format("cover mapping of %s found only %d parts, remapping one last time (try %d), then leaving it", tostring(Room.Name), #R.CoverParts, R.CoverRetryCount))
        end
        R.CoverMap = nil
    end
    if R.CoverMap ~= key then
        R.CoverMap = key
        R.CoverParts = {}
        R.CoverCells = {}
        R.LeadCells = {}
        R.CoverLevels = {}
        R.CoverFamilies = {}
        R.CoverHeights = nil
        R.CoverPreloaded = nil
        R.CoverQueue = {}
        R.CoverIndex = 1
        R.CoverFilled = false
        R.CoverStart, R.CoverCheckAt, R.CoverCount, R.CoverStable = now, 0, -1, 0
        R.GalaFloor, R.GalaCheckAt = false, 0
    end
    FARM.galaCheck(Room, now)
    if now >= R.CoverCheckAt and now - R.CoverStart < R.CoverWatchTime then
        R.CoverCheckAt = now + (R.CoverFilled and R.CoverWatchEvery or R.CoverSettleEvery)
        FARM.crumb("cover count")
        local ok, count = pcall(FARM.coverCount, Room)
        FARM.crumb("cover count done")
        if ok then
            R.CoverStable = count == R.CoverCount and R.CoverStable + 1 or 0
            R.CoverCount = count
            if R.CoverFilled and count - R.CoverBuiltCount >= R.CoverGrowth then
                FARM.debugNote(string.format("room grew from %d to %d instances, remapping cover", R.CoverBuiltCount, count))
                FARM.coverBuild(Room)
            end
        end
    end
    if not R.CoverFilled then
        R.CoverCustomUntil = FARM.coverUnmapped(Room) and R.CoverStart + R.CoverCustomDelay or nil
        if R.CoverCustomUntil and now < R.CoverCustomUntil then return end
        local waiting = R.CoverStable < R.CoverSettleChecks and now - R.CoverStart < R.CoverWatchTime
        if waiting then
            if R.CoverCount < 0 or now < (R.CoverBakeTryAt or 0) then return end
            R.CoverBakeTryAt = now + R.CoverBakeTryEvery
            if not FARM.coverBakeReady(Room) then return end
        end
        FARM.debugNote(waiting and string.format("room %s is pre-mapped, mapping without waiting (%d instances after %.1f s)", Room.Name, R.CoverCount, now - R.CoverStart) or string.format("room settled at %d instances after %.1f s", R.CoverCount, now - R.CoverStart))
        FARM.floorNote(Room)
        FARM.crumb("cover fill")
        FARM.coverBuild(Room)
        FARM.crumb("cover fill done")
    end
    local Queue = R.CoverQueue
    if not Queue then return end
    FARM.crumb("cover batch from " .. R.CoverIndex .. " of " .. #Queue)
    local started, done = os.clock(), 0
    while R.CoverIndex <= #Queue and done < R.CoverBatch and os.clock() - started < R.CoverBatchBudget do
        local Item = Queue[R.CoverIndex]
        R.CoverIndex += 1
        done += 1
        if type(Item) == "table" and rawget(Item, "Task") then
            if Item.Live then
                pcall(FARM.coverQueueLive, Item.Live)
            elseif Item.Match then
                pcall(FARM.coverBakeMatch, Item.Match)
            else
                pcall(FARM.coverBakeGroup, Item)
            end
        else
            pcall(function()
                local class = Item.ClassName
                if (class == "Part" or class == "MeshPart" or class == "UnionOperation") and Item.CanCollide and not R.CoverSkipNames[Item.Name] then FARM.leadObstacle(Item.CFrame, Item.Size) end
                if class ~= "Part" or not Item.CanCollide or R.CoverSkipNames[Item.Name] then return end
                local Entry = FARM.coverEntry(Item)
                if not Entry then return end
                table.insert(R.CoverParts, Entry)
                FARM.coverIndex(Entry)
                FARM.coverVisuals(Entry)
            end)
        end
    end
    if R.CoverIndex > #Queue then
        R.CoverQueue = nil
        if R.CoverBakeRoom then
            FARM.debugNote(string.format("cover parts ready: %d from the %s bake (%.1f s after the room appeared; props %d baked, %d mapped live; %d groups missed their key)", #R.CoverParts, R.CoverBakeRoom, tick() - R.CoverStart, R.CoverBakeMatched, R.CoverBakeUnknown, R.CoverBakeMissed))
        else
            FARM.debugNote(string.format("cover parts ready: %d mapped live (%.1f s after the room appeared)", #R.CoverParts, tick() - R.CoverStart))
        end
    end
end

function FARM.coverSolid(x, y, z)
    local R = FARM.RUN
    local List = R.CoverCells and R.CoverCells[math.floor(x / R.CoverCell) .. ":" .. math.floor(z / R.CoverCell)]
    if not List then return false end
    for _, E in ipairs(List) do
        local dx, dy, dz = x - E.Ox, y - E.Oy, z - E.Oz
        if math.abs(dx * E.Xx + dy * E.Xy + dz * E.Xz) <= E.Hx and math.abs(dx * E.Yx + dy * E.Yy + dz * E.Yz) <= E.Hy and math.abs(dx * E.Zx + dy * E.Zy + dz * E.Zz) <= E.Hz then
            return true
        end
    end
    return false
end

function FARM.coverExitDirection(x, y, z)
    local R = FARM.RUN
    local count = R.CoverDirections
    local best, bestT
    for i = 0, count - 1 do
        local angle = i * 2 * math.pi / count
        local cx, cz = math.cos(angle), math.sin(angle)
        local t = R.CoverStep
        while t < R.CoverProbe * 3 and FARM.coverSolid(x + cx * t, y, z + cz * t) do
            t += R.CoverStep
        end
        if not bestT or t < bestT then
            best, bestT = Vector3.new(cx, 0, cz), t
        end
    end
    return best
end

function FARM.coverClear(point)
    local R = FARM.RUN
    if FARM.coverSolid(point.X, point.Y, point.Z) then return false end
    local count = 8
    for i = 0, count - 1 do
        local angle = i * 2 * math.pi / count
        if FARM.coverSolid(point.X + math.cos(angle) * R.CoverExit, point.Y, point.Z + math.sin(angle) * R.CoverExit) then return false end
    end
    return true
end

function FARM.partTransparency(Item)
    local R = FARM.RUN
    local Root = R.TransparencyWorks == nil and VantaUI.MemoryAccess() and UI.myPart("HumanoidRootPart")
    if Root then
        local ok, value = pcall(function()
            return memory_read("float", tonumber(Root.Address) + R.TransparencyOffset)
        end)
        R.TransparencyWorks = ok and type(value) == "number" and math.abs(value - 1) < 0.001
        FARM.debugNote(string.format("part transparency offset 0x%X %s", R.TransparencyOffset, R.TransparencyWorks and "works" or "failed, using collider names"))
    end
    if R.TransparencyWorks and VantaUI.MemoryAccess() then
        local ok, value = pcall(memory_read, "float", tonumber(Item.Address) + R.TransparencyOffset)
        if ok and type(value) == "number" and value == value then return value end
    end
    local ok, value = pcall(function()
        return Item.Transparency
    end)
    if ok and type(value) == "number" and value > 0 then return value end
    return R.InvisibleNames[Item.Name] and 1 or 0
end

function FARM.coverVisual(Item, Visuals)
    local R = FARM.RUN
    if not R.HideClasses[Item.ClassName] or R.CoverSkipNames[Item.Name] or FARM.partTransparency(Item) >= 1 then return end
    FARM.coverVisualData(Item.CFrame, Item.Size, FARM.partShape(Item), Visuals)
end

function FARM.coverVisualData(cf, size, shape, Visuals)
    local R = FARM.RUN
    local origin = cf.Position
    local Axes = {
        cf.RightVector,
        cf.UpVector,
        -cf.LookVector,
    }
    local Half = {size.X / 2, size.Y / 2, size.Z / 2}
    local up = 1
    for i = 2, 3 do
        if math.abs(Axes[i].Y) > math.abs(Axes[up].Y) then up = i end
    end
    if math.abs(Axes[up].Y) < R.CoverUpright then return end
    if shape and shape ~= R.ShapeBlock and not (shape == R.ShapeCylinder and up == 1) then return end
    local a, b = up == 1 and 2 or 1, up == 3 and 2 or 3
    table.insert(Visuals, {
        Round = shape == R.ShapeCylinder and math.min(Half[2], Half[3]) or nil,
        Ox = origin.X, Oy = origin.Y, Oz = origin.Z,
        Ax = Axes[a].X, Az = Axes[a].Z, Ha = Half[a],
        Bx = Axes[b].X, Bz = Axes[b].Z, Hb = Half[b],
        Low = origin.Y - Half[up], High = origin.Y + Half[up],
    })
end

function FARM.coverVisuals(Entry)
    if Entry.Visuals then return Entry.Visuals end
    local R = FARM.RUN
    local Visuals = {}
    local Item = Entry.Part
    if not Item then
        Entry.Visuals = Visuals
        return Visuals
    end
    local Parent = Item.Parent
    local key = Parent and FARM.runKey(Parent)
    local family = key ~= nil and key ~= R.CoverMap and #Parent:GetChildren() <= R.HideFamily
    if family and R.CoverFamilies and R.CoverFamilies[key] then
        Entry.Visuals = R.CoverFamilies[key]
        return Entry.Visuals
    end
    pcall(FARM.coverVisual, Item, Visuals)
    if Parent then
        pcall(FARM.coverVisual, Parent, Visuals)
        if family then
            for _, Other in ipairs(Parent:GetDescendants()) do
                if Other ~= Item then pcall(FARM.coverVisual, Other, Visuals) end
            end
            if R.CoverFamilies then R.CoverFamilies[key] = Visuals end
        end
    end
    Entry.Visuals = Visuals
    return Visuals
end

function FARM.coverRect(V, ox, oz, ax, az, bx, bz)
    local R = FARM.RUN
    local du, dv = V.Ox - ox, V.Oz - oz
    local cu, cv = du * ax + dv * az, du * bx + dv * bz
    local hu, hv
    if V.Round then
        hu = (V.Round - R.HideMin) * 0.7071
        hv = hu
    else
        local lengthA = math.sqrt(V.Ax * V.Ax + V.Az * V.Az)
        local cos = math.abs((V.Ax * ax + V.Az * az) / lengthA)
        local sin = math.sqrt(math.max(0, 1 - cos * cos))
        if cos >= 0.995 then
            hu, hv = V.Ha - R.HideMin, V.Hb - R.HideMin
        elseif sin >= 0.995 then
            hu, hv = V.Hb - R.HideMin, V.Ha - R.HideMin
        else
            hu = (math.min(V.Ha, V.Hb) - R.HideMin) / (cos + sin)
            hv = hu
        end
    end
    if hu <= 0 or hv <= 0 then return nil end
    return {cu - hu, cu + hu, cv - hv, cv + hv}
end

function FARM.coverZone(Level, Entry)
    local R = FARM.RUN
    local margin = R.CoverMargin
    local standY = Level.Y
    local Axes = {
        {X = Entry.Xx, Y = Entry.Xy, Z = Entry.Xz, H = Entry.Hx},
        {X = Entry.Yx, Y = Entry.Yy, Z = Entry.Yz, H = Entry.Hy},
        {X = Entry.Zx, Y = Entry.Zy, Z = Entry.Zz, H = Entry.Hz},
    }
    local up = 1
    for i = 2, 3 do
        if math.abs(Axes[i].Y) > math.abs(Axes[up].Y) then up = i end
    end
    local Vertical = Axes[up]
    if math.abs(Vertical.Y) < R.CoverUpright then return end
    local First, Second
    for i = 1, 3 do
        if i ~= up then
            if First then Second = Axes[i] else First = Axes[i] end
        end
    end
    local rangeA, rangeB = First.H - margin, Second.H - margin
    if rangeA < 0 or rangeB < 0 then return end
    local center = (standY - Entry.Oy) / Vertical.Y
    local wobble = (math.abs(First.Y) * First.H + math.abs(Second.Y) * Second.H) / math.abs(Vertical.Y)
    if math.abs(center) - wobble > Vertical.H - margin then return end
    local Visuals = FARM.coverVisuals(Entry)
    if #Visuals == 0 then return end
    local ox, oz = Entry.Ox + center * Vertical.X, Entry.Oz + center * Vertical.Z
    local lengthA = math.sqrt(First.X * First.X + First.Z * First.Z)
    local lengthB = math.sqrt(Second.X * Second.X + Second.Z * Second.Z)
    local ax, az = First.X / lengthA, First.Z / lengthA
    local bx, bz = Second.X / lengthB, Second.Z / lengthB
    local Rects = {{-rangeA, rangeA, -rangeB, rangeB}}
    for _, offset in ipairs(R.HideHeights) do
        local y = standY + offset
        local Next = {}
        for _, V in ipairs(Visuals) do
            if y >= V.Low and y <= V.High then
                local B = FARM.coverRect(V, ox, oz, ax, az, bx, bz)
                if B then
                    for _, A in ipairs(Rects) do
                        local Cut = {math.max(A[1], B[1]), math.min(A[2], B[2]), math.max(A[3], B[3]), math.min(A[4], B[4])}
                        if Cut[1] <= Cut[2] and Cut[3] <= Cut[4] and #Next < R.ZoneRects then table.insert(Next, Cut) end
                    end
                end
            end
        end
        if #Next == 0 then return end
        Rects = Next
    end
    FARM.coverAddZone(Level, {Entry = Entry, X = ox, Z = oz, Ax = ax, Az = az, Bx = bx, Bz = bz, Ha = First.H, Hb = Second.H, Rects = Rects})
end

function FARM.coverAddZone(Level, Zone)
    local R = FARM.RUN
    table.insert(Level.Zones, Zone)
    local cell = R.CoverCell
    local ox, oz = Zone.X, Zone.Z
    local reach = math.sqrt(Zone.Ha * Zone.Ha + Zone.Hb * Zone.Hb)
    for cx = math.floor((ox - reach) / cell), math.floor((ox + reach) / cell) do
        for cz = math.floor((oz - reach) / cell), math.floor((oz + reach) / cell) do
            local key = cx .. ":" .. cz
            local Cell = Level.Cells[key]
            if not Cell then
                Cell = {}
                Level.Cells[key] = Cell
            end
            table.insert(Cell, Zone)
        end
    end
end

function FARM.coverLevel(standY, near, budget)
    local R = FARM.RUN
    if not R.CoverLevels or R.CoverQueue then return nil end
    local Level
    for _, Existing in ipairs(R.CoverLevels) do
        if math.abs(Existing.Y - standY) <= R.CoverLevelTolerance then
            Level = Existing
            break
        end
    end
    if not Level then
        Level = {Y = standY, Zones = {}, Cells = {}, Index = 1, Done = {}}
        table.insert(R.CoverLevels, Level)
    end
    if Level.Index > #R.CoverParts then return Level end
    if near then
        local started = os.clock()
        local count = 0
        for i = Level.Index, #R.CoverParts do
            local Entry = R.CoverParts[i]
            if not Level.Done[Entry] then
                local dx, dz = Entry.Ox - near.X, Entry.Oz - near.Z
                local range = R.CoverReach + Entry.Radius
                if dx * dx + dz * dz <= range * range then
                    Level.Done[Entry] = true
                    count += 1
                    pcall(FARM.coverZone, Level, Entry)
                end
            end
        end
        if count > 0 then FARM.debugNote(string.format("cover urgent build at Y %.1f: %d parts near you in %.0f ms", Level.Y, count, (os.clock() - started) * 1000)) end
        return Level
    end
    local started = os.clock()
    local limit = budget or R.CoverLevelBudget
    while Level.Index <= #R.CoverParts and os.clock() - started < limit do
        local Entry = R.CoverParts[Level.Index]
        if not Level.Done[Entry] then pcall(FARM.coverZone, Level, Entry) end
        Level.Index += 1
    end
    if Level.Index > #R.CoverParts then
        FARM.debugNote(string.format("cover zones ready at Y %.1f: %d zones", Level.Y, #Level.Zones))
    end
    return Level
end

function FARM.coverHeights(Room)
    local R = FARM.RUN
    if R.CoverHeightsMap == R.CoverMap and R.CoverHeights then return R.CoverHeights end
    local Floors = {}
    local function add(part)
        local ok, y = pcall(function()
            return part.Position.Y
        end)
        if ok and type(y) == "number" then table.insert(Floors, y + R.CoverRootOffset) end
    end
    local Waypoints = Room:FindFirstChild("Waypoints")
    for _, Point in ipairs(Waypoints and Waypoints:GetChildren() or {}) do add(Point) end
    local Generators = Room:FindFirstChild("Generators")
    for _, Machine in ipairs(Generators and Generators:GetChildren() or {}) do
        local Stands = Machine:FindFirstChild("TeleportPositions")
        local Stand = Stands and Stands:FindFirstChild("TeleportPosition")
        if Stand then add(Stand) end
    end
    if #Floors == 0 then return {} end
    table.sort(Floors)
    local Groups = {}
    for _, y in ipairs(Floors) do
        local Last = Groups[#Groups]
        if Last and y - Last.Low <= R.CoverLevelTolerance then
            Last.Total += y
            Last.Count += 1
        else
            table.insert(Groups, {Low = y, Total = y, Count = 1})
        end
    end
    table.sort(Groups, function(a, b) return a.Count > b.Count end)
    local Heights = {}
    for _, Group in ipairs(Groups) do table.insert(Heights, Group.Total / Group.Count) end
    R.CoverHeightsMap = R.CoverMap
    R.CoverHeights = Heights
    FARM.debugNote(string.format("cover heights to preload: %d (%d floor points)", #Heights, #Floors))
    return Heights
end

function FARM.coverNearFloor(y)
    local R = FARM.RUN
    for _, height in ipairs(R.CoverHeights or {}) do
        if math.abs(height - y) <= R.CoverFloorRange then return true end
    end
    return false
end

function FARM.coverPreload()
    local R = FARM.RUN
    FARM.mappingEnsure()
    local Room = UI.map()
    if not Room then
        R.Mapping = nil
        return
    end
    FARM.crumb("cover cache")
    FARM.runCoverCache(Room)
    FARM.crumb("cover cache done")
    if R.CoverPreloaded == R.CoverMap and not R.CoverQueue then
        R.Mapping = nil
        return
    end
    if R.CoverQueue or #R.CoverParts < R.CoverMinParts then
        R.Mapping = 0
        return
    end
    FARM.crumb("cover heights")
    local Heights = FARM.coverHeights(Room)
    FARM.crumb("cover heights done, " .. #Heights)
    if #Heights == 0 then return end
    local budget = (not FARM.active or R.phase == "waitFloor" or R.phase == "idle") and R.CoverPreloadBudget or R.CoverLevelBudget
    local total, done = #Heights * math.max(#R.CoverParts, 1), 0
    for _, standY in ipairs(Heights) do
        FARM.crumb("cover level " .. tostring(standY))
        local Level = FARM.coverLevel(standY, nil, budget)
        FARM.crumb("cover level done")
        if not Level then return end
        done += math.min(Level.Index - 1, #R.CoverParts)
        if Level.Index <= #R.CoverParts then
            R.Mapping = done / total
            return
        end
    end
    R.Mapping = nil
    R.CoverPreloaded = R.CoverMap
end

function FARM.runCoverThreats(root, everywhere)
    local R = FARM.RUN
    local Room = UI.map()
    if not rawequal(R.ThreatMap, Room) or not (R.ThreatMonsters and R.ThreatMonsters.Parent) then
        R.ThreatMap = Room
        R.ThreatMonsters = Room and Room:FindFirstChild("Monsters")
        R.ThreatGenerators = Room and Room:FindFirstChild("Generators")
    end
    local Monsters = R.ThreatMonsters
    local Threats = {}
    if not Monsters then return Threats end
    local p = root.Position
    for _, Monster in ipairs(FARM.monsterList(Monsters)) do
        local name = Monster.Name
        if not R.IGNORE_BODY[name] then
            local T = FARM.twisted(Monster)
            local key = T and T.Key or FARM.runKey(Monster)
            local ignored = (R.hideIgnore and key == R.hideIgnore and not R.researched[R.hideIgnore]) or (R.research and key == R.research.key)
            if not ignored and not FARM.runPassive(Monster) then
                local ok, position = pcall(function()
                    return T.Part.Position
                end)
                if ok and position and (everywhere or (position - p).Magnitude < R.DANGER * 2) then
                    local instant = FARM.runChaser(Monster)
                    table.insert(Threats, {Position = position, Kill = R.KillRadius[name] or R.KillDefault, Instant = instant or R.CHASER_DEFAULTS.InstantRadius, Name = FARM.twistedLabel(name), Danger = FARM.runDangerous(Monster, name), Twisted = T})
                end
            end
        end
    end
    return Threats
end

function FARM.twistedLabel(name)
    local info = MONSTER_INFO[name]
    return info and info.name or "Twisted " .. name:gsub("Monster$", "")
end

function FARM.runNearestThreat(point, Threats)
    local nearest, best
    for _, Threat in ipairs(Threats) do
        local distance = FARM.flatDistance(point, Threat.Position)
        if not best or distance < best then
            nearest, best = Threat.Position, distance
        end
    end
    return nearest
end

function FARM.runCoverNeed()
    return FARM.RUN.CoverDepth
end

function FARM.runExitExposed(p, Threats)
    local R = FARM.RUN
    local direction = FARM.coverExitDirection(p.X, p.Y, p.Z)
    if not direction then return nil end
    local t = R.CoverStep
    while t < R.CoverProbe * 3 and FARM.coverSolid(p.X + direction.X * t, p.Y, p.Z + direction.Z * t) do
        t += R.CoverStep
    end
    local exit = Vector3.new(p.X + direction.X * (t + R.ExitProbe), p.Y, p.Z + direction.Z * (t + R.ExitProbe))
    local Room = UI.map()
    local Generators = Room and Room:FindFirstChild("Generators")
    for _, Threat in ipairs(Threats) do
        if FARM.flatDistance(exit, Threat.Position) < Threat.Instant + R.DIVE_BUFFER and not FARM.runRayBlocked(Threat.Position, exit, Generators) then
            return Threat
        end
    end
    return nil
end

FARM.ICHORLING = {Every = 1, At = 0, Position = nil}

function FARM.ichorlingPosition(now, p)
    local I = FARM.ICHORLING
    if now < I.At then return I.Position end
    I.At = now + I.Every
    I.Position = nil
    local Decoys = workspace:FindFirstChild("Decoys")
    local best
    for _, Model in ipairs(Decoys and Decoys:GetChildren() or {}) do
        if Model.Name:sub(1, 9) == "Ichorling" then
            local Root = Model:FindFirstChild("HumanoidRootPart")
            if Root and Root:FindFirstChild("EscortStatusMarker") then
                local ok, position = pcall(function() return Root.Position end)
                local distance = ok and position and FARM.flatDistance(p, position)
                if distance and (not best or distance < best) then I.Position, best = position, distance end
            end
        end
    end
    return I.Position
end

function FARM.runCamper(point, Threats, goal)
    local R = FARM.RUN
    local Room = UI.map()
    local Generators = Room and Room:FindFirstChild("Generators")
    local lift = Vector3.new(0, R.SightLift, 0)
    for _, Threat in ipairs(Threats) do
        local distance = Threat.Name ~= "Hazard" and FARM.flatDistance(point, Threat.Position)
        if distance and distance < Threat.Instant + R.SURFACE_BUFFER then
            if distance < R.CampClose or not goal then return Threat end
            local eye = Threat.Position + lift
            local middle = Vector3.new((point.X + goal.X) / 2, point.Y, (point.Z + goal.Z) / 2)
            if not FARM.runRayBlocked(eye, middle + lift, Generators) or not FARM.runRayBlocked(eye, goal + lift, Generators) then return Threat end
        end
    end
    return nil
end

function FARM.runPathBlocker(from, to, Threats)
    local R = FARM.RUN
    if not to then return nil end
    local Room = UI.map()
    local Generators = Room and Room:FindFirstChild("Generators")
    local lift = Vector3.new(0, R.SightLift, 0)
    local lineX, lineZ = to.X - from.X, to.Z - from.Z
    local length = lineX * lineX + lineZ * lineZ
    for _, Threat in ipairs(Threats) do
        local position = Threat.Position
        local pass = Threat.Name ~= "Hazard" and FARM.runPassDistance(from, to, position)
        if pass and pass < Threat.Instant + R.BlockBuffer then
            if pass < Threat.Instant * 0.5 then return Threat end
            local t = length > 0.0001 and math.clamp(((position.X - from.X) * lineX + (position.Z - from.Z) * lineZ) / length, 0, 1) or 0
            local closest = Vector3.new(from.X + lineX * t, from.Y, from.Z + lineZ * t)
            if not FARM.runRayBlocked(position + lift, closest + lift, Generators) then return Threat end
        end
    end
    return nil
end

function FARM.runPathSeen(from, to, Threats)
    local R = FARM.RUN
    local Room = UI.map()
    local Generators = Room and Room:FindFirstChild("Generators")
    local lift = Vector3.new(0, R.SightLift, 0)
    local middle = Vector3.new((from.X + to.X) / 2, from.Y, (from.Z + to.Z) / 2)
    for _, Threat in ipairs(Threats) do
        if Threat.Name ~= "Hazard" then
            local eye = Threat.Position + lift
            if not FARM.runRayBlocked(eye, middle + lift, Generators) or not FARM.runRayBlocked(eye, to + lift, Generators) then return true end
        end
    end
    return false
end

function FARM.runPathVisible(from, to, Threats)
    local R = FARM.RUN
    local Room = UI.map()
    local Ignore = {Room and Room:FindFirstChild("Generators"), Room and Room:FindFirstChild("Monsters"), Workspace:FindFirstChild("InGamePlayers")}
    local lift = Vector3.new(0, R.SightLift, 0)
    local length = FARM.flatDistance(from, to)
    local steps = math.max(1, math.ceil(length / R.CovertStep))
    for _, Threat in ipairs(Threats) do
        if Threat.Name ~= "Hazard" and FARM.flatDistance(from, Threat.Position) < R.CovertRange then
            local eye = Threat.Position + lift
            for i = 1, steps do
                local t = i / steps
                local point = Vector3.new(from.X + (to.X - from.X) * t, from.Y, from.Z + (to.Z - from.Z) * t) + lift
                local ok, hit = pcall(FARM.rayFirst, eye, point, Ignore)
                if not (ok and hit and (hit - eye).Magnitude < (point - eye).Magnitude - 1) then return true end
            end
        end
    end
    return false
end

function FARM.runGuarded(machine, Threats)
    local R = FARM.RUN
    local ok, stand = pcall(function()
        return machine.stand.Position
    end)
    if not ok or not stand then return nil end
    local Room = UI.map()
    local Generators = Room and Room:FindFirstChild("Generators")
    local lift = Vector3.new(0, R.SightLift, 0)
    for _, Threat in ipairs(Threats) do
        if Threat.Danger and FARM.flatDistance(stand, Threat.Position) < Threat.Instant + R.GuardBuffer and not FARM.runRayBlocked(Threat.Position + lift, stand + lift, Generators) then return Threat end
    end
    return nil
end

function FARM.sunkStand(p, margin)
    local R = FARM.RUN
    local Floor = R.DiveFloorY
    if not Floor or p.Y >= Floor - (margin or R.SinkMax) then return nil end
    local ok, hitY = pcall(function()
        local hit = workspace:Raycast(Vector3.new(p.X, Floor + 0.5, p.Z), Vector3.new(0, -(R.hipOffset + 3.5), 0))
        return hit and hit.Position.Y
    end)
    if not ok or type(hitY) ~= "number" then return nil end
    local stand = hitY + R.hipOffset
    if hitY <= p.Y - R.hipOffset + 0.25 or math.abs(stand - Floor) > R.SinkLevel then return nil end
    return stand
end

function FARM.runCoverGround(spot)
    local R = FARM.RUN
    local ok, hit = pcall(function()
        return workspace:Raycast(spot, Vector3.new(0, -(R.hipOffset + 3), 0))
    end)
    if not ok or not hit then return false end
    local okY, y = pcall(function()
        return hit.Position.Y
    end)
    return okY and y ~= nil and math.abs(spot.Y - R.hipOffset - y) <= R.CoverGround
end

function FARM.runPassDistance(from, to, point)
    local lineX, lineZ = to.X - from.X, to.Z - from.Z
    local offsetX, offsetZ = point.X - from.X, point.Z - from.Z
    local length = lineX * lineX + lineZ * lineZ
    if length < 0.0001 then return math.sqrt(offsetX * offsetX + offsetZ * offsetZ) end
    local t = math.clamp((offsetX * lineX + offsetZ * lineZ) / length, 0, 1)
    local dx, dz = offsetX - lineX * t, offsetZ - lineZ * t
    return math.sqrt(dx * dx + dz * dz)
end

FARM.RINGS = {At = 0, Left = 0, Map = "TheCenter"}

function FARM.ringsPending()
    local Rings = FARM.RINGS
    local now = tick()
    if now < Rings.At then return Rings.Left end
    Rings.At = now + 0.5
    Rings.Left = 0
    local map = UI.map()
    if not (map and map.Name == Rings.Map) then return 0 end
    local gens = map:FindFirstChild("Generators")
    for _, model in ipairs(gens and gens:GetChildren() or {}) do
        if model.Name:match("^" .. Rings.Map .. "_R%d+_%d+$") then
            local stats = model:FindFirstChild("Stats")
            local ok, done = pcall(function() return UI.bool(UI.completed(stats)) end)
            if not (ok and done == true) then Rings.Left += 1 end
        end
    end
    Rings.Waiting = Rings.Left == 0 and not (FARM.elevatorReopened() or UI.infoValue("Panic", 0.25) == true)
    if Rings.Waiting then Rings.Left = 1 end
    return Rings.Left
end

function FARM.runFloorDone()
    if FARM.elevatorReopened() then return true end
    if FARM.ringsPending() > 0 then return false end
    if FARM.ELEVATOR_WAIT.Opening then return false end
    local Cage = FARM.CAGE.State
    if Cage and UI.map() and UI.map():FindFirstChild("CageCaptureSites") then return Cage.Done end
    local Machines = FARM.runMachines()
    if #Machines == 0 then return false end
    for _, machine in ipairs(Machines) do
        if not FARM.runDone(machine) then return false end
    end
    return true
end

function FARM.runGourdyResearch()
    local R = FARM.RUN
    if not SETTINGS.farmResearchTwisteds and not FARM.MASTERY.researchMode() then return nil end
    if FARM.runFullyResearched("GourdyMonster") then return nil end
    local map = UI.map()
    local Monsters = map and map:FindFirstChild("Monsters")
    local Gourdy = Monsters and Monsters:FindFirstChild("GourdyMonster")
    if not Gourdy then return nil end
    local key = FARM.runKey(Gourdy)
    if not key or R.researched[key] then return nil end
    local T = FARM.twisted(Gourdy)
    return Gourdy, T ~= nil and FARM.twistedAttr(T, "IsStationary") == false
end

FARM.PANIC_TP = {Every = 0.5, At = 0, Waiting = nil, Done = nil}

function FARM.chasingTwisted()
    local Room = UI.map()
    local Monsters = Room and Room:FindFirstChild("Monsters")
    for _, Monster in ipairs(FARM.monsterList(Monsters)) do
        if not FARM.RUN.IGNORE_BODY[Monster.Name] and not FARM.runPassive(Monster, true) then
            local T = FARM.twisted(Monster)
            if T and FARM.twistedTarget(T) == LocalPlayer.Name then return FARM.twistedLabel(Monster.Name) end
        end
    end
    return nil
end

function FARM.runPanicTeleport(now, root, character)
    local R, P = FARM.RUN, FARM.PANIC_TP
    if not SETTINGS.farmForceElevatorTeleport or PLACE_MODE ~= "main" then return false end
    if R.phase == "waitFloor" or R.phase == "sacrifice" then return false end
    if UI.infoValue("Panic", 0.25) ~= true then
        P.Waiting, P.Done = nil, nil
        return false
    end
    if FARM.floorLimitHit() then return false end
    if now < P.At then return false end
    P.At = now + P.Every
    local inside = FARM.runElevatorState(character, root)
    if inside then return false end
    local chaser = FARM.chasingTwisted()
    if chaser then
        if P.Waiting ~= chaser then
            P.Waiting = chaser
            FARM.debugNote(string.format("panic: %s is following you, holding the elevator teleport until it loses you", chaser))
        end
        return false
    end
    local base = FARM.runElevatorBase()
    local ok, position = pcall(function() return base.Position end)
    if not ok or not position then return false end
    local target = Vector3.new(position.X, position.Y + 3, position.Z)
    FARM.debugNote(string.format("panic: teleporting into the elevator from (%.1f, %.1f, %.1f)%s", root.Position.X, root.Position.Y, root.Position.Z, P.Waiting and (", " .. P.Waiting .. " lost you") or ""))
    P.Waiting, P.Done = nil, true
    FARM.runLeaveMachine(now)
    FARM.runHoldW(false)
    FARM.runRmb(false)
    FARM.runFreeze(root)
    FARM.setRootPosition(root, target)
    FARM.sealPosition(root, target)
    R.current, R.collect, R.research = nil, nil, nil
    R.hideIgnore, R.elevatorDive = nil, nil
    R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil
    FARM.CAGE.Site, FARM.CAGE.Lure, FARM.FLASK.Target, FARM.PILLOW.Target = nil, nil, nil, nil
    R.elevatorHold = "armed"
    R.phase = "waitFloor"
    FARM.setStatus("Panic: teleported into the elevator")
    return true
end

function FARM.runRushElevator(root, status)
    local R = FARM.RUN
    if not FARM.elevatorReopened() and FARM.ringsPending() > 0 then return false end
    local base = FARM.runElevatorBase()
    local ok, position = pcall(function()
        return base.Position
    end)
    if not ok or not position then return false end
    R.current = nil
    R.research = nil
    R.hideIgnore = nil
    R.elevatorDive = nil
    R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil
    FARM.runTravelTo(root, position, position.Y + 3)
    R.phase = "toElevator"
    FARM.setStatus(status)
    return true
end

function FARM.runHopGoal(root, character)
    local R = FARM.RUN
    if R.elevatorDive or FARM.runFloorDone() then
        local base = FARM.runElevatorBase()
        local ok, position = pcall(function()
            return base.Position
        end)
        if ok and position then return position, R.ELEV_ARRIVE, "the elevator", nil end
        return nil
    end
    return FARM.runHideGoal(root, character)
end

function FARM.runFindLedge(root, Threats, reach, Chaser)
    local R = FARM.RUN
    local hunter = Chaser.Model and FARM.KITE.Twisteds[Chaser.Model.Name]
    local limit = hunter and math.max(reach or R.CoverReach, FARM.KITE.EdgeReach) or FARM.KITE.LedgeClose
    R.CoverLedgeOnly = true
    local ok, spot, Info = pcall(FARM.runFindCoverPass, root, Threats, nil, limit, 0)
    R.CoverLedgeOnly = nil
    if not ok or not spot then return nil end
    local p = root.Position
    local clear = Chaser.Kill + (SETTINGS.farmAvoidAura or R.AvoidMargin) + FARM.KITE.Pass
    if FARM.flatDistance(spot, Chaser.Position) < clear + 4 or FARM.runPassDistance(p, spot, Chaser.Position) < clear then
        FARM.debugNote(string.format("ledge %.0f studs away rejected, the way there passes %s", FARM.flatDistance(p, spot), Chaser.Label))
        return nil
    end
    return spot, Info
end

function FARM.runFindCover(root, Threats, goal, reach, gain, escape, sneak, toward, covert)
    local R = FARM.RUN
    local Chaser = not goal and FARM.kiteHunter(root, true)
    if Chaser then
        local spot, Info = FARM.runFindLedge(root, Threats, reach, Chaser)
        if spot then
            FARM.debugNote(string.format("%s is chasing you, hiding on the ledge outside the wall %.0f studs away", Chaser.Label, FARM.flatDistance(root.Position, spot)))
            return spot, Info
        end
    end
    local Hunter = FARM.kiteHunter(root)
    if Hunter then
        local K = FARM.KITE
        local function edgePass(edgeReach)
            R.CoverEdgeOnly = true
            local ok, spot, Info = pcall(FARM.runFindCoverPass, root, Threats, goal, edgeReach, gain, escape, sneak, toward, covert)
            R.CoverEdgeOnly = nil
            if not (ok and spot) then return nil end
            local p = root.Position
            local clear = Hunter.Kill + (SETTINGS.farmAvoidAura or R.AvoidMargin) + K.Pass
            if FARM.flatDistance(spot, Hunter.Position) < clear + 4 or FARM.runPassDistance(p, spot, Hunter.Position) < clear then
                FARM.debugNote(string.format("edge barrier %.0f studs away rejected, the way there passes %s", FARM.flatDistance(p, spot), Hunter.Label))
                return nil
            end
            return spot, Info
        end
        local nearReach = math.max(reach or R.CoverReach, K.EdgeReach)
        local spot, Info = edgePass(nearReach)
        if not spot and not goal and K.EdgeFar > nearReach then
            local now = tick()
            if now >= (K.FarAt or 0) then
                K.FarAt = now + K.FarEvery
                spot, Info = edgePass(K.EdgeFar)
                if spot then FARM.debugNote(string.format("%s hunts you, no edge barrier within %.0f studs, far search found one %.0f studs away", Hunter.Label, nearReach, FARM.flatDistance(root.Position, spot))) end
            end
        end
        local found = spot ~= nil
        if found ~= R.KiteEdgeNoted then
            R.KiteEdgeNoted = found
            FARM.debugNote(found and string.format("%s hunts you, hiding in the map's edge barrier", Hunter.Label) or string.format("%s hunts you and no edge barrier is in reach, using normal cover", Hunter.Label))
        end
        if found then
            if Info then Info.PropFallback = nil end
            return spot, Info
        end
    end
    if not R.CoverAllowProps and FARM.lethalBreakerPresent() then
        local spot, Info = FARM.runFindCoverPass(root, Threats, goal, reach, gain, escape, sneak, toward, covert)
        if spot then
            if Info then Info.PropFallback = nil end
            return spot, Info
        end
        R.CoverAllowProps = true
        local ok, propSpot, propInfo = pcall(FARM.runFindCoverPass, root, Threats, goal, reach, gain, escape, sneak, toward, covert)
        R.CoverAllowProps = nil
        if ok and propSpot then
            local Breaker = FARM.propBreakerNear(propSpot)
            if Breaker then
                FARM.debugNote(string.format("no wall cover in reach and the nearest prop is %.0f studs from %s, running instead", Breaker.Distance, Breaker.Label))
                return nil
            end
            if propInfo then propInfo.PropFallback = true end
            FARM.debugNote("no wall cover in reach, using a prop instead")
            return propSpot, propInfo
        end
        return nil
    end
    return FARM.runFindCoverPass(root, Threats, goal, reach, gain, escape, sneak, toward, covert)
end

function FARM.runFindCoverPass(root, Threats, goal, reach, gain, escape, sneak, toward, covert)
    local R = FARM.RUN
    local p = root.Position
    local standFix = FARM.sunkStand(p, R.HideSink)
    if standFix then
        if tick() >= (R.SunkPickAt or 0) then
            R.SunkPickAt = tick() + 5
            FARM.debugNote(string.format("cover pick: you are %.1f studs under the floor, picking cover at the floor height %.1f instead", standFix - p.Y, standFix))
        end
        p = Vector3.new(p.X, standFix, p.Z)
    end
    local Level = FARM.coverLevel(p.Y, p)
    if not Level then return nil end
    local Candidates = {}
    local px, pz = p.X, p.Z
    local gx, gz = goal and goal.X, goal and goal.Z
    local startGoal = goal and math.sqrt((gx - px) ^ 2 + (gz - pz) ^ 2)
    local need = FARM.runCoverNeed()
    local Info = {}
    for _, Threat in ipairs(Threats) do
        local tx, tz = Threat.Position.X, Threat.Position.Z
        table.insert(Info, {X = tx, Z = tz, Mine = math.sqrt((tx - px) ^ 2 + (tz - pz) ^ 2), Instant = Threat.Instant, Danger = Threat.Danger})
    end
    local Burned = FARM.coverBurned()
    local Blocked = FARM.coverBlocked(tick())
    local burnRadius = R.CoverBurnRadius * R.CoverBurnRadius
    local Hazards = {}
    for _, hazard in ipairs(FARM.runHazards(tick())) do
        local range = hazard.range + R.SPROUT_FLEE_MARGIN
        local hx, hz = hazard.position.X, hazard.position.Z
        table.insert(Hazards, {X = hx, Z = hz, Range = range * range, Inside = (hx - px) ^ 2 + (hz - pz) ^ 2 <= range * range})
    end
    local cell = R.CoverCell
    local Cells = Level.Cells
    local reachSquared = reach * reach
    local safePass, escapeBuffer, sneakBuffer = R.CoverSafePass, R.EscapeBuffer, R.SneakBuffer
    local Seen = {}
    local slack = R.ZoneSlack
    local towardWeight = escape and R.EscapeToward or R.HideToward
    local startToward = escape and toward and math.sqrt((toward.X - px) ^ 2 + (toward.Z - pz) ^ 2)
    local function consider(Zone, sx, sz, exposure)
        local dx, dz = sx - px, sz - pz
        local travelSquared = dx * dx + dz * dz
        if travelSquared > reachSquared then return end
        if not FARM.coverUsable(Zone.Entry) then return end
        for _, B in ipairs(Burned) do
            if (sx - B.X) ^ 2 + (sz - B.Z) ^ 2 <= burnRadius then return end
        end
        for _, B in ipairs(Blocked) do
            if (sx - B.X) ^ 2 + (sz - B.Z) ^ 2 <= burnRadius then return end
        end
        for _, H in ipairs(Hazards) do
            if (sx - H.X) ^ 2 + (sz - H.Z) ^ 2 <= H.Range then return end
            if not H.Inside and travelSquared > 0.01 then
                local t = math.clamp(((H.X - px) * dx + (H.Z - pz) * dz) / travelSquared, 0, 1)
                local cx, cz = px + dx * t, pz + dz * t
                if (H.X - cx) ^ 2 + (H.Z - cz) ^ 2 <= H.Range then return end
            end
        end
        local travel = math.sqrt(travelSquared)
        if startToward and startToward - math.sqrt((sx - toward.X) ^ 2 + (sz - toward.Z) ^ 2) < math.max(R.EscapeGain, travel * R.EscapeProgress) then return end
        local safe, away, unseen = true, true, true
        if travel > R.CoverNear or escape then
            for _, T in ipairs(Info) do
                local ox, oz = T.X - px, T.Z - pz
                local pass
                if travelSquared < 0.0001 then
                    pass = T.Mine
                else
                    local t = math.clamp((ox * dx + oz * dz) / travelSquared, 0, 1)
                    pass = math.sqrt((ox - dx * t) ^ 2 + (oz - dz * t) ^ 2)
                end
                local there = math.sqrt((sx - T.X) ^ 2 + (sz - T.Z) ^ 2)
                if there < T.Mine - 2 then away = false end
                if pass < safePass then safe = false end
                if escape and (there < T.Instant + escapeBuffer or pass < T.Mine - 1) then
                    safe, away = false, false
                end
                if sneak and T.Danger and (there < T.Instant + sneakBuffer or pass < T.Instant + sneakBuffer) then
                    safe, away = false, false
                end
                local zone = T.Instant + (T.Danger and sneakBuffer or 0)
                if there < zone or pass < zone then unseen = false end
            end
        end
        local score
        if goal then
            local left = math.sqrt((sx - gx) ^ 2 + (sz - gz) ^ 2)
            if left <= startGoal - gain then score = left end
        elseif toward then
            score = travel + towardWeight * math.sqrt((sx - toward.X) ^ 2 + (sz - toward.Z) ^ 2)
        else
            score = travel
        end
        if score then
            local rank = safe and away and 0 or (away and 2 or 4)
            if goal then rank = unseen and 0 or 4 end
            table.insert(Candidates, {Data = {X = sx, Z = sz, Exposure = exposure, Hidden = R.HideMin, Entry = Zone.Entry}, Score = score, Rank = rank})
        end
    end
    local function nearest(Zone, tx, tz, limitA, limitB)
        local du, dv = tx - Zone.X, tz - Zone.Z
        local u, v = du * Zone.Ax + dv * Zone.Az, du * Zone.Bx + dv * Zone.Bz
        local bestU, bestV, best
        for _, Rect in ipairs(Zone.Rects) do
            local lowU, highU = math.max(Rect[1] + slack, -limitA), math.min(Rect[2] - slack, limitA)
            local lowV, highV = math.max(Rect[3] + slack, -limitB), math.min(Rect[4] - slack, limitB)
            if lowU <= highU and lowV <= highV then
                local cu, cv = math.clamp(u, lowU, highU), math.clamp(v, lowV, highV)
                local d = (cu - u) ^ 2 + (cv - v) ^ 2
                if not best or d < best then bestU, bestV, best = cu, cv, d end
            end
        end
        if not best then return nil end
        return Zone.X + bestU * Zone.Ax + bestV * Zone.Bx, Zone.Z + bestU * Zone.Az + bestV * Zone.Bz, math.min(Zone.Ha - math.abs(bestU), Zone.Hb - math.abs(bestV))
    end
    local function visit(Zone)
        if Seen[Zone] then return end
        Seen[Zone] = true
        local depth = Zone.Ledge and 0 or need
        local limitA, limitB = Zone.Ha - depth - slack, Zone.Hb - depth - slack
        if limitA >= 0 and limitB >= 0 then
            local sx, sz, exposure = nearest(Zone, px, pz, limitA, limitB)
            if sx then consider(Zone, sx, sz, exposure) end
            if goal then
                local gxs, gzs, goalExposure = nearest(Zone, gx, gz, limitA, limitB)
                if gxs then consider(Zone, gxs, gzs, goalExposure) end
            end
        end
    end
    local span = math.floor((px + reach) / cell) - math.floor((px - reach) / cell) + 1
    if span * span > #Level.Zones then
        for _, Zone in ipairs(Level.Zones) do visit(Zone) end
    else
        for cx = math.floor((px - reach) / cell), math.floor((px + reach) / cell) do
            for cz = math.floor((pz - reach) / cell), math.floor((pz + reach) / cell) do
                for _, Zone in ipairs(Cells[cx .. ":" .. cz] or {}) do visit(Zone) end
            end
        end
    end
    table.sort(Candidates, function(a, b)
        if a.Rank ~= b.Rank then return a.Rank < b.Rank end
        return a.Score < b.Score
    end)
    local okRay, under = pcall(function()
        return workspace:Raycast(p, Vector3.new(0, -(R.hipOffset + 3), 0))
    end)
    local raysDead = not (okRay and under)
    if raysDead ~= (R.CoverRaysDead or false) then
        R.CoverRaysDead = raysDead
        FARM.debugNote(raysDead and "raycasts see no floor under you, trusting mapped cover zones without the ground check" or "raycasts see the floor again, ground check back on")
    end
    local checked = 0
    for _, Candidate in ipairs(Candidates) do
        if (goal or escape or sneak) and Candidate.Rank > 1 then break end
        if goal and Candidate.Rank > 0 then break end
        if checked >= R.CoverChecks then break end
        checked += 1
        Candidate.Spot = Vector3.new(Candidate.Data.X, p.Y, Candidate.Data.Z)
        if (raysDead or FARM.runCoverGround(Candidate.Spot)) and not (escape and FARM.runPathSeen(p, Candidate.Spot, Threats)) and not (covert and FARM.runPathVisible(p, Candidate.Spot, Threats)) then
            FARM.debugNote(string.format("cover pick (%s): rank %d exposure %.1f hidden %.1f need %.1f travel %.1f, %d candidates, %d threats", escape and "escape" or (sneak and "sneak" or (goal and "hop" or "hide")), Candidate.Rank, Candidate.Data.Exposure, Candidate.Data.Hidden, need, FARM.flatDistance(p, Candidate.Spot), #Candidates, #Threats))
            return Candidate.Spot, Candidate.Data
        end
    end
    FARM.debugNote(string.format("cover pick (%s): NONE, need %.1f, %d candidates, %d checked, %d threats", escape and "escape" or (sneak and "sneak" or (goal and "hop" or "hide")), need, #Candidates, checked, #Threats))
    return nil
end

function FARM.twisted(monster)
    local Frame = FARM.TwistedFrame
    if not Frame or Frame.Frame ~= UI.Frame then
        Frame = {Frame = UI.Frame, Models = {}}
        FARM.TwistedFrame = Frame
    end
    local Cached = Frame.Models[monster]
    if Cached then return Cached end
    local key = FARM.runKey(monster)
    if not key then
        return nil
    end
    local now = tick()
    local T = FARM.TWISTED[key]
    if not T then
        T = {Model = monster, ChaserAt = 0, Address = tonumber(key), Key = key}
        FARM.TWISTED[key] = T
    end
    local live = FARM.instanceLive and FARM.liveCheckReady and FARM.liveCheckReady()
    if live and not FARM.instanceLive(T, "Model") then
        FARM.TWISTED[key] = nil
        return nil
    end
    local name = monster.Name
    if T.Name ~= name then
        if T.Name ~= nil then
            T = {Model = monster, ChaserAt = 0, Address = tonumber(key), Key = key}
            FARM.TWISTED[key] = T
        end
        T.Name = name
    end
    T.Seen = now
    if live then
        if T.Part and not FARM.instanceLive(T, "Part") then T.Part = nil end
        if T.Origin and not FARM.instanceLive(T, "Origin") then T.Origin = nil end
        if T.Holder and not FARM.instanceLive(T, "Holder") then T.Holder = nil end
    end
    local okPart, parent = false, nil
    if T.Part then
        okPart, parent = pcall(function()
            return T.Part.Parent
        end)
    end
    if not (okPart and parent and T.Origin) then
        T.Part = monster:FindFirstChild("RootPart") or monster:FindFirstChild("HumanoidRootPart") or monster.PrimaryPart
        T.Origin = monster:FindFirstChild("HumanoidRootPart") or T.Part
        T.Holder = monster:FindFirstChild("ChasingValue")
        T.ChaserAt = 0
    end
    if now >= T.ChaserAt then
        T.ChaserAt = now + 1
        T.Instant, T.Vision, T.Sight = FARM.runChaserRead(monster)
        T.Holder = T.Holder or monster:FindFirstChild("ChasingValue")
    end
    if now >= FARM.TWISTED_PRUNE then
        FARM.TWISTED_PRUNE = now + 5
        for other, Entry in pairs(FARM.TWISTED) do
            if now - Entry.Seen > 10 then FARM.TWISTED[other] = nil end
        end
    end
    Frame.Models[monster] = T
    return T
end

function FARM.twistedFresh(T)
    local now = tick()
    if now >= (T.ReadUntil or 0) then
        T.ReadUntil = now + FARM.RUN.ATTR_EVERY
        T.Read = {}
        T.TargetRead = false
    end
end

FARM.ATTR = {On = true, Kinds = {}, MissingFor = 0.25, Bad = 0, BadMax = 3, VerifyAt = 0, VerifyEvery = 1, Stride = 0x58, MaxSlots = 512, PairMax = 32, NameMax = 64, TextMax = 256, Noted = nil}

function FARM.attrContainer(Holder, address)
    local A = FARM.ATTR
    local vector = memory_read("uintptr_t", address + 0x38)
    if not vector or vector < 0x10000 then return nil end
    local begin = memory_read("uintptr_t", vector)
    if not begin or begin < 0x10000 then return nil end
    local index = Holder.AttrPair
    if index then
        local cached = memory_read("uintptr_t", begin + index * 16)
        if cached and cached == Holder.AttrObject then return cached end
    end
    local finish = memory_read("uintptr_t", vector + 8)
    local count = finish and finish > begin and math.min(math.floor((finish - begin) / 16), A.PairMax) or 0
    for i = 0, count - 1 do
        local object = memory_read("uintptr_t", begin + i * 16)
        if object and object > 0x10000 and FARM.attrEntries(object) then
            Holder.AttrPair, Holder.AttrObject = i, object
            return object
        end
    end
    Holder.AttrPair, Holder.AttrObject = nil, nil
    return nil
end

function FARM.attrEntries(container)
    for _, offset in ipairs({0x18, 0x08}) do
        local entries = memory_read("uintptr_t", container + offset)
        if entries and entries > 0x10000 and FARM.vtableOk(memory_read("uintptr_t", entries + 8)) and FARM.vtableOk(memory_read("uintptr_t", entries + 0x10)) then
            local name = memory_read("uintptr_t", entries)
            if name and name > 0x10000 then
                local size, capacity = memory_read("int", name + 0x10), memory_read("int", name + 0x18)
                if size and capacity and size >= 0 and size <= FARM.ATTR.NameMax and capacity >= size then return entries end
            end
        end
    end
    return nil
end

function FARM.attrText(pointer, size)
    local capacity = memory_read("int", pointer + 0x18)
    if size == 0 then return "" end
    if not capacity or capacity < size then return nil end
    return memory_read("string", capacity > 15 and memory_read("uintptr_t", pointer) or pointer)
end

function FARM.attrMemory(Holder, address, name)
    local A = FARM.ATTR
    local container = FARM.attrContainer(Holder, address)
    if not container then return false end
    local entries = FARM.attrEntries(container)
    if not entries then return false end
    local Slots = Holder.AttrSlots
    if not Slots then
        Slots = {}
        Holder.AttrSlots = Slots
    end
    local S, entry = Slots[name], nil
    if S and S.Entries == entries then
        if S.Missing then
            if tick() < S.Until and not FARM.vtableOk(memory_read("uintptr_t", entries + S.Index * A.Stride + 8)) then return true, nil end
        elseif not FARM.vtableOk(memory_read("uintptr_t", entries + S.End * A.Stride + 8)) then
            entry = entries + S.Index * A.Stride
            local pointer = memory_read("uintptr_t", entry)
            if pointer ~= S.Name or memory_read("int", pointer + 0x10) ~= #name then entry = nil end
        end
    end
    if not entry then
        local last, found, foundName = 0, nil, nil
        for i = 0, A.MaxSlots - 1 do
            local slot = entries + i * A.Stride
            if not FARM.vtableOk(memory_read("uintptr_t", slot + 8)) then break end
            last = i + 1
            local pointer = memory_read("uintptr_t", slot)
            if pointer and pointer > 0x10000 and memory_read("int", pointer + 0x10) == #name and FARM.attrText(pointer, #name) == name then
                found, foundName = i, pointer
            end
        end
        if found then
            entry = entries + found * A.Stride
            Slots[name] = {Entries = entries, Index = found, Name = foundName, End = last}
        end
        if not entry then
            local confirmed = Slots[name] ~= nil and Slots[name].Missing == true
            Slots[name] = {Entries = entries, Index = last, Missing = true, Until = tick() + A.MissingFor}
            if confirmed then return true, nil end
            return false, nil, nil, true
        end
    end
    local kind = memory_read("uintptr_t", entry + 8)
    local decode = A.Kinds[kind]
    if decode == "boolean" then return true, memory_read("byte", entry + 0x18) ~= 0, kind end
    if decode == "number" then return true, memory_read("double", entry + 0x18), kind end
    if decode == "string" then
        local size = memory_read("int", entry + 0x28)
        if not size or size < 0 or size > A.TextMax then return false, nil, kind end
        local text = FARM.attrText(entry + 0x18, size)
        if text == nil then return false, nil, kind end
        return true, text, kind
    end
    return false, nil, kind
end

function FARM.attrRead(Holder, instance, name, address)
    local A = FARM.ATTR
    local memory = A.On and address and VantaUI.MemoryAccess() and FARM.liveCheckReady()
    if memory and not FARM.instanceLive(Holder, "Model") then return nil end
    if memory then
        local okRead, found, value, kind, newMissing = pcall(FARM.attrMemory, Holder, address, name)
        if okRead and found then
            local now = tick()
            if now < A.VerifyAt then return value end
            A.VerifyAt = now + A.VerifyEvery
            local okReal, real = pcall(function() return instance:GetAttribute(name) end)
            if okReal and (real == value or (type(real) == "number" and type(value) == "number" and math.abs(real - value) < 1e-6)) then
                A.Bad = 0
                if not A.Noted then
                    A.Noted = true
                    FARM.debugNote("attribute memory reads on (verified " .. tostring(name) .. ")")
                end
            elseif okReal then
                A.Bad = A.Bad + 1
                FARM.debugNote(string.format("attribute memory read mismatch %d/%d: %s memory %s, game %s", A.Bad, A.BadMax, tostring(name), tostring(value), tostring(real)))
                if A.Bad >= A.BadMax then
                    A.On = false
                    FARM.debugNote("attribute memory reads OFF, using GetAttribute")
                end
                return real
            end
            return value
        end
        local okReal, real = pcall(function() return instance:GetAttribute(name) end)
        if okRead and kind and okReal and real ~= nil and not A.Kinds[kind] then A.Kinds[kind] = typeof(real) end
        if okRead and newMissing and okReal and real ~= nil then
            if Holder.AttrSlots then Holder.AttrSlots[name] = nil end
            A.Bad = A.Bad + 1
            FARM.debugNote(string.format("attribute memory scan missed %s (game has %s), %d/%d", tostring(name), tostring(real), A.Bad, A.BadMax))
            if A.Bad >= A.BadMax then
                A.On = false
                FARM.debugNote("attribute memory reads OFF, using GetAttribute")
            end
        end
        if okReal then return real end
        return nil
    end
    local okReal, real = pcall(function() return instance:GetAttribute(name) end)
    if okReal then return real end
    return nil
end

function FARM.twistedAttr(T, name)
    FARM.twistedFresh(T)
    local value = T.Read[name]
    if value == nil then
        value = FARM.attrRead(T, T.Model, name, T.Address)
        if value == nil then value = false end
        T.Read[name] = value
    end
    return value
end

function FARM.twistedTarget(T)
    FARM.twistedFresh(T)
    if not T.TargetRead then
        T.TargetRead = true
        T.Target = UI.valuePlayer(T.Holder)
    end
    return T.Target
end

function FARM.twistedChasing(T)
    local state = FARM.twistedAttr(T, "ChaseState")
    return state == "run" or state == "attack" or FARM.twistedAttr(T, "Chasing") == true or FARM.twistedAttr(T, "Attacking") == true
end

function FARM.runChaser(monster)
    local T = FARM.twisted(monster)
    if T then
        return T.Instant, T.Vision, T.Sight
    end
    return FARM.runChaserRead(monster)
end

function FARM.runChaserRead(monster)
    local D = FARM.RUN.CHASER_DEFAULTS
    local chaser = monster:FindFirstChild("Chaser")
    local function read(name)
        local value = chaser and chaser:FindFirstChild(name)
        local ok, number = pcall(function()
            return UI.read(value)
        end)
        if ok and type(number) == "number" then
            return number
        end
        return D[name]
    end
    return read("InstantRadius"), read("VisionRadius"), read("LineOfSight")
end

function FARM.myAttr(name)
    local character = LocalPlayer.Character
    if not character then return nil end
    local okKey, key = pcall(function() return tostring(character.Address) end)
    if not okKey then return nil end
    local Holder = FARM.MyAttrHolder
    if not Holder or Holder.Key ~= key then
        Holder = {Key = key, Address = tonumber(key)}
        FARM.MyAttrHolder = Holder
    end
    Holder.Model = character
    return FARM.attrRead(Holder, character, name, Holder.Address)
end

function FARM.extraHearts()
    if not LocalPlayer.Character then return nil end
    local ok, bonus, shield = pcall(function() return FARM.myAttr("BonusHearts"), FARM.myAttr("ShieldHearts") end)
    if not ok then return nil end
    return (type(bonus) == "number" and bonus or 0) + (type(shield) == "number" and shield or 0)
end

function FARM.coverBurned()
    local R = FARM.RUN
    local map = UI.map()
    local key = map and tostring(map.Address)
    if R.CoverBurnMap ~= key then R.CoverBurnMap, R.CoverBurned = key, {} end
    return R.CoverBurned
end

function FARM.coverBlocked(now)
    local R = FARM.RUN
    FARM.coverBurned()
    if R.CoverBlockMap ~= R.CoverBurnMap or not R.CoverBlockedList then R.CoverBlockMap, R.CoverBlockedList = R.CoverBurnMap, {} end
    local Live = {}
    for _, B in ipairs(R.CoverBlockedList or {}) do
        if now < B.Until then table.insert(Live, B.Position) end
    end
    return Live
end

function FARM.diveStuck(now, target, left)
    local R = FARM.RUN
    local C = R.DiveCheck
    if not C or C.Target ~= target then
        R.DiveCheck = {Target = target, At = now, Left = left}
        return false
    end
    if now - C.At < R.DiveStuckTime then return false end
    local gained = C.Left - left
    C.At, C.Left = now, left
    if gained >= R.DiveStuckGain then return false end
    FARM.coverBlocked(now)
    table.insert(R.CoverBlockedList, {Position = target, Until = now + R.DiveStuckSkip})
    FARM.debugNote(string.format("dive stuck: only %.1f studs closer to cover at (%.1f, %.1f, %.1f) in %.1f s (%.1f left), skipping it for %ds and picking another", gained, target.X, target.Y, target.Z, R.DiveStuckTime, left, R.DiveStuckSkip))
    R.DiveCheck = nil
    return true
end

function FARM.coverBurn()
    local R = FARM.RUN
    if PLACE_MODE ~= "main" or not FARM.running(tick()) then return end
    if R.phase ~= "hide" and R.phase ~= "dive" then return end
    local root = UI.myPart("HumanoidRootPart")
    local ok, p = pcall(function() return root.Position end)
    if not (ok and p) then return end
    local spot = p
    if R.phase == "dive" then
        local okSpot, target = pcall(function() return R.CoverSpot end)
        if not (okSpot and typeof(target) == "Vector3" and FARM.flatDistance(p, target) <= R.CoverBurnRadius) then return end
        spot = target
    end
    local Burned = FARM.coverBurned()
    table.insert(Burned, spot)
    FARM.debugNote(string.format("got hit while hiding at (%.1f, %.1f, %.1f), skipping that spot for the rest of the floor (%d burned), moving to another one", spot.X, spot.Y, spot.Z, #Burned))
    FARM.runDive(root, tick(), "Got hit in cover, moving to another spot")
end

function FARM.hitReport(root, p)
    local R = FARM.RUN
    local now = tick()
    local Room = UI.map()
    local base = R.BodyAt
    local body = nil
    if base then
        local ok, x, y, z = pcall(function() return memory_read("float", base), memory_read("float", base + 4), memory_read("float", base + 8) end)
        if ok and type(x) == "number" then body = Vector3.new(x, y, z) end
    end
    local me = body or p
    FARM.debugNote(string.format("HIT where: map %s floor %s | you part (%.1f, %.1f, %.1f) body %s", Room and Room.Name or "?", tostring(FARM.currentFloor()), p.X, p.Y, p.Z, body and string.format("(%.1f, %.1f, %.1f), %.1f studs apart", body.X, body.Y, body.Z, (body - p).Magnitude) or "unknown"))
    local Likely = {}
    local Checks = {}
    local Monsters = Room and Room:FindFirstChild("Monsters")
    for _, Monster in ipairs(FARM.monsterList(Monsters)) do
        local name = Monster.Name
        local Body = Monster:FindFirstChild("HumanoidRootPart")
        local okBody, position = pcall(function() return Body.Position end)
        local T = FARM.twisted(Monster)
        local okPart, part = pcall(function() return T.Part.Position end)
        local distance = okBody and position and (position - me).Magnitude
        local text = string.format("%s %s", FARM.twistedLabel(name), distance and string.format("%.1f studs", distance) or "?")
        local okTarget, target = pcall(FARM.twistedTarget, T)
        if okTarget and target == LocalPlayer.Name then text = text .. " targeting you" end
        if okPart and part and okBody and position and (part - position).Magnitude > 3 then text = text .. string.format(" (tracked part %.1f off)", (part - position).Magnitude) end
        if FARM.runPassive(Monster, true) then text = text .. " passive" end
        table.insert(Checks, {Text = text, Distance = distance or math.huge})
        local reach = (R.KillRadius[name] or R.KillDefault) + 4
        if distance and distance <= reach then table.insert(Likely, string.format("%s at %.1f studs", FARM.twistedLabel(name), distance)) end
    end
    table.sort(Checks, function(a, b) return a.Distance < b.Distance end)
    local Texts = {}
    for _, Check in ipairs(Checks) do table.insert(Texts, Check.Text) end
    FARM.debugNote("HIT twisteds: " .. (#Texts > 0 and table.concat(Texts, ", ") or "none on the map"))
    local Hazards = {}
    R.sproutAt = 0
    for _, Hazard in ipairs(FARM.runHazards(now) or {}) do
        local distance = FARM.flatDistance(me, Hazard.position)
        local kind = Hazard.Ichorling and "ichorling" or (Hazard.range == R.SPROUT_RANGE and "Sprout tendril" or "hazard")
        local inside = distance <= (Hazard.range or 0)
        table.insert(Hazards, string.format("%s %.1f studs (range %.1f)%s", kind, distance, Hazard.range or 0, inside and " YOU ARE INSIDE" or ""))
        if inside then table.insert(Likely, string.format("%s at %.1f studs", kind, distance)) end
    end
    if Room and UI.roster().Names.BlottMonster then
        for index = 1, R.RESEARCH_BLOT_ZONES do
            local Zone = Room:FindFirstChild("BlotHandZone_" .. index)
            if Zone then
                local hand = false
                for _, Child in ipairs(Zone:GetChildren()) do
                    if Child.ClassName == "Model" and Child.Name:sub(1, 8) == "BlotHand" then hand = true end
                end
                local ok, position = pcall(function() return Zone.Position end)
                if ok and position then
                    local inside = FARM.runInHandZone(Zone, position, me)
                    table.insert(Hazards, string.format("Blot hand zone %d %.1f studs%s%s", index, FARM.flatDistance(me, position), hand and " (hand out)" or "", inside and " YOU ARE INSIDE" or ""))
                    if inside and hand then table.insert(Likely, "Blot hand zone " .. index) end
                end
            end
        end
    end
    FARM.debugNote("HIT hazards: " .. (#Hazards > 0 and table.concat(Hazards, ", ") or "none"))
    FARM.debugNote("HIT likely from: " .. (#Likely > 0 and table.concat(Likely, ", ") or "nothing tracked was in reach"))
end

FARM.HIT_WATCH = {Health = nil, Extra = nil, CheckAt = 0, Every = 0.25, SelfCast = 2.5, CastFast = 3, FastFor = 3, FastUntil = 0}

function FARM.hitWatchNow()
    local W = FARM.HIT_WATCH
    W.CheckAt = 0
    pcall(FARM.hitWatch, tick())
    W.FastUntil = math.max(W.FastUntil, tick() + W.FastFor)
end

function FARM.hitWatch(now)
    local W = FARM.HIT_WATCH
    if PLACE_MODE ~= "main" then
        W.Health, W.Extra = nil, nil
        return
    end
    local castFast = now < W.FastUntil or (TOON.SelfCastAt ~= nil and now - TOON.SelfCastAt < W.CastFast)
    if now < W.CheckAt and not castFast then return end
    W.CheckAt = now + W.Every
    local health = FARM.health()
    local before = W.Health
    local healthHit = health ~= nil and before ~= nil and health < before
    if healthHit then FARM.hitNote(health, before) end
    local extra = FARM.extraHearts()
    local extraHit = extra ~= nil and W.Extra ~= nil and extra < W.Extra
    local wasGuarded = W.Guarded == true
    if extraHit then
        FARM.hitNote(string.format("%s (bonus/shield hearts %d -> %d%s)", tostring(health), W.Extra, extra, wasGuarded and ", Soulvester's Guard took it" or ""), health)
    end
    local okGuard, guarded = pcall(function() return LocalPlayer.Character and TOON.guarded(LocalPlayer.Character) end)
    local nowGuarded = okGuard and guarded == true
    if W.Health ~= nil and (nowGuarded ~= wasGuarded or extra ~= W.Extra) then
        FARM.debugNote(string.format("guard/extra hearts: guarded %s -> %s, bonus+shield %s -> %s, health %s", tostring(wasGuarded), tostring(nowGuarded), tostring(W.Extra), tostring(extra), tostring(health)))
    end
    W.Guarded = nowGuarded
    W.Extra = extra
    W.Health = health
    if not (healthHit or extraHit) then return end
    local castAt = TOON.SelfCastAt
    local castTimed = healthHit and not extraHit and before - health <= 1 and castAt ~= nil and now - castAt < W.SelfCast and W.CastUsed ~= castAt
    local ownCast = castTimed and W.Guarded
    if castTimed and not ownCast then FARM.debugNote("health dropped right after Soulvester's ability but no Guard is on you, counting it as a real hit") end
    if ownCast then
        W.CastUsed = castAt
        FARM.debugNote("that heart went into Soulvester's Guard (own ability), not a hit, staying in cover")
    else
        if extraHit and not healthHit then FARM.debugNote("hit absorbed by a bonus/shield heart (Extra Heart or Soulvester's Guard), treating it like any hit") end
        pcall(FARM.coverBurn)
        if health and health > 0 then
            local Lost = {}
            if healthHit then
                local hearts = before - health
                Lost[#Lost + 1] = hearts == 1 and "1 heart" or (tostring(hearts) .. " hearts")
            end
            if extraHit then Lost[#Lost + 1] = wasGuarded and "Soulvester's Guard" or "bonus heart" end
            local lost = table.concat(Lost, " + ")
            pcall(REPORT.send, "hit", function()
                local _, maxHealth = FARM.health()
                return REPORT.hit(health, maxHealth, FARM.currentFloor(), lost)
            end)
        end
    end
end

function FARM.hitNote(health, before)
    if not FARM.Debug.Enabled then return end
    local R = FARM.RUN
    pcall(function()
        local root = UI.myPart("HumanoidRootPart")
        local p = root.Position
        local Near = {}
        for _, Threat in ipairs(FARM.runCoverThreats(root)) do
            table.insert(Near, {Text = string.format("%s %.1f studs (kill %.1f)", Threat.Name, FARM.flatDistance(p, Threat.Position), Threat.Kill), Distance = FARM.flatDistance(p, Threat.Position)})
        end
        table.sort(Near, function(a, b) return a.Distance < b.Distance end)
        local Texts = {}
        for i = 1, math.min(#Near, 3) do Texts[i] = Near[i].Text end
        FARM.debugNote(string.format("HIT health %s -> %s in phase %s at (%.1f, %.1f, %.1f), aura %.1f, collision %s, status %s | %s", tostring(before), tostring(health), tostring(R.phase), p.X, p.Y, p.Z, SETTINGS.farmAvoidAura or R.AvoidMargin, R.noCollide and "off" or "on", tostring(FARM.status), #Texts > 0 and table.concat(Texts, ", ") or "no twisted in range"))
        pcall(FARM.hitReport, root, p)
    end)
end

function FARM.runNearestTwisted(root, skipLethal)
    local R = FARM.RUN
    local map = UI.map()
    local monsters = map and map:FindFirstChild("Monsters")
    if not monsters then
        return nil, nil
    end

    local bestMonster, bestPart, bestDistance
    for _, monster in ipairs(FARM.monsterList(monsters)) do
        local info = MONSTER_INFO[monster.Name]
        local lethal = skipLethal and info ~= nil and info.rarity == "Lethal"
        if not FARM.runPassive(monster) and not lethal then
            local T = FARM.twisted(monster)
            local part = T and T.Part
            local ok, position = pcall(function()
                return part.Position
            end)

            if ok and position then
                local distance = (position - root.Position).Magnitude
                if not bestDistance or distance < bestDistance then
                    bestMonster, bestPart, bestDistance = monster, part, distance
                end
            end
        end
    end

    return bestMonster, bestPart
end

function FARM.runOtherPlayers()
    local now = tick()
    if now < (FARM.othersAt or 0) then
        return FARM.others
    end
    FARM.othersAt = now + 0.25
    local count = 0
    local myId = LocalPlayer.UserId
    for _, player in ipairs(Players:GetPlayers()) do
        if player.UserId ~= myId and not FARM.whitelist[string.lower(player.Name)] then
            count = count + 1
        end
    end
    FARM.others = count
    return count
end

function FARM.runHideGoal(root, character)
    local R = FARM.RUN
    local p = root.Position

    if FARM.MASTERY.travelOnly() then
        local spot = FARM.MASTERY.wanderPoint(root)
        if spot then
            return spot, R.ARRIVE, "travel checkpoint", nil, spot.Y + R.hipOffset
        end
    end

    local now = tick()
    if FARM.pillowNeeded(now) and not FARM.elevatorReopened() then
        local Pillow = FARM.pillowBest(now, p, FARM.frameThreats(root, now))
        if Pillow then
            if R.PillowHopNoted ~= Pillow.Key then
                R.PillowHopNoted = Pillow.Key
                FARM.debugNote(string.format("hiding: astro clock at %ds, sneaking toward the star pillow at %.0f, %.0f, %.0f (%.0f studs) before items and machines", math.ceil(FARM.PILLOW.Left or 0), Pillow.Position.X, Pillow.Position.Y, Pillow.Position.Z, FARM.flatDistance(p, Pillow.Position)))
            end
            return Pillow.Position, R.COLLECT_ARRIVE, "star pillow", nil, Pillow.Position.Y
        end
    end

    if R.current and R.current.stand and not FARM.runDone(R.current) then
        local ok, stand = pcall(function()
            return R.current.stand.Position
        end)
        if ok and stand and Vector3.new(stand.X - p.X, 0, stand.Z - p.Z).Magnitude <= R.LOST then
            return nil, 0, ""
        end
    end

    local grab = FARM.runCollectTarget(root, character)
    if grab then
        local ok, position = pcall(function()
            return grab.prompt.Position
        end)
        if ok and position then
            return position, R.COLLECT_ARRIVE, (grab.kind == "capsule" and "Research Capsule" or grab.name), nil, position.Y + R.COLLECT_Y
        end
    end

    local study = FARM.runResearchTarget(root)
    if study then
        local point = study.kind == "seen" and FARM.runFacePoint(study)
        local ok, position = pcall(function()
            return (study.prompt or study.part).Position
        end)
        position = point or (ok and position)
        if position then
            local y = point and point.Y
            if not y then
                local floor = FARM.runFloorY(position.X, position.Y, position.Z)
                y = floor and (floor + R.hipOffset) or nil
            end
            return position, R.RESEARCH_FACE_ARRIVE, FARM.runResearchName(study.name), study.key, y
        end
    end

    if FARM.floorLimitHit() then
        return nil, 0, ""
    end

    local best, bestDistance, bestRank
    local Ranks = FARM.runMachineRanks()
    for _, machine in ipairs(FARM.runMachines()) do
        if not FARM.runDone(machine) and not FARM.runConnie(machine) and not FARM.runTaken(machine) and not FARM.runBlotMachine(machine, root, tick()) then
            local ok, stand = pcall(function()
                return machine.stand.Position
            end)
            if ok and stand then
                local d = Vector3.new(stand.X - p.X, 0, stand.Z - p.Z).Magnitude
                local rank = FARM.runMachineRank(machine, Ranks)
                if not bestDistance or rank < bestRank or (rank == bestRank and d < bestDistance) then
                    best, bestDistance, bestRank = stand, d, rank
                end
            end
        end
    end

    if best then
        return best, R.ARRIVE, "machine", nil, best.Y + R.STAND_Y
    end

    return nil, 0, ""
end

function FARM.runTravelTo(root, position, y)
    local R = FARM.RUN
    local Debug = FARM.Debug
    if PLACE_MODE == "main" and FARM.blockedWrite(position, "travel goal") then
        R.goalPos = nil
        return
    end
    if Debug.Enabled and not (R.goalPos and FARM.flatDistance(R.goalPos, position) < 1) and tick() >= Debug.GoalAt then
        Debug.GoalAt = tick() + 0.5
        local p = root.Position
        FARM.debugNote(string.format("travel to %s at (%.1f, %.1f, %.1f) from (%.1f, %.1f, %.1f), %.1f studs, target speed %.1f", tostring(R.targetKind), position.X, position.Y, position.Z, p.X, p.Y, p.Z, FARM.flatDistance(p, position), FARM.travelSpeed(tick())))
    end
    R.travelAt = tick()
    R.goalPos = position
    R.goalY = y
    R.startY = root.Position.Y
    R.travelStart = root.Position
    if FARM.flatDistance(R.travelStart, position) > R.PathDrift and tick() >= (R.TravelCheckAt or 0) then
        R.TravelCheckAt = tick() + 0.5
        R.BodyCheckAt, R.VelocityCheckAt = 0, 0
    end
end

function FARM.clickStep(State, now, button, settle, aim, hold)
    if State.stage == 0 then
        if not FARM.runClick(button) then return false end
        State.stage, State.at = 1, now + (aim or 0.3)
    elseif State.stage == 1 and now >= State.at then
        if not KEYS.mouse(mouse1press) then
            State.stage = 0
            return false
        end
        State.stage, State.at = 2, now + (hold or 0.32)
    elseif State.stage == 2 and now >= State.at then
        pcall(mouse1release)
        State.stage, State.at = 3, now + settle
    elseif State.stage == 3 and now >= State.at then
        State.stage = 0
        return true
    end
    return false
end

function FARM.runHalt()
    FARM.runRmb(false)
    FARM.runHoldW(false)
    if FARM.RUN.noCollide then
        FARM.runCollide(true)
    end
end

function FARM.runStopTravel()
    local R = FARM.RUN
    if R.phase ~= "tween" then return FARM.runHalt() end
    R.Adrift = true
    FARM.runRmb(false)
    FARM.runHoldW(false)
end

function FARM.runSettle(root, now)
    local R = FARM.RUN
    if not R.Adrift then return false end
    local p = root.Position
    local Threats = FARM.runCoverThreats(root, true)
    local spot, y, nearest
    for _, machine in ipairs(FARM.runMachines()) do
        local ok, stand = pcall(function() return machine.stand.Position end)
        if ok and stand and not FARM.runConnie(machine) and not FARM.runBlotMachine(machine, root, now) and not FARM.runGuarded(machine, Threats) then
            local distance = FARM.flatDistance(p, stand)
            if not nearest or distance < nearest then spot, y, nearest = stand, stand.Y + R.STAND_Y, distance end
        end
    end
    if not spot then
        local base = FARM.runElevatorBase()
        if base then spot, y = base.Position, base.Position.Y + 3 end
    end
    if not spot then return false end
    R.current, R.collect = nil, nil
    R.targetKind = "wander"
    FARM.runTravelTo(root, spot, y)
    R.phase = "tween"
    FARM.setStatus("Moving to solid ground to wait")
    FARM.debugNote(string.format("stopped mid-flight, moving to solid ground at (%.1f, %.1f, %.1f) before waiting", spot.X, y, spot.Z))
    return true
end

function FARM.runClick(button)
    if not FARM.cursorReady() then return false end
    local p, s = button.AbsolutePosition, FARM.guiSize(button)
    local x, y = FARM.cursorPoint(button, p.X + s.X / 2, p.Y + s.Y / 2)
    if not KEYS.mouse(mousemoveabs, x, y) then return false end
    pcall(mousemoverel, 3, 3)
    pcall(mousemoverel, -3, -3)
    return true
end

function FARM.runSized(button)
    if not button then
        return false
    end

    local ok, size = pcall(function()
        return FARM.guiSize(button)
    end)

    return ok and size ~= nil and size.X > 0
end

function FARM.runIsDead(character, root)
    local screen = UI.find("DeathScreen", function()
        local gui = UI.playerGui()
        local death = gui and gui:FindFirstChild("DeathGui")
        return death and death:FindFirstChild("DeathScreen")
    end)
    local okScreen, position = pcall(function()
        return screen.AbsolutePosition
    end)

    if okScreen and position and position.Y > -100 then
        return true
    end

    if not character or not root then
        return false
    end

    local hearts = UI.myStat("Health")
    local okHearts, count = pcall(function()
        return UI.read(hearts)
    end)

    if okHearts and type(count) == "number" and count <= 0 then
        return true
    end

    local humanoid = UI.myPart("Humanoid")
    local ok, health = pcall(function()
        return humanoid.Health
    end)

    return ok and type(health) == "number" and health <= 0
end

function FARM.runButtonReady(button, now, wait)
    local R = FARM.RUN
    if not FARM.runSized(button) then
        R.buttonSeen = nil
        return false
    end
    local ok, position = pcall(function()
        return button.AbsolutePosition
    end)
    if not ok or not position then
        return false
    end
    local seen = R.buttonSeen
    if not seen or seen.button ~= button or math.abs(seen.position.X - position.X) > 1 or math.abs(seen.position.Y - position.Y) > 1 then
        R.buttonSeen = { button = button, position = position, at = now }
        return false
    end
    return now - seen.at >= (wait or R.BUTTON_WAIT)
end

function FARM.runDeathClick(now, button, status, settle, wait)
    local R = FARM.RUN
    local Click = R.deathClick

    if Click.stage == 0 then
        if not FARM.runButtonReady(button, now, wait) then
            FARM.setStatus("Dead, waiting for the button")
            return false
        end
        FARM.setStatus(status)
    end

    local done = FARM.clickStep(Click, now, button, settle)
    if Click.stage ~= 0 or done then
        R.buttonSeen = nil
    end
    return done
end

function FARM.deathDelay()
    return math.clamp(tonumber(SETTINGS.farmDeathDelay) or 5, 3, 30)
end

function FARM.deathWaiting(now)
    local R = FARM.RUN
    if not R.DeathSince then
        R.DeathSince = now
        FARM.debugNote(string.format("dead, leaving to the lobby in %d s", FARM.deathDelay()))
    end
    local left = FARM.deathDelay() - (now - R.DeathSince)
    if left <= 0 then return false end
    FARM.setStatus(string.format("Dead, leaving to lobby in %d s (P to stay)", math.ceil(left)))
    return true
end

function FARM.runDeath(now)
    local R = FARM.RUN
    local gui = UI.playerGui()
    local spectator = gui and gui:FindFirstChild("SpectatorGui")
    local bottom = spectator and spectator:FindFirstChild("BottomFrame")
    local leave = bottom and bottom:FindFirstChild("LeaveLobby")

    local watchdogRejoin = SETTINGS.betaFeatures and SETTINGS.watchdogEnabled and SETTINGS.watchdogRejoinOnEnd
    if watchdogRejoin or not SETTINGS.farmLeaveAfterDeath then
        if not R.DeathSince then
            R.DeathSince = now
            FARM.debugNote(watchdogRejoin and "dead, the watchdog rejoins the private server" or "dead, staying here because Teleport to Lobby After Death is off")
            if watchdogRejoin and REPORT.session and REPORT.session.runOpen then
                local health = FARM.health()
                local cashedOut = health ~= nil and health > 0
                REPORT.finishRun(not cashedOut, cashedOut)
            end
        end
        FARM.setStatus(watchdogRejoin and "Dead, the watchdog will rejoin your server" or "Dead, staying here (teleport to lobby is off)")
        return
    end

    if HYBRID.on() then
        if FARM.deathWaiting(now) then return end
        if now < (R.DeathTeleportAt or 0) then return end
        R.DeathTeleportAt = now + R.DeathTeleportEvery
        FARM.writeResume()
        local sent = HYBRID.fire(HYBRID.remote("Teleport"))
        FARM.debugNote(sent and "dead, sent Teleport to go back to the lobby" or "dead, Teleport remote failed, retrying")
        FARM.setStatus("Dead, teleporting to lobby")
        return
    end

    if not R.DeathSince then FARM.deathWaiting(now) end
    if FARM.runSized(leave) then
        if R.deathClick.stage == 0 and FARM.deathWaiting(now) then return end
        if R.deathClick.stage == 0 then
            FARM.writeResume()
        end
        FARM.runDeathClick(now, leave, "Leaving to lobby", 3, 0.5)
        return
    end

    local death = gui and gui:FindFirstChild("DeathGui")
    local skip = death and death:FindFirstChild("SkipButton")
    local spectate = death and death:FindFirstChild("SpectateButton")

    if not R.skipped and FARM.runSized(skip) then
        if FARM.runDeathClick(now, skip, "Dead, skipping results", 0.5) then
            R.skipped = true
        end
        return
    end

    if spectate then
        FARM.runDeathClick(now, spectate, "Dead, opening spectate", 2.5, 0.5)
        return
    end

    FARM.setStatus("Dead, waiting for results")
end

function FARM.readyButton()
    local gui = UI.playerGui()
    local screen = gui and gui:FindFirstChild("ScreenGui")
    local selection = screen and screen:FindFirstChild("SelectionFrame")
    local margin = selection and selection:FindFirstChild("Margin")
    local bottom = margin and margin:FindFirstChild("BottomFrame")
    local status = bottom and bottom:FindFirstChild("ReadyStatus")
    local button = status and status:FindFirstChild("ReadyUp")
    if not button then
        return nil, 0
    end

    local ok, size = pcall(function()
        return FARM.guiSize(button)
    end)

    if not ok or not size then
        return nil, 0
    end

    return button, size.X
end

function FARM.roundCountdown()
    local R = FARM.RUN
    local label = R.startLabel

    if not (label and label.Parent) then
        local gui = UI.playerGui()
        local screen = gui and gui:FindFirstChild("ScreenGui")
        local selection = screen and screen:FindFirstChild("SelectionFrame")
        if not selection then
            return nil
        end

        for _, descendant in ipairs(selection:GetDescendants()) do
            if descendant.Name == "GameStarting" then
                label = descendant
                R.startLabel = descendant
                break
            end
        end
    end

    if not label then
        return nil
    end

    local ok, text = pcall(function()
        return label.Text
    end)

    if not ok or type(text) ~= "string" then
        return nil
    end

    return tonumber(string.match(text, "(%d+)"))
end

function FARM.runCards()
    local gui = UI.playerGui()
    local screen = gui and gui:FindFirstChild("HUD")
    local frame = screen and screen:FindFirstChild("VoteFrame")
    local cards = {}
    if not frame then
        return cards
    end
    frame = frame:FindFirstChild("Margin") or frame

    for _, child in ipairs(frame:GetChildren()) do
        if child.ClassName == "TextButton" and child.Name ~= "Template" and child.Name ~= "FancyTemplate" and child.Name ~= "LabsTemplate" then
            local object = child:FindFirstChild("Object")
            local module = object and STRINGS.read(object) or ""
            local lowered = string.lower(tostring(module))
            if lowered == "" or lowered == "none" then
                module = child.Name
            end
            local okModule = type(module) == "string" and module ~= ""
            local holder = child:FindFirstChild("Holder")
            local label = holder and holder:FindFirstChild("ItemName")
            local okTitle, title = pcall(function()
                return label.Text
            end)
            local okRect, size, position = pcall(function()
                return FARM.guiSize(child), child.AbsolutePosition
            end)

            if okModule and type(module) == "string" and module ~= "" and okRect and size and position and size.X > 0 then
                cards[#cards + 1] = {
                    button = child,
                    module = module,
                    title = (okTitle and type(title) == "string") and title or "",
                    signature = size.X + size.Y + position.X + position.Y,
                }
            end
        end
    end

    return cards
end

function FARM.runCardScore(card)
    local module = string.lower(card.module)
    local title = string.lower(card.title)
    local joined = string.gsub(module .. "|" .. title, "[%s_%-]", "")

    if module == "dylefloor" or title == "time's up" then
        return SETTINGS.farmDyleOnly and 1000 or -50
    end

    if string.find(joined, "keepgoing", 1, true) then
        return SETTINGS.farmKeepGoing and 100 or -100
    end
    if string.find(joined, "cashout", 1, true) then
        return SETTINGS.farmKeepGoing and -100 or 100
    end
    if module == "machine" or title == "tech savvy" then
        return 4
    end
    if string.find(joined, "allornothing", 1, true) then
        local _, maxHearts = FARM.health()
        if maxHearts and maxHearts > 0 and maxHearts < 5 then return 3.5 end
        return 0
    end
    if string.find(joined, "autopilot", 1, true) then
        return 3.25
    end
    if string.find(module, "^itemrarity") or title == "avaricious" or title == "covetous" then
        return 3
    end
    if module == "pipingtape" or title == "piping tape" then
        return 2
    end
    return 1
end

function FARM.runVote(now)
    local R = FARM.RUN
    local cards = UI.infoValue("CardVoting", 0.1) == true and FARM.runCards() or {}

    if #cards == 0 then
        if R.voteClick.stage == 2 then
            pcall(mouse1release)
        end
        R.voteClick.stage = 0
        R.voteClicked = false
        R.voteSignature = 0
        R.voteSteady = 0
        return false
    end

    if R.voteClicked then
        return false
    end

    local info = UI.info()
    local folder = info and info:FindFirstChild("CardVote")
    local okAnnounce, announce = pcall(function() return folder:GetAttribute("Announcement") end)
    if okAnnounce and announce == true then
        R.voteSignature = 0
        FARM.setStatus("Waiting for cards")
        return true
    end

    local best
    local signature = 0
    for _, card in ipairs(cards) do
        signature = signature + card.signature
        if not best or FARM.runCardScore(card) > FARM.runCardScore(best) then
            best = card
        end
    end

    local label = best.title ~= "" and best.title or best.module

    if R.voteClick.stage == 0 then
        if math.abs(signature - R.voteSignature) > 1 then
            R.voteSignature = signature
            R.voteSteady = now
            FARM.setStatus("Waiting for cards")
            return true
        end

        if now - R.voteSteady < R.CARD_STEADY then
            FARM.setStatus("Waiting for cards")
            return true
        end

        FARM.runRmb(false)
        FARM.runHoldW(false)
        FARM.setStatus("Voting " .. label)
        if R.voteNoted ~= R.voteSteady then
            R.voteNoted = R.voteSteady
            local Seen = {}
            for _, card in ipairs(cards) do Seen[#Seen + 1] = string.format("%s/%q=%d", card.module, card.title, FARM.runCardScore(card)) end
            FARM.debugNote("card vote: " .. table.concat(Seen, ", ") .. " -> " .. label)
        end
    end

    if HYBRID.on() then
        R.voteClicked = HYBRID.vote(best.button.Name)
        if R.voteClicked then FARM.setStatus("Voted " .. label) end
        return true
    end

    if FARM.clickStep(R.voteClick, now, best.button, 0.5) then
        R.voteClicked = true
        FARM.setStatus("Voted " .. label)
    end

    return true
end

function FARM.runReady(now)
    local R = FARM.RUN
    local seconds = UI.infoValue("GameStarted", 0.1) ~= true and FARM.roundCountdown() or nil

    if not seconds or seconds <= 0 then
        R.readyClicked = false
        R.readyClick.stage = 0
        R.readyWidth = 0
        R.readySteady = 0
        return false
    end

    local button, width = FARM.readyButton()

    if not button or width <= 0 then
        R.readyClicked = false
        R.readyClick.stage = 0
        R.readyWidth = 0
        R.readySteady = 0
        return false
    end

    if R.readyClicked then
        FARM.setStatus("Waiting for the round")
        return true
    end

    if math.abs(width - R.readyWidth) > 1 then
        R.readyWidth = width
        R.readySteady = now
        FARM.setStatus("Waiting for Ready Up")
        return true
    end

    if now - R.readySteady < R.READY_STEADY then
        FARM.setStatus("Waiting for Ready Up")
        return true
    end

    if HYBRID.on() then
        FARM.setStatus("Pressing Ready Up")
        R.readyClicked = HYBRID.ready()
        return true
    end

    if R.readyClick.stage == 0 then
        FARM.setStatus("Pressing Ready Up")
    end

    if FARM.clickStep(R.readyClick, now, button, 1.5) then
        R.readyClicked = true
    end

    return true
end

FARM.RANGED = {Twisteds = {GoobMonster = 69, ScrapsMonster = 86.25}, Every = 0.05}

function FARM.rangedSight(root, now)
    local R, G = FARM.RUN, FARM.RANGED
    if G.At and now - G.At < G.Every then return G.Hit end
    G.At = now
    local hit
    pcall(function()
        local eye, walls, Ignore, myName
        for _, entry in ipairs(ABILITY.list) do
            local range = entry.active and G.Twisteds[entry.name]
            local monster = range and entry.model
            if monster and not FARM.runPassive(monster) then
                if not eye then
                    eye = root.Position
                    walls = FARM.runRayWorks(root, R.phase == "hide")
                    myName = LocalPlayer.Name
                end
                local T = FARM.twisted(monster)
                local part = T and T.Part
                local position = part and part.Position
                local reach = position and (eye - position).Magnitude
                if reach and reach < range then
                    local target = FARM.twistedTarget(T)
                    local why
                    if target == myName then
                        why = "winds up its ability at you"
                    elseif target == nil then
                        local clear = reach < R.CLOSE_RADIUS or not walls
                        if not clear then
                            if not Ignore then
                                local map = UI.map()
                                Ignore = {map and map:FindFirstChild("Monsters"), workspace:FindFirstChild("InGamePlayers"), workspace:FindFirstChild("Decoys")}
                            end
                            local okRay, blocked = pcall(function()
                                local point = FARM.rayFirst(position, eye, Ignore)
                                return point ~= nil and (point - position).Magnitude < reach - 1
                            end)
                            clear = okRay and not blocked
                        end
                        if clear then why = "winds up its ability with a clear ray to you" end
                    end
                    if why and (not hit or reach < hit.Distance) then hit = {Name = FARM.twistedLabel(entry.name), Position = position, Distance = reach, Why = why} end
                end
            end
        end
    end)
    G.Hit = hit
    return hit
end

function FARM.runAuraGuard(now, root, character)
    local R = FARM.RUN
    local phase = R.phase
    if phase == "dive" or phase == "hide" or phase == "flee" or phase == "sacrifice" or phase == "waitFloor" or phase == "idle" then return false end
    if FARM.runSafeInElevator(character) then return false end
    if phase == "toElevator" and FARM.elevatorReopened() then return false end
    local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
    local p = root.Position
    for _, Threat in ipairs(FARM.frameThreats(root, now)) do
        local distance = FARM.flatDistance(p, Threat.Position)
        if Threat.Name ~= "Hazard" and distance < Threat.Kill + aura then
            FARM.debugNote(string.format("aura guard: %s at %.1f studs is inside its kill %.1f + aura %.1f during phase %s, diving", tostring(Threat.Name), distance, Threat.Kill, aura, tostring(phase)))
            FARM.runRmb(false)
            if R.current and FARM.runEngagedBy(R.current) == LocalPlayer.Name then
                R.leaveAt = 0
                FARM.runLeaveMachine(now)
            end
            R.collect, R.research = nil, nil
            FARM.runDive(root, now, tostring(Threat.Name) .. " touched the avoid aura, diving")
            return true
        end
    end
    local Ranged = FARM.rangedSight(root, now)
    if Ranged then
        FARM.debugNote(string.format("ranged guard: %s %s at %.0f studs, diving during phase %s", Ranged.Name, Ranged.Why, Ranged.Distance, tostring(phase)))
        FARM.runRmb(false)
        if R.current and FARM.runEngagedBy(R.current) == LocalPlayer.Name then
            R.leaveAt = 0
            FARM.runLeaveMachine(now)
        end
        R.collect, R.research = nil, nil
        FARM.runDive(root, now, Ranged.Name .. " can use its ability on you, diving")
        return true
    end
    return false
end

function FARM.stepToward(now, root, camera, goal, face, pace, reach)
    local R = FARM.RUN
    if PLACE_MODE == "main" and FARM.blockedWrite(goal, "step goal") then
        FARM.runHoldW(false)
        return true
    end
    FARM.runCollide(false)
    FARM.runFreeze(root)
    local p = FARM.runPathPosition(root)
    local flat = Vector3.new(goal.X - p.X, 0, goal.Z - p.Z)
    if flat.Magnitude < 0.5 then
        FARM.runHoldW(false)
        FARM.runLook(camera, root, face or goal)
        return true
    end
    local step = math.min(FARM.stepLength(now) * (pace or 1), flat.Magnitude)
    R.Stat.Wrote = R.Stat.Wrote + step
    local direction = FARM.runSteer(root, flat.Unit, now, goal)
    FARM.runHoldW(true)
    FARM.runLook(camera, root, face or (p + direction * 10))
    local y = p.Y
    local ground = FARM.runGroundY(p.X, p.Y, p.Z, reach or 0)
    local up = FARM.runGroundY(p.X + direction.X * step, p.Y, p.Z + direction.Z * step, R.StepUp)
    if up and up > p.Y + 0.2 and up - p.Y <= R.StepUp then ground = math.max(ground or up, up) end
    if ground then
        local limit = FARM.stepLength(now)
        y = p.Y + math.clamp(ground - p.Y, -limit, limit)
    end
    local target = Vector3.new(p.X + direction.X * step, y, p.Z + direction.Z * step)
    FARM.setRootPosition(root, target)
    R.TravelLast, R.TravelLastAt = target, tick()
    return false
end

FARM.CAGE = {NoLure = {GoobMonster = true, ScrapsMonster = true}, Every = 0.5, ScanAt = 0, State = nil, Site = nil, Lure = nil, Skip = {}, Notice = 22, NoticeWait = 15, SeeWait = 4.5, SkipFor = 20, LostWait = 3, Near = 6, CloseHold = 3, Far = 26, FarHold = 6, FollowWait = 3, StaleFor = 2.5, Bait = 13, Guard = 4, ThreatGuard = 20, LethalGuard = 20, ThreatRoom = 8, Open = nil, Track = {}, TrackPruneAt = 0, MotionMax = 60, ComeSpeed = 7, ComeHold = 0.25, ComeRange = 50, AwaySpeed = 4, AwayHold = 1, Dodge = 18, DodgeHold = 6, DodgeStep = 12, DodgeAway = 0.3, DodgeTurns = {0, 25, -25, 50, -50, 75, -75, 100, -100, 125, -125}, PressExtra = 6, SwitchGap = 6, SwitchRange = 80, PaceNear = 12, PaceMin = 0.5}

FARM.LEAD = {Step = 9, Lift = 0.5, Margin = 1, Every = 0.25, SightBonus = 12, Grid = 6, Tabu = 5, TabuKeep = 40, RouteGrid = 4, RouteMax = 6000, RouteGreed = 1, RouteChunk = 400, Ahead = 12, Regoal = 6, Turns = {0, 25, -25, 50, -50, 75, -75, 105, -105, 140, -140, 180}}

function FARM.leadVisit(Visited, position)
    local L = FARM.LEAD
    local key = math.floor(position.X / L.Grid) .. ":" .. math.floor(position.Z / L.Grid)
    if Visited[key] then return end
    Visited[key] = true
    table.insert(Visited, key)
    if #Visited > L.TabuKeep then Visited[table.remove(Visited, 1)] = nil end
end

function FARM.leadHits(Entry, a, b, margin)
    local ax, ay, az = a.X - Entry.Ox, a.Y - Entry.Oy, a.Z - Entry.Oz
    local bx, by, bz = b.X - Entry.Ox, b.Y - Entry.Oy, b.Z - Entry.Oz
    local first, last = 0, 1
    local function slab(ux, uy, uz, half)
        local extent = half + (math.abs(uy) < 0.7 and margin or 0)
        local from = ax * ux + ay * uy + az * uz
        local delta = bx * ux + by * uy + bz * uz - from
        if math.abs(delta) < 1e-6 then return math.abs(from) <= extent end
        local enter, leave = (-extent - from) / delta, (extent - from) / delta
        if enter > leave then enter, leave = leave, enter end
        if enter > first then first = enter end
        if leave < last then last = leave end
        return first <= last
    end
    return slab(Entry.Xx, Entry.Xy, Entry.Xz, Entry.Hx) and slab(Entry.Yx, Entry.Yy, Entry.Yz, Entry.Hy) and slab(Entry.Zx, Entry.Zy, Entry.Zz, Entry.Hz)
end

function FARM.leadObstacle(cf, size)
    local R = FARM.RUN
    local Cells = R.LeadCells
    if not Cells then return end
    local limit = R.CoverMaxSize
    if not (size.X <= limit and size.Y <= limit and size.Z <= limit) then return end
    local origin, right, up, look = cf.Position, cf.RightVector, cf.UpVector, cf.LookVector
    local Entry = {
        Ox = origin.X, Oy = origin.Y, Oz = origin.Z,
        Xx = right.X, Xy = right.Y, Xz = right.Z,
        Yx = up.X, Yy = up.Y, Yz = up.Z,
        Zx = -look.X, Zy = -look.Y, Zz = -look.Z,
        Hx = size.X / 2, Hy = size.Y / 2, Hz = size.Z / 2,
    }
    local cell = R.CoverCell
    local reach = math.sqrt(Entry.Hx * Entry.Hx + Entry.Hz * Entry.Hz + Entry.Hy * Entry.Hy)
    for cx = math.floor((Entry.Ox - reach) / cell), math.floor((Entry.Ox + reach) / cell) do
        for cz = math.floor((Entry.Oz - reach) / cell), math.floor((Entry.Oz + reach) / cell) do
            local key = cx .. ":" .. cz
            local List = Cells[key]
            if not List then
                List = {}
                Cells[key] = List
            end
            table.insert(List, Entry)
        end
    end
end

function FARM.leadBlocked(a, b, margin)
    local R = FARM.RUN
    local Cells, cell = R.LeadCells or R.CoverCells, R.CoverCell
    if not Cells then return nil end
    local dx, dz = b.X - a.X, b.Z - a.Z
    local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dz * dz) / (cell * 0.5)))
    local Seen = {}
    for i = 0, steps do
        local t = i / steps
        local key = math.floor((a.X + dx * t) / cell) .. ":" .. math.floor((a.Z + dz * t) / cell)
        if not Seen[key] then
            Seen[key] = true
            for _, Entry in ipairs(Cells[key] or {}) do
                if not Seen[Entry] then
                    Seen[Entry] = true
                    if FARM.leadHits(Entry, a, b, margin) then return Entry end
                end
            end
        end
    end
    return nil
end

function FARM.leadFree(x, y, z, margin)
    local R = FARM.RUN
    local Cells = R.LeadCells or R.CoverCells
    for _, Entry in ipairs(Cells[math.floor(x / R.CoverCell) .. ":" .. math.floor(z / R.CoverCell)] or {}) do
        local dx, dy, dz = x - Entry.Ox, y - Entry.Oy, z - Entry.Oz
        if math.abs(dx * Entry.Xx + dy * Entry.Xy + dz * Entry.Xz) <= Entry.Hx + (math.abs(Entry.Xy) < 0.7 and margin or 0)
            and math.abs(dx * Entry.Yx + dy * Entry.Yy + dz * Entry.Yz) <= Entry.Hy + (math.abs(Entry.Yy) < 0.7 and margin or 0)
            and math.abs(dx * Entry.Zx + dy * Entry.Zy + dz * Entry.Zz) <= Entry.Hz + (math.abs(Entry.Zy) < 0.7 and margin or 0) then
            return false
        end
    end
    return true
end

function FARM.leadRoute(from, goal)
    local L, R = FARM.LEAD, FARM.RUN
    if not (R.LeadCells or R.CoverCells) then return nil end
    local size, y = L.RouteGrid, from.Y + L.Lift
    local sx, sz = math.floor(from.X / size + 0.5), math.floor(from.Z / size + 0.5)
    local gx, gz = math.floor(goal.X / size + 0.5), math.floor(goal.Z / size + 0.5)
    local Free, Cost, Parent, Heap = {}, {}, {}, {}
    local function key(x, z) return x * 100000 + z end
    local function free(x, z)
        local k = key(x, z)
        local value = Free[k]
        if value == nil then
            value = FARM.leadFree(x * size, y, z * size, L.Margin)
            Free[k] = value
        end
        return value
    end
    local function push(item)
        table.insert(Heap, item)
        local i = #Heap
        while i > 1 do
            local up = i // 2
            if Heap[up][1] <= Heap[i][1] then break end
            Heap[up], Heap[i] = Heap[i], Heap[up]
            i = up
        end
    end
    local function pop()
        local top = Heap[1]
        local last = table.remove(Heap)
        if #Heap > 0 then
            Heap[1] = last
            local i = 1
            while true do
                local left, right, small = i * 2, i * 2 + 1, i
                if Heap[left] and Heap[left][1] < Heap[small][1] then small = left end
                if Heap[right] and Heap[right][1] < Heap[small][1] then small = right end
                if small == i then break end
                Heap[small], Heap[i] = Heap[i], Heap[small]
                i = small
            end
        end
        return top
    end
    local start = key(sx, sz)
    Cost[start] = 0
    push({math.sqrt((gx - sx) ^ 2 + (gz - sz) ^ 2), sx, sz})
    local expanded, found = 0, nil
    while #Heap > 0 and expanded < L.RouteMax do
        local item = pop()
        local x, z = item[2], item[3]
        local here = key(x, z)
        if x == gx and z == gz then found = here break end
        expanded += 1
        if expanded % L.RouteChunk == 0 and coroutine.isyieldable() then task.wait() end
        for dx = -1, 1 do
            for dz = -1, 1 do
                if dx ~= 0 or dz ~= 0 then
                    local nx, nz = x + dx, z + dz
                    if free(nx, nz) and (dx == 0 or dz == 0 or (free(x + dx, z) and free(x, z + dz))) then
                        local nk = key(nx, nz)
                        local cost = Cost[here] + ((dx ~= 0 and dz ~= 0) and 1.414 or 1)
                        if not Cost[nk] or cost < Cost[nk] then
                            Cost[nk], Parent[nk] = cost, here
                            push({cost + L.RouteGreed * math.sqrt((gx - nx) ^ 2 + (gz - nz) ^ 2), nx, nz})
                        end
                    end
                end
            end
        end
    end
    if not found then return nil, expanded end
    local Route = {}
    local k = found
    while k do
        local x = k // 100000
        local z = k - x * 100000
        if z > 50000 then x, z = x + 1, z - 100000 end
        table.insert(Route, 1, Vector3.new(x * size, from.Y, z * size))
        k = Parent[k]
    end
    Route[#Route] = goal
    return Route, expanded
end

function FARM.leadAhead(p, Route, index)
    local L = FARM.LEAD
    local lift = Vector3.new(0, L.Lift, 0)
    local best = index
    for i = index, #Route do
        if FARM.flatDistance(p, Route[i]) > L.Ahead then break end
        if not FARM.leadBlocked(p + lift, Route[i] + lift, L.Margin) then best = i end
    end
    for i = index, #Route do
        if FARM.flatDistance(p, Route[i]) < L.RouteGrid then index = i end
    end
    return Route[best], math.max(index, 1)
end

function FARM.leadFollow(Holder, field, p, lure, goal, now, routed)
    local L = FARM.LEAD
    local Lead = Holder[field]
    if not Lead or FARM.flatDistance(Lead.Goal, goal) > L.Regoal then
        Lead = {Goal = goal, Visited = {}, Index = 1, At = 0}
        Holder[field] = Lead
        if routed then
            task.spawn(function()
                local ok, Route = pcall(FARM.leadRoute, p, goal)
                Lead.Route = ok and Route or false
            end)
        end
    end
    if not Lead.Point or now - Lead.At >= L.Every then
        local sub = goal
        if Lead.Route then sub, Lead.Index = FARM.leadAhead(p, Lead.Route, Lead.Index) end
        FARM.leadVisit(Lead.Visited, p)
        Lead.Point = FARM.leadGoal(p, lure, sub, Lead.Visited)
        Lead.At = now
    end
    return Lead.Point
end

function FARM.leadGoal(p, lure, goal, Visited)
    local L = FARM.LEAD
    if not (FARM.RUN.LeadCells or FARM.RUN.CoverCells) then return goal, nil end
    local flat = Vector3.new(goal.X - p.X, 0, goal.Z - p.Z)
    local distance = flat.Magnitude
    if distance < 1 then return goal, nil end
    local lift = Vector3.new(0, L.Lift, 0)
    local eye = lure + lift
    local base = flat.Unit
    local reach = math.min(L.Step, distance)
    local best, bestScore, bestSight
    for _, turn in ipairs(L.Turns) do
        local angle = math.rad(turn)
        local c, s = math.cos(angle), math.sin(angle)
        local spot = Vector3.new(p.X + (base.X * c - base.Z * s) * reach, p.Y, p.Z + (base.X * s + base.Z * c) * reach)
        if not FARM.leadBlocked(p + lift, spot + lift, L.Margin) then
            local sight = not FARM.leadBlocked(eye, spot + lift, 0)
            local score = distance - FARM.flatDistance(spot, goal) + (sight and L.SightBonus or 0)
            if Visited and Visited[math.floor(spot.X / L.Grid) .. ":" .. math.floor(spot.Z / L.Grid)] then score = score - L.Tabu end
            if not bestScore or score > bestScore then best, bestScore, bestSight = spot, score, sight end
        end
    end
    return best or goal, bestSight
end

FARM.CAGE_TEXT = {Every = 0.1, Until = 0, Text = ""}

function FARM.cageText()
    local now = tick()
    local C = FARM.CAGE_TEXT
    if now < C.Until then return C.Text end
    C.Until = now + C.Every
    local Label = UI.find("HUD.MachineCount", function()
        local Gui = UI.playerGui()
        local Node = Gui and Gui:FindFirstChild("HUD")
        for _, name in ipairs({"Topbar", "FloorStatus", "MachineCount"}) do
            Node = Node and Node:FindFirstChild(name)
        end
        return Node
    end)
    local ok, text = pcall(function() return Label.Text end)
    C.Text = ok and type(text) == "string" and text or ""
    return C.Text
end

function FARM.cageState()
    local Room = UI.map()
    local Folder = Room and Room:FindFirstChild("CageCaptureSites")
    if not Folder then return nil end
    local Open, Free, total = {}, {}, 0
    for _, Site in ipairs(Folder:GetChildren()) do
        if Site.Name == "CageSite" then
            total = total + 1
            local Pad = Site:FindFirstChild("Dress")
            local ok, position = pcall(function() return Pad.Position end)
            local caged = false
            for _, Child in ipairs(Site:GetChildren()) do
                if Child.Name:match("^CagedTwisted_") then caged = true break end
            end
            if ok and position and not caged then
                local Entry = {Site = Site, Position = position}
                table.insert(Free, Entry)
                if not Site:FindFirstChild("Cage") then table.insert(Open, Entry) end
            end
        end
    end
    local C = FARM.CAGE
    if C.CountRoom ~= Room then C.CountRoom, C.Needed, C.LastText, C.PresetNoted = Room, nil, nil, nil end
    local text = FARM.cageText()
    local filled, needed = text:match("(%d+)%s*/%s*(%d+)")
    filled, needed = tonumber(filled), tonumber(needed)
    if needed then C.Needed = needed end
    needed = needed or C.Needed
    filled = filled or (total - #Free)
    local counted = filled ~= nil and needed ~= nil and filled >= needed
    if #Open == 0 and #Free > 0 and not counted then
        Open = Free
        if not C.PresetNoted then
            C.PresetNoted = true
            FARM.debugNote(string.format("cage floor: all %d cage sites already have a Cage but nothing is caught, luring to them anyway", #Free))
        end
    end
    if text ~= C.LastText then
        C.LastText = text
        FARM.debugNote(string.format("cage HUD text: %q (%d of %d cages open)", text, #Open, total))
    end
    local done = #Free == 0 or FARM.elevatorReopened() or counted
    local wanted = text:match("^Bring (.-)%s*%(%d") or text:match("mark has moved to (.-)%.?%s*$")
    return {Open = Open, Total = total, Filled = filled, Needed = needed, Done = done, Wanted = wanted}
end

function FARM.cageWanted(Monster, State, byName)
    if byName then return FARM.twistedLabel(Monster.Name) == State.Wanted end
    return Monster:FindFirstChild("TargetHighlight") ~= nil
end

function FARM.cageMarkCheck(Monsters, State)
    local C = FARM.CAGE
    local Lit = {}
    for _, Monster in ipairs(FARM.monsterList(Monsters)) do
        if Monster:FindFirstChild("TargetHighlight") then table.insert(Lit, FARM.twistedLabel(Monster.Name)) end
    end
    local key = tostring(State.Wanted) .. "|" .. table.concat(Lit, ",")
    if key == C.MarkKey then return end
    C.MarkKey = key
    local agree = #Lit == 1 and Lit[1] == State.Wanted
    FARM.debugNote(string.format("cage mark: HUD says %s, highlight on %s%s", tostring(State.Wanted or "nothing"), #Lit > 0 and table.concat(Lit, ", ") or "none", (State.Wanted and #Lit > 0 and not agree) and " (MISMATCH)" or ""))
end

function FARM.cageOpen()
    if not SETTINGS.farmCages or PLACE_MODE ~= "main" then return false end
    local State = FARM.CAGE.State
    local Room = UI.map()
    return State ~= nil and not State.Done and Room ~= nil and Room:FindFirstChild("CageCaptureSites") ~= nil
end

function FARM.cageChasing(Monster)
    local ok, value = pcall(function() return Monster:GetAttribute("Chasing") end)
    return ok and value == true
end

function FARM.cageKey(Monster)
    local ok, address = pcall(function() return Monster.Address end)
    return ok and address and tostring(address) or Monster.Name
end

function FARM.cageMotion(now, Entry, p)
    local C = FARM.CAGE
    local key = FARM.cageKey(Entry.Model)
    local Track = C.Track[key]
    local position = Entry.Position
    if not Track or now - Track.At > 1 then
        Track = {Position = position, At = now, Toward = 0}
        C.Track[key] = Track
    elseif now - Track.At >= 0.15 then
        local dt = now - Track.At
        local moveX, moveZ = position.X - Track.Position.X, position.Z - Track.Position.Z
        local toX, toZ = p.X - position.X, p.Z - position.Z
        local toLength = math.sqrt(toX * toX + toZ * toZ)
        if math.sqrt(moveX * moveX + moveZ * moveZ) / dt < C.MotionMax and toLength > 0.1 then
            Track.Toward = (moveX * toX + moveZ * toZ) / toLength / dt
        end
        Track.Position, Track.At = position, now
        if Track.Toward >= C.ComeSpeed then Track.ComingSince = Track.ComingSince or now else Track.ComingSince = nil end
        if Track.Toward <= -C.AwaySpeed then Track.AwaySince = Track.AwaySince or now else Track.AwaySince = nil end
    end
    Track.Seen = now
    Entry.Key = key
    Entry.Toward = Track.Toward
    Entry.Coming = Track.ComingSince ~= nil and now - Track.ComingSince >= C.ComeHold and FARM.flatDistance(p, position) < C.ComeRange
    Entry.Leaving = Track.AwaySince ~= nil and now - Track.AwaySince >= C.AwayHold
end

function FARM.runCage(now, root, camera)
    local R, C = FARM.RUN, FARM.CAGE
    if not SETTINGS.farmCages or PLACE_MODE ~= "main" then return false end
    if R.phase ~= "pick" and R.phase ~= "cage" then return false end
    if FARM.runHazardNear(root.Position, now, nil, false) then
        if R.phase == "cage" then FARM.debugNote("cage lure: hazard near (tendril, Rodger, pumpkin, ichor puddle or snowball), handing over to the hazard flee") end
        return false
    end
    if FARM.elevatorReopened() then
        C.Site, C.Lure = nil, nil
        if R.phase == "cage" then R.phase = "pick" end
        return false
    end
    if now >= C.ScanAt then
        C.ScanAt = now + C.Every
        C.State = FARM.cageState()
        local open = C.State and #C.State.Open or nil
        if C.Open and open and open < C.Open then FARM.debugNote(string.format("cage filled, %d open left, counter %s/%s", open, tostring(C.State.Filled), tostring(C.State.Needed))) end
        C.Open = open
        local Caged = {}
        local Sites = UI.map() and UI.map():FindFirstChild("CageCaptureSites")
        for _, Site in ipairs(Sites and Sites:GetChildren() or {}) do
            for _, Child in ipairs(Site:GetChildren()) do
                local name = Child.Name:match("^CagedTwisted_(.+)$")
                if name then Caged[name] = true end
            end
        end
        C.Caged = Caged
        if C.Lure and C.Lure.Name and Caged[C.Lure.Name] then
            FARM.debugNote(string.format("cage lure: %s is caged now, picking the next twisted", FARM.twistedLabel(C.Lure.Name)))
            C.Lure = nil
        end
    end
    local State = C.State
    if not State or State.Done then
        C.Site, C.Lure = nil, nil
        return false
    end
    local p = FARM.runPathPosition(root)
    if C.Site and not FARM.instanceLive(C.Site, "Site") then C.Site = nil end
    local siteOpen = false
    if C.Site and C.Site.Site.Parent then
        for _, Entry in ipairs(State.Open) do
            if Entry.Site == C.Site.Site then siteOpen = true break end
        end
    end
    if not siteOpen then
        C.Site = nil
        for _, Entry in ipairs(State.Open) do
            if not C.Site or FARM.flatDistance(p, Entry.Position) < FARM.flatDistance(p, C.Site.Position) then C.Site = Entry end
        end
        C.Lure = nil
    end
    local Room = UI.map()
    local Monsters = Room and Room:FindFirstChild("Monsters")
    if not (C.Site and Monsters) then return false end
    local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
    local List, wantedFloor, byName = {}, State.Wanted ~= nil, false
    if State.Wanted then
        for _, Monster in ipairs(FARM.monsterList(Monsters)) do
            if FARM.twistedLabel(Monster.Name) == State.Wanted then byName = true end
        end
    end
    for _, Monster in ipairs(FARM.monsterList(Monsters)) do
        local wanted = FARM.cageWanted(Monster, State, byName)
        if (C.Caged and C.Caged[Monster.Name]) and not wanted then
        elseif wanted or (not R.IGNORE_BODY[Monster.Name] and not FARM.runPassive(Monster, true)) then
            local T = FARM.twisted(Monster)
            local ok, position = pcall(function() return T.Part.Position end)
            if ok and position then
                local Entry = {Model = Monster, Position = position, Kill = R.KillRadius[Monster.Name] or R.KillDefault, Chasing = FARM.runSawYou(Monster), Wanted = wanted}
                FARM.cageMotion(now, Entry, p)
                Entry.Chasing = Entry.Chasing or Entry.Coming
                table.insert(List, Entry)
                wantedFloor = wantedFloor or wanted
            end
        end
    end
    if now >= C.TrackPruneAt then
        C.TrackPruneAt = now + 5
        for key, Track in pairs(C.Track) do
            if now - Track.Seen > 5 then C.Track[key] = nil end
        end
    end
    if wantedFloor ~= C.WantedFloor then
        C.WantedFloor = wantedFloor
        if wantedFloor then FARM.debugNote("cage experiment: Wanted, only luring " .. tostring(State.Wanted or "the marked Twisted")) end
    end
    if wantedFloor or State.Wanted then FARM.cageMarkCheck(Monsters, State) end
    local Lure
    for _, Entry in ipairs(List) do
        if C.Lure and Entry.Model == C.Lure.Model and (Entry.Wanted or not wantedFloor) and (Entry.Wanted or not C.NoLure[Entry.Model.Name]) then Lure = Entry end
    end
    if not wantedFloor then
        local chaser, nearest
        for _, Entry in ipairs(List) do
            local distance = FARM.flatDistance(p, Entry.Position)
            if Entry.Chasing and not C.NoLure[Entry.Model.Name] and distance < C.SwitchRange and (not nearest or distance < nearest) then chaser, nearest = Entry, distance end
        end
        local current = Lure and Lure.Chasing and FARM.flatDistance(p, Lure.Position) or nil
        if chaser and chaser ~= Lure and (not current or nearest < current - C.SwitchGap) then
            FARM.debugNote(string.format("cage lure: switching to %s, it is already after you (%.0f studs)", FARM.twistedLabel(chaser.Model.Name), nearest))
            Lure = chaser
            C.Lure = {Model = chaser.Model, Name = chaser.Model.Name, Since = now, ChasedAt = nil}
        end
    end
    if not Lure then
        C.Lure = nil
        for _, Entry in ipairs(List) do
            if (Entry.Wanted or not wantedFloor) and (Entry.Wanted or not C.NoLure[Entry.Model.Name]) and not (C.Skip[Entry.Key] and now < C.Skip[Entry.Key] and not wantedFloor) then
                local score = Entry.Chasing and -1000 or FARM.flatDistance(C.Site.Position, Entry.Position)
                if not Lure or score < Lure.Score then
                    Lure = Entry
                    Lure.Score = score
                end
            end
        end
        if not Lure then return false end
        C.Lure = {Model = Lure.Model, Name = Lure.Model.Name, Since = now, ChasedAt = nil}
    end
    local Others = {}
    for _, Entry in ipairs(List) do
        if Entry ~= Lure then table.insert(Others, Entry) end
    end
    local function room(spot)
        local best = math.huge
        for _, Entry in ipairs(Others) do best = math.min(best, FARM.flatDistance(spot, Entry.Position) - Entry.Kill - aura) end
        return best
    end
    if FARM.flatDistance(p, Lure.Position) < Lure.Kill + aura then
        if R.phase == "cage" then R.phase = "pick" end
        return false
    end
    R.phase = "cage"
    R.current, R.collect, R.research = nil, nil, nil
    local name = FARM.twistedLabel(Lure.Model.Name)
    local site = C.Site.Position
    local distance = FARM.flatDistance(p, Lure.Position)
    local goal, letting, pace, aim
    local Presser
    for _, Entry in ipairs(Others) do
        if Entry.Chasing and FARM.flatDistance(p, Entry.Position) < Entry.Kill + aura + C.Dodge + C.DodgeHold + C.PressExtra then Presser = Entry end
    end
    local seen =(FARM.runSawYou(Lure.Model) and not (C.Lure.StaleUntil and now < C.Lure.StaleUntil)) or Lure.Coming
    if seen then
        if not C.Lure.ChasedAt then
            FARM.debugNote(string.format("cage lure: %s sees you at %.0f studs, leading it (%s)", name, distance, Lure.Coming and string.format("coming at you %.0f studs/s", Lure.Toward) or "chase state"))
            C.Lure.Waiting, C.Lure.WaitBest, C.Lure.WaitAt, C.Lure.Close = nil, nil, nil, nil
        end
        C.Lure.ChasedAt, C.Lure.SeenAt = now, now
        if Lure.Coming then C.Lure.StaleUntil = nil end
    end
    local chased = C.Lure.ChasedAt and now - C.Lure.ChasedAt < C.LostWait
    if chased then
        C.Lure.Since, C.Lure.Arrived, C.Lure.Face = now, nil, nil
        local across = Vector3.new(site.X - Lure.Position.X, 0, site.Z - Lure.Position.Z)
        across = across.Magnitude > 0.1 and across.Unit or Vector3.new(1, 0, 0)
        local side = Vector3.new(-across.Z, 0, across.X)
        local bait, baitRoom
        for _, offset in ipairs({across, (across + side).Unit, (across - side).Unit, side, side * -1}) do
            local spot = site + offset * C.Bait
            local spotRoom = room(spot)
            if not bait or (baitRoom < C.ThreatRoom and spotRoom > baitRoom) then bait, baitRoom = spot, spotRoom end
            if baitRoom >= C.ThreatRoom then break end
        end
        aim = bait
        local close = Lure.Kill + aura + C.Near
        if distance < close or (C.Lure.Close and distance < close + C.CloseHold) then
            C.Lure.Close = true
            local away = Vector3.new(p.X - Lure.Position.X, 0, p.Z - Lure.Position.Z)
            goal = FARM.leadFollow(C.Lure, "LeadAcross", p, Lure.Position, p + (away.Magnitude > 0.1 and away.Unit or across) * 10, now, false)
            FARM.setStatus("Leading " .. name .. " across the cage")
        else
            C.Lure.Close = nil
            if distance > C.Far or (C.Lure.Waiting and distance > C.Far - C.FarHold) then
                if not C.Lure.Waiting or distance < C.Lure.WaitBest - 1 or Lure.Coming then C.Lure.WaitBest, C.Lure.WaitAt = math.min(distance, C.Lure.WaitBest or distance), now end
                C.Lure.Waiting = true
                if now - C.Lure.WaitAt > C.FollowWait or Lure.Leaving then
                    FARM.debugNote(string.format("cage lure: %s is not following (%.0f studs, closest %.0f in the last %.0f s), going back in front of it", name, distance, C.Lure.WaitBest, C.FollowWait))
                    C.Lure.Waiting, C.Lure.WaitBest, C.Lure.WaitAt = nil, nil, nil
                    C.Lure.ChasedAt, C.Lure.Since, C.Lure.Arrived, C.Lure.Face, C.Lure.FaceAt = nil, now, nil, nil, 0
                    C.Lure.StaleUntil = now + C.StaleFor
                    FARM.setStatus(string.format("%s stopped following, going back to it", name))
                    return true
                end
                local lift = Vector3.new(0, FARM.LEAD.Lift, 0)
                if FARM.leadBlocked(Lure.Position + lift, p + lift, 0) then
                    goal = FARM.leadFollow(C.Lure, "LeadSee", p, Lure.Position, Lure.Position, now, true)
                    FARM.setStatus(string.format("Getting back into %s's sight (%d)", name, math.floor(distance)))
                elseif Presser then
                    goal = FARM.leadFollow(C.Lure, "LeadBait", p, Lure.Position, bait, now, true)
                    pace = C.PaceMin
                    FARM.setStatus(string.format("Leading %s to the cage slowly (%d), %s is after you too", name, math.floor(distance), FARM.twistedLabel(Presser.Model.Name)))
                else
                    FARM.setStatus(string.format("Waiting for %s to catch up (%d)", name, math.floor(distance)))
                end
            elseif FARM.flatDistance(p, bait) > 2 then
                C.Lure.Waiting = nil
                goal = FARM.leadFollow(C.Lure, "LeadBait", p, Lure.Position, bait, now, true)
                pace = math.clamp(1 - (distance - C.PaceNear) / (C.Far - C.PaceNear) * (1 - C.PaceMin), C.PaceMin, 1)
                FARM.setStatus("Leading " .. name .. " to the cage")
            else
                C.Lure.Waiting = nil
                FARM.setStatus("Waiting for " .. name .. " to cross the cage")
            end
        end
    else
        if C.Lure.ChasedAt then
            FARM.debugNote(string.format("cage lure: %s lost you at %.0f studs, getting it to see you again", name, distance))
            C.Lure.ChasedAt, C.Lure.Since, C.Lure.Arrived, C.Lure.Face = nil, now, nil, nil
            C.Lure.Waiting, C.Lure.WaitBest, C.Lure.WaitAt, C.Lure.Close = nil, nil, nil, nil
        end
        local T = FARM.twisted(Lure.Model)
        if now >= (C.Lure.FaceAt or 0) then
            C.Lure.FaceAt = now + R.RESEARCH_FACE_REFRESH
            C.Lure.Face = T and T.Part and FARM.runFacePoint({model = Lure.Model, part = T.Part}) or nil
        end
        local instant = FARM.runChaser(Lure.Model)
        local spot, radius = C.Lure.Face, R.RESEARCH_FACE_ARRIVE
        if spot and room(spot) < C.ThreatRoom then spot = nil end
        if not spot then spot, radius = Lure.Position, math.max(instant * R.RESEARCH_SEEN_SCALE, Lure.Kill + aura + 2) end
        aim = spot
        if C.Lure.Arrived and now - C.Lure.Arrived > C.SeeWait then
            if Lure.Wanted then
                FARM.debugNote("cage lure: wanted " .. name .. " did not see you, trying again")
                C.Lure.Arrived, C.Lure.Face, C.Lure.FaceAt, C.Lure.Since = nil, nil, 0, now
            else
                C.Skip[Lure.Key] = now + C.SkipFor
                C.Lure = nil
                FARM.debugNote("cage lure: " .. name .. " never saw you, trying another Twisted")
                return true
            end
        elseif not C.Lure.Arrived and now - C.Lure.Since > C.NoticeWait then
            if Lure.Wanted then
                C.Lure.Since = now
                FARM.debugNote("cage lure: could not reach wanted " .. name .. " yet, still trying")
            else
                C.Skip[Lure.Key] = now + C.SkipFor
                C.Lure = nil
                FARM.debugNote("cage lure: could not reach " .. name .. ", trying another Twisted")
                return true
            end
        end
        if C.Lure and FARM.flatDistance(p, spot) > radius and not C.Lure.Arrived then
            goal = FARM.leadFollow(C.Lure, "LeadFront", p, Lure.Position, spot, now, true)
            FARM.setStatus(string.format("Moving in front of %s so it sees you (%d)", name, math.floor(FARM.flatDistance(p, spot))))
        elseif C.Lure then
            C.Lure.Arrived = C.Lure.Arrived or now
            letting = true
            FARM.setStatus(string.format("Letting %s see you (%.1fs)", name, math.max(C.SeeWait - (now - C.Lure.Arrived), 0)))
        end
    end
    local Threat, threatDistance
    if wantedFloor then
        for _, Entry in ipairs(Others) do
            local gap = FARM.flatDistance(p, Entry.Position)
            local reach = Entry.Kill + aura + C.Dodge + (C.Dodging == Entry.Key and C.DodgeHold or 0)
            if (Entry.Coming or C.Dodging == Entry.Key and Entry.Chasing) and gap < reach and (not threatDistance or gap < threatDistance) then Threat, threatDistance = Entry, gap end
        end
    end
    C.Dodging = Threat and Threat.Key or nil
    local dodgePace
    if Threat and C.Lure then
        local away = Vector3.new(p.X - Threat.Position.X, 0, p.Z - Threat.Position.Z)
        away = away.Magnitude > 0.1 and away.Unit or Vector3.new(1,0,0)
        local dir, turned = away, nil
        local toAim = aim and Vector3.new(aim.X - p.X, 0, aim.Z - p.Z)
        if toAim and toAim.Magnitude > 2 then
            local base = toAim.Unit
            for _, turn in ipairs(C.DodgeTurns) do
                local angle = math.rad(turn)
                local c, s = math.cos(angle), math.sin(angle)
                local tryX, tryZ = base.X * c - base.Z * s, base.X * s + base.Z * c
                if tryX * away.X + tryZ * away.Z >= C.DodgeAway then
                    dir, turned = Vector3.new(tryX, 0, tryZ), turn
                    break
                end
            end
        end
        local threatName = FARM.twistedLabel(Threat.Model.Name)
        if C.DodgeNoted ~= Threat.Key or now - (C.DodgeNotedAt or 0) > 3 then
            C.DodgeNoted, C.DodgeNotedAt = Threat.Key, now
            FARM.debugNote(string.format("cage lure: %s is coming at you (%.0f studs, %.0f studs/s) while luring %s, %s", threatName, threatDistance, Threat.Toward, name, turned and string.format("heading to the %s turned %d degrees", chased and "cage" or "lure", turned) or "no way toward the goal, stepping straight away"))
        end
        local inner = Threat.Kill + aura + C.Dodge
        dodgePace = math.clamp(1 - (threatDistance - inner) / C.DodgeHold * (1 - C.PaceMin), C.PaceMin, 1)
        goal = FARM.leadFollow(C.Lure, "LeadDodge", p, Lure.Position, p + dir * C.DodgeStep, now, false)
        if turned and chased then
            FARM.setStatus(string.format("Leading %s to the cage, keeping away from %s (%d)", name, threatName, math.floor(threatDistance)))
        else
            FARM.setStatus(string.format("Stepping away from %s (%d) while luring %s", threatName, math.floor(threatDistance), name))
        end
    end
    if not goal then
        FARM.runFreeze(root)
        FARM.runHoldW(false)
        if letting then FARM.runFace(camera, root, Lure.Position) else FARM.runLook(camera, root, Lure.Position) end
        return true
    end
    FARM.stepToward(now, root, camera, goal, nil, Threat and dodgePace or pace)
    return true
end

FARM.KITE = {Twisteds = {DandyMonster = true}, Safe = 45, Pass = 6, Flee = 45, EdgeReach = 90, LedgeClose = 30, EdgeFar = 400, FarEvery = 1, FarAt = 0, Hold = 2.5, Noted = nil}

function FARM.kiteHunter(root, any)
    local Room = UI.map()
    local Monsters = Room and Room:FindFirstChild("Monsters")
    if not Monsters then return nil end
    local R = FARM.RUN
    local p = root.Position
    local best
    local Names = FARM.KITE.Twisteds
    if any then
        Names = {}
        for _, Child in ipairs(FARM.monsterList(Monsters)) do Names[Child.Name] = true end
    end
    for name in pairs(Names) do
        local Monster = Monsters:FindFirstChild(name)
        local T = Monster and FARM.twisted(Monster)
        local ok, position = pcall(function() return T.Part.Position end)
        if ok and position and FARM.twistedTarget(T) == LocalPlayer.Name then
            local distance = FARM.flatDistance(p, position)
            if not best or distance < best.Distance then best = {Model = Monster, Position = position, Distance = distance, Kill = R.KillRadius[name] or R.KillDefault, Label = FARM.twistedLabel(name)} end
        end
    end
    return best
end

FARM.REWIRE = {Every = 0.5, ScanAt = 0, Box = nil, Stage = nil, At = 0, Tries = 0, Skip = {}, SkipFor = 25, Guard = 6, Arrive = 5, OpenWait = 3, Settle = 0.6, DoneWait = 14, FirstWait = {2, 3}, FireWait = {0.3, 0.6}, CellWait = {0.1, 0.16}, OpenedAt = nil, MaxIds = 3, RemoteWait = 6, Remote = nil, Busy = false, Count = nil, Warned = false, Opens = 0, Session = nil, SessionOpens = 0, QuitAt = 0, QuitNoted = nil}

function FARM.rewireCount()
    local filled, needed = FARM.cageText():match("Power boxes wired:%s*(%d+)%s*/%s*(%d+)")
    return tonumber(filled), tonumber(needed)
end

function FARM.rewirePanel()
    local Gui = UI.playerGui()
    local Client = Gui and Gui:FindFirstChild("PowerBoxesClient")
    local Panel = Client and Client:FindFirstChild("PowerBoxPanel")
    local Window = Panel and Panel:FindFirstChild("Window")
    return Window and Window:FindFirstChild("Canvas")
end

function FARM.rewireRead(Canvas)
    local Junctions, Others = {}, {}
    for _, Child in ipairs(Canvas:GetChildren()) do
        local name = Child.Name
        if name == "Junction" or name == "RedRing" or name == "Terminal" then
            local ok, position = pcall(function() return Child.AbsolutePosition end)
            if ok and position then
                if name == "Junction" then table.insert(Junctions, position) else table.insert(Others, {Kind = name, Position = position}) end
            end
        end
    end
    if #Junctions < 4 then return nil end
    local function cluster(values)
        table.sort(values)
        local Groups = {}
        for _, value in ipairs(values) do
            local Last = Groups[#Groups]
            if not Last or value - Last.Last > 25 then table.insert(Groups, {Sum = value, Count = 1, Last = value}) else Last.Sum, Last.Count, Last.Last = Last.Sum + value, Last.Count + 1, value end
        end
        local Centers = {}
        for _, Group in ipairs(Groups) do table.insert(Centers, Group.Sum / Group.Count) end
        return Centers
    end
    local jx = {}
    for _, position in ipairs(Junctions) do table.insert(jx, position.X) end
    local Column = cluster(jx)
    local pitch = math.huge
    for i = 2, #Column do pitch = math.min(pitch, Column[i] - Column[i - 1]) end
    if pitch == math.huge or pitch < 10 then return nil end
    local scale = pitch / 85
    local Points = {}
    for _, position in ipairs(Junctions) do table.insert(Points, {Kind = "Junction", X = position.X, Y = position.Y}) end
    for _, Entry in ipairs(Others) do
        local offset = (Entry.Kind == "RedRing" and 21 or 24) * scale
        table.insert(Points, {Kind = Entry.Kind, X = Entry.Position.X + offset, Y = Entry.Position.Y + offset})
    end
    local xs, ys = {}, {}
    for _, Point in ipairs(Points) do table.insert(xs, Point.X) table.insert(ys, Point.Y) end
    local Cols, Rows = cluster(xs), cluster(ys)
    local cols, rows = #Cols, #Rows
    local function nearest(Centers, value)
        local best, index = math.huge, 1
        for i, center in ipairs(Centers) do
            local d = math.abs(center - value)
            if d < best then best, index = d, i end
        end
        return index - 1
    end
    local Puzzle = {Cols = Cols, Rows = Rows, cols = cols, rows = rows, Red = {}, Pairs = {}}
    local Terminals = {}
    for _, Point in ipairs(Points) do
        local cell = nearest(Rows, Point.Y) * cols + nearest(Cols, Point.X)
        if Point.Kind == "RedRing" then Puzzle.Red[cell] = true end
        if Point.Kind == "Terminal" then table.insert(Terminals, cell) end
    end
    if #Terminals < 2 or #Terminals % 2 ~= 0 then return nil end
    for i = 1, #Terminals - 1, 2 do table.insert(Puzzle.Pairs, {A = Terminals[i], B = Terminals[i + 1]}) end
    return Puzzle
end

function FARM.rewireSolve(Puzzle)
    local cols, rows, Red, Pairs = Puzzle.cols, Puzzle.rows, Puzzle.Red, Puzzle.Pairs
    local terminalOf = {}
    for index, Pair in ipairs(Pairs) do terminalOf[Pair.A], terminalOf[Pair.B] = index, index end
    local Used, Solution, steps = {}, {}, 0
    local function free(cell, pair)
        if Red[cell] or Used[cell] then return false end
        local owner = terminalOf[cell]
        return owner == nil or owner == pair
    end
    local function neighbours(cell)
        local c, r = cell % cols, cell // cols
        local List = {}
        if c > 0 then table.insert(List, cell - 1) end
        if c < cols - 1 then table.insert(List, cell + 1) end
        if r > 0 then table.insert(List, cell - cols) end
        if r < rows - 1 then table.insert(List, cell + cols) end
        return List
    end
    local function reachable(pair)
        local Pair = Pairs[pair]
        local Seen, Queue, head = {[Pair.A] = true}, {Pair.A}, 1
        while head <= #Queue do
            local cell = Queue[head]
            head = head + 1
            if cell == Pair.B then return true end
            for _, next in ipairs(neighbours(cell)) do
                if not Seen[next] and free(next, pair) then
                    Seen[next] = true
                    table.insert(Queue, next)
                end
            end
        end
        return false
    end
    local solve
    local function walk(pair, path, cell)
        steps = steps + 1
        if steps > 100000 then return false end
        local Pair = Pairs[pair]
        if cell == Pair.B then
            for later = pair + 1, #Pairs do
                if not reachable(later) then return false end
            end
            Solution[pair] = table.clone(path)
            if solve(pair + 1) then return true end
            Solution[pair] = nil
            return false
        end
        local target = Pair.B
        local Options = neighbours(cell)
        table.sort(Options, function(a, b)
            return math.abs(a % cols - target % cols) + math.abs(a // cols - target // cols) < math.abs(b % cols - target % cols) + math.abs(b // cols - target // cols)
        end)
        for _, next in ipairs(Options) do
            if free(next, pair) then
                Used[next] = true
                table.insert(path, next)
                if walk(pair, path, next) then return true end
                table.remove(path)
                Used[next] = nil
            end
        end
        return false
    end
    solve = function(pair)
        if pair > #Pairs then return true end
        local Pair = Pairs[pair]
        Used[Pair.A] = true
        if walk(pair, {Pair.A}, Pair.A) then return true end
        Used[Pair.A] = nil
        return false
    end
    if not solve(1) then return nil, steps end
    return Solution, steps
end

function FARM.rewireSessions()
    local ok, Found = pcall(findgc, "mechanic", {session = "number"})
    local Seen, Ids = {}, {}
    for _, Entry in ipairs(ok and type(Found) == "table" and Found or {}) do
        local value = type(Entry) == "table" and Entry.key == "session" and tonumber(Entry.value)
        if value and not Seen[value] then
            Seen[value] = true
            table.insert(Ids, value)
        end
    end
    table.sort(Ids, function(a, b) return a > b end)
    if Ids[1] then return {Ids[1]} end
    return Ids
end

function FARM.rewireRemote()
    local W = FARM.REWIRE
    if W.Remote then return W.Remote end
    local Utils = game:GetService("ReplicatedStorage"):FindFirstChild("SharedUtils")
    local Network = Utils and Utils:FindFirstChild("Network")
    local Remote = Network and Network:FindFirstChild("RemoteEvent")
    if Remote then
        W.Remote = Remote
        FARM.debugNote("rewire: found SharedUtils.Network.RemoteEvent, keeping it")
    end
    return Remote
end

function FARM.rewireWaitRemote()
    local W = FARM.REWIRE
    local deadline = tick() + W.RemoteWait
    local Remote = FARM.rewireRemote()
    while not Remote and tick() < deadline do
        task.wait(0.25)
        Remote = FARM.rewireRemote()
    end
    return Remote
end

function FARM.rewireSend(Puzzle, Solution)
    local W = FARM.REWIRE
    W.Busy, W.SentAt = true, nil
    task.spawn(function()
        local ok, problem = pcall(function()
            local Remote = FARM.rewireWaitRemote()
            if not Remote then
                FARM.debugNote(string.format("rewire: SharedUtils.Network.RemoteEvent not found after waiting %d s", W.RemoteWait))
                return
            end
            local started = os.clock()
            local Ids = FARM.rewireSessions()
            FARM.debugNote(string.format("rewire: session scan took %.0f ms, %d session id(s): %s", (os.clock() - started) * 1000, #Ids, table.concat((function()
                local Text = {}
                for _, id in ipairs(Ids) do table.insert(Text, tostring(id)) end
                return Text
            end)(), ", ")))
            if #Ids == 0 then return end
            W.Session, W.SessionOpens = Ids[1], W.Opens
            local sent = 0
            local function random(Range) return Range[1] + math.random() * (Range[2] - Range[1]) end
            local wait = (W.OpenedAt or 0) + random(W.FirstWait) - tick()
            if wait > 0 then task.wait(wait) end
            for index = 1, #Puzzle.Pairs do
                local Path = Solution[index]
                if not Path or not HYBRID.on() or not FARM.rewirePanel() then
                    FARM.debugNote(string.format("rewire: stopped before wire %d (%s)", index, not Path and "no path" or not HYBRID.on() and "Hybrid off" or "panel gone"))
                    break
                end
                if index > 1 then task.wait(random(W.FireWait) + random(W.CellWait) * #Path) end
                for i = 1, math.min(#Ids, W.MaxIds) do
                    if HYBRID.fire(Remote, "PowerBoxWire", Ids[i], nil, {pair = index, cells = table.clone(Path)}) then sent = sent + 1 end
                end
                FARM.debugNote(string.format("rewire: wire %d sent (%d cells: %s), %.2f s after the panel opened", index, #Path, table.concat(Path, ","), tick() - (W.OpenedAt or tick())))
            end
            FARM.debugNote(string.format("rewire: sent %d wire(s) for %d pair(s)", sent, #Puzzle.Pairs))
            W.SentAt = tick()
        end)
        if not ok then FARM.debugNote("rewire send error: " .. tostring(problem)) end
        W.Busy = false
    end)
end

function FARM.rewireQuit(reason, force)
    local R, W = FARM.RUN, FARM.REWIRE
    if W.Opens == 0 or (R.phase == "rewire" and not force) then return false end
    if not FARM.rewirePanel() then return false end
    local t = tick()
    if t < W.QuitAt then return false end
    W.QuitAt = t + 0.5
    local id = W.Session and W.Session + (W.Opens - W.SessionOpens)
    local Remote = FARM.rewireRemote()
    if not id or not Remote or not HYBRID.on() then
        if W.QuitNoted ~= W.Opens then
            W.QuitNoted = W.Opens
            FARM.debugNote(string.format("rewire: cannot quit the power box (%s), %s", reason, not id and "no session number yet" or not Remote and "remote not found" or "Hybrid off"))
        end
        return false
    end
    HYBRID.fire(Remote, "PowerBoxQuit", id)
    FARM.debugNote(string.format("rewire: quit power box session %d (%s)%s", id, reason, W.Opens == W.SessionOpens and "" or ", number counted from the last scan"))
    if W.Box and W.Stage ~= "travel" then W.Stage = "travel" end
    return true
end

function FARM.runRewire(now, root, camera)
    local R, W = FARM.RUN, FARM.REWIRE
    if not SETTINGS.farmRewire or PLACE_MODE ~= "main" then return false end
    local function release()
        if R.phase == "rewire" or (R.phase == "tween" and R.targetKind == "rewire") then R.phase = "pick" end
        if R.targetKind == "rewire" then R.targetKind = "machine" end
    end
    local Room = UI.map()
    local Folder = Room and Room:FindFirstChild("PowerBoxes")
    if not Folder then
        W.Box, W.Stage, W.Warned = nil, nil, false
        W.Opens, W.Session, W.SessionOpens, W.QuitNoted = 0, nil, 0, nil
        return false
    end
    if not HYBRID.on() then
        if not W.Warned then
            W.Warned = true
            FARM.debugNote("rewire: Rewire floor, but Hybrid Mode support is off, skipping the power boxes")
            VantaUI:Notify("Rewire", "Hybrid mode is required.", 6)
        end
        release()
        W.Box, W.Stage = nil, nil
        return false
    end
    if not W.Remote then FARM.rewireRemote() end
    local filled, needed = FARM.rewireCount()
    if filled ~= W.Count then
        W.Count = filled
        if filled then FARM.debugNote(string.format("rewire: %d/%d power boxes wired", filled, needed or 0)) end
    end
    local Canvas = FARM.rewirePanel()
    if R.phase == "rewire" and (W.Busy or (Canvas and W.Stage)) then
        FARM.runFreeze(root)
        FARM.runHoldW(false)
        if W.Busy then
            FARM.setStatus("Rewiring the power box")
            return true
        end
    end
    if not (filled and needed) or filled >= needed or FARM.elevatorReopened() then
        release()
        W.Box, W.Stage = nil, nil
        return false
    end
    local rewireTween = R.phase == "tween" and R.targetKind == "rewire"
    if R.phase ~= "pick" and R.phase ~= "rewire" and not rewireTween then return false end
    local p = FARM.runPathPosition(root)
    if W.Box and (W.Box.Parent == nil or (W.Stage == "travel" and W.Box:GetAttribute("State") ~= "dead")) then
        W.Box, W.Stage = nil, nil
    end
    if rewireTween then
        if W.Box and W.Stage == "travel" then return false end
        release()
    end
    if not W.Box then
        local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
        local Threats = FARM.frameThreats(root, now)
        local best, bestScore, bestDistance, blocked
        local Seen = {}
        for _, Box in ipairs(Folder:GetChildren()) do
            local Part = Box:FindFirstChild("PromptPart")
            local ok, position = pcall(function() return Part.Position end)
            local state = Box:GetAttribute("State")
            if ok and position then
                local d = FARM.flatDistance(p, position)
                local score = d + math.abs(position.Y - p.Y) * 2
                local note = string.format("%.0f %s", d, tostring(state))
                if state == "dead" and W.Skip[Box] and now < W.Skip[Box] then
                    note = note .. " skipped"
                elseif state == "dead" then
                    local near
                    for _, Threat in ipairs(Threats) do
                        if Threat.Name ~= "Hazard" and FARM.flatDistance(position, Threat.Position) < Threat.Kill + aura + W.Guard then near = Threat.Name end
                    end
                    if near then
                        note, blocked = note .. " " .. near .. " near", near
                    elseif not bestScore or score < bestScore then
                        best, bestScore, bestDistance = Box, score, d
                    end
                end
                table.insert(Seen, note)
            end
        end
        if not best then
            if blocked then
                release()
                R.WaitAt = now
                FARM.runHoldW(false)
                FARM.setStatus(string.format("Waiting, %s is near the power boxes", blocked))
                if W.BlockedNote ~= blocked then
                    W.BlockedNote = blocked
                    FARM.debugNote(string.format("rewire: every power box left has a twisted near it (%s), waiting [%s]", blocked, table.concat(Seen, ", ")))
                end
                return true
            end
            release()
            return false
        end
        W.Box, W.Stage, W.Tries, W.BlockedNote = best, "travel", 0, nil
        FARM.debugNote(string.format("rewire: going to a power box %.0f studs away [boxes: %s]", bestDistance, table.concat(Seen, ", ")))
    end
    R.phase = "rewire"
    R.current, R.collect, R.research = nil, nil, nil
    local Part = W.Box:FindFirstChild("PromptPart")
    local ok, position = pcall(function() return Part.Position end)
    if not (ok and position) then
        W.Box = nil
        return true
    end
    if W.Stage == "travel" then
        if FARM.flatDistance(p, position) > W.Arrive then
            local flat = Vector3.new(position.X - p.X, 0, position.Z - p.Z)
            local stop = flat.Magnitude > R.ApproachGap and (position - flat.Unit * R.ApproachGap) or position
            local floor = FARM.runFloorY(stop.X, math.max(p.Y, position.Y), stop.Z)
            R.targetKind = "rewire"
            FARM.runTravelTo(root, Vector3.new(stop.X, position.Y, stop.Z), floor and (floor + R.hipOffset) or (position.Y + R.COLLECT_Y))
            if not R.goalPos then
                FARM.debugNote("rewire: the way to this power box is blocked, skipping it")
                W.Skip[W.Box], W.Box, W.Stage = now + W.SkipFor, nil, nil
                R.targetKind = "machine"
                return true
            end
            R.phase = "tween"
            FARM.setStatus("Moving to a power box")
            return true
        end
        W.Stage, W.At = "open", 0
    end
    if W.Stage == "open" then
        FARM.runFreeze(root)
        FARM.runHoldW(false)
        if Canvas then
            W.Opens = W.Opens + 1
            W.Stage, W.At, W.OpenedAt = "settle", now + W.Settle, tick()
            return true
        end
        if now >= W.At then
            if W.Tries >= 3 then
                FARM.debugNote("rewire: the power box panel never opened, skipping this box")
                W.Skip[W.Box], W.Box = now + W.SkipFor, nil
                return true
            end
            W.Tries = W.Tries + 1
            W.At = now + W.OpenWait
            local fired = FARM.firePrompt(Part)
            if fired == "busy" then W.At = now + 0.2 return true end
            if not fired then
                FARM.runFace(camera, root, position)
                KEYS.hold(R.E_KEY, R.DoorHold)
            end
        end
        FARM.setStatus("Opening the power box")
        return true
    end
    if not Canvas then
        if W.Stage == "done" then FARM.debugNote("rewire: power box panel closed") end
        W.Skip[W.Box], W.Box, W.Stage = now + 3, nil, nil
        return true
    end
    if W.Stage == "settle" then
        if now < W.At then
            FARM.setStatus("Reading the power box")
            return true
        end
        local Puzzle = FARM.rewireRead(Canvas)
        local Solution, steps
        if Puzzle then Solution, steps = FARM.rewireSolve(Puzzle) end
        if not Solution then
            FARM.debugNote(string.format("rewire: could not %s the panel (%s), skipping this box", Puzzle and "solve" or "read", Puzzle and string.format("%dx%d, %d pairs, %s steps", Puzzle.cols, Puzzle.rows, #Puzzle.Pairs, tostring(steps)) or "no grid"))
            W.Skip[W.Box], W.Stage = now + W.SkipFor, "done"
            W.At = now + W.DoneWait
            if FARM.rewireQuit("could not solve", true) then W.Skip[W.Box], W.Box, W.Stage = now + W.SkipFor, nil, nil end
            return true
        end
        FARM.debugNote(string.format("rewire: solved %dx%d with %d pairs in %d steps, sending the wires", Puzzle.cols, Puzzle.rows, #Puzzle.Pairs, steps))
        FARM.rewireSend(Puzzle, Solution)
        W.Stage, W.At = "done", now + W.DoneWait
        return true
    end
    if W.Stage == "done" then
        FARM.runFreeze(root)
        FARM.runHoldW(false)
        FARM.setStatus("Waiting for the power box to finish")
        if now >= W.At + (W.SentAt and 0 or 2) then
            FARM.debugNote("rewire: panel still open after sending the wires, leaving this box")
            FARM.rewireQuit("panel stayed open", true)
            W.Skip[W.Box], W.Box, W.Stage = now + W.SkipFor, nil, nil
        end
        return true
    end
    return true
end

FARM.ELEVATOR_WAIT = {Every = 0.5, ScanAt = 0, Opening = false, Spot = nil, PickAt = 0, Repick = 4, Guard = 8, Noted = nil}

function FARM.runElevatorOpeningWait(now, root, camera)
    local R, W = FARM.RUN, FARM.ELEVATOR_WAIT
    if PLACE_MODE ~= "main" then return false end
    if now >= W.ScanAt then
        W.ScanAt = now + W.Every
        local opening = FARM.cageText():lower():find("opening the elevator") ~= nil and not FARM.elevatorReopened()
        if opening ~= W.Opening then
            W.Opening = opening
            W.Spot = nil
            FARM.debugNote(opening and "elevator opening on its own (Jailbreak), hiding until it opens" or "elevator opening wait over")
        end
    end
    if not W.Opening then
        if R.phase == "elevatorWait" then R.phase = "pick" end
        return false
    end
    if R.phase ~= "pick" and R.phase ~= "toElevator" and R.phase ~= "tween" and R.phase ~= "waitFloor" and R.phase ~= "elevatorWait" then return false end
    local p = FARM.runPathPosition(root)
    local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
    local Threats = FARM.runCoverThreats(root, true)
    local close = false
    for _, Threat in ipairs(Threats) do
        if FARM.flatDistance(p, Threat.Position) < Threat.Kill + aura + W.Guard then close = Threat.Name end
    end
    local nearest, chasing, panic = FARM.runThreat(root, nil)
    if close or chasing or (panic and now >= R.PanicGraceUntil) then
        W.Spot = nil
        FARM.debugNote(string.format("elevator opening: twisted threat (close=%s chasing=%s panic=%s nearest=%.1f), diving", tostring(close), tostring(chasing), tostring(panic), nearest or -1))
        FARM.runDive(root, now, "Twisted near while the elevator opens, diving")
        return true
    end
    if FARM.runHazardNear(root.Position, now, nil, false) then
        W.Spot = nil
        FARM.debugNote("elevator opening: hazard near (tendril, Rodger, pumpkin, ichor puddle or snowball), moving away")
        R.current, R.collect, R.research = nil, nil, nil
        R.fleeY = root.Position.Y
        R.phase = "flee"
        FARM.setStatus("Hazard near (tendril, Rodger, pumpkin, ichor puddle or snowball), moving away")
        return true
    end
    if not W.Spot or now >= W.PickAt then
        W.PickAt = now + W.Repick
        local ok, spot = pcall(FARM.runFindCover, root, Threats)
        if ok and spot then
            if not W.Spot or FARM.flatDistance(spot, W.Spot) > 3 then FARM.debugNote(string.format("elevator opening: waiting in cover at (%.1f, %.1f, %.1f)", spot.X, spot.Y, spot.Z)) end
            W.Spot = spot
        elseif not W.Spot then
            W.Spot = p
        end
    end
    R.phase = "elevatorWait"
    R.current, R.collect, R.research = nil, nil, nil
    if FARM.flatDistance(p, W.Spot) > 1 then
        FARM.setStatus("Elevator is opening, moving into cover to wait")
        FARM.stepToward(now, root, camera, W.Spot)
    else
        FARM.runCollide(false)
        FARM.runFreeze(root)
        FARM.runHoldW(false)
        FARM.setRootPosition(root, W.Spot)
        FARM.setStatus("Elevator is opening, hiding until it opens")
    end
    return true
end

FARM.FLASK = {Every = 0.3, ScanAt = 0, GlassCheck = 1, Cache = {}, List = nil, Target = nil, Skip = {}, Touched = {}, Tries = {}, Guard = 6, GiveUp = 12, Pass = 2.5, PassBelow = 1.5, PassAbove = 2.5, Snap = 2, SnapNear = 3, Linger = 3, MaxTries = 3, SkipFor = 30, Recheck = 1000, Turn = 4, Heading = nil, LastP = nil, Count = nil}

function FARM.flaskList()
    local F = FARM.FLASK
    local Room = UI.map()
    if not rawequal(F.Room, Room) or not (F.Folder and F.Folder.Parent) then
        F.Room, F.Cache = Room, {}
        F.Folder = Room and Room:FindFirstChild("PacOrbs")
    end
    local Folder = F.Folder
    if not Folder then return nil end
    local now = tick()
    local List, Cache = {}, {}
    for _, Beaker in ipairs(Folder:GetChildren()) do
        local okKey, key = pcall(function() return tostring(Beaker.Address) end)
        local Entry = okKey and F.Cache[key]
        if Entry and Entry.Glass then
            if not FARM.instanceLive(Entry, "Glass") then
                Entry = false
            elseif now >= Entry.GlassAt then
                Entry.GlassAt = now + F.GlassCheck
                if not Entry.Glass.Parent then Entry = false end
            end
        end
        if Entry == nil and okKey then
            local Glass = Beaker:FindFirstChild("Glass")
            local Part = Glass
            if not Part and (Beaker.ClassName == "Part" or Beaker.ClassName == "MeshPart") then Part = Beaker end
            local ok, position = pcall(function() return Part.Position end)
            if ok and position then Entry = {Key = key, Position = position, Glass = Glass, GlassAt = now + F.GlassCheck * math.random()} end
        end
        if Entry then
            Entry.Model = Beaker
            Cache[key] = Entry
            table.insert(List, Entry)
        end
    end
    F.Cache = Cache
    return List
end

function FARM.experimentFloorOver()
    local Room = UI.map()
    if not Room then return false end
    local R, now = FARM.RUN, tick()
    if not rawequal(R.ExperimentRoom, Room) or now >= (R.ExperimentAt or 0) then
        R.ExperimentRoom, R.ExperimentAt = Room, now + 2
        R.ExperimentFloor = (Room:FindFirstChild("CageCaptureSites") or Room:FindFirstChild("PacOrbs") or Room:FindFirstChild("PowerBoxes")) ~= nil
    end
    if not R.ExperimentFloor then return false end
    return FARM.elevatorReopened()
end

function FARM.runExperimentExit(now, root)
    local R = FARM.RUN
    if PLACE_MODE ~= "main" then return false end
    local phase = R.phase
    if phase == "toElevator" or phase == "waitFloor" or phase == "dive" or phase == "hide" or phase == "sacrifice" or phase == "idle" then return false end
    if not FARM.experimentFloorOver() then return false end
    local base = FARM.runElevatorBase()
    if not base then return false end
    if not R.ExperimentExitNoted then
        R.ExperimentExitNoted = true
        FARM.debugNote(string.format("experiment floor over (elevator open), dropping phase %s and going straight to the elevator", tostring(phase)))
    end
    R.current, R.collect, R.research = nil, nil, nil
    FARM.CAGE.Site, FARM.CAGE.Lure, FARM.FLASK.Target, FARM.PILLOW.Target = nil, nil, nil, nil
    FARM.REWIRE.Box, FARM.REWIRE.Stage = nil, nil
    FARM.runTravelTo(root, base.Position, base.Position.Y + 3)
    R.phase = "toElevator"
    FARM.setStatus("Experiment over, going straight to the elevator")
    return true
end

function FARM.flaskOpen()
    if not SETTINGS.farmFlasks or PLACE_MODE ~= "main" then return false end
    local List = FARM.FLASK.List
    return List ~= nil and #List > 0
end

function FARM.runFlask(now, root, camera)
    local R, F = FARM.RUN, FARM.FLASK
    if not SETTINGS.farmFlasks or PLACE_MODE ~= "main" then return false end
    if R.phase ~= "pick" and R.phase ~= "flask" then return false end
    if FARM.elevatorReopened() then
        F.Target = nil
        if R.phase == "flask" then R.phase = "pick" end
        return false
    end
    if now >= F.ScanAt then
        F.ScanAt = now + F.Every
        F.List = FARM.flaskList()
        local count = F.List and #F.List or nil
        if count ~= F.Count then
            if count and (F.Count == nil or count > F.Count) then
                F.Touched, F.Tries, F.Skip, F.Heading, F.LastP = {}, {}, {}, nil, nil
                FARM.debugNote(string.format("flask floor: %d beakers, HUD %q", count, FARM.cageText()))
            end
            if count == 0 then FARM.debugNote("flask floor: every beaker collected, going to the elevator") end
            F.Count = count
        end
    end
    local List = F.List
    if not List or #List == 0 then
        F.Target = nil
        if R.phase == "flask" then R.phase = "pick" end
        return false
    end
    local p = FARM.runPathPosition(root)
    local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
    local Threats = FARM.frameThreats(root, now)
    local function safe(position)
        for _, Threat in ipairs(Threats) do
            if Threat.Name ~= "Hazard" and FARM.flatDistance(position, Threat.Position) < Threat.Kill + aura + F.Guard then return false end
        end
        return true
    end
    if F.LastP then
        local moved = Vector3.new(p.X - F.LastP.X, 0, p.Z - F.LastP.Z)
        if moved.Magnitude > 0.2 then F.Heading = moved.Unit end
    end
    F.LastP = p
    local Present = {}
    for _, Entry in ipairs(List) do
        Present[Entry.Key] = true
        local touched = F.Touched[Entry.Key]
        local height = Entry.Position.Y - p.Y
        if not (touched and now - touched < F.Linger) and FARM.flatDistance(p, Entry.Position) < F.Pass and height > -R.hipOffset - F.PassBelow and height < F.PassAbove then
            F.Touched[Entry.Key] = now
            F.Tries[Entry.Key] = (F.Tries[Entry.Key] or 0) + 1
        end
    end
    local Target = F.Target
    if Target and not Present[Target.Key] then Target = nil end
    if Target and F.Touched[Target.Key] and now - F.Touched[Target.Key] < F.Linger then
        local tries = F.Tries[Target.Key] or 1
        if tries >= F.MaxTries then
            F.Skip[Target.Key] = now + F.SkipFor
            FARM.debugNote(string.format("flask %s at %.0f, %.0f, %.0f still there after %d touches, skipping it for %ds", Target.Model.Name, Target.Position.X, Target.Position.Y, Target.Position.Z, tries, F.SkipFor))
        end
        Target = nil
    end
    if Target and now - Target.Since > F.GiveUp then
        F.Skip[Target.Key] = now + F.SkipFor
        FARM.debugNote(string.format("flask %s at %.0f, %.0f, %.0f not reached in %ds, skipping it for %ds", Target.Model.Name, Target.Position.X, Target.Position.Y, Target.Position.Z, F.GiveUp, F.SkipFor))
        Target = nil
    end
    if Target and not safe(Target.Position) then Target = nil end
    if not Target then
        local best, score
        for _, Entry in ipairs(List) do
            local touched = F.Touched[Entry.Key]
            if not (F.Skip[Entry.Key] and now < F.Skip[Entry.Key]) and not (touched and now - touched < F.Linger) and safe(Entry.Position) then
                local flat = Vector3.new(Entry.Position.X - p.X, 0, Entry.Position.Z - p.Z)
                local value = flat.Magnitude + math.abs(Entry.Position.Y - p.Y) * 2
                if F.Heading and flat.Magnitude > 0.1 then
                    local direction = flat.Unit
                    value = value + F.Turn * (1 - (F.Heading.X * direction.X + F.Heading.Z * direction.Z))
                end
                if F.Tries[Entry.Key] then value = value + F.Recheck end
                if not best or value < score then best, score = Entry, value end
            end
        end
        if best then
            if not best.StandY then
                local ground = FARM.runGroundY(best.Position.X, best.Position.Y + R.hipOffset, best.Position.Z, 0)
                best.StandY = ground or best.Position.Y + 2
            end
            Target = {Model = best.Model, Key = best.Key, Position = best.Position, StandY = best.StandY, Since = now, StartY = p.Y, Total = FARM.flatDistance(p, best.Position)}
            if math.abs(best.StandY - p.Y) > F.Snap then FARM.debugNote(string.format("flask target at %.0f, %.0f, %.0f: %.0f studs away, %.1f studs %s you", best.Position.X, best.Position.Y, best.Position.Z, Target.Total, math.abs(best.StandY - p.Y), best.StandY > p.Y and "above" or "below")) end
        end
    end
    F.Target = Target
    if not Target then
        if R.phase == "flask" then R.phase = "pick" end
        return false
    end
    R.phase = "flask"
    R.current, R.collect, R.research = nil, nil, nil
    FARM.setStatus(string.format("Collecting Ichor flasks (%d left, %s)", #List, FARM.cageText()))
    local goalY = Target.StandY
    local left = FARM.flatDistance(p, Target.Position)
    if left <= F.SnapNear and math.abs(p.Y - goalY) > F.Snap then
        if not Target.Snapped then FARM.debugNote(string.format("flask: moving %s %.1f studs to its level (Y %.1f -> %.1f)", goalY > p.Y and "up" or "down", math.abs(goalY - p.Y), p.Y, goalY)) end
        Target.Snapped = true
        local spot = Vector3.new(p.X, goalY, p.Z)
        FARM.setRootPosition(root, spot)
        R.TravelLast, R.TravelLastAt = spot, tick()
        return true
    end
    local total = Target.Total or 0
    local t = total > 0 and math.clamp(1 - left / total, 0, 1) or 1
    local y = Target.StartY + (goalY - Target.StartY) * t
    local reach = goalY > Target.StartY + 2 and math.max(y - p.Y, 0) or 0
    if FARM.stepToward(now, root, camera, Vector3.new(Target.Position.X, p.Y, Target.Position.Z), nil, nil, reach) then
        F.Touched[Target.Key] = now
        F.Tries[Target.Key] = (F.Tries[Target.Key] or 0) + 1
        F.Target = nil
    end
    return true
end

FARM.PILLOW = {Every = 0.3, ScanAt = 0, Below = 45, FinishAt = 0.85, FinishLeft = 20, Stale = 10, Land = 0.5, List = nil, Count = nil, Left = nil, Room = nil, Ready = {}, Target = nil, Touched = {}, Tries = {}, Skip = {}, Pass = 3, PassHeight = 3, Snap = 2, Linger = 6, MaxTries = 3, GiveUp = 15, SkipFor = 20, Guard = 6, LeaveFor = 4, Char = nil}

function FARM.pillowClock()
    local P = FARM.PILLOW
    if not UI.roster().Names.AstroMonster then return nil end
    local character = LocalPlayer and LocalPlayer.Character
    if not character then return nil end
    local okKey, key = pcall(function() return tostring(character.Address) end)
    if not okKey then return nil end
    if not P.Char or P.Char.Key ~= key then P.Char = {Key = key, Address = tonumber(key)} end
    P.Char.Model = character
    local starts = FARM.attrRead(P.Char, character, "AstroClockStartsAt", P.Char.Address)
    local ends = FARM.attrRead(P.Char, character, "AstroClockEndsAt", P.Char.Address)
    if type(starts) ~= "number" or type(ends) ~= "number" then return nil end
    local clock = os.time()
    if clock < starts then return nil end
    return ends - clock
end

function FARM.pillowList()
    local P = FARM.PILLOW
    local Room = UI.map()
    local key = Room and tostring(Room.Address)
    if key ~= P.Room then P.Room, P.Ready, P.Touched, P.Tries, P.Skip, P.Target, P.Committed = key, {}, {}, {}, {}, nil, nil end
    local Folder = Room and Room:FindFirstChild("StarPillows")
    if not Folder then return nil end
    local clock = os.time()
    local List, Ready = {}, {}
    for _, Pillow in ipairs(Folder:GetChildren()) do
        local okKey, id = pcall(function() return tostring(Pillow.Address) end)
        if okKey then
            local ready = P.Ready[id]
            if ready == nil then
                local Holder = {Model = Pillow}
                local address = tonumber(id)
                local launch, seconds = FARM.attrRead(Holder, Pillow, "StarPillowLaunchAt", address), FARM.attrRead(Holder, Pillow, "StarPillowLaunchSeconds", address)
                ready = type(launch) == "number" and launch + (type(seconds) == "number" and seconds or 2) + P.Land or 0
            end
            Ready[id] = ready
            if clock >= ready then
                local Hitbox = Pillow:FindFirstChild("StarPillowHitbox")
                local ok, position = pcall(function() return Hitbox.Position end)
                if ok and position then table.insert(List, {Key = id, Position = position}) end
            end
        end
    end
    P.Ready = Ready
    return List
end

function FARM.pillowNeeded(now)
    local P = FARM.PILLOW
    if not SETTINGS.farmAstroPillows or PLACE_MODE ~= "main" then return false end
    if now >= P.ScanAt then
        P.ScanAt = now + P.Every
        P.Left = FARM.pillowClock()
        local timed = P.Left and P.Left < P.Below and P.Left > -P.Stale
        P.List = (timed or P.Committed) and FARM.pillowList() or nil
        if P.Committed and not timed and P.List and #P.List > 0 and not P.ClockGoneNoted then
            P.ClockGoneNoted = true
            FARM.debugNote(string.format("astro clock %s, still going for the %d star pillows", P.Left and string.format("at %ds", math.ceil(P.Left)) or "gone", #P.List))
        end
        if P.Committed and (not P.List or #P.List == 0) then
            P.Committed, P.ClockGoneNoted = nil, nil
        end
        local count = P.List and #P.List or nil
        if count ~= P.Count then
            if count and count > 0 and not P.Count then FARM.debugNote(string.format("astro clock at %ds, %d star pillows out", math.ceil(P.Left), count)) end
            if count == 0 then FARM.debugNote("astro clock: no star pillows left to collect") end
            P.Count = count
        end
    end
    return P.List ~= nil and #P.List > 0
end

function FARM.pillowSafe(position, Threats)
    local aura = SETTINGS.farmAvoidAura or FARM.RUN.AvoidMargin
    for _, Threat in ipairs(Threats) do
        if Threat.Name ~= "Hazard" and Threat.Name ~= MONSTER_INFO.AstroMonster.name and FARM.flatDistance(position, Threat.Position) < Threat.Kill + aura + FARM.PILLOW.Guard then return false end
    end
    return true
end

function FARM.pillowBest(now, p, Threats)
    local P = FARM.PILLOW
    local best, score
    for _, Entry in ipairs(P.List or {}) do
        local touched = P.Touched[Entry.Key]
        if not (P.Skip[Entry.Key] and now < P.Skip[Entry.Key]) and not (touched and now - touched < P.Linger) and FARM.pillowSafe(Entry.Position, Threats) then
            local value = FARM.flatDistance(p, Entry.Position) + math.abs(Entry.Position.Y - p.Y) * 2
            if not best or value < score then best, score = Entry, value end
        end
    end
    return best
end

function FARM.pillowOpen(now, root)
    if not FARM.pillowNeeded(now) or FARM.elevatorReopened() then return false end
    return FARM.pillowBest(now, FARM.runPathPosition(root), FARM.frameThreats(root, now)) ~= nil
end

function FARM.runPillow(now, root, camera)
    local R, P = FARM.RUN, FARM.PILLOW
    if R.phase ~= "pick" and R.phase ~= "pillow" then return false end
    if not FARM.pillowNeeded(now) or FARM.elevatorReopened() then
        P.Target, P.Committed, P.ClockGoneNoted = nil, nil, nil
        if R.phase == "pillow" then R.phase = "pick" end
        return false
    end
    local List = P.List
    local p = FARM.runPathPosition(root)
    local Threats = FARM.frameThreats(root, now)
    local Present = {}
    for _, Entry in ipairs(List) do
        Present[Entry.Key] = true
        local touched = P.Touched[Entry.Key]
        if not (touched and now - touched < P.Linger) and FARM.flatDistance(p, Entry.Position) < P.Pass and math.abs(Entry.Position.Y - p.Y) < P.PassHeight then
            P.Touched[Entry.Key] = now
            P.Tries[Entry.Key] = (P.Tries[Entry.Key] or 0) + 1
        end
    end
    local Target = P.Target
    if Target and not Present[Target.Key] then Target = nil end
    if Target and P.Touched[Target.Key] and now - P.Touched[Target.Key] < P.Linger then
        local tries = P.Tries[Target.Key] or 1
        if tries >= P.MaxTries then
            P.Skip[Target.Key] = now + P.SkipFor
            FARM.debugNote(string.format("star pillow at %.0f, %.0f, %.0f still there after %d touches, skipping it for %ds", Target.Position.X, Target.Position.Y, Target.Position.Z, tries, P.SkipFor))
        end
        Target = nil
    end
    if Target then
        if Target.LastAt and now - Target.LastAt < 0.5 then Target.Spent = (Target.Spent or 0) + (now - Target.LastAt) end
        Target.LastAt = now
    end
    if Target and (Target.Spent or 0) > P.GiveUp then
        P.Skip[Target.Key] = now + P.SkipFor
        FARM.debugNote(string.format("star pillow at %.0f, %.0f, %.0f not reached in %ds, skipping it for %ds", Target.Position.X, Target.Position.Y, Target.Position.Z, P.GiveUp, P.SkipFor))
        Target = nil
    end
    if Target and not FARM.pillowSafe(Target.Position, Threats) then Target = nil end
    if not Target then
        local best = FARM.pillowBest(now, p, Threats)
        if best then
            Target = {Key = best.Key, Position = best.Position, Since = now, LastAt = now, Spent = 0, StartY = p.Y, Total = FARM.flatDistance(p, best.Position)}
            FARM.debugNote(string.format("star pillow target at %.0f, %.0f, %.0f: %.0f studs away, %.1f studs %s you", best.Position.X, best.Position.Y, best.Position.Z, Target.Total, math.abs(best.Position.Y - p.Y), best.Position.Y > p.Y and "above" or "below"))
        end
    end
    P.Target = Target
    if not Target then
        local open = false
        for _, Entry in ipairs(List) do
            if not (P.Skip[Entry.Key] and now < P.Skip[Entry.Key]) then open = true end
        end
        if not open then P.Committed, P.ClockGoneNoted = nil, nil end
        if R.phase == "pillow" then R.phase = "pick" end
        return false
    end
    P.Committed = true
    R.phase = "pillow"
    R.current, R.collect, R.research = nil, nil, nil
    FARM.setStatus(P.Left and string.format("Astro clock %ds, collecting star pillows (%d left)", math.max(math.ceil(P.Left), 0), #List) or string.format("Collecting star pillows (%d left)", #List))
    local goalY = Target.Position.Y
    local left = FARM.flatDistance(p, Target.Position)
    if left <= P.Pass and math.abs(p.Y - goalY) > P.Snap then
        local spot = Vector3.new(p.X, goalY, p.Z)
        if not Target.Snapped then FARM.debugNote(string.format("star pillow: moving %s %.1f studs to its level (Y %.1f -> %.1f)", goalY > p.Y and "up" or "down", math.abs(goalY - p.Y), p.Y, goalY)) end
        Target.Snapped = true
        FARM.setRootPosition(root, spot)
        R.TravelLast, R.TravelLastAt = spot, tick()
        return true
    end
    local total = Target.Total or 0
    local t = total > 0 and math.clamp(1 - left / total, 0, 1) or 1
    local y = Target.StartY + (goalY - Target.StartY) * t
    local reach = goalY > Target.StartY + 2 and math.max(y - p.Y, 0) or 0
    if FARM.stepToward(now, root, camera, Vector3.new(Target.Position.X, p.Y, Target.Position.Z), nil, nil, reach) then
        P.Touched[Target.Key] = now
        P.Tries[Target.Key] = (P.Tries[Target.Key] or 0) + 1
        P.Target = nil
    end
    return true
end

FARM.DESSA = {Dodge = nil, Lane = nil, LaneAt = 0, Every = 0.1, Margin = 2.5, Reach = 3, Clear = 4, Hold = 0.6, MaxTime = 4, ThreatGuard = 8}

function FARM.dessaPart()
    local Room = UI.map()
    local Monsters = Room and Room:FindFirstChild("Monsters")
    local Model = Monsters and Monsters:FindFirstChild("TwistedDessa")
    return Model and Model:FindFirstChild("HumanoidRootPart")
end

function FARM.dessaLane(now)
    local D = FARM.DESSA
    if now - D.LaneAt < D.Every then return D.Lane end
    D.LaneAt = now
    D.Lane = nil
    local Room = UI.map()
    D.Lane = FARM.laneOf(Room and Room:FindFirstChild("DessaLungeLane"))
    return D.Lane
end

function FARM.laneOf(Part)
    if not Part then return nil end
    local ok, cf, size = pcall(function() return Part.CFrame, Part.Size end)
    if not (ok and cf and size) then return nil end
    local right = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
    local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
    if right.Magnitude < 0.1 or look.Magnitude < 0.1 then return nil end
    return {Center = cf.Position, Right = right.Unit, Look = look.Unit, Width = size.X, Length = size.Z}
end

function FARM.laneSidestep(R, Lane, p, x, clear, Threats)
    local side = x >= 0 and 1 or -1
    local best, bestRoom
    for _, sign in ipairs({side, -side}) do
        local spot = p + Lane.Right * sign * (Lane.Width / 2 + clear - x * sign)
        local floor = FARM.runFloorY(spot.X, p.Y, spot.Z)
        if floor and math.abs(floor + R.hipOffset - p.Y) <= 3 then
            local goal = Vector3.new(spot.X, floor + R.hipOffset, spot.Z)
            local room = FARM.dodgeThreatRoom(goal, Threats)
            if not best or room > bestRoom + 4 then best, bestRoom = goal, room end
        end
    end
    return best
end

function FARM.dessaLaneOffset(Lane, point)
    local ox, oz = point.X - Lane.Center.X, point.Z - Lane.Center.Z
    return ox * Lane.Right.X + oz * Lane.Right.Z, ox * Lane.Look.X + oz * Lane.Look.Z
end

function FARM.runDessaDodge(now, root, camera)
    local R, D = FARM.RUN, FARM.DESSA
    if not SETTINGS.farmDessaDodge or PLACE_MODE ~= "main" then
        D.Dodge = nil
        return false
    end
    local Lane = FARM.dessaLane(now)
    local p = FARM.runPathPosition(root)
    if Lane then
        local x, z = FARM.dessaLaneOffset(Lane, p)
        local inside = math.abs(x) <= Lane.Width / 2 + D.Margin and math.abs(z) <= Lane.Length / 2 + D.Reach
        if inside then
            local side = x >= 0 and 1 or -1
            local goal, goalRoom
            local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
            local Threats = FARM.frameThreats(root, now)
            for _, sign in ipairs({side, -side}) do
                local shift = Lane.Width / 2 + D.Clear - x * sign
                local spot = p + Lane.Right * sign * shift
                local floor = FARM.runFloorY(spot.X, p.Y, spot.Z)
                if floor and math.abs(floor + R.hipOffset - p.Y) <= 3 then
                    local room = math.huge
                    for _, Threat in ipairs(Threats) do
                        if Threat.Name ~= "Hazard" then room = math.min(room, FARM.flatDistance(spot, Threat.Position) - Threat.Kill - aura) end
                    end
                    if not goal or room > goalRoom + 4 then goal, goalRoom = Vector3.new(spot.X, floor + R.hipOffset, spot.Z), room end
                end
            end
            if not D.Dodge then
                R.leaveAt = 0
                R.current, R.collect, R.research = nil, nil, nil
                if R.phase == "dive" or R.phase == "hide" then R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil end
                R.phase = "pick"
                FARM.debugNote(string.format("Dessa lunge lane on you (%.1f wide, %.1f long, you are %.1f off its middle), stepping out%s", Lane.Width, Lane.Length, math.abs(x), goal and "" or " (no floor beside it, staying)"))
            end
            D.Dodge = {Goal = goal or (D.Dodge and D.Dodge.Goal), Start = D.Dodge and D.Dodge.Start or now, Seen = now}
        elseif D.Dodge then
            D.Dodge.Seen = D.Dodge.Seen or now
        end
    end
    local Dodge = D.Dodge
    if not Dodge then return false end
    local outside = true
    if Lane then
        local x = FARM.dessaLaneOffset(Lane, p)
        outside = math.abs(x) > Lane.Width / 2 + D.Margin
    end
    if outside then
        local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
        for _, Threat in ipairs(FARM.frameThreats(root, now)) do
            if Threat.Name ~= "Hazard" and FARM.flatDistance(p, Threat.Position) < Threat.Kill + aura + D.ThreatGuard then
                FARM.debugNote(string.format("Dessa dodge: out of the lane and %s is %.1f studs away, handing over to normal avoidance", Threat.Name, FARM.flatDistance(p, Threat.Position)))
                D.Dodge = nil
                FARM.runHoldW(false)
                return false
            end
        end
    end
    if (not Lane and now - Dodge.Seen > D.Hold) or now - Dodge.Start > D.MaxTime then
        FARM.debugNote(string.format("Dessa lunge dodge done after %.2f s", now - Dodge.Start))
        D.Dodge = nil
        FARM.runHoldW(false)
        return false
    end
    FARM.setStatus("Dodging Twisted Dessa's lunge")
    FARM.runLeaveMachine(now)
    if Dodge.Goal then
        FARM.stepToward(now, root, camera, Dodge.Goal)
    else
        FARM.runFreeze(root)
        FARM.runHoldW(false)
    end
    return true
end

FARM.DESSA_THROW = {Dodge = nil, Cache = nil, CacheAt = 0, Every = 0.05, Radius = 5, Margin = 3, Clear = 6, Hold = 0.9, MaxTime = 4, ThreatGuard = 8, MaxFromDessa = 90, DiveRadius = 8}

function FARM.attrVector(Object, name)
    local ok, value = pcall(function() return Object:GetAttribute(name) end)
    if not ok or value == nil then return nil end
    if type(value) == "table" and value.x and value.z then return Vector3.new(value.x, value.y or 0, value.z) end
    local okVector, vector = pcall(function() return Vector3.new(value.X, value.Y, value.Z) end)
    return okVector and vector or nil
end

function FARM.dessaThrow(now)
    local T = FARM.DESSA_THROW
    if now - T.CacheAt < T.Every then return T.Cache end
    T.CacheAt = now
    T.Cache = nil
    if not UI.roster().Names.TwistedDessa then return nil end
    local Room = UI.map()
    local Monsters = Room and Room:FindFirstChild("Monsters")
    if not Monsters then return nil end
    local Ring = Monsters:FindFirstChild("DessaThrowRing")
    local Info = Workspace:FindFirstChild("Info")
    local okMode, mode = pcall(function() return Info and Info:GetAttribute("TwistedDessaMode") end)
    local throwing = okMode and mode == "Throwing"
    local diving = okMode and mode == "Diving"
    if not Ring and not throwing and not diving then return nil end
    local Model = Monsters:FindFirstChild("TwistedDessa")
    local lock = Model and FARM.attrVector(Model, "DessaLockAt")
    local diveAt = diving and Model and FARM.attrVector(Model, "ShellDiveAt")
    if diveAt then lock = diveAt end
    local okRing, ringCenter, ringSize = pcall(function() return Ring.Position, Ring.Size end)
    if not (okRing and ringCenter) then ringCenter, ringSize = nil, nil end
    local stale = lock and (not T.Dodge or (T.Dodge.LockAtStart and FARM.flatDistance(lock, T.Dodge.LockAtStart) < 0.5))
    local center, source = lock, "lock"
    if not lock or stale then center, source = ringCenter, "ring" end
    local DessaRoot = Model and Model:FindFirstChild("HumanoidRootPart")
    local okDessa, dessaAt = pcall(function() return DessaRoot.Position end)
    if center and not (FARM.inWorld(center) and okDessa and FARM.inWorld(dessaAt) and FARM.flatDistance(center, dessaAt) <= T.MaxFromDessa) then
        if now - (T.BadNotedAt or 0) > 2 then
            T.BadNotedAt = now
            FARM.debugNote(string.format("Dessa throw: ignoring target (%s) at (%.1f, %.1f, %.1f), not a real spot near her", source, center.X, center.Y, center.Z))
        end
        center = nil
    end
    if not center then
        T.Cache = {Pending = true}
        return T.Cache
    end
    local radius = diving and T.DiveRadius or T.Radius
    if ringSize then radius = math.max(radius, math.max(ringSize.X, ringSize.Z) / 2) end
    T.Cache = {Center = center, Radius = radius, Source = source, Lock = lock, Ring = Ring ~= nil}
    return T.Cache
end

function FARM.runDessaThrowDodge(now, root, camera)
    local R, T = FARM.RUN, FARM.DESSA_THROW
    if not SETTINGS.farmDessaDodge or PLACE_MODE ~= "main" then
        T.Dodge = nil
        return false
    end
    local Throw = FARM.dessaThrow(now)
    local p = FARM.runPathPosition(root)
    if PLACE_MODE == "main" and not FARM.inWorld(p) then return false end
    if Throw then
        local Dodge = T.Dodge
        if not Dodge then
            local Room = UI.map()
            local Monsters = Room and Room:FindFirstChild("Monsters")
            local Model = Monsters and Monsters:FindFirstChild("TwistedDessa")
            Dodge = {Start = now, Seen = now, LockAtStart = Model and FARM.attrVector(Model, "DessaLockAt")}
            T.Dodge = Dodge
            T.CacheAt = 0
            Throw = FARM.dessaThrow(now) or Throw
            if Throw.Pending then
                FARM.debugNote("Dessa throw started, waiting for her target spot")
            else
                FARM.debugNote(string.format("Dessa throw: target (%s) %.1f studs from you, radius %.1f", Throw.Source, FARM.flatDistance(p, Throw.Center), Throw.Radius))
            end
        end
        Dodge.Seen = now
    end
    if Throw and not Throw.Pending then
        local Dodge = T.Dodge
        local distance = FARM.flatDistance(p, Throw.Center)
        local moved = not Dodge.Center or FARM.flatDistance(Dodge.Center, Throw.Center) > 2
        if distance < Throw.Radius + T.Margin and (moved or not Dodge.Goal) then
            if not Dodge.Active then
                Dodge.Active = true
                R.leaveAt = 0
                R.current, R.collect, R.research = nil, nil, nil
                if R.phase == "dive" or R.phase == "hide" then R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil end
                R.phase = "pick"
            end
            Dodge.Center = Throw.Center
            Dodge.Goal = FARM.runDiodaGoal(R, p, Throw.Center, Throw.Radius + T.Clear, FARM.frameThreats(root, now))
            FARM.debugNote(string.format("Dessa throw lands on you (%s, %.1f studs from its middle), running to %.1f from it", Throw.Source, distance, FARM.flatDistance(Dodge.Goal, Throw.Center)))
        elseif moved then
            Dodge.Center = Throw.Center
        end
    end
    local Dodge = T.Dodge
    if not Dodge then return false end
    if now - Dodge.Seen > T.Hold or now - Dodge.Start > T.MaxTime then
        if Dodge.Active then FARM.debugNote(string.format("Dessa throw dodge done after %.2f s", now - Dodge.Start)) end
        T.Dodge = nil
        FARM.runHoldW(false)
        return false
    end
    if not Dodge.Active then return false end
    local radius = (Throw and Throw.Radius) or T.Radius
    local clear = not Dodge.Center or FARM.flatDistance(p, Dodge.Center) >= radius + T.Margin
    local Threat = clear and FARM.dodgeThreatClose(root, now, p, T.ThreatGuard)
    if Threat then
        FARM.debugNote(string.format("Dessa throw dodge: out of the landing spot and %s is %.1f studs away, handing over to normal avoidance", Threat.Name, FARM.flatDistance(p, Threat.Position)))
        T.Dodge = nil
        FARM.runHoldW(false)
        return false
    end
    FARM.setStatus("Dodging Twisted Dessa's throw")
    FARM.runLeaveMachine(now)
    if Dodge.Goal then
        FARM.stepToward(now, root, camera, Dodge.Goal)
    else
        FARM.runFreeze(root)
        FARM.runHoldW(false)
    end
    return true
end

FARM.DIODA = {Dodge = nil, Last = {}, Safe = 18, Margin = 3, Hold = 1.6, BeamMargin = 2, BeamClear = 7, BeamHold = 0.5, BeamMax = 7, DropMargin = 4, DropClear = 7, DropHold = 0.6, DropMax = 4, ThreatGuard = 8, ThreatRoom = 6, Turns = {0, 30, -30, 60, -60, 90, -90, 135, -135}}

function FARM.runDiodaWarning(p)
    local D = FARM.DIODA
    local found
    if not UI.roster().Names.TwistedDioda then return nil end
    for _, name in ipairs({"DiodaChargeCore", "DiodaBoltRim"}) do
        local Part = Workspace:FindFirstChild(name)
        local ok, center = pcall(function() return Part.Position end)
        if ok and center then
            local okAddress, address = pcall(function() return Part.Address end)
            local key = string.format("%s:%d:%d", tostring(okAddress and address or "?"), math.floor(center.X + 0.5), math.floor(center.Z + 0.5))
            if D.Last[name] ~= key then
                D.Last[name] = key
                if FARM.flatDistance(p, center) < D.Safe and not found then found = {Center = center, Name = name} end
            end
        else
            D.Last[name] = nil
        end
    end
    return found
end

function FARM.dodgeThreatRoom(spot, Threats)
    local R = FARM.RUN
    local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
    local room = math.huge
    for _, Threat in ipairs(Threats or {}) do
        if Threat.Name ~= "Hazard" then room = math.min(room, FARM.flatDistance(spot, Threat.Position) - Threat.Kill - aura) end
    end
    for _, Hazard in ipairs(FARM.runHazards(tick())) do
        room = math.min(room, FARM.flatDistance(spot, Hazard.position) - Hazard.range - aura)
    end
    return room
end

function FARM.dodgeThreatClose(root, now, p, guard)
    local R = FARM.RUN
    local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
    for _, Threat in ipairs(FARM.frameThreats(root, now)) do
        if Threat.Name ~= "Hazard" and FARM.flatDistance(p, Threat.Position) < Threat.Kill + aura + guard then return Threat end
    end
    return nil
end

function FARM.runDiodaGoal(R, p, center, reachOverride, Threats)
    local D = FARM.DIODA
    local away = Vector3.new(p.X - center.X, 0, p.Z - center.Z)
    if away.Magnitude < 0.5 then
        local Room = UI.map()
        local Monsters = Room and Room:FindFirstChild("Monsters")
        local Model = Monsters and Monsters:FindFirstChild("TwistedDioda")
        local Part = Model and Model:FindFirstChild("HumanoidRootPart")
        local ok, from = pcall(function() return Part.Position end)
        away = (ok and from) and Vector3.new(p.X - from.X, 0, p.Z - from.Z) or Vector3.new(1, 0, 0)
        if away.Magnitude < 0.5 then away = Vector3.new(1, 0, 0) end
    end
    away = away.Unit
    local reach = reachOverride or (D.Safe + D.Margin)
    local best, bestRoom
    for _, turn in ipairs(D.Turns) do
        local angle = math.rad(turn)
        local c, s = math.cos(angle), math.sin(angle)
        local direction = Vector3.new(away.X * c - away.Z * s, 0, away.X * s + away.Z * c)
        local spot = center + direction * reach
        local floor = FARM.runFloorY(spot.X, p.Y, spot.Z)
        if floor then
            local goal = Vector3.new(spot.X, floor + R.hipOffset, spot.Z)
            local room = FARM.dodgeThreatRoom(goal, Threats)
            if room >= D.ThreatRoom then return goal end
            if not best or room > bestRoom then best, bestRoom = goal, room end
        end
    end
    if best then return best end
    local spot = center + away * reach
    return Vector3.new(spot.X, p.Y, spot.Z)
end

FARM.DIODA_RINGS = {
    {Name = "DiodaDropRingOuter", Margin = 4, Clear = 7},
    {Name = "DiodaBurstRing", Margin = 2.5, Clear = 5},
    {Name = "DiodaSweepRing", Margin = 2.5, Clear = 5},
}

function FARM.runDiodaRings(now)
    local D = FARM.DIODA
    if now - (D.RingAt or 0) < 0.05 then return D.Rings end
    D.RingAt = now
    local Rings = {}
    local Room = UI.roster().Names.TwistedDioda and UI.map()
    if Room then
        for _, Kind in ipairs(FARM.DIODA_RINGS) do
            local Part = Room:FindFirstChild(Kind.Name)
            local ok, center, size = pcall(function() return Part.Position, Part.Size end)
            if ok and center and size then
                table.insert(Rings, {Name = Kind.Name, Center = center, Radius = math.max(size.X, size.Y, size.Z) / 2, Margin = Kind.Margin, Clear = Kind.Clear})
            end
        end
    end
    D.Rings = Rings
    return Rings
end

function FARM.runDiodaDodge(now, root, camera)
    local R, D = FARM.RUN, FARM.DIODA
    if not SETTINGS.farmDiodaDodge or PLACE_MODE ~= "main" then
        D.Dodge = nil
        return false
    end
    local p = FARM.runPathPosition(root)
    local Inside
    for _, Ring in ipairs(FARM.runDiodaRings(now)) do
        if D.Dodge and D.Dodge.Kind == "ring" and D.Dodge.Name == Ring.Name then D.Dodge.Seen = now end
        local distance = FARM.flatDistance(p, Ring.Center)
        if distance < Ring.Radius + Ring.Margin and (not Inside or Ring.Radius + Ring.Clear - distance > Inside.Need) then
            Inside = Ring
            Ring.Need = Ring.Radius + Ring.Clear - distance
            Ring.Distance = distance
        end
    end
    if Inside then
        local Dodge = D.Dodge
        local same = Dodge and Dodge.Kind == "ring" and Dodge.Name == Inside.Name and FARM.flatDistance(Dodge.Center, Inside.Center) < 2
        if not same then
            local goal = FARM.runDiodaGoal(R, p, Inside.Center, Inside.Radius + Inside.Clear, FARM.frameThreats(root, now))
            if not (Dodge and Dodge.Kind == "ring") then
                R.leaveAt = 0
                R.current, R.collect, R.research = nil, nil, nil
                if R.phase == "dive" or R.phase == "hide" then R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil end
                R.phase = "pick"
            end
            D.Dodge = {Kind = "ring", Name = Inside.Name, Goal = goal, Center = Inside.Center, Start = (Dodge and Dodge.Kind == "ring") and Dodge.Start or now, Seen = now}
            FARM.debugNote(string.format("%s (%.1f radius) %.1f studs from you, running to %.1f from its middle", Inside.Name, Inside.Radius, Inside.Distance, FARM.flatDistance(goal, Inside.Center)))
        else
            Dodge.Seen = now
        end
    end
    if D.Dodge and D.Dodge.Kind == "ring" then
        local Dodge = D.Dodge
        if now - Dodge.Seen > D.DropHold or now - Dodge.Start > D.DropMax then
            FARM.debugNote(string.format("Dioda ring dodge done after %.2f s", now - Dodge.Start))
            D.Dodge = nil
            FARM.runHoldW(false)
            return false
        end
        local clearOfRings = true
        for _, Ring in ipairs(FARM.runDiodaRings(now)) do
            if FARM.flatDistance(p, Ring.Center) < Ring.Radius + Ring.Margin then clearOfRings = false end
        end
        local Threat = clearOfRings and FARM.dodgeThreatClose(root, now, p, D.ThreatGuard)
        if Threat then
            FARM.debugNote(string.format("Dioda ring dodge: out of the ring and %s is %.1f studs away, handing over to normal avoidance", Threat.Name, FARM.flatDistance(p, Threat.Position)))
            D.Dodge = nil
            FARM.runHoldW(false)
            return false
        end
        FARM.setStatus("Dodging Twisted Dioda's " .. (Dodge.Name == "DiodaDropRingOuter" and "drop" or "shock ring"))
        FARM.runLeaveMachine(now)
        FARM.stepToward(now, root, camera, Dodge.Goal)
        return true
    end
    local Room = UI.map()
    local Beam = FARM.laneOf(Room and Room:FindFirstChild("DiodaBeamAim")) or FARM.laneOf(Workspace:FindFirstChild("DiodaBeamBand"))
    if Beam then
        local x, z = FARM.dessaLaneOffset(Beam, p)
        if D.Dodge and D.Dodge.Kind == "beam" then D.Dodge.Seen = now end
        if math.abs(x) <= Beam.Width / 2 + D.BeamMargin and math.abs(z) <= Beam.Length / 2 + D.BeamMargin then
            local goal = FARM.laneSidestep(R, Beam, p, x, D.BeamClear, FARM.frameThreats(root, now))
            if not (D.Dodge and D.Dodge.Kind == "beam") then
                D.Dodge = {Kind = "beam", Start = now, Seen = now}
                R.leaveAt = 0
                R.current, R.collect, R.research = nil, nil, nil
                if R.phase == "dive" or R.phase == "hide" then R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil end
                R.phase = "pick"
                FARM.debugNote(string.format("Dioda beam aimed at you (%.1f wide, %.1f long, you are %.1f off its line), stepping out%s", Beam.Width, Beam.Length, math.abs(x), goal and "" or " (no floor beside it)"))
            end
            D.Dodge.Goal = goal or D.Dodge.Goal
        end
    end
    if D.Dodge and D.Dodge.Kind == "beam" then
        local Dodge = D.Dodge
        if (not Beam and now - Dodge.Seen > D.BeamHold) or now - Dodge.Start > D.BeamMax then
            FARM.debugNote(string.format("Dioda beam dodge done after %.2f s", now - Dodge.Start))
            D.Dodge = nil
            FARM.runHoldW(false)
            return false
        end
        local outside = true
        if Beam then
            local bx, bz = FARM.dessaLaneOffset(Beam, p)
            outside = math.abs(bx) > Beam.Width / 2 + D.BeamMargin or math.abs(bz) > Beam.Length / 2 + D.BeamMargin
        end
        local Threat = outside and FARM.dodgeThreatClose(root, now, p, D.ThreatGuard)
        if Threat then
            FARM.debugNote(string.format("Dioda beam dodge: out of the beam and %s is %.1f studs away, handing over to normal avoidance", Threat.Name, FARM.flatDistance(p, Threat.Position)))
            D.Dodge = nil
            FARM.runHoldW(false)
            return false
        end
        FARM.setStatus("Dodging Twisted Dioda's beam")
        FARM.runLeaveMachine(now)
        if Dodge.Goal then
            FARM.stepToward(now, root, camera, Dodge.Goal)
        else
            FARM.runFreeze(root)
            FARM.runHoldW(false)
        end
        return true
    end
    if R.phase == "hide" or R.phase == "dive" then
        D.Dodge = nil
        return false
    end
    local Warning = FARM.runDiodaWarning(p)
    if Warning then
        local goal = FARM.runDiodaGoal(R, p, Warning.Center, nil, FARM.frameThreats(root, now))
        D.Dodge = {Goal = goal, Center = Warning.Center, Start = now}
        R.leaveAt = 0
        R.current, R.collect, R.research = nil, nil, nil
        if R.phase ~= "dive" then R.phase = "pick" end
        FARM.debugNote(string.format("Dioda %s lands %.1f studs from you, running to (%.1f, %.1f), %.1f from impact", Warning.Name, FARM.flatDistance(p, Warning.Center), goal.X, goal.Z, FARM.flatDistance(goal, Warning.Center)))
    end
    local Dodge = D.Dodge
    if not Dodge then return false end
    if now - Dodge.Start > D.Hold then
        D.Dodge = nil
        FARM.runHoldW(false)
        return false
    end
    local Threat = Dodge.Center and FARM.flatDistance(p, Dodge.Center) >= D.Safe and FARM.dodgeThreatClose(root, now, p, D.ThreatGuard)
    if Threat then
        FARM.debugNote(string.format("Dioda shock dodge: clear of the impact and %s is %.1f studs away, handing over to normal avoidance", Threat.Name, FARM.flatDistance(p, Threat.Position)))
        D.Dodge = nil
        FARM.runHoldW(false)
        return false
    end
    FARM.setStatus("Dodging Twisted Dioda's shock")
    FARM.runLeaveMachine(now)
    FARM.stepToward(now, root, camera, Dodge.Goal)
    return true
end

function FARM.runUpdate(now)
    local R = FARM.RUN
    FARM.runReleaseItemKey(now)
    local character = LocalPlayer.Character
    local root = character and UI.myPart("HumanoidRootPart")
    local camera = Workspace.CurrentCamera

    local deadNow = FARM.runIsDead(character, root)
    if R.dead and not deadNow and root then
        R.AliveSince = R.AliveSince or now
        if now - R.AliveSince >= 1.5 then
            FARM.debugNote("revived (alive again after dying), back to farming instead of leaving")
            R.dead, R.skipped, R.DeathSince, R.AliveSince = false, false, nil, nil
            R.deathClick.stage = 0
            R.DeathTeleportAt = 0
            R.phase = "pick"
        else
            FARM.runHalt()
            FARM.setStatus("Alive again, checking")
            return
        end
    elseif deadNow then
        R.AliveSince = nil
    end
    if R.dead or deadNow then
        R.dead = true
        FARM.runHalt()
        R.phase = "idle"
        R.current = nil
        FARM.runDeath(now)
        return
    end
    R.DeathSince = nil

    if not (root and camera) then
        FARM.runHalt()
        R.phase = "idle"
        return
    end

    R.deathClick.stage = 0
    local spent = now - (R.FrameAt or now)
    R.FrameTime = math.clamp(spent, 0.001, 0.1)
    local Stat = R.Stat
    Stat.Frames, Stat.Time = Stat.Frames + 1, Stat.Time + spent
    if spent > 0.1 then Stat.Capped = Stat.Capped + 1 end
    R.FrameAt = now
    local Room = UI.map()
    if Room and SETTINGS.farmSpecialItems then FARM.runQuestScan(Room) end
    if Room and not R.CoverQueue and R.CoverPreloaded == R.CoverMap and R.CoverBuildPhases[R.phase] and FARM.coverNearFloor(root.Position.Y) then FARM.coverLevel(root.Position.Y) end

    local underground = R.phase == "dive" or R.phase == "hide"
    if not SETTINGS.allowFarmWithPlayers and not underground then
        local others = FARM.runOtherPlayers()
        if others > 0 then
            FARM.runHalt()
            R.phase = "idle"
            R.current = nil
            FARM.setStatus(string.format("%d non-whitelisted player%s here, waiting", others, others == 1 and "" or "s"))
            return
        end
    end

    if not underground and FARM.runVote(now) then
        FARM.runHoldW(false)
        if R.noCollide then
            FARM.runCollide(true)
        end
        return
    end

    if FARM.runReady(now) then
        FARM.runRmb(false)
        if R.noCollide then
            FARM.runCollide(true)
        end
        R.phase = "idle"
        R.current = nil
        return
    end

    FARM.runUseItems(now, character)
    FARM.runStaminaSprint(now, root)

    local buying = R.targetKind == "buy" and (R.phase == "tween" or R.phase == "collect")
    if not underground and not buying and R.phase ~= "sacrifice" and R.phase ~= "working" then
        local deal = FARM.runStoreTarget(root, character)
        if deal then
            FARM.runRmb(false)
            R.current = nil
            R.collect = deal
            R.targetKind = "buy"
            FARM.runTravelTo(root, deal.prompt.Position, root.Position.Y)
            R.phase = "tween"
            buying = true
            FARM.setStatus(string.format("Buying %s for %d tapes", deal.name, deal.price))
        end
    end

    if not underground and not buying and R.elevatorHold ~= "none" then
        local inside, isOpen = FARM.runElevatorState(character, root)

        if not inside then
            R.elevatorHold = "none"
        elseif isOpen == false then
            R.elevatorHold = "closed"
            FARM.runHalt()
            R.phase = "waitFloor"
            R.current = nil
            FARM.setStatus("Waiting for elevator doors")
            return
        elseif isOpen == true and R.elevatorHold == "closed" then
            R.elevatorHold = "none"
        end
    end

    if R.phase == "idle" then
        R.phase = "pick"
    end

    FARM.coverBreakScan()
    if FARM.runPanicTeleport(now, root, character) then return end
    if FARM.runDiodaDodge(now, root, camera) then return end
    if FARM.runDessaDodge(now, root, camera) then return end
    if FARM.runDessaThrowDodge(now, root, camera) then return end
    if FARM.runAuraGuard(now, root, character) then return end
    if FARM.runExperimentExit(now, root) then return end
    if FARM.runElevatorOpeningWait(now, root, camera) then return end
    if FARM.runCage(now, root, camera) then return end

    local researching = R.phase == "research" and R.research
    local hidingFor = (R.phase == "dive" or R.phase == "hide") and R.hideIgnore
    local nearest, chasing, panic, seen, danger = FARM.runThreat(root, (researching and R.research.key) or hidingFor or nil)
    local hiding = R.phase == "dive" or R.phase == "hide"

    if R.current and not (FARM.instanceLive(R.current, "model") and FARM.instanceLive(R.current, "prompt")) then
        FARM.debugNote("current machine is gone (object freed), dropping it")
        R.current = nil
        if R.phase == "aim" or R.phase == "working" or R.phase == "tween" then R.phase = "pick" end
    end
    local grabbing = R.phase == "collect" and R.collect and R.collectDeadline and now < R.collectDeadline
    local nearMachine = R.current and select(2, pcall(function()
        return FARM.flatDistance(root.Position, R.current.prompt.Position) < R.MachineCover
    end)) == true
    local crowded, touched = false, false
    local rewireTravel = R.phase == "tween" and R.targetKind == "rewire" and FARM.REWIRE.Stage == "travel" and FARM.REWIRE.Box ~= nil
    local traveling = R.TravelPhases[R.phase] or researching or rewireTravel
    if traveling then
        local p = root.Position
        local okGoal, goal = pcall(function()
            if rewireTravel then return FARM.REWIRE.Box.PromptPart.Position end
            if R.phase == "flask" and FARM.FLASK.Target then return FARM.FLASK.Target.Position end
            if R.phase == "pillow" and FARM.PILLOW.Target then return FARM.PILLOW.Target.Position end
            return R.collect and R.collect.prompt.Position
        end)
        goal = okGoal and goal or nil
        for _, Threat in ipairs(FARM.frameThreats(root, now)) do
            if Threat.Name ~= "Hazard" then
                if FARM.flatDistance(p, Threat.Position) < Threat.Kill + (SETTINGS.farmAvoidAura or R.AvoidMargin) then
                    crowded = Threat.Name .. " touched the avoid aura"
                    touched = true
                end
                if goal and FARM.flatDistance(goal, Threat.Position) < R.ItemGuard then crowded = Threat.Name .. " is near the " .. (rewireTravel and "power box" or not R.collect and "Ichor flask" or (R.collect.kind == "capsule" and "Research Capsule" or tostring(R.collect.name))) end
            end
        end
    end
    if crowded and not R.CrowdedNoted then FARM.debugNote(string.format("travel blocked: %s, allowing cover", crowded)) end
    R.CrowdedNoted = crowded or nil
    local standing = researching and R.researchArrived ~= nil
    local waiting = R.WaitAt ~= nil and now - R.WaitAt < 0.5
    local farChase = not danger and traveling and not standing and not waiting and not nearMachine and not crowded
    if (chasing or touched or (panic and now >= R.PanicGraceUntil)) and not hiding and not grabbing and not farChase and R.phase ~= "sacrifice" and not FARM.runSafeInElevator(character) then
        FARM.runRmb(false)
        FARM.rewireQuit("twisted near", true)
        if R.current and FARM.runEngagedBy(R.current) == LocalPlayer.Name then
            R.leaveAt = 0
            FARM.runLeaveMachine(now)
        end

        local toElevator = R.phase == "toElevator"
        if (chasing or not danger) and (toElevator or FARM.runFloorDone()) then
            local status = chasing and "Twisted chasing, running to the elevator" or "Twisted near, running to the elevator"
            FARM.setStatus(status)
            if not toElevator and FARM.runRushElevator(root, status) then return end
        else
            R.research = nil
            R.hideIgnore = nil
            FARM.runSprintOff()
            FARM.debugNote(string.format("dive trigger: chasing=%s panic=%s seen=%s nearest=%.1f grace=%.1f%s", tostring(chasing), tostring(panic), tostring(seen), nearest or -1, R.PanicGraceUntil - now, chasing and " (" .. tostring(R.ChaseWhy) .. ")" or ""))
            FARM.runDive(root, now, toElevator and "Twisted near, diving to the elevator" or "Twisted near, diving")
            R.elevatorDive = toElevator or nil
            return
        end
    end

    if R.phase == "toElevator" and now >= (R.MachineRecheckAt or 0) then
        R.MachineRecheckAt = now + 1
        local left = 0
        if not FARM.runFloorDone() then
            for _, machine in ipairs(FARM.runMachines()) do
                if not FARM.runDone(machine) and not FARM.runTaken(machine) and not FARM.runConnie(machine) then left += 1 end
            end
        end
        if left > 0 then
            FARM.debugNote(string.format("machines opened up while going to the elevator (%d not done), back to machines", left))
            FARM.runHoldW(false)
            R.phase = "pick"
            FARM.setStatus("More machines opened, going back to them")
            return
        end
    end

    if R.phase == "toElevator" and not chasing and now >= (R.GourdyCheckAt or 0) then
        R.GourdyCheckAt = now + R.GourdyCheckEvery
        local Gourdy, emerged = FARM.runGourdyResearch()
        if Gourdy and emerged then
            FARM.runHoldW(false)
            R.phase = "pick"
            FARM.setStatus("Twisted Gourdy emerged, going for research")
            return
        end
    end

    if not hiding and R.phase ~= "flee" and R.phase ~= "sacrifice" then
        local tendril = FARM.runHazardNear(root.Position, now, nil, R.current ~= nil or R.collect ~= nil and R.collect.kind ~= "rodger")
        if tendril then
            FARM.runRmb(false)
            FARM.rewireQuit("hazard near", true)
            if R.current and FARM.runEngagedBy(R.current) == LocalPlayer.Name then
                R.leaveAt = 0
                FARM.runLeaveMachine(now)
            end
            R.current = nil
            R.collect = nil
            R.research = nil
            R.fleeY = root.Position.Y
            R.phase = "flee"
            FARM.setStatus("Hazard near (tendril, Rodger, pumpkin, ichor puddle or snowball), moving away")
            return
        end
    end

    if hiding or R.phase == "flee" then
        FARM.runLeaveMachine(now)
    end

    if R.phase == "flee" then
        local p = FARM.runPathPosition(root)
        local tendril = FARM.runHazardNear(p, now, R.SPROUT_FLEE_MARGIN)
        if not tendril then
            FARM.runHoldW(false)
            FARM.runCollide(true)
            R.phase = "pick"
            return
        end
        FARM.runCollide(false)
        FARM.runFreeze(root)
        FARM.runHoldW(true)
        local away = Vector3.new(p.X - tendril.X, 0, p.Z - tendril.Z)
        local direction = FARM.runSteer(root, away.Magnitude > 0.1 and away.Unit or Vector3.new(1, 0, 0), now)
        FARM.runLook(camera, root, p + direction * 10)
        local step = FARM.stepLength(now)
        local x, z = p.X + direction.X * step, p.Z + direction.Z * step
        local floor = FARM.runFloorY(x, R.fleeY, z)
        local y = floor and (floor + R.hipOffset) or R.fleeY
        R.fleeY = y
        FARM.setRootPosition(root, Vector3.new(x, y, z))
        return
    end

    if (R.phase == "dive" or R.phase == "hide") and (chasing or not danger) and FARM.runFloorDone() and FARM.runRushElevator(root, chasing and "Twisted chasing, running to the elevator" or "Running to the elevator") then
        return
    end

    if GOLDEN.Busy or (FireProximityPrompt and FireProximityPrompt.Preparing) then
        R.SetupSpot = R.SetupSpot or ((R.phase == "hide" and R.Cover) or root.Position)
        FARM.runHoldW(false)
        if R.noCollide then
            FARM.runFreeze(root)
            FARM.setRootPosition(root, R.SetupSpot)
        end
        FARM.setStatus("Setting up memory features, staying put")
        return
    end
    R.SetupSpot = nil

    if R.phase == "dive" then
        FARM.runCollide(false)
        FARM.runFreeze(root)
        R.HideTrack = nil
        local DiveStat = R.DiveStat
        if DiveStat then
            if DiveStat.Machine and not DiveStat.Released then
                if FARM.runEngagedBy(DiveStat.Machine) == LocalPlayer.Name then
                    FARM.runLeaveMachine(now)
                else
                    DiveStat.Released = now - DiveStat.Start
                end
            end
            if DiveStat.Wrote then
                local real = FARM.realPosition(root)
                local pulled = FARM.flatDistance(real, DiveStat.Wrote)
                if pulled > 2 then
                    DiveStat.Snaps = DiveStat.Snaps + 1
                    DiveStat.Pulled = DiveStat.Pulled + pulled
                end
                DiveStat.Wrote = nil
            end
        end
        local p = FARM.runPathPosition(root)
        local real = FARM.realPosition(root)
        if FARM.flatDistance(p, real) > R.PathDrift then
            if DiveStat and not DiveStat.Behind then
                DiveStat.Behind = true
                FARM.debugNote(string.format("dive: real position (%.1f, %.1f, %.1f) is %.1f studs behind the written path, continuing from the real position", real.X, real.Y, real.Z, FARM.flatDistance(p, real)))
            end
            p = real
        end
        local Wrote = R.DiveWrote
        R.DiveWrote = nil
        if Wrote and now - Wrote.At <= 3 then
            local pulled = FARM.flatDistance(real, Wrote.Position)
            if pulled > R.SnapBack then
                FARM.debugNote(string.format("pulled back %.0f studs while escaping (anti-cheat or the game moved you), now at (%.1f, %.1f, %.1f), picking a new way", pulled, real.X, real.Y, real.Z))
                R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil
                R.CoverAt = 0
                p = real
            end
        end
        if not R.Cover and now >= R.CoverAt then
            R.CoverAt = now + R.CoverRescan
            R.Cover, R.CoverSpot = FARM.runFindCover(root, FARM.runCoverThreats(root), nil, R.CoverReach, 0)
        end

        local target = R.Cover
        if not target then
            local nearest = FARM.runNearestThreat(p, FARM.runCoverThreats(root))
            if not nearest then
                FARM.runHoldW(false)
                R.phase = "hide"
                return
            end
            local away = Vector3.new(p.X - nearest.X, 0, p.Z - nearest.Z)
            away = away.Magnitude > 0.1 and away.Unit or Vector3.new(1, 0, 0)
            local step = FARM.stepLength(now)
            local probe = math.max(step, 3)
            local climb = math.max(step, R.SinkMax + 1)
            local function floorUnder(x, y, z)
                local ok, hitY = pcall(function()
                    local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(0, -(R.hipOffset + 3), 0))
                    return hit and hit.Position.Y
                end)
                return ok and type(hitY) == "number" and hitY or nil
            end
            local refY = p.Y
            local standFix = FARM.sunkStand(p, R.HideSink)
            local sunk = standFix ~= nil
            if sunk then
                refY = standFix
                if now >= (R.SunkNoteAt or 0) then
                    R.SunkNoteAt = now + 5
                    FARM.debugNote(string.format("escape: you are %.1f studs under the floor (height %.1f, collision is off), climbing back onto it", standFix - p.Y, standFix))
                end
            else
                local feetY = floorUnder(p.X, p.Y, p.Z)
                local gap = feetY and p.Y - feetY - R.hipOffset
                if gap and gap >= -R.HideSink and gap <= R.SinkMax then R.DiveFloorY, R.DiveFloorSpot = p.Y, p end
            end
            local direction, standY, standAt
            for _, turn in ipairs({0, 35, -35, 70, -70, 105, -105}) do
                local angle = math.rad(turn)
                local c, sn = math.cos(angle), math.sin(angle)
                local d = Vector3.new(away.X * c - away.Z * sn, 0, away.X * sn + away.Z * c)
                local floor = FARM.runFloorY(p.X + d.X * probe, refY, p.Z + d.Z * probe)
                if floor and math.abs(floor + R.hipOffset - refY) <= 3 then
                    direction, standY = d, floor + R.hipOffset
                    standAt = Vector3.new(p.X + d.X * probe, standY, p.Z + d.Z * probe)
                    break
                end
            end
            if not direction then
                for _, turn in ipairs({0, 35, -35, 70, -70, 105, -105}) do
                    local angle = math.rad(turn)
                    local c, sn = math.cos(angle), math.sin(angle)
                    local d = Vector3.new(away.X * c - away.Z * sn, 0, away.X * sn + away.Z * c)
                    local stand = FARM.runGroundY(p.X + d.X * probe, refY, p.Z + d.Z * probe)
                    if stand and math.abs(stand - refY) <= 3 then
                        direction, standY = d, stand
                        standAt = Vector3.new(p.X + d.X * probe, stand, p.Z + d.Z * probe)
                        if now >= (R.LowBackAt or 0) then
                            R.LowBackAt = now + 5
                            FARM.debugNote("no cover in reach and the floor probe from above hit cover geometry, backing away on the ground found from feet height")
                        end
                        break
                    end
                end
            end
            local holdY
            if not direction then
                local underY = floorUnder(p.X, refY, p.Z)
                if underY then
                    holdY = underY + R.hipOffset
                else
                    local Spot = R.DiveFloorSpot
                    local spotFloor = Spot and FARM.runFloorY(Spot.X, Spot.Y, Spot.Z)
                    if spotFloor and FARM.flatDistance(p, Spot) > 1 then
                        local back = Vector3.new(Spot.X - p.X, 0, Spot.Z - p.Z)
                        direction, standY = back.Unit, Spot.Y
                        if now >= (R.BlindBackAt or 0) then
                            R.BlindBackAt = now + 5
                            FARM.debugNote(string.format("escape: no floor under you, moving back to the last spot with floor %.0f studs away instead of backing over the edge", FARM.flatDistance(p, Spot)))
                        end
                    elseif spotFloor then
                        holdY = Spot.Y
                    else
                        direction, standY = away, R.DiveFloorY or refY
                        if now >= (R.BlindBackAt or 0) then
                            R.BlindBackAt = now + 5
                            FARM.debugNote(string.format("no cover in reach and raycasts see no floor at all (Roblox minimized?), backing away at the last floor height %.1f", standY))
                        end
                    end
                end
            end
            if not direction then
                FARM.runHoldW(false)
                local stay = Vector3.new(p.X, p.Y + math.clamp(holdY - p.Y, -climb, climb), p.Z)
                FARM.setRootPosition(root, stay)
                R.DiveWrote = {Position = stay, At = now}
                FARM.setStatus("No cover in reach and no floor to back away on, staying put")
                return
            end
            if standAt then R.DiveFloorY, R.DiveFloorSpot = standY, standAt end
            direction = FARM.runSteer(root, direction, now)
            FARM.runHoldW(true)
            FARM.runLook(camera, root, p + direction * 10)
            local target = Vector3.new(p.X + direction.X * step, p.Y + math.clamp(standY - p.Y, -climb, climb), p.Z + direction.Z * step)
            FARM.setRootPosition(root, target)
            R.DiveWrote = {Position = target, At = now}
            R.TravelLast, R.TravelLastAt = target, tick()
            FARM.setStatus("No cover in reach, moving away")
            return
        end

        local flat = Vector3.new(target.X - p.X, 0, target.Z - p.Z)
        if flat.Magnitude <= R.CoverArrive then
            FARM.runHoldW(false)
            FARM.setRootPosition(root, target)
            if DiveStat then
                local spent = math.max(now - DiveStat.Start, 0.001)
                local covered = FARM.flatDistance(DiveStat.From, target)
                FARM.debugNote(string.format("dive done: %.1f studs in %.2f s (%.1f studs/s, target %.1f), from machine %s, released %s, pulled back %d times (%.1f studs total)", covered, spent, covered / spent, FARM.travelSpeed(now), DiveStat.Machine and "yes" or "no", DiveStat.Released and string.format("after %.2f s", DiveStat.Released) or (DiveStat.Machine and "never" or "-"), DiveStat.Snaps, DiveStat.Pulled))
                R.DiveStat = nil
            end
            R.phase = "hide"
            R.HideStart = now
            R.WatcherAt = 0
            R.WatcherCache = nil
            R.CamperAt = 0
            R.CamperCache = nil
            R.BlockerCache = nil
            FARM.setStatus("Hiding in cover")
            return
        end
        if FARM.diveStuck(now, target, flat.Magnitude) then
            R.Cover, R.CoverSpot = nil, nil
            R.CoverAt = 0
            return
        end
        FARM.runHoldW(true)
        FARM.runLook(camera, root, target)
        local step = math.min(FARM.stepLength(now), flat.Magnitude)
        local direction = FARM.runSteer(root, flat.Unit, now, target)
        local y = p.Y + math.clamp(target.Y - p.Y, -step, step)
        local written = Vector3.new(p.X + direction.X * step, y, p.Z + direction.Z * step)
        FARM.setRootPosition(root, written)
        R.DiveWrote = {Position = written, At = now}
        if DiveStat then DiveStat.Wrote = written end
        FARM.setStatus(R.HopLabel and ("Sneaking through cover to " .. R.HopLabel) or "Twisted near, going into cover")
        return
    end

    if R.phase == "hide" then
        FARM.runCollide(false)
        FARM.runFreeze(root)
        local p = root.Position
        R.DiveWrote = nil
        local Track = R.HideTrack
        R.HideTrack = nil
        if Track and now - Track.At <= 3 and FARM.flatDistance(p, Track.Wrote) > R.SnapBack and FARM.flatDistance(p, Track.P) > R.SnapBack then
            local Pullers = FARM.runCoverThreats(root)
            if #Pullers > 0 then
                local nearest = FARM.runNearestThreat(p, Pullers)
                FARM.debugNote(string.format("pulled back %.0f studs out of %s (anti-cheat or the game moved you) to (%.1f, %.1f, %.1f), nearest twisted %.0f studs away, escaping again", FARM.flatDistance(p, Track.Wrote), R.Cover and "cover" or "the hiding spot", p.X, p.Y, p.Z, nearest and FARM.flatDistance(p, nearest) or -1))
                FARM.runDive(root, now, "Pulled back out of hiding, escaping again")
                return
            end
            FARM.debugNote(string.format("pulled back %.0f studs out of hiding, no twisted near, staying here", FARM.flatDistance(p, Track.Wrote)))
            R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil
            R.HideHold = p
        end
        if not R.HideHold or FARM.flatDistance(p, R.HideHold) > R.FallCatch or p.Y > R.HideHold.Y then R.HideHold = p end
        if not R.Cover and R.HideHold.Y - p.Y > R.FallCatch then FARM.noteFall(p, R.HideHold, R.phase) end
        local hold = R.Cover or R.HideHold
        local standFix = FARM.sunkStand(hold, R.HideSink)
        if standFix then
            local lifted = Vector3.new(hold.X, hold.Y + math.min(standFix - hold.Y, R.SinkMax + 1), hold.Z)
            if now >= (R.SunkHideAt or 0) then
                R.SunkHideAt = now + 5
                FARM.debugNote(string.format("hiding %.1f studs under the floor at (%.1f, %.1f, %.1f), the anti-cheat fly check drains there, lifting back to the floor height %.1f", standFix - hold.Y, hold.X, hold.Y, hold.Z, standFix))
            end
            if R.Cover then R.Cover = lifted else R.HideHold = lifted end
            hold = lifted
        end
        FARM.setRootPosition(root, hold)
        R.HideTrack = {Wrote = hold, P = p, At = now}
        if R.Cover then FARM.sealPosition(root, hold) end

        local coverOk, coverWhy = true, nil
        if R.Cover and R.CoverSpot then
            R.CoverAllowProps = R.CoverSpot.PropFallback or nil
            coverOk, coverWhy = FARM.coverUsable(R.CoverSpot.Entry)
            R.CoverAllowProps = nil
        end
        if not coverOk then
            if coverWhy == "prop" then FARM.debugNote(string.format("leaving a breakable prop at (%.1f, %.1f, %.1f), lethal twisted on the floor", p.X, p.Y, p.Z)) end
            R.Cover, R.CoverSpot = FARM.runFindCover(root, FARM.runCoverThreats(root), nil, R.CoverReach, 0, false, false, (FARM.runHopGoal(root, character)))
            R.CoverAt = now + R.CoverRescan
            R.clearSince = nil
            R.HopLabel = nil
            R.phase = "dive"
            FARM.setStatus(coverWhy == "prop" and "Lethal twisted near, moving into a wall" or "Hiding spot broke, changing cover")
            return
        end

        if R.CoverSpot and R.CoverSpot.Entry and FARM.coverBreakable(R.CoverSpot.Entry) and now >= (R.PropFleeAt or 0) then
            R.PropFleeAt = now + FARM.PROP_FLEE.Every
            local Breaker = FARM.propBreakerNear(p)
            if Breaker then
                FARM.debugNote(string.format("%s %.0f studs from my prop%s, leaving it before it gets smashed", Breaker.Label, Breaker.Distance, Breaker.Targeting and " and targeting me" or ""))
                R.Cover, R.CoverSpot = FARM.runFindCover(root, FARM.runCoverThreats(root), nil, R.CoverReach, 0, true, false, (FARM.runHopGoal(root, character)))
                R.CoverAt = now + R.CoverRescan
                R.clearSince = nil
                R.HopLabel = nil
                R.phase = "dive"
                FARM.setStatus(Breaker.Label .. " is coming for your prop, running")
                return
            end
        end

        local tendril = FARM.runHazardNear(p, now, R.SPROUT_FLEE_MARGIN)
        if tendril then
            local Threats = FARM.runCoverThreats(root)
            table.insert(Threats, {Position = tendril, Kill = R.KillDefault, Instant = 0, Name = "Hazard"})
            R.Cover, R.CoverSpot = FARM.runFindCover(root, Threats, nil, R.CoverReach, 0, false, false, (FARM.runHopGoal(root, character)))
            R.CoverAt = now + R.CoverRescan
            R.clearSince = nil
            R.HopLabel = nil
            R.phase = "dive"
            FARM.setStatus("Sprout tendril or active Rodger near, changing cover")
            return
        end

        local Threats = FARM.runCoverThreats(root)
        if not R.Cover and #Threats > 0 and (chasing or seen or panic) then
            if now >= (R.OpenHideNoteAt or 0) then
                R.OpenHideNoteAt = now + 5
                FARM.debugNote(string.format("standing in the open with no cover and %s, escaping again", chasing and tostring(R.ChaseWhy) or (panic and "a twisted is close" or "a twisted can see you")))
            end
            R.CoverAt = 0
            R.phase = "dive"
            FARM.setStatus("Not hidden, escaping again")
            return
        end
        if now >= (R.CamperAt or 0) then
            R.CamperAt = now + R.WatcherEvery
            local goal = FARM.runHopGoal(root, character)
            R.CamperCache = FARM.runCamper(p, Threats, goal) or false
            R.BlockerCache = FARM.runPathBlocker(p, goal, Threats) or false
        end
        local Camper = R.CamperCache or nil
        local Blocker = R.BlockerCache or nil
        if now - (R.HideStart or now) >= R.ExposedWait then
            R.WatcherCache = nil
        elseif now >= (R.WatcherAt or 0) then
            R.WatcherAt = now + R.WatcherEvery
            R.WatcherCache = FARM.runExitExposed(p, Threats) or false
        end
        local Watcher = R.WatcherCache or nil
        if chasing or seen or Camper or Watcher or Blocker or FARM.runHazardNear(p, now) or FARM.runBlotHandNear(p, root) then
            R.clearSince = nil
        elseif not R.clearSince then
            R.clearSince = now
        end

        local onLedge = R.CoverSpot and R.CoverSpot.Entry and R.CoverSpot.Entry.Ledge
        if chasing and not onLedge and now >= (R.LedgeAt or 0) then
            R.LedgeAt = now + 1
            local Chaser = FARM.kiteHunter(root, true)
            local spot, Spot = Chaser and FARM.runFindLedge(root, FARM.runCoverThreats(root), R.CoverReach, Chaser)
            if spot then
                FARM.debugNote(string.format("%s is chasing you in cover, moving to the ledge outside the wall %.0f studs away", Chaser.Label, FARM.flatDistance(p, spot)))
                R.Cover, R.CoverSpot, R.HopLabel = spot, Spot, nil
                R.clearSince = nil
                R.phase = "dive"
                FARM.setStatus("Chased, moving outside the wall")
                return
            end
        end
        local inWall = R.CoverSpot and R.CoverSpot.Entry and FARM.coverEdge(R.CoverSpot.Entry)
        if chasing and not inWall and now >= (R.KiteAt or 0) and FARM.kiteHunter(root) then
            R.KiteAt = now + 1
            local wall, Wall = FARM.runFindCover(root, FARM.runCoverThreats(root), nil, R.CoverReach, 0, true)
            if wall and Wall and Wall.Entry and FARM.coverEdge(Wall.Entry) then
                FARM.debugNote("kite: hunted outside an edge barrier, moving into one")
                R.Cover, R.CoverSpot, R.HopLabel = wall, Wall, nil
                R.clearSince = nil
                R.phase = "dive"
                FARM.setStatus("Hunted, moving into a wall")
                return
            end
        end
        local clear = R.clearSince and now - R.clearSince >= R.CLEAR_TIME
        local campDistance = Camper and FARM.flatDistance(p, Camper.Position)
        local camping = Camper and campDistance < Camper.Instant and Camper
        if not camping or camping.Name ~= R.CampName then R.CampName, R.CampSince = camping and camping.Name, now end
        local leaving = camping and R.CampLast and campDistance > R.CampLast + 0.5
        if now >= (R.CampLastAt or 0) then R.CampLast, R.CampLastAt = campDistance, now + 0.5 end
        if camping and not chasing and now - R.CampSince >= R.IchorlingCamp and now >= (R.IchorlingAt or 0) then
            R.IchorlingAt = now + R.IchorlingEvery
            local myName = LocalPlayer.Name
            local ichorling = FARM.ichorlingPosition(now, p)
            local Rest, Busy, BusyThreats = {}, {}, {}
            for _, Threat in ipairs(Threats) do
                if ichorling and Threat.Twisted and FARM.flatDistance(ichorling, Threat.Position) < R.IchorlingNear and FARM.twistedTarget(Threat.Twisted) ~= myName then
                    table.insert(Busy, Threat.Name)
                    table.insert(BusyThreats, Threat)
                else
                    table.insert(Rest, Threat)
                end
            end
            if not ichorling then
                if R.IchorlingNoted ~= R.CampSince then
                    R.IchorlingNoted = R.CampSince
                    FARM.debugNote(string.format("%s camping %.0f studs from you for %.1f s, no Ichorling with an EscortStatusMarker in workspace.Decoys", camping.Name, campDistance, now - R.CampSince))
                end
            elseif #Busy > 0 then
                local away = Vector3.new(p.X - ichorling.X, 0, p.Z - ichorling.Z)
                away = away.Magnitude > 0.1 and away.Unit or Vector3.new(1,0,0)
                local spot, Spot = FARM.runFindCover(root, Rest, nil, R.CoverReach, 0, true, false, p + away * R.IchorlingAway)
                local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
                for _, Threat in ipairs(spot and BusyThreats or {}) do
                    if FARM.flatDistance(spot, Threat.Position) < Threat.Kill + aura + R.IchorlingClear then
                        FARM.debugNote(string.format("ichorling: cover %.0f studs away rejected, it is inside %s's aura", FARM.flatDistance(p, spot), Threat.Name))
                        spot = nil
                        break
                    end
                end
                FARM.debugNote(string.format("ichorling: %s camping it %.0f studs from you for %.1f s without targeting you, %s", table.concat(Busy, ", "), campDistance, now - R.CampSince, spot and string.format("moving to cover %.0f studs away", FARM.flatDistance(p, spot)) or "no cover away from them found"))
                if spot then
                    R.Cover, R.CoverSpot = spot, Spot
                    R.HopLabel = nil
                    R.clearSince = nil
                    R.phase = "dive"
                    FARM.setStatus(string.format("%s is camping the Ichorling, moving to another spot", Busy[1]))
                    return
                end
            end
        end
        if not clear and camping and not leaving and not chasing and now - R.CampSince >= R.CampTime and now >= R.EscapeAt then
            R.EscapeAt = now + R.EscapeEvery
            FARM.debugNote(string.format("camper %s at %.0f studs (instant %.0f) for %.1f s", camping.Name, FARM.flatDistance(p, camping.Position), camping.Instant, now - R.CampSince))
            local spot, Spot = FARM.runFindCover(root, Threats, nil, R.CoverReach, 0, true, false, (FARM.runHopGoal(root, character)))
            if spot then
                R.Cover, R.CoverSpot = spot, Spot
                R.HopLabel = nil
                R.clearSince = nil
                R.phase = "dive"
                FARM.setStatus(string.format("%s is camping nearby, moving to safer cover", Camper.Name))
                return
            end
        end
        if not clear and #Threats > 0 and now >= R.SneakAt then
            R.SneakAt = now + R.SneakEvery
            local goal, radius, label, ignore = FARM.runHopGoal(root, character)
            if goal and FARM.flatDistance(p, goal) > (radius or 0) + R.HopDirect then
                local spot, Spot = FARM.runFindCover(root, Threats, goal, R.HopReach, R.HopGain, false, true, nil, chasing or seen)
                if spot then
                    R.Cover, R.CoverSpot = spot, Spot
                    R.HopLabel = label
                    R.hideIgnore = ignore
                    R.clearSince = nil
                    R.hideUntil = now + R.HIDE_MAX
                    R.phase = "dive"
                    return
                end
            end
        end
        if not clear and now < R.hideUntil then
            FARM.runHoldW(false)
            FARM.runRmb(false)
            local Nearby = Camper or Watcher
            FARM.setStatus(Nearby and string.format("Hiding in cover, %s is nearby", Nearby.Name) or (Blocker and string.format("Waiting, %s is in the way", Blocker.Name)) or "Hiding in cover")
            return
        end

        local goal, radius, label, ignore = FARM.runHopGoal(root, character)

        if goal and FARM.flatDistance(p, goal) > (radius or 0) + R.HopDirect then
            local spot, Spot = FARM.runFindCover(root, FARM.runCoverThreats(root), goal, R.HopReach, R.HopGain)
            if spot then
                R.Cover, R.CoverSpot = spot, Spot
                R.HopLabel = label
                R.hideIgnore = ignore
                R.clearSince = nil
                R.hideUntil = now + R.HIDE_MAX
                R.phase = "dive"
                return
            end
        end

        FARM.runHoldW(false)
        FARM.runRmb(false)
        R.hideIgnore = nil
        R.HopLabel = nil
        R.elevatorDive = nil
        R.PanicGraceUntil = now + R.PanicGrace
        R.Cover, R.CoverSpot = nil, nil
        R.InCover = true
        R.phase = "pick"
        return
    end

    if R.current and (R.phase == "aim" or R.phase == "working") then
        local ok, stand = pcall(function()
            return R.current.stand.Position
        end)
        local away = ok and stand and (root.Position - (stand + Vector3.new(0, R.STAND_Y, 0))).Magnitude > R.AT_MACHINE
        if away and R.current.model then
            for _, machine in ipairs(FARM.runMachines()) do
                if machine ~= R.current and machine.model == R.current.model and not FARM.runDone(machine) and not FARM.runTaken(machine) then
                    local okSlot, slot = pcall(function() return machine.stand.Position end)
                    if okSlot and slot and (root.Position - (slot + Vector3.new(0, R.STAND_Y, 0))).Magnitude <= R.AT_MACHINE then
                        FARM.debugNote(string.format("the game put me on the %s slot of the same machine, staying there", tostring(FARM.runMachineKind(machine))))
                        R.current = machine
                        away = false
                        break
                    end
                end
            end
        end
        if away then
            FARM.runRmb(false)
            FARM.runHoldW(false)
            R.current = nil
            R.phase = "pick"
            FARM.setStatus("Not at the machine, going back")
            return
        end
    end

    if R.current and R.targetKind == "machine" and (R.phase == "tween" or R.phase == "aim" or R.phase == "working") and FARM.runConnie(R.current) then
        FARM.runStopTravel()
        FARM.runLeaveMachine(tick())
        R.current = nil
        R.phase = "pick"
        FARM.setStatus("Connie got into the machine, leaving")
        return
    end

    if R.current and R.targetKind == "machine" and (R.phase == "tween" or R.phase == "aim" or R.phase == "working") and FARM.runTaken(R.current) then
        FARM.runStopTravel()
        FARM.runLeaveMachine(tick())
        R.current = nil
        R.phase = "pick"
        FARM.setStatus("Another player took the machine, leaving")
        return
    end

    if R.current and R.targetKind == "machine" and (R.phase == "tween" or R.phase == "aim" or R.phase == "working") and FARM.runBlotMachine(R.current, root, now) then
        FARM.runRmb(false)
        FARM.runHoldW(false)
        if R.phase == "working" then
            R.leaveAt = 0
            FARM.runLeaveMachine(now)
        end
        if R.phase == "tween" then
            R.Adrift = true
        elseif R.noCollide then
            FARM.runCollide(true)
        end
        R.current = nil
        R.phase = "pick"
        FARM.setStatus("Unsafe machine, leaving")
        return
    end

    local finishing = false
    if R.current and R.phase == "working" and (FARM.PILLOW.Left or 0) > FARM.PILLOW.FinishLeft then
        local cur, req, valid = FARM.runFill(R.current)
        finishing = valid and req > 0 and cur / req >= FARM.PILLOW.FinishAt
    end
    local itemWalk = R.collect ~= nil and R.phase == "tween" and R.targetKind ~= "buy"
    if (R.current or itemWalk) and not finishing and (R.phase == "tween" or R.phase == "aim" or R.phase == "working") and FARM.pillowOpen(now, root) then
        FARM.runRmb(false)
        FARM.runHoldW(false)
        FARM.runStopTravel()
        if R.phase == "working" or R.phase == "aim" then
            R.leaveAt = 0
            FARM.runLeaveMachine(tick())
            R.PillowLeaveUntil = now + FARM.PILLOW.LeaveFor
        end
        local leaving = itemWalk and not R.current and ("the walk to " .. tostring(R.collect.name or "an item")) or "the machine"
        R.current = nil
        R.collect = nil
        R.phase = "pick"
        FARM.debugNote(string.format("astro clock at %ds with %d star pillows out, leaving %s to collect them", math.ceil(FARM.PILLOW.Left or 0), FARM.PILLOW.Count or 0, leaving))
        FARM.setStatus("Astro clock running out, going for star pillows")
        return
    end

    if R.PillowLeaveUntil then
        if now >= R.PillowLeaveUntil then
            if STAMINA.onMachine(tick()) then FARM.debugNote("still on a machine " .. FARM.PILLOW.LeaveFor .. " s after leaving it for star pillows") end
            R.PillowLeaveUntil = nil
        elseif STAMINA.onMachine(tick()) then
            FARM.runLeaveDecoding(tick())
        else
            FARM.debugNote("left the machine for star pillows")
            R.PillowLeaveUntil = nil
        end
    end

    if FARM.runPillow(now, root, camera) then return end

    if FARM.runRewire(now, root, camera) then return end
    if FARM.runFlask(now, root, camera) then return end

    if R.phase == "pick" then
        if R.Adrift then
            FARM.runCollide(false)
            FARM.runFreeze(root)
            if not R.AdriftHold or tick() - R.AdriftHoldAt > R.PathKeep then R.AdriftHold = root.Position end
            R.AdriftHoldAt = tick()
            FARM.setRootPosition(root, R.AdriftHold)
        elseif not R.InCover then
            FARM.runCollide(true)
        end
        FARM.runRmb(false)
        FARM.runHoldW(false)

        if FARM.floorLimitHit() then
            R.current = nil
            R.sacrificeY = root.Position.Y
            R.phase = "sacrifice"
            FARM.setStatus(FARM.MASTERY.passiveDeath() and "Mastery: getting hit for the passive ability" or (FARM.MASTERY.runState == "done" and SETTINGS.masteryEnd and "Mastery done, ending the run" or (SETTINGS.farmDyleOnly and "Dyle's Floor beaten, ending the run" or ("Floor limit reached (" .. FARM.currentFloor() .. ")"))))
            return
        end

        if now < R.roomUntil then
            FARM.setStatus("Making room for an item")
            return
        end

        if FARM.runMakeRoom(now, character) then
            return
        end

        if FARM.dandySlotHit(now, root, character) then
            R.current = nil
            R.sacrificeY = root.Position.Y
            R.hurtFrom = FARM.health()
            R.SlotHit = now
            R.phase = "sacrifice"
            FARM.debugNote("bag full of heals with no slot for Dandy, taking one hit from a non-lethal twisted to use a heal")
            FARM.setStatus("Freeing a slot for Dandy, taking one hit")
            return
        end

        if FARM.MASTERY.needHit(now, character) then
            R.current = nil
            R.sacrificeY = root.Position.Y
            R.hurtFrom = FARM.health()
            R.SlotHit = nil
            R.phase = "sacrifice"
            FARM.setStatus("Mastery: inventory full of heals, taking a hit")
            return
        end

        local grab = FARM.runCollectTarget(root, character)
        if grab and FARM.runHazardNear(grab.prompt.Position, now, nil, grab.kind ~= "rodger") then
            grab = nil
        end
        if grab then
            R.current = nil
            R.collect = grab
            R.SpecialUntil = nil
            R.targetKind = grab.kind
            if grab.standY then
                local target = grab.prompt.Position
                local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
                local stop = flat.Magnitude > R.ApproachGap and (target - flat.Unit * R.ApproachGap) or target
                local floor = FARM.runFloorY(stop.X, math.max(root.Position.Y, target.Y), stop.Z)
                FARM.runTravelTo(root, Vector3.new(stop.X, target.Y, stop.Z), floor and (floor + R.hipOffset) or grab.standY)
            else
                FARM.runTravelTo(root, grab.prompt.Position, grab.prompt.Position.Y + R.COLLECT_Y)
            end
            R.phase = "tween"
            FARM.setStatus("Moving to " .. FARM.grabLabel(grab))
            return
        end

        local study = FARM.runResearchTarget(root)
        if study and study.kind == "rodger" then
            R.current = nil
            R.collect = study
            R.targetKind = "rodger"
            FARM.runTravelTo(root, study.prompt.Position, study.prompt.Position.Y + R.COLLECT_Y)
            R.phase = "tween"
            FARM.setStatus("Moving to Twisted Rodger")
            return
        elseif study then
            R.current = nil
            R.collect = nil
            R.research = study
            R.researchY = root.Position.Y
            R.researchStart = now
            R.researchArrived = nil
            R.RazzleSpot, R.RazzleOrigin, R.RazzleFree, R.RazzleAt, R.RazzleStepAt = nil, nil, nil, 0, nil
            R.facePoint = nil
            R.faceAt = 0
            R.researchGrabbed = nil
            R.BlotEdge = nil
            R.researchCount = FARM.runResearchCount()
            R.phase = "research"
            FARM.setStatus("Moving to " .. FARM.runResearchName(study.name) .. " for research")
            return
        end

        if FARM.MASTERY.travelOnly() then
            local spot = FARM.MASTERY.wanderPoint(root)
            if spot then
                R.current = nil
                R.collect = nil
                R.targetKind = "wander"
                FARM.runTravelTo(root, spot, spot.Y + R.hipOffset)
                R.phase = "tween"
                FARM.setStatus("Mastery: walking for Travel")
                return
            end
        end

        R.targetKind = "machine"
        R.collect = nil

        local best, bestDistance, bestRank
        local blocked = false
        local blotBlocked = false
        local takenBlocked = false
        local guardedBest, guardedDistance, guardedRank, Guard
        local Threats = FARM.runCoverThreats(root, true)
        local Ranks = FARM.runMachineRanks()
        for _, machine in ipairs(FARM.runMachines()) do
            if not FARM.runDone(machine) then
                if FARM.runConnie(machine) then
                    blocked = true
                elseif FARM.runTaken(machine) then
                    takenBlocked = true
                elseif FARM.runBlotMachine(machine, root, now) then
                    blotBlocked = true
                else
                    local d = (machine.stand.Position - root.Position).Magnitude
                    local rank = FARM.runMachineRank(machine, Ranks)
                    local Guarding = FARM.runGuarded(machine, Threats)
                    if Guarding then
                        if not guardedDistance or rank < guardedRank or (rank == guardedRank and d < guardedDistance) then
                            guardedBest, guardedDistance, guardedRank, Guard = machine, d, rank, Guarding
                        end
                    elseif not bestDistance or rank < bestRank or (rank == bestRank and d < bestDistance) then
                        best, bestDistance, bestRank = machine, d, rank
                    end
                end
            end
        end

        if best then
            R.GuardSince = nil
        elseif guardedBest then
            R.GuardSince = R.GuardSince or now
            if now - R.GuardSince < R.GuardWait then
                R.current = nil
                if FARM.runSettle(root, now) then return end
                R.WaitAt = now
                FARM.setStatus(string.format("%s is near the machine, waiting (%ds)", Guard.Name, math.ceil(R.GuardWait - (now - R.GuardSince))))
                return
            end
            best = guardedBest
        end

        if not best and blocked then
            R.current = nil
            if FARM.runSettle(root, now) then return end
            R.WaitAt = now
            FARM.setStatus("Connie is inside the last machine, waiting")
            return
        end

        if not best and takenBlocked then
            R.current = nil
            if FARM.runSettle(root, now) then return end
            R.WaitAt = now
            FARM.setStatus("Another player is on the last machine, waiting")
            return
        end

        if not best and blotBlocked then
            R.current = nil
            if FARM.runBlotHandNear(root.Position, root) then
                FARM.runDive(root, now, "Blot hand next to the machine, diving")
            elseif not FARM.runSettle(root, now) then
                R.WaitAt = now
                FARM.setStatus("Unsafe machine, waiting")
            end
            return
        end

        if not best and FARM.flaskOpen() then
            R.current = nil
            if FARM.runSettle(root, now) then return end
            R.WaitAt = now
            FARM.setStatus("Flask experiment: waiting for a safe path to the next beaker")
            return
        end

        if not best and FARM.cageOpen() then
            R.current = nil
            if FARM.runSettle(root, now) then return end
            R.WaitAt = now
            FARM.setStatus(FARM.spared() and "Spared: Twisteds ignore you, waiting to lure one into a cage" or "Cage experiment: waiting for a Twisted to lure")
            return
        end

        if not best then
            local Gourdy = FARM.runGourdyResearch()
            if Gourdy then
                local key = FARM.runKey(Gourdy)
                if R.GourdyWaitKey ~= key then
                    R.GourdyWaitKey = key
                    R.GourdyWaitUntil = now + R.GourdyWait
                end
                if now < R.GourdyWaitUntil then
                    R.current = nil
                    if FARM.runSettle(root, now) then return end
                    R.WaitAt = now
                    FARM.setStatus(string.format("Waiting for Twisted Gourdy to emerge for research (%ds)", math.ceil(R.GourdyWaitUntil - now)))
                    return
                end
            end
            local rings = not FARM.elevatorReopened() and FARM.ringsPending() or 0
            if rings > 0 then
                R.current = nil
                if FARM.runSettle(root, now) then return end
                R.WaitAt = now
                local hud = FARM.RINGS.Waiting and FARM.cageText() or ""
                FARM.setStatus(FARM.RINGS.Waiting and (hud ~= "" and ("Final floor: " .. hud) or "Final floor: waiting for the next ring or the elevator") or string.format("Waiting for the next ring to open (%d machines left)", rings))
                return
            end
            local base = FARM.runElevatorBase()
            if not base then
                FARM.setStatus("No elevator found")
                return
            end

            R.current = nil
            FARM.runTravelTo(root, base.Position, base.Position.Y + 3)
            R.phase = "toElevator"
            FARM.setStatus("Moving to elevator")
            return
        end

        best = FARM.runPreferSlot(best, root, now)
        R.current = best
        FARM.runTravelTo(root, best.stand.Position, best.stand.Position.Y + R.STAND_Y)
        R.phase = "tween"
        FARM.setStatus("Moving to machine")
        return
    end

    FARM.crumb("phase " .. tostring(R.phase))
    if R.phase == "tween" or R.phase == "toElevator" then
        FARM.crumbTravel()
        FARM.crumb("travel collide off")
        FARM.runCollide(false)
        FARM.crumb("travel freeze")
        FARM.runFreeze(root)
        FARM.crumb("travel hold w")
        FARM.runHoldW(true)
        FARM.crumb("travel look")
        FARM.runLook(camera, root, R.goalPos)
        FARM.crumb("travel read position")
        local real = FARM.rootPosition(root)
        local Last = R.TravelLast
        local dropping = R.FallRealY ~= nil and real.Y < R.FallRealY - R.FallDrop
        R.FallRealY = real.Y
        if Last and dropping and tick() >= (R.FallOffUntil or 0) and tick() - R.TravelLastAt <= R.PathKeep and Last.Y - real.Y > R.FallCatch and FARM.flatDistance(real, Last) < R.FallCatch then
            local caught = tick()
            if caught - (R.FallCaughtAt or 0) > R.FallGiveUp then R.FallBurstAt = caught end
            R.FallCaughtAt = caught
            if caught - R.FallBurstAt > R.FallGiveUp then
                R.FallOffUntil = caught + R.FallPause
                FARM.debugNote(string.format("fall catch kept firing for %.1f s at (%.1f, %.1f, %.1f), letting travel continue for %d s", R.FallGiveUp, real.X, real.Y, real.Z, R.FallPause))
            else
                FARM.noteFall(real, Last, R.phase)
                FARM.setRootPosition(root, Last)
                FARM.runFreeze(root)
                R.TravelLastAt = tick()
                return
            end
        end
        if R.Path and tick() - R.PathAt <= R.PathKeep and (FARM.flatDistance(real, R.Path) > R.MovedByGame or math.abs(real.Y - R.Path.Y) > R.MovedByGame) then
            if (real - R.Path).Magnitude > R.MovedByGameMax then
                FARM.debugNote(string.format("ignored an impossible position jump of %.0f studs to (%.1f, %.1f, %.1f), staying on the path at (%.1f, %.1f, %.1f)", (real - R.Path).Magnitude, real.X, real.Y, real.Z, R.Path.X, R.Path.Y, R.Path.Z))
                R.BodyCheckAt = 0
                return
            end
            local okCheck, check = pcall(function()
                return root.Position
            end)
            if okCheck and check and FARM.flatDistance(check, R.Path) <= R.MovedByGame and math.abs(check.Y - R.Path.Y) <= R.MovedByGame then
                FARM.debugNote(string.format("ignored a bad position read (%.1f, %.1f, %.1f), the part is still at (%.1f, %.1f, %.1f)", real.X, real.Y, real.Z, check.X, check.Y, check.Z))
                R.BodyCheckAt = 0
                return
            end
            FARM.debugNote(string.format("moved by the game (%.1f studs), restarting travel from (%.1f, %.1f, %.1f)", (real - R.Path).Magnitude, real.X, real.Y, real.Z))
            R.Path = nil
            FARM.runTravelTo(root, R.goalPos, R.goalY)
            local pushed = tick()
            R.PushCount = (R.PushSpot and pushed - R.PushAt <= R.PushWindow and FARM.flatDistance(real, R.PushSpot) <= R.PushNear) and R.PushCount + 1 or 1
            R.PushSpot, R.PushAt = real, pushed
            if R.PushCount >= R.PushLimit then
                R.PushCount = 0
                R.PushRestUntil = pushed + R.PushRest
                FARM.debugNote(string.format("pushed back %d times at the same spot, resting %d s before travelling on", R.PushLimit, R.PushRest))
            end
        end
        if R.PushRestUntil and tick() < R.PushRestUntil then
            FARM.runHoldW(false)
            local ground = FARM.runGroundY(real.X, real.Y, real.Z)
            if ground and math.abs(ground - real.Y) > 0.2 then
                local limit = FARM.stepLength(now)
                FARM.setRootPosition(root, Vector3.new(real.X, real.Y + math.clamp(ground - real.Y, -limit, limit), real.Z))
            end
            R.travelStart, R.startY = real, real.Y
            FARM.setStatus(string.format("Pushed back by the game, waiting (%ds)", math.ceil(R.PushRestUntil - tick())))
            return
        end

        FARM.crumb("travel path position")
        local p = FARM.runPathPosition(root)
        local flat = Vector3.new(R.goalPos.X - p.X, 0, R.goalPos.Z - p.Z)
        local distance = flat.Magnitude
        local total = Vector3.new(R.goalPos.X - R.travelStart.X, 0, R.goalPos.Z - R.travelStart.Z).Magnitude
        local collecting = R.phase == "tween" and R.targetKind ~= "machine" and R.collect ~= nil
        local radius = (R.phase == "toElevator") and R.ELEV_ARRIVE or ((collecting or R.targetKind == "rewire") and (R.targetKind == "buy" and R.BUY_ARRIVE or R.COLLECT_ARRIVE)) or R.ARRIVE

        if distance <= radius then
            if FARM.Debug.Enabled and R.travelAt then
                local spent = tick() - R.travelAt
                FARM.debugNote(string.format("arrived (%s) after %.1f s, %.1f studs, avg %.1f studs/s, target %.1f", R.phase == "toElevator" and "elevator" or tostring(R.targetKind), spent, total, spent > 0 and total / spent or 0, FARM.travelSpeed(now)))
            end
            if R.goalY and math.abs(p.Y - R.goalY) > 2 then FARM.setRootPosition(root, Vector3.new(p.X, R.goalY, p.Z)) end
            FARM.sealPosition(root, Vector3.new(p.X, (R.goalY and math.abs(p.Y - R.goalY) > 2) and R.goalY or p.Y, p.Z))
            R.Adrift = false
            FARM.runCollide(true)
            FARM.runHoldW(false)
            if R.phase == "toElevator" then
                FARM.runRmb(false)
                R.elevatorHold = "armed"
                R.phase = "waitFloor"
                FARM.setStatus("In elevator")
                return
            end

            if collecting then
                FARM.runRmb(false)
                FARM.runFreeze(root)
                R.buyTapes = FARM.runTapes()
                R.phase = "collect"
                R.collectTries = 0
                R.at = now
                R.collectDeadline = now + R.COLLECT_GRACE
                return
            end

            if R.targetKind == "rewire" then
                R.targetKind = "machine"
                FARM.runFreeze(root)
                R.phase = "rewire"
                if FARM.REWIRE.Stage == "travel" then FARM.REWIRE.Stage, FARM.REWIRE.At = "open", 0 end
                return
            end

            if R.targetKind == "wander" then
                R.targetKind = "machine"
                R.phase = "pick"
                return
            end

            if FARM.onArrive then FARM.onArrive() end
            R.phase = "aim"
            R.at = now + R.AIM_MAX
            return
        end

        local step = math.min(FARM.stepLength(now), distance)
        R.Stat.Wrote = R.Stat.Wrote + step
        FARM.crumb("travel steer")
        local direction = FARM.runSteer(root, flat.Unit, now, R.goalPos)
        local t = total > 0 and math.clamp(1 - distance / total, 0, 1) or 1
        local y = R.startY + (R.goalY - R.startY) * t
        FARM.crumb("travel ground")
        local ground = FARM.runGroundY(p.X, p.Y, p.Z, R.goalY > R.startY + 2 and math.max(y - p.Y, 0) or 0)
        if ground then
            local limit = FARM.stepLength(now)
            y = p.Y + math.clamp(ground - p.Y, -limit, limit)
        end
        local target = Vector3.new(p.X + direction.X * step, y, p.Z + direction.Z * step)
        FARM.crumb("travel write position")
        FARM.setRootPosition(root, target)
        FARM.crumb("travel write done")
        R.TravelLast, R.TravelLastAt = target, tick()
        return
    end

    if R.phase == "research" then
        local target = R.research
        local label = target and FARM.runResearchName(target.name) or ""
        local okPosition, goal = pcall(function()
            return target.part.Position
        end)

        local function finish(status, retry)
            if target and not retry then
                R.researched[target.key] = true
            end
            FARM.runSprintOff()
            R.facePoint = nil
            R.faceAt = 0
            R.research = nil
            FARM.runHalt()
            if status then
                FARM.setStatus(status)
            end
            R.phase = "pick"
        end

        local function escape()
            if target.kind == "razzle" then
                FARM.runRazzleLeave(root, now, target, label)
            elseif FARM.runDangerous(target.model) then
                FARM.runDive(root, now, "Got research from " .. label .. ", diving")
            else
                FARM.setStatus("Got research from " .. label .. ", moving on")
            end
        end

        if not target or target.model.Parent == nil or not okPosition or not goal then
            finish()
            return
        end

        if target.kind == "blot" then
            local count = FARM.runResearchCount()
            if count and R.researchCount and count > R.researchCount then
                FARM.debugNote(string.format("blot research confirmed (%d -> %d), running away", R.researchCount, count))
                finish()
                FARM.runDive(root, now, "Got research from " .. label .. ", diving")
                return
            end
            if R.researchArrived and now - R.researchArrived >= R.RESEARCH_BLOT_WAIT then
                FARM.debugNote("blot research not confirmed at the hand edge, leaving to retry later")
                finish(nil, true)
                FARM.runDive(root, now, "No research from " .. label .. " yet, diving")
                return
            end
            if not R.BlotEdge then
                R.BlotEdge = FARM.runHandEdge(target.part, root.Position)
            end
            if R.BlotEdge then goal = R.BlotEdge end
        end

        if target.kind == "grab" then
            local okHold, holding = pcall(function()
                return target.model:GetAttribute("SquirmState") == "HOLDING" or target.model:GetAttribute("GrabbedPlayer") ~= nil
            end)
            if okHold and holding then
                R.researchGrabbed = true
                FARM.setStatus("Grabbed by " .. label)
                return
            elseif R.researchGrabbed then
                R.researchGrabbed = nil
                finish()
                escape()
                return
            end
        end

        local count = FARM.runResearchCount()
        local counted = target.kind == "near" and count and R.researchCount and count > R.researchCount
        local sawYou = (target.kind == "seen" or target.kind == "razzle") and FARM.runSawYou(target.model)
        if sawYou then
            FARM.sprintUpdate(now, false)
        end
        if counted or sawYou then
            if target.kind == "near" then
                finish("Got research from " .. label)
            else
                finish()
                escape()
            end
            return
        end

        local radius
        local standY
        if target.kind == "blot" then
            radius = R.RESEARCH_BLOT_ARRIVE
        elseif target.kind == "grab" then
            radius = R.RESEARCH_GRAB_ARRIVE
        elseif target.kind == "near" then
            radius = R.RESEARCH_NEAR[target.name]
        elseif target.kind == "razzle" then
            if not R.researchArrived and now >= (R.RazzleAt or 0) then
                R.RazzleAt = now + 2
                local spot, free, origin, wall = FARM.runRazzleSpot(target, root)
                if spot then
                    if not R.RazzleSpot or FARM.flatDistance(spot, R.RazzleSpot) > 2 then FARM.debugNote(string.format("razzle spot: %.0f studs from it with a clear line at (%.1f, %.1f, %.1f), %s", free, spot.X, spot.Y, spot.Z, wall and "in front of a wall or prop" or "open floor, nothing to hide at")) end
                    R.RazzleSpot, R.RazzleFree, R.RazzleOrigin = spot, free, origin
                elseif not R.RazzleSpot then
                    FARM.debugNote("razzle spot: no clear line found, going close instead")
                end
            end
            if R.RazzleSpot then
                goal = R.RazzleSpot
                radius = R.RESEARCH_FACE_ARRIVE
            else
                radius = R.RESEARCH_RAZZLE_NEAR
            end
        else
            local instant = FARM.runChaser(target.model)
            radius = math.max(instant * R.RESEARCH_SEEN_SCALE, 4)
            if not R.researchArrived then
                if now >= (R.faceAt or 0) then
                    R.faceAt = now + R.RESEARCH_FACE_REFRESH
                    R.facePoint = FARM.runFacePoint(target)
                end
                if R.facePoint then
                    goal = R.facePoint
                    standY = R.facePoint.Y
                    radius = R.RESEARCH_FACE_ARRIVE
                end
            end
        end

        if not standY then
            local floor = FARM.runFloorY(goal.X, root.Position.Y, goal.Z)
            standY = floor and (floor + R.hipOffset) or R.researchY
        end

        local p = FARM.runPathPosition(root)
        standY = FARM.runGroundY(p.X, p.Y, p.Z, math.max(goal.Y - p.Y, 0)) or standY
        local flat = Vector3.new(goal.X - p.X, 0, goal.Z - p.Z)
        local distance = flat.Magnitude
        local wait = (target.kind == "grab" and R.RESEARCH_GRAB_WAIT) or (target.kind == "razzle" and R.RESEARCH_RAZZLE_WAIT) or (target.kind == "blot" and R.RESEARCH_BLOT_WAIT + 1) or R.COLLECT_TRIES * R.COLLECT_RETRY

        if R.researchArrived and now - R.researchArrived >= wait then
            finish("No research from " .. label .. ", skipping")
            return
        end

        if not R.researchArrived and now - R.researchStart >= R.RESEARCH_TRAVEL_MAX then
            finish("Could not reach " .. label .. ", skipping")
            return
        end

        if (distance <= radius and math.abs(p.Y - standY) <= 1.5) or R.researchArrived then
            R.researchArrived = R.researchArrived or now
            if R.noCollide then
                FARM.runCollide(true)
            end
            if target.kind == "razzle" then
                if R.RazzleSpot and R.RazzleOrigin and now >= (R.RazzleStepAt or R.researchArrived + R.RESEARCH_RAZZLE_PATIENCE) and R.RazzleFree > R.RESEARCH_RAZZLE_LEAST then
                    R.RazzleStepAt = now + R.RESEARCH_RAZZLE_PATIENCE
                    R.RazzleFree = math.max(R.RazzleFree - R.RESEARCH_RAZZLE_STEP, R.RESEARCH_RAZZLE_LEAST)
                    local line = Vector3.new(R.RazzleSpot.X - R.RazzleOrigin.X, 0, R.RazzleSpot.Z - R.RazzleOrigin.Z)
                    if line.Magnitude > 0.1 then R.RazzleSpot = Vector3.new(R.RazzleOrigin.X + line.Unit.X * R.RazzleFree, R.RazzleSpot.Y, R.RazzleOrigin.Z + line.Unit.Z * R.RazzleFree) end
                    FARM.debugNote(string.format("razzle not awake yet, stepping in to %.0f studs", R.RazzleFree))
                end
                local center = R.RazzleSpot or p
                local out = Vector3.new(p.X - center.X, 0, p.Z - center.Z)
                local away = out.Magnitude > 0.1 and out.Unit or Vector3.new(1, 0, 0)
                local heading = Vector3.new(-away.Z, 0, away.X) + away * math.clamp((R.RESEARCH_RAZZLE_CIRCLE - out.Magnitude) / 2, -1, 1)
                FARM.runFace(camera, root, p + heading.Unit * 10)
                FARM.runHoldW(true)
                FARM.sprintUpdate(now, true)
                FARM.setStatus(string.format("Sprinting in sight of %s to wake it (%.1fs)", label, math.max(wait - (now - R.researchArrived), 0)))
                return
            end
            FARM.runHoldW(false)
            if target.kind == "seen" then
                FARM.runFace(camera, root, goal)
            else
                FARM.runRmb(false)
            end
            FARM.setStatus(string.format("Letting %s see you (%.1fs)", label, math.max(wait - (now - R.researchArrived), 0)))
            return
        end

        FARM.setStatus(string.format("Moving to %s for research (%d)", label, math.floor(distance)))
        FARM.runLook(camera, root, goal)
        FARM.runHoldW(true)
        FARM.runCollide(false)
        FARM.runFreeze(root)
        local speed = FARM.stepLength(now)
        local step = math.min(speed, distance)
        R.Stat.Wrote = R.Stat.Wrote + step
        local direction = distance > 0.01 and FARM.runSteer(root, flat.Unit, now, goal) or Vector3.new(0, 0, 0)
        local y = p.Y + math.clamp(standY - p.Y, -speed, speed)
        FARM.setRootPosition(root, Vector3.new(p.X + direction.X * step, y, p.Z + direction.Z * step))
        return
    end

    if R.phase == "sacrifice" and R.hurtFrom then
        local health = FARM.health()
        local hit = health ~= nil and health < R.hurtFrom
        local monster = FARM.runNearestTwisted(root, true)
        local lethal = R.SlotHit and FARM.lethalNear(root, FARM.SLOT_HIT.LethalRange)
        local late = R.SlotHit and now - R.SlotHit > FARM.SLOT_HIT.Timeout
        if hit or not monster or lethal or late or not (FARM.MASTERY.itemMode() or R.SlotHit) then
            if R.SlotHit then
                if hit then
                    R.SlotHeal = true
                    FARM.debugNote("slot hit taken, using a heal to free the slot")
                else
                    FARM.SLOT_HIT.BlockUntil = now + FARM.SLOT_HIT.Block
                    FARM.debugNote(string.format("slot hit stopped (%s), trying again in %d s", lethal and (lethal .. " is near") or (late and "no hit in time" or "no twisted"), FARM.SLOT_HIT.Block))
                end
                R.SlotHit = nil
            elseif not hit then
                FARM.MASTERY.hitBlockUntil = now + 10
            end
            R.hurtFrom = nil
            FARM.runHoldW(false)
            if R.noCollide then
                FARM.runCollide(true)
            end
            R.phase = "pick"
            return
        end
    end

    if R.phase == "sacrifice" then
        local monster, part = FARM.runNearestTwisted(root, R.hurtFrom ~= nil or FARM.MASTERY.passiveDeath())
        if not part and not R.hurtFrom and not FARM.floorLimitTwisted() then
            FARM.runHoldW(false)
            if R.noCollide then FARM.runCollide(true) end
            R.phase = "pick"
            return
        end
        if not part then
            FARM.runHalt()
            FARM.setStatus((FARM.MASTERY.runState == "done" and SETTINGS.masteryEnd and "Mastery done" or "Floor limit reached") .. ", no twisted found")
            return
        end

        local p = FARM.runPathPosition(root)
        local target = part.Position
        local flat = Vector3.new(target.X - p.X, 0, target.Z - p.Z)
        local distance = flat.Magnitude

        FARM.setStatus(string.format("%s, walking into %s (%d)", R.SlotHit and "Freeing a slot for Dandy" or R.hurtFrom and "Mastery: taking a hit" or (FARM.MASTERY.passiveDeath() and "Mastery: passive ability" or (FARM.MASTERY.runState == "done" and SETTINGS.masteryEnd and "Mastery done" or "Floor limit reached")), monster.Name, math.floor(distance)))
        FARM.runLook(camera, root, target)
        FARM.runHoldW(true)

        if distance <= R.SACRIFICE_TOUCH then
            if R.noCollide then
                FARM.runCollide(true)
            end
            return
        end

        FARM.runCollide(false)
        FARM.runFreeze(root)
        local step = math.min(FARM.stepLength(now), distance)
        local direction = flat.Unit
        FARM.setRootPosition(root, Vector3.new(p.X + direction.X * step, R.sacrificeY, p.Z + direction.Z * step))
        return
    end

    FARM.runCollide(true)

    if R.phase == "waitFloor" then
        FARM.runRmb(false)
        if FARM.elevatorWrong(now, root) then return end
        if FARM.runSafeInElevator(character) then FARM.promptHookPrepare() end
        for _, machine in ipairs(FARM.runMachines()) do
            if not FARM.runDone(machine) then
                R.phase = "pick"
                return
            end
        end
        local C = FARM.CAGE
        if SETTINGS.farmCages and PLACE_MODE == "main" and now >= (C.WaitScanAt or 0) then
            C.WaitScanAt = now + C.Every
            local State = FARM.cageState()
            if State and not State.Done and #State.Open > 0 then
                C.State, C.ScanAt = State, now + C.Every
                FARM.debugNote(string.format("cage floor: %d open cages, counter %s/%s, leaving the elevator", #State.Open, tostring(State.Filled), tostring(State.Needed)))
                R.phase = "pick"
                return
            end
        end
        local F = FARM.FLASK
        if SETTINGS.farmFlasks and PLACE_MODE == "main" and now >= (F.WaitScanAt or 0) then
            F.WaitScanAt = now + F.Every
            local List = FARM.flaskList()
            if List and #List > 0 and not FARM.elevatorReopened() then
                F.List, F.ScanAt = List, now + F.Every
                FARM.debugNote(string.format("flask floor: %d beakers, leaving the elevator", #List))
                R.phase = "pick"
                return
            end
        end
        return
    end

    if R.phase == "collect" then
        local target = R.collect
        if not (target and target.wrongSince) then
            FARM.runRmb(false)
        end

        if target and target.kind == "buy" and FARM.runTapes() < R.buyTapes then
            R.bought[target.name] = true
            R.skip[target.spot] = true
            R.collect = nil
            R.phase = "pick"
            return
        end

        if target and target.kind == "special" then
            R.SpecialUntil = R.SpecialUntil or now + R.SpecialHold
            if target.model.Parent == nil or now >= R.SpecialUntil then
                R.skip[target.spot] = true
                R.SpecialUntil = nil
                R.collect = nil
                R.phase = "pick"
                return
            end
            FARM.setStatus("Collecting " .. R.SpecialName)
            return
        end

        if target and target.kind == "capsule" and target.name == "Capsule" then
            target.Since = target.Since or now
            if now - target.Since > FARM.EXPERIMENT.CapsuleTimeout then
                FARM.experimentFailed(string.format("timeout %.0f s", now - target.Since))
                R.skip[target.spot] = true
                R.collect = nil
                R.phase = "pick"
                return
            end
        end

        if target and target.kind == "door" and doorUsed(target.model) then
            FARM.debugNote(string.format("trick or treat door used after %d tries", R.collectTries))
            R.skip[target.spot] = true
            R.collect = nil
            R.phase = "pick"
            return
        end

        if target and (not FARM.instanceLive(target, "model") or (target.prompt and not FARM.instanceLive(target, "prompt"))) then
            FARM.debugNote(string.format("%s %s is gone (object freed), dropping it", tostring(target.kind), tostring(target.name)))
            if target.kind == "buy" then R.bought[target.name] = true end
            R.collect = nil
            R.phase = "pick"
            return
        end

        if target and (target.kind == "item" or target.kind == "capsule" or target.kind == "event") and target.model.Parent ~= nil and not FARM.hasPrompt(target.prompt) then
            FARM.debugNote(string.format("%s %s has no ProximityPrompt any more, skipping it", target.kind, target.name))
            R.skip[target.spot] = true
            R.collect = nil
            R.phase = "pick"
            return
        end

        if not target or target.model.Parent == nil or (target.kind ~= "quest" and target.kind ~= "door" and target.kind ~= "jailbreak" and not target.model:FindFirstChild("Prompt")) then
            if target and target.kind == "buy" then
                R.bought[target.name] = true
            end
            R.collect = nil
            R.phase = "pick"
            return
        end

        local okPos, position = pcall(function()
            return target.prompt.Position
        end)
        local flat = okPos and position and Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z).Magnitude or 0
        if flat > R.LOST then
            R.phase = "pick"
            return
        end

        if target.kind ~= "buy" then
            local p = root.Position
            local aura = SETTINGS.farmAvoidAura or R.AvoidMargin
            for _, Threat in ipairs(FARM.frameThreats(root, now)) do
                local dx, dz = p.X - Threat.Position.X, p.Z - Threat.Position.Z
                local distance = math.sqrt(dx * dx + dz * dz)
                if Threat.Name ~= "Hazard" and distance < Threat.Kill + aura + R.CollectDodge then
                    local Dodge = R.CollectDodging
                    if not Dodge or Dodge.Name ~= Threat.Name then
                        Dodge = {Name = Threat.Name, Start = now, Distance = distance}
                        R.CollectDodging = Dodge
                    end
                    local closing = now - Dodge.Start >= R.CollectDodgeGive and distance < Dodge.Distance - R.CollectDodgeClose
                    if distance < Threat.Kill + aura or closing then
                        FARM.debugNote(string.format("collect dodge gave up: %s at %.1f studs (started at %.1f), diving", Threat.Name, distance, Dodge.Distance))
                        R.CollectDodging = nil
                        R.collect = nil
                        FARM.runDive(root, now, string.format("%s closing in near %s, diving", Threat.Name, FARM.grabLabel(target)))
                        return
                    end
                    local away = distance > 0.01 and Vector3.new(dx / distance, 0, dz / distance) or Vector3.new(1, 0, 0)
                    FARM.setRootPosition(root, p + FARM.runSteer(root, away, now) * FARM.stepLength(now))
                    FARM.setStatus(string.format("Dodging %s near %s", Threat.Name, FARM.grabLabel(target)))
                    return
                end
            end
            R.CollectDodging = nil
        end

        if target.kind == "buy" and okPos and position and not FARM.promptHookReady() then
            if FARM.runPromptShows(target.name) == false then
                target.wrongSince = target.wrongSince or now
                if now - target.wrongSince < 3 then
                    FARM.runFace(camera, root, position)
                    if flat > 1.5 then
                        local direction = FARM.runSteer(root, Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z).Unit, now, position)
                        local step = math.min(flat - 1.5, FARM.stepLength(now))
                        FARM.setRootPosition(root, root.Position + direction * step)
                    end
                    FARM.setStatus("Aiming at " .. FARM.grabLabel(target))
                    return
                end
                R.skip[target.spot] = true
                R.collect = nil
                R.phase = "pick"
                FARM.runRmb(false)
                return
            end
            target.wrongSince = nil
        end

        if (target.kind == "quest" or target.kind == "door" or target.kind == "jailbreak") and okPos and position and not FARM.nativePrompt() then
            FARM.runFace(camera, root, position)
        end

        if now >= R.at then
            if target.kind == "buy" then
                local okCost, cost = pcall(UI.read, target.model:FindFirstChild("Cost"))
                local price = (okCost and type(cost) == "number" and cost > 0) and math.ceil(cost - 0.001) or target.price
                local tapes = FARM.runTapes()
                if price and tapes < price then
                    FARM.debugNote(string.format("not buying %s: costs %d tapes, have %d", target.name, price, tapes))
                    R.bought[target.name] = true
                    R.skip[target.spot] = true
                    R.collect = nil
                    R.phase = "pick"
                    FARM.runRmb(false)
                    return
                end
            end
            if R.collectTries >= R.COLLECT_TRIES then
                if target.kind == "capsule" and target.name == "Capsule" then FARM.experimentFailed(R.collectTries .. " tries") end
                R.skip[target.spot] = true
                R.collect = nil
                R.phase = "pick"
                return
            end

            local hooked = R.HookKinds[target.kind] and FARM.firePrompt(target.prompt, (target.kind == "quest" or target.kind == "jailbreak") and target.model or nil)
            if hooked == "busy" then return end
            if not hooked then
                if target.kind == "door" or target.kind == "jailbreak" then
                    if not KEYS.hold(R.E_KEY, R.DoorHold) then return end
                elseif not KEYS.tap(R.E_KEY) then
                    return
                end
            end
            if target.kind == "rodger" then
                R.skip[target.spot] = true
                if target.key then
                    R.researched[target.key] = true
                end
            end
            R.collectTries = R.collectTries + 1
            R.at = now + R.COLLECT_RETRY
            FARM.setStatus((target.kind == "buy" and "Buying " or (target.kind == "door" and "Opening " or (target.kind == "jailbreak" and "Freeing " or "Collecting "))) .. FARM.grabLabel(target))
        end
        return
    end

    if R.phase == "aim" then
        if FARM.runSquirmChannel(now, character, root) then return end
        local fired = FARM.firePrompt(R.current.prompt)
        if fired == "busy" then return end
        if fired then
            FARM.runRmb(false)
            R.phase = "working"
            R.at = now + R.REPRESS
            return
        end
        local aligned = FARM.runFace(camera, root, R.current.prompt.Position)
        if aligned or now >= R.at then
            FARM.runRmb(false)
            KEYS.tap(R.E_KEY)
            R.phase = "working"
            R.at = now + R.REPRESS
        end
        return
    end

    if R.phase == "working" then
        FARM.runRmb(false)
        local cur, req, valid = FARM.runFill(R.current)
        FARM.setStatus(valid and string.format("Working %d/%d", math.floor(cur), math.floor(req)) or "Working")

        if FARM.runDone(R.current) then
            R.BodyCheckAt, R.VelocityCheckAt = 0, 0
            FARM.debugNote(string.format("machine finished at (%.1f, %.1f, %.1f), position write was %s", root.Position.X, root.Position.Y, root.Position.Z, R.BodyAt and "memory" or "property"))
            R.phase = "pick"
            return
        end

        local distance = (R.current.stand.Position - root.Position).Magnitude
        if distance > R.LOST then
            R.current = nil
            R.phase = "pick"
            FARM.setStatus("Knocked away")
            return
        end

        if not rawequal(R.WorkModel, R.current.model) then
            R.WorkModel, R.WorkFill, R.WorkFillAt = R.current.model, cur, now
        elseif valid and cur > (R.WorkFill or 0) + 0.001 then
            R.WorkFill, R.WorkFillAt = cur, now
        end
        if now >= R.at and FARM.runEngagedBy(R.current) ~= LocalPlayer.Name then
            R.at = now + R.REPRESS
            local Seat, other = FARM.runEngagedAny(R.current, LocalPlayer.Name)
            if Seat then
                if (Seat.slot or 1) ~= (R.current.slot or 1) then FARM.debugNote(string.format("working seat %d of this machine, not the picked seat %d, keeping it", Seat.slot or 1, R.current.slot or 1)) end
                R.current = Seat
            elseif not other and now - (R.WorkFillAt or 0) < R.REPRESS then
                FARM.debugNote("no seat reads as you but the machine is still filling, not pressing again")
            else
                R.phase = "aim"
            end
        end
        return
    end
end

function FARM.runEngagedAny(machine, me)
    local mine, other
    for _, Entry in ipairs(FARM.runMachines()) do
        if Entry.model == machine.model then
            local who = FARM.runEngagedBy(Entry)
            if who == me then
                mine = mine or Entry
            elseif who ~= "none" then
                other = true
            end
        end
    end
    return mine, other
end

function FARM.hasPrompt(Part)
    local ok, found = pcall(function()
        if Part:FindFirstChild("ProximityPrompt") then return true end
        for _, Child in ipairs(Part:GetChildren()) do
            if Child:FindFirstChild("ProximityPrompt") then return true end
        end
        return false
    end)
    return ok and found
end

function FARM.promptHookReady()
    local Fire = FireProximityPrompt
    if not (SETTINGS.farmHookPrompts and Fire) or not VantaUI.MemoryAccess() then return false end
    local State = Fire.State
    return State.Ready == true and State.JobId == game.JobId and State.Version == Fire.Version
end

function FARM.setupFirst(now)
    FARM.SetupHold = false
    if PLACE_MODE ~= "main" then return end
    local Fire = FireProximityPrompt
    local counting = FARM.active and not FARM.paused and now - FARM.armedAt < FARM.startupTime()
    if counting and os.clock() - FARM.LoadedAt > 2 then FARM.promptHookPrepare() end
    if counting and (GOLDEN.Busy or (Fire and Fire.Preparing)) then
        FARM.SetupHold = true
        FARM.armedAt = math.max(FARM.armedAt, now - FARM.startupTime() + 1)
    end
end

function FARM.promptHookPrepare()
    local Fire = FireProximityPrompt
    if not (SETTINGS.farmHookPrompts and Fire) or FARM.nativePrompt() or not VantaUI.MemoryAccess() or FARM.promptHookReady() then return end
    if Fire.Preparing or tick() < (Fire.SetupAt or 0) or (Fire.SetupTries or 0) >= 3 then return end
    Fire.Preparing = true
    Fire.SetupTries = (Fire.SetupTries or 0) + 1
    Fire.SetupAt = tick() + 30 * Fire.SetupTries
    task.spawn(function()
        local started = tick()
        FARM.trace("Hook Proximity Prompts setup started (heap scan, freezes Matcha while it runs)", true)
        if Fire.SetupTries == 1 then
            VantaUI:Notify("Hook Proximity Prompts", "Setting up, Matcha may freeze for a few seconds.", 4)
            task.wait(0.3)
        end
        Fire.Yield = true
        local ok, ready, reason = pcall(Fire.setup)
        if ok and ready then
            pcall(Fire.name, "Attachment")
            pcall(Fire.name, "Prompt")
            pcall(Fire.name, "ClassName")
        end
        Fire.Yield = false
        Fire.SetupProblem = not (ok and ready) and tostring(reason or ready) or nil
        if ok and ready then Fire.SetupTries = 0 end
        FARM.trace(string.format("Hook Proximity Prompts setup %s after %.1f s", ok and ready and "worked" or "failed (" .. tostring(reason or ready) .. ")", tick() - started), true)
        if Fire.SetupProblem and Fire.SetupTries >= 3 then VantaUI:Notify("Hook Proximity Prompts", "Setup failed 3 times, so it stays off until the script is reloaded. The farm presses E instead.", 8) end
        FARM.debugNote(ok and ready and string.format("fireproximityprompt setup ok (%.1f s)", tick() - started) or "fireproximityprompt setup failed: " .. tostring(reason))
        Fire.Preparing = false
    end)
end

function FARM.nativePrompt()
    return HYBRID.on() and NativeFireProximityPrompt ~= nil
end

function FARM.fireNative(Part, Given)
    local Prompt = Given or Part:FindFirstChild("ProximityPrompt")
    if not Prompt then
        for _, Child in ipairs(Part:GetChildren()) do
            Prompt = Child:FindFirstChild("ProximityPrompt")
            if Prompt then break end
        end
    end
    if not Prompt then return false end
    local N = FARM.NATIVE
    local now = tick()
    if now < N.WaitUntil then return false end
    local ok, result = pcall(NativeFireProximityPrompt, Prompt)
    local fired = ok and result ~= false
    if fired then
        N.Fails = 0
        FARM.debugNote("native fireproximityprompt fired " .. Part.Name)
    else
        N.Fails = N.Fails + 1
        N.WaitUntil = now + (N.Fails >= N.Limit and N.Rest or N.Gap)
        if N.Fails == SETTINGS.watchdogPromptFails then WDOG.signal("restart", "fireproximityprompt failed " .. N.Fails .. " times in a row") end
        FARM.debugNote(string.format("native fireproximityprompt failed on %s: %s (%d in a row, next try in %.0f s)", Part.Name, tostring(result), N.Fails, N.WaitUntil - now))
        if N.Fails == N.Limit then VantaUI:Notify("Proximity Prompts", "Matcha's fireproximityprompt keeps failing, waiting " .. N.Rest .. " s before trying again.", 6) end
    end
    return fired
end

FARM.NATIVE = {Fails = 0, WaitUntil = 0, Gap = 3, Limit = 4, Rest = 30}

function FARM.firePrompt(Part, Given)
    if not Part then return false end
    if FARM.nativePrompt() then return FARM.fireNative(Part, Given) end
    local Fire = FireProximityPrompt
    if not (SETTINGS.farmHookPrompts and Fire) or not VantaUI.MemoryAccess() then return false end
    if not FARM.promptHookReady() then
        FARM.promptHookPrepare()
        return false
    end
    if Fire.Busy and tick() - (Fire.BusyAt or 0) > 4 then
        FARM.debugNote("fireproximityprompt stuck busy for " .. string.format("%.1f", tick() - (Fire.BusyAt or 0)) .. " s, resetting")
    elseif Fire.Busy then
        return "busy"
    end
    local Prompt = Given or Fire.find(Part)
    if not Prompt then return false end
    local started, reason = Fire.fire(Prompt, {Callback = function(success)
        FARM.debugNote("fireproximityprompt finished: " .. (success and "ok" or "error " .. tostring(Fire.Last and Fire.Last.Problem)) .. ", camera " .. (Fire.Last and Fire.Last.Camera and "turned" or "not turned"))
    end})
    FARM.debugNote(started and "fireproximityprompt fired " .. Part.Name or "fireproximityprompt refused: " .. tostring(reason))
    return started == true
end

function FARM.runStop()
    local R = FARM.RUN
    FARM.runRmb(false)
    FARM.runHoldW(false)
    KEYS.set(FARM.LOBBY.SHIFT, false)
    if R.noCollide then
        FARM.runCollide(true)
    end
    FARM.runReleaseItemKey(0, true)
    R.phase = "idle"
    R.Adrift = false
    R.current = nil
    R.elevatorDive = nil
    R.Cover, R.CoverSpot, R.HopLabel = nil, nil, nil
    R.deathClick.stage = 0
end

local function drawVisual(visual, cameraPosition, tracerFrom)
    if not SETTINGS.enabled then
        hideVisual(visual)
        return false
    end

    if visual.dead or not FARM.instanceLive(visual, "item") or (visual.positionSource and not FARM.instanceLive(visual, "positionSource")) then
        visual.dead = true
        hideVisual(visual)
        return false
    end

    if not SETTINGS.showCompletedGenerators and visualIsCompleted(visual) then
        hideVisual(visual)
        return false
    end

    local position = getVisualPosition(visual)
    if not position then
        hideVisual(visual)
        return false
    end

    local distance = (position - cameraPosition).Magnitude
    if distance > SETTINGS.maxDistance then
        hideVisual(visual)
        return false
    end

    local color = getVisualColor(visual)
    local screenPosition, onScreen = cameraWorldToScreen(position + Vector3.new(0, 2.5, 0))
    if not screenPosition then
        hideVisual(visual)
        return false
    end

    if not onScreen then
        hideVisual(visual)
        return false
    end

    local nameText, rarityText = getVisualName(visual)
    local count = 0

    if SETTINGS.showRoom and visual.roomName and visual.roomName ~= "" then
        if visual.roomTextFor ~= visual.roomName then
            visual.roomTextFor = visual.roomName
            visual.roomText = "[" .. visual.roomName .. "]"
        end

        count = count + 1
        lineScratch[count] = visual.roomText
    end

    if SETTINGS.showDistance then
        local meters = math.floor(distance + 0.5)
        if visual.distanceMeters ~= meters then
            visual.distanceMeters = meters
            visual.distanceText = tostring(meters) .. "m"
        end

        count = count + 1
        lineScratch[count] = visual.distanceText
    end

    if SETTINGS.showName then
        count = count + 1
        lineScratch[count] = nameText
    end

    if SETTINGS.showMachineType and visual.category == "Generators" then
        local now = tick()
        if now - (visual.machineCheckedAt or 0) >= 1 then
            visual.machineCheckedAt = now
            local machine = machineTypeLabel(visual.item)
            visual.machineText = machine and ("[" .. machine .. "]") or nil
        end

        if visual.machineText then
            count = count + 1
            lineScratch[count] = visual.machineText
        end
    end

    if rarityText then
        local rarityOn
        if visual.baseRarityKind == "twisted" then
            rarityOn = SETTINGS.showTwistedRarity
        else
            rarityOn = SETTINGS.showItemRarity
        end

        if rarityOn then
            if visual.rarityTextFor ~= rarityText then
                visual.rarityTextFor = rarityText
                visual.rarityText = "[" .. rarityText .. "]"
            end

            count = count + 1
            lineScratch[count] = visual.rarityText
        end
    end

    local abilityText = nil
    if visual.abilityDrawing and SETTINGS.showAbilityTimer then
        abilityText = abilityLabel(visual, tick())
    end

    local recolor = visual.lastColor ~= color
    if recolor then
        visual.lastColor = color
    end

    local bottomY = screenPosition.Y - LABEL_GAP
    for index = 1, LABEL_LINES do
        local line = visual.lines[index]
        local text = index <= count and lineScratch[index] or nil

        if text then
            if recolor then
                line.drawing.Color = color
            end

            if line.text ~= text then
                line.text = text
                line.drawing.Text = text
            end

            line.drawing.Position = Vector2.new(screenPosition.X, bottomY - (count - index) * LABEL_LINE_HEIGHT)

            if not line.visible then
                line.visible = true
                line.drawing.Visible = true
            end
        elseif line.visible then
            line.visible = false
            line.drawing.Visible = false
        end
    end

    if visual.abilityDrawing then
        if abilityText then
            if recolor then
                visual.abilityDrawing.Color = color
            end

            if visual.abilityShown ~= abilityText then
                visual.abilityShown = abilityText
                visual.abilityDrawing.Text = abilityText
            end

            local stackTop = bottomY - (math.max(count, 1) - 1) * LABEL_LINE_HEIGHT
            visual.abilityDrawing.Position = Vector2.new(screenPosition.X, stackTop - ABILITY.TEXT_SIZE)

            if not visual.abilityVisible then
                visual.abilityVisible = true
                visual.abilityDrawing.Visible = true
            end
        elseif visual.abilityVisible then
            visual.abilityVisible = false
            visual.abilityDrawing.Visible = false
        end
    end

    if SETTINGS.showDot then
        if recolor then
            visual.dot.Color = color
        end

        visual.dot.Position = screenPosition
    end

    if visual.dotOn ~= SETTINGS.showDot then
        visual.dotOn = SETTINGS.showDot
        visual.dot.Visible = SETTINGS.showDot
    end

    local tracerOn = SETTINGS.showTracer
    if not tracerOn and visual.alertKey and SETTINGS[visual.alertKey] then
        if visual.alertKind == "item" then
            tracerOn = SETTINGS.itemAlertTracers
        else
            tracerOn = SETTINGS.alertTracers
        end
    end
    -- Christmas presents: own tracer in the Presents ESP colour (no alert recolour); the Gift Tree gets none
    if not tracerOn and SETTINGS.itemAlertTracers and SETTINGS.itemAlertPresents and visual.category == "Presents" and visual.baseName ~= "Gift Tree" then
        tracerOn = true
    end

    if tracerOn then
        if recolor then
            visual.tracer.Color = color
        end

        visual.tracer.From = tracerFrom
        visual.tracer.To = screenPosition
    end

    if visual.tracerOn ~= tracerOn then
        visual.tracerOn = tracerOn
        visual.tracer.Visible = tracerOn
    end

    visual.hidden = false
    return true
end

local function drawAll(deltaTime)
    lastUpdate = lastUpdate + deltaTime
    if lastUpdate < SETTINGS.updateInterval then
        return
    end

    lastUpdate = 0
    currentResolveBudget = SETTINGS.resolveBudget

    local camera = Workspace.CurrentCamera
    if not camera then
        for _, visual in pairs(tracked) do
            hideVisual(visual)
        end

        return
    end

    local viewport = camera.ViewportSize
    local tracerFrom = Vector2.new(viewport.X * 0.5, viewport.Y - 24)
    local cameraPosition = camera.Position

    local visibleCount = 0
    for _, visual in pairs(tracked) do
        if SETTINGS.maxVisible > 0 and visibleCount >= SETTINGS.maxVisible then
            hideVisual(visual)
        elseif drawVisual(visual, cameraPosition, tracerFrom) then
            visibleCount = visibleCount + 1
        end
    end
end

function SQUIRM.findModel()
    for _, Model in ipairs(UI.roster().Models) do
        if Model.Name == "SquirmMonster" then
            return Model
        end
    end

    return nil
end

function SQUIRM.isTargetingMe(model)
    if not SQUIRM.WARN_STATES[model:GetAttribute("SquirmState") or ""] then
        return false
    end

    local root = model:FindFirstChild("RootPart") or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    local character = LocalPlayer.Character
    local myRoot = character and UI.myPart("HumanoidRootPart")
    if not (root and myRoot) or character:GetAttribute("GrabbedBySquirm") then
        return false
    end

    local origin = root.Position
    local mine = myRoot.Position
    local myDistance = Vector3.new(mine.X - origin.X, 0, mine.Z - origin.Z).Magnitude
    if myDistance > SQUIRM.WARN_RANGE then
        return false
    end

    local myId = LocalPlayer.UserId
    for _, player in ipairs(Players:GetPlayers()) do
        if player.UserId ~= myId then
            local other = player.Character
            local otherRoot = other and other:FindFirstChild("HumanoidRootPart")
            if otherRoot then
                local p = otherRoot.Position
                if Vector3.new(p.X - origin.X, 0, p.Z - origin.Z).Magnitude < myDistance then
                    return false
                end
            end
        end
    end

    return true
end

function SQUIRM.updateWarning()
    local now = tick()
    if now >= SQUIRM.warnPollAt then
        SQUIRM.warnPollAt = now + SQUIRM.WARN_POLL
        local on = false

        if SETTINGS.showSquirmWarning then
            if now >= SQUIRM.warnFindAt then
                SQUIRM.warnFindAt = now + SQUIRM.WARN_FIND
                SQUIRM.warnModel, SQUIRM.warnModelVt = SQUIRM.findModel(), nil
            end

            if SQUIRM.warnModel and not FARM.instanceLive(SQUIRM, "warnModel") then SQUIRM.warnModel, SQUIRM.warnModelVt = nil, nil end
            local model = SQUIRM.warnModel
            if model then
                local okState, state = pcall(function()
                    return model:GetAttribute("SquirmState")
                end)
                state = okState and state or nil

                if state == "ALERT" and SQUIRM.warnState ~= "ALERT" then
                    SQUIRM.alertAt = now
                end
                SQUIRM.warnState = state

                local ok, result = pcall(SQUIRM.isTargetingMe, model)
                on = ok and result == true
            else
                SQUIRM.warnState = nil
            end
        end

        SQUIRM.warnOn = on
    end

    local drawing = SQUIRM.warnDrawing
    if SQUIRM.warnOn then
        local camera = Workspace.CurrentCamera
        if not camera then
            return
        end

        if not drawing then
            drawing = makeText(SQUIRM.WARN_SIZE)
            safeSet(drawing, "Text", SQUIRM.WARN_TEXT)
            SQUIRM.warnShown = SQUIRM.WARN_TEXT
            SQUIRM.warnDrawing = drawing
        end

        local text = SQUIRM.WARN_TEXT
        local remaining = SQUIRM.alertAt + SQUIRM.ALERT_DELAY - now
        if SQUIRM.warnState == "ALERT" and remaining > 0 then
            local tenths = math.ceil(remaining * 10)
            if SQUIRM.warnTenths ~= tenths then
                SQUIRM.warnTenths = tenths
                SQUIRM.warnTimerText = SQUIRM.WARN_TEXT .. " " .. string.format("%.1fs", tenths / 10)
            end
            text = SQUIRM.warnTimerText
        end

        if SQUIRM.warnShown ~= text then
            SQUIRM.warnShown = text
            drawing.Text = text
        end

        local viewport = camera.ViewportSize
        drawing.Position = Vector2.new(viewport.X * 0.5, viewport.Y * 0.3)
        drawing.Visible = true
    elseif drawing then
        drawing.Visible = false
    end
end

function TOON.character(char)
    local Config = char and char:FindFirstChild("Config")
    local Module = Config and Config:FindFirstChild("ModuleName")
    local name = Module and STRINGS.read(Module)
    return name ~= "" and name or nil
end

function TOON.hasAbility(char, name)
    local ok, Abilities = pcall(function()
        return char:FindFirstChild("Abilities")
    end)
    if ok and Abilities then return Abilities:FindFirstChild("Ability1") ~= nil end
    return name ~= nil and (TOON.RULES[name] ~= nil or TOON.UNSUPPORTED[name] == true)
end

function TOON.describe(name, hasAbility)
    local text = "Character: " .. (name or "none")
    if not name then return text end
    if not hasAbility then return text .. " (no ability)" end
    return text .. (TOON.RULES[name] and " (supported)" or " (not supported)")
end

function TOON.inElevator(char)
    local ok, blocked = pcall(function()
        if UI.bool(UI.myStat("InElevator")) == true then return true end
        local active = UI.infoValue("FloorActive", 0.25)
        if active ~= nil and active ~= true then return true end
        return Workspace.CurrentRoom:FindFirstChildOfClass("Model") == nil
    end)
    return not ok or blocked
end

function TOON.blackout()
    local Info = UI.info()
    local Flag = Info and Info:FindFirstChild("BlackOut")
    local ok, value = pcall(function()
        return UI.bool(Flag)
    end)
    return ok and value == true
end

function TOON.freeSlot(char)
    for _, slot in ipairs(FARM.runInventory(char)) do
        if slot.item == nil or slot.item == "" or slot.item == "None" then return true end
    end
    return false
end

function TOON.solo()
    local Players = Workspace:FindFirstChild("InGamePlayers")
    return Players ~= nil and #Players:GetChildren() == 1
end

function TOON.guarded(char)
    local okKey, key = pcall(function() return tostring(char.Address) end)
    if not okKey then return true end
    if not TOON.GuardHolder or TOON.GuardHolder.Key ~= key then TOON.GuardHolder = {Key = key, Address = tonumber(key)} end
    local Holder = TOON.GuardHolder
    Holder.Model = char
    local by = FARM.attrRead(Holder, char, "GuardedBy", Holder.Address)
    return type(by) == "string" and by ~= ""
end

function TOON.ready(char, Rule)
    if not (char.Parent and char.Parent.Name == "InGamePlayers") then return false end
    if TOON.inElevator(char) then return false end
    if Rule.solo and not TOON.solo() then return false end
    if Rule.unguarded and TOON.guarded(char) then return false end
    if Rule.minHealth then
        local health = FARM.health()
        if not (health and health >= Rule.minHealth) then return false end
    end
    local Ability = char.Abilities.Ability1
    local Cost = Ability:FindFirstChild("AbilityCost")
    if Cost and UI.read(Cost) > 0 and not Rule.tapes then return false end
    if Rule.hurt then
        local health, maxHealth = FARM.health()
        if not (health and health < maxHealth) then return false end
    end
    if Rule.freeSlot and not TOON.freeSlot(char) then return false end
    return UI.read(Ability.CurrentCooldown) <= 0
end

function TOON.confirm(char, now)
    local Pending = TOON.pending
    if not Pending then return end
    local ok, cooldown = pcall(function()
        return UI.read(char.Abilities.Ability1.CurrentCooldown)
    end)
    if Pending.Instant or (ok and cooldown > 0) then
        TOON.usedFloor[Pending.Name] = Pending.Floor
        TOON.pending = nil
    elseif now - Pending.At > TOON.CONFIRM then
        TOON.pending = nil
    end
end

function TOON.press()
    if HYBRID.on() then return HYBRID.ability() end
    return KEYS.tap(TOON.KEY)
end

function TOON.charAttr(char, name)
    local okKey, key = pcall(function() return tostring(char.Address) end)
    if not okKey then return nil end
    if not TOON.AttrHolder or TOON.AttrHolder.Key ~= key then TOON.AttrHolder = {Key = key, Address = tonumber(key)} end
    local Holder = TOON.AttrHolder
    Holder.Model = char
    return FARM.attrRead(Holder, char, name, Holder.Address)
end

function TOON.channelEnd(reason, cancel)
    local Channel = TOON.Channel
    if not Channel then return end
    if Channel.Key then
        KEYS.set(TOON.KEY, false)
    elseif cancel then
        HYBRID.fire(HYBRID.remote("SquirmAbilityCancel"))
    end
    TOON.Channel = nil
    FARM.debugNote("squirm ability: " .. reason)
end

function TOON.channelWanted(now, char, machine)
    local name = TOON.character(char)
    local Rule = name and TOON.RULES[name]
    if not (Rule and Rule.channel) then return false end
    if not (SETTINGS.autoAbility or FARM.MASTERY.abilityMode(name)) then return false end
    if PLACE_MODE ~= "main" or not (HYBRID.on() or KEYS.allowed()) then return false end
    if TOON.ChannelSkip and TOON.ChannelSkip.Model == machine.model and now < TOON.ChannelSkip.Until then return false end
    local kind = FARM.runMachineKind(machine)
    if TOON.CHANNEL.SkipKinds[kind] then return false end
    local cur, req, valid = FARM.runFill(machine)
    if not valid or req <= 0 or cur / req >= TOON.CHANNEL.MaxFill then return false end
    if FARM.runTrinketReady(char, "VeeRemote") then return false end
    if FARM.chasingTwisted() then return false end
    local okReady, ready = pcall(TOON.ready, char, Rule)
    return okReady and ready == true
end

function FARM.runSquirmChannel(now, char, root)
    local R, C = FARM.RUN, TOON.CHANNEL
    local machine = R.current
    if not (machine and char and root) then return false end
    local Channel = TOON.Channel
    if not Channel then
        if not TOON.channelWanted(now, char, machine) then return false end
        local hybrid = HYBRID.on()
        local started
        if hybrid then started = HYBRID.ability() else started = KEYS.set(TOON.KEY, true) end
        if not started then return false end
        local cur, req = FARM.runFill(machine)
        TOON.Channel = {At = now, Model = machine.model, Key = not hybrid, Seen = false}
        FARM.debugNote(string.format("squirm ability: channeling at the machine (%d/%d filled, %s)", math.floor(cur), math.floor(req), hybrid and "hybrid" or "holding F"))
        FARM.runHalt()
        FARM.setStatus("Squirm: eating books")
        return true
    end
    if Channel.Model ~= machine.model then
        TOON.channelEnd("cancelled, the target machine changed", true)
        return false
    end
    local spent = now - Channel.At
    if now >= (Channel.ReadAt or 0) then
        Channel.ReadAt = now + 0.1
        local chaser = FARM.chasingTwisted()
        if chaser then
            TOON.channelEnd(string.format("cancelled after %.1f s, %s started following you (ability kept for later)", spent, chaser), true)
            return false
        end
        Channel.Buff = TOON.charAttr(char, "SquirmBuffActive") == true
        Channel.Active = TOON.charAttr(char, "HoldAbilityActive") == true
        Channel.Cancelled = TOON.charAttr(char, "HoldAbilityCancelled") == true
    end
    if Channel.Active then Channel.Seen = true end
    if Channel.Buff then
        TOON.channelEnd(string.format("done after %.1f s, 2x extraction for 10 s", spent))
        local stand = machine.stand and machine.stand.Position
        if stand and (stand - root.Position).Magnitude > C.Drift then
            FARM.debugNote("squirm ability: moved to a bookshelf while eating, going back to the machine")
            R.phase = "pick"
            return true
        end
        return false
    end
    local failed = Channel.Cancelled and "cancelled by the game" or (not Channel.Seen and spent > C.Start and "the game did not start the channel") or (spent > C.Timeout and "timed out")
    if failed then
        TOON.ChannelSkip = {Model = machine.model, Until = now + C.Retry}
        TOON.channelEnd(failed .. ", starting the machine without it")
        return false
    end
    FARM.runHalt()
    FARM.setStatus(string.format("Squirm: eating books (%.1f s)", math.max(0, 4 - spent)))
    return true
end

function TOON.update(now)
    if TOON.Channel and (FARM.RUN.phase ~= "aim" or not FARM.running(now)) then TOON.channelEnd(string.format("cancelled, the farm left the machine (phase %s, ability kept for later)", tostring(FARM.RUN.phase)), true) end
    if TOON.secondAt and now >= TOON.secondAt then
        TOON.secondAt = nil
        if not TOON.press() and HYBRID.on() then TOON.secondAt = now + 0.1 end
    end
    if now < TOON.nextAt then return end
    TOON.nextAt = now + TOON.POLL
    local char = LocalPlayer.Character
    local ok, name = pcall(TOON.character, char)
    name = ok and name or nil
    if name then TOON.lastName = name end
    local hasAbility = TOON.hasAbility(char, name)
    local shown = tostring(name) .. tostring(hasAbility)
    if shown ~= TOON.shown and TOON.Label then
        TOON.shown = shown
        TOON.Label:SetText(TOON.describe(name, hasAbility))
    end
    local Rule = name and TOON.RULES[name]
    local mastery = FARM.MASTERY.abilityMode(name)
    if not ((SETTINGS.autoAbility or mastery) and Rule and FARM.running(now)) then return end
    if Rule.channel then return end
    if PLACE_MODE ~= "main" or not (HYBRID.on() or KEYS.allowed()) then return end
    TOON.confirm(char, now)
    local working = FARM.RUN.phase == "working" and FARM.RUN.current ~= nil
    if Rule.machine and not working then return end
    if Rule.offMachine and working then return end
    local floor = FARM.currentFloor()
    local perFloor = Rule.perFloor and not mastery
    if perFloor and (TOON.usedFloor[name] == floor or TOON.pending) then return end
    if Rule.blackout and not TOON.blackout() then return end
    local okReady, ready = pcall(TOON.ready, char, Rule)
    if not (okReady and ready) then return end
    if Rule.unguarded then FARM.hitWatchNow() end
    if not TOON.press() then return end
    FARM.debugNote(string.format("ability: pressed for %s (%s)", name, HYBRID.on() and "hybrid" or "key"))
    if Rule.unguarded then TOON.SelfCastAt = tick() end
    if Rule.presses == 2 then TOON.secondAt = now + TOON.SECOND_PRESS end
    if perFloor then TOON.pending = {Name = name, Floor = floor, At = now, Instant = Rule.instant} end
    TOON.nextAt = now + TOON.RETRY
end

function REPORT.fresh(now)
    return {startedAt = now, lastBeat = 0, runs = 0, deaths = 0, ichor = 0, machines = 0, capsules = 0, bestFloor = 0, summaryAt = {}}
end

function REPORT.load()
    local now = UI.clock()
    local ok, Data = pcall(function()
        return HttpService:JSONDecode(readfile(REPORT.FILE))
    end)
    local gap = (ok and type(Data) == "table" and type(Data.lastBeat) == "number") and now - Data.lastBeat or nil
    if not gap or gap > REPORT.STALE or gap < 0 then
        REPORT.session = REPORT.fresh(now)
        return nil
    end
    Data.summaryAt = type(Data.summaryAt) == "table" and Data.summaryAt or {}
    REPORT.session = Data
    return gap
end

function REPORT.save()
    local S = REPORT.session
    if not S then return end
    S.lastBeat = UI.clock()
    UI.folder("DW")
    pcall(function()
        writefile(REPORT.FILE, HttpService:JSONEncode(S))
    end)
end

function REPORT.stats()
    local ok, Stats = pcall(function()
        local Mine = UI.info().PlayerStats[LocalPlayer.Name]
        return {ichor = UI.read(Mine.Ichor), tapes = UI.read(Mine.SurvivalPoints), machines = UI.read(Mine.Generators), capsules = UI.read(Mine.Capsules), research = UI.read(Mine.Monsters)}
    end)
    return ok and Stats or nil
end

function REPORT.research()
    local ok, Values = pcall(function()
        local Folder = game:GetService("ReplicatedStorage").PlayerData[tostring(LocalPlayer.UserId)].Research
        local out = {}
        for _, Value in ipairs(Folder:GetChildren()) do
            out[Value.Name] = UI.read(Value)
        end
        return out
    end)
    return ok and next(Values) and Values or nil
end

function REPORT.number(value)
    local text = tostring(math.floor((value or 0) + 0.5))
    local sign, digits = text:match("^(-?)(%d+)$")
    if not digits then return text end
    return sign .. digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

function REPORT.duration(seconds)
    seconds = math.max(math.floor(seconds or 0), 0)
    return string.format("%02d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
end

function REPORT.stamp()
    local ok, text = pcall(os.date, "!%Y-%m-%dT%H:%M:%SZ")
    return ok and type(text) == "string" and text or nil
end

function REPORT.field(name, value, inline)
    return {name = name, value = tostring(value), inline = inline ~= false}
end

function REPORT.researchLines(base)
    local S = REPORT.session
    local now = REPORT.research() or S.lastResearch or {}
    base = base or now
    local lines = {}
    for name, value in pairs(now) do
        local gained = value - (base[name] or 0)
        if gained > 0 then
            local info = MONSTER_INFO[name]
            lines[#lines + 1] = {gained = gained, text = string.format("%s: %d%% (+%d%%)", (info and info.name) or name, value, gained)}
        end
    end
    table.sort(lines, function(a, b) return a.gained > b.gained end)
    local out = {}
    for _, line in ipairs(lines) do
        out[#out + 1] = line.text
    end
    return out
end

function REPORT.masteryLines()
    local okName, current = pcall(TOON.character, LocalPlayer.Character)
    local name = (okName and current) or TOON.lastName
    if not name then return nil, {} end
    local ok, Folder = pcall(function()
        return game:GetService("ReplicatedStorage").PlayerData[tostring(LocalPlayer.UserId)].Mastery[name]
    end)
    local lines = {}
    for _, Quest in ipairs(ok and Folder and Folder:GetChildren() or {}) do
        local okValues, current, amount = pcall(function()
            return UI.read(Quest.Current), UI.read(Quest.Amount)
        end)
        if okValues and type(current) == "number" and type(amount) == "number" then
            local questType = FARM.MASTERY.questType(Quest.Name, "")
            local label = FARM.MASTERY.LABELS[questType]
            local specific = questType == "UseItemSpecific" and FARM.MASTERY.SPECIFIC[name]
            local info = specific and ITEM_INFO[specific]
            if info then label = "Use %s " .. info.name end
            label = label and string.format(label, REPORT.number(amount)) or Quest.Name
            local state = current >= amount and "COMPLETED" or (REPORT.number(math.floor(current)) .. "/" .. REPORT.number(amount))
            lines[#lines + 1] = label .. ": " .. state
        end
    end
    table.sort(lines)
    return name, lines
end

function REPORT.coin()
    local ok, value = pcall(function()
        return UI.read(game:GetService("ReplicatedStorage").PlayerData[tostring(LocalPlayer.UserId)].Coin)
    end)
    return (ok and type(value) == "number") and value or nil
end

function REPORT.ambrosiaPlaceholder()
    if REPORT.AmbrosiaDefault == nil then
        local ok, text = pcall(function()
            return game:GetService("StarterGui").HUD.LeftStatus.Currencies.Ambrosia.Margin.Label.Text
        end)
        REPORT.AmbrosiaDefault = ok and tostring(text) or false
    end
    return REPORT.AmbrosiaDefault
end

function REPORT.ambrosia()
    local ok, value = pcall(function()
        local Label = LocalPlayer.PlayerGui.HUD.LeftStatus.Currencies.Ambrosia.Margin.Label
        local text = tostring(Label.Text)
        if text == REPORT.ambrosiaPlaceholder() then return nil end
        local digits = text:gsub("[^%d]", "")
        return tonumber(digits)
    end)
    return (ok and type(value) == "number") and value or nil
end

function REPORT.signed(value)
    value = value or 0
    return (value < 0 and "" or "+") .. REPORT.number(value)
end

function REPORT.healthText()
    local hearts, maxHearts = FARM.health()
    if not (hearts and maxHearts and maxHearts > 0) then return "" end
    local char = LocalPlayer.Character
    local okGuard, guarded = pcall(function() return char and TOON.guarded(char) end)
    guarded = okGuard and guarded == true
    local parts = {math.floor(hearts + 0.5) .. "/" .. math.floor(maxHearts + 0.5) .. " HP"}
    local okHearts, bonus, shield = pcall(function() return FARM.myAttr("BonusHearts"), FARM.myAttr("ShieldHearts") end)
    bonus = okHearts and type(bonus) == "number" and bonus or 0
    shield = okHearts and type(shield) == "number" and shield or 0
    if guarded then shield = math.max(0, shield - 1) end
    local extra = math.floor(bonus + shield + 0.5)
    if extra > 0 then parts[#parts + 1] = extra .. " HP" end
    if guarded then parts[#parts + 1] = "Soulvester's Guard" end
    return " (" .. table.concat(parts, " + ") .. ")"
end

function REPORT.prefix(emoji)
    return (emoji and emoji ~= "") and (emoji .. " ") or ""
end

function REPORT.itemList()
    local char = LocalPlayer.Character
    if not char then return nil end
    local Slots = FARM.runInventory(char)
    if #Slots == 0 then return nil end
    table.sort(Slots, function(a, b) return a.index < b.index end)
    local out = {}
    for _, Slot in ipairs(Slots) do
        local item = Slot.item
        if item == nil or item == "" then item = "None" end
        local info = ITEM_INFO[item]
        out[#out + 1] = "(" .. Slot.index .. ") " .. ((info and info.name) or item)
    end
    return table.concat(out, ", ")
end

function REPORT.twistedNames()
    local names, seen = {}, {}
    for _, Monster in ipairs(PLACE_MODE == "main" and UI.roster().Models or {}) do
        local info = MONSTER_INFO[Monster.Name]
        local name = info and (info.name:gsub("^Twisted ", "")) or nil
        if name and not seen[name] then
            seen[name] = true
            names[#names + 1] = name
        end
    end
    return names
end

function REPORT.twistedList()
    if not (PLACE_MODE == "main" and UI.map()) then return nil end
    local names = REPORT.twistedNames()
    return #names > 0 and table.concat(names, ", ") or "None"
end

function REPORT.summary(Options, heading)
    local S = REPORT.session
    local now = UI.clock()
    local Run = (S.runOpen and S.live) or S.lastRun or {}
    local uptime = S.runOpen and (now - (S.runStartedAt or now)) or (S.lastRunTime or 0)
    local floor = PLACE_MODE == "main" and FARM.currentFloor() or 0
    local E = REPORT.EMOJI
    local Fields = {
        REPORT.field("Floor:", floor > 0 and tostring(floor) or "Lobby"),
        REPORT.field("Machines:", REPORT.number(Run.machines) .. " done"),
        REPORT.field("Uptime:", REPORT.duration(uptime)),
    }
    local lines = {}
    if Options.summary.includeIchor then
        local coin = REPORT.coin() or S.lastCoin
        local gained = S.runOpen and coin and (coin - (S.runCoin or coin)) or Run.coinGain
        if coin then
            lines[#lines + 1] = E.Ichor .. " Ichor: " .. REPORT.number(coin) .. " (" .. REPORT.signed(gained) .. ")"
        end
        local ambrosia = REPORT.ambrosia() or S.lastAmbrosia
        local ambrosiaGained = S.runOpen and ambrosia and (ambrosia - (S.runAmbrosia or ambrosia)) or Run.ambrosiaGain
        if ambrosia then
            lines[#lines + 1] = REPORT.prefix(E.Ambrosia) .. "Ambrosia: " .. REPORT.number(ambrosia) .. " (" .. REPORT.signed(ambrosiaGained) .. ")"
        end
    end
    local character = TOON.character(LocalPlayer.Character)
    if character then
        lines[#lines + 1] = E.Character .. " Character: " .. character .. REPORT.healthText()
    end
    if Options.summary.includeItems then
        local items = REPORT.itemList()
        if items then lines[#lines + 1] = E.Items .. " Items: " .. items end
    end
    if Options.summary.includeTwisteds then
        local twisteds = REPORT.twistedList()
        if twisteds then lines[#lines + 1] = E.Twisteds .. " Twisteds: " .. twisteds end
    end
    if Options.summary.includeResearch then
        local found = REPORT.researchLines(S.runResearch)
        local block = E.Research .. " Research:\n```\n" .. (#found > 0 and table.concat(found, "\n"):sub(1, 900) or "None") .. "\n```"
        table.insert(Fields, REPORT.field("\u{200B}", block, false))
    end
    if Options.summary.includeMastery then
        table.insert(Fields, REPORT.masteryField(E))
    end
    return {embeds = {{title = "Summary (" .. (heading or "Since the beginning") .. ")", color = REPORT.COLOR, description = #lines > 0 and table.concat(lines, "\n") or nil, fields = Fields, footer = {text = "VantaH | Dandy's World"}, timestamp = REPORT.stamp()}}}
end

function REPORT.masteryField(E)
    local name, found = REPORT.masteryLines()
    local block = E.Mastery .. " Mastery" .. (name and (" (" .. name .. ")") or "") .. ":\n```\n" .. (#found > 0 and table.concat(found, "\n"):sub(1, 900) or "None") .. "\n```"
    return REPORT.field("\u{200B}", block, false)
end

function REPORT.runEnded(died, Run, Options)
    local S = REPORT.session
    local limit = S.limitEnd == true
    local Fields = {
        REPORT.field("Final Floor:", Run.floor or "-"),
        REPORT.field("Result:", limit and "Floor limit reached" or (died and "Died" or (Run.cashedOut and "Cashed out" or "Left the run"))),
        REPORT.field("Run Time:", REPORT.duration(UI.clock() - (S.runStartedAt or UI.clock()))),
        REPORT.field("Ichor:", REPORT.number(Run.coinTotal or 0) .. " (" .. REPORT.signed(Run.coinGain) .. ")"),
        REPORT.field("Ambrosia:", REPORT.number(Run.ambrosiaTotal or 0) .. " (" .. REPORT.signed(Run.ambrosiaGain) .. ")"),
        REPORT.field("Machines:", REPORT.number(Run.machines) .. " done"),
    }
    local Twisteds = Run.twisteds or {}
    table.insert(Fields, REPORT.field("Twisteds on the floor:", #Twisteds > 0 and table.concat(Twisteds, "\n"):sub(1, 900) or "None"))
    local found = REPORT.researchLines(S.runResearch)
    table.insert(Fields, REPORT.field("Research:", "```\n" .. (#found > 0 and table.concat(found, "\n"):sub(1, 900) or "None") .. "\n```", false))
    if Options and Options.summary.includeMastery then
        table.insert(Fields, REPORT.masteryField(REPORT.EMOJI))
    end
    return {embeds = {{title = "Run Ended", color = (limit and REPORT.LIMIT_COLOR) or (died and REPORT.DEATH_COLOR) or REPORT.COLOR, fields = Fields, footer = {text = "VantaH | Dandy's World"}, timestamp = REPORT.stamp()}}}
end

function REPORT.send(kind, build, died)
    if not (SETTINGS.webhooksEnabled and REPORT.webhooks) then return end
    for _, Hook in pairs(REPORT.webhooks()) do
        local Given = Hook.Options
        local allowed = (kind == "summary" and Given.summary.enabled)
            or (kind == "runEnded" and Given.runEnded.enabled)
            or (kind == "reconnect" and Given.connection.onReconnect)
            or (kind == "lost" and Given.connection.onLost)
            or (kind == "hit" and Given.events.onHit)
            or (kind == "floor" and Given.events.onNewFloor)
        if allowed then
            local body = build(Given)
            if kind == "runEnded" and died and Given.runEnded.mentionOnDeath and Hook.Mention ~= "" then
                body.content = "<@" .. Hook.Mention .. ">"
            end
            if kind == "hit" then
                REPORT.enqueue(Hook, body)
            else
                task.spawn(function()
                    REPORT.post(Hook, body)
                end)
            end
        end
    end
end

function REPORT.nearestTwisted()
    local root = UI.myPart("HumanoidRootPart")
    if not root then return nil end
    local position = root.Position
    local best, bestDistance
    for _, Monster in ipairs(UI.roster().Models or {}) do
        local info = MONSTER_INFO[Monster.Name]
        local Part = info and (Monster:FindFirstChild("HumanoidRootPart") or Monster.PrimaryPart)
        if Part then
            local distance = (Part.Position - position).Magnitude
            if not bestDistance or distance < bestDistance then best, bestDistance = info.name, distance end
        end
    end
    return best and string.format("%s (%.0f studs)", best, bestDistance) or nil
end

function REPORT.hit(health, maxHealth, floor, lost)
    local ok, twisted = pcall(REPORT.nearestTwisted)
    twisted = ok and twisted or nil
    local okText, text = pcall(REPORT.healthText)
    text = okText and type(text) == "string" and text:match("^ %((.*)%)$") or nil
    return {embeds = {{title = "Got Hit", color = REPORT.LIMIT_COLOR, fields = {
        REPORT.field("Health:", text or (REPORT.number(health) .. "/" .. REPORT.number(maxHealth or health))),
        REPORT.field("Lost:", lost or "1 heart"),
        REPORT.field("Floor:", floor > 0 and tostring(floor) or "-"),
        REPORT.field("Nearest Twisted:", twisted or "Unknown"),
    }, footer = {text = "VantaH | Dandy's World"}, timestamp = REPORT.stamp()}}}
end

function REPORT.newFloor(floor)
    local S = REPORT.session
    local Run = S.live or {}
    local gain = S.lastCoin and S.runCoin and S.lastCoin - S.runCoin or 0
    local ambrosiaGain = S.lastAmbrosia and S.runAmbrosia and S.lastAmbrosia - S.runAmbrosia or 0
    return {embeds = {{title = "New Floor", color = REPORT.COLOR, fields = {
        REPORT.field("Floor:", tostring(floor)),
        REPORT.field("Run Time:", REPORT.duration(UI.clock() - (S.runStartedAt or UI.clock()))),
        REPORT.field("Ichor:", REPORT.signed(gain)),
        REPORT.field("Ambrosia:", REPORT.signed(ambrosiaGain)),
        REPORT.field("Machines:", REPORT.number(Run.machines or 0) .. " done"),
    }, footer = {text = "VantaH | Dandy's World"}, timestamp = REPORT.stamp()}}}
end

function REPORT.finishRun(died, cashedOut)
    local S = REPORT.session
    if not S.runOpen then return end
    local Run = S.live or {}
    Run.cashedOut = cashedOut == true
    Run.coinTotal = S.lastCoin
    Run.coinGain = S.lastCoin and (S.lastCoin - (S.runCoin or S.lastCoin)) or 0
    Run.ambrosiaTotal = S.lastAmbrosia
    Run.ambrosiaGain = S.lastAmbrosia and (S.lastAmbrosia - (S.runAmbrosia or S.lastAmbrosia)) or 0
    S.ichor = (S.ichor or 0) + (Run.ichor or 0)
    S.machines = (S.machines or 0) + (Run.machines or 0)
    S.capsules = (S.capsules or 0) + (Run.capsules or 0)
    if died then S.deaths = (S.deaths or 0) + 1 end
    S.runOpen = false
    if SETTINGS.watchdogRejoinOnEnd and (died or cashedOut or PLACE_MODE == "lobby") then WDOG.signal("runEnded", died and "died in the run" or (cashedOut and "cashed out" or "left the run")) end
    REPORT.send("runEnded", function(Given)
        return REPORT.runEnded(died, Run, Given)
    end, died)
    S.lastRun = Run
    S.lastRunTime = UI.clock() - (S.runStartedAt or UI.clock())
    S.live = nil
    S.limitEnd = nil
    REPORT.save()
end

function REPORT.start()
    FARM.onArrive = REPORT.flushQueue
    local gap = REPORT.load()
    local S = REPORT.session
    if PLACE_MODE == "main" then
        if S.job ~= game.JobId then
            if S.runOpen then REPORT.finishRun(false) end
            S.job = game.JobId
            S.runs = (S.runs or 0) + 1
            S.runOpen = true
            S.runStartedAt = UI.clock()
            S.lastRun = nil
            S.lastRunTime = nil
            S.runCoin = nil
            S.runAmbrosia = nil
            S.runResearch = nil
            S.live = {}
        end
    elseif S.runOpen then
        REPORT.finishRun(false)
    end
    if gap and S.lastJob ~= game.JobId then
        local where = PLACE_MODE == "main" and "in Run" or "in Lobby"
        REPORT.pendingReconnect = "Script reconnected (" .. where .. ")"
    end
    S.lastJob = game.JobId
    REPORT.pendingSummary = true
    REPORT.save()
end

function REPORT.enqueue(Hook, body)
    local Queue = REPORT.queue
    Queue[#Queue + 1] = {Hook = Hook, Body = body}
    if REPORT.queuedAt == 0 then
        REPORT.queuedAt = UI.clock()
    end
end

function REPORT.flushQueue()
    local Queue = REPORT.queue
    if #Queue == 0 then return end
    REPORT.queue = {}
    REPORT.queuedAt = 0
    for _, Item in ipairs(Queue) do
        REPORT.post(Item.Hook, Item.Body)
    end
end

function REPORT.calm(now)
    if PLACE_MODE ~= "main" or not FARM.running(tick()) then
        return true
    end
    if FARM.runSafeInElevator(LocalPlayer.Character) or FARM.RUN.phase == "waitFloor" then
        return true
    end
    return now - REPORT.queuedAt >= REPORT.WAIT_MAX
end

function REPORT.lostPrompt()
    local ok, found = pcall(function()
        local Overlay = game:GetService("CoreGui").RobloxPromptGui.promptOverlay
        return Overlay:FindFirstChild("ErrorPrompt") ~= nil
    end)
    return ok and found == true
end

function REPORT.update(now)
    if now < REPORT.nextAt or not REPORT.session then return end
    REPORT.nextAt = now + REPORT.POLL
    local S = REPORT.session
    if PLACE_MODE == "main" and S.runOpen then
        local Stats = REPORT.stats()
        if Stats then
            S.live = {ichor = Stats.ichor, machines = Stats.machines, capsules = Stats.capsules, research = Stats.research, floor = FARM.currentFloor(), twisteds = REPORT.twistedNames()}
        end
        local floor = FARM.currentFloor()
        if floor > (S.bestFloor or 0) then S.bestFloor = floor end
        if FARM.RUN.phase == "sacrifice" then S.limitEnd = true end
        local coin = REPORT.coin()
        if coin then
            S.lastCoin = coin
            if not S.coin then S.coin = coin end
            if not S.runCoin then S.runCoin = coin end
        end
        local ambrosia = REPORT.ambrosia()
        if ambrosia then
            S.lastAmbrosia = ambrosia
            local placeholder = tonumber((tostring(REPORT.ambrosiaPlaceholder() or ""):gsub("[^%d]", "")))
            if not S.runAmbrosia or (placeholder and S.runAmbrosia == placeholder and ambrosia ~= placeholder) then S.runAmbrosia = ambrosia end
        end
        if not S.runResearch or now >= (REPORT.researchAt or 0) then
            REPORT.researchAt = now + 10
            local Research = REPORT.research()
            if Research then
                if not S.research then S.research = Research end
                if not S.runResearch then S.runResearch = Research end
                S.lastResearch = Research
            end
        end
        if REPORT.watchedJob ~= game.JobId then
            REPORT.watchedJob, REPORT.lastFloor, REPORT.lastHealth = game.JobId, nil, nil
        end
        if floor > 0 then
            if REPORT.lastFloor and floor > REPORT.lastFloor then
                REPORT.send("floor", function()
                    return REPORT.newFloor(floor)
                end)
            end
            REPORT.lastFloor = math.max(floor, REPORT.lastFloor or 0)
        end
        local health = FARM.health()
        REPORT.lastHealth = health
        if health and health <= 0 then
            REPORT.finishRun(true)
        end
    end
    if REPORT.pendingReconnect and REPORT.webhooks then
        local text = REPORT.pendingReconnect
        REPORT.pendingReconnect = nil
        REPORT.send("reconnect", function()
            return {content = text}
        end)
    end
    if REPORT.pendingSummary and PLACE_MODE ~= "main" then
        REPORT.pendingSummary = nil
    end
    if REPORT.pendingSummary and PLACE_MODE == "main" and S.runOpen and REPORT.webhooks and SETTINGS.webhooksEnabled then
        REPORT.pendingSummary = nil
        local clock = UI.clock()
        for name, Hook in pairs(REPORT.webhooks()) do
            if Hook.Options.summary.enabled then
                S.summaryAt[name] = clock
                REPORT.enqueue(Hook, REPORT.summary(Hook.Options, "Started"))
            end
        end
    end
    if not REPORT.lostSent and REPORT.lostPrompt() then
        REPORT.lostSent = true
        local floor = PLACE_MODE == "main" and FARM.currentFloor() or 0
        REPORT.send("lost", function()
            return {embeds = {{title = "Connection Lost", color = REPORT.DEATH_COLOR, description = floor > 0 and ("Disconnected on Floor " .. floor) or "Disconnected in the lobby", timestamp = REPORT.stamp()}}}
        end)
    end
    local clock = UI.clock()
    if REPORT.webhooks and SETTINGS.webhooksEnabled and PLACE_MODE == "main" then
        for name, Hook in pairs(REPORT.webhooks()) do
            local Summary = Hook.Options.summary
            local last = S.summaryAt[name] or S.startedAt
            if Summary.enabled and clock - last >= Summary.intervalMinutes * 60 then
                S.summaryAt[name] = clock
                REPORT.enqueue(Hook, REPORT.summary(Hook.Options))
                REPORT.save()
            end
        end
    end

    if #REPORT.queue > 0 and REPORT.calm(clock) then
        REPORT.flushQueue()
    end
    if now >= REPORT.beatAt then
        REPORT.beatAt = now + REPORT.BEAT
        REPORT.save()
    end
end

function RENDER.address()
    if not RENDER.Service then
        for _, Child in ipairs(game:GetChildren()) do
            if Child.ClassName == "RunService" then RENDER.Service = tonumber(Child.Address) break end
        end
    end
    local address = RENDER.Service
    if not address then return nil end
    if memory_read("double", address + RENDER.CheckOffset) ~= 0.05 then return nil end
    local value = memory_read("byte", address + RENDER.Offset)
    if value ~= 0 and value ~= 1 then return nil end
    return address
end

function RENDER.set(enabled)
    local address = RENDER.address()
    if not address then return false end
    local value = enabled and 1 or 0
    if memory_read("byte", address + RENDER.Offset) ~= value then
        memory_write("byte", address + RENDER.Offset, value)
    end
    return true
end

function RENDER.engine()
    local base = getbase()
    local Clear = RENDER.Clear
    local function good(engine)
        if not GOLDEN.heap(engine) then return false end
        local vtable = memory_read("uintptr_t", engine)
        return vtable ~= nil and vtable - base == Clear.VisualEngine
    end
    if Clear.Engine and good(Clear.Engine) then return Clear.Engine end
    local engine = memory_read("uintptr_t", base + Clear.Global)
    if good(engine) then Clear.Engine = engine return engine end
    local now = os.clock()
    if Clear.SearchAt and now < Clear.SearchAt then return nil end
    Clear.SearchAt = now + 10
    for offset = Clear.Global - 0x10000, Clear.Global + 0x10000, 8 do
        engine = memory_read("uintptr_t", base + offset)
        if good(engine) then
            Clear.Global, Clear.Engine = offset, engine
            GOLDEN.Offsets.EngineGlobal = offset
            return engine
        end
    end
end

function RENDER.clearAddress()
    local engine = RENDER.engine()
    if not engine then return nil end
    local holder = memory_read("uintptr_t", engine + RENDER.Clear.Holder)
    if not holder or holder < 0x10000 then return nil end
    local address = holder + RENDER.Clear.Color
    for index = 0, 3 do
        local value = memory_read("float", address + index * 4)
        if not value or value < 0 or value > 1 then return nil end
    end
    return address
end

function RENDER.setClear(black)
    local address = RENDER.clearAddress()
    if not address then return end
    if black then
        if not RENDER.Clear.Saved then
            RENDER.Clear.Saved = {}
            for index = 0, 3 do RENDER.Clear.Saved[index] = memory_read("float", address + index * 4) end
        end
        for index = 0, 2 do
            if memory_read("float", address + index * 4) ~= 0 then memory_write("float", address + index * 4, 0) end
        end
    elseif RENDER.Clear.Saved then
        for index = 0, 3 do memory_write("float", address + index * 4, RENDER.Clear.Saved[index]) end
        RENDER.Clear.Saved = nil
    end
end

function RENDER.update(now)
    if SETTINGS.disable3d ~= RENDER.Wanted then
        RENDER.Wanted = SETTINGS.disable3d
        RENDER.NextAt = 0
    end
    if now < RENDER.NextAt then return end
    RENDER.NextAt = now + 1
    if not SETTINGS.disable3d and not RENDER.Applied then return end
    if not VantaUI.MemoryAccess() then return end
    local ok, done = pcall(RENDER.set, not SETTINGS.disable3d)
    if ok and done then RENDER.Applied = SETTINGS.disable3d end
    local okClear, clear = pcall(RENDER.clearAddress)
    if SETTINGS.disable3d and not (okClear and clear) and not RENDER.Rescanned then
        RENDER.Rescanned = true
        task.spawn(function()
            local okMap, found = pcall(GOLDEN.mapEngine)
            if okMap and found then GOLDEN.applyEngine() end
        end)
        return
    end
    pcall(RENDER.setClear, SETTINGS.disable3d)
end

function RENDER.cleanup()
    pcall(RENDER.setClear, false)
    if not RENDER.Applied then return end
    pcall(RENDER.set, true)
    RENDER.Applied = false
end

function WATCH.engineFrame()
    local engine = RENDER.engine()
    if not engine then return nil end
    return memory_read("int", engine + WATCH.FrameOffset), memory_read("double", engine + WATCH.ClockOffset)
end

function WATCH.state()
    local R = FARM.RUN
    local lines = {}
    table.insert(lines, string.format("place %s, job %s, roblox focused %s, farm active %s, running %s, paused %s", PLACE_MODE, tostring(game.JobId), tostring(robloxFocused()), tostring(FARM.active), tostring(FARM.running(tick())), tostring(FARM.paused)))
    table.insert(lines, string.format("phase %s, target %s, status %s, recovering %s, memory strike %s", tostring(R.phase), tostring(R.targetKind), tostring(FARM.status), tostring(FARM.recovering()), tostring(R.MemoryStrike)))
    pcall(function()
        local root = UI.myPart("HumanoidRootPart")
        local p, v = root.Position, root.AssemblyLinearVelocity
        table.insert(lines, string.format("root (%.1f, %.1f, %.1f), velocity (%.1f, %.1f, %.1f), collide %s, anchored %s", p.X, p.Y, p.Z, v.X, v.Y, v.Z, tostring(root.CanCollide), tostring(root.Anchored)))
    end)
    table.insert(lines, string.format("cached addresses: body %s, velocity %s, camera %s", R.BodyAt and string.format("%X", R.BodyAt) or "-", R.VelocityAt and string.format("%X", R.VelocityAt) or "-", R.CameraAt and string.format("%X", R.CameraAt) or "-"))
    return lines
end

function WATCH.dump(now)
    WATCH.Dumps = WATCH.Dumps + 1
    local out = {string.format("===== %s ROBLOX FROZE: engine frame %s has not moved for %.1f s (dump %d) =====", os.date("%Y-%m-%d %H:%M:%S"), tostring(WATCH.Frame), now - WATCH.FrameAt, WATCH.Dumps)}
    local ok, state = pcall(WATCH.state)
    for _, line in ipairs(ok and state or {"state read failed: " .. tostring(state)}) do table.insert(out, line) end
    table.insert(out, "last events, ms relative to the last engine frame (negative = before Roblox stopped):")
    local total = math.min(WATCH.Count, WATCH.Size)
    for n = total - 1, 0, -1 do
        local i = (WATCH.Index - n - 1) % WATCH.Size + 1
        local text, address = WATCH.Text[i], WATCH.Address[i]
        local stamp = string.format("%+8.0f ", (WATCH.At[i] - WATCH.FrameAt) * 1000)
        if address then
            table.insert(out, stamp .. "WRITE " .. tostring(text) .. " " .. string.format("%X", address) .. " = " .. tostring(WATCH.Value[i]))
        else
            table.insert(out, stamp .. tostring(text))
        end
    end
    pcall(appendfile, WATCH.File, table.concat(out, "\n") .. "\n")
end

function WATCH.teleporting()
    if FARM.RUN.DeathSince or FARM.RUN.phase == "waitFloor" then return true end
    if PLACE_MODE ~= "lobby" then return false end
    if FARM.LOBBY.phase == "inside" then return true end
    local root = UI.myPart("HumanoidRootPart")
    if not root then return true end
    local position = root.Position
    local Folders = {UI.elevators()}
    local Area = Workspace:FindFirstChild("LabsElevatorArea")
    Folders[2] = Area and Area:FindFirstChild("FreeArea")
    for _, Folder in pairs(Folders) do
        for _, Gate in ipairs(Folder:GetChildren()) do
            local Elevator = Gate:FindFirstChild("Elevator")
            local Base = Elevator and Elevator:FindFirstChild("Base")
            if Base then
                local offset = position - Base.Position
                if math.abs(offset.X) <= 20 and math.abs(offset.Z) <= 20 then return true end
            end
        end
    end

    return false
end

function WATCH.check(now)
    if now < WATCH.CheckAt then return end
    WATCH.CheckAt = now + WATCH.CheckEvery
    local ok, frame = pcall(WATCH.engineFrame)
    if not ok or not frame then return end
    WATCH.ReadAt = now
    if frame ~= WATCH.Frame then
        if WATCH.Frozen and not WATCH.Quiet then
            pcall(appendfile, WATCH.File, string.format("%s Roblox rendered again after %.1f s (frame %s -> %s)\n", os.date("%H:%M:%S"), now - WATCH.FrameAt, tostring(WATCH.Frame), tostring(frame)))
            WATCH.note("roblox rendered again")
        end
        WATCH.Frame, WATCH.FrameAt, WATCH.Frozen, WATCH.Quiet = frame, now, false, false
        return
    end
    if WATCH.Frozen or now - WATCH.FrameAt < WATCH.Stall or WATCH.Dumps >= WATCH.MaxDumps then return end
    WATCH.Frozen = true
    local okTeleport, teleporting = pcall(WATCH.teleporting)
    if okTeleport and teleporting then
        WATCH.note("roblox stopped rendering while teleporting")
        WATCH.Quiet = true
        return
    end
    WATCH.note("ROBLOX STOPPED RENDERING")
    pcall(WATCH.dump, now)
    pcall(function() VantaUI:Notify("Freeze watch", "Roblox stopped rendering, dump saved to DW/FreezeDump.txt", 6) end)
end

function WATCH.guardLog(text)
    local G = WATCH.Guard
    local line = os.date("%Y-%m-%d %H:%M:%S") .. " " .. text .. "\n"
    local ok, old = pcall(readfile, G.File)
    UI.folder(CONFIG_FOLDER)
    if ok and type(old) == "string" and #old < G.MaxLog then pcall(appendfile, G.File, line) else pcall(writefile, G.File, line) end

    FARM.debugNote("teleport guard: " .. text)
end

function WATCH.guardStart()
    local G = WATCH.Guard
    if type(memory_read) ~= "function" then return end
    local ok, model = pcall(function() return tonumber(game.Address) end)
    if not (ok and GOLDEN.heap(model)) then return end
    local okVtable, vtable = pcall(memory_read, "uintptr_t", model)
    if not (okVtable and type(vtable) == "number" and vtable > 0x10000) then return end

    G.Model, G.Vtable = model, vtable
end

function WATCH.guardRead(engine, Chain)
    local address = memory_read("uintptr_t", engine + Chain[1])
    if not Chain[2] then return address end
    if not GOLDEN.heap(address) then return nil end

    return memory_read("uintptr_t", address + Chain[2])
end

function WATCH.guardScan(engine)
    local G = WATCH.Guard
    local model = G.Model
    if G.Next == 0 then
        for offset = 0, G.Span, 8 do
            local ok, value = pcall(memory_read, "uintptr_t", engine + offset)
            if ok and value == model and #G.Chains < G.MaxChains then table.insert(G.Chains, {offset}) end
        end
    end
    local stop = math.min(G.Next + G.Step, G.Span)
    for first = G.Next, stop - 8, 8 do
        if #G.Chains >= G.MaxChains then break end
        local okPointer, pointer = pcall(memory_read, "uintptr_t", engine + first)
        if okPointer and GOLDEN.heap(pointer) and pointer ~= model then
            pcall(function()
                for second = 0, G.Depth, 8 do
                    if memory_read("uintptr_t", pointer + second) == model and #G.Chains < G.MaxChains then table.insert(G.Chains, {first, second}) end
                end
            end)
        end
    end
    G.Next = stop
    if G.Next < G.Span and #G.Chains < G.MaxChains then return end

    G.Ready, G.SettleAt = true, os.clock() + G.Settle
end

function WATCH.guardChains()
    local Parts = {}
    for _, Chain in ipairs(WATCH.Guard.Chains) do
        table.insert(Parts, Chain[2] and string.format("+0x%X +0x%X", Chain[1], Chain[2]) or string.format("+0x%X", Chain[1]))
    end

    return #Parts > 0 and table.concat(Parts, ", ") or "none"
end

function WATCH.guardTrip(reason)
    local G = WATCH.Guard
    G.Tripped = reason
    pcall(WATCH.guardLog, "teleport seen (" .. reason .. "), stopping the script before Roblox removes the old game")

    return reason
end

function WATCH.guardCheck()
    local G = WATCH.Guard
    if G.Tripped then return G.Tripped end
    if not G.Model then return false end
    local okVtable, vtable = pcall(memory_read, "uintptr_t", G.Model)
    if okVtable and type(vtable) == "number" and vtable ~= 0 and vtable ~= G.Vtable then return WATCH.guardTrip("the old game was freed") end
    local missed = not (okVtable and vtable == G.Vtable)
    local okEngine, engine = pcall(RENDER.engine)
    if okEngine and engine and not G.Ready then
        if G.ScanFrame ~= UI.Frame then
            G.ScanFrame = UI.Frame
            pcall(WATCH.guardScan, engine)
        end
    elseif okEngine and engine then
        local settling = G.SettleAt ~= nil
        for i=#G.Chains,1,-1 do
            local okRead, address = pcall(WATCH.guardRead, engine, G.Chains[i])
            if not (okRead and address == G.Model) then
                if settling then table.remove(G.Chains, i) else missed = true end
            end
        end
        if settling and os.clock() >= G.SettleAt then
            G.SettleAt = nil
            pcall(WATCH.guardLog, string.format("ready in %s, game %X, engine pointers to it: %s", PLACE_MODE, G.Model, WATCH.guardChains()))
        end
    end
    if not missed then
        G.Misses = 0
    elseif G.MissFrame ~= UI.Frame then
        G.Misses, G.MissFrame = G.Misses + 1, UI.Frame
    end
    if G.Misses >= G.MissLimit then return WATCH.guardTrip(#G.Chains > 0 and "Roblox switched to another game" or "the old game can no longer be read") end

    return false
end

function WATCH.quiet()
    if not FARM.active then return nil end
    if FARM.LOBBY.phase == "inside" then return "elevator" end
    if FARM.RUN.DeathSince then return "dead" end
end

function WDOG.farming()
    return FARM.active == true and not FARM.paused
end

function WDOG.signal(kind, reason)
    if not (SETTINGS.betaFeatures and SETTINGS.watchdogEnabled) then return end
    if not WDOG.farming() then
        FARM.debugNote("watchdog signal " .. kind .. " skipped, auto-farm is off or paused: " .. reason)
        return
    end
    WDOG.Count = WDOG.Count + 1
    UI.folder(WDOG.Folder)
    pcall(writefile, WDOG.Signal, table.concat({UI.clock() .. "-" .. WDOG.Count, kind, game.JobId, WDOG.farming() and "1" or "0", reason}, "|"))
    FARM.debugNote("watchdog signal " .. kind .. ": " .. reason)

    pcall(function() VantaUI:Notify("Watchdog", reason .. ", the watchdog will " .. (kind == "restart" and "restart Roblox and Matcha" or "rejoin your server"), 6) end)
end

function WDOG.consumeResume(already)
    local ok, text = pcall(readfile, WDOG.Resume)
    if not (ok and type(text) == "string" and text ~= "") then return already end
    pcall(writefile, WDOG.Resume, "")
    local at = tonumber(text:match("%d+"))

    return already or (at ~= nil and math.abs(UI.clock() - at) <= WDOG.ResumeMaxAge)
end

function WDOG.sync()
    local data = HttpService:JSONEncode({
        Enabled = SETTINGS.watchdogEnabled,
        RejoinDelay = SETTINGS.watchdogRejoinDelay,
        MatchaRestart = SETTINGS.watchdogMatchaRestart,
        AutoRun = SETTINGS.watchdogAutoRun,
        AutoFarm = SETTINGS.watchdogAutoFarm,
        Haiku = SETTINGS.watchdogHaiku,
        HaikuEffort = string.lower(tostring(SETTINGS.watchdogHaikuEffort)),
    })
    if data == WDOG.Synced then return end
    UI.folder(WDOG.Folder)
    if not (isfile and isfile(WDOG.Link)) then pcall(writefile, WDOG.Link, "") end
    if pcall(writefile, WDOG.Settings, data) then WDOG.Synced = data end
end

function WDOG.showState()
    local Paragraph = WDOG.StateLabel
    if not Paragraph then return end
    local ok, text = pcall(readfile, WDOG.State)
    local at, message = (ok and type(text) == "string" and text or ""):match("^(%d+)|(.*)$")
    local fresh = at and UI.clock() - tonumber(at) < 30

    Paragraph:SetContent(fresh and message or "The watchdog app is not running. Start C:\\matcha\\watchdog.cmd on this PC.")
end

function WDOG.frozenFor()
    local clock = os.clock()
    local reading = WATCH.ReadAt and clock - WATCH.ReadAt < 5

    return reading and WATCH.FrameAt and clock - WATCH.FrameAt or 0
end

function WDOG.freezeLimit()
    local clock = os.clock()
    local ok, world = pcall(getBarnabyWorld)
    if ok and world then WDOG.BarnabyAt = clock end
    if WDOG.BarnabyAt and clock - WDOG.BarnabyAt < WDOG.BarnabyAfter then return math.max(SETTINGS.watchdogFreezeSeconds, WDOG.BarnabyFreeze) end
    return SETTINGS.watchdogFreezeSeconds
end

function WDOG.countdown()
    local frozen = WDOG.frozenFor()
    local drawing = WDOG.Countdown
    if not (SETTINGS.watchdogEnabled and SETTINGS.watchdogFreezeRestart and WDOG.farming() and frozen >= WDOG.CountFrom) then
        if drawing then safeSet(drawing, "Visible", false) end
        return
    end
    local camera = Workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize
    if not viewport then return end
    if not drawing then
        drawing = makeText(24, Color3.fromRGB(255,90,90))
        WDOG.Countdown = drawing
    end
    local left = math.max(0, math.ceil(WDOG.Limit - frozen))
    safeSet(drawing, "Text", WDOG.FreezeSent and "Roblox froze, the watchdog is restarting it" or string.format("Roblox froze, the watchdog restarts it in %d s", left))
    safeSet(drawing, "Position", Vector2.new(viewport.X / 2, viewport.Y * 0.2))

    safeSet(drawing, "Visible", true)
end

function WDOG.progressKey()
    local floor = UI.infoValue("Floor", 1)
    local done = UI.infoValue("GeneratorsCompleted", 1)
    local fill = 0
    local Seen = {}
    for _, Entry in ipairs(FARM.runMachines()) do
        if not Seen[Entry.model] then
            Seen[Entry.model] = true
            local cur, _, valid = FARM.runFill(Entry)
            if valid then fill = fill + cur end
        end
    end
    fill = math.floor(fill)

    return table.concat({tostring(floor), tostring(done), tostring(fill)}, "|")
end

function WDOG.stuckCheck(clock)
    if not (SETTINGS.watchdogStuckRestart and PLACE_MODE == "main" and WDOG.farming()) then
        WDOG.StuckSince, WDOG.StuckKey, WDOG.StuckSent = nil, nil, false
        return
    end
    local key = WDOG.progressKey()
    if key ~= WDOG.StuckKey then
        WDOG.StuckKey, WDOG.StuckSince, WDOG.StuckSent = key, clock, false
        return
    end
    local minutes = (clock - (WDOG.StuckSince or clock)) / 60
    if WDOG.StuckSent or minutes < SETTINGS.watchdogStuckMinutes then return end
    WDOG.StuckSent = true
    FARM.debugNote(string.format("no farm progress for %d min (floor|machines done|fill = %s), status %s", math.floor(minutes), key, tostring(FARM.Debug.Status)))

    WDOG.signal("restart", string.format("the farm made no progress for %d min", math.floor(minutes)))
end

function WDOG.removeCountdown()
    if WDOG.Countdown then pcall(function() WDOG.Countdown:Remove() end) end
    WDOG.Countdown = nil
end

function WDOG.update(now)
    if not SETTINGS.betaFeatures then return end
    pcall(WDOG.countdown)
    if now < WDOG.CheckAt then return end
    WDOG.CheckAt = now + WDOG.CheckEvery
    pcall(WDOG.sync)
    pcall(WDOG.showState)
    if not SETTINGS.watchdogEnabled then return end

    if now >= WDOG.StatusAt then
        WDOG.StatusAt = now + WDOG.StatusEvery
        UI.folder(WDOG.Folder)
        pcall(writefile, WDOG.Status, table.concat({tostring(UI.clock()), PLACE_MODE, game.JobId, WDOG.farming() and "1" or "0"}, "|"))
    end

    local clock = os.clock()
    local frozen = WDOG.frozenFor()
    if frozen < 5 then WDOG.FreezeSent = false end
    WDOG.Limit = WDOG.freezeLimit()
    if SETTINGS.watchdogFreezeRestart and not WDOG.FreezeSent and frozen >= WDOG.Limit and clock - WDOG.LoadedAt >= WDOG.FreezeGrace then
        WDOG.FreezeSent = true
        WDOG.signal("restart", string.format("Roblox froze for %d s", math.floor(frozen)))
    end
    pcall(WDOG.stuckCheck, clock)

    if not SETTINGS.watchdogDisconnect or WDOG.LostSent then return end
    if not REPORT.lostPrompt() then
        WDOG.LostSince = nil
        return
    end
    WDOG.LostSince = WDOG.LostSince or clock
    if clock - WDOG.LostSince < WDOG.LostFor then return end
    WDOG.LostSent = true

    WDOG.signal("rejoin", "the connection was lost")
end

local function buildMenu()
    local Options = VantaUI.Options
    local Window = VantaUI:CreateWindow({Title = "VantaH", SubTitle = "Dandy's World", Size = Vector2.new(700, 500), MenuKey = SETTINGS.menuKey})
    UI.Window = Window

    local VisualsTab = Window:AddTab("Visuals")
    local AutomationTab = Window:AddTab("Automation")
    local FarmTab = Window:AddTab("Autofarm")
    local AlertsTab = Window:AddTab("Alerts")
    local WebhookTab = Window:AddTab("Webhook")
    local ExperimentalTab = Window:AddTab("Experimental")
    local MemoryTab = Window:AddTab("Memory")
    local WatchdogTab = SETTINGS.betaFeatures and Window:AddTab("Watchdog")
    local SettingsTab = Window:AddTab("Settings")

    local function toggle(Section, id, title, key, color)
        UI.Binds[id] = {Key = key}
        return Section:AddToggle({Id = id, Title = title, Default = SETTINGS[key], TextColor = color})
    end

    local function slider(Section, id, title, key, minimum, maximum, decimals, suffix, map)
        UI.Binds[id] = {Key = key, Map = map}
        return Section:AddSlider({Id = id, Title = title, Min = minimum, Max = maximum, Default = SETTINGS[key], Decimals = decimals, Suffix = suffix})
    end

    local function picker(Section, id, title, key)
        return Section:AddColorpicker({Id = id, Title = title, Default = COLORS[key], Callback = function(value)
            COLORS[key] = value
        end})
    end

    local Esp = VisualsTab:AddSection("ESP", "Left")
    toggle(Esp, "dw_visuals_enabled", "Enabled", "enabled")
    Esp:AddKeybind({Id = "dw_esp_key", Title = "Toggle ESP", Default = SETTINGS.espKey, Mode = "Press", Callback = function()
        Options.dw_visuals_enabled:Set(not Options.dw_visuals_enabled.Value)
    end})
    slider(Esp, "dw_visuals_distance", "Max Distance", "maxDistance", 100, 3000, 0, " studs")
    toggle(Esp, "dw_visuals_name", "Names", "showName")
    toggle(Esp, "dw_visuals_range", "Distance", "showDistance")
    toggle(Esp, "dw_visuals_room", "Room", "showRoom")
    toggle(Esp, "dw_visuals_machine_type", "Machine Type", "showMachineType")
    toggle(Esp, "dw_visuals_twisted_rarity", "Twisted Rarity", "showTwistedRarity")
    toggle(Esp, "dw_visuals_item_rarity", "Item Rarity", "showItemRarity")
    toggle(Esp, "dw_visuals_ability_timer", "Twisted Ability Timer", "showAbilityTimer")
    toggle(Esp, "dw_visuals_squirm_warning", "Squirm Attack Warning", "showSquirmWarning")
    toggle(Esp, "dw_visuals_dot", "Dot", "showDot")
    toggle(Esp, "dw_visuals_tracer", "Tracer", "showTracer")

    local Filters = VisualsTab:AddSection("Filters", "Right")
    toggle(Filters, "dw_visuals_monsters", "Monsters", "showMonsters")
    picker(Filters, "dw_visuals_monsters_color", "Monsters Color", "Monsters")
    toggle(Filters, "dw_visuals_items", "Items", "showItems")
    picker(Filters, "dw_visuals_items_color", "Items Color", "Items")
    toggle(Filters, "dw_visuals_research", "Research Capsules", "showResearchCapsules")
    picker(Filters, "dw_visuals_research_color", "Research Capsules Color", "ResearchCapsules")
    toggle(Filters, "dw_visuals_tapes", "Tapes", "showTapes")
    picker(Filters, "dw_visuals_tapes_color", "Tapes Color", "Tapes")
    toggle(Filters, "dw_visuals_special", "Special Collectibles", "showSpecial")
    picker(Filters, "dw_visuals_special_color", "Special Collectibles Color", "Special")
    toggle(Filters, "dw_visuals_doors", "Doors [Halloween]", "showDoors")
    picker(Filters, "dw_visuals_doors_color", "Doors [Halloween] Color", "Doors")
    toggle(Filters, "dw_visuals_presents", "Presents + Gift Tree [Christmas]", "showPresents")
    picker(Filters, "dw_visuals_presents_color", "Presents [Christmas] Color", "Presents")
    toggle(Filters, "dw_visuals_generators", "Ichor Extractors", "showGenerators")
    picker(Filters, "dw_visuals_generators_color", "Ichor Extractors Color", "Generators")
    toggle(Filters, "dw_visuals_show_done_generators", "Show Done Extractors", "showCompletedGenerators")
    picker(Filters, "dw_visuals_completed_generator_color", "Done Extractors Color", "CompletedGenerator")
    toggle(Filters, "dw_visuals_inuse_generators", "Highlight In-Use Extractors", "showInUseGenerators")
    picker(Filters, "dw_visuals_inuse_generator_color", "In-Use Extractors Color", "InUseGenerator")

    local PlayersSection = VisualsTab:AddSection("Players", "Left")
    toggle(PlayersSection, "dw_players_health", "Player Health", "showPlayerHealth")
    toggle(PlayersSection, "dw_players_stamina", "Player Stamina", "showPlayerStamina")
    slider(PlayersSection, "dw_players_low_stamina", "Low Stamina Warning", "lowStaminaThreshold", 0, 100, 0)

    local Performance = VisualsTab:AddSection("Performance", "Right")
    slider(Performance, "dw_visuals_max_visible", "Max Visible", "maxVisible", 0, 1000, 0)
    slider(Performance, "dw_visuals_update_rate", "Update Delay", "updateInterval", 0.005, 0.2, 3, "s", function(value) return math.max(0.005, value) end)
    slider(Performance, "dw_visuals_scan_rate", "Scan Delay", "scanInterval", 0.5, 5, 1, "s", function(value) return math.max(0.5, value) end)
    toggle(Performance, "dw_disable_3d", "Disable 3D Rendering", "disable3d")

    local SkillCheck = AutomationTab:AddSection("Skill Check", "Left")
    toggle(SkillCheck, "dw_skillcheck_enabled", "Auto Skill Check", "autoSkillCheck")
    toggle(SkillCheck, "dw_skillcheck_random", "Randomize Press", "skillCheckRandom")
    slider(SkillCheck, "dw_skillcheck_aim", "Aim Point", "skillCheckAim", 0, 100, 0, "%")
    slider(SkillCheck, "dw_skillcheck_lead", "Press Lead", "skillCheckLead", 0, 120, 0, " ms")
    slider(SkillCheck, "dw_skillcheck_treadmill_rate", "Treadmill Tap Rate", "treadmillTapRate", 1, 30, 0, " cps")

    local ExperimentalGuide = ExperimentalTab:AddSection("READ ME", "Full")
    ExperimentalGuide:AddParagraph({Content = table.concat({
        "In this tab, you can enable experimental features to make your experience with this script be smoother or generally better.",
        "",
        "Please note that not everything here may work as intended, and some features may cause weird effects. Your Matcha might also lag for 3-5 seconds while it sets them up. Use these with caution.",
    }, "\n")})

    local ExperimentalFarm = ExperimentalTab:AddSection("Autofarm", "Left")
    toggle(ExperimentalFarm, "dw_farm_memory_position", "Write Position using memory", "farmMemoryPosition", Color3.fromRGB(45, 200, 235))
    ExperimentalFarm:AddParagraph({Title = "", Content = "This should feel a lot faster, since it does not rely on Matcha's Position write. May stop working after the next Roblox update. Set your Travel Speed to x1.32 OR LOWER!"})
    toggle(ExperimentalFarm, "dw_farm_turn_body", "Turn the character instead of the camera", "farmTurnBody", Color3.fromRGB(45, 200, 235))
    ExperimentalFarm:AddParagraph({Title = "", Content = "Faces where it travels without moving your camera. Needs Write Position using memory."})
    toggle(ExperimentalFarm, "dw_farm_fake_walk", "Walk using memory", "farmFakeWalk", Color3.fromRGB(45, 200, 235))
    ExperimentalFarm:AddParagraph({Title = "", Content = "Walks without any inputs."})
    toggle(ExperimentalFarm, "dw_farm_hook_prompts", "Hook Proximity Prompts", "farmHookPrompts", Color3.fromRGB(45, 200, 235))
    ExperimentalFarm:AddParagraph({Title = "", Content = "I'm unsure how reliable it is. Allows you to minimize Roblox. WILL NOT BE USED IF HYBRID MODE SUPPORT IS ENABLED!!!"})

    local ExperimentalAutomation = ExperimentalTab:AddSection("Automation", "Right")
    toggle(ExperimentalAutomation, "dw_always_golden", "Always hit Golden", "alwaysGolden", Color3.fromRGB(45, 200, 235))
    ExperimentalAutomation:AddParagraph({Title = "", Content = "This will always hit Golden no matter what. Does not use inputs. Allows you to minimize Roblox."})
    toggle(ExperimentalAutomation, "dw_better_barnaby", "Better Auto Barnaby", "betterBarnaby", Color3.fromRGB(45, 200, 235))
    ExperimentalAutomation:AddParagraph({Title = "", Content = "Does not use inputs. Allows you to minimize Roblox."})

    local ExperimentalGameplay = ExperimentalTab:AddSection("Gameplay", "Right")
    toggle(ExperimentalGameplay, "dw_infinite_stamina", "Infinite Stamina", "infiniteStamina", Color3.fromRGB(45, 200, 235))
    ExperimentalGameplay:AddParagraph({Title = "", Content = "Sprint without using any stamina (Note that this does not work for treadmills)."})
    toggle(ExperimentalGameplay, "dw_anti_idle", "Disable 20 minutes Idle Kick", "antiIdle", Color3.fromRGB(45, 200, 235))
    ExperimentalGameplay:AddParagraph({Title = "", Content = "Self-explanatory"})

    local Offsets = MemoryTab:AddSection("Offsets", "Left")
    Offsets:AddButton({Title = "Full remap (experimental features)", Callback = GOLDEN.remap})
    GOLDEN.Map.Label = Offsets:AddParagraph({Title = "", Content = "Status: Unknown"})
    Offsets:AddButton({Title = "Quick remap (core features)", Callback = GOLDEN.findOffsets})
    Offsets:AddButton({Title = "Get core offsets from imtheo's dump", Callback = GOLDEN.theo})
    Offsets:AddParagraph({Title = "", Content = "Quick Remap is recommended. Use imtheo's dump if you have problems with Quick remap!"})
    toggle(Offsets, "dw_auto_remap", "Remap automatically on join", "autoRemap")
    if not GOLDEN.Map.Loaded then GOLDEN.loadMap() end
    GOLDEN.showStatus()
    Offsets:AddParagraph({Title = "", Content = "Finds the memory offsets again after a Roblox update. Press it when the status says Requires a remap."})

    local CoreStatus = MemoryTab:AddSection("Status (Core)", "Left")
    GOLDEN.Core.Label = CoreStatus:AddParagraph({Title = "", Content = "Checking."})
    GOLDEN.Core.At = 0

    local StatusSection = MemoryTab:AddSection("Status (Experimental features)", "Right")
    for index, Entry in ipairs(GOLDEN.Status.List) do
        GOLDEN.Status.Rows[index] = {Element = StatusSection:AddParagraph({Title = Entry.Name, Content = "Waiting\nChecking."}), Text = nil}
    end
    GOLDEN.Status.Footer = StatusSection:AddParagraph({Title = "", Content = "Checking."})
    GOLDEN.Status.At = 0

    local Barnaby = AutomationTab:AddSection("Barnaby", "Right")
    toggle(Barnaby, "dw_barnaby_enabled", "Auto Barnaby", "autoBarnaby")
    toggle(Barnaby, "dw_barnaby_coins", "Collect Barnaby Coins", "barnabyCollectCoins")
    toggle(Barnaby, "dw_barnaby_risky_coins", "Risk for more coins (Not recommended)", "barnabyRiskyCoins", Color3.fromRGB(204, 170, 62))
    Barnaby:AddLabel("Also plays the Swimmy Barnaby arcade in the lobby.")

    local Squirm = AutomationTab:AddSection("Squirm", "Right")
    toggle(Squirm, "dw_squirm_escape", "Auto Squirm Escape", "autoSquirmEscape")
    slider(Squirm, "dw_squirm_tap_rate", "Squirm Tap Rate", "squirmTapRate", 1, 16, 0, " cps")

    local Farm = FarmTab:AddSection("Autofarm", "Left")
    toggle(Farm, FARM.TOGGLE_ID, "Aggressive Auto-farm", "aggressiveAutoFarm", Color3.fromRGB(204, 170, 62))
    toggle(Farm, "dw_farm_hybrid", "Hybrid Mode support", "hybridMode", Color3.fromRGB(40, 95, 255))
    UI.HybridBack = Farm:AddButton({Title = "Panic Mode Enabled", Primary = true, Callback = function() FARM.recoverHybridOn() end})
    UI.HybridBack:SetHidden(not (FARM.Recover and FARM.Recover.NoHybrid))
    slider(Farm, "dw_farm_speed", "Travel Speed", "farmSpeedMultiplier", 1, FARM.RUN.SprintMultiplierMax, 2, "x", function(value) return math.clamp(value, 1, FARM.RUN.SprintMultiplierMax) end)
    Farm:AddParagraph({Title = "", Content = "If it pushes you back, try lowering your speed. 1.42x is the maximum speed the game accepts."})
    slider(Farm, "dw_farm_avoid_aura", "Avoid Aura", "farmAvoidAura", 2.5, 12.5, 1, " studs")
    slider(Farm, "dw_farm_floor_limit", "Floor Limit", "floorLimit", 5, 50, 0, " floors")
    toggle(Farm, "dw_farm_unlimited", "Unlimited Floors", "unlimitedFloors")
    toggle(Farm, "dw_farm_auto_resume", "Resume after teleport", "farmAutoResume")
    toggle(Farm, "dw_farm_hide_teleport", "Hide the interface post-teleporting", "farmHideOnTeleport")
    toggle(Farm, "dw_farm_force_elevator_tp", "Force teleport to the elevator", "farmForceElevatorTeleport")
    Farm:AddParagraph({Title = "", Content = "On panic mode teleports you to the elevator (the anti-cheat disables in that moment for some reasons)."})
    slider(Farm, "dw_farm_startup_time", "Startup Time", "farmStartupTime", 3, FARM.BANNER.STARTUP, 0, "s")
    toggle(Farm, "dw_farm_leave_after_death", "Teleport to Lobby After Death", "farmLeaveAfterDeath")
    slider(Farm, "dw_farm_death_delay", "Leave After Death", "farmDeathDelay", 3, 30, 0, "s")

    if WatchdogTab then
        local Watchdog = WatchdogTab:AddSection("Watchdog", "Left")
        toggle(Watchdog, "dw_watchdog_enabled", "Enable Watchdog", "watchdogEnabled")
        Watchdog:AddParagraph({Title = "Private Server Link", Content = "Paste your link into C:\\matcha\\workspace\\DW\\Watchdog\\PrivateServer.txt and save it. Use the link that has privateServerLinkCode in it. Share links (share?code=) do not work."})
        WDOG.StateLabel = Watchdog:AddParagraph({Title = "Status", Content = "Checking the watchdog app..."})

        local Rejoin = WatchdogTab:AddSection("Rejoin", "Right")
        toggle(Rejoin, "dw_watchdog_rejoin_end", "Rejoin After the Run Ends", "watchdogRejoinOnEnd")
        slider(Rejoin, "dw_watchdog_rejoin_delay", "Rejoin Delay", "watchdogRejoinDelay", 0, 60, 0, "s")
        toggle(Rejoin, "dw_watchdog_disconnect", "Rejoin on Lost Connection", "watchdogDisconnect")

        local Recovery = WatchdogTab:AddSection("Recovery", "Left")
        slider(Recovery, "dw_watchdog_prompt_fails", "Restart After Failed Prompts", "watchdogPromptFails", 3, 30, 0, " fails")
        toggle(Recovery, "dw_watchdog_freeze", "Restart Roblox When Frozen", "watchdogFreezeRestart")
        slider(Recovery, "dw_watchdog_freeze_time", "Frozen For", "watchdogFreezeSeconds", 20, 300, 0, "s")
        toggle(Recovery, "dw_watchdog_stuck", "Restart When the Farm Is Stuck", "watchdogStuckRestart")
        slider(Recovery, "dw_watchdog_stuck_time", "No Progress For", "watchdogStuckMinutes", 5, 60, 0, " min")
        toggle(Recovery, "dw_watchdog_matcha", "Restart Matcha When It Stops Responding", "watchdogMatchaRestart")
        toggle(Recovery, "dw_watchdog_autorun", "Run DW When Matcha Starts", "watchdogAutoRun")
        toggle(Recovery, "dw_watchdog_autofarm", "Turn On Auto-farm After Recovery", "watchdogAutoFarm")
        Recovery:AddParagraph({Title = "", Content = "Restarts close Roblox and Matcha, rejoin your server and start Matcha again. Run DW When Matcha Starts lets the farm continue on its own."})

        local Haiku = WatchdogTab:AddSection("Haiku", "Right")
        toggle(Haiku, "dw_watchdog_haiku", "Call Haiku When Recovery Fails", "watchdogHaiku")
        UI.Binds.dw_watchdog_haiku_effort = {Key = "watchdogHaikuEffort"}
        Haiku:AddDropdown({Id = "dw_watchdog_haiku_effort", Title = "Effort", Values = {"Low", "Medium"}, Default = SETTINGS.watchdogHaikuEffort})
        Haiku:AddParagraph({Title = "", Content = "When the watchdog fails to recover 3 times, it starts Claude Haiku 5.5 on this PC to look into it. Haiku can run PowerShell commands."})
    end

    local LabsWindow = VantaUI:CreateWindow({Title = "Labs", SubTitle = "Auto-farm", Size = Vector2.new(560, 380), MinSize = Vector2.new(420, 240), Position = Window.Position + Vector2.new(100, 70), MenuKey = false, Sidebar = false, Visible = false, Layer = 30})
    local LabsTab = LabsWindow:AddTab("Labs")
    local LabsGeneral = LabsTab:AddSection("General", "Left")
    LabsGeneral:AddParagraph({Title = "", Content = "These settings only apply in the Labs game mode."})
    toggle(LabsGeneral, "dw_labs_dessa_dodge", "Dodge Twisted Dessa's charge", "farmDessaDodge")
    toggle(LabsGeneral, "dw_labs_dioda_dodge", "Dodge Twisted Dioda's shocks", "farmDiodaDodge")
    toggle(LabsGeneral, "dw_labs_safe_cover", "Avoid breakable props near lethals", "farmSafeCover")
    LabsGeneral:AddParagraph({Title = "", Content = "Still not finished yet, but it surely gives better results for now. might be temporarily idk"})
    toggle(LabsGeneral, "dw_labs_use_spared", "Do machines while Spared", "farmUseSpared")
    toggle(LabsGeneral, "dw_labs_keep_going", "Always continue runs", "farmKeepGoing")
    local Experiments = LabsTab:AddSection("Experiments", "Right")
    toggle(Experiments, "dw_labs_cages", "Containment Cages", "farmCages")
    toggle(Experiments, "dw_labs_flasks", "Ichor Flasks", "farmFlasks")
    toggle(Experiments, "dw_labs_jailbreak", "Jailbreak", "farmJailbreak")
    toggle(Experiments, "dw_labs_rewire", "Rewire", "farmRewire", Color3.fromRGB(40, 95, 255))
    Experiments:AddParagraph({Title = "", Content = "Rewire needs Hybrid Mode support. It sends the wires straight to the server, no mouse."})

    local GardenviewWindow = VantaUI:CreateWindow({Title = "Gardenview", SubTitle = "Auto-farm", Size = Vector2.new(560, 380), MinSize = Vector2.new(420, 240), Position = Window.Position + Vector2.new(90, 65), MenuKey = false, Sidebar = false, Visible = false, Layer = 30})
    local GardenviewTab = GardenviewWindow:AddTab("Gardenview")
    local DandySection = GardenviewTab:AddSection("Dandy's Shop", "Left")
    DandySection:AddParagraph({Title = "", Content = "Buys the cheapest item from Dandy once his expression reaches the chosen one, so he does not get mad."})
    local DandyBuy = toggle(DandySection, "dw_dandy_buy", "Buy From Dandy to Keep Him Calm", "farmDandyBuy")
    UI.Binds.dw_dandy_mood = {Key = "farmDandyMood"}
    DandySection:AddDropdown({Id = "dw_dandy_mood", Title = "Buy From Expression", Values = FARM.DANDY_MOODS, Default = SETTINGS.farmDandyMood})
    local DandyNoBuy = toggle(DandySection, "dw_dandy_no_buy", "Never Buy From Dandy", "farmDandyNoBuy")
    DandyNoBuy:OnChanged(function(value)
        if value and DandyBuy.Value then DandyBuy:Set(false) end
    end)
    DandyBuy:OnChanged(function(value)
        if value and DandyNoBuy.Value then DandyNoBuy:Set(false) end
    end)
    DandySection:AddParagraph({Title = "", Content = "Never buys anything from Dandy's Shop, so he gets mad. Mostly used to get research on Twisted Dandy."})
    local BadgeSection = GardenviewTab:AddSection("Badges", "Left")
    toggle(BadgeSection, "dw_dyle_only", "Grind Dyle's Floor Only", "farmDyleOnly", Color3.fromRGB(204, 170, 62))
    BadgeSection:AddParagraph({Title = "", Content = "For the Overtime badge (beat Dyle's Floor 25 times). Once floor is completed, Autofarm dies to start a new run."})
    toggle(BadgeSection, "dw_item_hunter", "Pick Up and Use Every Item", "farmItemHunter")
    BadgeSection:AddParagraph({Title = "", Content = "For the Item Hunter badge (use 10,000 items). Grabs every item on the floor and uses it."})
    local SlotSection = GardenviewTab:AddSection("Inventory", "Right")
    toggle(SlotSection, "dw_dandy_keep_slot", "Always Preserve an Item slot", "farmDandyKeepSlot")
    SlotSection:AddParagraph({Title = "", Content = "Once you hold 2 healing items, the last slot stays free for Dandy's Shop. Extra Hearts are still collected and used."})
    local LabsGate = GardenviewTab:AddSection("Labs", "Right")
    toggle(LabsGate, "dw_go_labs", "Go to Labs After a Floor", "farmGoLabs")
    slider(LabsGate, "dw_labs_floor", "Stop Buying From Dandy At Floor", "farmLabsFloor", 1, 100, 0, "")
    LabsGate:AddParagraph({Title = "", Content = "From this floor on, the farm buys nothing from Dandy, so he gets mad."})

    local LabsSection = FarmTab:AddSection("Gamemodes", "Right")
    local WalkGardenview = toggle(LabsSection, "dw_farm_walk_gardenview", "Autowalk to the Gardenview", "farmWalkGardenview")
    local WalkLabs = toggle(LabsSection, "dw_farm_walk_labs", "Autowalk to the Labs", "farmWalkLabs")
    WalkGardenview:OnChanged(function(value)
        if value and WalkLabs.Value then WalkLabs:Set(false) end
    end)
    WalkLabs:OnChanged(function(value)
        if value and WalkGardenview.Value then WalkGardenview:Set(false) end
    end)
    toggle(LabsSection, "dw_farm_lobby_teleport", "Teleport into the Elevator When Alone", "farmLobbyTeleport")
    LabsSection:AddButton({Title = "Gardenview Autofarm Settings", Callback = function()
        GardenviewWindow:SetVisible(true)
    end})
    LabsSection:AddButton({Title = "Labs Autofarm Settings", Callback = function()
        LabsWindow:SetVisible(true)
    end})

    local FarmPlayers = FarmTab:AddSection("Players", "Left")
    toggle(FarmPlayers, "dw_farm_with_players", "Allow everyone (Ignore Whitelist)", "allowFarmWithPlayers", Color3.fromRGB(214, 84, 72))

    local whitelistPath = "DW/autofarmWhitelist.json"
    local Whitelist = VantaUI:CreateWindow({Title = "Players Whitelist", SubTitle = "Auto-farm", Size = Vector2.new(560, 380), MinSize = Vector2.new(420, 240), Position = Window.Position + Vector2.new(80, 60), MenuKey = false, Sidebar = false, Visible = false, Layer = 30})
    local WhitelistTab = Whitelist:AddTab("Whitelist")
    local AddPlayer = WhitelistTab:AddSection("Add Player", "Left")
    local Listed = WhitelistTab:AddSection("Whitelisted Players", "Right")
    local Username = AddPlayer:AddTextbox({Title = "Username", Placeholder = "Roblox Username", MaxLength = 20, Filter = "[%w_]"})
    local Names = {}
    local Rows = {}
    local WhitelistStatus

    local function syncWhitelist(save)
        FARM.whitelist = {}
        for _, name in ipairs(Names) do
            FARM.whitelist[string.lower(name)] = true
        end
        if save then pcall(writefile, whitelistPath, #Names == 0 and "[]" or HttpService:JSONEncode(Names)) end
    end

    local function whitelistCount()
        return #Names .. " player" .. (#Names == 1 and "" or "s") .. " whitelisted"
    end

    local function addRow(name)
        Rows[name] = Listed:AddItem({Title = name, Callback = function()
            local index = table.find(Names, name)
            if index then table.remove(Names, index) end
            if Rows[name] then Listed:RemoveElement(Rows[name]) end
            Rows[name] = nil
            syncWhitelist(true)
            WhitelistStatus:SetText(whitelistCount())
        end})
    end

    AddPlayer:AddButton({Title = "Add", Callback = function()
        local name = tostring(Username.Value or ""):match("^%s*(.-)%s*$")
        if #name < 3 or not name:match("^[%w_]+$") then WhitelistStatus:SetText("Type a valid username") return end
        if FARM.whitelist[string.lower(name)] then WhitelistStatus:SetText(name .. " is already whitelisted") return end
        table.insert(Names, name)
        addRow(name)
        syncWhitelist(true)
        Username:Set("")
        WhitelistStatus:SetText(whitelistCount())
    end})
    WhitelistStatus = AddPlayer:AddLabel("")

    pcall(function()
        if not isfile(whitelistPath) then return end
        local Saved = HttpService:JSONDecode(readfile(whitelistPath))
        if type(Saved) ~= "table" then return end
        for _, name in ipairs(Saved) do
            if type(name) == "string" and name:match("^[%w_]+$") and not table.find(Names, name) then
                table.insert(Names, name)
                addRow(name)
            end
        end
    end)
    syncWhitelist(false)
    WhitelistStatus:SetText(whitelistCount())

    FarmPlayers:AddButton({Title = "Players Whitelist", Callback = function()
        Whitelist:SetVisible(true)
    end})

    local FarmAbility = FarmTab:AddSection("Ability", "Left")
    toggle(FarmAbility, "dw_auto_ability", "Auto Use Ability", "autoAbility")
    TOON.Label = FarmAbility:AddLabel("Character: none")

    local MasterySection = FarmTab:AddSection("Mastery", "Right")
    toggle(MasterySection, "dw_mastery_farm", "Mastery farm", "masteryFarm")
    MasterySection:AddParagraph({Title = "", Content = "Farms only mastery, going through every Toon. Farming is slower, but it gets every mastery done."})
    FARM.UNSAFE.label = MasterySection:AddLabel("Unsafe LuaU is required.", Color3.fromRGB(214, 84, 72))
    FARM.UNSAFE.label:SetHidden(true)
    toggle(MasterySection, "dw_mastery_select", "Select Toon without Mastery (Lobby)", "masterySelect")
    toggle(MasterySection, "dw_mastery_end", "End the game after getting Mastery", "masteryEnd")

    local Machines = FarmTab:AddSection("Machines", "Right")
    local Priority = toggle(Machines, "dw_farm_machine_priority", "Machines Priority", "farmMachinePriority")
    local Order = {}
    for kind in string.gmatch(SETTINGS.farmMachineOrder, "[^,]+") do table.insert(Order, kind) end
    UI.Binds.dw_farm_machine_order = {Key = "farmMachineOrder", Map = function(value) return table.concat(value, ",") end}
    local PriorityOrder = Machines:AddDropdown({Id = "dw_farm_machine_order", Title = "Priority Order", Groups = {{Name = "Priority", Values = FARM.MachineOrder}}, Default = Order, Reorder = true})
    Priority:OnChanged(function(value)
        PriorityOrder:SetHidden(not value)
    end)
    local Preference = toggle(Machines, "dw_farm_machine_preference", "Machines Preference", "farmMachinePreference")
    local PreferenceList = {}
    for kind in string.gmatch(SETTINGS.farmMachinePreferenceOrder, "[^,]+") do table.insert(PreferenceList, kind) end
    UI.Binds.dw_farm_machine_preference_order = {Key = "farmMachinePreferenceOrder", Map = function(value) return table.concat(value, ",") end}
    local PreferenceOrder = Machines:AddDropdown({Id = "dw_farm_machine_preference_order", Title = "Preference Order", Groups = {{Name = "Preference", Values = FARM.MachineOrder}}, Default = PreferenceList, Reorder = true})
    Preference:OnChanged(function(value)
        PreferenceOrder:SetHidden(not value)
    end)
    toggle(Machines, "dw_farm_treadmill_run", "Run on Treadmill Machines", "farmTreadmillRun")
    slider(Machines, "dw_farm_treadmill_stop", "Stop Running at", "farmTreadmillStopAt", 0, 270, 0, " stamina")

    local Collecting = FarmTab:AddSection("Collecting", "Right")
    toggle(Collecting, "dw_farm_event_items", "Collect Event Collectibles", "farmEventItems")
    toggle(Collecting, "dw_farm_special_items", "Collect Special Collectibles (On events)", "farmSpecialItems")
    toggle(Collecting, "dw_farm_trick_or_treat", "Use Trick or Treat Doors", "farmTrickOrTreat")
    toggle(Collecting, "dw_farm_heal_items", "Collect & Use healing items", "farmHealItems")
    toggle(Collecting, "dw_farm_extraction_items", "Collect & Use extraction items", "farmExtractionItems")
    local CapsulesIchor = toggle(Collecting, "dw_farm_capsules", "Collect Research Capsules [For Ichor]", "farmCapsules")
    local CapsulesResearch = toggle(Collecting, "dw_farm_capsules_research", "Collect Research Capsules [For Research]", "farmCapsulesResearch")
    Collecting:AddParagraph({Title = "", Content = "For Ichor: Collects every capsules\nFor Research: Collects only for Research"})
    CapsulesIchor:OnChanged(function(value)
        if value and CapsulesResearch.Value then CapsulesResearch:Set(false) end
    end)
    CapsulesResearch:OnChanged(function(value)
        if value and CapsulesIchor.Value then CapsulesIchor:Set(false) end
    end)

    local MappingSection = FarmTab:AddSection("Mapping", "Right")
    toggle(MappingSection, "dw_farm_use_mappings", "Use pre-mapped rooms", "farmUseMappings"):OnChanged(function(value)
        FARM.RUN.CoverMap = nil
        FARM.RUN.CoverBakeCache = nil
        if value then
            FARM.mappingEnsure()
        else
            FARM.debugNote("pre-mapped rooms turned OFF, cover is mapped live from now on")
            VantaUI:Notify("Pre-mapped rooms OFF", "The farm now maps cover live, which finds nothing while Roblox is minimized. Turn it back on in Autofarm > Mapping.", 8)
        end
    end)
    MappingSection:AddParagraph({Title = "", Content = "Recommended to keep this on."})
    MappingSection:AddButton({Title = "Load pre-mapped rooms from Github", Callback = function()
        FARM.mappingDownload(false)
    end})
    FARM.Mapping.Label = MappingSection:AddLabel("Version: none")
    FARM.mappingShowVersion()
    FARM.mappingEnsure()

    local FarmTwisteds = FarmTab:AddSection("Twisteds", "Left")
    toggle(FarmTwisteds, "dw_farm_research_twisteds", "Let Twisteds see you first", "farmResearchTwisteds")
    toggle(FarmTwisteds, "dw_farm_skip_researched", "Skip Twisteds with 100% Research", "farmSkipResearched")
    FarmTwisteds:AddParagraph({Title = "", Content = "Turn this off if you wanna grind Quest/Event currency."})
    toggle(FarmTwisteds, "dw_astro_pillows", "Astro Star Pillows (clock under 45 s)", "farmAstroPillows")

    local TwistedAlerts = AlertsTab:AddSection("Twisted Alerts", "Left")
    toggle(TwistedAlerts, "dw_alert_tracers", "Use additional tracers", "alertTracers")

    local function alertDropdown(Section, id, title, List, order, groupOf, names)
        local Groups, Chosen, index = {}, {}, {}
        for _, group in ipairs(order) do
            index[group] = {Name = names and names[group] or group, Values = {}}
            table.insert(Groups, index[group])
        end
        for _, Entry in ipairs(List) do
            local Group = index[groupOf(Entry)]
            if Group then table.insert(Group.Values, Entry.label) end
            if SETTINGS[Entry.key] then table.insert(Chosen, Entry.label) end
        end
        return Section:AddDropdown({Id = id, Title = title, Groups = Groups, Default = Chosen, Multi = true})
    end

    alertDropdown(TwistedAlerts, "dw_alert_twisteds", "Alert Twisteds", ALERT_MONSTERS, {"Common", "Uncommon", "Rare", "Main Character", "Lethal"}, function(Entry)
        return Entry.rarity
    end, {["Main Character"] = "Main Characters"})

    local ItemAlerts = AlertsTab:AddSection("Item Alerts", "Right")
    toggle(ItemAlerts, "dw_item_alert_tracers", "Use additional tracers", "itemAlertTracers")
    picker(ItemAlerts, "dw_item_alert_color", "Alert Color", "ItemAlert")
    alertDropdown(ItemAlerts, "dw_alert_items", "Alert Items", ALERT_ITEMS, ITEM_USES, function(Entry)
        return Entry.use
    end)

    local webhookFolder = "DW/Webhooks"
    local webhookDefaults = {
        summary = {enabled = true, intervalMinutes = 20, includeIchor = true, includeResearch = false, includeItems = false, includeTwisteds = false, includeMastery = false},
        runEnded = {enabled = true, mentionOnDeath = false},
        connection = {onReconnect = true, onLost = true},
        events = {onHit = false, onNewFloor = false},
    }
    local Webhooks = {}

    local function stripComments(text)
        local out = {}
        local index, length = 1, #text
        local quoted = false
        while index <= length do
            local character = text:sub(index, index)
            if quoted then
                out[#out + 1] = character
                if character == "\\" then
                    out[#out + 1] = text:sub(index + 1, index + 1)
                    index += 1
                elseif character == '"' then
                    quoted = false
                end
            elseif character == '"' then
                quoted = true
                out[#out + 1] = character
            elseif text:sub(index, index + 1) == "//" then
                while index <= length and text:sub(index, index) ~= "\n" do index += 1 end
                index -= 1
            else
                out[#out + 1] = character
            end
            index += 1
        end
        return table.concat(out)
    end

    local function normalize(options)
        options = type(options) == "table" and options or {}
        local Result = {}
        for group, Defaults in pairs(webhookDefaults) do
            local Given = type(options[group]) == "table" and options[group] or {}
            Result[group] = {}
            for key, default in pairs(Defaults) do
                local value = Given[key]
                if type(value) ~= type(default) then value = default end
                Result[group][key] = value
            end
        end
        Result.summary.intervalMinutes = math.clamp(math.floor(Result.summary.intervalMinutes + 0.5), 5, 60)
        return Result
    end

    local function quote(text)
        return '"' .. tostring(text):gsub('[\\"]', "\\%0") .. '"'
    end

    local function encodeWebhook(link, mention, Hook)
        local function flag(value) return value and "true" or "false" end
        local Summary, RunEnded, Connection, Events = Hook.summary, Hook.runEnded, Hook.connection, Hook.events
        return table.concat({
            "{",
            '\t"webhookLink": ' .. quote(link) .. ",",
            '\t"mentionUserId": ' .. quote(mention) .. ",",
            '\t"options": {',
            '\t\t"summary": {',
            '\t\t\t"enabled": ' .. flag(Summary.enabled) .. ",",
            '\t\t\t"intervalMinutes": ' .. Summary.intervalMinutes .. ",",
            '\t\t\t"includeIchor": ' .. flag(Summary.includeIchor) .. ",",
            '\t\t\t"includeResearch": ' .. flag(Summary.includeResearch) .. ",",
            '\t\t\t"includeItems": ' .. flag(Summary.includeItems) .. ",",
            '\t\t\t"includeTwisteds": ' .. flag(Summary.includeTwisteds) .. ",",
            '\t\t\t"includeMastery": ' .. flag(Summary.includeMastery),
            "\t\t},",
            '\t\t"runEnded": {',
            '\t\t\t"enabled": ' .. flag(RunEnded.enabled) .. ",",
            '\t\t\t"mentionOnDeath": ' .. flag(RunEnded.mentionOnDeath),
            "\t\t},",
            '\t\t"connection": {',
            '\t\t\t"onReconnect": ' .. flag(Connection.onReconnect) .. ",",
            '\t\t\t"onLost": ' .. flag(Connection.onLost),
            "\t\t},",
            '\t\t"events": {',
            '\t\t\t"onHit": ' .. flag(Events.onHit) .. ",",
            '\t\t\t"onNewFloor": ' .. flag(Events.onNewFloor),
            "\t\t}",
            "\t}",
            "}",
            "",
        }, "\n")
    end

    local function readWebhook(name)
        local ok, content = pcall(readfile, webhookFolder .. "/" .. name .. ".json")
        if not ok or type(content) ~= "string" then return nil, "can't read file" end
        local decoded, Data = pcall(function()
            return HttpService:JSONDecode(stripComments(content))
        end)
        if not decoded or type(Data) ~= "table" then return nil, "invalid JSON" end
        local link = type(Data.webhookLink) == "string" and Data.webhookLink:match("^%s*(https://[%w%.]*discord[%w]*%.com/api/webhooks/%d+/[%w_%-]+)%s*$")
        if not link then return nil, "link not filled in" end
        local Given = type(Data.options) == "table" and Data.options or {}
        local mention = tostring(Data.mentionUserId or Given.mentionUserId or ""):match("%d+") or ""
        return {Name = name, Link = link, Mention = mention, Options = normalize(Given)}
    end

    local function saveWebhook(Hook)
        return pcall(writefile, webhookFolder .. "/" .. Hook.Name .. ".json", encodeWebhook(Hook.Link, Hook.Mention, Hook.Options))
    end

    local function scanWebhooks()
        Webhooks = {}
        UI.folder(webhookFolder)
        local ok, Files = pcall(listfiles, webhookFolder)
        local found = {}
        for _, path in ipairs(ok and Files or {}) do
            local name = tostring(path):match("([^/\\]+)%.json$")
            if name then found[#found + 1] = name end
        end
        if #found == 0 then
            pcall(writefile, webhookFolder .. "/Example.json", encodeWebhook("", "", normalize({})))
            found = {"Example"}
        end
        table.sort(found)
        local names, problems = {}, {}
        for _, name in ipairs(found) do
            local Hook, problem = readWebhook(name)
            if Hook then
                Webhooks[name] = Hook
                names[#names + 1] = name
            elseif not (name == "Example" and problem == "link not filled in") then
                problems[#problems + 1] = name .. " (" .. problem .. ")"
            end
        end
        return names, problems
    end

    local function postWebhook(Hook, message)
        local body = type(message) == "table" and message or {content = message}
        body.username = "VantaH"
        local json = HttpService:JSONEncode(body):gsub('"color":(%d+)%.0', '"color":%1')
        return pcall(httppost, Hook.Link, json, "application/json")
    end

    REPORT.webhooks = function()
        return Webhooks
    end
    REPORT.post = postWebhook

    local Guide = WebhookTab:AddSection("READ ME", "Full")
    Guide:AddParagraph({Content = table.concat({
        "Your webhooks are located at \"C:\\matcha\\workspace\\DW\\Webhooks\".",
        "",
        "Duplicate the \"Example.json\" file and rename it to something convenient. Open it and paste your webhook URL into \"webhookLink\".",
        "Don't forget to save the file and press \"Refresh\" when you're done. (You can add more than one file.)",
    }, "\n")})

    local Summary = WebhookTab:AddSection("Summary", "Left")
    local Hooks = WebhookTab:AddSection("Webhooks", "Right")
    toggle(Hooks, "dw_webhooks_enabled", "Enable Webhook", "webhooksEnabled")
    local HookPick = Hooks:AddDropdown({Id = "webhook_pick", Title = "Webhook", Values = {}})
    local HookStatus = Hooks:AddLabel("Scanning DW\\Webhooks...")
    local Notifications = WebhookTab:AddSection("Notifications", "Left")

    local Current
    local loading = false
    local saveAt
    local Controls = {}

    local function bind(Element, group, key)
        Controls[#Controls + 1] = {Element = Element, Group = group, Key = key}
        Element:OnChanged(function(value)
            if loading then return end
            if not Current then HookStatus:SetText("Pick a webhook first") return end
            if key then
                Current.Options[group][key] = value
            elseif group == "mentionUserId" then
                Current.Mention = tostring(value):match("%d+") or ""
            end
            saveAt = tick() + 0.5
        end)
        return Element
    end

    bind(Summary:AddToggle({Title = "Enable Summary", Default = true}), "summary", "enabled")
    bind(Summary:AddSlider({Title = "Send a Summary", Min = 5, Max = 60, Default = 20, Suffix = " min"}), "summary", "intervalMinutes")
    bind(Summary:AddToggle({Title = "Include Ichor", Default = true}), "summary", "includeIchor")
    bind(Summary:AddToggle({Title = "Include New Research", Default = false}), "summary", "includeResearch")
    bind(Summary:AddToggle({Title = "Include Mastery", Default = false}), "summary", "includeMastery")
    bind(Summary:AddToggle({Title = "Include Inventory Items", Default = false}), "summary", "includeItems")
    bind(Summary:AddToggle({Title = "Include Twisteds (Current Floor)", Default = false}), "summary", "includeTwisteds")
    Summary:AddLabel("Run info (floor, machines, time) is always included.")

    bind(Notifications:AddToggle({Title = "Enable Run Ended Notifier", Default = true}), "runEnded", "enabled")
    bind(Notifications:AddToggle({Title = "Mention User If Died", Default = false}), "runEnded", "mentionOnDeath")
    bind(Notifications:AddTextbox({Title = "User ID (for mentions)", Placeholder = "Your Discord user ID", Numeric = true, MaxLength = 20}), "mentionUserId")
    bind(Notifications:AddToggle({Title = "Send Upon Reconnection", Default = true}), "connection", "onReconnect")
    bind(Notifications:AddToggle({Title = "Send If Connection Lost", Default = true}), "connection", "onLost")
    bind(Notifications:AddToggle({Title = "Send When Hit", Default = false}), "events", "onHit")
    bind(Notifications:AddToggle({Title = "Send Upon New Floor", Default = false}), "events", "onNewFloor")

    local function loadControls()
        Current = Webhooks[HookPick.Value or ""]
        local Given = Current and Current.Options or normalize({})
        loading = true
        for _, Control in ipairs(Controls) do
            local value = Current and Current.Mention or ""
            if Control.Key then value = Given[Control.Group][Control.Key] end
            Control.Element:Set(value)
        end
        loading = false
    end
    HookPick:OnChanged(loadControls)

    local function refreshWebhooks()
        local names, problems = scanWebhooks()
        HookPick:SetValues(names)
        if not Webhooks[HookPick.Value or ""] then HookPick:Set(names[1]) end
        local text = #names == 0 and "No usable webhooks in DW\\Webhooks" or (#names .. " webhook" .. (#names == 1 and "" or "s") .. " ready")
        if #problems > 0 then text ..= " | " .. table.concat(problems, ", ") end
        HookStatus:SetText(text)
        loadControls()
    end

    Hooks:AddButton({Title = "Refresh", Callback = refreshWebhooks})
    Hooks:AddButton({Title = "Send Test", Callback = function()
        if not Current then HookStatus:SetText("Pick a webhook first") return end
        local ok, err = postWebhook(Current, "DW - Test message")
        HookStatus:SetText(ok and ("Test sent to " .. Current.Name) or ("Send failed: " .. tostring(err)))
    end})
    Hooks:AddButton({Title = "Send Summary Now", Callback = function()
        if not Current then HookStatus:SetText("Pick a webhook first") return end
        local built, body = pcall(REPORT.summary, Current.Options)
        if not built then HookStatus:SetText("Summary failed: " .. tostring(body)) return end
        local ok, err = postWebhook(Current, body)
        HookStatus:SetText(ok and ("Summary sent to " .. Current.Name) or ("Send failed: " .. tostring(err)))
    end})
    refreshWebhooks()

    task.spawn(function()
        while not VantaUI.Unloaded do
            if saveAt and tick() >= saveAt and Current then
                saveAt = nil
                local ok = saveWebhook(Current)
                HookStatus:SetText(ok and ("Saved " .. Current.Name .. ".json") or ("Could not save " .. Current.Name .. ".json"))
            end
            task.wait(0.2)
        end
    end)

    local configFolder = "DW/Configs"
    local skipped = {[FARM.TOGGLE_ID] = true, webhook_pick = true, dw_config_name = true, dw_config_pick = true}

    local Config = SettingsTab:AddSection("Config", "Left")
    local ConfigName = Config:AddTextbox({Id = "dw_config_name", Title = "Config Name", Placeholder = "my config", MaxLength = 32})
    local ConfigPick = Config:AddDropdown({Id = "dw_config_pick", Title = "Saved Configs", Values = {}})
    local ConfigStatus = Config:AddLabel("Settings also save automatically.")

    local function listConfigs()
        UI.folder(configFolder)
        local ok, Files = pcall(listfiles, configFolder)
        local names = {}
        for _, path in ipairs(ok and Files or {}) do
            local name = tostring(path):match("([^/\\]+)%.json$")
            if name then names[#names + 1] = name end
        end
        table.sort(names)
        ConfigPick:SetValues(names)
        return names
    end

    local function saveNamed()
        local name = tostring(ConfigName.Value or ""):gsub("[^%w%s%-_]", ""):match("^%s*(.-)%s*$")
        if name == "" then ConfigStatus:SetText("Type a config name first") return end
        local Data = {menuKey = Window.MenuKey}
        for id, Option in pairs(Options) do
            if not skipped[id] and id:sub(1, 3) == "dw_" then
                local value = Option.Value
                if Option.Kind == "Keybind" then
                    Data[id] = {Key = Option.Key}
                elseif Option.Kind == "Colorpicker" then
                    Data[id] = {R = value.R, G = value.G, B = value.B}
                elseif Option.Reorder then
                    Data[id] = Option:Copy()
                elseif Option.Multi then
                    local Chosen = {}
                    for _, item in ipairs(Option.Values) do
                        if value[item] then table.insert(Chosen, item) end
                    end
                    Data[id] = Chosen
                elseif type(value) == "boolean" or type(value) == "number" or type(value) == "string" then
                    Data[id] = value
                end
            end
        end
        listConfigs()
        local ok = pcall(writefile, configFolder .. "/" .. name .. ".json", HttpService:JSONEncode(Data))
        listConfigs()
        if ok then ConfigPick:Set(name) end
        ConfigStatus:SetText(ok and ("Saved " .. name) or ("Could not save " .. name))
    end

    local function loadNamed()
        local name = ConfigPick.Value
        if not name or name == "" then ConfigStatus:SetText("Pick a saved config first") return end
        local ok, Data = pcall(function()
            return HttpService:JSONDecode(readfile(configFolder .. "/" .. name .. ".json"))
        end)
        if not (ok and type(Data) == "table") then ConfigStatus:SetText("Could not read " .. name) return end
        for id, value in pairs(Data) do
            local Option = Options[id]
            if Option and not skipped[id] then
                if Option.Kind == "Keybind" then
                    if type(value) == "table" and type(value.Key) == "number" then Option:Bind(value.Key) end
                elseif Option.Kind == "Colorpicker" then
                    if type(value) == "table" and type(value.R) == "number" and type(value.G) == "number" and type(value.B) == "number" then
                        Option:Set(Color3.new(value.R, value.G, value.B))
                    end
                elseif type(value) == type(Option.Value) then
                    Option:Set(value)
                end
            end
        end
        if type(Data.menuKey) == "number" then
            Window.MenuKey = Data.menuKey
            Window:Refresh()
        end
        ConfigStatus:SetText("Loaded " .. name)
    end

    Config:AddButton({Title = "Save Config", Callback = saveNamed})
    Config:AddButton({Title = "Load Config", Callback = loadNamed})
    Config:AddButton({Title = "Refresh List", Callback = function()
        local names = listConfigs()
        ConfigStatus:SetText(#names .. " saved config" .. (#names == 1 and "" or "s"))
    end})
    Config:AddButton({Title = "Delete Config", Callback = function()
        local name = ConfigPick.Value
        if not name or name == "" then ConfigStatus:SetText("Pick a saved config first") return end
        local ok = pcall(delfile, configFolder .. "/" .. name .. ".json")
        listConfigs()
        if ok then ConfigPick:Set(nil) end
        ConfigStatus:SetText(ok and ("Deleted " .. name) or ("Could not delete " .. name))
    end})
    listConfigs()

    local Menu = SettingsTab:AddSection("Menu", "Right")
    Menu:AddButton({Title = "Unload Script", Callback = function()
        if _G.DW_CLEANUP then
            local cleanup = _G.DW_CLEANUP
            _G.DW_CLEANUP = nil
            pcall(cleanup)
        end
    end})

    local Debug = SettingsTab:AddSection("Debug", "Right")
    toggle(Debug, "dw_debug_log", "Debug Log", "debugLog")
    Debug:AddButton({Title = "Hybrid back on (after crash recovery)", Callback = function() FARM.recoverHybridOn() end})
    local Trace = toggle(Debug, "dw_trace_loading", "Trace Loading", "traceLoading")
    Trace:OnChanged(function(value)
        Trace.Title = value and "Trace Loading (disables in 3 mins)" or "Trace Loading"
        VantaUI.Dirty = true
    end)
end

FARM.Debug.Enabled = FARM.Debug.Forced or SETTINGS.debugLog == true
FARM.Crumb = {File = "DW/LastStep.txt", Length = 45, RoomLength = 25, TravelLength = 20, Trim = 100, Frames = 0, Limit = 180, Until = 0, On = false}
FARM.Recover = {File = "DW/FarmAlive.txt", BlockFile = "DW/HybridBlock.txt", SameWithin = 10, Start = nil, Log = "DW/CrashRecovery.txt", CrashSteps = "DW/LastStep.crash.txt", Beat = 1, BeatAt = 0, MaxAge = 900, VmGap = 15, MatchaFile = "DW/Watchdog/matcha.txt", MatchaEvery = 2, MatchaAt = 0, Hold = 3, HoldUntil = 0, CrumbFor = 90, CrumbUntil = 0, Pending = false, Alive = false}
pcall(FARM.recoverCheck)
FARM.Logs = {File = "DW/LogServer.txt", Keep = 5, Rotate = {"DW/FarmDebug.txt", "DW/LastStep.txt", "DW/FreezeDump.txt"}}
pcall(FARM.logRotate)
FARM.LoadedAt = os.clock()
FARM.Job = game.JobId
pcall(WATCH.guardStart)
if SETTINGS.traceLoading then
    FARM.Trace = {File = "DW/LoadTrace.txt", Start = os.clock(), Length = 45, Detail = 3, Gap = 0.3, Frames = 0, Freezes = 0, Sections = {}}
    UI.folder(CONFIG_FOLDER)
    pcall(writefile, FARM.Trace.File, os.date("%Y-%m-%d %H:%M:%S") .. " script started, place " .. PLACE_MODE .. ", FireProximityPrompt " .. tostring(FireProximityPrompt ~= nil) .. "\n")
end
FARM.trace("building the menu")
buildMenu()
FARM.trace("menu built, starting the session report")
REPORT.start()
FARM.trace("session report started")
GOLDEN.NextScan = tick() + 8
STAMINA.NextScan = GOLDEN.NextScan

SETTINGS.aggressiveAutoFarm = false
FARM.forceOffUntil = tick() + FARM.FORCE_OFF_WINDOW
FARM.resumePending = WDOG.consumeResume(FARM.consumeResume())
pcall(UI.SetValue, FARM.TOGGLE_ID, false)

ABILITY.startIconCache()
FARM.trace("load finished, waiting for the first frame")

local renderConnection

function FARM.serverLeft(reason, message)
    FARM.Gone = true
    pcall(FARM.trace, reason .. ", stopping the script", true)
    FARM.debugNote(reason .. ", stopping the script")
    pcall(function() renderConnection:Disconnect() end)
    _G.DW_CLEANUP = nil
    KEYS.releaseAll()
    pcall(mouse2release)
    if SQUIRM.warnDrawing then pcall(function() SQUIRM.warnDrawing:Remove() end) end
    pcall(WDOG.removeCountdown)
    for _, entry in pairs(ABILITY.entries) do pcall(ABILITY.removeCard, entry) end
    pcall(PLAYERS.cleanup)
    for _, line in ipairs(FARM.banner and FARM.banner.lines or {}) do
        pcall(function() line.drawing:Remove() end)
    end
    for key, visual in pairs(tracked) do
        pcall(removeVisual, visual)
        tracked[key] = nil
    end
    if FARM.Recover.Alive then
        FARM.Recover.Alive = false
        pcall(writefile, FARM.Recover.File, "")
    end
    pcall(function() VantaUI:Unload() end)

    if type(notify) == "function" then pcall(notify, "Dandy's World", "Unloaded", 6) end
end

FARM.IDLE = {Every = 30, At = 0, Window = 1320, Slack = 15, ScanFrom = 0x1000, ScanTo = 0x1800, Noted = nil, Wrote = 0}

function FARM.idleNote(text)
    local I = FARM.IDLE
    if I.Noted == text then return end
    I.Noted = text
    FARM.debugNote("anti-idle: " .. text)
end

function FARM.idleFind(address, clock)
    local I = FARM.IDLE
    for offset = I.ScanFrom, I.ScanTo, 8 do
        if GOLDEN.idleFits(address, offset, clock) then return offset end
    end
end

function FARM.antiIdle(now)
    local I = FARM.IDLE
    if not SETTINGS.antiIdle or now < I.At then return end
    I.At = now + I.Every
    if not VantaUI.MemoryAccess() then return FARM.idleNote("memory access is off, not running") end
    pcall(function()
        local address = LocalPlayer and tonumber(tostring(LocalPlayer.Address))
        local engine = RENDER.engine()
        if not address or not engine then return FARM.idleNote("no player or engine address yet") end
        local clock = memory_read("double", engine + WATCH.ClockOffset)
        local field = address + GOLDEN.Offsets.IdleInput
        local last = memory_read("double", field)
        if type(clock) ~= "number" or type(last) ~= "number" or clock ~= clock or last ~= last or clock <= 0 or clock > 1e7 then return FARM.idleNote("engine clock or last input unreadable, not writing") end
        if last > clock + I.Slack or last < clock - I.Window then
            local found = FARM.idleFind(address, clock)
            if not found then return FARM.idleNote(string.format("last input %.1f at +0x%X does not fit the engine clock %.1f and no other spot fits, not writing", last, GOLDEN.Offsets.IdleInput, clock)) end
            FARM.debugNote(string.format("anti-idle: last input moved +0x%X -> +0x%X after an update, saved", GOLDEN.Offsets.IdleInput, found))
            GOLDEN.Offsets.IdleInput = found
            GOLDEN.saveMap(false, true)
            field = address + found
            last = memory_read("double", field)
        end
        if clock - last < I.Every then return end
        memory_write("double", field, clock)
        I.Wrote = I.Wrote + 1
        FARM.idleNote(string.format("on, last input was %.0f s ago, reset to the engine clock %.1f", clock - last, clock))
    end)
end

function FARM.guardStop()
    if FARM.Gone then return true end
    local away = WATCH.guardCheck()
    if not away then return false end
    FARM.serverLeft("teleport seen (" .. away .. ")", "Teleport seen, the script stopped itself so Matcha does not freeze.")

    return true
end

renderConnection = RunService.RenderStepped:Connect(function(deltaTime)
    if FARM.guardStop() then return end
    if game.JobId ~= FARM.Job then
        FARM.serverLeft("server changed under the running script", "The server changed, so the script stopped. Run it again.")
        return
    end
    local Profile = FARM.Debug
    local frameStart = os.clock()
    WATCH.note("frame start")
    WATCH.check(frameStart)
    if Profile.FrameEnd and frameStart - Profile.FrameEnd > Profile.Gap then
        FARM.debugNote(string.format("FREEZE %.0f ms between frames", (frameStart - Profile.FrameEnd) * 1000))
        FARM.RUN.MemoryOffUntil = math.max(FARM.RUN.MemoryOffUntil or 0, tick() + FARM.RUN.StallMemoryOff)
        FARM.RUN.BodyCheckAt = 0
    end
    local Sections = Profile.Enabled and {} or nil
    local Trace = FARM.Trace
    local mark = frameStart
    if Trace then
        Trace.Frames = Trace.Frames + 1
        if Trace.FrameEnd and frameStart - Trace.FrameEnd > Trace.Gap then FARM.trace(string.format("frame %d: %.0f ms passed outside the script", Trace.Frames, (frameStart - Trace.FrameEnd) * 1000)) end
    end
    local Crumb = FARM.Crumb
    if SETTINGS.traceLoading then
        Crumb.Since = Crumb.Since or frameStart
        if frameStart - Crumb.Since > Crumb.Limit then
            FARM.trace("Trace Loading switched itself off after 3 minutes", true)
            SETTINGS.traceLoading = false
            FARM.TraceLate = nil
            pcall(UI.SetValue, "dw_trace_loading", false)
        end
    else
        Crumb.Since = nil
    end
    if SETTINGS.traceLoading or frameStart < FARM.Recover.CrumbUntil then
        if Crumb.Job ~= game.JobId then
            if Crumb.Job then FARM.trace("teleport detected: the server changed while this script kept running (place id " .. tostring(game.PlaceId) .. ", loaded as " .. PLACE_MODE .. ")", true) end
            Crumb.Until = Crumb.Job and frameStart + Crumb.Length or 0
            Crumb.Job = game.JobId
        end
        if Crumb.Map ~= FARM.RUN.CoverMap then
            Crumb.Map = FARM.RUN.CoverMap
            Crumb.Until = math.max(Crumb.Until, frameStart + Crumb.RoomLength)
        end
        Crumb.On = frameStart < Crumb.Until or PLACE_MODE ~= "main" or FARM.RUN.dead == true or FARM.RUN.phase == "idle" or not FARM.running(tick())
        if Crumb.On then
            if UI.Frame % 300 == 0 then pcall(writefile, Crumb.File, "") end
            pcall(appendfile, Crumb.File, "frame " .. UI.Frame .. " started\n")
        end
    else
        if Crumb.FloorMap ~= FARM.RUN.CoverMap then
            Crumb.FloorMap = FARM.RUN.CoverMap
            Crumb.FloorUntil = frameStart + Crumb.RoomLength
        end
        Crumb.On = (Crumb.TravelUntil ~= nil and frameStart < Crumb.TravelUntil) or FARM.RUN.phase == "waitFloor" or frameStart < (Crumb.FloorUntil or 0)
        if Crumb.On then
            Crumb.Frames = Crumb.Frames + 1
            if Crumb.Frames % Crumb.Trim == 0 then pcall(writefile, Crumb.File, os.date("%H:%M:%S") .. " step log trimmed at frame " .. UI.Frame .. "\n") end
            pcall(appendfile, Crumb.File, "frame " .. UI.Frame .. " started\n")
        end
        if Profile.Enabled and Crumb.Map ~= FARM.RUN.CoverMap then
            Crumb.Map = FARM.RUN.CoverMap
            Crumb.Arm = true
        end
    end
    local function section(name)
        if Crumb.On then pcall(appendfile, Crumb.File, "frame " .. UI.Frame .. " finished " .. name .. "\n") end
        if not Sections and not Trace then return end
        local now = os.clock()
        local spent = now - mark
        if Sections and spent > Profile.Section then table.insert(Sections, string.format("%s %.0f ms", name, spent * 1000)) end
        if Trace then
            local Entry = Trace.Sections[name]
            if not Entry then
                Entry = {Total = 0, Worst = 0}
                Trace.Sections[name] = Entry
            end
            Entry.Total, Entry.Worst = Entry.Total + spent, math.max(Entry.Worst, spent)
            if Trace.Frames <= Trace.Detail then
                FARM.trace(string.format("frame %d: %s done in %.0f ms", Trace.Frames, name, spent * 1000))
            elseif spent > Trace.Gap then
                Trace.Freezes = Trace.Freezes + 1
                FARM.trace(string.format("frame %d: FREEZE %.0f ms in %s", Trace.Frames, spent * 1000, name))
            end
        end
        mark = now
    end

    UI.Frame = UI.Frame + 1
    FARM.crumb("keys")
    KEYS.update(tick())
    lastUiRefresh = lastUiRefresh + deltaTime
    if lastUiRefresh >= UI_REFRESH_INTERVAL then
        lastUiRefresh = 0
        FARM.crumb("settings refresh")
        refreshSettingsFromUi()
        FARM.crumb("unsafe warning")
        FARM.updateUnsafeWarning()
        FARM.crumb("mastery")
        FARM.MASTERY.update()
        FARM.MASTERY.runUpdate()
    end
    section("ui/mastery")

    if FARM.guardStop() then return end
    local quiet = WATCH.quiet()
    local espQuiet = quiet == "elevator"
    lastScan = lastScan + deltaTime
    if lastScan >= SETTINGS.scanInterval and not espQuiet then
        lastScan = 0
        scanVisuals()
    end
    section("scanVisuals")

    if not quiet and not doAutoSquirmEscape() then
        doAutoSkillCheck()
    end
    section("skillcheck/squirm")

    if FARM.guardStop() then return end
    local drawing = robloxFocused() and not espQuiet
    if drawing then
        drawAll(deltaTime)
    elseif not UI.DrawHidden then
        for _, visual in pairs(tracked) do hideVisual(visual) end
        for _, entry in pairs(PLAYERS.entries) do PLAYERS.hide(entry) end
    end
    UI.DrawHidden = not drawing
    section("drawAll")
    if not espQuiet then ABILITY.update() end
    section("ability")
    FARM.crumb("squirm warning")
    if not quiet then SQUIRM.updateWarning() end
    FARM.crumb("players")
    if drawing then PLAYERS.update(tick()) end
    section("players")
    if FARM.guardStop() then return end
    FARM.crumb("farm update")
    FARM.update(tick())
    section("farm")
    if FARM.guardStop() then return end
    FARM.crumb("toon")
    if not quiet then TOON.update(tick()) end
    FARM.crumb("hybrid")
    HYBRID.update(tick())
    FARM.crumb("report")
    pcall(FARM.hitWatch, tick())
    REPORT.update(tick())
    FARM.crumb("watchdog")
    WDOG.update(tick())
    FARM.crumb("anti idle")
    if quiet ~= "elevator" then FARM.antiIdle(tick()) end
    section("toon/report")
    FARM.crumb("render")
    RENDER.update(tick())
    if FARM.guardStop() then return end
    if not quiet then
        FARM.crumb("golden prepare")
        GOLDEN.prepare(tick())
        FARM.crumb("golden update")
        GOLDEN.update(tick())
        FARM.crumb("stamina update")
        STAMINA.update(tick())
        FARM.crumb("experiment update")
        pcall(FARM.experimentUpdate, tick())
    end
    FARM.crumb("setup first")
    FARM.setupFirst(tick())
    section("render/golden")

    Profile.FrameEnd = os.clock()
    if Trace then
        Trace.FrameEnd = Profile.FrameEnd
        if Profile.FrameEnd - Trace.Start > Trace.Length then FARM.traceEnd() end
    end
    if Sections and #Sections > 0 then FARM.debugNote("SLOW SECTIONS " .. table.concat(Sections, ", ")) end
end)

_G.DW_CLEANUP = function()
    if renderConnection then
        pcall(function()
            renderConnection:Disconnect()
        end)
        renderConnection = nil
    end

    KEYS.releaseAll()
    pcall(mouse2release)

    if SQUIRM.warnDrawing then
        pcall(function()
            SQUIRM.warnDrawing:Remove()
        end)
        SQUIRM.warnDrawing = nil
    end

    for key, entry in pairs(ABILITY.entries) do
        ABILITY.removeCard(entry)
        ABILITY.entries[key] = nil
    end

    ABILITY.removePrompt()
    pcall(WDOG.removeCountdown)
    pcall(function()
        writefile(WDOG.Status, table.concat({tostring(UI.clock()), PLACE_MODE, game.JobId, "0"}, "|"))
    end)
    GOLDEN.closeRemapDialog()
    PLAYERS.cleanup()
    FARM.cleanup()
    RENDER.cleanup()
    GOLDEN.Stopped = true
    GOLDEN.restore()
    SWIMMER.Patches, SWIMMER.Ready = {}, false
    STAMINA.remove()

    for key, visual in pairs(tracked) do
        pcall(removeVisual, visual)
        tracked[key] = nil
    end

    clearSkillCheckCache()

    pcall(function()
        VantaUI:Unload()
    end)
end

if FARM.Debug.Enabled then _G.DWT = {FARM = FARM, UI = UI, GOLDEN = GOLDEN, SWIMMER = SWIMMER} end
