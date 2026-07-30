local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local CoreGui          = game:GetService("CoreGui")
local ContentProvider  = game:GetService("ContentProvider")
local TextService       = game:GetService("TextService")
local Lighting          = game:GetService("Lighting")
local TeleportService   = game:GetService("TeleportService")
local HttpService       = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local Camera            = workspace.CurrentCamera

local STATIC_SITE_BASE = "https://preeminent-cupcake-ec781b.netlify.app/assets"
local STATIC_LOGO_URL = STATIC_SITE_BASE .. "/interface-logo.png"
local STATIC_INTRO_FRAME_BASE = STATIC_SITE_BASE .. "/intro/frame-"
local STATIC_INTRO_FRAME_COUNT = 24

-- Detect asset support before the interface creates or plays the intro.
local ExecutorSupport = {
	Http = false,
	FileWrite = type(writefile) == "function",
	FileRead = type(isfile) == "function",
	CustomAsset = type(getcustomasset) == "function",
	AnimatedAssets = false,
	AudioAssets = false,
}

local function resolveHttpRequest()
	if type(request) == "function" then
		return function(url)
			local response = request({ Url = url, Method = "GET" })
			if response and response.Success ~= false then return response.Body end
		end
	end
	if type(http_request) == "function" then
		return function(url)
			local response = http_request({ Url = url, Method = "GET" })
			if response and response.Success ~= false then return response.Body end
		end
	end
	if syn and type(syn.request) == "function" then
		return function(url)
			local response = syn.request({ Url = url, Method = "GET" })
			if response and response.Success ~= false then return response.Body end
		end
	end
	local hasHttpGet = pcall(function() return game.HttpGet end)
	if hasHttpGet then
		return function(url) return game:HttpGet(url) end
	end
	return nil
end

local HttpRequest = resolveHttpRequest()
ExecutorSupport.Http = HttpRequest ~= nil
ExecutorSupport.AnimatedAssets = ExecutorSupport.Http and ExecutorSupport.FileWrite and ExecutorSupport.CustomAsset
ExecutorSupport.AudioAssets = ExecutorSupport.AnimatedAssets
ExecutorSupport.AnimatedAssets = false
ExecutorSupport.AudioAssets = false

local function downloadCustomAsset(url, fileName)
	if not ExecutorSupport.AnimatedAssets or not HttpRequest then return nil end

	local body
	local downloaded = pcall(function() body = HttpRequest(url) end)
	if not downloaded or type(body) ~= "string" or #body == 0 then return nil end

	local wrote = pcall(function() writefile(fileName, body) end)
	if not wrote then return nil end

	local asset
	local converted = pcall(function() asset = getcustomasset(fileName) end)
	if not converted or type(asset) ~= "string" or asset == "" then return nil end
	return asset
end

-- Use the Roblox-hosted logo fallback. Avoid a synchronous custom-image
-- download during startup, which is especially expensive on Solara.
local StaticLogoAsset = nil
local StaticIntroFrames = {}
local LoadOverlay

local function getCachedCustomAsset(fileName)
	if not (isfile and getcustomasset) then return nil end
	local exists = false
	pcall(function() exists = isfile(fileName) end)
	if not exists then return nil end
	local asset
	pcall(function() asset = getcustomasset(fileName) end)
	return asset
end

local IntroAudioController = (function()
	local AUDIO_URL = STATIC_SITE_BASE .. "/interface-intro-audio.mp3"
	local AUDIO_FILE = "PrivateUI_IntroAudio.mp3"
	local audioAsset = getCachedCustomAsset(AUDIO_FILE)
	local preparing = false
	local played = false

	local function prepare()
		if not ExecutorSupport.AudioAssets then return end
		if audioAsset or preparing then return end
		preparing = true

		task.spawn(function()
			audioAsset = downloadCustomAsset(AUDIO_URL, AUDIO_FILE)
			preparing = false
		end)
	end

	local function playOnce()
		if not ExecutorSupport.AudioAssets then return end
		if played then return end
		played = true

		task.spawn(function()
			local deadline = os.clock() + 6
			while not audioAsset and preparing and os.clock() < deadline do
				task.wait(0.03)
			end

			if not audioAsset then return end
			if not LoadOverlay or not LoadOverlay.Parent then return end

			local sound = Instance.new("Sound")
			sound.Name = "PrivateUIIntroAudio"
			sound.SoundId = audioAsset
			sound.Volume = 1
			sound.Looped = false
			sound.Parent = game:GetService("SoundService")

			pcall(function()
				ContentProvider:PreloadAsync({ sound })
			end)

			if LoadOverlay and LoadOverlay.Parent then
				sound:Play()
			end

			sound.Ended:Connect(function()
				sound:Destroy()
			end)

			task.delay(20, function()
				if sound and sound.Parent then
					sound:Destroy()
				end
			end)
		end)
	end

	return {
		Prepare = prepare,
		PlayOnce = playOnce,
	}
end)()

-- Intro media is intentionally disabled in this unbranded build.
StaticIntroFrames[1] = nil

local function destroyIfExists(parent, name)
	pcall(function()
		local obj = parent:FindFirstChild(name)
		if obj then obj:Destroy() end
	end)
end

destroyIfExists(CoreGui, "PrivateUI_UI")
destroyIfExists(CoreGui, "PrivateUI_InterfaceLayer")
destroyIfExists(CoreGui, "PrivateUI_BootstrapLayer")
pcall(function() if gethui then destroyIfExists(gethui(), "PrivateUI_UI") end end)
pcall(function() if gethui then destroyIfExists(gethui(), "PrivateUI_InterfaceLayer") end end)
pcall(function() if gethui then destroyIfExists(gethui(), "PrivateUI_BootstrapLayer") end end)
pcall(function()
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if pg then
		destroyIfExists(pg, "PrivateUI_UI")
		destroyIfExists(pg, "PrivateUI_InterfaceLayer")
		destroyIfExists(pg, "PrivateUI_BootstrapLayer")
	end
end)
for _, child in ipairs(workspace:GetChildren()) do
	if string.find(child.Name, "^PrivateUI_Waypoint_") then child:Destroy() end
end

_G.PrivateUIState = {
	Sliders = {
		Prediction = 0.59,
		PredictionX = 0.59,
		PredictionY = 0.59,
		Smoothness = 1.00,
		AimDistance = 500,
		AimSensitivity = 0.4,
		FOVThickness = 1,
		FlySpeed   = 25.00,
		TweenTPSpeed = 110.00,
		FreeCamSpeed = 90.00,
		FOVRadius  = 150,
		CamFOV     = 70,
		RenderDistance = 3000,
		CrosshairRotationSpeed = 1,
		CrosshairLength = 18,
		CrosshairGap = 5,
		CrosshairThickness = 2,
		CrosshairSegments = 4,
		CrosshairOutlineThickness = 1.5,
		CrosshairDotRadius = 2,
		ESPFontSize = 13,
		OOFRadius = 234,
		OOFArrowSize = 7,
		WorldExposure = 0,
		WorldBrightness = 2,
		WorldClockTime = 12,
		WorldTimeSpeed = 0,
		WorldBlur = 0,
		WorldAmbience = 0.5,
		SunAngularSize = 11,
		MoonAngularSize = 11,
		WaypointTweenSpeed = 200,
		HitboxSize = 20,
		HoverRadius = 10,
		HoverSpeed = 5,
		MoveSpeedAmount = 16,
		JumpPower = 50,
		FloatHeight = 10,
		TimerMultiply = 1,
		RobloxFPS = 60,
		UITextSize = 12,
	},
	Toggles = {
		ESPMaster     = false,
		TeamCheck     = false,
		WallCheck     = false,
		AimbotEnabled = false,
		HealthCheck = false,
		StickyAim = false,
		SmoothnessEnabled = false,
		FOVFilled = false,
		FOVRainbow = false,
		FOVOutline = false,
		TeamBasedColor = false,
		TextGradient  = false,
		TextBackground = false,
		TextOutline   = false,
		Glow           = false,
		SelfESP        = false,
		EquippedItem   = false,
		HeadDot        = false,
		HeadDotGlow    = false,
		ProfilePicture = false,
		HealthBased    = true,
		HealthText     = false,
		ChamsFilled    = false,
		CrosshairEnabled = false,
		CrosshairFollowTarget = false,
		CrosshairOutline = true,
		CrosshairCenterDot = false,
		DisplayTeam = false,
		DamageReticles = false,
		Snaplines = false,
		OOFArrow = false,
		Radar = false,
		WorldAmbienceEnabled = false,
		WorldGlow = false,
		NoBlur = false,
		DisableScreenEffects = false,
		FullBright = false,
		VisualizeWaypoint = false,
		HitboxExtender = false,
		VisualizeHitbox = false,
		HitboxTeamCheck = false,
		HitboxHealthCheck = false,
		TargetHovering = false,
		HoverCircle = false,
		AntiFling = false,
		InfiniteJump = false,
		MoveSpeed = false,
		JumpBoost = false,
		Float = false,
		TimerManipulation = false,
		SetRobloxFPS = false,
		Watermark = true,
		UIArrayList = false,
		UIBlur = false,
		UIDarkBackground = true,
		UISnow = true,
		UIBackground = true,
		UIAccentLine = false,
		EjectBind = false,
		ClickTP       = false,
		TweenClickTP  = false,
		NameESP       = false,
		BoxESP        = false,
		BoxOutline    = false,
		Box3D         = false,
		FilledBox     = false,
		Tracers       = false,
		FriendESP     = false,
		Skeleton      = false,
		Outlines      = false,
		Distance      = false,
		NoFog         = false,
		DisableShadows = false,
		LowGFX        = false,
		Optimization  = false,
		Maxzoom       = false,
		Fly           = false,
		FreeCam       = false,
		Noclip        = false,
		FOVCircle     = false,
		LockIndicator = false,
		HealthBars    = false,
		CamFOV        = false,
		Priority      = false,
		PriorityList  = false,
		ShowTarget    = false,
	},
	Keybinds = {
		CamLockToggle = nil,
		FlyToggle     = nil,
		TweenClickTPToggle = nil,
		FreeCamToggle = nil,
		PriorityKey   = nil,
		HitboxKey = nil,
		HoverKey = nil,
		NoclipKey = nil,
		ClickTPKey = nil,
		SpeedKey = nil,
		TimerKey = nil,
		MenuKey = "Insert",
		EjectKey = nil,
	},
	AimPart = "HumanoidRootPart",
	AimType = "Camera",
	PredictionMode = "Simple",
	BoxType = "2D",
	ESPSizeType = "Bounding",
	NameType = "Display Name",
	HealthTextPos = "Above Name",
	ChamsMode = "Default",
	ChamsRendering = "Static",
	CrosshairStyle = "Spin",
	ESPFont = "Tahoma",
	RadarType = "2D",
	HitboxType = "Old",
	HoverMethod = "Closest To Mouse",
	SpeedMethod = "Velocity",
	FlyMethod = "Velocity",
	TimerMethod = "Steps",
	UIPreset = "Cappuccino",
	UIStyle = "Underline",
	TracerOrigin = "Bottom",
	FlySpeedMode = "fast",
	EspUpdateRate = "Med",
	Colors = {
		Text = Color3.fromRGB(255, 255, 255),
		Team = Color3.fromRGB(255, 255, 255),
		Enemy = Color3.fromRGB(255, 255, 255),
		Box = Color3.fromRGB(255, 255, 255),
		Health = Color3.fromRGB(255, 255, 255),
		Chams = Color3.fromRGB(255, 255, 255),
		Tracer = Color3.fromRGB(255, 255, 255),
		Crosshair = Color3.fromRGB(255, 255, 255),
		OOFArrow = Color3.fromRGB(255, 255, 255),
		Ambience = Color3.fromRGB(255, 255, 255),
		Hover = Color3.fromRGB(255, 255, 255),
		FOV = Color3.fromRGB(255, 255, 255),
		Accent = Color3.fromRGB(196, 174, 136),
	},
}

local State = _G.PrivateUIState
local priorityTargets = {}
local camLockedTarget = nil
local refreshPriorityList = function() end
local refreshArrayList = function() end

local SliderConfig = {
	Prediction = { Min = 0,   Max = 1,   Decimals = 2 },
	PredictionX = { Min = 0, Max = 1, Decimals = 2, Step = 0.01 },
	PredictionY = { Min = 0, Max = 1, Decimals = 2, Step = 0.01 },
	Smoothness = { Min = 1,   Max = 10,  Decimals = 2 },
	AimDistance = { Min = 100, Max = 20000, Decimals = 0, Step = 100 },
	AimSensitivity = { Min = 0.05, Max = 1, Decimals = 2, Step = 0.05 },
	FOVThickness = { Min = 1, Max = 8, Decimals = 0, Step = 1 },
	FlySpeed   = { Min = 1,   Max = 50,  Decimals = 2 },
	TweenTPSpeed = { Min = 5, Max = 150, Decimals = 0 },
	FreeCamSpeed = { Min = 5, Max = 300, Decimals = 0 },
	FOVRadius  = { Min = 50,  Max = 500, Decimals = 0 },
	CamFOV     = { Min = 50,  Max = 120, Decimals = 0 },
	RenderDistance = { Min = 100, Max = 5000, Decimals = 0 },
	CrosshairRotationSpeed = { Min = 1, Max = 10, Decimals = 2, Step = 0.25 },
	CrosshairLength = { Min = 5, Max = 40, Decimals = 0, Step = 1 },
	CrosshairGap = { Min = 1, Max = 20, Decimals = 0, Step = 1 },
	CrosshairThickness = { Min = 1, Max = 8, Decimals = 0, Step = 1 },
	CrosshairSegments = { Min = 2, Max = 8, Decimals = 0, Step = 1 },
	CrosshairOutlineThickness = { Min = 1, Max = 4, Decimals = 1, Step = 0.5 },
	CrosshairDotRadius = { Min = 1, Max = 8, Decimals = 0, Step = 1 },
	ESPFontSize = { Min = 8, Max = 24, Decimals = 0, Step = 1 },
	OOFRadius = { Min = 80, Max = 420, Decimals = 0, Step = 1 },
	OOFArrowSize = { Min = 4, Max = 14, Decimals = 1, Step = 0.2 },
	WorldExposure = { Min = -2, Max = 5, Decimals = 2, Step = 0.1 },
	WorldBrightness = { Min = 0, Max = 5, Decimals = 2, Step = 0.1 },
	WorldClockTime = { Min = 0, Max = 24, Decimals = 2, Step = 0.25 },
	WorldTimeSpeed = { Min = 0, Max = 4, Decimals = 2, Step = 0.1 },
	WorldBlur = { Min = 0, Max = 56, Decimals = 0, Step = 1 },
	WorldAmbience = { Min = 0, Max = 1, Decimals = 2, Step = 0.05 },
	SunAngularSize = { Min = 0, Max = 21, Decimals = 1, Step = 0.5 },
	MoonAngularSize = { Min = 0, Max = 21, Decimals = 1, Step = 0.5 },
	WaypointTweenSpeed = { Min = 10, Max = 500, Decimals = 0, Step = 5 },
	HitboxSize = { Min = 1, Max = 50, Decimals = 0, Step = 1 },
	HoverRadius = { Min = 1, Max = 50, Decimals = 2, Step = 0.5 },
	HoverSpeed = { Min = 1, Max = 100, Decimals = 0, Step = 1 },
	MoveSpeedAmount = { Min = 1, Max = 100, Decimals = 0, Step = 1 },
	JumpPower = { Min = 25, Max = 150, Decimals = 0, Step = 5 },
	FloatHeight = { Min = 1, Max = 30, Decimals = 0, Step = 1 },
	TimerMultiply = { Min = 1, Max = 100, Decimals = 0, Step = 1 },
	RobloxFPS = { Min = 30, Max = 240, Decimals = 0, Step = 5 },
	UITextSize = { Min = 10, Max = 18, Decimals = 0, Step = 1 },
}

local GuiParent = CoreGui
pcall(function() if gethui then GuiParent = gethui() end end)

_G.PrivateUIBootstrapRuntime = (function()
local bootstrapStartedAt = os.clock()
local BootstrapLayer = Instance.new("ScreenGui")
BootstrapLayer.Name = "PrivateUI_BootstrapLayer"
BootstrapLayer.ResetOnSpawn = false
BootstrapLayer.IgnoreGuiInset = true
BootstrapLayer.DisplayOrder = 2147483646
BootstrapLayer.ZIndexBehavior = Enum.ZIndexBehavior.Global
BootstrapLayer.Parent = GuiParent
pcall(function() BootstrapLayer.ScreenInsets = Enum.ScreenInsets.None end)
pcall(function() if syn and syn.protect_gui then syn.protect_gui(BootstrapLayer) end end)

local BootstrapDim = Instance.new("Frame")
BootstrapDim.Name = "DarkBackground"
BootstrapDim.Size = UDim2.fromScale(1, 1)
BootstrapDim.BackgroundColor3 = Color3.new(0, 0, 0)
BootstrapDim.BackgroundTransparency = 0.34
BootstrapDim.BorderSizePixel = 0
BootstrapDim.Visible = true
BootstrapDim.ZIndex = 1
BootstrapDim.Parent = BootstrapLayer

local BootstrapSnow = Instance.new("Frame")
BootstrapSnow.Name = "Snow"
BootstrapSnow.Size = UDim2.fromScale(1, 1)
BootstrapSnow.BackgroundTransparency = 1
BootstrapSnow.BorderSizePixel = 0
BootstrapSnow.ClipsDescendants = true
BootstrapSnow.Visible = true
BootstrapSnow.ZIndex = 2
BootstrapSnow.Parent = BootstrapLayer

local snowParticles = {}
local snowRandom = Random.new()
for index = 1, 40 do
	local flake = Instance.new("TextLabel")
	flake.Name = "Snowflake" .. index
	flake.AnchorPoint = Vector2.new(0.5, 0.5)
	flake.Position = UDim2.fromScale(snowRandom:NextNumber(), snowRandom:NextNumber())
	flake.Size = UDim2.fromOffset(24, 24)
	flake.BackgroundTransparency = 1
	flake.Text = index % 4 == 0 and "✦" or "●"
	flake.TextColor3 = Color3.fromRGB(232, 235, 245)
	flake.TextSize = snowRandom:NextInteger(11, 19)
	flake.TextTransparency = snowRandom:NextNumber(0.12, 0.48)
	flake.Font = Enum.Font.BuilderSans
	flake.ZIndex = 3
	flake.Parent = BootstrapSnow
	table.insert(snowParticles, {
		Object = flake,
		X = snowRandom:NextNumber(),
		Y = snowRandom:NextNumber(),
		Speed = snowRandom:NextNumber(0.032, 0.085),
		Drift = snowRandom:NextNumber(0.003, 0.014),
		Phase = snowRandom:NextNumber(0, math.pi * 2),
	})
end

local BootstrapLoading = Instance.new("CanvasGroup")
BootstrapLoading.Name = "LoadingGroup"
BootstrapLoading.AnchorPoint = Vector2.new(0.5, 0.5)
BootstrapLoading.Position = UDim2.fromScale(0.5, 0.5)
BootstrapLoading.Size = UDim2.fromOffset(150, 48)
BootstrapLoading.BackgroundTransparency = 1
BootstrapLoading.GroupTransparency = 0
BootstrapLoading.ZIndex = 5
BootstrapLoading.Parent = BootstrapLayer

local BootstrapSpinner = Instance.new("Frame")
BootstrapSpinner.AnchorPoint = Vector2.new(0.5, 0.5)
BootstrapSpinner.Position = UDim2.fromOffset(20, 24)
BootstrapSpinner.Size = UDim2.fromOffset(24, 24)
BootstrapSpinner.BackgroundTransparency = 1
BootstrapSpinner.ZIndex = 5
BootstrapSpinner.Parent = BootstrapLoading
for index = 1, 8 do
	local angle = math.rad((index - 1) * 45)
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromOffset(12 + math.cos(angle) * 9, 12 + math.sin(angle) * 9)
	dot.Size = UDim2.fromOffset(3, 3)
	dot.BackgroundColor3 = Color3.fromRGB(220, 220, 232)
	dot.BackgroundTransparency = (index - 1) * 0.09
	dot.BorderSizePixel = 0
	dot.ZIndex = 6
	dot.Parent = BootstrapSpinner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dot
end

local BootstrapLoadingText = Instance.new("TextLabel")
BootstrapLoadingText.Position = UDim2.fromOffset(42, 0)
BootstrapLoadingText.Size = UDim2.new(1, -42, 1, 0)
BootstrapLoadingText.BackgroundTransparency = 1
BootstrapLoadingText.Text = "Loading"
BootstrapLoadingText.TextColor3 = Color3.fromRGB(220, 219, 232)
BootstrapLoadingText.TextSize = 14
BootstrapLoadingText.Font = Enum.Font.BuilderSansMedium
BootstrapLoadingText.TextXAlignment = Enum.TextXAlignment.Left
BootstrapLoadingText.ZIndex = 6
BootstrapLoadingText.Parent = BootstrapLoading

local bootstrapAnimationConnection = RunService.RenderStepped:Connect(function(deltaTime)
	if not BootstrapLayer.Parent then return end
	if BootstrapSpinner.Parent then
		BootstrapSpinner.Rotation = (BootstrapSpinner.Rotation + (deltaTime * 210)) % 360
	end
	if BootstrapSnow.Visible then
		local elapsed = os.clock() - bootstrapStartedAt
		for _, particle in ipairs(snowParticles) do
			particle.Y += particle.Speed * deltaTime
			if particle.Y > 1.04 then
				particle.Y = -0.04
				particle.X = snowRandom:NextNumber()
			end
			local x = (particle.X + math.sin(elapsed + particle.Phase) * particle.Drift) % 1
			particle.Object.Position = UDim2.fromScale(x, particle.Y)
		end
	end
end)
return {
	StartedAt = bootstrapStartedAt,
	Layer = BootstrapLayer,
	Dim = BootstrapDim,
	Snow = BootstrapSnow,
	Loading = BootstrapLoading,
	Connection = bootstrapAnimationConnection,
}
end)()

local THEMES = {
	dark = {
		BG        = Color3.fromRGB(22,  22,  26),
		HEADER    = Color3.fromRGB(16,  16,  20),
		PANEL     = Color3.fromRGB(28,  28,  33),
		BODY      = Color3.fromRGB(24,  24,  29),
		BORDER    = Color3.fromRGB(55,  55,  65),
		HIGHLIGHT = Color3.fromRGB(40,  40,  48),
		TEXT      = Color3.fromRGB(210, 210, 215),
		SUBTEXT   = Color3.fromRGB(130, 130, 140),
		CHECKBOX  = Color3.fromRGB(36,  36,  44),
		CB_HOVER  = Color3.fromRGB(48,  48,  58),
		CB_BORDER = Color3.fromRGB(70,  70,  85),
		MARK      = Color3.fromRGB(130, 200, 255),
		TRACK     = Color3.fromRGB(40,  40,  50),
		FILL      = Color3.fromRGB(100, 170, 255),
		KNOB      = Color3.fromRGB(180, 220, 255),
		VAL       = Color3.fromRGB(100, 170, 255),
		SCROLL    = Color3.fromRGB(70,  70,  90),
		LOGO_ID      = "rbxthumb://type=Asset&id=128151636315425&w=420&h=420",
		TOGGLE_EMOJI = "🌙",
	},
	light = {
		BG        = Color3.fromRGB(240, 240, 245),
		HEADER    = Color3.fromRGB(225, 225, 232),
		PANEL     = Color3.fromRGB(250, 250, 255),
		BODY      = Color3.fromRGB(235, 235, 240),
		BORDER    = Color3.fromRGB(160, 160, 175),
		HIGHLIGHT = Color3.fromRGB(255, 255, 255),
		TEXT      = Color3.fromRGB(30,  30,  35),
		SUBTEXT   = Color3.fromRGB(100, 100, 110),
		CHECKBOX  = Color3.fromRGB(220, 220, 228),
		CB_HOVER  = Color3.fromRGB(200, 200, 210),
		CB_BORDER = Color3.fromRGB(130, 130, 150),
		MARK      = Color3.fromRGB(30,  100, 200),
		TRACK     = Color3.fromRGB(190, 190, 200),
		FILL      = Color3.fromRGB(60,  120, 210),
		KNOB      = Color3.fromRGB(20,  70,  160),
		VAL       = Color3.fromRGB(30,  100, 200),
		SCROLL    = Color3.fromRGB(150, 150, 170),
		LOGO_ID      = "rbxthumb://type=Asset&id=78932354278279&w=420&h=420",
		TOGGLE_EMOJI = "☀️",
	},
}

local currentThemeName = "dark"
local T = THEMES.dark

local themedObjects    = {}
local themedSliders    = {}
local themedKeybinds   = {}
local themedBranches   = {}
local themedToggles    = {}
local themedBranchLines = {}

local function registerThemed(obj, prop, role)
	table.insert(themedObjects, { obj = obj, prop = prop, role = role })
end

local function make(className, props)
	local obj = Instance.new(className)
	for k, v in pairs(props or {}) do obj[k] = v end
	return obj
end

local function tween(obj, t, props)
	TweenService:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function inputToKeyName(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		return input.KeyCode.Name
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		return "M1"
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		return "M2"
	elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
		return "M3"
	end
	return nil
end

local function shortKeyName(name)
	if not name or name == "" then return "..." end
	local aliases = {
		LeftControl = "LCT", RightControl = "RCT",
		LeftShift = "LSH", RightShift = "RSH",
		LeftAlt = "LAT", RightAlt = "RAT",
		Space = "SPC", Backspace = "BSP",
		CapsLock = "CAP", PageUp = "PGU", PageDown = "PGD",
		Insert = "INS", Delete = "DEL", Home = "HOM", End = "END",
	}
	if aliases[name] then return aliases[name] end
	if #name <= 3 then return string.upper(name) end
	local capitals = name:gsub("[^A-Z0-9]", "")
	if #capitals >= 2 then return string.sub(capitals, 1, 3) end
	return string.upper(string.sub(name, 1, 3))
end

local function formatValue(sliderName, value)
	local config   = SliderConfig[sliderName]
	local decimals = config and config.Decimals or 2
	return string.format("%." .. tostring(decimals) .. "f", value)
end

local function valueToAlpha(sliderName, value)
	local config = SliderConfig[sliderName]
	if not config then return math.clamp(value, 0, 1) end
	return math.clamp((value - config.Min) / (config.Max - config.Min), 0, 1)
end

local function alphaToValue(sliderName, alpha)
	local config = SliderConfig[sliderName]
	if not config then return math.clamp(alpha, 0, 1) end
	local value = config.Min + ((config.Max - config.Min) * alpha)
	return tonumber(formatValue(sliderName, value))
end

local function applyTheme(themeName)
	currentThemeName = themeName
	T = THEMES[themeName]

	for _, entry in ipairs(themedObjects) do
		pcall(function() entry.obj[entry.prop] = T[entry.role] end)
	end

	for _, sd in ipairs(themedSliders) do
		pcall(function()
			sd.track.BackgroundColor3 = T.TRACK
			sd.fill.BackgroundColor3  = T.FILL
			sd.knob.BackgroundColor3  = T.KNOB
			sd.valueLabel.TextColor3  = T.VAL
		end)
	end

	for _, kb in ipairs(themedKeybinds) do
		pcall(function()
			kb.BackgroundColor3 = T.CHECKBOX
			kb.BorderColor3     = T.CB_BORDER
			kb.TextColor3       = T.TEXT
		end)
	end

	for _, br in ipairs(themedBranches) do
		pcall(function()
			br.button.BackgroundColor3 = T.PANEL
			br.icon.TextColor3         = Color3.fromRGB(225, 225, 232)
			br.label.TextColor3        = T.TEXT
		end)
	end

	for _, ln in ipairs(themedBranchLines) do
		pcall(function() ln.BackgroundColor3 = T.BORDER end)
	end

	for _, tg in ipairs(themedToggles) do
		pcall(function()
			tg.track.BackgroundColor3 = State.Toggles[tg.stateName] and T.FILL or T.CHECKBOX
			tg.track.BorderColor3     = State.Toggles[tg.stateName] and T.FILL or T.CB_BORDER
			tg.knob.BackgroundColor3  = State.Toggles[tg.stateName] and T.KNOB or T.TEXT
		end)
		if tg.update then pcall(tg.update) end
	end
end

local ScreenGui = make("ScreenGui", {
	Name           = "PrivateUI_UI",
	Parent         = GuiParent,
	ResetOnSpawn   = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
pcall(function() if syn and syn.protect_gui then syn.protect_gui(ScreenGui) end end)

-- Larger legacy layout: the logical frame is taller and the UIScale below
-- enlarges every descendant (logo, text, controls, spacing, and strokes)
-- together instead of leaving tiny controls inside a large empty shell.
local MAIN_UI_SCALE = 1.12
local MAIN_W   = 400
local MAIN_H   = 313
local HEADER_H = 32
local BODY_PAD = 6
local PANEL_W  = MAIN_W - (BODY_PAD * 2)
local SIDE_W   = math.floor(PANEL_W / 2)
local SIDE_H   = MAIN_H - HEADER_H - 10
local ROW_H    = 18
local SLIDER_ROW_H = 28
local TOGGLE_W = 28
local TOGGLE_H = 14

local Main = make("Frame", {
	Name             = "Main",
	Parent           = ScreenGui,
	Size             = UDim2.fromOffset(MAIN_W, MAIN_H),
	AnchorPoint      = Vector2.new(0.5, 0.5),
	Position         = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = T.BG,
	BorderSizePixel  = 0,
	ClipsDescendants = false,
	Active           = true,
})
make("UIScale", {
	Parent = Main,
	Scale = MAIN_UI_SCALE,
})
registerThemed(Main, "BackgroundColor3", "BG")
make("UICorner", { Parent = Main, CornerRadius = UDim.new(0, 8) })
local MainStroke = make("UIStroke", {
	Parent       = Main,
	Color        = T.BORDER,
	Thickness    = 1.5,
	Transparency = 0,
})
registerThemed(MainStroke, "Color", "BORDER")

local INTRO_FRAME_FPS = 10

local SunsetController = (function()
	local SunsetTint = make("Frame", {
		Name                   = "SunsetTint",
		Parent                 = Main,
		Size                   = UDim2.fromScale(1, 1),
		Position               = UDim2.fromScale(0, 0),
		BackgroundColor3       = Color3.fromRGB(8, 10, 16),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
		Visible                = false,
		ZIndex                 = 0,
	})
	make("UICorner", { Parent = SunsetTint, CornerRadius = UDim.new(0, 8) })

	-- Lightweight sunset drawn entirely with Roblox UI.
	-- It never reads, decodes, or cycles custom image assets.
	local CustomSunset = make("Frame", {
		Name = "CustomSunset",
		Parent = Main,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromRGB(42, 30, 58),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ClipsDescendants = true,
		ZIndex = 0,
	})
	make("UICorner", { Parent = CustomSunset, CornerRadius = UDim.new(0, 8) })
	make("UIGradient", {
		Parent = CustomSunset,
		Rotation = 18,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 170, 118)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(255, 151, 137)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 185, 198)),
		}),
	})

	local SunsetModeEnabled = false
	local sunsetTransparencyBackup = {}

	local function setSunsetPanelTransparency(enabled)
		if enabled then
			table.clear(sunsetTransparencyBackup)

			for _, entry in ipairs(themedObjects) do
				if entry.prop == "BackgroundColor3"
					and (entry.role == "BG"
						or entry.role == "HEADER"
						or entry.role == "BODY"
						or entry.role == "PANEL")
				then
					local obj = entry.obj
					if obj and obj.Parent and obj:IsA("GuiObject")
						and obj ~= CustomSunset and obj ~= SunsetTint
					then
						sunsetTransparencyBackup[obj] = {
							Transparency = obj.BackgroundTransparency,
							Color = obj.BackgroundColor3,
						}

						if entry.role == "BODY" then
							obj.BackgroundTransparency = 0.74
						elseif entry.role == "PANEL" then
							obj.BackgroundTransparency = 0.52
						else
							obj.BackgroundTransparency = 0.52
						end
					end
				end
			end

		else
			for obj, original in pairs(sunsetTransparencyBackup) do
				if obj and obj.Parent then
					pcall(function()
						obj.BackgroundTransparency = original.Transparency
						obj.BackgroundColor3 = original.Color
					end)
				end
			end
			table.clear(sunsetTransparencyBackup)
		end
	end

	local function setSunsetMode(enabled)
		SunsetModeEnabled = enabled == true

		if SunsetModeEnabled then
			setSunsetPanelTransparency(true)
			SunsetTint.Visible = true
			CustomSunset.Visible = true
			TweenService:Create(CustomSunset, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.32 }):Play()
			TweenService:Create(SunsetTint, TweenInfo.new(1.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.96 }):Play()
		else
			setSunsetPanelTransparency(false)
			TweenService:Create(CustomSunset, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(SunsetTint, TweenInfo.new(1.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()

			task.delay(0.2, function()
				if not SunsetModeEnabled then
					CustomSunset.Visible = false
					SunsetTint.Visible = false
				end
			end)
		end
	end

	return {
		Toggle = function()
			setSunsetMode(not SunsetModeEnabled)
		end,
		Disable = function()
			setSunsetMode(false)
		end,
		IsEnabled = function()
			return SunsetModeEnabled
		end,
	}
end)()

LoadOverlay = make("Frame", {
	Name             = "LoadOverlay",
	Parent           = Main,
	Size             = UDim2.fromScale(1, 1),
	Position         = UDim2.fromScale(0, 0),
	BackgroundColor3 = T.BG,
	BorderSizePixel  = 0,
	ClipsDescendants = true,
	Visible          = ExecutorSupport.AnimatedAssets,
	ZIndex           = 100,
})
registerThemed(LoadOverlay, "BackgroundColor3", "BG")
make("UICorner", { Parent = LoadOverlay, CornerRadius = UDim.new(0, 8) })

local LoadBackgroundVideo = nil
local LoadBackgroundShade = nil
local spriteAnimationRunning = false
local introExitScheduled = false

do
	local ok, imageOrError = pcall(function()
		local image = Instance.new("ImageLabel")
		image.Name                   = "LoadBackgroundVideo"
		image.Parent                 = LoadOverlay
		image.Size                   = UDim2.fromScale(1, 1)
		image.Position               = UDim2.fromScale(0, 0)
		image.BackgroundTransparency = 1
		image.ImageTransparency      = StaticIntroFrames[1] and 0 or 1
		image.Image                  = StaticIntroFrames[1] or ""
		image.ScaleType              = Enum.ScaleType.Crop
		image.ZIndex                 = 101
		local imageCorner = Instance.new("UICorner")
		imageCorner.CornerRadius = UDim.new(0, 8)
		imageCorner.Parent = image
		return image
	end)

	if ok then
		LoadBackgroundVideo = imageOrError
	else
		warn("Private UI: intro frame could not be attached: " .. tostring(imageOrError))
	end
end

local introFrameLoadingStarted = false
local function preloadIntroFrames()
	if not LoadOverlay or not LoadOverlay.Parent then return false end

	local preloadObjects = {}
	for frameIndex = 1, STATIC_INTRO_FRAME_COUNT do
		local asset = StaticIntroFrames[frameIndex]
		if asset then
			local preloadImage = Instance.new("ImageLabel")
			preloadImage.Name = "IntroPreload_" .. frameIndex
			preloadImage.Parent = LoadOverlay
			preloadImage.Size = UDim2.fromOffset(1, 1)
			preloadImage.Position = UDim2.fromOffset(-20, -20)
			preloadImage.BackgroundTransparency = 1
			preloadImage.ImageTransparency = 1
			preloadImage.Visible = false
			preloadImage.Image = asset
			table.insert(preloadObjects, preloadImage)
		end
	end

	if #preloadObjects > 0 then
		pcall(function()
			ContentProvider:PreloadAsync(preloadObjects)
		end)
	end

	for _, preloadImage in ipairs(preloadObjects) do
		preloadImage:Destroy()
	end

	return #preloadObjects == STATIC_INTRO_FRAME_COUNT
end

local function startIntroSpriteAnimation()
	if spriteAnimationRunning then return end
	if not LoadBackgroundVideo or not LoadBackgroundVideo.Parent then return end

	spriteAnimationRunning = true
	task.spawn(function()
		local frame = 1
		local frameDelay = 1 / INTRO_FRAME_FPS
		while spriteAnimationRunning and LoadBackgroundVideo and LoadBackgroundVideo.Parent do
			local asset = StaticIntroFrames[frame]
			if asset then
				LoadBackgroundVideo.Image = asset
			end
			frame = frame + 1
			if frame > STATIC_INTRO_FRAME_COUNT then
				frame = 1
			end
			task.wait(frameDelay)
		end
	end)
end

local scheduleIntroExit

local function streamIntroFrames()
	if introFrameLoadingStarted then return end
	introFrameLoadingStarted = true

	task.spawn(function()
		if not StaticIntroFrames[1] then
			StaticIntroFrames[1] = downloadCustomAsset(
				STATIC_INTRO_FRAME_BASE .. "01.png",
				"PrivateUI_Intro_frame-01.png"
			)
		end

		if StaticIntroFrames[1] and LoadBackgroundVideo and LoadBackgroundVideo.Parent then
			LoadBackgroundVideo.Image = StaticIntroFrames[1]
			LoadBackgroundVideo.ImageTransparency = 0
			startIntroSpriteAnimation()
			if LoadBackgroundShade and LoadBackgroundShade.Parent then
				TweenService:Create(
					LoadBackgroundShade,
					TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ BackgroundTransparency = 0.35 }
				):Play()
			end
		end

		local nextFrame = 2
		local workersFinished = 0
		-- Solara stutters badly when several custom images decode together.
		-- Load sequentially and stop as soon as the temporary intro is gone.
		local workerCount = 1

		local function worker()
			while true do
				if not LoadOverlay or not LoadOverlay.Parent then break end
				local frameIndex = nextFrame
				nextFrame = nextFrame + 1
				if frameIndex > STATIC_INTRO_FRAME_COUNT then break end

				if not StaticIntroFrames[frameIndex] then
					local frameName = string.format("PrivateUI_Intro_frame-%02d.png", frameIndex)
					local frameUrl = STATIC_INTRO_FRAME_BASE .. string.format("%02d.png", frameIndex)
					StaticIntroFrames[frameIndex] = getCachedCustomAsset(frameName)
						or downloadCustomAsset(frameUrl, frameName)
				end
			end
			workersFinished = workersFinished + 1
		end

		for _ = 1, workerCount do
			task.spawn(worker)
		end

		while workersFinished < workerCount and LoadOverlay and LoadOverlay.Parent do
			task.wait(0.03)
		end
		if not LoadOverlay or not LoadOverlay.Parent then return end

		preloadIntroFrames()
		if not LoadOverlay or not LoadOverlay.Parent then return end

	end)
end

LoadBackgroundShade = make("Frame", {
	Name                   = "LoadBackgroundShade",
	Parent                 = LoadOverlay,
	Size                   = UDim2.fromScale(1, 1),
	BackgroundColor3       = Color3.fromRGB(10, 12, 18),
	BackgroundTransparency = StaticIntroFrames[1] and 0.35 or 0,
	BorderSizePixel        = 0,
	ZIndex                 = 102,
})
make("UICorner", { Parent = LoadBackgroundShade, CornerRadius = UDim.new(0, 8) })

local LoadExitCover = make("Frame", {
	Name                   = "LoadExitCover",
	Parent                 = LoadOverlay,
	Size                   = UDim2.fromScale(1, 1),
	BackgroundColor3       = T.BG,
	BackgroundTransparency = 1,
	BorderSizePixel        = 0,
	ZIndex                 = 106,
})
registerThemed(LoadExitCover, "BackgroundColor3", "BG")
make("UICorner", { Parent = LoadExitCover, CornerRadius = UDim.new(0, 8) })

local LoadTextHolder = make("Frame", {
	Name                   = "LoadTextHolder",
	Parent                 = LoadOverlay,
	Size                   = UDim2.fromOffset(230, 58),
	AnchorPoint            = Vector2.new(0.5, 0.5),
	Position               = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
	BorderSizePixel        = 0,
	ZIndex                 = 103,
})

local loadLetters = {}
local versionLabel

local INTRO_TEXT = ""
local LITE_TEXT = ""
local INTRO_SIZE = 38
local LITE_SIZE = 15
local WORD_GAP = 0
local INTRO_END_GAP = 2

local function measuredWidth(textValue, fontSize)
	return TextService:GetTextSize(
		textValue,
		fontSize,
		Enum.Font.GothamBlack,
		Vector2.new(1000, 100)
	).X
end

local function createAnimatedWord(textValue, fontSize, role, startX, targetY, namePrefix)
	local previousWidth = 0

	for i = 1, #textValue do
		local prefix = textValue:sub(1, i)
		local currentWidth = measuredWidth(prefix, fontSize)
		local characterWidth = currentWidth - previousWidth
		local extraGap = (textValue == INTRO_TEXT and i == 4) and INTRO_END_GAP or 0
		local targetX = startX + previousWidth + extraGap + (characterWidth / 2)
		local character = textValue:sub(i, i)
		if textValue == "" and character == "E" then
			targetX = targetX + 1
		end

		local letter = make("TextLabel", {
			Name                   = namePrefix .. tostring(i),
			Parent                 = LoadTextHolder,
			Size                   = UDim2.fromOffset(math.ceil(characterWidth) + 6, 46),
			AnchorPoint            = Vector2.new(0.5, 0.5),
			Position               = UDim2.new(0.5, targetX, 0.5, targetY + 15),
			BackgroundTransparency = 1,
			Text                   = character,
			TextColor3             = T[role],
			TextTransparency       = 1,
			TextSize               = fontSize,
			Font                   = Enum.Font.GothamBlack,
			TextXAlignment         = Enum.TextXAlignment.Center,
			TextYAlignment         = Enum.TextYAlignment.Center,
			ZIndex                 = 104,
		})
		registerThemed(letter, "TextColor3", role)

		table.insert(loadLetters, {
			Label = letter,
			Target = UDim2.new(0.5, targetX, 0.5, targetY),
		})

		previousWidth = currentWidth
	end
end

do
	local introWidth = measuredWidth(INTRO_TEXT, INTRO_SIZE) + INTRO_END_GAP
	local groupLeft = -(introWidth / 2)

	local introStartX = groupLeft
	createAnimatedWord(INTRO_TEXT, INTRO_SIZE, "TEXT", introStartX, 4, "LoadIntro_")

	local groupRight = groupLeft + introWidth
	versionLabel = make("TextLabel", {
		Name                   = "LoadVersion",
		Parent                 = LoadTextHolder,
		Size                   = UDim2.fromOffset(46, 20),
		AnchorPoint            = Vector2.new(0, 0.5),
		Position               = UDim2.new(0.5, groupRight + 3, 0.5, 9),
		BackgroundTransparency = 1,
		Text                   = "V1.4",
		TextColor3             = T.FILL,
		TextTransparency       = 1,
		TextSize               = 15,
		Font                   = Enum.Font.GothamBold,
		TextXAlignment         = Enum.TextXAlignment.Left,
		TextYAlignment         = Enum.TextYAlignment.Center,
		ZIndex                 = 105,
	})
	registerThemed(versionLabel, "TextColor3", "FILL")
end

scheduleIntroExit = function()
	if introExitScheduled then return end
	introExitScheduled = true

	task.delay(5, function()
		if not LoadOverlay or not LoadOverlay.Parent then return end

		for _, entry in ipairs(loadLetters) do
			if entry.Label and entry.Label.Parent then
				TweenService:Create(
					entry.Label,
					TweenInfo.new(1.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ TextTransparency = 1 }
				):Play()
			end
		end

		if versionLabel and versionLabel.Parent then
			TweenService:Create(
				versionLabel,
				TweenInfo.new(1.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ TextTransparency = 1 }
			):Play()
		end

		if LoadExitCover and LoadExitCover.Parent then
			LoadExitCover.BackgroundTransparency = 1
		end

		if LoadBackgroundVideo and LoadBackgroundVideo.Parent then
			TweenService:Create(
				LoadBackgroundVideo,
				TweenInfo.new(1.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ ImageTransparency = 1 }
			):Play()
		end

		if LoadBackgroundShade and LoadBackgroundShade.Parent then
			TweenService:Create(
				LoadBackgroundShade,
				TweenInfo.new(1.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ BackgroundTransparency = 1 }
			):Play()
		end

		TweenService:Create(
			LoadOverlay,
			TweenInfo.new(1.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 1 }
		):Play()

		task.wait(1.24)
		spriteAnimationRunning = false
		if LoadOverlay and LoadOverlay.Parent then
			LoadOverlay:Destroy()
		end
		LoadOverlay = nil
		LoadBackgroundVideo = nil
		LoadBackgroundShade = nil
		table.clear(StaticIntroFrames)
	end)

end

local function playLoadIntro()
	IntroAudioController.Prepare()

	task.delay(0.12, function()
		IntroAudioController.PlayOnce()
	end)

	streamIntroFrames()

	-- Let the background establish itself before the lettering begins.
	task.wait(0.75)

	for _, entry in ipairs(loadLetters) do
		local letter = entry.Label
		letter.Position = UDim2.new(
			entry.Target.X.Scale,
			entry.Target.X.Offset,
			entry.Target.Y.Scale,
			entry.Target.Y.Offset + 15
		)
		letter.TextTransparency = 1

		TweenService:Create(
			letter,
			TweenInfo.new(0.50, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{
				Position = entry.Target,
				TextTransparency = 0,
			}
		):Play()

		task.wait(0.22)
	end

	task.wait(0.08)

	TweenService:Create(
		versionLabel,
		TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ TextTransparency = 0 }
	):Play()

	-- The intro lifetime is fixed and no longer waits on slow image downloads.
	if scheduleIntroExit then
		scheduleIntroExit()
	end
end

local function removeIntroImmediately()
	spriteAnimationRunning = false
	introExitScheduled = true
	if LoadOverlay and LoadOverlay.Parent then LoadOverlay:Destroy() end
	LoadOverlay = nil
	LoadBackgroundVideo = nil
	LoadBackgroundShade = nil
	table.clear(StaticIntroFrames)
end

local function startPrivateUIIntro()
	if not ExecutorSupport.AnimatedAssets then
		removeIntroImmediately()
		return
	end

	LoadOverlay.Visible = true
	task.spawn(function()
		local ok = pcall(playLoadIntro)
		if not ok then removeIntroImmediately() end
	end)

	-- Failsafe: a broken custom-asset implementation can never leave the interface covered.
	task.delay(10, function()
		if LoadOverlay and LoadOverlay.Parent and not StaticIntroFrames[1] then
			ExecutorSupport.AnimatedAssets = false
			ExecutorSupport.AudioAssets = false
			removeIntroImmediately()
		end
	end)
end



local Header = make("Frame", {
	Name             = "Header",
	Parent           = Main,
	Size             = UDim2.new(1, 0, 0, HEADER_H),
	BackgroundColor3 = T.HEADER,
	BorderSizePixel  = 0,
	ClipsDescendants = false,
	Active           = true,
})
registerThemed(Header, "BackgroundColor3", "HEADER")
make("UICorner", { Parent = Header, CornerRadius = UDim.new(0, 8) })
local hSep   = make("Frame", { Parent = Header, Size = UDim2.new(1,0,0,1), Position = UDim2.new(0,0,1,-1), BackgroundColor3 = T.BORDER, BorderSizePixel = 0 })
registerThemed(hSep, "BackgroundColor3", "BORDER")

local LogoHolder = make("Frame", {
	Parent                 = Header,
	Size                   = UDim2.fromOffset(22, 22),
	Position               = UDim2.fromOffset(8, 5),
	BackgroundTransparency = 1,
	BorderSizePixel        = 0,
})

local HeaderLogoImage = make("ImageLabel", {
	Parent                 = LogoHolder,
	Size                   = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image                  = StaticLogoAsset or "rbxthumb://type=Asset&id=128151636315425&w=420&h=420",
	ScaleType              = Enum.ScaleType.Fit,
	Visible                = true,
})

pcall(function()
	if StaticLogoAsset then
		ContentProvider:PreloadAsync({ HeaderLogoImage })
	end
end)

local function syncLogoVisibility()
	HeaderLogoImage.Visible = true
end

local LegacyTitle = make("TextLabel", {
	Parent                 = Header,
	Size                   = UDim2.fromOffset(82, 22),
	Position               = UDim2.fromOffset(34, 4),
	BackgroundTransparency = 1,
	Text                   = "",
	TextColor3             = T.TEXT,
	TextSize               = 18,
	Font                   = Enum.Font.GothamBold,
	TextXAlignment         = Enum.TextXAlignment.Left,
	TextYAlignment         = Enum.TextYAlignment.Center,
})
registerThemed(LegacyTitle, "TextColor3", "TEXT")


local CountPill = make("Frame", {
	Name             = "CountPill",
	Parent           = Header,
	Size             = UDim2.fromOffset(72, 20),
	Position         = UDim2.new(0.5, -36, 0.5, -10),
	BackgroundColor3 = T.CHECKBOX,
	BorderSizePixel  = 0,
	ZIndex           = 5,
})
registerThemed(CountPill, "BackgroundColor3", "CHECKBOX")
CountPill:SetAttribute("SunsetGlass", "CountPill")
make("UICorner", { Parent = CountPill, CornerRadius = UDim.new(0, 4) })
local PillStroke = make("UIStroke", { Parent = CountPill, Color = T.FILL, Thickness = 1, Transparency = 0.55 })
registerThemed(PillStroke, "Color", "FILL")
make("TextLabel", {
	Parent                 = CountPill,
	Size                   = UDim2.fromOffset(14, 20),
	Position               = UDim2.fromOffset(6, 0),
	BackgroundTransparency = 1,
	Text                   = "👤",
	TextSize               = 11,
	Font                   = Enum.Font.GothamBold,
	TextXAlignment         = Enum.TextXAlignment.Left,
	TextYAlignment         = Enum.TextYAlignment.Center,
	ZIndex                 = 6,
})
local UserCountLabel = make("TextLabel", {
	Parent                 = CountPill,
	Size                   = UDim2.fromOffset(46, 20),
	Position               = UDim2.fromOffset(22, 0),
	BackgroundTransparency = 1,
	Text                   = "1",
	TextColor3             = T.TEXT,
	TextSize               = 11,
	Font                   = Enum.Font.GothamBold,
	TextXAlignment         = Enum.TextXAlignment.Left,
	TextYAlignment         = Enum.TextYAlignment.Center,
	ZIndex                 = 6,
})
registerThemed(UserCountLabel, "TextColor3", "TEXT")

local ThemeBtn = make("TextButton", {
	Name                   = "SunsetModeButton",
	Parent                 = Header,
	Size                   = UDim2.fromOffset(26, 26),
	Position               = UDim2.new(1, -30, 0, 3),
	BackgroundTransparency = 1,
	Text                   = "🌅",
	TextSize               = 15,
	Font                   = Enum.Font.GothamBold,
	AutoButtonColor        = false,
	ZIndex                 = 10,
})
ThemeBtn.MouseButton1Click:Connect(function()
	SunsetController.Toggle()
end)
ThemeBtn.MouseEnter:Connect(function()
	ThemeBtn.BackgroundTransparency = 0.8
	ThemeBtn.BackgroundColor3 = T.CB_HOVER
end)
ThemeBtn.MouseLeave:Connect(function()
	ThemeBtn.BackgroundTransparency = 1
end)

local Body = make("Frame", {
	Parent           = Main,
	Size             = UDim2.new(1, 0, 1, -HEADER_H),
	Position         = UDim2.fromOffset(0, HEADER_H),
	BackgroundColor3 = T.BODY,
	BorderSizePixel  = 0,
})
registerThemed(Body, "BackgroundColor3", "BODY")
make("UICorner", { Parent = Body, CornerRadius = UDim.new(0, 8) })

local SharedPanel = make("Frame", {
	Parent           = Body,
	Size             = UDim2.fromOffset(PANEL_W, SIDE_H),
	Position         = UDim2.fromOffset(BODY_PAD, 4),
	BackgroundColor3 = T.PANEL,
	BorderSizePixel  = 0,
	ClipsDescendants = true,
})
registerThemed(SharedPanel, "BackgroundColor3", "PANEL")
make("UICorner", { Parent = SharedPanel, CornerRadius = UDim.new(0, 5) })
local SharedStroke = make("UIStroke", { Parent = SharedPanel, Color = T.BORDER, Thickness = 1, Transparency = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
registerThemed(SharedStroke, "Color", "BORDER")
local Divider = make("Frame", {
	Parent                 = SharedPanel,
	Size                   = UDim2.new(0, 1, 1, -14),
	Position               = UDim2.fromOffset(SIDE_W, 7),
	BackgroundColor3       = T.BORDER,
	BackgroundTransparency = 0.55,
	BorderSizePixel        = 0,
	ZIndex                 = 3,
})
make("UICorner", { Parent = Divider, CornerRadius = UDim.new(1, 0) })
registerThemed(Divider, "BackgroundColor3", "BORDER")

local function makeScrollSide(xPos, width, scrollbarLeft)
	local Holder = make("Frame", {
		Parent                 = Body,
		Size                   = UDim2.fromOffset(width + BODY_PAD, SIDE_H - 2),
		Position               = UDim2.fromOffset(scrollbarLeft and 0 or (BODY_PAD + xPos), 5),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
		ClipsDescendants       = true,
		ZIndex                 = 4,
	})

	local Scroll = make("ScrollingFrame", {
		Parent                    = Holder,
		Size                      = UDim2.new(1, 0, 1, 0),
		Position                  = UDim2.fromOffset(0, 0),
		BackgroundTransparency    = 1,
		BorderSizePixel           = 0,
		CanvasSize                = UDim2.fromOffset(0, 0),
		ScrollBarThickness        = 4,
		ScrollBarImageColor3      = T.SCROLL,
		VerticalScrollBarPosition = scrollbarLeft and Enum.VerticalScrollBarPosition.Left or Enum.VerticalScrollBarPosition.Right,
		ScrollingDirection        = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize       = Enum.AutomaticSize.None,
		TopImage                  = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		MidImage                  = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		BottomImage               = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		ZIndex                    = 4,
	})
	registerThemed(Scroll, "ScrollBarImageColor3", "SCROLL")

	local Content = make("Frame", {
		Parent                 = Scroll,
		Size                   = UDim2.new(1, -(scrollbarLeft and (BODY_PAD + 2) or 6), 0, 0),
		Position               = UDim2.fromOffset(scrollbarLeft and (BODY_PAD + 2) or 2, 4),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
		AutomaticSize          = Enum.AutomaticSize.Y,
		ZIndex                 = 4,
	})

	local Layout = make("UIListLayout", {
		Parent    = Content,
		Padding   = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	Layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		Scroll.CanvasSize = UDim2.fromOffset(0, Layout.AbsoluteContentSize.Y + 10)
	end)

	return Holder, Scroll, Content
end

local _, _, LeftContent = makeScrollSide(1, SIDE_W - 1, true)
local _, _, RightContent = makeScrollSide(SIDE_W + 1, PANEL_W - SIDE_W - 2, false)

local function newBranchLine(parent, size, pos)
	local line = make("Frame", {
		Parent                 = parent,
		Size                   = size,
		Position               = pos,
		BackgroundColor3       = T.BORDER,
		BackgroundTransparency = 0.18,
		BorderSizePixel        = 0,
	})
	table.insert(themedBranchLines, line)
	return line
end

local function addTreeGuide(parent, continuation, isLast, baseOverride, rowHeight)
	continuation = continuation or {}
	local height  = rowHeight or ROW_H
	local spacing = 10
	local firstX  = baseOverride or 7
	local midY    = math.floor(ROW_H / 2)

	for level, continues in ipairs(continuation) do
		if continues then
			local x = firstX + ((level - 1) * spacing)
			newBranchLine(parent, UDim2.fromOffset(1, height + 1), UDim2.fromOffset(x, 0))
		end
	end

	local currentX = firstX + (#continuation * spacing)
	local verticalHeight = isLast and midY or (height + 1)
	newBranchLine(parent, UDim2.fromOffset(1, verticalHeight), UDim2.fromOffset(currentX, 0))
	newBranchLine(parent, UDim2.fromOffset(9, 1), UDim2.fromOffset(currentX, midY))

	return currentX + 13
end

local function makeBaseRow(parent)
	return make("Frame", {
		Parent                 = parent,
		Size                   = UDim2.new(1, -2, 0, ROW_H),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
	})
end

local function makeTallRow(parent, height)
	return make("Frame", {
		Parent                 = parent,
		Size                   = UDim2.new(1, -2, 0, height),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
	})
end

local function makeSpacerRow(parent, height)
	return make("Frame", {
		Parent                 = parent,
		Size                   = UDim2.new(1, -2, 0, height),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
	})
end

local function makeTreeSpacerRow(parent, height, trunkX)
	local row = makeSpacerRow(parent, height)
	newBranchLine(row, UDim2.fromOffset(1, height + 1), UDim2.fromOffset(trunkX, 0))
	return row
end

local function makeControlLabel(parent, text, xOffset, rightReserve)
	local lbl = make("TextLabel", {
		Parent                 = parent,
		Size                   = UDim2.new(1, -(xOffset + rightReserve), 1, 0),
		Position               = UDim2.fromOffset(xOffset, 0),
		BackgroundTransparency = 1,
		Text                   = text,
		TextColor3             = T.TEXT,
		TextSize               = 10,
		Font                   = Enum.Font.GothamBold,
		TextXAlignment         = Enum.TextXAlignment.Left,
		TextYAlignment         = Enum.TextYAlignment.Center,
	})
	registerThemed(lbl, "TextColor3", "TEXT")
	return lbl
end

local TOGGLE_GLOBAL_CALLBACKS = {
	ESPMaster      = "PrivateUI_ESPMaster_Toggle",
	HeadDot        = "PrivateUI_GenericESP_Toggle",
	ProfilePicture = "PrivateUI_GenericESP_Toggle",
	HealthText     = "PrivateUI_GenericESP_Toggle",
	EquippedItem   = "PrivateUI_GenericESP_Toggle",
	NameESP        = "PrivateUI_NameESP_Toggle",
	Tracers        = "PrivateUI_Tracers_Toggle",
	Snaplines      = "PrivateUI_Snaplines_Toggle",
	FriendESP      = "PrivateUI_FriendESP_Toggle",
	Skeleton       = "PrivateUI_Skeleton_Toggle",
	Outlines       = "PrivateUI_Outlines_Toggle",
	BoxOutline     = "PrivateUI_BoxOutline_Toggle",
	Box3D          = "PrivateUI_Box3D_Toggle",
	HealthBars     = "PrivateUI_HealthBars_Toggle",
	Distance       = "PrivateUI_Distance_Toggle",
	BoxESP         = "PrivateUI_BoxESP_Toggle",
	NoFog          = "PrivateUI_NoFog_Toggle",
	NoBlur         = "PrivateUI_NoBlur_Toggle",
	DisableShadows = "PrivateUI_DisableShadows_Toggle",
	LowGFX         = "PrivateUI_LowGFX_Toggle",
	DisableScreenEffects = "PrivateUI_DisableScreenEffects_Toggle",
	FullBright     = "PrivateUI_FullBright_Toggle",
	WorldAmbienceEnabled = "PrivateUI_WorldAmbience_Toggle",
	WorldGlow      = "PrivateUI_WorldGlow_Toggle",
	VisualizeWaypoint = "PrivateUI_VisualizeWaypoint_Toggle",
	Maxzoom        = "PrivateUI_Maxzoom_Toggle",
	Fly            = "PrivateUI_Fly_Toggle",
	AimbotEnabled  = "PrivateUI_AimbotEnabled_Toggle",
	FreeCam        = "PrivateUI_FreeCam_Toggle",
	Noclip         = "PrivateUI_Noclip_Toggle",
	ClickTP        = "PrivateUI_ClickTP_Toggle",
	TweenClickTP   = "PrivateUI_TweenClickTP_Toggle",
	SetRobloxFPS   = "PrivateUI_SetFPS_Toggle",
	UIBackground   = "PrivateUI_Background_Toggle",
	UIAccentLine   = "PrivateUI_AccentLine_Toggle",
	UIArrayList    = "PrivateUI_ArrayList_Toggle",
	UIBlur         = "PrivateUI_Blur_Toggle",
	UIDarkBackground = "PrivateUI_DarkBackground_Toggle",
	UISnow         = "PrivateUI_Snow_Toggle",
	Watermark      = "PrivateUI_Watermark_Toggle",
	CamFOV         = "PrivateUI_CamFOV_Toggle",
	Priority       = "PrivateUI_Priority_Toggle",
	PriorityList   = "PrivateUI_PriorityList_Toggle",
}

local function dispatchToggleState(stateName)
	local enabled = State.Toggles[stateName] == true

	local globalName = TOGGLE_GLOBAL_CALLBACKS[stateName]
	if globalName then
		local callback = _G[globalName]
		if type(callback) == "function" then
			callback(enabled)
		end
	end
	pcall(refreshArrayList, stateName)
end

local function makeToggleSwitch(parent, stateName)
	local track = make("TextButton", {
		Parent           = parent,
		Size             = UDim2.fromOffset(TOGGLE_W, TOGGLE_H),
		AnchorPoint      = Vector2.new(1, 0.5),
		Position         = UDim2.new(1, -4, 0.5, 0),
		BackgroundColor3 = State.Toggles[stateName] and T.FILL or T.CHECKBOX,
		BorderColor3     = State.Toggles[stateName] and T.FILL or T.CB_BORDER,
		BorderSizePixel  = 1,
		Text             = "",
		AutoButtonColor  = false,
	})
	make("UICorner", { Parent = track, CornerRadius = UDim.new(1, 0) })
	local knob = make("Frame", {
		Parent           = track,
		Size             = UDim2.fromOffset(10, 10),
		AnchorPoint      = Vector2.new(0.5, 0.5),
		Position         = State.Toggles[stateName]
			and UDim2.new(1, -7, 0.5, 0)
			or UDim2.new(0, 7, 0.5, 0),
		BackgroundColor3 = State.Toggles[stateName] and T.KNOB or T.TEXT,
		BorderSizePixel  = 0,
	})
	make("UICorner", { Parent = knob, CornerRadius = UDim.new(1, 0) })

	local function updateInstant()
		track.BackgroundColor3 = State.Toggles[stateName] and T.FILL or T.CHECKBOX
		track.BorderColor3     = State.Toggles[stateName] and T.FILL or T.CB_BORDER
		knob.BackgroundColor3  = State.Toggles[stateName] and T.KNOB or T.TEXT
		knob.Position          = State.Toggles[stateName]
			and UDim2.new(1, -7, 0.5, 0)
			or UDim2.new(0, 7, 0.5, 0)
	end

	local function animate()
		TweenService:Create(
			track,
			TweenInfo.new(0.20, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
			{
				BackgroundColor3 = State.Toggles[stateName] and T.FILL or T.CHECKBOX,
				BorderColor3     = State.Toggles[stateName] and T.FILL or T.CB_BORDER,
			}
		):Play()
		TweenService:Create(
			knob,
			TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{
				BackgroundColor3 = State.Toggles[stateName] and T.KNOB or T.TEXT,
				Position         = State.Toggles[stateName]
					and UDim2.new(1, -7, 0.5, 0)
					or UDim2.new(0, 7, 0.5, 0),
			}
		):Play()
	end

	track.MouseEnter:Connect(function()
		if not State.Toggles[stateName] then
			tween(track, 0.08, { BackgroundColor3 = T.CB_HOVER })
		end
	end)
	track.MouseLeave:Connect(function()
		if not State.Toggles[stateName] then
			tween(track, 0.08, { BackgroundColor3 = T.CHECKBOX })
		end
	end)
	track.MouseButton1Click:Connect(function()
		State.Toggles[stateName] = not State.Toggles[stateName]
		animate()

		local ok, err = pcall(dispatchToggleState, stateName)
		if not ok then
			warn(("[Private UI] Toggle callback failed for %s: %s"):format(stateName, tostring(err)))
		end
	end)

	table.insert(themedToggles, { track = track, knob = knob, stateName = stateName, update = updateInstant })
	return track
end

local waitingForKey = nil
local function makeKeybindBox(parent, stateName)
	local startText = State.Keybinds[stateName] or "..."
	local Box = make("TextButton", {
		Parent           = parent,
		Size             = UDim2.fromOffset(34, 16),
		AnchorPoint      = Vector2.new(1, 0.5),
		Position         = UDim2.new(1, -4, 0.5, 0),
		BackgroundColor3 = T.CHECKBOX,
		BorderColor3     = T.CB_BORDER,
		BorderSizePixel  = 1,
		Text             = startText,
		TextColor3       = T.TEXT,
		TextSize         = 10,
		Font             = Enum.Font.GothamBold,
		AutoButtonColor  = false,
	})
	make("UICorner", { Parent = Box, CornerRadius = UDim.new(0, 3) })
	local ClearBind = make("TextButton", {
		Parent = parent,
		Size = UDim2.fromOffset(14, 16),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -40, 0.5, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "❌",
		TextColor3 = T.TEXT,
		TextSize = 9,
		Font = Enum.Font.GothamBold,
		AutoButtonColor = false,
	})
	registerThemed(ClearBind, "TextColor3", "TEXT")
	ClearBind.MouseEnter:Connect(function() tween(ClearBind, 0.08, { TextColor3 = T.MARK }) end)
	ClearBind.MouseLeave:Connect(function() tween(ClearBind, 0.08, { TextColor3 = T.TEXT }) end)
	ClearBind.MouseButton1Click:Connect(function()
		State.Keybinds[stateName] = nil
		Box.Text = "..."
		if waitingForKey and waitingForKey.Name == stateName then waitingForKey = nil end
	end)
	table.insert(themedKeybinds, Box)
	Box.MouseEnter:Connect(function() tween(Box, 0.08, { BackgroundColor3 = T.CB_HOVER }) end)
	Box.MouseLeave:Connect(function() tween(Box, 0.08, { BackgroundColor3 = T.CHECKBOX }) end)
	Box.MouseButton1Click:Connect(function()
		if waitingForKey and waitingForKey.Box ~= Box then
			waitingForKey.Box.Text = State.Keybinds[waitingForKey.Name] or "..."
		end
		if waitingForKey and waitingForKey.Box == Box then
			Box.Text = State.Keybinds[stateName] or "..."
			waitingForKey = nil
			return
		end
		waitingForKey = { Name = stateName, Box = Box }
		Box.Text = "KEY"
	end)
	return Box
end

local activeSlider = nil
local function makeSliderControl(parent, sliderName, xOffset, yOffset, width)
	local rawValue = State.Sliders[sliderName]
	local alpha    = valueToAlpha(sliderName, rawValue)
	local sliderWidth = width or 42
	local trackX = xOffset or 0
	local trackY = yOffset or 0
	local Track = make("TextButton", {
		Parent           = parent,
		Size             = UDim2.fromOffset(sliderWidth, 6),
		Position         = UDim2.fromOffset(trackX, trackY),
		BackgroundColor3 = T.TRACK,
		BorderSizePixel  = 0,
		Text             = "",
		AutoButtonColor  = false,
	})
	make("UICorner", { Parent = Track, CornerRadius = UDim.new(1, 0) })
	local Fill = make("Frame", { Parent = Track, Size = UDim2.new(alpha,0,1,0), BackgroundColor3 = T.FILL, BorderSizePixel = 0 })
	make("UICorner", { Parent = Fill, CornerRadius = UDim.new(1, 0) })
	local Knob = make("Frame", { Parent = Track, Size = UDim2.fromOffset(10,10), Position = UDim2.new(alpha,-5,0.5,-5), BackgroundColor3 = T.KNOB, BorderSizePixel = 0 })
	make("UICorner", { Parent = Knob, CornerRadius = UDim.new(1, 0) })
	local ValueLabel = make("TextLabel", {
		Parent                 = parent,
		Size                   = UDim2.fromOffset(30, 14),
		Position               = UDim2.fromOffset(trackX, math.max(0, trackY - 13)),
		BackgroundTransparency = 1,
		Text                   = formatValue(sliderName, rawValue),
		TextColor3             = T.VAL,
		TextSize               = 9,
		Font                   = Enum.Font.Code,
		TextXAlignment         = Enum.TextXAlignment.Left,
		TextYAlignment         = Enum.TextYAlignment.Center,
	})
	table.insert(themedSliders, { track = Track, fill = Fill, knob = Knob, valueLabel = ValueLabel })
	local function setFromX(mouseX)
		local relative = math.clamp((mouseX - Track.AbsolutePosition.X) / Track.AbsoluteSize.X, 0, 1)
		local value    = alphaToValue(sliderName, relative)
		State.Sliders[sliderName] = value
		ValueLabel.Text = formatValue(sliderName, value)
		Fill.Size       = UDim2.new(relative, 0, 1, 0)
		Knob.Position   = UDim2.new(relative, -5, 0.5, -5)
	end
	Track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			activeSlider = { Set = setFromX }
			setFromX(input.Position.X)
		end
	end)
	return Track, ValueLabel
end

local AIM_PART_OPTIONS = { "HumanoidRootPart", "Head" }
local AIM_PART_LABELS  = { "Root", "Head" }
local activeDropdown   = nil
local function closeDropdown()
	if activeDropdown then
		pcall(function() activeDropdown:Destroy() end)
		activeDropdown = nil
	end
end
local function makeAimPartDropdown(parent)
	local currentLabel = (State.AimPart == "Head") and "Head" or "Root"
	local Btn = make("TextButton", {
		Parent           = parent,
		Size             = UDim2.fromOffset(42, 16),
		AnchorPoint      = Vector2.new(1, 0.5),
		Position         = UDim2.new(1, -4, 0.5, 0),
		BackgroundColor3 = T.CHECKBOX,
		BorderColor3     = T.CB_BORDER,
		BorderSizePixel  = 1,
		Text             = currentLabel,
		TextColor3       = T.TEXT,
		TextSize         = 10,
		Font             = Enum.Font.GothamBold,
		AutoButtonColor  = false,
		ZIndex           = 2,
	})
	make("UICorner", { Parent = Btn, CornerRadius = UDim.new(0, 3) })
	table.insert(themedKeybinds, Btn)
	Btn.MouseEnter:Connect(function() tween(Btn, 0.08, { BackgroundColor3 = T.CB_HOVER }) end)
	Btn.MouseLeave:Connect(function() tween(Btn, 0.08, { BackgroundColor3 = T.CHECKBOX }) end)
	Btn.MouseButton1Click:Connect(function()
		if activeDropdown then closeDropdown() return end
		local absPos = Btn.AbsolutePosition
		local ITEM_H = 18
		local POP_W  = 54
		local Backdrop = make("TextButton", {
			Parent                 = ScreenGui,
			Size                   = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel        = 0,
			Text                   = "",
			ZIndex                 = 19,
		})
		local Popup = make("Frame", {
			Parent           = ScreenGui,
			Size             = UDim2.fromOffset(POP_W, ITEM_H * #AIM_PART_OPTIONS + 2),
			Position         = UDim2.fromOffset(absPos.X - 8, absPos.Y + 18),
			BackgroundColor3 = T.PANEL,
			BorderColor3     = T.BORDER,
			BorderSizePixel  = 1,
			ZIndex           = 20,
		})
		registerThemed(Popup, "BackgroundColor3", "PANEL")
		registerThemed(Popup, "BorderColor3", "BORDER")
		activeDropdown = Popup
		Backdrop.MouseButton1Click:Connect(function() closeDropdown(); pcall(function() Backdrop:Destroy() end) end)
		for i, partName in ipairs(AIM_PART_OPTIONS) do
			local isSelected = State.AimPart == partName
			local Item = make("TextButton", {
				Parent           = Popup,
				Size             = UDim2.fromOffset(POP_W - 2, ITEM_H),
				Position         = UDim2.fromOffset(1, 1 + (i - 1) * ITEM_H),
				BackgroundColor3 = isSelected and T.CB_HOVER or T.PANEL,
				BorderSizePixel  = 0,
				Text             = AIM_PART_LABELS[i],
				TextColor3       = isSelected and T.MARK or T.TEXT,
				TextSize         = 10,
				Font             = Enum.Font.GothamBold,
				AutoButtonColor  = false,
				ZIndex           = 21,
			})
			Item.MouseEnter:Connect(function() tween(Item, 0.06, { BackgroundColor3 = T.CB_HOVER }) end)
			Item.MouseLeave:Connect(function() tween(Item, 0.06, { BackgroundColor3 = (State.AimPart == partName) and T.CB_HOVER or T.PANEL }) end)
			Item.MouseButton1Click:Connect(function()
				State.AimPart = partName
				Btn.Text      = AIM_PART_LABELS[i]
				closeDropdown()
				pcall(function() Backdrop:Destroy() end)
			end)
		end
	end)
	return Btn
end

local function makeToggleRow(parent, text, stateName, continuation, isLast, childTrunkX)
	local row = makeBaseRow(parent)
	local baseX = parent:GetAttribute("TreeBaseX")
	local labelX = addTreeGuide(row, continuation, isLast, baseX)
	makeControlLabel(row, text, labelX, 34)
	makeToggleSwitch(row, stateName)

	if childTrunkX then
		local midY = math.floor(ROW_H / 2)
		newBranchLine(row, UDim2.fromOffset(1, ROW_H - midY + 1), UDim2.fromOffset(childTrunkX, midY))
	end
	return row
end

local function makeSliderRow(parent, text, sliderName, continuation, isLast, baseOverride)
	local row = makeTallRow(parent, SLIDER_ROW_H)
	local labelX = addTreeGuide(row, continuation, isLast, baseOverride or parent:GetAttribute("TreeBaseX"), SLIDER_ROW_H)
	local nameLabel = makeControlLabel(row, text, labelX, 34)
	nameLabel.Size = UDim2.new(1, -(labelX + 34), 0, 12)
	nameLabel.Position = UDim2.fromOffset(labelX, 0)
	local sliderX = labelX
	local sliderY = 17
	local sliderWidth = math.max(50, row.AbsoluteSize.X - sliderX - 10)
	local Track, ValueLabel = makeSliderControl(row, sliderName, sliderX, sliderY, 64)
	ValueLabel.Position = UDim2.fromOffset(labelX + nameLabel.TextBounds.X + 5, 0)
	ValueLabel.Size = UDim2.fromOffset(28, 12)
	Track.Size = UDim2.fromOffset(math.max(48, row.AbsoluteSize.X - sliderX - 12), 6)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		Track.Size = UDim2.fromOffset(math.max(48, row.AbsoluteSize.X - sliderX - 12), 6)
		ValueLabel.Position = UDim2.fromOffset(labelX + nameLabel.TextBounds.X + 5, 0)
	end)
	nameLabel:GetPropertyChangedSignal("TextBounds"):Connect(function()
		ValueLabel.Position = UDim2.fromOffset(labelX + nameLabel.TextBounds.X + 5, 0)
	end)
	return row
end

local function makeFlySpeedRow(parent, continuation, isLast, baseOverride)
	local row = makeTallRow(parent, SLIDER_ROW_H + 4)
	local labelX = addTreeGuide(row, continuation, isLast, baseOverride or parent:GetAttribute("TreeBaseX"), SLIDER_ROW_H + 4)
	local nameLabel = makeControlLabel(row, "Speed", labelX, 60)
	nameLabel.Size = UDim2.new(1, -(labelX + 60), 0, 12)
	nameLabel.Position = UDim2.fromOffset(labelX, 2)

	local function currentMax()
		return State.FlySpeedMode == "slow" and 10 or 50
	end

	local sliderX = labelX
	local sliderY = 21
	local Track = make("TextButton", {
		Parent           = row,
		Size             = UDim2.fromOffset(64, 6),
		Position         = UDim2.fromOffset(sliderX, sliderY),
		BackgroundColor3 = T.TRACK,
		BorderSizePixel  = 0,
		Text             = "",
		AutoButtonColor  = false,
	})
	make("UICorner", { Parent = Track, CornerRadius = UDim.new(1, 0) })
	local Fill = make("Frame", { Parent = Track, Size = UDim2.new(0,0,1,0), BackgroundColor3 = T.FILL, BorderSizePixel = 0 })
	make("UICorner", { Parent = Fill, CornerRadius = UDim.new(1, 0) })
	local Knob = make("Frame", { Parent = Track, Size = UDim2.fromOffset(10,10), Position = UDim2.new(0,-5,0.5,-5), BackgroundColor3 = T.KNOB, BorderSizePixel = 0 })
	make("UICorner", { Parent = Knob, CornerRadius = UDim.new(1, 0) })

	local ValueLabel = make("TextLabel", {
		Parent                 = row,
		Size                   = UDim2.fromOffset(28, 12),
		Position               = UDim2.fromOffset(labelX + nameLabel.TextBounds.X + 5, 2),
		BackgroundTransparency = 1,
		Text                   = formatValue("FlySpeed", State.Sliders.FlySpeed),
		TextColor3             = T.VAL,
		TextSize               = 9,
		Font                   = Enum.Font.Code,
		TextXAlignment         = Enum.TextXAlignment.Left,
		TextYAlignment         = Enum.TextYAlignment.Center,
	})

	local ModeBtn = make("TextButton", {
		Parent                 = row,
		Size                   = UDim2.fromOffset(20, 18),
		AnchorPoint            = Vector2.new(1, 0),
		Position               = UDim2.new(1, -4, 0, -1),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
		Text                   = State.FlySpeedMode == "slow" and "🐌" or "⚡",
		TextColor3             = T.TEXT,
		TextSize               = 13,
		Font                   = Enum.Font.GothamBold,
		AutoButtonColor        = false,
	})
	registerThemed(ModeBtn, "TextColor3", "TEXT")

	local function syncFlySlider()
		local max = currentMax()
		if State.Sliders.FlySpeed > max then
			State.Sliders.FlySpeed = max
		end
		local alpha = math.clamp((State.Sliders.FlySpeed - 1) / (max - 1), 0, 1)
		ValueLabel.Text = formatValue("FlySpeed", State.Sliders.FlySpeed)
		ValueLabel.Position = UDim2.fromOffset(labelX + nameLabel.TextBounds.X + 5, 2)
		Fill.Size = UDim2.new(alpha, 0, 1, 0)
		Knob.Position = UDim2.new(alpha, -5, 0.5, -5)
		Track.Size = UDim2.fromOffset(math.max(48, row.AbsoluteSize.X - sliderX - 34), 6)
		ModeBtn.Text = State.FlySpeedMode == "slow" and "🐌" or "⚡"
	end

	local function setFromX(mouseX)
		local relative = math.clamp((mouseX - Track.AbsolutePosition.X) / Track.AbsoluteSize.X, 0, 1)
		local max = currentMax()
		local value = 1 + ((max - 1) * relative)
		value = tonumber(formatValue("FlySpeed", value))
		State.Sliders.FlySpeed = value
		syncFlySlider()
	end

	Track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			activeSlider = { Set = setFromX }
			setFromX(input.Position.X)
		end
	end)

	ModeBtn.MouseEnter:Connect(function() tween(ModeBtn, 0.08, { TextColor3 = T.MARK }) end)
	ModeBtn.MouseLeave:Connect(function() tween(ModeBtn, 0.08, { TextColor3 = T.TEXT }) end)
	ModeBtn.MouseButton1Click:Connect(function()
		State.FlySpeedMode = (State.FlySpeedMode == "slow") and "fast" or "slow"
		syncFlySlider()
	end)

	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncFlySlider)
	nameLabel:GetPropertyChangedSignal("TextBounds"):Connect(function()
		ValueLabel.Position = UDim2.fromOffset(labelX + nameLabel.TextBounds.X + 5, 2)
	end)
	table.insert(themedSliders, { track = Track, fill = Fill, knob = Knob, valueLabel = ValueLabel })
	syncFlySlider()
	return row
end

local function makeKeybindRow(parent, text, stateName, continuation, isLast, baseOverride)
	local row = makeBaseRow(parent)
	local labelX = addTreeGuide(row, continuation, isLast, baseOverride or parent:GetAttribute("TreeBaseX"))
	makeControlLabel(row, text, labelX, 42)
	makeKeybindBox(row, stateName)
	return row
end

local function makeDropdownRow(parent, text, continuation, isLast)
	local row = makeBaseRow(parent)
	local labelX = addTreeGuide(row, continuation, isLast, parent:GetAttribute("TreeBaseX"))
	makeControlLabel(row, text, labelX, 50)
	makeAimPartDropdown(row)
	return row
end


local ESP_RATE_OPTIONS = { "Slow", "Med", "Fast" }
local function makeEspRateRow(parent, continuation, isLast)
	local row = makeBaseRow(parent)
	local labelX = addTreeGuide(row, continuation, isLast, parent:GetAttribute("TreeBaseX"))
	makeControlLabel(row, "Update rate", labelX, 56)
	local Btn = make("TextButton", {
		Parent           = row,
		Size             = UDim2.fromOffset(46, 16),
		AnchorPoint      = Vector2.new(1, 0.5),
		Position         = UDim2.new(1, -4, 0.5, 0),
		BackgroundColor3 = T.CHECKBOX,
		BorderColor3     = T.CB_BORDER,
		BorderSizePixel  = 1,
		Text             = State.EspUpdateRate or "Med",
		TextColor3       = T.TEXT,
		TextSize         = 10,
		Font             = Enum.Font.GothamBold,
		AutoButtonColor  = false,
		ZIndex           = 2,
	})
	make("UICorner", { Parent = Btn, CornerRadius = UDim.new(0, 3) })
	table.insert(themedKeybinds, Btn)
	Btn.MouseEnter:Connect(function() tween(Btn, 0.08, { BackgroundColor3 = T.CB_HOVER }) end)
	Btn.MouseLeave:Connect(function() tween(Btn, 0.08, { BackgroundColor3 = T.CHECKBOX }) end)
	Btn.MouseButton1Click:Connect(function()
		if activeDropdown then closeDropdown() return end
		local absPos = Btn.AbsolutePosition
		local ITEM_H = 18
		local POP_W  = 58
		local Backdrop = make("TextButton", {
			Parent                 = ScreenGui,
			Size                   = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel        = 0,
			Text                   = "",
			ZIndex                 = 19,
		})
		local Popup = make("Frame", {
			Parent           = ScreenGui,
			Size             = UDim2.fromOffset(POP_W, ITEM_H * #ESP_RATE_OPTIONS + 2),
			Position         = UDim2.fromOffset(absPos.X - 8, absPos.Y + 18),
			BackgroundColor3 = T.PANEL,
			BorderColor3     = T.BORDER,
			BorderSizePixel  = 1,
			ZIndex           = 20,
		})
		registerThemed(Popup, "BackgroundColor3", "PANEL")
		registerThemed(Popup, "BorderColor3", "BORDER")
		activeDropdown = Popup
		Backdrop.MouseButton1Click:Connect(function() closeDropdown(); pcall(function() Backdrop:Destroy() end) end)
		for i, optionName in ipairs(ESP_RATE_OPTIONS) do
			local isSelected = (State.EspUpdateRate or "Med") == optionName
			local Item = make("TextButton", {
				Parent           = Popup,
				Size             = UDim2.fromOffset(POP_W - 2, ITEM_H),
				Position         = UDim2.fromOffset(1, 1 + (i - 1) * ITEM_H),
				BackgroundColor3 = isSelected and T.CB_HOVER or T.PANEL,
				BorderSizePixel  = 0,
				Text             = optionName,
				TextColor3       = isSelected and T.MARK or T.TEXT,
				TextSize         = 10,
				Font             = Enum.Font.GothamBold,
				AutoButtonColor  = false,
				ZIndex           = 21,
			})
			Item.MouseEnter:Connect(function() tween(Item, 0.06, { BackgroundColor3 = T.CB_HOVER }) end)
			Item.MouseLeave:Connect(function()
				tween(Item, 0.06, { BackgroundColor3 = ((State.EspUpdateRate or "Med") == optionName) and T.CB_HOVER or T.PANEL })
			end)
			Item.MouseButton1Click:Connect(function()
				State.EspUpdateRate = optionName
				Btn.Text = optionName
				closeDropdown()
				pcall(function() Backdrop:Destroy() end)
			end)
		end
	end)
	return row
end

local BRANCH_TWEEN = 0.18
local function makeBranch(parent, title, startOpen, continuation, isLast, topLevel)
	local open = startOpen and true or false
	local Wrapper = make("Frame", {
		Parent                 = parent,
		Size                   = UDim2.new(1, -2, 0, ROW_H),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
		AutomaticSize          = Enum.AutomaticSize.None,
	})
	make("UIListLayout", { Parent = Wrapper, Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder })

	local HeaderBtn = make("TextButton", {
		Name             = "BranchHeaderButton",
		Parent           = Wrapper,
		Size             = UDim2.new(1, 0, 0, ROW_H),
		BackgroundColor3 = T.PANEL,
		BorderSizePixel  = 0,
		Text             = "",
		AutoButtonColor  = false,
	})
	HeaderBtn:SetAttribute("SunsetGlass", "Branch")

	local contentX
	if topLevel then
		contentX = 4
	else
		local parentBaseX = parent:GetAttribute("TreeBaseX") or 7
		contentX = parentBaseX + 10
	end

	local Icon = make("TextLabel", {
		Parent                 = HeaderBtn,
		Size                   = UDim2.fromOffset(10, ROW_H),
		Position               = UDim2.fromOffset(contentX, 0),
		BackgroundTransparency = 1,
		Text                   = open and "−" or "+",
		TextColor3             = Color3.fromRGB(225, 225, 232),
		TextSize               = 12,
		Font                   = Enum.Font.GothamBold,
		TextXAlignment         = Enum.TextXAlignment.Center,
		TextYAlignment         = Enum.TextYAlignment.Center,
	})
	local Label = make("TextLabel", {
		Parent                 = HeaderBtn,
		Size                   = UDim2.new(1, -(contentX + 14), 1, 0),
		Position               = UDim2.fromOffset(contentX + 12, 0),
		BackgroundTransparency = 1,
		Text                   = title,
		TextColor3             = T.TEXT,
		TextSize               = 10,
		Font                   = Enum.Font.GothamBold,
		TextXAlignment         = Enum.TextXAlignment.Left,
		TextYAlignment         = Enum.TextYAlignment.Center,
	})
	table.insert(themedBranches, { button = HeaderBtn, icon = Icon, label = Label })
	local branchHovered = false

	local function restoreBranchIdleStyle()
		if SunsetController.IsEnabled() then
			tween(HeaderBtn, 0.10, {
				BackgroundColor3 = Color3.fromRGB(82, 82, 92),
				BackgroundTransparency = 0.58,
			})
		else
			tween(HeaderBtn, 0.10, {
				BackgroundColor3 = T.PANEL,
				BackgroundTransparency = 0,
			})
		end

		tween(Icon, 0.08, {
			TextColor3 = Color3.fromRGB(225, 225, 232),
		})
	end

	HeaderBtn.MouseEnter:Connect(function()
		branchHovered = true
		tween(HeaderBtn, 0.08, {
			BackgroundColor3 = T.CB_HOVER,
			BackgroundTransparency = SunsetController.IsEnabled() and 0.18 or 0,
		})
		tween(Icon, 0.08, { TextColor3 = T.MARK })
	end)

	HeaderBtn.MouseLeave:Connect(function()
		branchHovered = false
		restoreBranchIdleStyle()
	end)

	local BodyFrame = make("Frame", {
		Parent                 = Wrapper,
		Size                   = UDim2.new(1, 0, 0, open and 2 or 0),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
		ClipsDescendants       = true,
	})
	local BodyContent = make("Frame", {
		Parent                 = BodyFrame,
		Size                   = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
		AutomaticSize          = Enum.AutomaticSize.Y,
	})
	if topLevel then
		BodyContent:SetAttribute("TreeBaseX", 7)
	else
		BodyContent:SetAttribute("TreeBaseX", contentX + 5)
	end
	local BodyLayout = make("UIListLayout", { Parent = BodyContent, Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder })

	local targetHeight = 0
	local function updateTarget(noTween)
		targetHeight = open and (BodyLayout.AbsoluteContentSize.Y + 2) or 0
		Icon.Text = open and "−" or "+"
		if noTween then
			BodyFrame.Size = UDim2.new(1, 0, 0, targetHeight)
			Wrapper.Size   = UDim2.new(1, -2, 0, ROW_H + targetHeight)
		else
			tween(BodyFrame, BRANCH_TWEEN, { Size = UDim2.new(1, 0, 0, targetHeight) })
			tween(Wrapper, BRANCH_TWEEN, { Size = UDim2.new(1, -2, 0, ROW_H + targetHeight) })
		end
	end
	BodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() updateTarget(true) end)
	HeaderBtn.MouseButton1Click:Connect(function()
		open = not open
		updateTarget(false)
		Icon.TextColor3 = T.MARK
		task.delay(0.12, function()
			if Icon and Icon.Parent and not branchHovered then
				restoreBranchIdleStyle()
			end
		end)
	end)
	updateTarget(true)
	return BodyContent, Wrapper
end

local CombatBody = makeBranch(LeftContent, "Combat", true, nil, true, true)
local CamlockBody = makeBranch(CombatBody, "Camlock", false, {}, true, false)
makeKeybindRow(CamlockBody, "Toggle", "CamLockToggle", {}, false)
makeSliderRow(CamlockBody, "Prediction", "Prediction", {}, false)
makeSliderRow(CamlockBody, "Smoothness", "Smoothness", {}, false)
makeDropdownRow(CamlockBody, "Aim Part", {}, false)
makeSliderRow(CamlockBody, "FOV", "FOVRadius", {}, false)
makeToggleRow(CamlockBody, "FOV Circle", "FOVCircle", {}, false)
makeToggleRow(CamlockBody, "Lock Dot", "LockIndicator", {}, false)
makeToggleRow(CamlockBody, "Team Check", "TeamCheck", {}, false)
makeToggleRow(CamlockBody, "Wall Check", "WallCheck", {}, false)
makeToggleRow(CamlockBody, "Show Target", "ShowTarget", {}, true)

local MovementBody = makeBranch(LeftContent, "Movement", true, nil, true, true)
makeToggleRow(MovementBody, "Noclip", "Noclip", {}, false)
makeToggleRow(MovementBody, "Click TP", "ClickTP", {}, false)
makeToggleRow(MovementBody, "Tween Click TP", "TweenClickTP", {}, false, 17)
makeKeybindRow(MovementBody, "Toggle", "TweenClickTPToggle", { true }, false, 7)
makeSliderRow(MovementBody, "Tween Speed", "TweenTPSpeed", { true }, true, 7)

makeToggleRow(MovementBody, "Fly", "Fly", {}, true, 17)
makeKeybindRow(MovementBody, "Fly Toggle", "FlyToggle", {}, false, 17)
makeTreeSpacerRow(MovementBody, 2, 17)
makeFlySpeedRow(MovementBody, {}, true, 17)

local ESPBody = makeBranch(RightContent, "ESP", true, nil, true, true)
makeEspRateRow(ESPBody, {}, false)
makeToggleRow(ESPBody, "DisplayName", "NameESP", {}, false)
makeToggleRow(ESPBody, "Tracers", "Tracers", {}, false)
makeToggleRow(ESPBody, "Friend ESP", "FriendESP", {}, false)
makeToggleRow(ESPBody, "Skeleton", "Skeleton", {}, false)
makeToggleRow(ESPBody, "Outlines", "Outlines", {}, true)
local BoxESPBody = makeBranch(ESPBody, "Box ESP", false, {}, false, false)
makeToggleRow(BoxESPBody, "2D Box", "BoxOutline", {}, false)
makeToggleRow(BoxESPBody, "3D Box", "Box3D", {}, false)
makeToggleRow(BoxESPBody, "Healthbar", "HealthBars", {}, false)
makeToggleRow(BoxESPBody, "Distance", "Distance", {}, true)
local TargetESPBody = makeBranch(ESPBody, "Target - (Beta)", false, {}, true, false)
makeKeybindRow(TargetESPBody, "Keybind", "PriorityKey", {}, false)
makeToggleRow(TargetESPBody, "Priority", "Priority", {}, false)
makeToggleRow(TargetESPBody, "Priority List", "PriorityList", {}, true)

local WorldBody = makeBranch(RightContent, "World", true, nil, true, true)
makeToggleRow(WorldBody, "No Fog", "NoFog", {}, false)
makeToggleRow(WorldBody, "Disable Shadows", "DisableShadows", {}, false)
makeToggleRow(WorldBody, "Low GFX", "LowGFX", {}, false)

local PlayerBody = makeBranch(RightContent, "Player", true, nil, true, true)
makeToggleRow(PlayerBody, "Maxzoom", "Maxzoom", {}, false)
makeToggleRow(PlayerBody, "Free Cam", "FreeCam", {}, true, 16)
makeKeybindRow(PlayerBody, "Free Cam Toggle", "FreeCamToggle", {}, false, 16)
makeSliderRow(PlayerBody, "Speed", "FreeCamSpeed", {}, true, 16)

local dragging  = false
local dragStart = nil
local startPos  = nil

Header.InputBegan:Connect(function(input)
	if waitingForKey then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging  = true
		dragStart = input.Position
		startPos  = Main.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then dragging = false end
		end)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if activeSlider then
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			activeSlider.Set(input.Position.X)
		end
		return
	end
	if dragging and dragStart and startPos then
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = input.Position - dragStart
			Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end
end)

local heldInputNames = {}

UserInputService.InputEnded:Connect(function(input)
	local endedName = inputToKeyName(input)
	if endedName then
		heldInputNames[endedName] = nil
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		activeSlider = nil
		dragging     = false
	end
end)

local function isTweenTPBindHeld()
	local bind = State.Keybinds.TweenClickTPToggle
	if not bind or bind == "" or bind == "..." then
		return false
	end
	return heldInputNames[bind] == true
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	local beganName = inputToKeyName(input)
	if beganName then
		heldInputNames[beganName] = true
	end

	if waitingForKey then
		if input.KeyCode == Enum.KeyCode.Escape then
			waitingForKey.Box.Text = shortKeyName(State.Keybinds[waitingForKey.Name])
			waitingForKey = nil
			return
		end
		local name = inputToKeyName(input)
		if not name then return end
		State.Keybinds[waitingForKey.Name] = name
		waitingForKey.Box.Text = shortKeyName(name)
		waitingForKey = nil
		return
	end

	if gameProcessed then return end
	local keyName = inputToKeyName(input)
	if keyName and State.Keybinds.FlyToggle and keyName == State.Keybinds.FlyToggle and _G.PrivateUI_Fly_Toggle then
		_G.PrivateUI_Fly_Toggle()
	end
	if keyName and State.Keybinds.FreeCamToggle and keyName == State.Keybinds.FreeCamToggle and _G.PrivateUI_FreeCam_Toggle then
		_G.PrivateUI_FreeCam_Toggle()
	end
	if keyName and State.Toggles.AimbotEnabled and State.Keybinds.CamLockToggle
		and keyName == State.Keybinds.CamLockToggle and _G.PrivateUI_CamLock_Toggle then
		_G.PrivateUI_CamLock_Toggle()
	end
	if keyName and State.Keybinds.PriorityKey and keyName == State.Keybinds.PriorityKey
		and State.Toggles.Priority and _G.PrivateUI_Priority_Select
	then
		_G.PrivateUI_Priority_Select()
	end
end)




local camLockActive   = false
local wallCheckCache  = {}
local wallCheckFrame  = 0
local WALLCHECK_INTERVAL = 6

local fovCircle = Drawing.new("Circle")
fovCircle.Visible    = false
fovCircle.Color      = Color3.fromRGB(255, 255, 255)
fovCircle.Thickness  = 1
fovCircle.Transparency = 0.5
fovCircle.Filled     = false
fovCircle.NumSides   = 64
fovCircle.ZIndex     = 8
local fovOutline = Drawing.new("Circle")
fovOutline.Visible = false
fovOutline.Color = Color3.fromRGB(0, 0, 0)
fovOutline.Thickness = 3
fovOutline.Transparency = 0.35
fovOutline.Filled = false
fovOutline.NumSides = 64
fovOutline.ZIndex = 7

local lockDot = Drawing.new("Circle")
lockDot.Visible      = false
lockDot.Color        = Color3.fromRGB(255, 80, 80)
lockDot.Thickness    = 1
lockDot.Transparency = 0
lockDot.Filled       = true
lockDot.Radius       = 4
lockDot.NumSides     = 16
lockDot.ZIndex       = 9

local function camIsEnemy(plr)
	if not State.Toggles.TeamCheck then return true end
	if LocalPlayer.Team == nil or plr.Team == nil then return true end
	return LocalPlayer.Team ~= plr.Team
end

local function camIsValidTarget(plr)
	if plr == nil then return false end
	if not plr.Character then return false end
	local hum = plr.Character:FindFirstChild("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	if not camIsEnemy(plr) then return false end
	if not plr.Character:FindFirstChild("HumanoidRootPart") then return false end
	local localRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local targetRoot = plr.Character:FindFirstChild("HumanoidRootPart")
	if localRoot and targetRoot and (targetRoot.Position - localRoot.Position).Magnitude > (State.Sliders.AimDistance or 20000) then
		return false
	end
	return true
end

local function isClickTPBindHeld()
	local bind = State.Keybinds.ClickTPKey
	if not bind or bind == "" or bind == "..." then
		return false
	end
	return heldInputNames[bind] == true
end

local function playerUnderMouse()
	local mouse = LocalPlayer:GetMouse()
	local hitPart = mouse and mouse.Target
	local character = hitPart and hitPart:FindFirstAncestorOfClass("Model")
	local plr = character and Players:GetPlayerFromCharacter(character)
	if plr ~= LocalPlayer and camIsValidTarget(plr) then
		return plr
	end
	return nil
end

_G.PrivateUI_Priority_Select = function()
	if not State.Toggles.Priority then return end
	local selected = playerUnderMouse() or (camIsValidTarget(camLockedTarget) and camLockedTarget or nil)
	if not selected then return end
	priorityTargets[selected] = not priorityTargets[selected] or nil
	refreshPriorityList()
	if updateEspFrame then
		pcall(function() updateEspFrame(true) end)
	end
end

_G.PrivateUI_Priority_Toggle = function(on)
	State.Toggles.Priority = on == true
	-- Keep marked players stored while the visual layer is disabled.
	if updateEspFrame then
		pcall(function() updateEspFrame(true) end)
	end
end

local function camIsVisible(plr)
	return wallCheckCache[plr] == true
end

local function doWallChecks()
	wallCheckFrame = wallCheckFrame + 1
	if wallCheckFrame < WALLCHECK_INTERVAL then return end
	wallCheckFrame = 0

	Camera = workspace.CurrentCamera
	if not Camera then return end

	local origin = Camera.CFrame.Position
	local rp     = RaycastParams.new()
	rp.FilterDescendantsInstances = { LocalPlayer.Character }
	rp.FilterType = Enum.RaycastFilterType.Exclude

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local wallAimPart = State.AimPart == "Random" and "HumanoidRootPart" or State.AimPart
			local part = plr.Character:FindFirstChild(wallAimPart)
			if part then
				local dir    = part.Position - origin
				local result = workspace:Raycast(origin, dir, rp)
				if result then
					local targetModel = part:FindFirstAncestorOfClass("Model")
					wallCheckCache[plr] = result.Instance:IsDescendantOf(targetModel)
				else
					wallCheckCache[plr] = true
				end
			else
				wallCheckCache[plr] = false
			end
		end
	end
end

Players.PlayerRemoving:Connect(function(plr)
	if camLockedTarget == plr then camLockedTarget = nil end
	if priorityTargets[plr] then
		priorityTargets[plr] = nil
		refreshPriorityList()
	end
	wallCheckCache[plr] = nil
end)

local TargetDisplay = make("Frame", {
	Name = "PrivateUI_TargetDisplay",
	Parent = ScreenGui,
	Size = UDim2.fromOffset(150, 20),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -10, 1, -10),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.22,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 10020,
})
local TargetDisplayText = make("TextLabel", {
	Parent = TargetDisplay,
	Size = UDim2.new(1, -10, 1, 0),
	Position = UDim2.fromOffset(5, 0),
	BackgroundTransparency = 1,
	Text = "",
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextSize = 11,
	Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 10021,
})

local PriorityListOpen = false
local PriorityListArrow = make("TextButton", {
	Name = "PrivateUI_PriorityListArrow",
	Parent = ScreenGui,
	Size = UDim2.fromOffset(24, 42),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -4, 0.5, 0),
	BackgroundColor3 = T.PANEL,
	BorderColor3 = T.BORDER,
	BorderSizePixel = 1,
	Text = "‹",
	TextColor3 = T.TEXT,
	TextSize = 18,
	Font = Enum.Font.GothamBold,
	AutoButtonColor = false,
	Visible = false,
	ZIndex = 10030,
})
make("UICorner", { Parent = PriorityListArrow, CornerRadius = UDim.new(0, 4) })
registerThemed(PriorityListArrow, "BackgroundColor3", "PANEL")
registerThemed(PriorityListArrow, "BorderColor3", "BORDER")
registerThemed(PriorityListArrow, "TextColor3", "TEXT")

local PriorityListPanel = make("Frame", {
	Name = "PrivateUI_PriorityListPanel",
	Parent = ScreenGui,
	Size = UDim2.fromOffset(210, 210),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -34, 0.5, 0),
	BackgroundColor3 = T.BG,
	BorderColor3 = T.BORDER,
	BorderSizePixel = 1,
	Visible = false,
	ZIndex = 10028,
})
make("UICorner", { Parent = PriorityListPanel, CornerRadius = UDim.new(0, 6) })
registerThemed(PriorityListPanel, "BackgroundColor3", "BG")
registerThemed(PriorityListPanel, "BorderColor3", "BORDER")

local PriorityListHeader = make("TextLabel", {
	Parent = PriorityListPanel,
	Size = UDim2.new(1, -12, 0, 28),
	Position = UDim2.fromOffset(8, 0),
	BackgroundTransparency = 1,
	Text = "Priority List",
	TextColor3 = T.TEXT,
	TextSize = 12,
	Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 10029,
})
registerThemed(PriorityListHeader, "TextColor3", "TEXT")

local PriorityListContent = make("ScrollingFrame", {
	Parent = PriorityListPanel,
	Size = UDim2.new(1, -12, 1, -34),
	Position = UDim2.fromOffset(6, 29),
	BackgroundColor3 = T.BODY,
	BorderSizePixel = 0,
	CanvasSize = UDim2.fromOffset(0, 0),
	ScrollBarThickness = 2,
	ScrollBarImageColor3 = T.SCROLL,
	ZIndex = 10029,
})
make("UICorner", { Parent = PriorityListContent, CornerRadius = UDim.new(0, 4) })
registerThemed(PriorityListContent, "BackgroundColor3", "BODY")
registerThemed(PriorityListContent, "ScrollBarImageColor3", "SCROLL")
local PriorityListLayout = make("UIListLayout", {
	Parent = PriorityListContent,
	Padding = UDim.new(0, 2),
	SortOrder = Enum.SortOrder.LayoutOrder,
})

refreshPriorityList = function()
	for _, child in ipairs(PriorityListContent:GetChildren()) do
		if child ~= PriorityListLayout then child:Destroy() end
	end

	local marked = {}
	for plr in pairs(priorityTargets) do
		if plr and plr.Parent == Players then
			table.insert(marked, plr)
		end
	end
	table.sort(marked, function(a, b)
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)

	for _, plr in ipairs(marked) do
		local row = make("Frame", {
			Parent = PriorityListContent,
			Size = UDim2.new(1, -4, 0, 25),
			BackgroundColor3 = T.PANEL,
			BorderSizePixel = 0,
			ZIndex = 10030,
		})
		make("UICorner", { Parent = row, CornerRadius = UDim.new(0, 3) })
		local nameLabel = make("TextLabel", {
			Parent = row,
			Size = UDim2.new(1, -34, 1, 0),
			Position = UDim2.fromOffset(7, 0),
			BackgroundTransparency = 1,
			Text = plr.DisplayName ~= "" and plr.DisplayName or plr.Name,
			TextColor3 = T.TEXT,
			TextSize = 10,
			Font = Enum.Font.GothamBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 10031,
		})
		local removeButton = make("TextButton", {
			Parent = row,
			Size = UDim2.fromOffset(24, 25),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			Text = "×",
			TextColor3 = Color3.fromRGB(255, 78, 78),
			TextSize = 16,
			Font = Enum.Font.GothamBold,
			AutoButtonColor = false,
			ZIndex = 10031,
		})
		removeButton.MouseButton1Click:Connect(function()
			priorityTargets[plr] = nil
			refreshPriorityList()
			if updateEspFrame then pcall(function() updateEspFrame(true) end) end
		end)
	end

	PriorityListContent.CanvasSize = UDim2.fromOffset(0, PriorityListLayout.AbsoluteContentSize.Y + 4)
end

local function setPriorityListOpen(open)
	PriorityListOpen = open == true and State.Toggles.PriorityList
	PriorityListPanel.Visible = PriorityListOpen
	PriorityListArrow.Text = PriorityListOpen and "›" or "‹"
	if PriorityListOpen then refreshPriorityList() end
end

PriorityListArrow.MouseButton1Click:Connect(function()
	setPriorityListOpen(not PriorityListOpen)
end)

_G.PrivateUI_PriorityList_Toggle = function(on)
	State.Toggles.PriorityList = on == true
	PriorityListArrow.Visible = State.Toggles.PriorityList
	if not State.Toggles.PriorityList then
		setPriorityListOpen(false)
	end
end

local lastShownTarget = nil
local function updateTargetDisplay()
	local shown = State.Toggles.ShowTarget and camLockActive and camIsValidTarget(camLockedTarget)
		and camLockedTarget or nil
	if shown then
		if lastShownTarget ~= shown then
			TargetDisplayText.Text = shown.DisplayName ~= "" and shown.DisplayName or shown.Name
			lastShownTarget = shown
		end
		TargetDisplay.Visible = true
	else
		lastShownTarget = nil
		TargetDisplay.Visible = false
	end
end

local CAMLOCK_RENDER_NAME = "PrivateUI_CamLock_Update"
pcall(function() RunService:UnbindFromRenderStep(CAMLOCK_RENDER_NAME) end)
RunService:BindToRenderStep(CAMLOCK_RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function()
	Camera = workspace.CurrentCamera
	if not Camera then return end

	local center = Camera.ViewportSize / 2
	local fovR   = State.Sliders.FOVRadius

	if State.Toggles.AimbotEnabled and State.Toggles.FOVCircle then
		fovCircle.Position = center
		fovCircle.Radius   = fovR
		fovCircle.Thickness = State.Sliders.FOVThickness or 1
		fovCircle.Filled = State.Toggles.FOVFilled == true
		fovCircle.Color = State.Toggles.FOVRainbow
			and Color3.fromHSV((time() * 0.12) % 1, 0.85, 1)
			or (State.Colors.FOV or Color3.new(1, 1, 1))
		fovCircle.Visible  = true
		fovOutline.Position = center
		fovOutline.Radius = fovR
		fovOutline.Thickness = (State.Sliders.FOVThickness or 1) + 2
		fovOutline.Visible = State.Toggles.FOVOutline == true
	else
		fovCircle.Visible  = false
		fovOutline.Visible = false
	end

	if not camLockActive then
		lockDot.Visible = false
		updateTargetDisplay()
		return
	end

	if State.Toggles.WallCheck then doWallChecks() end

	if camLockedTarget ~= nil and not camIsValidTarget(camLockedTarget) then
		camLockedTarget = nil
	end
	if not State.Toggles.StickyAim then camLockedTarget = nil end

	if camLockedTarget == nil then
		local bestTarget, bestDist = nil, fovR

		for _, plr in ipairs(Players:GetPlayers()) do
			if plr == LocalPlayer then continue end
			if not camIsValidTarget(plr) then continue end
			if State.Toggles.WallCheck and not camIsVisible(plr) then continue end

			local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				local spos, onScreen = Camera:WorldToViewportPoint(hrp.Position)
				if onScreen then
					local dist = (Vector2.new(spos.X, spos.Y) - center).Magnitude
					if dist < bestDist then
						bestDist   = dist
						bestTarget = plr
					end
				end
			end
		end

		camLockedTarget = bestTarget
	end

	updateTargetDisplay()

	if camLockedTarget then
		local resolvedAimPart = State.AimPart
		if resolvedAimPart == "Random" then
			resolvedAimPart = math.floor(time() * 2) % 2 == 0 and "Head" or "HumanoidRootPart"
		end
		local aimPart = camLockedTarget.Character and (
			camLockedTarget.Character:FindFirstChild(resolvedAimPart) or
			camLockedTarget.Character:FindFirstChild("HumanoidRootPart")
		)

		local root = camLockedTarget.Character and camLockedTarget.Character:FindFirstChild("HumanoidRootPart")

		if aimPart and root then
			local velocity = root.AssemblyLinearVelocity
			local vel
			if State.PredictionMode == "Complex" then
				vel = Vector3.new(
					velocity.X * (State.Sliders.PredictionX or 0),
					velocity.Y * (State.Sliders.PredictionY or 0),
					velocity.Z * (State.Sliders.PredictionX or 0)
				)
			else
				vel = velocity * (State.Sliders.Prediction or 0)
			end
			local smoothness = State.Toggles.SmoothnessEnabled
				and math.max(State.Sliders.Smoothness or 1, 1) or 1
			local sensitivity = math.clamp(State.Sliders.AimSensitivity or 0.4, 0.05, 1)

			Camera.CFrame = Camera.CFrame:Lerp(
				CFrame.new(Camera.CFrame.Position, aimPart.Position + vel),
				math.clamp(sensitivity / smoothness, 0.01, 1)
			)

			if State.Toggles.LockIndicator then
				local sp, onScreen = Camera:WorldToViewportPoint(aimPart.Position + vel)
				if onScreen then
					lockDot.Position = Vector2.new(sp.X, sp.Y)
					lockDot.Visible  = true
				else
					lockDot.Visible = false
				end
			else
				lockDot.Visible = false
			end
		else
			lockDot.Visible = false
		end
	else
		lockDot.Visible = false
	end
end)

_G.PrivateUI_CamLock_Toggle = function()
	camLockActive = not camLockActive

	if not camLockActive then
		camLockedTarget  = nil
		fovCircle.Visible = false
		fovOutline.Visible = false
		lockDot.Visible   = false
		updateTargetDisplay()
	end
end

_G.PrivateUI_AimbotEnabled_Toggle = function(on)
	State.Toggles.AimbotEnabled = on == true
	if not State.Toggles.AimbotEnabled and camLockActive then
		_G.PrivateUI_CamLock_Toggle()
	end
end

-- Modern crosshair renderer. This replaces the previous fixed reticle and is
-- intentionally made from lightweight UI frames for executor compatibility.
local CrosshairRoot = make("Frame", {
	Name = "PrivateUI_Crosshair",
	Parent = ScreenGui,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(180, 180),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 15000,
})

local CrosshairParts = {}
for index = 1, 8 do
	local glow = make("Frame", {
		Parent = CrosshairRoot,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = State.Colors.Crosshair,
		BackgroundTransparency = 0.78,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 15000,
	})
	make("UICorner", { Parent = glow, CornerRadius = UDim.new(1, 0) })
	local outline = make("Frame", {
		Parent = CrosshairRoot,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 15001,
	})
	make("UICorner", { Parent = outline, CornerRadius = UDim.new(1, 0) })
	local line = make("Frame", {
		Parent = CrosshairRoot,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = State.Colors.Crosshair,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 15002,
	})
	make("UICorner", { Parent = line, CornerRadius = UDim.new(1, 0) })
	CrosshairParts[index] = { Glow = glow, Outline = outline, Line = line }
end
local CrosshairCenterGlow = make("Frame", {
	Parent = CrosshairRoot,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(90, 90),
	BackgroundColor3 = State.Colors.Crosshair,
	BackgroundTransparency = 0.76,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 15000,
})
make("UICorner", { Parent = CrosshairCenterGlow, CornerRadius = UDim.new(1, 0) })
local CrosshairCenterOutline = make("Frame", {
	Parent = CrosshairRoot,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(90, 90),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 15001,
})
make("UICorner", { Parent = CrosshairCenterOutline, CornerRadius = UDim.new(1, 0) })
local CrosshairCenterDot = make("Frame", {
	Parent = CrosshairRoot,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(90, 90),
	BackgroundColor3 = State.Colors.Crosshair,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 15002,
})
make("UICorner", { Parent = CrosshairCenterDot, CornerRadius = UDim.new(1, 0) })

local crosshairRotation = 0
local CROSSHAIR_RENDER_NAME = "PrivateUI_ModernCrosshair"
pcall(function() RunService:UnbindFromRenderStep(CROSSHAIR_RENDER_NAME) end)
RunService:BindToRenderStep(CROSSHAIR_RENDER_NAME, Enum.RenderPriority.Last.Value, function(deltaTime)
	local enabled = State.Toggles.CrosshairEnabled == true
	CrosshairRoot.Visible = enabled
	if not enabled then return end

	Camera = workspace.CurrentCamera or Camera
	local center = UserInputService:GetMouseLocation()
	if State.Toggles.CrosshairFollowTarget and camLockedTarget and Camera then
		local character = camLockedTarget.Character
		local aimPart = character and (
			character:FindFirstChild(State.AimPart)
			or character:FindFirstChild("HumanoidRootPart")
		)
		if aimPart then
			local point, onScreen = Camera:WorldToViewportPoint(aimPart.Position)
			if onScreen then center = Vector2.new(point.X, point.Y) end
		end
	end
	CrosshairRoot.Position = UDim2.fromOffset(center.X, center.Y)

	if State.CrosshairStyle == "Spin" then
		local speed = tonumber(State.Sliders.CrosshairRotationSpeed) or 1
		crosshairRotation = (crosshairRotation + (deltaTime * speed * 45)) % 360
	else
		crosshairRotation = 0
	end
	CrosshairRoot.Rotation = crosshairRotation

	local segmentCount = math.clamp(math.floor((State.Sliders.CrosshairSegments or 4) + 0.5), 2, 8)
	local length = math.clamp(State.Sliders.CrosshairLength or 18, 5, 40)
	local gap = math.clamp(State.Sliders.CrosshairGap or 5, 1, 20)
	local thickness = math.clamp(State.Sliders.CrosshairThickness or 2, 1, 8)
	local outlineThickness = math.clamp(State.Sliders.CrosshairOutlineThickness or 1.5, 1, 4)
	local color = State.Colors.Crosshair or Color3.new(1, 1, 1)
	local outlined = State.Toggles.CrosshairOutline == true
	local radius = gap + (length / 2)
	local dotEnabled = State.Toggles.CrosshairCenterDot == true
	local dotRadius = math.clamp(State.Sliders.CrosshairDotRadius or 2, 1, 8)
	CrosshairCenterGlow.Visible = dotEnabled
	CrosshairCenterOutline.Visible = dotEnabled and outlined
	CrosshairCenterDot.Visible = dotEnabled
	CrosshairCenterGlow.Size = UDim2.fromOffset((dotRadius * 2) + 7, (dotRadius * 2) + 7)
	CrosshairCenterOutline.Size = UDim2.fromOffset(
		(dotRadius * 2) + (outlineThickness * 2),
		(dotRadius * 2) + (outlineThickness * 2)
	)
	CrosshairCenterDot.Size = UDim2.fromOffset(dotRadius * 2, dotRadius * 2)
	CrosshairCenterGlow.BackgroundColor3 = color
	CrosshairCenterDot.BackgroundColor3 = color

	for index, part in ipairs(CrosshairParts) do
		local visible = index <= segmentCount
		local angle = ((index - 1) / segmentCount) * 360 - 90
		local radians = math.rad(angle)
		local x = 90 + (math.cos(radians) * radius)
		local y = 90 + (math.sin(radians) * radius)

		part.Glow.Visible = visible
		part.Outline.Visible = visible and outlined
		part.Line.Visible = visible
		if visible then
			for _, item in ipairs({ part.Glow, part.Outline, part.Line }) do
				item.Position = UDim2.fromOffset(x, y)
				item.Rotation = angle
			end
			part.Glow.Size = UDim2.fromOffset(length + 7, thickness + 7)
			part.Outline.Size = UDim2.fromOffset(length + (outlineThickness * 2), thickness + (outlineThickness * 2))
			part.Line.Size = UDim2.fromOffset(length, thickness)
			part.Glow.BackgroundColor3 = color
			part.Line.BackgroundColor3 = color
		end
	end
end)

do
	local oofMarkers = {}
	local radarBlips = {}
	local radarAngle = 0
	local radarWasEnabled = false

	local RadarPanel = make("Frame", {
		Name = "PrivateUI_Radar",
		Parent = ScreenGui,
		Position = UDim2.fromOffset(18, 72),
		Size = UDim2.fromOffset(200, 200),
		BackgroundColor3 = Color3.fromRGB(10, 10, 12),
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 16000,
	})
	make("UICorner", { Parent = RadarPanel, CornerRadius = UDim.new(0, 5) })
	make("UIStroke", {
		Parent = RadarPanel,
		Color = Color3.fromRGB(50, 47, 42),
		Transparency = 0.52,
		Thickness = 1,
	})
	local RadarHeader = make("TextButton", {
		Parent = RadarPanel,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Text = "◎  Radar",
		TextColor3 = Color3.fromRGB(217, 157, 35),
		TextSize = 12,
		Font = Enum.Font.BuilderSansMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false,
		ZIndex = 16005,
	})
	make("UIPadding", { Parent = RadarHeader, PaddingLeft = UDim.new(0, 10) })
	local RadarCount = make("TextLabel", {
		Parent = RadarPanel,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -9, 0, 0),
		Size = UDim2.fromOffset(44, 28),
		BackgroundTransparency = 1,
		Text = "0",
		TextColor3 = Color3.fromRGB(112, 107, 98),
		TextSize = 10,
		Font = Enum.Font.BuilderSansMedium,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 16006,
	})
	local RadarField = make("Frame", {
		Parent = RadarPanel,
		Position = UDim2.fromOffset(8, 30),
		Size = UDim2.fromOffset(184, 162),
		BackgroundColor3 = Color3.fromRGB(8, 8, 10),
		BackgroundTransparency = 0.38,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 16001,
	})
	make("UICorner", { Parent = RadarField, CornerRadius = UDim.new(0, 3) })
	make("UIStroke", {
		Parent = RadarField,
		Color = Color3.fromRGB(48, 45, 40),
		Transparency = 0.82,
		Thickness = 1,
	})
	for _, diameter in ipairs({ 44, 88, 134 }) do
		local ring = make("Frame", {
			Parent = RadarField,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(diameter, diameter),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 16002,
		})
		make("UICorner", { Parent = ring, CornerRadius = UDim.new(1, 0) })
		make("UIStroke", {
			Parent = ring,
			Color = Color3.fromRGB(111, 92, 58),
			Transparency = 0.87,
			Thickness = 1,
		})
	end
	local RadarAxisH = make("Frame", {
		Parent = RadarField,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -20, 0, 1),
		BackgroundColor3 = Color3.fromRGB(111, 92, 58),
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
		ZIndex = 16002,
	})
	local RadarAxisV = RadarAxisH:Clone()
	RadarAxisV.Parent = RadarField
	RadarAxisV.Size = UDim2.new(0, 1, 1, -20)
	local RadarSweep = make("Frame", {
		Parent = RadarField,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 16003,
	})
	local RadarSweepBeam = make("Frame", {
		Parent = RadarSweep,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(74, 7),
		BackgroundColor3 = Color3.fromRGB(205, 145, 30),
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		ZIndex = 16003,
	})
	make("UIGradient", {
		Parent = RadarSweepBeam,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.38),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	for text, position in pairs({
		N = UDim2.new(0.5, -6, 0, 1),
		E = UDim2.new(1, -15, 0.5, -8),
		S = UDim2.new(0.5, -6, 1, -17),
		W = UDim2.new(0, 3, 0.5, -8),
	}) do
		make("TextLabel", {
			Parent = RadarField,
			Position = position,
			Size = UDim2.fromOffset(12, 16),
			BackgroundTransparency = 1,
			Text = text,
			TextColor3 = Color3.fromRGB(125, 91, 28),
			TextTransparency = 0.20,
			TextSize = 9,
			Font = Enum.Font.BuilderSansBold,
			ZIndex = 16006,
		})
	end
	local RadarSelf = make("Frame", {
		Parent = RadarField,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(5, 5),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 16007,
	})
	make("UICorner", { Parent = RadarSelf, CornerRadius = UDim.new(1, 0) })

	local draggingRadar = false
	local radarDragStart, radarStartPosition
	RadarHeader.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingRadar = true
			radarDragStart = input.Position
			radarStartPosition = RadarPanel.Position
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingRadar = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if draggingRadar and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - radarDragStart
			RadarPanel.Position = UDim2.new(
				radarStartPosition.X.Scale, radarStartPosition.X.Offset + delta.X,
				radarStartPosition.Y.Scale, radarStartPosition.Y.Offset + delta.Y
			)
		end
	end)

	local function getOofMarker(player)
		local marker = oofMarkers[player]
		if marker then return marker end
		local root = make("Frame", {
			Parent = ScreenGui,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(46, 46),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 15990,
		})
		local avatar = make("ImageLabel", {
			Parent = root,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(26, 26),
			BackgroundColor3 = Color3.fromRGB(18, 20, 25),
			BorderSizePixel = 0,
			Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(player.UserId) .. "&w=48&h=48",
			ZIndex = 15991,
		})
		make("UICorner", { Parent = avatar, CornerRadius = UDim.new(1, 0) })
		make("UIStroke", { Parent = avatar, Color = State.Colors.OOFArrow, Thickness = 1, Transparency = 0.1 })
		local arrow = make("TextLabel", {
			Parent = root,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(44, 44),
			BackgroundTransparency = 1,
			Text = "▲",
			TextColor3 = State.Colors.OOFArrow,
			TextSize = 16,
			Font = Enum.Font.BuilderSansBold,
			ZIndex = 15992,
		})
		marker = { Root = root, Avatar = avatar, Arrow = arrow }
		oofMarkers[player] = marker
		return marker
	end

	local function getRadarBlip(player)
		local blip = radarBlips[player]
		if blip then return blip end
		blip = make("ImageLabel", {
			Parent = RadarField,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = Color3.fromRGB(20, 22, 27),
			BorderSizePixel = 0,
			Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(player.UserId) .. "&w=48&h=48",
			Visible = false,
			ZIndex = 16008,
		})
		make("UICorner", { Parent = blip, CornerRadius = UDim.new(1, 0) })
		make("UIStroke", { Parent = blip, Color = Color3.fromRGB(202, 145, 35), Thickness = 1, Transparency = 0.08 })
		radarBlips[player] = blip
		return blip
	end

	local OVERLAY_RENDER_NAME = "PrivateUI_OOFAndRadar"
	pcall(function() RunService:UnbindFromRenderStep(OVERLAY_RENDER_NAME) end)
	RunService:BindToRenderStep(OVERLAY_RENDER_NAME, Enum.RenderPriority.Last.Value, function(deltaTime)
		Camera = workspace.CurrentCamera or Camera
		if not Camera then return end
		local viewport = Camera.ViewportSize
		local center = viewport / 2
		local oofEnabled = State.Toggles.OOFArrow == true
		local radarEnabled = State.Toggles.Radar == true
		if radarEnabled and not radarWasEnabled then
			RadarPanel.Position = UDim2.fromOffset(18, 72)
		end
		radarWasEnabled = radarEnabled
		RadarPanel.Visible = radarEnabled
		radarAngle = (radarAngle + deltaTime * 72) % 360
		RadarSweep.Rotation = radarAngle

		local localRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		local radarPlayerCount = 0
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer then
				local character = player.Character
				local rootPart = character and character:FindFirstChild("HumanoidRootPart")
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local alive = rootPart and humanoid and humanoid.Health > 0

				local marker = oofMarkers[player]
				if oofEnabled and not marker then marker = getOofMarker(player) end
				if marker and oofEnabled and alive then
					local projected, onScreen = Camera:WorldToViewportPoint(rootPart.Position)
					if not onScreen or projected.Z <= 0 then
						local offset = Vector2.new(projected.X, projected.Y) - center
						if projected.Z <= 0 then offset = -offset end
						if offset.Magnitude < 0.001 then offset = Vector2.new(0, -1) end
						local direction = offset.Unit
						local requestedRadius = State.Sliders.OOFRadius or 234
						local maximumRadius = math.max(40, math.min(viewport.X, viewport.Y) / 2 - 34)
						local radius = math.min(requestedRadius, maximumRadius)
						local position = center + (direction * radius)
						local size = State.Sliders.OOFArrowSize or 7
						local avatarDiameter = 28
						local arrowTextSize = math.floor(size * 2.2)
						local arrowOffset = (avatarDiameter / 2) + (arrowTextSize * 0.55) + 4
						marker.Root.Position = UDim2.fromOffset(position.X, position.Y)
						marker.Avatar.Size = UDim2.fromOffset(avatarDiameter, avatarDiameter)
						marker.Arrow.TextSize = arrowTextSize
						marker.Arrow.Position = UDim2.fromOffset(
							23 + (direction.X * arrowOffset),
							23 + (direction.Y * arrowOffset)
						)
						marker.Arrow.Rotation = math.deg(math.atan2(direction.Y, direction.X)) + 90
						marker.Arrow.TextColor3 = State.Colors.OOFArrow
						marker.Root.Visible = true
					else
						marker.Root.Visible = false
					end
				elseif marker then
					marker.Root.Visible = false
				end

				local blip = radarBlips[player]
				if radarEnabled and not blip then blip = getRadarBlip(player) end
				if blip and radarEnabled and alive and localRoot then
					radarPlayerCount = radarPlayerCount + 1
					local relative = rootPart.Position - localRoot.Position
					local scale = 0.42
					local x = math.clamp(relative.X * scale, -82, 82)
					local y = math.clamp(relative.Z * scale, -74, 74)
					blip.Position = UDim2.fromOffset(92 + x, 81 + y)
					blip.Visible = true
				elseif blip then
					blip.Visible = false
				end
			end
		end
		RadarCount.Text = tostring(radarPlayerCount)
	end)

	Players.PlayerRemoving:Connect(function(player)
		if oofMarkers[player] then oofMarkers[player].Root:Destroy(); oofMarkers[player] = nil end
		if radarBlips[player] then radarBlips[player]:Destroy(); radarBlips[player] = nil end
	end)
end


local refreshToggleVisual

local noclipConnection = nil
local noclipSavedCollisions = {}

local function getMoveCharacter()
	return LocalPlayer.Character
end

local function getMoveRoot()
	local character = getMoveCharacter()
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function getMoveHumanoid()
	local character = getMoveCharacter()
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function saveCollisionState(character)
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") and noclipSavedCollisions[part] == nil then
			noclipSavedCollisions[part] = part.CanCollide
		end
	end
end

local function setCharacterCollision(character, canCollide)
	if not character then return end
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			pcall(function() part.CanCollide = canCollide end)
		end
	end
end

local function restoreCollisionState(character)
	if character then
		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") then
				local saved = noclipSavedCollisions[part]
				pcall(function()
					if part.Name == "HumanoidRootPart" then
						part.CanCollide = false
					elseif saved ~= nil then
						part.CanCollide = saved
					else
						part.CanCollide = false
					end
				end)
			end
		end
	end
	table.clear(noclipSavedCollisions)
end

local function stopNoclip()
	if noclipConnection then
		pcall(function() noclipConnection:Disconnect() end)
		noclipConnection = nil
	end
	restoreCollisionState(getMoveCharacter())
	State.Toggles.Noclip = false
	refreshToggleVisual("Noclip")
end

local function startNoclip()
	if noclipConnection then return end
	State.Toggles.Noclip = true
	refreshToggleVisual("Noclip")
	saveCollisionState(getMoveCharacter())
	noclipConnection = RunService.Stepped:Connect(function()
		local character = getMoveCharacter()
		if not character then return end
		saveCollisionState(character)
		setCharacterCollision(character, false)
	end)
end

_G.PrivateUI_Noclip_Toggle = function(forceState)
	if forceState == false then
		stopNoclip()
	else
		startNoclip()
	end
end

local clickTpConnection = nil
local tweenTpConnection = nil
local tweenClickConnection = nil
local activeTweenTP = nil

local function getMouseHitPosition()
	local mouse = LocalPlayer:GetMouse()
	if mouse and mouse.Hit then
		return mouse.Hit.Position
	end
	return nil
end

local function teleportToPosition(position)
	local root = getMoveRoot()
	local humanoid = getMoveHumanoid()
	if not root or not position then return end
	local yOffset = 3
	if humanoid then
		yOffset = math.max(3, humanoid.HipHeight + 2)
	end
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CFrame.new(position + Vector3.new(0, yOffset, 0))
	end)
end

local ARRIVAL_HEIGHT = 3
local MAX_TWEEN_TP_DISTANCE = 2000

local function cancelTweenTP()
	if activeTweenTP then
		pcall(function() activeTweenTP:Cancel() end)
		activeTweenTP = nil
	end
end

local function tweenTeleportToPosition(position)
	local root = getMoveRoot()
	local humanoid = getMoveHumanoid()
	if not root or not humanoid or not position then return end
	if humanoid.Health <= 0 then return end

	cancelTweenTP()

	local offsetDestination = position + Vector3.new(0, ARRIVAL_HEIGHT, 0)
	local distance = (offsetDestination - root.Position).Magnitude
	if distance <= 0.1 then return end
	if distance > MAX_TWEEN_TP_DISTANCE then
		warn("Destination is too far away.")
		return
	end

	local speed = math.max(5, tonumber(State.Sliders.TweenTPSpeed) or 110)
	local duration = distance / speed
	local targetCFrame = CFrame.new(offsetDestination) * root.CFrame.Rotation

	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)

	activeTweenTP = TweenService:Create(
		root,
		TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
		{ CFrame = targetCFrame }
	)

	activeTweenTP:Play()
	local completedConn
	completedConn = activeTweenTP.Completed:Connect(function()
		if completedConn then completedConn:Disconnect() completedConn = nil end
		activeTweenTP = nil
		if root and root.Parent then
			pcall(function()
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end)
end
local function removeLegacyTpTools()
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if item:IsA("Tool") and item.Name == "TP Tool" then
				pcall(function() item:Destroy() end)
			end
		end
	end
	local character = getMoveCharacter()
	if character then
		for _, item in ipairs(character:GetChildren()) do
			if item:IsA("Tool") and item.Name == "TP Tool" then
				pcall(function() item:Destroy() end)
			end
		end
	end
end

local function stopClickTP()
	if clickTpConnection then
		pcall(function() clickTpConnection:Disconnect() end)
		clickTpConnection = nil
	end
	removeLegacyTpTools()
	State.Toggles.ClickTP = false
	refreshToggleVisual("ClickTP")
end

local function startClickTP()
	if clickTpConnection then return end
	removeLegacyTpTools()
	State.Toggles.ClickTP = true
	refreshToggleVisual("ClickTP")
	local lastUse = 0
	clickTpConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or UserInputService:GetFocusedTextBox() then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if not State.Toggles.ClickTP or not isClickTPBindHeld() then return end
		if tick() - lastUse < 0.15 then return end
		lastUse = tick()
		local pos = getMouseHitPosition()
		if pos then teleportToPosition(pos) end
	end)
end

_G.PrivateUI_ClickTP_Create = startClickTP
_G.PrivateUI_ClickTP_Remove = stopClickTP
_G.PrivateUI_ClickTP_Toggle = function(forceState)
	if forceState == false then stopClickTP() else startClickTP() end
end

local function stopTweenClickTP()
	if tweenClickConnection then
		pcall(function() tweenClickConnection:Disconnect() end)
		tweenClickConnection = nil
	end
	cancelTweenTP()
	local root = getMoveRoot()
	if root then
		pcall(function()
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
	end
	State.Toggles.TweenClickTP = false
	refreshToggleVisual("TweenClickTP")
end

local function startTweenClickTP()
	if tweenClickConnection then return end
	State.Toggles.TweenClickTP = true
	refreshToggleVisual("TweenClickTP")
	tweenClickConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if UserInputService:GetFocusedTextBox() then return end
		if not isTweenTPBindHeld() then return end
		local mouse = LocalPlayer:GetMouse()
		if not mouse or not mouse.Target then return end
		tweenTeleportToPosition(mouse.Hit.Position)
	end)
end

_G.PrivateUI_TweenClickTP_Toggle = function(forceState)
	if forceState == false then
		stopTweenClickTP()
	else
		startTweenClickTP()
	end
end

LocalPlayer.CharacterAdded:Connect(function()
	cancelTweenTP()
	task.wait(0.25)
	if State.Toggles.Noclip then
		if noclipConnection then pcall(function() noclipConnection:Disconnect() end); noclipConnection = nil end
		table.clear(noclipSavedCollisions)
		startNoclip()
	end
	if State.Toggles.ClickTP then
		startClickTP()
	end
end)



_G.PrivateUI_PlayerWorld = _G.PrivateUI_PlayerWorld or {}
do
	local P = _G.PrivateUI_PlayerWorld
	P.saved = P.saved or {}
	P.fxSaved = P.fxSaved or {}
	P.lowSaved = P.lowSaved or {}
	P.optSaved = P.optSaved or {}
	P.optDisabledTextures = P.optDisabledTextures or {}
	local LightingSvc = game:GetService("Lighting")
	local Terrain = workspace:FindFirstChildOfClass("Terrain")

	local function root()
		local c = LocalPlayer.Character
		return c and c:FindFirstChild("HumanoidRootPart")
	end
	local function hum()
		local c = LocalPlayer.Character
		return c and c:FindFirstChildOfClass("Humanoid")
	end
	local function isCharacterObject(obj)
		local model = obj:FindFirstAncestorOfClass("Model")
		if not model then return false end
		if model == LocalPlayer.Character then return true end
		return Players:GetPlayerFromCharacter(model) ~= nil
	end
	local function refreshToggle(name)
		pcall(function() refreshToggleVisual(name) end)
	end

	_G.PrivateUI_Maxzoom_Toggle = function(on)
		State.Toggles.Maxzoom = on and true or false
		if on then
			P.saved.maxZoom = P.saved.maxZoom or LocalPlayer.CameraMaxZoomDistance
			pcall(function() LocalPlayer.CameraMaxZoomDistance = 1000000 end)
			pcall(function() game:GetService("StarterPlayer").CameraMaxZoomDistance = 1000000 end)
		else
			pcall(function() LocalPlayer.CameraMaxZoomDistance = P.saved.maxZoom or 400 end)
		end
		refreshToggle("Maxzoom")
	end

	_G.PrivateUI_CamFOV_Toggle = function(on)
		State.Toggles.CamFOV = on and true or false
		local camera = workspace.CurrentCamera
		if camera then
			if P.saved.cameraFov == nil then P.saved.cameraFov = camera.FieldOfView end
			camera.FieldOfView = on and (State.Sliders.CamFOV or 70) or P.saved.cameraFov
		end
		refreshToggle("CamFOV")
	end

	_G.PrivateUI_NoFog_Toggle = function(on)
		State.Toggles.NoFog = on and true or false
		if on then
			if P.fxSaved.fogEnd == nil then
				P.fxSaved.fogEnd = LightingSvc.FogEnd
				P.fxSaved.fogStart = LightingSvc.FogStart
				P.fxSaved.atmos = {}
				for _, obj in ipairs(LightingSvc:GetDescendants()) do
					if obj:IsA("Atmosphere") then
						P.fxSaved.atmos[obj] = { Density = obj.Density, Haze = obj.Haze }
					end
				end
			end
			LightingSvc.FogStart = 1000000
			LightingSvc.FogEnd = 1000000
			for obj in pairs(P.fxSaved.atmos or {}) do
				pcall(function()
					obj.Density = 0
					obj.Haze = 0
				end)
			end
		else
			pcall(function() LightingSvc.FogEnd = P.fxSaved.fogEnd or LightingSvc.FogEnd end)
			pcall(function() LightingSvc.FogStart = P.fxSaved.fogStart or LightingSvc.FogStart end)
			for obj, old in pairs(P.fxSaved.atmos or {}) do
				pcall(function()
					obj.Density = old.Density
					obj.Haze = old.Haze
				end)
			end
			P.fxSaved = {}
		end
		refreshToggle("NoFog")
	end

	_G.PrivateUI_NoBlur_Toggle = function(on)
		State.Toggles.NoBlur = on and true or false
		P.saved.blurEffects = P.saved.blurEffects or {}
		for _, obj in ipairs(LightingSvc:GetDescendants()) do
			if obj:IsA("BlurEffect") and obj.Name ~= "PrivateUI_InterfaceBlur" then
				if P.saved.blurEffects[obj] == nil then
					P.saved.blurEffects[obj] = { Enabled = obj.Enabled, Size = obj.Size }
				end
				obj.Enabled = not on and P.saved.blurEffects[obj].Enabled or false
				if not on then obj.Size = P.saved.blurEffects[obj].Size end
			end
		end
		refreshToggle("NoBlur")
	end

	_G.PrivateUI_DisableScreenEffects_Toggle = function(on)
		State.Toggles.DisableScreenEffects = on and true or false
		P.saved.screenEffects = P.saved.screenEffects or {}
		for _, obj in ipairs(LightingSvc:GetDescendants()) do
			if obj:IsA("BloomEffect") or obj:IsA("ColorCorrectionEffect")
				or obj:IsA("SunRaysEffect") or obj:IsA("DepthOfFieldEffect")
			then
				if P.saved.screenEffects[obj] == nil then P.saved.screenEffects[obj] = obj.Enabled end
				obj.Enabled = on and false or P.saved.screenEffects[obj]
			end
		end
		refreshToggle("DisableScreenEffects")
	end

	_G.PrivateUI_WorldAmbience_Toggle = function(on)
		State.Toggles.WorldAmbienceEnabled = on and true or false
		if P.saved.ambient == nil then
			P.saved.ambient = LightingSvc.Ambient
			P.saved.outdoorAmbient = LightingSvc.OutdoorAmbient
		end
		if on then
			local intensity = State.Sliders.WorldAmbience or 0.5
			LightingSvc.Ambient = State.Colors.Ambience * intensity
			LightingSvc.OutdoorAmbient = State.Colors.Ambience * intensity
		else
			LightingSvc.Ambient = P.saved.ambient
			LightingSvc.OutdoorAmbient = P.saved.outdoorAmbient
		end
		refreshToggle("WorldAmbienceEnabled")
	end

	_G.PrivateUI_WorldGlow_Toggle = function(on)
		State.Toggles.WorldGlow = on and true or false
		local glow = LightingSvc:FindFirstChild("PrivateUI_WorldGlow")
		if on and not glow then
			glow = Instance.new("BloomEffect")
			glow.Name = "PrivateUI_WorldGlow"
			glow.Intensity = 0.35
			glow.Size = 24
			glow.Threshold = 1.2
			glow.Parent = LightingSvc
		end
		if glow then glow.Enabled = on end
		refreshToggle("WorldGlow")
	end

	_G.PrivateUI_FullBright_Toggle = function(on)
		State.Toggles.FullBright = on and true or false
		if P.saved.fullBright == nil then
			P.saved.fullBright = {
				Brightness = LightingSvc.Brightness,
				Ambient = LightingSvc.Ambient,
				OutdoorAmbient = LightingSvc.OutdoorAmbient,
			}
		end
		if on then
			LightingSvc.Brightness = 3
			LightingSvc.Ambient = Color3.fromRGB(255, 255, 255)
			LightingSvc.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
		else
			LightingSvc.Brightness = State.Sliders.WorldBrightness or P.saved.fullBright.Brightness
			if State.Toggles.WorldAmbienceEnabled then
				_G.PrivateUI_WorldAmbience_Toggle(true)
			else
				LightingSvc.Ambient = P.saved.fullBright.Ambient
				LightingSvc.OutdoorAmbient = P.saved.fullBright.OutdoorAmbient
			end
		end
		refreshToggle("FullBright")
	end

	_G.PrivateUI_ApplyWorldLighting = function()
		if not State.Toggles.FullBright then
			LightingSvc.Brightness = State.Sliders.WorldBrightness or 2
		end
		LightingSvc.ExposureCompensation = State.Sliders.WorldExposure or 0
		LightingSvc.ClockTime = State.Sliders.WorldClockTime or 12
		LightingSvc.SunAngularSize = State.Sliders.SunAngularSize or 11
		LightingSvc.MoonAngularSize = State.Sliders.MoonAngularSize or 11
		if State.Toggles.WorldAmbienceEnabled then
			local intensity = State.Sliders.WorldAmbience or 0.5
			LightingSvc.Ambient = State.Colors.Ambience * intensity
			LightingSvc.OutdoorAmbient = State.Colors.Ambience * intensity
		end
		if not State.Toggles.NoBlur then
			for _, obj in ipairs(LightingSvc:GetDescendants()) do
				if obj:IsA("BlurEffect") and obj.Name ~= "PrivateUI_InterfaceBlur" then
					obj.Size = State.Sliders.WorldBlur or 0
				end
			end
		end
	end

	RunService.Heartbeat:Connect(function(deltaTime)
		local speed = State.Sliders.WorldTimeSpeed or 0
		if speed > 0 then
			State.Sliders.WorldClockTime = ((State.Sliders.WorldClockTime or LightingSvc.ClockTime) + (deltaTime * speed)) % 24
		end
		LightingSvc.ClockTime = State.Sliders.WorldClockTime or 12
		LightingSvc.SunAngularSize = State.Sliders.SunAngularSize or 11
		LightingSvc.MoonAngularSize = State.Sliders.MoonAngularSize or 11
		LightingSvc.ExposureCompensation = State.Sliders.WorldExposure or 0
		if State.Toggles.FullBright then
			LightingSvc.Brightness = 3
			LightingSvc.Ambient = Color3.fromRGB(255, 255, 255)
			LightingSvc.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
		else
			LightingSvc.Brightness = State.Sliders.WorldBrightness or 2
			if State.Toggles.WorldAmbienceEnabled then
				local intensity = State.Sliders.WorldAmbience or 0.5
				LightingSvc.Ambient = State.Colors.Ambience * intensity
				LightingSvc.OutdoorAmbient = State.Colors.Ambience * intensity
			end
		end
		if State.Toggles.NoFog then
			LightingSvc.FogStart = 1000000
			LightingSvc.FogEnd = 1000000
		end
		if State.Toggles.DisableShadows then LightingSvc.GlobalShadows = false end
		if State.Toggles.CamFOV and workspace.CurrentCamera then
			workspace.CurrentCamera.FieldOfView = State.Sliders.CamFOV or 70
		end
	end)

	_G.PrivateUI_DisableShadows_Toggle = function(on)
		State.Toggles.DisableShadows = on and true or false
		if on then
			if P.saved.globalShadows == nil then P.saved.globalShadows = LightingSvc.GlobalShadows end
			LightingSvc.GlobalShadows = false
		else
			if P.saved.globalShadows ~= nil then LightingSvc.GlobalShadows = P.saved.globalShadows end
		end
		refreshToggle("DisableShadows")
	end

	local function applyLowObj(obj, on)
		if obj:IsA("BasePart") then
			if on then
				if P.lowSaved[obj] == nil then P.lowSaved[obj] = { Material = obj.Material, Reflectance = obj.Reflectance, CastShadow = obj.CastShadow } end
				pcall(function() obj.Material = Enum.Material.SmoothPlastic; obj.Reflectance = 0; obj.CastShadow = false end)
			elseif P.lowSaved[obj] then
				local old = P.lowSaved[obj]
				pcall(function() obj.Material = old.Material; obj.Reflectance = old.Reflectance; obj.CastShadow = old.CastShadow end)
				P.lowSaved[obj] = nil
			end
		elseif obj:IsA("Decal") or obj:IsA("Texture") then
			if on then
				if P.lowSaved[obj] == nil then P.lowSaved[obj] = { Transparency = obj.Transparency } end
				pcall(function() obj.Transparency = 1 end)
			elseif P.lowSaved[obj] then
				pcall(function() obj.Transparency = P.lowSaved[obj].Transparency end)
				P.lowSaved[obj] = nil
			end
		elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
			if on then
				if P.lowSaved[obj] == nil then P.lowSaved[obj] = { Enabled = obj.Enabled } end
				pcall(function() obj.Enabled = false end)
			elseif P.lowSaved[obj] then
				pcall(function() obj.Enabled = P.lowSaved[obj].Enabled end)
				P.lowSaved[obj] = nil
			end
		end
	end

	_G.PrivateUI_LowGFX_Toggle = function(on)
		State.Toggles.LowGFX = on and true or false
		for _, obj in ipairs(workspace:GetDescendants()) do
			if not isCharacterObject(obj) then applyLowObj(obj, on) end
		end
		refreshToggle("LowGFX")
	end

	local function applyOptPart(part, far)
		if not part:IsA("BasePart") or isCharacterObject(part) then return end
		if far then
			if P.optSaved[part] == nil then P.optSaved[part] = { Material = part.Material, Reflectance = part.Reflectance, CastShadow = part.CastShadow } end
			pcall(function() part.Material = Enum.Material.SmoothPlastic; part.Reflectance = 0; part.CastShadow = false end)
		else
			local old = P.optSaved[part]
			if old then
				pcall(function() part.Material = old.Material; part.Reflectance = old.Reflectance; part.CastShadow = old.CastShadow end)
				P.optSaved[part] = nil
			end
		end
	end
	local function applyOptTexture(obj, far)
		if not (obj:IsA("Decal") or obj:IsA("Texture")) or isCharacterObject(obj) then return end
		if far then
			if P.optDisabledTextures[obj] == nil then P.optDisabledTextures[obj] = obj.Transparency end
			pcall(function() obj.Transparency = 0.82 end)
		elseif P.optDisabledTextures[obj] ~= nil then
			pcall(function() obj.Transparency = P.optDisabledTextures[obj] end)
			P.optDisabledTextures[obj] = nil
		end
	end

	_G.PrivateUI_Optimization_Toggle = function(on)
		State.Toggles.Optimization = on and true or false
		if P.optConn then pcall(function() P.optConn:Disconnect() end); P.optConn = nil end
		if not on then
			for obj, old in pairs(P.optSaved) do pcall(function() obj.Material = old.Material; obj.Reflectance = old.Reflectance; obj.CastShadow = old.CastShadow end) end
			for obj, tr in pairs(P.optDisabledTextures) do pcall(function() obj.Transparency = tr end) end
			P.optSaved = {}; P.optDisabledTextures = {}; refreshToggle("Optimization"); return
		end
		local acc = 0
		P.optConn = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < 0.6 then return end
			acc = 0
			local r = root()
			if not r then return end
			local pos = r.Position
			for _, obj in ipairs(workspace:GetDescendants()) do
				local pp = obj:IsA("BasePart") and obj or obj.Parent
				local part = pp and pp:IsA("BasePart") and pp or nil
				if part then
					local far = (part.Position - pos).Magnitude >= 300
					applyOptPart(part, far)
					applyOptTexture(obj, far)
				end
			end
		end)
		refreshToggle("Optimization")
	end

	local function freeCamSpeed()
		local base = tonumber(State.Sliders.FreeCamSpeed) or 90
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then base *= 4 end
		if UserInputService:IsKeyDown(Enum.KeyCode.F) then base *= 0.15 end
		return math.clamp(base, 1, 1200)
	end
	local function stopFreeCam(skipState)
		if P.freeConn then pcall(function() P.freeConn:Disconnect() end); P.freeConn = nil end
		pcall(function() UserInputService.MouseBehavior = P.saved.mouseBehavior or Enum.MouseBehavior.Default end)
		pcall(function() if P.saved.mouseIcon ~= nil then UserInputService.MouseIconEnabled = P.saved.mouseIcon end end)
		local cam = workspace.CurrentCamera
		if cam then
			pcall(function()
				cam.CameraType = P.saved.camType or Enum.CameraType.Custom
				cam.CameraSubject = P.saved.camSubject or hum()
			end)
		end
		local r = root()
		if r and P.saved.rootAnchored ~= nil then pcall(function() r.Anchored = P.saved.rootAnchored end) end
		local h = hum()
		if h then pcall(function() h.AutoRotate = true; h.WalkSpeed = P.saved.walkSpeed or 16 end) end
		if not skipState then State.Toggles.FreeCam = false; refreshToggle("FreeCam") end
	end
	local function startFreeCam()
		if P.freeConn then return end
		local cam = workspace.CurrentCamera
		local r = root()
		local h = hum()
		if not cam or not r or not h then State.Toggles.FreeCam = false; refreshToggle("FreeCam"); return end
		P.saved.camType = cam.CameraType
		P.saved.camSubject = cam.CameraSubject
		P.saved.rootAnchored = r.Anchored
		P.saved.walkSpeed = h.WalkSpeed
		P.saved.mouseBehavior = UserInputService.MouseBehavior
		P.saved.mouseIcon = UserInputService.MouseIconEnabled
		State.Toggles.FreeCam = true
		refreshToggle("FreeCam")
		pcall(function() r.Anchored = true; h.AutoRotate = false; h.WalkSpeed = 0; cam.CameraType = Enum.CameraType.Scriptable end)
		pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter; UserInputService.MouseIconEnabled = false end)
		local cf = cam.CFrame
		local pitch, yaw = cf:ToOrientation()
		local sensitivity = 0.0028
		P.freeConn = RunService.RenderStepped:Connect(function(dt)
			cam = workspace.CurrentCamera
			if not cam then return end
			pcall(function() cam.CameraType = Enum.CameraType.Scriptable end)
			pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter end)
			local delta = UserInputService:GetMouseDelta()
			yaw -= delta.X * sensitivity
			pitch = math.clamp(pitch - (delta.Y * sensitivity), math.rad(-87), math.rad(87))
			cf = CFrame.new(cf.Position) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
			local move = Vector3.zero
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += cf.LookVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= cf.LookVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += cf.RightVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= cf.RightVector end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.new(0, 1, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then move -= Vector3.new(0, 1, 0) end
			if move.Magnitude > 0 then cf = cf + (move.Unit * freeCamSpeed() * math.clamp(dt, 0, 0.05)) end
			cam.CFrame = cf
			local rr = root()
			if rr then pcall(function() rr.Anchored = true; rr.AssemblyLinearVelocity = Vector3.zero; rr.AssemblyAngularVelocity = Vector3.zero end) end
		end)
	end
	_G.PrivateUI_FreeCam_Toggle = function(forceState)
		if forceState == false then stopFreeCam(false) elseif forceState == true then startFreeCam() elseif P.freeConn then stopFreeCam(false) else startFreeCam() end
	end
	LocalPlayer.CharacterAdded:Connect(function()
		if P.freeConn then stopFreeCam(true); task.wait(0.35); startFreeCam() end
		if State.Toggles.Maxzoom then _G.PrivateUI_Maxzoom_Toggle(true) end
	end)
end


local flyActive = false
local flyConnection = nil
local flyDiedConnection = nil
local flyCharRemovingConnection = nil
local flyStepTween = nil
local flyLastMoveDirection = Vector3.new(0, 0, 1)
local FLY_DESYNC = 1.25

local function getCharacter()
	return LocalPlayer.Character
end

local function getRootPart()
	local character = getCharacter()
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
	local character = getCharacter()
	return character and character:FindFirstChildOfClass("Humanoid")
end

function refreshToggleVisual(stateName)
	for _, tg in ipairs(themedToggles) do
		if tg.stateName == stateName and tg.update then
			pcall(tg.update)
		end
	end
end

local function disconnectFlyCharSignals()
	if flyDiedConnection then pcall(function() flyDiedConnection:Disconnect() end); flyDiedConnection = nil end
	if flyCharRemovingConnection then pcall(function() flyCharRemovingConnection:Disconnect() end); flyCharRemovingConnection = nil end
end

local function getFlySpeed()
	local modeMax = State.FlySpeedMode == "slow" and 10 or 50
	local speed = tonumber(State.Sliders.FlySpeed) or 25
	speed = math.clamp(speed, 1, modeMax)
	if State.Toggles.TimerManipulation and State.TimerMethod == "Steps" then
		speed *= math.clamp(tonumber(State.Sliders.TimerMultiply) or 1, 1, 100)
	end
	return speed
end

local function hardResetFlyVelocity(rootPart)
	if not rootPart then return end
	pcall(function()
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.AssemblyAngularVelocity = Vector3.zero
	end)
end

local function stopFly(skipState)
	if not flyActive and not flyConnection then
		if not skipState then
			State.Toggles.Fly = false
			refreshToggleVisual("Fly")
		end
		return
	end

	flyActive = false
	if flyConnection then pcall(function() flyConnection:Disconnect() end); flyConnection = nil end
	if flyStepTween then pcall(function() flyStepTween:Cancel() end); flyStepTween = nil end
	disconnectFlyCharSignals()

	local humanoid = getHumanoid()
	local rootPart = getRootPart()
	if humanoid then
		pcall(function()
			humanoid.PlatformStand = false
			humanoid.AutoRotate = true
			humanoid.WalkSpeed = 16
			humanoid:ChangeState(Enum.HumanoidStateType.Running)
		end)
	end
	hardResetFlyVelocity(rootPart)

	if not skipState then
		State.Toggles.Fly = false
		refreshToggleVisual("Fly")
	end
end

local function startFly()
	if flyActive then return end

	local rootPart = getRootPart()
	local humanoid = getHumanoid()
	if not rootPart or not humanoid then
		State.Toggles.Fly = false
		refreshToggleVisual("Fly")
		return
	end

	flyActive = true
	State.Toggles.Fly = true
	refreshToggleVisual("Fly")
	hardResetFlyVelocity(rootPart)

	pcall(function()
		humanoid.PlatformStand = false
		humanoid.AutoRotate = true
		humanoid.WalkSpeed = 0
		humanoid:ChangeState(Enum.HumanoidStateType.Running)
	end)

	disconnectFlyCharSignals()
	flyDiedConnection = humanoid.Died:Connect(function()
		stopFly(false)
	end)
	flyCharRemovingConnection = LocalPlayer.CharacterRemoving:Connect(function(char)
		local oldRoot = char and char:FindFirstChild("HumanoidRootPart")
		hardResetFlyVelocity(oldRoot)
		if flyConnection then pcall(function() flyConnection:Disconnect() end); flyConnection = nil end
		disconnectFlyCharSignals()
		flyActive = false
	end)

	flyConnection = RunService.Heartbeat:Connect(function(deltaTime)
		if not flyActive then return end

		local currentRoot = getRootPart()
		local currentHumanoid = getHumanoid()
		local camera = workspace.CurrentCamera
		if not currentRoot or not currentHumanoid or not camera or currentHumanoid.Health <= 0 then
			stopFly(false)
			return
		end

		local speed = getFlySpeed()
		local cameraLook = camera.CFrame.LookVector
		local cameraRight = camera.CFrame.RightVector
		local moveDirection = Vector3.zero

		if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDirection += cameraLook end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDirection -= cameraLook end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDirection -= cameraRight end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDirection += cameraRight end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDirection += Vector3.new(0, 1, 0) end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then moveDirection -= Vector3.new(0, 1, 0) end

		local isMoving = moveDirection.Magnitude > 0
		if isMoving then
			moveDirection = moveDirection.Unit
			flyLastMoveDirection = moveDirection
		end

		local stepScale = math.clamp((deltaTime or 0) * 60, 0, 1.25)
		local targetPosition = currentRoot.Position + (moveDirection * speed * stepScale)
		local targetCFrame

		if isMoving then
			targetCFrame = CFrame.lookAt(targetPosition, targetPosition + moveDirection)
		else
			targetCFrame = CFrame.new(targetPosition) * CFrame.lookAt(Vector3.zero, flyLastMoveDirection).Rotation
		end

			if State.FlyMethod == "TweenFly" then
				if flyStepTween then pcall(function() flyStepTween:Cancel() end) end
				flyStepTween = TweenService:Create(
					currentRoot,
					TweenInfo.new(1 / 60, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
					{ CFrame = targetCFrame }
				)
				flyStepTween:Play()
				currentRoot.AssemblyLinearVelocity = Vector3.zero
			elseif isMoving then
				local desyncOffset = (moveDirection * FLY_DESYNC) + Vector3.new(
				math.sin(time() * 3.2) * 0.18,
				math.cos(time() * 2.7) * 0.12,
				0
			)
			currentRoot.CFrame = targetCFrame + desyncOffset
			currentRoot.AssemblyLinearVelocity = moveDirection * speed * 0.65
		else
			currentRoot.CFrame = targetCFrame
			currentRoot.AssemblyLinearVelocity = Vector3.zero
		end
		currentRoot.AssemblyAngularVelocity = Vector3.zero
		pcall(function()
			currentHumanoid.WalkSpeed = 0
			currentHumanoid.PlatformStand = false
			currentHumanoid:ChangeState(Enum.HumanoidStateType.Running)
		end)
	end)
end

local function toggleFly(forceState)
	if typeof(forceState) == "boolean" then
		if forceState then startFly() else stopFly(false) end
		return
	end
	if flyActive then stopFly(false) else startFly() end
end

local function setFlySpeed(newSpeed)
	State.Sliders.FlySpeed = getFlySpeed()
	local num = tonumber(newSpeed)
	if num then
		local modeMax = State.FlySpeedMode == "slow" and 10 or 50
		State.Sliders.FlySpeed = math.clamp(num, 1, modeMax)
	end
end

_G.PrivateUI_Fly_Start = startFly
_G.PrivateUI_Fly_Stop = function() stopFly(false) end
_G.PrivateUI_Fly_Toggle = toggleFly
_G.PrivateUI_Fly_SetSpeed = setFlySpeed
_G.PrivateUI_Fly_IsActive = function() return flyActive end

LocalPlayer.CharacterAdded:Connect(function()
	local shouldRestart = State.Toggles.Fly == true
	if flyConnection then pcall(function() flyConnection:Disconnect() end); flyConnection = nil end
	disconnectFlyCharSignals()
	flyActive = false
	flyLastMoveDirection = Vector3.new(0, 0, 1)
	task.wait(0.35)
	local root = getRootPart()
	hardResetFlyVelocity(root)
	if shouldRestart then
		startFly()
	else
		refreshToggleVisual("Fly")
	end
end)

function __PrivateUISetupESP()
	local espRenderConnection = nil
local espObjects = {}
	local highlightObjects = {}
	local friendCache = {}
	local ESP_COLORS = {
		Friend = Color3.fromRGB(255, 230, 70),
		White  = Color3.fromRGB(255, 255, 255),
		Blue   = Color3.fromRGB(95, 170, 255),
		Box    = Color3.fromRGB(95, 170, 255),
		Priority = Color3.fromRGB(255, 70, 70),
	}
	local lastEspUpdate = 0
	local lastEspCameraCFrame = nil
	local espProjectionCFrame = nil
	local espProjectionViewport = nil
	local espProjectionFOV = nil
	local ESP_RENDER_NAME = "PrivateUI_ESP_PostCamera"
	local espCameraSignal = nil
	
	local EspOverlay = make("Frame", {
		Name = "PrivateUI_ESP_Overlay",
		Parent = ScreenGui,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 9999,
	})
	
	function getUpdateInterval()
		local mode = State.EspUpdateRate or "Med"
		if mode == "Slow" then return 0.075 end
		if mode == "Fast" then return 0 end
		return 1 / 30
	end
	
	function getLocalRoot()
		local char = LocalPlayer.Character
		return char and char:FindFirstChild("HumanoidRootPart")
	end
	
	function getTargetRoot(plr)
		local char = plr and plr.Character
		if not char then return nil end
		return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	end
	
	function getTargetHumanoid(plr)
		local char = plr and plr.Character
		return char and char:FindFirstChildOfClass("Humanoid")
	end
	
	function targetAlive(plr)
		local hum = getTargetHumanoid(plr)
		local root = getTargetRoot(plr)
		return hum and root and hum.Health > 0
	end
	
	function getEspName(plr)
		if State.NameType == "Username" then return plr.Name end
		local dn = plr.DisplayName
		if dn and dn ~= "" then return dn end
		return plr.Name
	end
	
	function isFriend(plr)
		if not plr or plr == LocalPlayer then return false end
		if friendCache[plr] ~= nil then return friendCache[plr] end
		local ok, result = pcall(function()
			return LocalPlayer:IsFriendsWith(plr.UserId)
		end)
		friendCache[plr] = ok and result or false
		return friendCache[plr]
	end
	
	function espColorFor(plr)
		if State.Toggles.Priority and priorityTargets[plr] then return ESP_COLORS.Priority end
		if State.Toggles.TeamBasedColor then return plr.Team == LocalPlayer.Team and State.Colors.Team or State.Colors.Enemy end
		return (State.Toggles.FriendESP and isFriend(plr)) and ESP_COLORS.Friend or State.Colors.Text
	end
	
	function tracerColorFor(plr)
		if State.Toggles.Priority and priorityTargets[plr] then return ESP_COLORS.Priority end
		if State.Toggles.TeamBasedColor then return plr.Team == LocalPlayer.Team and State.Colors.Team or State.Colors.Enemy end
		return (State.Toggles.FriendESP and isFriend(plr)) and ESP_COLORS.Friend or State.Colors.Tracer
	end
	
	function boxColorFor(plr)
		if State.Toggles.Priority and priorityTargets[plr] then return ESP_COLORS.Priority end
		if State.Toggles.TeamBasedColor then return plr.Team == LocalPlayer.Team and State.Colors.Team or State.Colors.Enemy end
		return (State.Toggles.FriendESP and isFriend(plr)) and ESP_COLORS.Friend or State.Colors.Box
	end
	
	function healthColor(alpha)
		alpha = math.clamp(alpha or 0, 0, 1)
		return Color3.fromRGB(math.floor(255 * (1 - alpha)), math.floor(255 * alpha), 55)
	end
	
	function ensureLine(parent, thickness)
		local line = make("Frame", {
			Parent = parent,
			Size = UDim2.fromOffset(0, thickness or 1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = ESP_COLORS.White,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 9998,
		})
		return line
	end
	
	function setLine(frame, fromPoint, toPoint, thickness)
		local dx = toPoint.X - fromPoint.X
		local dy = toPoint.Y - fromPoint.Y
		local length = math.sqrt((dx * dx) + (dy * dy))
		local midX = (fromPoint.X + toPoint.X) / 2
		local midY = (fromPoint.Y + toPoint.Y) / 2
		frame.Position = UDim2.fromOffset(midX, midY)
		frame.Size = UDim2.fromOffset(length, thickness or 1)
		frame.Rotation = math.deg(math.atan2(dy, dx))
	end
	
	function getSelectedEspFont()
		local fonts = {
			["ProggyClean"] = Enum.Font.Code,
			["Sentinel"] = Enum.Font.SciFi,
			["Noto Sans"] = Enum.Font.BuilderSans,
			["Minecraft"] = Enum.Font.Arcade,
			["Tahoma"] = Enum.Font.Arial,
			["Pixel"] = Enum.Font.Arcade,
			["Jetbrains"] = Enum.Font.Code,
			["Proxima Soft Bold"] = Enum.Font.GothamBold,
		}
		return fonts[State.ESPFont] or Enum.Font.Arial
	end

	function applySelectedEspFont()
		for _, descendant in ipairs(EspOverlay:GetDescendants()) do
			if descendant:IsA("TextLabel") then
				descendant.Font = getSelectedEspFont()
				descendant.TextSize = State.Sliders.ESPFontSize or 13
			end
		end
	end

	function makeOutlinedText(parent, size, textSize, z)
		return make("TextLabel", {
			Parent = parent,
			Size = size,
			BackgroundTransparency = 1,
			Text = "",
			TextColor3 = ESP_COLORS.White,
			TextStrokeTransparency = 0,
			TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
			TextTransparency = 0,
			TextSize = State.Sliders.ESPFontSize or textSize,
			Font = getSelectedEspFont(),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			Visible = false,
			ZIndex = z or 9999,
		})
	end
	
	function projectWorld(pos)
		Camera = workspace.CurrentCamera or Camera
		if not Camera then return nil, false end

		local camCF = espProjectionCFrame or Camera.CFrame
		local viewport = espProjectionViewport or Camera.ViewportSize
		local fov = espProjectionFOV or Camera.FieldOfView

		local ok, viewportPoint, onScreen = pcall(function()
			local relative = camCF:PointToObjectSpace(pos)
			local depth = -relative.Z

			if depth <= 0 then
				return Vector3.new(0, 0, depth), false
			end

			local halfY = math.tan(math.rad(fov) * 0.5) * depth
			local aspect = viewport.X / math.max(viewport.Y, 1)
			local halfX = halfY * aspect

			local screenX = (viewport.X * 0.5) + ((relative.X / halfX) * viewport.X * 0.5)
			local screenY = (viewport.Y * 0.5) - ((relative.Y / halfY) * viewport.Y * 0.5)
			local visible = screenX >= 0 and screenX <= viewport.X and screenY >= 0 and screenY <= viewport.Y

			return Vector3.new(screenX, screenY, depth), visible
		end)

		if not ok then return nil, false end
		return viewportPoint, onScreen
	end
	
	function getHeadPart(plr)
		local char = plr and plr.Character
		return char and (char:FindFirstChild("Head") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or getTargetRoot(plr))
	end
	
	function getStableBox(plr)
		local root = getTargetRoot(plr)
		if not root or not Camera then return nil end
		local topWorld = root.Position + Vector3.new(0, 3.1, 0)
		local bottomWorld = root.Position - Vector3.new(0, 3.0, 0)
		local top, topOn = projectWorld(topWorld)
		local bottom, bottomOn = projectWorld(bottomWorld)
		if top.Z <= 0 or bottom.Z <= 0 or (not topOn and not bottomOn) then return nil end
		local height = math.abs(bottom.Y - top.Y)
		if height < 8 then height = 8 end
		local width = math.clamp(height * 0.46, 8, 190)
		local centerX = (top.X + bottom.X) / 2
		local y = math.min(top.Y, bottom.Y)
		return centerX - (width / 2), y, width, height, Vector2.new(centerX, bottom.Y), Vector2.new(centerX, top.Y)
	end
	
	function makeBoxOutline()
		local box = { lines = {} }
		box.fill = make("Frame", { Parent = EspOverlay, BackgroundColor3 = ESP_COLORS.Box, BorderSizePixel = 0, Visible = false, ZIndex = 9997 })
		for _, name in ipairs({ "tlh", "tlv", "trh", "trv", "blh", "blv", "brh", "brv" }) do
			box.lines[name] = make("Frame", { Parent = EspOverlay, BackgroundColor3 = ESP_COLORS.Box, BorderSizePixel = 0, Visible = false, ZIndex = 9998 })
		end
		return box
	end
	
	function destroyBoxOutline(obj)
		if not obj or not obj.boxOutline then return end
		for _, line in pairs(obj.boxOutline.lines) do
			pcall(function() line:Destroy() end)
		end
		pcall(function() obj.boxOutline.fill:Destroy() end)
		obj.boxOutline = nil
	end
	
	function hideBoxOutline(obj)
		if obj and obj.boxOutline then
			for _, line in pairs(obj.boxOutline.lines) do line.Visible = false end
			obj.boxOutline.fill.Visible = false
		end
	end
	
	function updateBoxOutline(obj, x, y, w, h, color)
		if not obj.boxOutline then obj.boxOutline = makeBoxOutline() end
		local lines = obj.boxOutline.lines
		for _, line in pairs(lines) do
			line.BackgroundColor3 = color
			line.BackgroundTransparency = 0.05
			line.Visible = false
		end
		if State.BoxType == "Corners" then
			local cornerW = math.max(5, math.floor(w * 0.28))
			local cornerH = math.max(5, math.floor(h * 0.22))
			lines.tlh.Position, lines.tlh.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(cornerW, 1)
			lines.tlv.Position, lines.tlv.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(1, cornerH)
			lines.trh.Position, lines.trh.Size = UDim2.fromOffset(x + w - cornerW, y), UDim2.fromOffset(cornerW, 1)
			lines.trv.Position, lines.trv.Size = UDim2.fromOffset(x + w, y), UDim2.fromOffset(1, cornerH)
			lines.blh.Position, lines.blh.Size = UDim2.fromOffset(x, y + h), UDim2.fromOffset(cornerW, 1)
			lines.blv.Position, lines.blv.Size = UDim2.fromOffset(x, y + h - cornerH), UDim2.fromOffset(1, cornerH)
			lines.brh.Position, lines.brh.Size = UDim2.fromOffset(x + w - cornerW, y + h), UDim2.fromOffset(cornerW, 1)
			lines.brv.Position, lines.brv.Size = UDim2.fromOffset(x + w, y + h - cornerH), UDim2.fromOffset(1, cornerH)
			for _, name in ipairs({ "tlh", "tlv", "trh", "trv", "blh", "blv", "brh", "brv" }) do lines[name].Visible = true end
		else
			lines.tlh.Position, lines.tlh.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, 1)
			lines.trh.Position, lines.trh.Size = UDim2.fromOffset(x, y + h), UDim2.fromOffset(w, 1)
			lines.tlv.Position, lines.tlv.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(1, h)
			lines.trv.Position, lines.trv.Size = UDim2.fromOffset(x + w, y), UDim2.fromOffset(1, h)
			for _, name in ipairs({ "tlh", "trh", "tlv", "trv" }) do lines[name].Visible = true end
		end
		obj.boxOutline.fill.Position = UDim2.fromOffset(x + 1, y + 1)
		obj.boxOutline.fill.Size = UDim2.fromOffset(math.max(0, w - 1), math.max(0, h - 1))
		obj.boxOutline.fill.BackgroundColor3 = color
		obj.boxOutline.fill.BackgroundTransparency = 0.82
		obj.boxOutline.fill.Visible = State.Toggles.FilledBox == true
	end
	
	function destroySkeleton(obj)
		if not obj or not obj.skeletonLines then return end
		for _, line in ipairs(obj.skeletonLines) do
			pcall(function() line:Destroy() end)
		end
		obj.skeletonLines = nil
	end
	
	function destroy3DBox(obj)
		if obj and obj.box3D then
			if obj.box3D.lines then
				for _, line in ipairs(obj.box3D.lines) do pcall(function() line:Destroy() end) end
			end
			pcall(function() if obj.box3D.fill then obj.box3D.fill:Destroy() end end)
			obj.box3D = nil
		end
	end
	
	function destroyHealthBar(obj)
		if not obj then return end
		pcall(function() if obj.healthBack then obj.healthBack:Destroy() end end)
		pcall(function() if obj.healthFill then obj.healthFill:Destroy() end end)
		pcall(function() if obj.healthText then obj.healthText:Destroy() end end)
		obj.healthBack = nil
		obj.healthFill = nil
		obj.healthText = nil
	end
	
	function destroyDistanceOnly(obj)
		if obj and obj.feetDistanceText then
			pcall(function() obj.feetDistanceText:Destroy() end)
			obj.feetDistanceText = nil
		end
	end
	
	function destroyEspFor(plr)
		local obj = espObjects[plr]
		if not obj then return end
		pcall(function() if obj.nameText then obj.nameText:Destroy() end end)
		pcall(function() if obj.tracerLine then obj.tracerLine:Destroy() end end)
		pcall(function() if obj.tracerDistanceText then obj.tracerDistanceText:Destroy() end end)
		pcall(function() if obj.friendStar then obj.friendStar:Destroy() end end)
		pcall(function() if obj.priorityMark then obj.priorityMark:Destroy() end end)
		pcall(function() if obj.headDot then obj.headDot:Destroy() end end)
		pcall(function() if obj.headDotGlow then obj.headDotGlow:Destroy() end end)
		pcall(function() if obj.profilePicture then obj.profilePicture:Destroy() end end)
		pcall(function() if obj.equippedText then obj.equippedText:Destroy() end end)
		destroyBoxOutline(obj)
		destroy3DBox(obj)
		destroyHealthBar(obj)
		destroyDistanceOnly(obj)
		destroySkeleton(obj)
		espObjects[plr] = nil
		pcall(function() if highlightObjects[plr] then highlightObjects[plr]:Destroy() end end)
		highlightObjects[plr] = nil
		friendCache[plr] = nil
	end
	
	function clearNameEspOnly()
		for plr, obj in pairs(espObjects) do
			pcall(function() if obj.nameText then obj.nameText:Destroy() end end)
			obj.nameText = nil
		end
	end
	
	function clearTracersOnly()
		for _, obj in pairs(espObjects) do
			pcall(function() if obj.tracerLine then obj.tracerLine:Destroy() end end)
			pcall(function() if obj.tracerDistanceText then obj.tracerDistanceText:Destroy() end end)
			obj.tracerLine = nil
			obj.tracerDistanceText = nil
		end
	end
	
	function clearFriendEspOnly()
		for _, obj in pairs(espObjects) do
			pcall(function() if obj.friendStar then obj.friendStar:Destroy() end end)
			obj.friendStar = nil
		end
	end
	
	function clearSkeletonOnly()
		for _, obj in pairs(espObjects) do destroySkeleton(obj) end
	end
	
	function clearHighlightsOnly()
		for plr, outline in pairs(highlightObjects) do
			pcall(function() outline:Destroy() end)
			highlightObjects[plr] = nil
		end
	end
	
	function clearBoxOutlineOnly()
		for _, obj in pairs(espObjects) do destroyBoxOutline(obj) end
	end
	
	function clearBox3DOnly()
		for _, obj in pairs(espObjects) do destroy3DBox(obj) end
	end
	
	function clearHealthBarsOnly()
		for _, obj in pairs(espObjects) do destroyHealthBar(obj) end
	end
	
	function clearDistanceOnly()
		for _, obj in pairs(espObjects) do destroyDistanceOnly(obj) end
	end
	
	function clearAllEsp()
		for plr in pairs(espObjects) do destroyEspFor(plr) end
		clearHighlightsOnly()
	end
	
	function ensureEspFor(plr)
		local obj = espObjects[plr]
		if not obj then
			obj = {}
			espObjects[plr] = obj
		end
	
		if State.Toggles.NameESP and not obj.nameText then
			obj.nameText = makeOutlinedText(EspOverlay, UDim2.fromOffset(180, 16), 13, 9999)
		end
	
		if (State.Toggles.Tracers or State.Toggles.Snaplines) and not obj.tracerLine then
			obj.tracerLine = make("Frame", {
				Parent = EspOverlay,
				Size = UDim2.fromOffset(0, 1),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = ESP_COLORS.Blue,
				BackgroundTransparency = 0.58,
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = 9998,
			})
		end
	
		if (State.Toggles.Tracers or State.Toggles.Snaplines) and not obj.tracerDistanceText then
			obj.tracerDistanceText = makeOutlinedText(EspOverlay, UDim2.fromOffset(72, 14), 11, 9999)
		end
	
		if State.Toggles.FriendESP and not obj.friendStar then
			obj.friendStar = makeOutlinedText(EspOverlay, UDim2.fromOffset(34, 34), 26, 9999)
			obj.friendStar.Text = "⭐"
			obj.friendStar.TextColor3 = ESP_COLORS.Friend
		end

		if State.Toggles.Priority and priorityTargets[plr] and not obj.priorityMark then
			obj.priorityMark = makeOutlinedText(EspOverlay, UDim2.fromOffset(30, 30), 23, 10000)
			obj.priorityMark.Text = "❗"
			obj.priorityMark.TextColor3 = ESP_COLORS.Priority
		end
		if State.Toggles.HeadDot and not obj.headDot then
			obj.headDotGlow = make("Frame", { Parent = EspOverlay, Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = State.Colors.Text, BackgroundTransparency = 0.72, BorderSizePixel = 0, Visible = false, ZIndex = 9997 })
			make("UICorner", { Parent = obj.headDotGlow, CornerRadius = UDim.new(1, 0) })
			obj.headDot = make("Frame", { Parent = EspOverlay, Size = UDim2.fromOffset(6, 6), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = State.Colors.Text, BorderSizePixel = 0, Visible = false, ZIndex = 9999 })
			make("UICorner", { Parent = obj.headDot, CornerRadius = UDim.new(1, 0) })
		end
		if State.Toggles.ProfilePicture and not obj.profilePicture then
			obj.profilePicture = make("ImageLabel", {
				Parent = EspOverlay,
				Size = UDim2.fromOffset(32, 32),
				BackgroundColor3 = Color3.fromRGB(20, 20, 28),
				BackgroundTransparency = 0.15,
				BorderSizePixel = 0,
				Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(plr.UserId) .. "&w=48&h=48",
				Visible = false,
				ZIndex = 9999,
			})
			make("UICorner", { Parent = obj.profilePicture, CornerRadius = UDim.new(0, 5) })
		end
		if State.Toggles.EquippedItem and not obj.equippedText then
			obj.equippedText = makeOutlinedText(EspOverlay, UDim2.fromOffset(170, 14), 10, 9999)
		end
	
		if State.Toggles.Skeleton and not obj.skeletonLines then
			obj.skeletonLines = {}
			for _ = 1, 13 do table.insert(obj.skeletonLines, ensureLine(EspOverlay, 1)) end
		end
	
		if State.Toggles.HealthBars then
			if not obj.healthBack then
				obj.healthBack = make("Frame", { Parent = EspOverlay, BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, ZIndex = 9998 })
				obj.healthFill = make("Frame", { Parent = obj.healthBack, BackgroundColor3 = Color3.fromRGB(0, 255, 70), BorderSizePixel = 0, Visible = true, ZIndex = 9999 })
			end
		end
		if State.Toggles.HealthText and not obj.healthText then
			obj.healthText = makeOutlinedText(EspOverlay, UDim2.fromOffset(84, 13), 10, 9999)
		end
	
		if State.Toggles.Distance and not obj.feetDistanceText then
			obj.feetDistanceText = makeOutlinedText(EspOverlay, UDim2.fromOffset(92, 14), 10, 9999)
		end
	
		return obj
	end
	
	function getPart2D(char, partName)
		local part = char and char:FindFirstChild(partName)
		if not part then return nil end
		local pos, onScreen = projectWorld(part.Position)
		if not onScreen or pos.Z <= 0 then return nil end
		return Vector2.new(pos.X, pos.Y)
	end
	
	function updateSkeleton(obj, plr, color)
		if not State.Toggles.Skeleton or not obj.skeletonLines then return end
		local char = plr.Character
		if not char or not targetAlive(plr) then
			for _, line in ipairs(obj.skeletonLines) do line.Visible = false end
			return
		end
		local points = {
			Head = getPart2D(char, "Head"),
			UpperTorso = getPart2D(char, "UpperTorso") or getPart2D(char, "Torso"),
			LowerTorso = getPart2D(char, "LowerTorso") or getPart2D(char, "HumanoidRootPart"),
			LeftUpperArm = getPart2D(char, "LeftUpperArm") or getPart2D(char, "Left Arm"),
			LeftLowerArm = getPart2D(char, "LeftLowerArm") or getPart2D(char, "LeftHand") or getPart2D(char, "Left Arm"),
			RightUpperArm = getPart2D(char, "RightUpperArm") or getPart2D(char, "Right Arm"),
			RightLowerArm = getPart2D(char, "RightLowerArm") or getPart2D(char, "RightHand") or getPart2D(char, "Right Arm"),
			LeftUpperLeg = getPart2D(char, "LeftUpperLeg") or getPart2D(char, "Left Leg"),
			LeftLowerLeg = getPart2D(char, "LeftLowerLeg") or getPart2D(char, "LeftFoot") or getPart2D(char, "Left Leg"),
			RightUpperLeg = getPart2D(char, "RightUpperLeg") or getPart2D(char, "Right Leg"),
			RightLowerLeg = getPart2D(char, "RightLowerLeg") or getPart2D(char, "RightFoot") or getPart2D(char, "Right Leg"),
		}
		local pairsToDraw = {
			{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
			{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" },
			{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" },
			{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" },
			{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" },
		}
		for i, line in ipairs(obj.skeletonLines) do
			local pair = pairsToDraw[i]
			if pair and points[pair[1]] and points[pair[2]] then
				line.BackgroundColor3 = color
				line.BackgroundTransparency = 0.25
				setLine(line, points[pair[1]], points[pair[2]], 1)
				line.Visible = true
			else
				line.Visible = false
			end
		end
	end
	
	function syncHighlightFor(plr, color)
		if not State.Toggles.Outlines then return end
		local char = plr.Character
		if not char or not targetAlive(plr) then return end
		local outline = highlightObjects[plr]
		if not outline then
			outline = Instance.new("Highlight")
			outline.Name = "PrivateUI_PlayerOutline"
			outline.OutlineTransparency = 0
			outline.Parent = ScreenGui
			highlightObjects[plr] = outline
		end
		outline.Adornee = char
		outline.DepthMode = State.ChamsRendering == "Always On Top" and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
		local chamsColor = State.ChamsMode == "Rainbow"
			and Color3.fromHSV((os.clock() * 0.14) % 1, 0.9, 1)
			or State.Colors.Chams
		outline.OutlineColor = chamsColor
		outline.FillColor = chamsColor
		if State.ChamsMode == "Flat" then
			outline.OutlineTransparency = 1
			outline.FillTransparency = 0.48
		elseif State.ChamsMode == "Outline" then
			outline.OutlineTransparency = 0
			outline.FillTransparency = 1
		else
			outline.OutlineTransparency = 0
			outline.FillTransparency = State.Toggles.ChamsFilled and 0.68 or 1
		end
		if State.ChamsRendering == "Dynamic" and outline.FillTransparency < 1 then
			outline.FillTransparency = math.clamp(outline.FillTransparency + (math.sin(os.clock() * 4) * 0.14), 0.2, 0.9)
		end
	end
	
	function sync3DBoxFor(obj, plr, color)
		if not State.Toggles.Box3D then return end
		local root = getTargetRoot(plr)
		if not root or not targetAlive(plr) then destroy3DBox(obj) return end
		if not obj.box3D then
			obj.box3D = { lines = {} }
			for _ = 1, 12 do
				table.insert(obj.box3D.lines, make("Frame", {
					Parent = EspOverlay,
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = color,
					BorderSizePixel = 0,
					Visible = false,
					ZIndex = 9998,
				}))
			end
		end
		local sx, sy, sz = 2.05, 3.1, 1.1
		local localCorners = {
			Vector3.new(-sx, -sy, -sz), Vector3.new(sx, -sy, -sz),
			Vector3.new(sx, sy, -sz), Vector3.new(-sx, sy, -sz),
			Vector3.new(-sx, -sy, sz), Vector3.new(sx, -sy, sz),
			Vector3.new(sx, sy, sz), Vector3.new(-sx, sy, sz),
		}
		local points = {}
		for i, offset in ipairs(localCorners) do
			local projected, visible = projectWorld(root.CFrame:PointToWorldSpace(offset))
			if projected.Z <= 0 or not visible then
				for _, line in ipairs(obj.box3D.lines) do line.Visible = false end
				if obj.box3D.fill then obj.box3D.fill.Visible = false end
				return
			end
			points[i] = Vector2.new(projected.X, projected.Y)
		end
		local edges = {
			{1,2}, {2,3}, {3,4}, {4,1},
			{5,6}, {6,7}, {7,8}, {8,5},
			{1,5}, {2,6}, {3,7}, {4,8},
		}
		for i, edge in ipairs(edges) do
			local line = obj.box3D.lines[i]
			line.BackgroundColor3 = color
			line.BackgroundTransparency = 0.05
			setLine(line, points[edge[1]], points[edge[2]], 1)
			line.Visible = true
		end
		if State.Toggles.FilledBox then
			if not obj.box3D.fill then
				local adorn = Instance.new("BoxHandleAdornment")
				adorn.Name = "PrivateUI_3DBoxFill"
				adorn.AlwaysOnTop = true
				adorn.ZIndex = 9
				adorn.Parent = ScreenGui
				obj.box3D.fill = adorn
			end
			obj.box3D.fill.Adornee = root
			obj.box3D.fill.Size = Vector3.new(4.1, 6.2, 2.2)
			obj.box3D.fill.Color3 = color
			obj.box3D.fill.Transparency = 0.82
			obj.box3D.fill.Visible = true
		elseif obj.box3D.fill then
			obj.box3D.fill.Visible = false
		end
	end
	
	function hideDeadObj(obj)
		if obj.nameText then obj.nameText.Visible = false end
		if obj.tracerLine then obj.tracerLine.Visible = false end
		if obj.tracerDistanceText then obj.tracerDistanceText.Visible = false end
		if obj.friendStar then obj.friendStar.Visible = false end
		if obj.priorityMark then obj.priorityMark.Visible = false end
		if obj.headDot then obj.headDot.Visible = false end
		if obj.headDotGlow then obj.headDotGlow.Visible = false end
		if obj.profilePicture then obj.profilePicture.Visible = false end
		if obj.equippedText then obj.equippedText.Visible = false end
		if obj.skeletonLines then for _, line in ipairs(obj.skeletonLines) do line.Visible = false end end
		hideBoxOutline(obj)
		if obj.healthBack then obj.healthBack.Visible = false end
		if obj.healthText then obj.healthText.Visible = false end
		if obj.feetDistanceText then obj.feetDistanceText.Visible = false end
		destroy3DBox(obj)
	end
	
	function updateEspFrame(forceUpdate)
		Camera = workspace.CurrentCamera or Camera
		if not Camera then return end

		local currentCameraCFrame = Camera.CFrame
		espProjectionCFrame = currentCameraCFrame
		espProjectionViewport = Camera.ViewportSize
		espProjectionFOV = Camera.FieldOfView
	
		local interval = getUpdateInterval()
		local now = os.clock()
		if not forceUpdate and interval > 0 and (now - lastEspUpdate) < interval then return end
		lastEspUpdate = now
		lastEspCameraCFrame = currentCameraCFrame
	
		if not State.Toggles.ESPMaster or (not State.Toggles.NameESP and not State.Toggles.Tracers and not State.Toggles.Snaplines and not State.Toggles.FriendESP and not State.Toggles.Skeleton and not State.Toggles.Outlines and not State.Toggles.BoxOutline and not State.Toggles.Box3D and not State.Toggles.HealthBars and not State.Toggles.HealthText and not State.Toggles.HeadDot and not State.Toggles.ProfilePicture and not State.Toggles.EquippedItem and not State.Toggles.Distance) then
			clearAllEsp()
			return
		end
	
		local localRoot = getLocalRoot()
		local viewport = Camera.ViewportSize
		if State.Toggles.WallCheck then doWallChecks() end
		local bottomPoint = Vector2.new(viewport.X / 2, viewport.Y - 2)
		if State.TracerOrigin == "Top" then
			bottomPoint = Vector2.new(viewport.X / 2, 2)
		elseif State.TracerOrigin == "Mouse" then
			local mousePosition = UserInputService:GetMouseLocation()
			bottomPoint = Vector2.new(mousePosition.X, mousePosition.Y)
		elseif State.TracerOrigin == "Center" then
			bottomPoint = Vector2.new(viewport.X / 2, viewport.Y / 2)
		end

		local snaplineTarget = nil
		if State.Toggles.Snaplines then
			if camLockedTarget and targetAlive(camLockedTarget) then
				snaplineTarget = camLockedTarget
			else
				local mousePosition = UserInputService:GetMouseLocation()
				local closestDistance = math.huge
				for _, candidate in ipairs(Players:GetPlayers()) do
					if candidate ~= LocalPlayer and targetAlive(candidate) then
						local candidateRoot = getTargetRoot(candidate)
						local projected, onScreen = candidateRoot and projectWorld(candidateRoot.Position)
						if onScreen and projected.Z > 0 then
							local distanceToMouse = (Vector2.new(projected.X, projected.Y) - mousePosition).Magnitude
							if distanceToMouse < closestDistance then
								closestDistance = distanceToMouse
								snaplineTarget = candidate
							end
						end
					end
				end
			end
		end
	
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer or State.Toggles.SelfESP then
				local obj = ensureEspFor(plr)
				local root = getTargetRoot(plr)
				local hum = getTargetHumanoid(plr)
				local alive = hum and root and hum.Health > 0
				if alive and State.Toggles.TeamCheck and LocalPlayer.Team ~= nil and plr.Team == LocalPlayer.Team then alive = false end
				if alive and State.Toggles.WallCheck and not camIsVisible(plr) then alive = false end
				if alive and localRoot and State.Sliders.RenderDistance and (localRoot.Position - root.Position).Magnitude > State.Sliders.RenderDistance then alive = false end
				local color = espColorFor(plr)
				local lineColor = tracerColorFor(plr)
				local boxColor = boxColorFor(plr)
				local friendOn = State.Toggles.FriendESP and isFriend(plr)
				local priorityOn = State.Toggles.Priority and priorityTargets[plr] == true
	
				if not alive then
					hideDeadObj(obj)
					if highlightObjects[plr] then pcall(function() highlightObjects[plr]:Destroy() end); highlightObjects[plr] = nil end
				else
					local needBox = State.Toggles.BoxOutline or State.Toggles.HealthBars
					local boxX, boxY, boxW, boxH = nil, nil, nil, nil
					if needBox then
						boxX, boxY, boxW, boxH = getStableBox(plr)
					end

					local rootPos, rootOnScreen = nil, false
					if State.Toggles.Tracers or State.Toggles.Snaplines then
						rootPos, rootOnScreen = projectWorld(root.Position)
					end

					local headPos, headOnScreen = nil, false
					if State.Toggles.NameESP or State.Toggles.HealthBars or State.Toggles.HealthText or State.Toggles.HeadDot or State.Toggles.ProfilePicture or State.Toggles.EquippedItem then
						local head = getHeadPart(plr)
						if head then
							headPos, headOnScreen = projectWorld(head.Position + Vector3.new(0, 0.65, 0))
						end
					end

					local feetPos, feetOnScreen = nil, false
					if State.Toggles.Distance then
						feetPos, feetOnScreen = projectWorld(root.Position - Vector3.new(0, 3.15, 0))
					end

					local starPos, starOnScreen = nil, false
					if State.Toggles.FriendESP then
						starPos, starOnScreen = projectWorld(root.Position + Vector3.new(0, 45, 0))
					end
					local priorityPos, priorityOnScreen = nil, false
					if priorityOn then
						priorityPos, priorityOnScreen = projectWorld(root.Position + Vector3.new(0, 4.7, 0))
					end
					local distance = 0
					if State.Toggles.Tracers or State.Toggles.Snaplines or State.Toggles.Distance then
						distance = localRoot and math.floor((localRoot.Position - root.Position).Magnitude + 0.5) or 0
					end
	
					if State.Toggles.NameESP and obj.nameText and headPos and headOnScreen and headPos.Z > 0 then
						local shownName = getEspName(plr)
						if State.Toggles.DisplayTeam and plr.Team then
							shownName = shownName .. "  [" .. plr.Team.Name .. "]"
						end
						obj.nameText.Text = shownName
						obj.nameText.TextColor3 = color
						obj.nameText.TextStrokeTransparency = State.Toggles.TextOutline and 0 or (State.Toggles.Glow and 0.35 or 1)
						obj.nameText.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
						obj.nameText.BackgroundTransparency = State.Toggles.TextBackground and 0.48 or 1
						obj.nameText.Position = UDim2.fromOffset(headPos.X - 90, headPos.Y - 16)
						obj.nameText.Visible = true
					elseif obj.nameText then obj.nameText.Visible = false end

					if State.Toggles.HeadDot and obj.headDot and headPos and headOnScreen and headPos.Z > 0 then
						obj.headDot.BackgroundColor3 = color
						obj.headDot.Position = UDim2.fromOffset(headPos.X, headPos.Y + 7)
						obj.headDot.Visible = true
						obj.headDotGlow.BackgroundColor3 = color
						obj.headDotGlow.Position = UDim2.fromOffset(headPos.X, headPos.Y + 7)
						obj.headDotGlow.Visible = State.Toggles.HeadDotGlow == true
					else
						if obj.headDot then obj.headDot.Visible = false end
						if obj.headDotGlow then obj.headDotGlow.Visible = false end
					end

					if State.Toggles.ProfilePicture and obj.profilePicture and headPos and headOnScreen and headPos.Z > 0 then
						obj.profilePicture.Position = UDim2.fromOffset(headPos.X - 124, headPos.Y - 25)
						obj.profilePicture.Visible = true
					elseif obj.profilePicture then obj.profilePicture.Visible = false end

					if State.Toggles.EquippedItem and obj.equippedText and headPos and headOnScreen and headPos.Z > 0 then
						local equippedTool = plr.Character and plr.Character:FindFirstChildOfClass("Tool")
						if equippedTool then
							obj.equippedText.Text = equippedTool.Name
							obj.equippedText.TextColor3 = color
							obj.equippedText.Position = UDim2.fromOffset(headPos.X - 85, headPos.Y + 14)
							obj.equippedText.Visible = true
						else
							obj.equippedText.Visible = false
						end
					elseif obj.equippedText then obj.equippedText.Visible = false end
	
					if State.Toggles.HealthText and obj.healthText and headPos and headOnScreen and headPos.Z > 0 then
						obj.healthText.Text = tostring(math.max(0, math.floor(hum.Health + 0.5)))
						obj.healthText.TextColor3 = priorityOn and ESP_COLORS.Priority or (State.Toggles.HealthBased and healthColor(hum.Health / math.max(hum.MaxHealth, 1)) or State.Colors.Health)
						local healthY = State.HealthTextPos == "Below Feet" and (boxY and boxY + boxH + 14 or headPos.Y + 40)
							or State.HealthTextPos == "Below Name" and headPos.Y + 2
							or headPos.Y - 28
						obj.healthText.Position = UDim2.fromOffset(headPos.X - 42, healthY)
						obj.healthText.Visible = true
					elseif obj.healthText then obj.healthText.Visible = false end
	
					local showTracer = State.Toggles.Tracers or (State.Toggles.Snaplines and plr == snaplineTarget)
					if showTracer and obj.tracerLine and obj.tracerDistanceText and rootOnScreen and rootPos.Z > 0 then
						local endPoint = Vector2.new(rootPos.X, rootPos.Y)
						setLine(obj.tracerLine, bottomPoint, endPoint, 1)
						obj.tracerLine.BackgroundColor3 = lineColor
						obj.tracerLine.BackgroundTransparency = friendOn and 0.38 or 0.58
						obj.tracerLine.Visible = true
						local mid = bottomPoint:Lerp(endPoint, 0.55)
						obj.tracerDistanceText.Text = tostring(distance) .. " studs"
						obj.tracerDistanceText.TextColor3 = color
						obj.tracerDistanceText.Position = UDim2.fromOffset(mid.X - 36, mid.Y - 7)
						obj.tracerDistanceText.Visible = true
					else
						if obj.tracerLine then obj.tracerLine.Visible = false end
						if obj.tracerDistanceText then obj.tracerDistanceText.Visible = false end
					end
	
					if State.Toggles.FriendESP and obj.friendStar and friendOn and starOnScreen and starPos.Z > 0 then
						obj.friendStar.TextColor3 = priorityOn and ESP_COLORS.Priority or ESP_COLORS.Friend
						obj.friendStar.Position = UDim2.fromOffset(starPos.X - 17, starPos.Y - 17)
						obj.friendStar.Visible = true
					elseif obj.friendStar then obj.friendStar.Visible = false end

					if priorityOn and obj.priorityMark and priorityOnScreen and priorityPos.Z > 0 then
						obj.priorityMark.Position = UDim2.fromOffset(priorityPos.X - 15, priorityPos.Y - 15)
						obj.priorityMark.Visible = true
					elseif obj.priorityMark then
						obj.priorityMark.Visible = false
					end
	
					if State.Toggles.Skeleton then updateSkeleton(obj, plr, color) elseif obj.skeletonLines then for _, line in ipairs(obj.skeletonLines) do line.Visible = false end end
					if State.Toggles.Outlines then syncHighlightFor(plr, color) end
					if State.Toggles.Box3D then sync3DBoxFor(obj, plr, boxColor) else destroy3DBox(obj) end
	
					if State.Toggles.BoxOutline and boxX then updateBoxOutline(obj, boxX, boxY, boxW, boxH, boxColor) else hideBoxOutline(obj) end
	
					if State.Toggles.HealthBars and obj.healthBack and boxX then
						local alpha = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
						local barH = math.max(8, boxH)
						local barX = boxX - 7
						obj.healthBack.Position = UDim2.fromOffset(barX, boxY)
						obj.healthBack.Size = UDim2.fromOffset(4, barH)
						obj.healthBack.Visible = true
						obj.healthFill.BackgroundColor3 = priorityOn and ESP_COLORS.Priority or (State.Toggles.HealthBased and healthColor(alpha) or State.Colors.Health)
						obj.healthFill.Position = UDim2.new(0, 1, 1 - alpha, 1)
						obj.healthFill.Size = UDim2.new(1, -2, alpha, -2)
						obj.healthFill.Visible = true
					elseif obj.healthBack then obj.healthBack.Visible = false end
	
					if State.Toggles.Distance and obj.feetDistanceText and feetPos and feetOnScreen and feetPos.Z > 0 then
						obj.feetDistanceText.Text = tostring(distance) .. " studs"
						obj.feetDistanceText.TextColor3 = color
						obj.feetDistanceText.Position = UDim2.fromOffset(feetPos.X - 46, feetPos.Y + 2)
						obj.feetDistanceText.Visible = true
					elseif obj.feetDistanceText then obj.feetDistanceText.Visible = false end
				end
			end
		end
	
		if not State.Toggles.Outlines then clearHighlightsOnly() end
		for plr in pairs(espObjects) do
			if not Players:FindFirstChild(plr.Name) then destroyEspFor(plr) end
		end
		for plr, outline in pairs(highlightObjects) do
			if not Players:FindFirstChild(plr.Name) then pcall(function() outline:Destroy() end); highlightObjects[plr] = nil end
		end
	end
	
	function anyEspOn()
		return State.Toggles.ESPMaster and (State.Toggles.NameESP or State.Toggles.Tracers or State.Toggles.Snaplines or State.Toggles.FriendESP or State.Toggles.Skeleton or State.Toggles.Outlines or State.Toggles.BoxOutline or State.Toggles.Box3D or State.Toggles.HealthBars or State.Toggles.HealthText or State.Toggles.HeadDot or State.Toggles.ProfilePicture or State.Toggles.EquippedItem or State.Toggles.Distance)
	end
	
	function clearEspCameraSignal()
		if espCameraSignal then
			pcall(function() espCameraSignal:Disconnect() end)
			espCameraSignal = nil
		end
	end
	
	function syncEspLoop()
		if anyEspOn() and not espRenderConnection then
			lastEspUpdate = 0
			lastEspCameraCFrame = nil
			pcall(function() RunService:UnbindFromRenderStep(ESP_RENDER_NAME) end)
			RunService:BindToRenderStep(
				ESP_RENDER_NAME,
				Enum.RenderPriority.Camera.Value + 2,
				function()
					-- Camlock moves the camera during RenderStepped. Drawing once
					-- immediately after the camera pass keeps ESP glued to the target.
					updateEspFrame(camLockActive)
				end
			)
			espRenderConnection = true
		elseif (not anyEspOn()) and espRenderConnection then
			pcall(function() RunService:UnbindFromRenderStep(ESP_RENDER_NAME) end)
			clearEspCameraSignal()
			espRenderConnection = nil
			lastEspCameraCFrame = nil
			espProjectionCFrame = nil
			espProjectionViewport = nil
			espProjectionFOV = nil
			clearAllEsp()
		end
	end
	
	_G.PrivateUI_NameESP_Toggle = function(on) State.Toggles.NameESP = on and true or false; if not State.Toggles.NameESP then clearNameEspOnly() end; syncEspLoop() end
	_G.PrivateUI_ESPMaster_Toggle = function(on) State.Toggles.ESPMaster = on and true or false; syncEspLoop() end
	_G.PrivateUI_GenericESP_Toggle = function() syncEspLoop() end
	_G.PrivateUI_Tracers_Toggle = function(on) State.Toggles.Tracers = on and true or false; if not State.Toggles.Tracers then clearTracersOnly() end; syncEspLoop() end
	_G.PrivateUI_Snaplines_Toggle = function(on) State.Toggles.Snaplines = on and true or false; if not State.Toggles.Snaplines and not State.Toggles.Tracers then clearTracersOnly() end; syncEspLoop() end
	_G.PrivateUI_FriendESP_Toggle = function(on) State.Toggles.FriendESP = on and true or false; if not State.Toggles.FriendESP then clearFriendEspOnly() end; syncEspLoop() end
	_G.PrivateUI_Skeleton_Toggle = function(on) State.Toggles.Skeleton = on and true or false; if not State.Toggles.Skeleton then clearSkeletonOnly() end; syncEspLoop() end
	_G.PrivateUI_Outlines_Toggle = function(on) State.Toggles.Outlines = on and true or false; if not State.Toggles.Outlines then clearHighlightsOnly() end; syncEspLoop() end
	_G.PrivateUI_BoxOutline_Toggle = function(on) State.Toggles.BoxOutline = on and true or false; if not State.Toggles.BoxOutline then clearBoxOutlineOnly() end; syncEspLoop() end
	_G.PrivateUI_Box3D_Toggle = function(on) State.Toggles.Box3D = on and true or false; if not State.Toggles.Box3D then clearBox3DOnly() end; syncEspLoop() end
	_G.PrivateUI_HealthBars_Toggle = function(on) State.Toggles.HealthBars = on and true or false; if not State.Toggles.HealthBars then clearHealthBarsOnly() end; syncEspLoop() end
	_G.PrivateUI_Distance_Toggle = function(on) State.Toggles.Distance = on and true or false; if not State.Toggles.Distance then clearDistanceOnly() end; syncEspLoop() end
	_G.PrivateUI_ApplyBoxMode = function()
		local enabled = State.Toggles.BoxESP == true
		State.Toggles.BoxOutline = enabled and State.BoxType ~= "Cube"
		State.Toggles.Box3D = enabled and State.BoxType == "Cube"
		if not State.Toggles.BoxOutline then clearBoxOutlineOnly() end
		if not State.Toggles.Box3D then clearBox3DOnly() end
		syncEspLoop()
	end
	_G.PrivateUI_BoxESP_Toggle = function(on)
		State.Toggles.BoxESP = on and true or false
		_G.PrivateUI_ApplyBoxMode()
	end
	
	Players.PlayerRemoving:Connect(function(plr) destroyEspFor(plr) end)
	Players.PlayerAdded:Connect(function(plr) friendCache[plr] = nil end)
	
	pcall(function()
		ScreenGui.AncestryChanged:Connect(function(_, parent)
			if not parent then
				pcall(function() RunService:UnbindFromRenderStep(CAMLOCK_RENDER_NAME) end)
				if espRenderConnection then pcall(function() RunService:UnbindFromRenderStep(ESP_RENDER_NAME) end); clearEspCameraSignal(); espRenderConnection = nil end
				lastEspCameraCFrame = nil
				espProjectionCFrame = nil
				espProjectionViewport = nil
				espProjectionFOV = nil
				clearAllEsp()
			end
		end)
	end)
	
end

__PrivateUISetupESP()
__PrivateUISetupESP = nil

applyTheme("dark")
syncLogoVisibility()
removeIntroImmediately()
Main.Visible = false

-- ============================================================================
-- Unbranded two-column tabbed interface
-- The original Main remains as an internal compatibility host for callbacks
-- and state, but is never rendered. All user interaction happens here.
-- ============================================================================

task.defer(function()
	if Main and Main.Parent then Main:Destroy() end

local UI = {
	Shell = Color3.fromRGB(29, 29, 44),
	Header = Color3.fromRGB(24, 24, 37),
	Panel = Color3.fromRGB(36, 36, 55),
	Control = Color3.fromRGB(48, 48, 69),
	ControlHover = Color3.fromRGB(55, 55, 77),
	Tab = Color3.fromRGB(45, 45, 64),
	Line = Color3.fromRGB(67, 67, 88),
	Text = Color3.fromRGB(194, 193, 214),
	Muted = Color3.fromRGB(139, 137, 161),
	Dim = Color3.fromRGB(91, 89, 112),
	White = Color3.fromRGB(242, 242, 246),
	Danger = Color3.fromRGB(255, 78, 78),
}

-- Restyle the two functional external panels so every visible surface belongs
-- to the same interface rather than retaining the previous shell's colors.
TargetDisplay.BackgroundColor3 = UI.Header
TargetDisplay.BackgroundTransparency = 0
TargetDisplayText.TextColor3 = UI.Text
PriorityListArrow.BackgroundColor3 = UI.Control
PriorityListArrow.BorderColor3 = UI.Line
PriorityListArrow.TextColor3 = UI.Text
PriorityListPanel.BackgroundColor3 = UI.Shell
PriorityListPanel.BorderColor3 = UI.Line
PriorityListHeader.TextColor3 = UI.Text
PriorityListContent.BackgroundColor3 = UI.Header
PriorityListContent.ScrollBarImageColor3 = UI.Dim

local function uiNew(className, properties)
	local object = Instance.new(className)
	for property, value in pairs(properties) do
		if property ~= "Parent" then object[property] = value end
	end
	object.Parent = properties.Parent
	return object
end

local function uiCorner(parent, radius)
	return uiNew("UICorner", {
		Parent = parent,
		CornerRadius = UDim.new(0, radius),
	})
end

local softEdgeStrokes = {}
local function addSoftEdgeFade(parent, innerThickness)
	for index, layer in ipairs({
		{ Thickness = innerThickness or 2, Transparency = 0.78 },
		{ Thickness = (innerThickness or 2) + 3, Transparency = 0.88 },
		{ Thickness = (innerThickness or 2) + 7, Transparency = 0.95 },
	}) do
		local stroke = uiNew("UIStroke", {
			Name = "SoftBlackFade" .. index,
			Parent = parent,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Color3.new(0, 0, 0),
			Transparency = layer.Transparency,
			Thickness = layer.Thickness,
			Enabled = false,
		})
		table.insert(softEdgeStrokes, stroke)
	end
end

local InterfaceLayer = uiNew("ScreenGui", {
	Name = "PrivateUI_InterfaceLayer",
	Parent = GuiParent,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 2147483647,
	ZIndexBehavior = Enum.ZIndexBehavior.Global,
})
pcall(function() InterfaceLayer.OnTopOfCoreBlur = true end)
pcall(function() InterfaceLayer.ScreenInsets = Enum.ScreenInsets.None end)
pcall(function() if syn and syn.protect_gui then syn.protect_gui(InterfaceLayer) end end)

local function clampGuiPosition(gui, desiredPosition)
	local camera = workspace.CurrentCamera
	if not camera then return desiredPosition end
	local viewport = camera.ViewportSize
	local size = gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		size = Vector2.new(gui.Size.X.Offset, gui.Size.Y.Offset)
	end
	local anchor = gui.AnchorPoint
	local anchorX = (desiredPosition.X.Scale * viewport.X) + desiredPosition.X.Offset
	local anchorY = (desiredPosition.Y.Scale * viewport.Y) + desiredPosition.Y.Offset
	local maxLeft = math.max(0, viewport.X - size.X)
	local maxTop = math.max(0, viewport.Y - size.Y)
	local left = math.clamp(anchorX - (anchor.X * size.X), 0, maxLeft)
	local top = math.clamp(anchorY - (anchor.Y * size.Y), 0, maxTop)
	local clampedAnchorX = left + (anchor.X * size.X)
	local clampedAnchorY = top + (anchor.Y * size.Y)
	return UDim2.new(
		desiredPosition.X.Scale,
		clampedAnchorX - (desiredPosition.X.Scale * viewport.X),
		desiredPosition.Y.Scale,
		clampedAnchorY - (desiredPosition.Y.Scale * viewport.Y)
	)
end

local staleInterfaceBlur = Lighting:FindFirstChild("PrivateUI_InterfaceBlur")
if staleInterfaceBlur then pcall(function() staleInterfaceBlur:Destroy() end) end

local ArrayList = uiNew("Frame", {
	Name = "PrivateUI_ArrayList",
	Parent = InterfaceLayer,
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, 0),
	Size = UDim2.fromOffset(178, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 50000,
})
uiNew("UIListLayout", {
	Parent = ArrayList,
	FillDirection = Enum.FillDirection.Vertical,
	HorizontalAlignment = Enum.HorizontalAlignment.Left,
	VerticalAlignment = Enum.VerticalAlignment.Bottom,
	Padding = UDim.new(0, 1),
	SortOrder = Enum.SortOrder.LayoutOrder,
})

local WatermarkRuntime = (function()
local Stats = game:GetService("Stats")
local LocalizationService = game:GetService("LocalizationService")
local WatermarkPanel = uiNew("CanvasGroup", {
	Name = "CuriumWatermark",
	Parent = InterfaceLayer,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -18, 0, 18),
	Size = UDim2.fromOffset(292, 74),
	BackgroundColor3 = UI.Header,
	BackgroundTransparency = 0.02,
	BorderSizePixel = 0,
	Active = true,
	Visible = false,
	GroupTransparency = 1,
	ZIndex = 49000,
})
uiCorner(WatermarkPanel, 9)
uiNew("UIStroke", {
	Parent = WatermarkPanel,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = UI.Line,
	Transparency = 0.52,
	Thickness = 1,
})
uiNew("UIStroke", {
	Parent = WatermarkPanel,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = Color3.new(0, 0, 0),
	Transparency = 0.80,
	Thickness = 5,
})
uiNew("TextLabel", {
	Parent = WatermarkPanel,
	Position = UDim2.fromOffset(14, 0),
	Size = UDim2.fromOffset(82, 35),
	BackgroundTransparency = 1,
	Text = "Curium",
	TextColor3 = UI.White,
	TextSize = 13,
	Font = Enum.Font.BuilderSansBold,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 49001,
})
local WatermarkPro = uiNew("TextLabel", {
	Parent = WatermarkPanel,
	Position = UDim2.fromOffset(76, 9),
	Size = UDim2.fromOffset(34, 18),
	BackgroundColor3 = UI.Control,
	BackgroundTransparency = 0.10,
	BorderSizePixel = 0,
	Text = "PRO",
	TextColor3 = UI.Text,
	TextSize = 9,
	Font = Enum.Font.BuilderSansBold,
	ZIndex = 49002,
})
uiCorner(WatermarkPro, 9)
uiNew("UIStroke", {
	Parent = WatermarkPro,
	Color = UI.Line,
	Transparency = 0.38,
	Thickness = 1,
})
uiNew("TextLabel", {
	Parent = WatermarkPanel,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 0),
	Size = UDim2.fromOffset(164, 35),
	BackgroundTransparency = 1,
	Text = LocalPlayer.Name,
	TextColor3 = UI.Text,
	TextSize = 11,
	Font = Enum.Font.BuilderSansBold,
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 49001,
})
uiNew("Frame", {
	Parent = WatermarkPanel,
	Position = UDim2.fromOffset(14, 35),
	Size = UDim2.new(1, -28, 0, 1),
	BackgroundColor3 = UI.Line,
	BackgroundTransparency = 0.72,
	BorderSizePixel = 0,
	ZIndex = 49001,
})
local WatermarkFPS = uiNew("TextLabel", {
	Parent = WatermarkPanel,
	Position = UDim2.fromOffset(14, 36),
	Size = UDim2.fromOffset(56, 38),
	BackgroundTransparency = 1,
	RichText = true,
	Text = '<font color="#5BD58B">0</font> <font color="#77768A">FPS</font>',
	TextColor3 = UI.Muted,
	TextSize = 10,
	Font = Enum.Font.BuilderSansBold,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 49001,
})
local WatermarkPing = uiNew("TextLabel", {
	Parent = WatermarkPanel,
	Position = UDim2.fromOffset(72, 36),
	Size = UDim2.fromOffset(59, 38),
	BackgroundTransparency = 1,
	RichText = true,
	Text = '<font color="#5BD58B">● 0</font> <font color="#77768A">MS</font>',
	TextColor3 = UI.Muted,
	TextSize = 10,
	Font = Enum.Font.BuilderSansBold,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 49001,
})
local WatermarkTime = uiNew("TextLabel", {
	Parent = WatermarkPanel,
	Position = UDim2.fromOffset(135, 36),
	Size = UDim2.fromOffset(72, 38),
	BackgroundTransparency = 1,
	Text = "00:00:00",
	TextColor3 = UI.Text,
	TextSize = 10,
	Font = Enum.Font.BuilderSansBold,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 49001,
})
local WatermarkRegion = uiNew("TextLabel", {
	Parent = WatermarkPanel,
	Position = UDim2.fromOffset(210, 36),
	Size = UDim2.fromOffset(68, 38),
	BackgroundTransparency = 1,
	Text = "• --",
	TextColor3 = UI.Text,
	TextSize = 10,
	Font = Enum.Font.BuilderSansBold,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 49001,
})

local watermarkDragActive = false
local watermarkDragStart = nil
local watermarkStartPosition = nil
WatermarkPanel.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	then
		watermarkDragActive = true
		watermarkDragStart = input.Position
		watermarkStartPosition = WatermarkPanel.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then watermarkDragActive = false end
		end)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if watermarkDragActive and (
		input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch
	) then
		local delta = input.Position - watermarkDragStart
		WatermarkPanel.Position = clampGuiPosition(WatermarkPanel, UDim2.new(
			watermarkStartPosition.X.Scale,
			watermarkStartPosition.X.Offset + delta.X,
			watermarkStartPosition.Y.Scale,
			watermarkStartPosition.Y.Offset + delta.Y
		))
	end
end)

local watermarkSessionStarted = os.clock()
local watermarkFrameCount = 0
local watermarkFrameElapsed = 0
local function readWatermarkPing()
	local ok, value = pcall(function()
		local performanceStats = Stats:FindFirstChild("PerformanceStats")
		local pingItem = performanceStats and performanceStats:FindFirstChild("Ping")
		if pingItem and type(pingItem.GetValue) == "function" then return pingItem:GetValue() end
		local network = Stats:FindFirstChild("Network")
		local serverItems = network and network:FindFirstChild("ServerStatsItem")
		local dataPing = serverItems and serverItems:FindFirstChild("Data Ping")
		if dataPing and type(dataPing.GetValue) == "function" then return dataPing:GetValue() end
		return 0
	end)
	return ok and math.max(0, math.floor((tonumber(value) or 0) + 0.5)) or 0
end
local watermarkUpdateConnection = RunService.RenderStepped:Connect(function(deltaTime)
	if not WatermarkPanel.Parent then return end
	watermarkFrameCount += 1
	watermarkFrameElapsed += deltaTime
	if watermarkFrameElapsed < 0.5 then return end
	local fps = math.floor((watermarkFrameCount / math.max(watermarkFrameElapsed, 0.001)) + 0.5)
	local elapsed = math.max(0, math.floor(os.clock() - watermarkSessionStarted))
	local hours = math.floor(elapsed / 3600)
	local minutes = math.floor((elapsed % 3600) / 60)
	local seconds = elapsed % 60
	WatermarkFPS.Text = ('<font color="#5BD58B">%d</font> <font color="#77768A">FPS</font>'):format(fps)
	WatermarkPing.Text = ('<font color="#5BD58B">● %d</font> <font color="#77768A">MS</font>'):format(readWatermarkPing())
	WatermarkTime.Text = ("%02d:%02d:%02d"):format(hours, minutes, seconds)
	watermarkFrameCount = 0
	watermarkFrameElapsed = 0
end)
task.spawn(function()
	local ok, region = pcall(function()
		return LocalizationService:GetCountryRegionForPlayerAsync(LocalPlayer)
	end)
	if ok and type(region) == "string" and region ~= "" and WatermarkRegion.Parent then
		WatermarkRegion.Text = "• " .. region
	end
end)
return {
	Panel = WatermarkPanel,
	Connection = watermarkUpdateConnection,
}
end)()

local ModernShell = uiNew("CanvasGroup", {
	Name = "PrivateShell",
	Parent = InterfaceLayer,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 4, 0.5, 0),
	Size = UDim2.fromOffset(608, 970),
	BackgroundColor3 = UI.Shell,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Active = true,
	Visible = false,
	GroupTransparency = 1,
	ZIndex = 20,
})
uiCorner(ModernShell, 10)
uiNew("UIStroke", {
	Parent = ModernShell,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = UI.Line,
	Transparency = 0.48,
	Thickness = 1,
})

local InterfaceHaze = uiNew("Frame", {
	Name = "InterfaceEdgeHaze",
	Parent = InterfaceLayer,
	AnchorPoint = ModernShell.AnchorPoint,
	Position = ModernShell.Position,
	Size = ModernShell.Size,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 18,
})
uiCorner(InterfaceHaze, 10)
local function addHazeStrip(name, position, size, rotation, sequence)
	local strip = uiNew("Frame", {
		Name = name,
		Parent = InterfaceHaze,
		Position = position,
		Size = size,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 18,
	})
	uiNew("UIGradient", {
		Parent = strip,
		Rotation = rotation,
		Transparency = sequence,
		Color = ColorSequence.new(Color3.new(0, 0, 0)),
	})
end
local outwardFade = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.38, 0.92),
	NumberSequenceKeypoint.new(0.72, 0.72),
	NumberSequenceKeypoint.new(1, 0.46),
})
addHazeStrip("TopFade", UDim2.fromOffset(0, -18), UDim2.new(1, 0, 0, 18), 90, outwardFade)
addHazeStrip("BottomFade", UDim2.new(0, 0, 1, 0), UDim2.new(1, 0, 0, 18), 270, outwardFade)
addHazeStrip("LeftFade", UDim2.fromOffset(-18, 0), UDim2.new(0, 18, 1, 0), 0, outwardFade)
addHazeStrip("RightFade", UDim2.new(1, 0, 0, 0), UDim2.new(0, 18, 1, 0), 180, outwardFade)
for index, layer in ipairs({
	{ Thickness = 4, Transparency = 0.62 },
	{ Thickness = 8, Transparency = 0.76 },
	{ Thickness = 13, Transparency = 0.87 },
	{ Thickness = 20, Transparency = 0.95 },
}) do
	uiNew("UIStroke", {
		Name = "HazeLayer" .. index,
		Parent = InterfaceHaze,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(0, 0, 0),
		Transparency = layer.Transparency,
		Thickness = layer.Thickness,
	})
end
ModernShell:GetPropertyChangedSignal("Position"):Connect(function()
	InterfaceHaze.Position = ModernShell.Position
end)
ModernShell:GetPropertyChangedSignal("Size"):Connect(function()
	InterfaceHaze.Size = ModernShell.Size
end)

local ModernScale = uiNew("UIScale", {
	Parent = ModernShell,
	Scale = 1,
})

local ModernAccentLine = uiNew("Frame", {
	Name = "AccentLine",
	Parent = ModernShell,
	Position = UDim2.fromOffset(10, 0),
	Size = UDim2.new(1, -20, 0, 2),
	BackgroundColor3 = State.Colors.Accent,
	BackgroundTransparency = 0.18,
	BorderSizePixel = 0,
	Visible = State.Toggles.UIAccentLine == true,
	ZIndex = 30,
})
uiCorner(ModernAccentLine, 2)

local TopBar = uiNew("Frame", {
	Name = "TopBar",
	Parent = ModernShell,
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundColor3 = UI.Header,
	BackgroundTransparency = 0,
	BorderSizePixel = 0,
	Active = true,
	ZIndex = 22,
})
uiCorner(TopBar, 10)
uiNew("Frame", {
	Parent = TopBar,
	Position = UDim2.fromOffset(0, 34),
	Size = UDim2.new(1, 0, 0, 10),
	BackgroundColor3 = UI.Header,
	BorderSizePixel = 0,
	ZIndex = 22,
})
uiNew("TextLabel", {
	Parent = TopBar,
	Position = UDim2.fromOffset(18, 0),
	Size = UDim2.fromOffset(160, 44),
	BackgroundTransparency = 1,
	Text = "Curium",
	TextColor3 = UI.Text,
	TextSize = 13,
	Font = Enum.Font.BuilderSansBold,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 23,
})
uiNew("TextLabel", {
	Parent = TopBar,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -18, 0, 0),
	Size = UDim2.fromOffset(220, 44),
	BackgroundTransparency = 1,
	Text = LocalPlayer.DisplayName,
	TextColor3 = UI.Muted,
	TextSize = 12,
	Font = Enum.Font.BuilderSansMedium,
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 23,
})

local Navigation = uiNew("Frame", {
	Name = "Navigation",
	Parent = ModernShell,
	Position = UDim2.fromOffset(18, 48),
	Size = UDim2.new(1, -36, 0, 38),
	BackgroundColor3 = UI.Shell,
	BackgroundTransparency = 0,
	Active = true,
	ZIndex = 22,
})
uiCorner(Navigation, 7)
uiNew("UIListLayout", {
	Parent = Navigation,
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Left,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
})
uiNew("Frame", {
	Parent = ModernShell,
	Position = UDim2.fromOffset(0, 43),
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = UI.Line,
	BackgroundTransparency = 0.72,
	BorderSizePixel = 0,
	ZIndex = 22,
})
local Footer = uiNew("Frame", {
	Name = "Footer",
	Parent = ModernShell,
	Position = UDim2.new(0, 0, 1, -28),
	Size = UDim2.new(1, 0, 0, 28),
	BackgroundColor3 = UI.Header,
	BorderSizePixel = 0,
	ZIndex = 22,
})
uiCorner(Footer, 10)
uiNew("Frame", {
	Parent = Footer,
	Size = UDim2.new(1, 0, 0, 10),
	BackgroundColor3 = UI.Header,
	BorderSizePixel = 0,
	ZIndex = 22,
})
uiNew("Frame", {
	Parent = Footer,
	Name = "StatusDot",
	Position = UDim2.fromOffset(18, 11),
	Size = UDim2.fromOffset(6, 6),
	BackgroundColor3 = Color3.fromRGB(62, 207, 118),
	BorderSizePixel = 0,
	ZIndex = 23,
})
uiCorner(Footer:FindFirstChild("StatusDot"), 3)
uiNew("TextLabel", {
	Parent = Footer,
	Position = UDim2.fromOffset(30, 0),
	Size = UDim2.fromOffset(120, 28),
	BackgroundTransparency = 1,
	Text = "1 Online",
	TextColor3 = UI.Muted,
	TextSize = 11,
	Font = Enum.Font.BuilderSans,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 23,
})
uiNew("TextLabel", {
	Parent = Footer,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -18, 0, 0),
	Size = UDim2.fromOffset(220, 28),
	BackgroundTransparency = 1,
	Text = "@" .. LocalPlayer.Name,
	TextColor3 = UI.Dim,
	TextSize = 11,
	Font = Enum.Font.BuilderSans,
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 23,
})

local ModernDragging = false
local ModernDragInput = nil
local ModernDragStart = nil
local ModernStartPosition = nil

TopBar.InputBegan:Connect(function(input)
	if waitingForKey then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
	then
		ModernDragging = true
		ModernDragStart = input.Position
		ModernStartPosition = ModernShell.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				ModernDragging = false
			end
		end)
	end
end)
TopBar.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch
	then
		ModernDragInput = input
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if ModernDragging and input == ModernDragInput then
		local delta = input.Position - ModernDragStart
		ModernShell.Position = clampGuiPosition(ModernShell, UDim2.new(
			ModernStartPosition.X.Scale,
			ModernStartPosition.X.Offset + (delta.X / ModernScale.Scale),
			ModernStartPosition.Y.Scale,
			ModernStartPosition.Y.Offset + (delta.Y / ModernScale.Scale)
		))
	end
end)

local PagesHolder = uiNew("Frame", {
	Name = "Pages",
	Parent = ModernShell,
	Position = UDim2.fromOffset(10, 96),
	Size = UDim2.new(1, -20, 1, -132),
	BackgroundTransparency = 1,
	ZIndex = 21,
})

local modernPages = {}
local modernTabs = {}
local activeModernPage = nil

local function makeColumn(parent, name, position, size)
	local column = uiNew("Frame", {
		Name = name,
		Parent = parent,
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 22,
	})
	local content = uiNew("Frame", {
		Parent = column,
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 22,
	})
	local layout = uiNew("UIListLayout", {
		Parent = content,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	return content, layout
end

local function createModernPage(name)
	task.wait(0.02)
	local page = uiNew("ScrollingFrame", {
		Name = name .. "Page",
		Parent = PagesHolder,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = UI.Dim,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		Visible = false,
		ZIndex = 21,
	})
	local content = uiNew("Frame", {
		Name = "SharedContent",
		Parent = page,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -6, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 22,
	})
	local pageScale = uiNew("UIScale", { Parent = page, Scale = 1 })
	local left, leftLayout = makeColumn(content, "Left", UDim2.fromOffset(0, 0), UDim2.new(0.5, -5, 0, 0))
	local right, rightLayout = makeColumn(content, "Right", UDim2.new(0.5, 5, 0, 0), UDim2.new(0.5, -5, 0, 0))
	local function updateSharedCanvas()
		local contentHeight = math.max(leftLayout.AbsoluteContentSize.Y, rightLayout.AbsoluteContentSize.Y)
		-- Keep one shared scroll surface and leave room for future sections.
		content.Size = UDim2.new(1, -6, 0, contentHeight + 140)
		page.CanvasSize = UDim2.fromOffset(0, contentHeight + 140)
	end
	leftLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateSharedCanvas)
	rightLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateSharedCanvas)
	task.defer(updateSharedCanvas)
	modernPages[name] = { Frame = page, Left = left, Right = right, Scale = pageScale }
	return modernPages[name]
end

local function showModernPage(name)
	activeModernPage = name
	for pageName, data in pairs(modernPages) do
		local active = pageName == name
		data.Frame.Visible = active
		if active and data.Scale then
			data.Scale.Scale = 0.992
			TweenService:Create(data.Scale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
	for tabName, data in pairs(modernTabs) do
		local active = tabName == name
		TweenService:Create(data.Button, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
			BackgroundTransparency = active and 0.92 or 1,
			BackgroundColor3 = active and UI.Tab or UI.Shell,
		}):Play()
		TweenService:Create(data.Label, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
			TextColor3 = active and UI.Text or UI.Muted,
		}):Play()
		data.Stroke.Color = active and State.Colors.Accent or UI.Line
		TweenService:Create(data.Stroke, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
			Transparency = active and 0.38 or 1,
		}):Play()
		if data.Shine then data.Shine.Enabled = active end
	end
end

for index, pageName in ipairs({ "Combat", "Visuals", "World", "Character", "Options", "Configs", "NPC", "Teams" }) do
	createModernPage(pageName)
	local tab = uiNew("TextButton", {
		Parent = Navigation,
		LayoutOrder = index,
		Size = UDim2.fromOffset(66, 26),
		BackgroundColor3 = UI.Shell,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 23,
	})
	uiCorner(tab, 13)
	local tabStroke = uiNew("UIStroke", {
		Parent = tab,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = UI.Line,
		Transparency = 1,
		Thickness = 1,
	})
	local shine = uiNew("UIGradient", {
		Parent = tabStroke,
		Enabled = false,
		Rotation = 0,
		Offset = Vector2.new(-1, 0),
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, UI.Line),
			ColorSequenceKeypoint.new(0.45, State.Colors.Accent),
			ColorSequenceKeypoint.new(0.55, UI.White),
			ColorSequenceKeypoint.new(1, UI.Line),
		}),
	})
	TweenService:Create(shine, TweenInfo.new(3.4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {
		Offset = Vector2.new(1, 0),
	}):Play()
	local label = uiNew("TextLabel", {
		Parent = tab,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = pageName,
		TextColor3 = UI.Muted,
		TextSize = 12,
		Font = Enum.Font.BuilderSansMedium,
		ZIndex = 24,
	})
	modernTabs[pageName] = { Button = tab, Label = label, Stroke = tabStroke, Shine = shine }
	tab.MouseButton1Click:Connect(function() showModernPage(pageName) end)
	tab.MouseEnter:Connect(function()
		if activeModernPage ~= pageName then label.TextColor3 = UI.Text end
	end)
	tab.MouseLeave:Connect(function()
		if activeModernPage ~= pageName then label.TextColor3 = UI.Muted end
	end)
end

local function createSection(parent, title)
	task.wait(0.018)
	local section = uiNew("Frame", {
		Name = title or "TabbedSection",
		Parent = parent,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = UI.Panel,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		ZIndex = 23,
	})
	uiCorner(section, 10)
	uiNew("UIStroke", {
		Parent = section,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = UI.Line,
		Transparency = 0.80,
		Thickness = 1,
	})
	addSoftEdgeFade(section, 2)
	uiNew("UIPadding", {
		Parent = section,
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	})
	uiNew("UIListLayout", {
		Parent = section,
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	if title then
		uiNew("TextLabel", {
			Name = "SectionTitle",
			Parent = section,
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 25),
			BackgroundTransparency = 1,
			Text = title,
			TextColor3 = UI.Text,
			TextSize = 12,
			Font = Enum.Font.BuilderSansMedium,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 24,
		})
		uiNew("Frame", {
			Parent = section:FindFirstChild("SectionTitle"),
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 0),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = UI.Line,
			BackgroundTransparency = 0.72,
			BorderSizePixel = 0,
			ZIndex = 24,
		})
	end
	return section
end

local closeModernDropdown
local function createTabbedSection(parent, names, fixedBodyHeights)
	local section = createSection(parent, false)
	section.AutomaticSize = Enum.AutomaticSize.None
	local tabGap = 3
	local tabCount = math.max(#names, 1)
	local tabOffset = -((tabGap * (tabCount - 1)) / tabCount)
	local strip = uiNew("Frame", {
		Parent = section, LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 27),
		BackgroundTransparency = 1, ZIndex = 24,
	})
	uiNew("UIListLayout", {
		Parent = strip, FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, tabGap), SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
	local bodies, buttons, bodyLayouts, bodyScales = {}, {}, {}, {}
	local activeIndex = 1
	local function resizeToActiveBody()
		local layout = bodyLayouts[activeIndex]
		local fixedHeight = fixedBodyHeights and fixedBodyHeights[activeIndex]
		local bodyHeight = fixedHeight or (layout and layout.AbsoluteContentSize.Y or 0)
		-- 27px tab strip, 3px inter-item gap, and the section's 22px vertical padding.
		section.Size = UDim2.new(1, 0, 0, 52 + bodyHeight)
	end
	for index, name in ipairs(names) do
		local button = uiNew("TextButton", {
			Parent = strip, LayoutOrder = index, Size = UDim2.new(1 / tabCount, tabOffset, 0, 24),
			BackgroundColor3 = UI.Tab, BackgroundTransparency = index == 1 and 0.3 or 1,
			BorderSizePixel = 0, Text = name, TextColor3 = index == 1 and UI.Text or UI.Muted,
			TextSize = 12, Font = Enum.Font.BuilderSansMedium, AutoButtonColor = false, ZIndex = 25,
		})
		uiCorner(button, 5)
		buttons[index] = button
		local fixedHeight = fixedBodyHeights and fixedBodyHeights[index]
		local body = uiNew(fixedHeight and "ScrollingFrame" or "Frame", {
			Parent = section, LayoutOrder = index, Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = fixedHeight and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, BorderSizePixel = 0,
			Visible = index == 1, ZIndex = 24,
		})
		if fixedHeight then
			body.Size = UDim2.new(1, 0, 0, fixedHeight)
			body.CanvasSize = UDim2.fromOffset(0, 0)
			body.AutomaticCanvasSize = Enum.AutomaticSize.None
			body.ScrollingDirection = Enum.ScrollingDirection.Y
			body.ScrollBarThickness = 2
			body.ScrollBarImageColor3 = UI.Dim
			uiNew("UIPadding", {
				Parent = body,
				PaddingLeft = UDim.new(0, 6),
				PaddingRight = UDim.new(0, 11),
			})
		end
		local bodyLayout = uiNew("UIListLayout", {
			Parent = body, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder
		})
		bodyScales[index] = uiNew("UIScale", { Parent = body, Scale = 1 })
		bodyLayouts[index] = bodyLayout
		bodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			if fixedHeight then
				body.CanvasSize = UDim2.fromOffset(0, bodyLayout.AbsoluteContentSize.Y + 6)
			end
			if activeIndex == index then resizeToActiveBody() end
		end)
		bodies[index] = body
		button.MouseButton1Click:Connect(function()
			closeModernDropdown()
			activeIndex = index
			for i, candidate in ipairs(bodies) do
				local active = i == index
				candidate.Visible = active
				TweenService:Create(buttons[i], TweenInfo.new(0.13, Enum.EasingStyle.Quad), {
					BackgroundTransparency = active and 0.3 or 1,
					TextColor3 = active and UI.Text or UI.Muted,
				}):Play()
				if active and bodyScales[i] then
					bodyScales[i].Scale = 0.988
					TweenService:Create(bodyScales[i], TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Scale = 1,
					}):Play()
				end
			end
			task.defer(resizeToActiveBody)
		end)
	end
	task.defer(resizeToActiveBody)
	return section, bodies
end

local modernToggleUpdates = {}
local oldRefreshToggleVisual = refreshToggleVisual
refreshToggleVisual = function(stateName)
	if oldRefreshToggleVisual then pcall(oldRefreshToggleVisual, stateName) end
	local updates = modernToggleUpdates[stateName]
	if type(updates) == "function" then
		pcall(updates)
	elseif type(updates) == "table" then
		for _, update in ipairs(updates) do pcall(update) end
	end
	pcall(refreshArrayList, stateName)
end

local modernControlOrder = 0
local function nextControlOrder()
	modernControlOrder = modernControlOrder + 1
	return modernControlOrder
end

local activeColorPicker = nil
local activeColorPickerCleanup = nil
local activeColorPickerKey = nil
local activeColorPickerSwatch = nil
local function openModernColorPicker(colorKey, swatch)
	if activeColorPickerCleanup and activeColorPickerKey == colorKey and activeColorPickerSwatch == swatch then
		activeColorPickerCleanup()
		return
	end
	if activeColorPickerCleanup then activeColorPickerCleanup() elseif activeColorPicker then activeColorPicker:Destroy() end
	local current = State.Colors[colorKey] or Color3.new(1, 1, 1)
	local hue, saturation, brightness = current:ToHSV()
	local picker = uiNew("Frame", {
		Parent = ModernShell,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(300, 330),
		BackgroundColor3 = UI.Header,
		BorderSizePixel = 0,
		ZIndex = 30000,
	})
	activeColorPicker = picker
	activeColorPickerKey = colorKey
	activeColorPickerSwatch = swatch
	uiCorner(picker, 8)
	uiNew("UIStroke", { Parent = picker, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = UI.Line, Transparency = 0.28, Thickness = 1 })
	uiNew("TextLabel", {
		Parent = picker, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 24),
		BackgroundTransparency = 1, Text = "Custom Color", TextColor3 = UI.Text, TextSize = 13,
		Font = Enum.Font.BuilderSansMedium, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 30001,
	})
	local syncPicker
	local presets = {
		Color3.fromRGB(255,255,255), Color3.fromRGB(255,75,75), Color3.fromRGB(255,170,60),
		Color3.fromRGB(255,235,70), Color3.fromRGB(70,225,115), Color3.fromRGB(65,165,255),
		Color3.fromRGB(155,105,255), Color3.fromRGB(255,90,205),
	}
	for index, preset in ipairs(presets) do
		local presetButton = uiNew("TextButton", {
			Parent = picker, Position = UDim2.fromOffset(14 + ((index - 1) * 34), 38),
			Size = UDim2.fromOffset(26, 22), BackgroundColor3 = preset, BorderSizePixel = 0,
			Text = "", AutoButtonColor = false, ZIndex = 30002,
		})
		uiCorner(presetButton, 4)
		presetButton.MouseButton1Click:Connect(function()
			hue, saturation, brightness = preset:ToHSV()
			if syncPicker then syncPicker() end
		end)
	end
	local colorSquare = uiNew("TextButton", {
		Parent = picker, Position = UDim2.fromOffset(14, 70), Size = UDim2.new(1, -28, 0, 150),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Text = "",
		AutoButtonColor = false, ZIndex = 30001,
	})
	uiCorner(colorSquare, 5)
	uiNew("UIGradient", {
		Parent = colorSquare,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHSV(0,1,1)),
			ColorSequenceKeypoint.new(0.17, Color3.fromHSV(0.17,1,1)),
			ColorSequenceKeypoint.new(0.33, Color3.fromHSV(0.33,1,1)),
			ColorSequenceKeypoint.new(0.5, Color3.fromHSV(0.5,1,1)),
			ColorSequenceKeypoint.new(0.67, Color3.fromHSV(0.67,1,1)),
			ColorSequenceKeypoint.new(0.83, Color3.fromHSV(0.83,1,1)),
			ColorSequenceKeypoint.new(1, Color3.fromHSV(1,1,1)),
		}),
	})
	local whiteFade = uiNew("Frame", {
		Parent = colorSquare, Size = UDim2.fromScale(1,1), BackgroundColor3 = Color3.new(1,1,1),
		BorderSizePixel = 0, ZIndex = 30002,
	})
	uiCorner(whiteFade, 5)
	uiNew("UIGradient", {
		Parent = whiteFade, Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		}),
	})
	local colorCursor = uiNew("Frame", {
		Parent = colorSquare, AnchorPoint = Vector2.new(0.5,0.5),
		Size = UDim2.fromOffset(10,10), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 30004,
	})
	uiCorner(colorCursor, 5)
	uiNew("UIStroke", { Parent = colorCursor, Color = Color3.new(1,1,1), Thickness = 2, Transparency = 0.05 })
	local brightnessBar = uiNew("TextButton", {
		Parent = picker, Position = UDim2.fromOffset(14, 232), Size = UDim2.new(1, -28, 0, 20),
		BackgroundColor3 = Color3.fromHSV(hue, saturation, 1), BorderSizePixel = 0, Text = "",
		AutoButtonColor = false, ZIndex = 30001,
	})
	uiCorner(brightnessBar, 5)
	local brightnessGradient = uiNew("UIGradient", {
		Parent = brightnessBar,
		Color = ColorSequence.new(Color3.fromHSV(hue, saturation, 1), Color3.new(0,0,0)),
	})
	local brightnessCursor = uiNew("Frame", {
		Parent = brightnessBar, AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.new(1 - brightness,0,0.5,0),
		Size = UDim2.fromOffset(4,24), BackgroundColor3 = Color3.new(1,1,1), BorderSizePixel = 0, ZIndex = 30003,
	})
	uiCorner(brightnessCursor, 2)
	local preview = uiNew("Frame", {
		Parent = picker, Position = UDim2.fromOffset(14, 263), Size = UDim2.new(1, -28, 0, 25),
		BackgroundColor3 = current, BorderSizePixel = 0, ZIndex = 30001,
	})
	uiCorner(preview, 5)
	local draggingColor, draggingBrightness = false, false
	local pickerConnections = {}
	syncPicker = function()
		local chosen = Color3.fromHSV(hue, saturation, brightness)
		preview.BackgroundColor3 = chosen
		brightnessBar.BackgroundColor3 = Color3.fromHSV(hue, saturation, 1)
		brightnessGradient.Color = ColorSequence.new(Color3.fromHSV(hue, saturation, 1), Color3.new(0,0,0))
		colorCursor.Position = UDim2.new(hue, 0, 1 - saturation, 0)
		brightnessCursor.Position = UDim2.new(1 - brightness, 0, 0.5, 0)
	end
	local function setColorFromPosition(position)
		hue = math.clamp((position.X - colorSquare.AbsolutePosition.X) / colorSquare.AbsoluteSize.X, 0, 1)
		saturation = 1 - math.clamp((position.Y - colorSquare.AbsolutePosition.Y) / colorSquare.AbsoluteSize.Y, 0, 1)
		syncPicker()
	end
	local function setBrightnessFromPosition(position)
		brightness = 1 - math.clamp((position.X - brightnessBar.AbsolutePosition.X) / brightnessBar.AbsoluteSize.X, 0, 1)
		syncPicker()
	end
	table.insert(pickerConnections, colorSquare.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingColor = true
			setColorFromPosition(input.Position)
		end
	end))
	table.insert(pickerConnections, brightnessBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingBrightness = true
			setBrightnessFromPosition(input.Position)
		end
	end))
	table.insert(pickerConnections, UserInputService.InputChanged:Connect(function(input)
		if draggingColor then setColorFromPosition(input.Position) end
		if draggingBrightness then setBrightnessFromPosition(input.Position) end
	end))
	table.insert(pickerConnections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingColor, draggingBrightness = false, false
		end
	end))
	local function disposePicker()
		for _, connection in ipairs(pickerConnections) do connection:Disconnect() end
		picker:Destroy()
		activeColorPicker = nil
		activeColorPickerCleanup = nil
		activeColorPickerKey = nil
		activeColorPickerSwatch = nil
	end
	activeColorPickerCleanup = disposePicker
	syncPicker()
	local cancel = uiNew("TextButton", {
		Parent = picker, Position = UDim2.new(0.5, 4, 1, -34), Size = UDim2.new(0.5, -18, 0, 26),
		BackgroundColor3 = UI.Control, BorderSizePixel = 0, Text = "Cancel", TextColor3 = UI.Muted,
		TextSize = 12, Font = Enum.Font.BuilderSansMedium, AutoButtonColor = false, ZIndex = 30001,
	})
	uiCorner(cancel, 5)
	local apply = uiNew("TextButton", {
		Parent = picker, Position = UDim2.new(0, 14, 1, -34), Size = UDim2.new(0.5, -18, 0, 26),
		BackgroundColor3 = UI.Tab, BorderSizePixel = 0, Text = "Apply", TextColor3 = UI.Text,
		TextSize = 12, Font = Enum.Font.BuilderSansMedium, AutoButtonColor = false, ZIndex = 30001,
	})
	uiCorner(apply, 5)
	cancel.MouseButton1Click:Connect(disposePicker)
	apply.MouseButton1Click:Connect(function()
		local chosen = Color3.fromHSV(hue, saturation, brightness)
		State.Colors[colorKey] = chosen
		swatch.BackgroundColor3 = chosen
		if colorKey == "Accent" then
			ModernAccentLine.BackgroundColor3 = chosen
			for tabName, tabData in pairs(modernTabs) do
				if tabName == activeModernPage then tabData.Stroke.Color = chosen end
			end
		end
		if colorKey == "Ambience" and type(_G.PrivateUI_ApplyWorldLighting) == "function" then
			_G.PrivateUI_ApplyWorldLighting()
		end
		disposePicker()
	end)
end

local function addToggle(section, labelText, stateName, colorKey, labelColor)
	local row = uiNew("TextButton", {
		Parent = section,
		LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 25),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 24,
	})
	local box = uiNew("Frame", {
		Parent = row,
		Position = UDim2.fromOffset(0, 3),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = UI.Control,
		BorderSizePixel = 0,
		ZIndex = 25,
	})
	uiCorner(box, 3)
	local stroke = uiNew("UIStroke", {
		Parent = box,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = UI.Line,
		Transparency = 0.72,
		Thickness = 1,
	})
	uiNew("TextLabel", {
		Parent = row,
		Position = UDim2.fromOffset(28, 0),
		Size = UDim2.new(1, -28, 1, 0),
		BackgroundTransparency = 1,
		Text = labelText,
		TextColor3 = labelColor or UI.Text,
		TextSize = 12,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 25,
	})
	if colorKey then
		local swatch = uiNew("TextButton", {
			Parent = row,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = State.Colors[colorKey] or UI.White,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 27,
		})
		uiCorner(swatch, 5)
		swatch.MouseButton1Click:Connect(function() openModernColorPicker(colorKey, swatch) end)
	end
	local function update()
		local enabled = State.Toggles[stateName] == true
		box.BackgroundColor3 = enabled and UI.White or UI.Control
		stroke.Color = enabled and UI.White or UI.Line
		stroke.Transparency = enabled and 0.55 or 0.72
	end
	local registered = modernToggleUpdates[stateName]
	if type(registered) == "function" then
		modernToggleUpdates[stateName] = { registered, update }
	elseif type(registered) == "table" then
		table.insert(registered, update)
	else
		modernToggleUpdates[stateName] = update
	end
	row.MouseButton1Click:Connect(function()
		State.Toggles[stateName] = not State.Toggles[stateName]
		refreshToggleVisual(stateName)
		local ok, err = pcall(dispatchToggleState, stateName)
		if not ok then warn("[Interface] toggle failed: " .. tostring(err)) end
	end)
	row.MouseEnter:Connect(function() row.BackgroundTransparency = 0.93 end)
	row.MouseLeave:Connect(function() row.BackgroundTransparency = 1 end)
	update()
	return row
end

local function addKeybind(section, labelText, stateName)
	local row = uiNew("Frame", {
		Parent = section,
		LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 25),
		BackgroundTransparency = 1,
		ZIndex = 24,
	})
	uiNew("TextLabel", {
		Parent = row,
		Size = UDim2.new(1, -72, 1, 0),
		BackgroundTransparency = 1,
		Text = labelText,
		TextColor3 = UI.Text,
		TextSize = 12,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 25,
	})
	local clear = uiNew("TextButton", {
		Parent = row,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -49, 0.5, 0),
		Size = UDim2.fromOffset(18, 22),
		BackgroundTransparency = 1,
		Text = "×",
		TextColor3 = UI.Muted,
		TextSize = 13,
		Font = Enum.Font.BuilderSansMedium,
		AutoButtonColor = false,
		ZIndex = 26,
	})
	local button = uiNew("TextButton", {
		Parent = row,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(32, 22),
		BackgroundColor3 = UI.Control,
		BorderSizePixel = 0,
		Text = shortKeyName(State.Keybinds[stateName]),
		TextColor3 = UI.Text,
		TextSize = 12,
		Font = Enum.Font.BuilderSansMedium,
		AutoButtonColor = false,
		ZIndex = 26,
	})
	uiCorner(button, 11)
	uiNew("UIStroke", {
		Parent = button,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = UI.Line,
		Transparency = 0.78,
		Thickness = 1,
	})
	button.MouseButton1Click:Connect(function()
		if waitingForKey and waitingForKey.Box ~= button then
			waitingForKey.Box.Text = shortKeyName(State.Keybinds[waitingForKey.Name])
		end
		if waitingForKey and waitingForKey.Box == button then
			button.Text = shortKeyName(State.Keybinds[stateName])
			waitingForKey = nil
			return
		end
		waitingForKey = { Name = stateName, Box = button }
		button.Text = "KEY"
	end)
	clear.MouseButton1Click:Connect(function()
		State.Keybinds[stateName] = nil
		button.Text = "..."
		if waitingForKey and waitingForKey.Name == stateName then waitingForKey = nil end
	end)
	local function resizePill()
		button.Size = UDim2.fromOffset(math.clamp((#button.Text * 7) + 16, 30, 40), 22)
	end
	button:GetPropertyChangedSignal("Text"):Connect(resizePill)
	resizePill()
	return row
end

local function addToggleWithKeybind(section, labelText, toggleName, keybindName, colorKey, labelColor)
	local row = addToggle(section, labelText, toggleName, colorKey, labelColor)
	local clear = uiNew("TextButton", {
		Parent = row,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -46, 0.5, 0),
		Size = UDim2.fromOffset(16, 20),
		BackgroundTransparency = 1,
		Text = "×",
		TextColor3 = UI.Muted,
		TextSize = 12,
		Font = Enum.Font.BuilderSansMedium,
		ZIndex = 28,
	})
	local button = uiNew("TextButton", {
		Parent = row,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(32, 22),
		BackgroundColor3 = UI.Control,
		BorderSizePixel = 0,
		Text = shortKeyName(State.Keybinds[keybindName]),
		TextColor3 = UI.Text,
		TextSize = 11,
		Font = Enum.Font.BuilderSansMedium,
		AutoButtonColor = false,
		ZIndex = 28,
	})
	uiCorner(button, 11)
	uiNew("UIStroke", { Parent = button, Color = UI.Line, Transparency = 0.78, Thickness = 1 })
	local function resizePill()
		button.Size = UDim2.fromOffset(math.clamp((#button.Text * 7) + 16, 30, 40), 22)
	end
	button:GetPropertyChangedSignal("Text"):Connect(resizePill)
	button.MouseButton1Click:Connect(function()
		if waitingForKey and waitingForKey.Box ~= button then
			waitingForKey.Box.Text = shortKeyName(State.Keybinds[waitingForKey.Name])
		end
		if waitingForKey and waitingForKey.Box == button then
			button.Text = shortKeyName(State.Keybinds[keybindName])
			waitingForKey = nil
			return
		end
		waitingForKey = { Name = keybindName, Box = button }
		button.Text = "KEY"
	end)
	clear.MouseButton1Click:Connect(function()
		State.Keybinds[keybindName] = nil
		button.Text = "..."
		if waitingForKey and waitingForKey.Name == keybindName then waitingForKey = nil end
	end)
	resizePill()
	return row
end

local function addDisabledToggle(section, labelText)
	local row = uiNew("Frame", {
		Parent = section,
		LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 25),
		BackgroundTransparency = 1,
		ZIndex = 24,
	})
	local box = uiNew("Frame", {
		Parent = row,
		Position = UDim2.fromOffset(0, 3),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = UI.Header,
		BackgroundTransparency = 0.28,
		BorderSizePixel = 0,
		ZIndex = 25,
	})
	uiCorner(box, 3)
	uiNew("UIStroke", { Parent = box, Color = UI.Line, Transparency = 0.86, Thickness = 1 })
	uiNew("TextLabel", {
		Parent = row,
		Position = UDim2.fromOffset(28, 0),
		Size = UDim2.new(1, -50, 1, 0),
		BackgroundTransparency = 1,
		Text = labelText,
		TextColor3 = UI.Dim,
		TextTransparency = 0.18,
		TextSize = 12,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 25,
	})
	uiNew("TextLabel", {
		Parent = row,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(20, 25),
		BackgroundTransparency = 1,
		Text = "?",
		TextColor3 = UI.Dim,
		TextTransparency = 0.28,
		TextSize = 11,
		Font = Enum.Font.BuilderSansMedium,
		ZIndex = 25,
	})
	return row
end

local function addDisabledSlider(section, labelText, valueText)
	local row = uiNew("Frame", {
		Parent = section, LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, ZIndex = 24,
	})
	uiNew("TextLabel", {
		Parent = row, Size = UDim2.new(0.75, 0, 0, 21), BackgroundTransparency = 1,
		Text = labelText, TextColor3 = UI.Dim, TextTransparency = 0.18, TextSize = 12,
		Font = Enum.Font.BuilderSans, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 25,
	})
	uiNew("TextLabel", {
		Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.25, 0, 0, 21), BackgroundTransparency = 1,
		Text = tostring(valueText), TextColor3 = UI.Dim, TextTransparency = 0.18,
		TextSize = 12, Font = Enum.Font.BuilderSans, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 25,
	})
	local track = uiNew("Frame", {
		Parent = row, Position = UDim2.fromOffset(0, 25), Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = UI.Line, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 25,
	})
	uiCorner(track, 3)
	return row
end

local function addDisabledDropdown(section, labelText, valueText)
	local row = uiNew("Frame", {
		Parent = section, LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, ZIndex = 24,
	})
	uiNew("TextLabel", {
		Parent = row, Size = UDim2.new(1, 0, 0, 19), BackgroundTransparency = 1,
		Text = labelText, TextColor3 = UI.Dim, TextTransparency = 0.18, TextSize = 12,
		Font = Enum.Font.BuilderSans, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 25,
	})
	local field = uiNew("Frame", {
		Parent = row, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 29),
		BackgroundColor3 = UI.Header, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 25,
	})
	uiCorner(field, 5)
	uiNew("UIStroke", { Parent = field, Color = UI.Line, Transparency = 0.88, Thickness = 1 })
	uiNew("TextLabel", {
		Parent = field, Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -34, 1, 0),
		BackgroundTransparency = 1, Text = valueText, TextColor3 = UI.Dim, TextTransparency = 0.16,
		TextSize = 12, Font = Enum.Font.BuilderSans, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 26,
	})
	uiNew("TextLabel", {
		Parent = field, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.fromOffset(14, 29), BackgroundTransparency = 1, Text = "▾",
		TextColor3 = UI.Dim, TextTransparency = 0.25, TextSize = 12, Font = Enum.Font.BuilderSansBold, ZIndex = 26,
	})
	return row
end

local function addActionButton(section, text, callback, disabled)
	local button = uiNew("TextButton", {
		Parent = section, LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 29),
		BackgroundColor3 = disabled and UI.Header or UI.Control,
		BackgroundTransparency = disabled and 0.2 or 0,
		BorderSizePixel = 0, Text = text,
		TextColor3 = disabled and UI.Dim or UI.Text,
		TextTransparency = disabled and 0.18 or 0,
		TextSize = 12, Font = Enum.Font.BuilderSansMedium,
		AutoButtonColor = false, ZIndex = 25,
	})
	uiCorner(button, 5)
	uiNew("UIStroke", { Parent = button, Color = UI.Line, Transparency = disabled and 0.88 or 0.78, Thickness = 1 })
	if not disabled and callback then
		button.MouseButton1Click:Connect(callback)
		button.MouseEnter:Connect(function() button.BackgroundColor3 = UI.ControlHover end)
		button.MouseLeave:Connect(function() button.BackgroundColor3 = UI.Control end)
	end
	return button
end

local function addInfoRow(section, labelText, valueText, copyValue)
	local row = uiNew("Frame", {
		Parent = section, LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, ZIndex = 24,
	})
	uiNew("TextLabel", {
		Parent = row, Size = UDim2.new(0.34, 0, 1, 0), BackgroundTransparency = 1,
		Text = labelText, TextColor3 = UI.Muted, TextSize = 12, Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 25,
	})
	uiNew("TextLabel", {
		Parent = row, Position = UDim2.new(0.34, 0, 0, 0), Size = UDim2.new(0.46, 0, 1, 0),
		BackgroundTransparency = 1, Text = tostring(valueText), TextColor3 = UI.Text,
		TextSize = 12, Font = Enum.Font.BuilderSansMedium, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 25,
	})
	local canCopy = type(setclipboard) == "function"
	local copy = uiNew("TextButton", {
		Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(43, 22), BackgroundColor3 = canCopy and UI.Control or UI.Header,
		BackgroundTransparency = canCopy and 0 or 0.2, BorderSizePixel = 0, Text = "Copy",
		TextColor3 = canCopy and UI.Muted or UI.Dim, TextSize = 11, Font = Enum.Font.BuilderSansMedium,
		AutoButtonColor = false, ZIndex = 26,
	})
	uiCorner(copy, 11)
	if canCopy then copy.MouseButton1Click:Connect(function() pcall(setclipboard, tostring(copyValue)) end) end
	return row
end

local function addColorSwatchRow(section, labelText, colorKey)
	local row = uiNew("Frame", {
		Parent = section, LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, ZIndex = 24,
	})
	uiNew("TextLabel", {
		Parent = row, Size = UDim2.new(1, -34, 1, 0), BackgroundTransparency = 1,
		Text = labelText, TextColor3 = UI.Text, TextSize = 12, Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 25,
	})
	local swatch = uiNew("TextButton", {
		Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(20, 20), BackgroundColor3 = State.Colors[colorKey] or UI.White,
		BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 26,
	})
	uiCorner(swatch, 5)
	uiNew("UIStroke", { Parent = swatch, Color = UI.Line, Transparency = 0.55, Thickness = 1 })
	swatch.MouseButton1Click:Connect(function() openModernColorPicker(colorKey, swatch) end)
	return row, swatch
end

local function addSlider(section, labelText, sliderName, minimumOverride, maximumOverride)
	local config = SliderConfig[sliderName] or {}
	local minimum = minimumOverride or config.Min or 0
	local maximum = maximumOverride or config.Max or 100
	local step = config.Step or (10 ^ -(config.Decimals or 0))
	local row = uiNew("Frame", {
		Parent = section,
		LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		ZIndex = 24,
	})
	local label = uiNew("TextLabel", {
		Parent = row,
		Size = UDim2.new(0.7, 0, 0, 21),
		BackgroundTransparency = 1,
		Text = labelText,
		TextColor3 = UI.Text,
		TextSize = 12,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 25,
	})
	local valueLabel = uiNew("TextLabel", {
		Parent = row,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.3, 0, 0, 21),
		BackgroundTransparency = 1,
		TextColor3 = UI.Muted,
		TextSize = 12,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 25,
	})
	local track = uiNew("TextButton", {
		Parent = row,
		Position = UDim2.fromOffset(0, 25),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = UI.Line,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 25,
	})
	uiCorner(track, 3)
	local fill = uiNew("Frame", {
		Parent = track,
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = UI.White,
		BorderSizePixel = 0,
		ZIndex = 26,
	})
	uiCorner(fill, 3)
	local dot = uiNew("Frame", {
		Parent = track,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(9, 9),
		BackgroundColor3 = UI.White,
		BorderSizePixel = 0,
		ZIndex = 27,
	})
	uiCorner(dot, 5)
	local function sync()
		local value = tonumber(State.Sliders[sliderName]) or minimum
		local alpha = math.clamp((value - minimum) / math.max(maximum - minimum, 0.001), 0, 1)
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		dot.Position = UDim2.new(alpha, 0, 0.5, 0)
		valueLabel.Text = formatValue(sliderName, value)
	end
	local function setFromX(x)
		if track.AbsoluteSize.X <= 0 then return end
		local alpha = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		local raw = minimum + ((maximum - minimum) * alpha)
		local value = math.floor((raw / step) + 0.5) * step
		State.Sliders[sliderName] = math.clamp(value, minimum, maximum)
		sync()
		if sliderName == "ESPFontSize" and type(applySelectedEspFont) == "function" then
			applySelectedEspFont()
		elseif string.sub(sliderName, 1, 5) == "World"
			and type(_G.PrivateUI_ApplyWorldLighting) == "function"
		then
			_G.PrivateUI_ApplyWorldLighting()
		elseif sliderName == "CamFOV" and State.Toggles.CamFOV and workspace.CurrentCamera then
			workspace.CurrentCamera.FieldOfView = State.Sliders.CamFOV
		elseif sliderName == "RobloxFPS" and State.Toggles.SetRobloxFPS and type(setfpscap) == "function" then
			pcall(setfpscap, State.Sliders.RobloxFPS)
		elseif sliderName == "UITextSize" and type(_G.PrivateUI_ApplyTextSize) == "function" then
			_G.PrivateUI_ApplyTextSize(State.Sliders.UITextSize)
		end
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			activeSlider = { Set = setFromX }
			setFromX(input.Position.X)
		end
	end)
	sync()
	return row
end

local activeModernDropdown = nil
closeModernDropdown = function()
		if activeModernDropdown then
			if activeModernDropdown.Arrow then activeModernDropdown.Arrow.Text = "▾" end
			if activeModernDropdown.Follow then activeModernDropdown.Follow:Disconnect() end
			if activeModernDropdown.Popup then activeModernDropdown.Popup:Destroy() end
			activeModernDropdown = nil
	end
end

local function addDropdown(section, labelText, getValue, options, setValue)
	local row = uiNew("Frame", {
		Parent = section,
		LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundTransparency = 1,
		ZIndex = 24,
	})
	uiNew("TextLabel", {
		Parent = row,
		Size = UDim2.new(1, 0, 0, 19),
		BackgroundTransparency = 1,
		Text = labelText,
		TextColor3 = UI.Muted,
		TextSize = 12,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 25,
	})
	local field = uiNew("TextButton", {
		Parent = row,
		Position = UDim2.fromOffset(0, 22),
		Size = UDim2.new(1, 0, 0, 29),
		BackgroundColor3 = UI.Control,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 25,
	})
	uiCorner(field, 5)
	uiNew("UIStroke", {
		Parent = field,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = UI.Line,
		Transparency = 0.78,
		Thickness = 1,
	})
	local valueLabel = uiNew("TextLabel", {
		Parent = field,
		Position = UDim2.fromOffset(9, 0),
		Size = UDim2.new(1, -34, 1, 0),
		BackgroundTransparency = 1,
		Text = tostring(getValue()),
		TextColor3 = UI.Text,
		TextSize = 13,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 26,
	})
	local arrowLabel = uiNew("TextLabel", {
		Parent = field,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.fromOffset(14, 29),
		BackgroundTransparency = 1,
		Text = "▾",
		TextColor3 = UI.Muted,
		TextSize = 12,
		Font = Enum.Font.BuilderSansBold,
		ZIndex = 26,
	})
	field.MouseButton1Click:Connect(function()
		if activeModernDropdown then closeModernDropdown() return end
		arrowLabel.Text = "▴"
		local menuHeight = (#options * 31) + 8
		local relativeX = (field.AbsolutePosition.X - ModernShell.AbsolutePosition.X) / ModernScale.Scale
		local relativeY = (field.AbsolutePosition.Y - ModernShell.AbsolutePosition.Y + field.AbsoluteSize.Y + 3) / ModernScale.Scale
		local popup = uiNew("Frame", {
			Parent = ModernShell,
			Position = UDim2.fromOffset(relativeX, relativeY),
			Size = UDim2.fromOffset(field.AbsoluteSize.X / ModernScale.Scale, 0),
			BackgroundColor3 = UI.Header,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 20050,
		})
		uiCorner(popup, 4)
		uiNew("UIStroke", {
			Parent = popup,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = UI.Line,
			Transparency = 0.48,
			Thickness = 1,
		})
		local followConnection = field:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
			if not popup.Parent then return end
			local x = (field.AbsolutePosition.X - ModernShell.AbsolutePosition.X) / ModernScale.Scale
			local y = (field.AbsolutePosition.Y - ModernShell.AbsolutePosition.Y + field.AbsoluteSize.Y + 3) / ModernScale.Scale
			popup.Position = UDim2.fromOffset(x, y)
		end)
		activeModernDropdown = { Popup = popup, Arrow = arrowLabel, Follow = followConnection }
		for index, option in ipairs(options) do
			local optionValue = option.Value or option
			local optionText = tostring(option.Label or option)
			local disabled = type(option) == "table" and option.Disabled == true
			local selected = optionValue == getValue() or optionText == tostring(getValue())
			local item = uiNew("TextButton", {
				Parent = popup,
				Position = UDim2.fromOffset(4, 4 + ((index - 1) * 31)),
				Size = UDim2.new(1, -8, 0, 30),
				BackgroundColor3 = UI.Tab,
				BackgroundTransparency = selected and 0.12 or 1,
				BorderSizePixel = 0,
				Text = "   " .. optionText,
				TextColor3 = disabled and UI.Dim or UI.Text,
				TextSize = 12,
				Font = Enum.Font.BuilderSansMedium,
				TextXAlignment = Enum.TextXAlignment.Left,
				AutoButtonColor = false,
				ZIndex = 20051,
			})
			uiCorner(item, 3)
			local accent = uiNew("Frame", {
				Parent = item,
				Position = UDim2.fromOffset(3, 5),
				Size = UDim2.fromOffset(3, 20),
				BackgroundColor3 = UI.Text,
				BackgroundTransparency = selected and 0.08 or 1,
				BorderSizePixel = 0,
				ZIndex = 20052,
			})
			uiCorner(accent, 2)
			item.MouseEnter:Connect(function()
				if not selected and not disabled then item.BackgroundTransparency = 0.55 end
			end)
			item.MouseLeave:Connect(function()
				item.BackgroundTransparency = selected and 0.12 or 1
			end)
			item.MouseButton1Click:Connect(function()
				if disabled then return end
				setValue(optionValue)
				valueLabel.Text = tostring(option.Label or getValue())
				closeModernDropdown()
			end)
		end
		TweenService:Create(field, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { BackgroundColor3 = UI.ControlHover }):Play()
		TweenService:Create(popup, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(field.AbsoluteSize.X / ModernScale.Scale, menuHeight),
		}):Play()
		task.delay(0.14, function()
			if popup.Parent then field.BackgroundColor3 = UI.Control end
		end)
	end)
	return row
end

-- Combat
local CombatAim, CombatAimViews = createTabbedSection(
	modernPages.Combat.Left,
	{ "Aimbot", "Prediction", "Smoothness", "FOV" }
)
local CombatAimbot = CombatAimViews[1]
addToggleWithKeybind(CombatAimbot, "Enabled", "AimbotEnabled", "CamLockToggle")
addToggle(CombatAimbot, "Team Check", "TeamCheck")
addToggle(CombatAimbot, "Visible Check", "WallCheck")
addToggle(CombatAimbot, "Health Check", "HealthCheck")
addToggle(CombatAimbot, "Sticky Aim", "StickyAim")
addSlider(CombatAimbot, "Distance", "AimDistance")
addSlider(CombatAimbot, "Sensitivity", "AimSensitivity")
addDropdown(CombatAimbot, "Hit Part", function()
	if State.AimPart == "HumanoidRootPart" then return "Humanoid Root" end
	return State.AimPart or "Head"
end, {
	{ Label = "Head", Value = "Head" },
	{ Label = "Humanoid Root", Value = "HumanoidRootPart" },
	{ Label = "Random", Value = "Random" },
}, function(value) State.AimPart = value end)
addDropdown(CombatAimbot, "Aim Type", function()
	return State.AimType or "Camera"
end, { "Camera" }, function(value) State.AimType = value end)

local CombatPrediction = CombatAimViews[2]
local simplePredictionRow
local predictionXRow
local predictionYRow
local function syncPredictionRows()
	local complex = State.PredictionMode == "Complex"
	if simplePredictionRow then
		simplePredictionRow.Visible = not complex
		simplePredictionRow.Size = UDim2.new(1, 0, 0, complex and 0 or 40)
	end
	if predictionXRow then
		predictionXRow.Visible = complex
		predictionXRow.Size = UDim2.new(1, 0, 0, complex and 40 or 0)
	end
	if predictionYRow then
		predictionYRow.Visible = complex
		predictionYRow.Size = UDim2.new(1, 0, 0, complex and 40 or 0)
	end
end
addDropdown(CombatPrediction, "Mode", function()
	return State.PredictionMode or "Simple"
end, { "Simple", "Complex" }, function(value)
	State.PredictionMode = value
	syncPredictionRows()
end)
simplePredictionRow = addSlider(CombatPrediction, "Prediction", "Prediction")
predictionXRow = addSlider(CombatPrediction, "Prediction X", "PredictionX")
predictionYRow = addSlider(CombatPrediction, "Prediction Y", "PredictionY")
syncPredictionRows()

local CombatSmoothness = CombatAimViews[3]
addToggle(CombatSmoothness, "Enabled", "SmoothnessEnabled")
addSlider(CombatSmoothness, "Smoothness", "Smoothness")

local CombatFOV = CombatAimViews[4]
addToggle(CombatFOV, "Enabled", "FOVCircle", "FOV")
addSlider(CombatFOV, "Size", "FOVRadius")
addSlider(CombatFOV, "Thickness", "FOVThickness")
addToggle(CombatFOV, "Outline", "FOVOutline")
addToggle(CombatFOV, "Filled", "FOVFilled")
addToggle(CombatFOV, "Rainbow", "FOVRainbow")

-- Visuals
local VisualESP, VisualESPViews = createTabbedSection(
	modernPages.Visuals.Left,
	{ "ESP", "Crosshair", "Misc", "Flags" },
	{ [2] = 390 }
)
local VisualESPMain = VisualESPViews[1]
addToggle(VisualESPMain, "Enabled", "ESPMaster", "Text")
addToggle(VisualESPMain, "Team Check", "TeamCheck")
addToggle(VisualESPMain, "Visible Check", "WallCheck")
addToggle(VisualESPMain, "Team Based Color", "TeamBasedColor", "Team")
addToggle(VisualESPMain, "Text Gradient", "TextGradient", "Text")
addToggle(VisualESPMain, "Text Background", "TextBackground")
addToggle(VisualESPMain, "Outline", "TextOutline", "Text")
addToggle(VisualESPMain, "Glow", "Glow")
addToggle(VisualESPMain, "Self ESP", "SelfESP")
addDropdown(VisualESPMain, "Sizing Type", function()
	return State.ESPSizeType or "Bounding"
end, { "Bounding", "Fixed", "Dynamic" }, function(value) State.ESPSizeType = value end)
addSlider(VisualESPMain, "Render Distance", "RenderDistance")
addDropdown(VisualESPMain, "Update Rate", function()
	return State.EspUpdateRate or "Med"
end, { "Slow", "Med", "Fast" }, function(value) State.EspUpdateRate = value end)
addToggle(VisualESPMain, "Friend ESP", "FriendESP")

local VisualCrosshair = VisualESPViews[2]
local function compactCrosshairRow(row, height)
	row.Size = UDim2.new(1, 0, 0, height)
	return row
end
local function compactCrosshairSlider(row)
	compactCrosshairRow(row, 39)
	for _, child in ipairs(row:GetChildren()) do
		if child:IsA("TextButton") then
			child.Position = UDim2.fromOffset(0, 25)
			break
		end
	end
	return row
end
compactCrosshairRow(addToggle(VisualCrosshair, "Enable", "CrosshairEnabled", "Crosshair"), 25)
compactCrosshairRow(addDropdown(VisualCrosshair, "Style", function()
	return State.CrosshairStyle or "Spin"
end, { "Spin", "Static" }, function(value)
	State.CrosshairStyle = value
end), 52)
compactCrosshairSlider(addSlider(VisualCrosshair, "Rotation Speed", "CrosshairRotationSpeed"))
compactCrosshairRow(addToggle(VisualCrosshair, "Follow Target", "CrosshairFollowTarget"), 25)
compactCrosshairSlider(addSlider(VisualCrosshair, "Length", "CrosshairLength"))
compactCrosshairSlider(addSlider(VisualCrosshair, "Gap", "CrosshairGap"))
compactCrosshairSlider(addSlider(VisualCrosshair, "Thickness", "CrosshairThickness"))
compactCrosshairSlider(addSlider(VisualCrosshair, "Segments", "CrosshairSegments"))
compactCrosshairRow(addToggle(VisualCrosshair, "Outline", "CrosshairOutline"), 25)
compactCrosshairSlider(addSlider(VisualCrosshair, "Outline Thickness", "CrosshairOutlineThickness"))
compactCrosshairRow(addToggle(VisualCrosshair, "Center Dot", "CrosshairCenterDot"), 25)
compactCrosshairSlider(addSlider(VisualCrosshair, "Dot Radius", "CrosshairDotRadius"))

local VisualMisc = VisualESPViews[3]
compactCrosshairRow(addToggle(VisualMisc, "Snaplines - Beta", "Snaplines", "Tracer"), 25)
compactCrosshairRow(addToggle(VisualMisc, "Target Hud - Beta", "ShowTarget"), 25)
compactCrosshairRow(addToggle(VisualMisc, "Follow Target - Beta", "CrosshairFollowTarget"), 25)
compactCrosshairRow(addDropdown(VisualMisc, "Font", function()
	return State.ESPFont or "Tahoma"
end, {
	"ProggyClean",
	"Sentinel",
	"Noto Sans",
	"Minecraft",
	"Tahoma",
	"Pixel",
	"Jetbrains",
	"Proxima Soft Bold",
}, function(value)
	State.ESPFont = value
	if type(applySelectedEspFont) == "function" then applySelectedEspFont() end
end), 52)
compactCrosshairSlider(addSlider(VisualMisc, "Font Size", "ESPFontSize"))

local VisualFlags = VisualESPViews[4]
compactCrosshairRow(addToggle(VisualFlags, "Display Team", "DisplayTeam"), 25)
compactCrosshairRow(addToggle(VisualFlags, "Damage Reticles", "DamageReticles"), 25)

local VisualBox = createSection(modernPages.Visuals.Left, "Box")
addToggle(VisualBox, "Enabled", "BoxESP", "Box")
addToggle(VisualBox, "Filled", "FilledBox")
addDropdown(VisualBox, "Box Type", function()
	return State.BoxType or "2D"
end, { "2D", "Cube", "Corners" }, function(value)
	State.BoxType = value
	if type(_G.PrivateUI_ApplyBoxMode) == "function" then _G.PrivateUI_ApplyBoxMode() end
end)

local VisualName = createSection(modernPages.Visuals.Left, "Name")
addToggle(VisualName, "Enabled", "NameESP", "Text")
addDropdown(VisualName, "Type", function()
	return State.NameType or "Display Name"
end, { "Display Name", "Username" }, function(value) State.NameType = value end)

local VisualIndicators, VisualIndicatorViews = createTabbedSection(modernPages.Visuals.Right, { "Indicators", "OOF Arrow", "Radar" })
local VisualIndicatorMain = VisualIndicatorViews[1]
addToggle(VisualIndicatorMain, "Distance", "Distance", "Text")
addToggle(VisualIndicatorMain, "Equipped Item", "EquippedItem", "Text")
addToggle(VisualIndicatorMain, "Skeleton", "Skeleton", "Text")
addToggle(VisualIndicatorMain, "Head Dot", "HeadDot", "Text")
addToggle(VisualIndicatorMain, "Head Dot Glow", "HeadDotGlow")
addToggle(VisualIndicatorMain, "Profile Picture", "ProfilePicture")

local VisualOOFArrow = VisualIndicatorViews[2]
compactCrosshairRow(addToggle(VisualOOFArrow, "Enabled", "OOFArrow", "OOFArrow"), 25)
compactCrosshairSlider(addSlider(VisualOOFArrow, "Radius", "OOFRadius"))
compactCrosshairSlider(addSlider(VisualOOFArrow, "Arrow Size", "OOFArrowSize"))

local VisualRadar = VisualIndicatorViews[3]
compactCrosshairRow(addToggle(VisualRadar, "Enabled", "Radar"), 25)
compactCrosshairRow(addDropdown(VisualRadar, "Type", function()
	return State.RadarType or "2D"
end, {
	"2D",
	{ Label = "3D (Coming Soon)", Value = "3D", Disabled = true },
}, function(value)
	State.RadarType = value
end), 52)

local VisualHealth = createSection(modernPages.Visuals.Right, "Health")
addToggle(VisualHealth, "Health Bar", "HealthBars", "Health")
addToggle(VisualHealth, "Health Based", "HealthBased")
addToggle(VisualHealth, "Health Text", "HealthText")
addDropdown(VisualHealth, "Text Pos", function()
	return State.HealthTextPos or "Above Name"
end, { "Above Name", "Below Name", "Below Feet" }, function(value) State.HealthTextPos = value end)

local VisualChams = createSection(modernPages.Visuals.Right, "Chams")
addDropdown(VisualChams, "Mode", function()
	return State.ChamsMode or "Default"
end, { "Default", "Flat", "Outline", "Rainbow" }, function(value) State.ChamsMode = value end)
addToggle(VisualChams, "Enabled", "Outlines", "Chams")
addToggle(VisualChams, "Filled", "ChamsFilled")
addDropdown(VisualChams, "Rendering Type", function()
	return State.ChamsRendering or "Static"
end, { "Static", "Dynamic", "Always On Top" }, function(value) State.ChamsRendering = value end)

local VisualTracer = createSection(modernPages.Visuals.Right, "Tracer")
addToggle(VisualTracer, "Enabled", "Tracers", "Tracer")
addDropdown(VisualTracer, "Origin", function()
	return State.TracerOrigin or "Bottom"
end, { "Top", "Bottom", "Mouse", "Center" }, function(value) State.TracerOrigin = value end)

local VisualTarget = createSection(modernPages.Visuals.Right, "Target — Beta")
addToggleWithKeybind(VisualTarget, "Priority", "Priority", "PriorityKey")
addToggle(VisualTarget, "Priority list", "PriorityList")

-- World
local WorldCamera, WorldCameraViews = createTabbedSection(modernPages.World.Left, { "Camera", "Freecam" })
local WorldCameraMain = WorldCameraViews[1]
addToggle(WorldCameraMain, "Camera Field Of View", "CamFOV")
addSlider(WorldCameraMain, "Amount", "CamFOV")
local WorldFreecam = WorldCameraViews[2]
addToggleWithKeybind(WorldFreecam, "Enabled", "FreeCam", "FreeCamToggle")
addSlider(WorldFreecam, "Speed", "FreeCamSpeed")

do
	local WaypointSection = createSection(modernPages.World.Left, "Waypoint")
	local waypointStore = {}
	local waypointMarkers = {}
	local awaitingWaypoint = nil
	local nameRow = uiNew("Frame", {
		Parent = WaypointSection,
		LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 53),
		BackgroundTransparency = 1,
		ZIndex = 24,
	})
	uiNew("TextLabel", {
		Parent = nameRow,
		Size = UDim2.new(1, 0, 0, 19),
		BackgroundTransparency = 1,
		Text = "Name",
		TextColor3 = UI.Muted,
		TextSize = 12,
		Font = Enum.Font.BuilderSans,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 25,
	})
	local waypointName = uiNew("TextBox", {
		Parent = nameRow,
		Position = UDim2.fromOffset(0, 23),
		Size = UDim2.new(1, 0, 0, 29),
		BackgroundColor3 = UI.Control,
		BorderSizePixel = 0,
		Text = "",
		PlaceholderText = "Waypoint name",
		PlaceholderColor3 = UI.Dim,
		TextColor3 = UI.Text,
		TextSize = 12,
		Font = Enum.Font.BuilderSans,
		ClearTextOnFocus = false,
		ZIndex = 25,
	})
	uiCorner(waypointName, 5)
	uiNew("UIStroke", {
		Parent = waypointName,
		Color = UI.Line,
		Transparency = 0.78,
		Thickness = 1,
	})
	local status = uiNew("TextLabel", {
		Parent = WaypointSection,
		LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 19),
		BackgroundTransparency = 1,
		Text = "No saved waypoints",
		TextColor3 = UI.Dim,
		TextSize = 11,
		Font = Enum.Font.BuilderSansMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 25,
	})
	local function selectedName()
		local name = waypointName.Text:gsub("^%s+", ""):gsub("%s+$", "")
		return name ~= "" and name or nil
	end
	local function waypointRoot()
		local character = LocalPlayer.Character
		return character and character:FindFirstChild("HumanoidRootPart")
	end
	local function clearMarkers()
		for _, marker in pairs(waypointMarkers) do marker:Destroy() end
		table.clear(waypointMarkers)
	end
	local function refreshMarkers()
		clearMarkers()
		if not State.Toggles.VisualizeWaypoint then return end
		for name, entry in pairs(waypointStore) do
			local marker = Instance.new("Part")
			marker.Name = "PrivateUI_Waypoint_" .. name
			marker.Anchored = true
			marker.CanCollide = false
			marker.CanTouch = false
			marker.CanQuery = false
			marker.Shape = Enum.PartType.Ball
			marker.Material = Enum.Material.Neon
			marker.Color = Color3.fromRGB(224, 170, 55)
			marker.Transparency = 0.28
			marker.Size = Vector3.new(0.7, 0.7, 0.7)
			marker.CFrame = entry.CFrame
			marker.Parent = workspace
			local label = Instance.new("BillboardGui")
			label.Size = UDim2.fromOffset(120, 24)
			label.StudsOffset = Vector3.new(0, 1.2, 0)
			label.AlwaysOnTop = true
			label.Parent = marker
			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.Text = name
			text.TextColor3 = Color3.fromRGB(238, 205, 125)
			text.TextStrokeTransparency = 0.25
			text.TextSize = 12
			text.Font = Enum.Font.BuilderSansBold
			text.Parent = label
			waypointMarkers[name] = marker
		end
	end
	_G.PrivateUI_VisualizeWaypoint_Toggle = function(on)
		State.Toggles.VisualizeWaypoint = on == true
		refreshMarkers()
	end

	local function makeWaypointButton(parent, text, callback)
		local button = uiNew("TextButton", {
			Parent = parent,
			Size = UDim2.new(1, 0, 0, 27),
			BackgroundColor3 = UI.Control,
			BorderSizePixel = 0,
			Text = text,
			TextColor3 = UI.Text,
			TextSize = 12,
			Font = Enum.Font.BuilderSansMedium,
			AutoButtonColor = false,
			ZIndex = 25,
		})
		uiCorner(button, 5)
		uiNew("UIStroke", { Parent = button, Color = UI.Line, Transparency = 0.82, Thickness = 1 })
		button.MouseButton1Click:Connect(callback)
		button.MouseEnter:Connect(function() button.BackgroundColor3 = UI.Tab end)
		button.MouseLeave:Connect(function() button.BackgroundColor3 = UI.Control end)
		return button
	end

	local createButton = makeWaypointButton(WaypointSection, "Create", function()
		local name, root = selectedName(), waypointRoot()
		if not name or not root then status.Text = "Enter a name first"; return end
		if not waypointStore[name] then
			local count = 0
			for _ in pairs(waypointStore) do count += 1 end
			if count >= 10 then
				status.Text = "Maximum of 10 waypoints"
				status.TextColor3 = Color3.fromRGB(235, 90, 90)
				return
			end
		end
		local oldKey = waypointStore[name] and waypointStore[name].Key or nil
		waypointStore[name] = { CFrame = root.CFrame, Key = oldKey }
		status.Text = "Saved: " .. name
		status.TextColor3 = Color3.fromRGB(105, 214, 150)
		refreshMarkers()
		if _G.PrivateUI_RefreshWaypointList then _G.PrivateUI_RefreshWaypointList() end
	end)
	createButton.LayoutOrder = status.LayoutOrder
	status.LayoutOrder = nextControlOrder()

	local list = uiNew("Frame", {
		Parent = WaypointSection,
		LayoutOrder = nextControlOrder(),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = UI.Header,
		BackgroundTransparency = 0.22,
		BorderSizePixel = 0,
		ZIndex = 24,
	})
	uiCorner(list, 6)
	uiNew("UIStroke", { Parent = list, Color = UI.Line, Transparency = 0.82, Thickness = 1 })
	uiNew("UIPadding", {
		Parent = list,
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
	})
	local listLayout = uiNew("UIListLayout", {
		Parent = list,
		Padding = UDim.new(0, 3),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	local function refreshWaypointList()
		for _, child in ipairs(list:GetChildren()) do
			if child ~= listLayout and not child:IsA("UIPadding") and not child:IsA("UIStroke") and not child:IsA("UICorner") then
				child:Destroy()
			end
		end
		local names = {}
		for name in pairs(waypointStore) do table.insert(names, name) end
		table.sort(names)
		status.Text = #names == 0 and "No saved waypoints" or (tostring(#names) .. " / 10 saved")
		status.TextColor3 = #names == 0 and UI.Dim or UI.Muted
		for index, name in ipairs(names) do
			local entry = waypointStore[name]
			local row = uiNew("TextButton", {
				Parent = list,
				LayoutOrder = index,
				Size = UDim2.new(1, 0, 0, 28),
				BackgroundColor3 = UI.Control,
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 25,
			})
			uiCorner(row, 5)
			uiNew("TextLabel", {
				Parent = row,
				Position = UDim2.fromOffset(8, 0),
				Size = UDim2.new(1, -116, 1, 0),
				BackgroundTransparency = 1,
				Text = name,
				TextColor3 = UI.Text,
				TextSize = 11,
				Font = Enum.Font.BuilderSansMedium,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 26,
			})
			local clearKey = uiNew("TextButton", {
				Parent = row,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -70, 0.5, 0),
				Size = UDim2.fromOffset(18, 22),
				BackgroundTransparency = 1,
				Text = "×",
				TextColor3 = UI.Muted,
				TextSize = 14,
				Font = Enum.Font.BuilderSansBold,
				ZIndex = 27,
			})
			local keyButton = uiNew("TextButton", {
				Parent = row,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -25, 0.5, 0),
				Size = UDim2.fromOffset(42, 22),
				BackgroundColor3 = UI.Tab,
				BorderSizePixel = 0,
				Text = entry.Key or "...",
				TextColor3 = UI.Text,
				TextSize = 10,
				Font = Enum.Font.BuilderSansMedium,
				AutoButtonColor = false,
				ZIndex = 27,
			})
			uiCorner(keyButton, 4)
			local remove = uiNew("TextButton", {
				Parent = row,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -1, 0.5, 0),
				Size = UDim2.fromOffset(18, 22),
				BackgroundTransparency = 1,
				Text = "×",
				TextColor3 = Color3.fromRGB(235, 92, 92),
				TextSize = 14,
				Font = Enum.Font.BuilderSansBold,
				ZIndex = 27,
			})
			row.MouseButton1Click:Connect(function() waypointName.Text = name end)
			clearKey.MouseButton1Click:Connect(function()
				entry.Key = nil
				keyButton.Text = "..."
			end)
			keyButton.MouseButton1Click:Connect(function()
				awaitingWaypoint = { Entry = entry, Button = keyButton }
				keyButton.Text = "KEY"
			end)
			remove.MouseButton1Click:Connect(function()
				waypointStore[name] = nil
				if waypointName.Text == name then waypointName.Text = "" end
				refreshMarkers()
				refreshWaypointList()
			end)
		end
	end
	_G.PrivateUI_RefreshWaypointList = refreshWaypointList
	refreshWaypointList()

	local gotoButton = makeWaypointButton(WaypointSection, "Goto", function()
		local name, root = selectedName(), waypointRoot()
		local entry = name and waypointStore[name]
		if root and entry then root.CFrame = entry.CFrame else status.Text = "Waypoint not found" end
	end)
	gotoButton.LayoutOrder = nextControlOrder()
	local tweenButton = makeWaypointButton(WaypointSection, "Tween Goto", function()
		local name, root = selectedName(), waypointRoot()
		local entry = name and waypointStore[name]
		local destination = entry and entry.CFrame
		if not root or not destination then status.Text = "Waypoint not found"; return end
		local speed = math.max(State.Sliders.WaypointTweenSpeed or 200, 1)
		local duration = (root.Position - destination.Position).Magnitude / speed
		TweenService:Create(root, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = destination }):Play()
	end)
	tweenButton.LayoutOrder = nextControlOrder()
	addSlider(WaypointSection, "Tween Speed", "WaypointTweenSpeed")
	addToggle(WaypointSection, "Visualize Waypoint", "VisualizeWaypoint")

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if awaitingWaypoint then
			if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
				awaitingWaypoint.Entry.Key = input.KeyCode.Name
				awaitingWaypoint.Button.Text = input.KeyCode.Name
				awaitingWaypoint = nil
			end
			return
		end
		if gameProcessed or UserInputService:GetFocusedTextBox() then return end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		for _, entry in pairs(waypointStore) do
			if entry.Key == input.KeyCode.Name then
				local root = waypointRoot()
				if root then root.CFrame = entry.CFrame end
				break
			end
		end
	end)
end

local WorldLighting = createSection(modernPages.World.Right, "World Lighting")
addToggle(WorldLighting, "Ambience", "WorldAmbienceEnabled", "Ambience")
addToggle(WorldLighting, "Glow", "WorldGlow")
addSlider(WorldLighting, "Exposure Compensation", "WorldExposure")
addSlider(WorldLighting, "Brightness", "WorldBrightness")
addSlider(WorldLighting, "Set Day / Time", "WorldClockTime")
addSlider(WorldLighting, "Time Ticking Speed", "WorldTimeSpeed")

local WorldEnvironment = createSection(modernPages.World.Right, "Environment")
addToggle(WorldEnvironment, "No Fog", "NoFog")
addToggle(WorldEnvironment, "No Blur", "NoBlur")
addToggle(WorldEnvironment, "Disable Shadows", "DisableShadows")
addToggle(WorldEnvironment, "Low GFX", "LowGFX")
addToggle(WorldEnvironment, "Disable Screen Effects", "DisableScreenEffects")
addToggle(WorldEnvironment, "Full Bright", "FullBright")
addSlider(WorldEnvironment, "Blur Smoothness", "WorldBlur")
addSlider(WorldEnvironment, "Ambience", "WorldAmbience")
addSlider(WorldEnvironment, "Sun Angular Size", "SunAngularSize")
addSlider(WorldEnvironment, "Moon Angular Size", "MoonAngularSize")

-- Character
local CharacterHitbox = createSection(modernPages.Character.Left, "Hitbox Extender")
addToggleWithKeybind(CharacterHitbox, "Enabled", "HitboxExtender", "HitboxKey", nil, Color3.fromRGB(255, 82, 88))
addToggle(CharacterHitbox, "Visualize Hitbox", "VisualizeHitbox")
addToggle(CharacterHitbox, "Team Check", "HitboxTeamCheck")
addToggle(CharacterHitbox, "Health Check", "HitboxHealthCheck")
addSlider(CharacterHitbox, "Hitbox Size", "HitboxSize")
addDropdown(CharacterHitbox, "Type", function()
	return State.HitboxType or "Old"
end, { "Old", "Root" }, function(value)
	State.HitboxType = value
end)

local CharacterHover = createSection(modernPages.Character.Left, "Target Hovering")
addToggleWithKeybind(CharacterHover, "Enabled", "TargetHovering", "HoverKey")
addToggle(CharacterHover, "Display Circle", "HoverCircle", "Hover")
addDropdown(CharacterHover, "Target Method", function()
	return State.HoverMethod or "Closest To Mouse"
end, { "Closest To Mouse", "Locked Target" }, function(value)
	State.HoverMethod = value
end)
addSlider(CharacterHover, "Radius", "HoverRadius")
addSlider(CharacterHover, "Speed", "HoverSpeed")

local PlayerMovement = createSection(modernPages.Character.Right, "Movement")
addToggle(PlayerMovement, "Anti-Fling", "AntiFling")
addToggleWithKeybind(PlayerMovement, "No-Clip", "Noclip", "NoclipKey")
addToggle(PlayerMovement, "Infinite Jump", "InfiniteJump")
addToggleWithKeybind(PlayerMovement, "Click TP", "ClickTP", "ClickTPKey")
addToggleWithKeybind(PlayerMovement, "Tween Click TP", "TweenClickTP", "TweenClickTPToggle")
addSlider(PlayerMovement, "Tween speed", "TweenTPSpeed")
addToggleWithKeybind(PlayerMovement, "Flight", "Fly", "FlyToggle")
addDropdown(PlayerMovement, "Fly Method", function()
	return State.FlyMethod or "Velocity"
end, { "Velocity", "TweenFly" }, function(value)
	local wasFlying = State.Toggles.Fly == true
	if wasFlying and type(_G.PrivateUI_Fly_Stop) == "function" then
		_G.PrivateUI_Fly_Stop()
	end
	State.FlyMethod = value
	if wasFlying and type(_G.PrivateUI_Fly_Start) == "function" then
		_G.PrivateUI_Fly_Start()
	end
end)
addSlider(PlayerMovement, "Fly Amount", "FlySpeed", 1, 50)
addToggle(PlayerMovement, "Jump", "JumpBoost", nil, Color3.fromRGB(231, 193, 55))
addSlider(PlayerMovement, "Jump Power", "JumpPower")
addToggle(PlayerMovement, "Float", "Float", nil, Color3.fromRGB(231, 193, 55))
addSlider(PlayerMovement, "Height", "FloatHeight")
addToggle(PlayerMovement, "Max Zoom", "Maxzoom")

local CharacterTimer = createSection(modernPages.Character.Right, "Timer Manipulation")
addToggleWithKeybind(CharacterTimer, "Enabled", "TimerManipulation", "TimerKey")
addDropdown(CharacterTimer, "Method", function()
	return State.TimerMethod or "Steps"
end, { "Steps" }, function(value)
	State.TimerMethod = value
end)
addSlider(CharacterTimer, "Multiply", "TimerMultiply")

-- Options
local presetPalettes = {
	Cappuccino = {
		Shell = Color3.fromRGB(31, 28, 31), Header = Color3.fromRGB(25, 22, 25),
		Panel = Color3.fromRGB(42, 37, 41), Control = Color3.fromRGB(58, 50, 55),
		ControlHover = Color3.fromRGB(68, 58, 63), Tab = Color3.fromRGB(52, 45, 50),
		Line = Color3.fromRGB(83, 72, 77), Text = Color3.fromRGB(218, 207, 207),
		Muted = Color3.fromRGB(164, 148, 151), Dim = Color3.fromRGB(111, 98, 103),
		White = Color3.fromRGB(245, 239, 236), Accent = Color3.fromRGB(255, 255, 255),
	},
	Matcha = {
		Shell = Color3.fromRGB(25, 31, 28), Header = Color3.fromRGB(20, 25, 23),
		Panel = Color3.fromRGB(33, 43, 38), Control = Color3.fromRGB(45, 59, 52),
		ControlHover = Color3.fromRGB(53, 70, 61), Tab = Color3.fromRGB(40, 53, 47),
		Line = Color3.fromRGB(65, 84, 74), Text = Color3.fromRGB(204, 218, 208),
		Muted = Color3.fromRGB(143, 163, 150), Dim = Color3.fromRGB(89, 108, 96),
		White = Color3.fromRGB(237, 245, 239), Accent = Color3.fromRGB(135, 181, 121),
	},
	Rose = {
		Shell = Color3.fromRGB(32, 26, 31), Header = Color3.fromRGB(26, 21, 25),
		Panel = Color3.fromRGB(44, 34, 42), Control = Color3.fromRGB(61, 46, 57),
		ControlHover = Color3.fromRGB(72, 53, 67), Tab = Color3.fromRGB(55, 41, 52),
		Line = Color3.fromRGB(88, 66, 82), Text = Color3.fromRGB(222, 204, 216),
		Muted = Color3.fromRGB(169, 143, 160), Dim = Color3.fromRGB(113, 91, 106),
		White = Color3.fromRGB(247, 238, 244), Accent = Color3.fromRGB(210, 132, 151),
	},
	Ocean = {
		Shell = Color3.fromRGB(24, 29, 36), Header = Color3.fromRGB(19, 24, 30),
		Panel = Color3.fromRGB(31, 40, 51), Control = Color3.fromRGB(42, 55, 70),
		ControlHover = Color3.fromRGB(49, 65, 82), Tab = Color3.fromRGB(38, 50, 64),
		Line = Color3.fromRGB(61, 79, 99), Text = Color3.fromRGB(201, 214, 230),
		Muted = Color3.fromRGB(137, 157, 181), Dim = Color3.fromRGB(84, 103, 125),
		White = Color3.fromRGB(237, 243, 250), Accent = Color3.fromRGB(105, 163, 208),
	},
	Lavender = {
		Shell = Color3.fromRGB(29, 27, 38), Header = Color3.fromRGB(23, 21, 31),
		Panel = Color3.fromRGB(39, 36, 53), Control = Color3.fromRGB(53, 49, 72),
		ControlHover = Color3.fromRGB(63, 58, 84), Tab = Color3.fromRGB(48, 44, 66),
		Line = Color3.fromRGB(76, 70, 101), Text = Color3.fromRGB(215, 207, 232),
		Muted = Color3.fromRGB(158, 146, 184), Dim = Color3.fromRGB(102, 92, 128),
		White = Color3.fromRGB(244, 240, 250), Accent = Color3.fromRGB(161, 137, 211),
	},
	Ember = {
		Shell = Color3.fromRGB(34, 27, 25), Header = Color3.fromRGB(27, 21, 20),
		Panel = Color3.fromRGB(47, 36, 33), Control = Color3.fromRGB(65, 48, 43),
		ControlHover = Color3.fromRGB(77, 56, 49), Tab = Color3.fromRGB(59, 43, 39),
		Line = Color3.fromRGB(94, 69, 60), Text = Color3.fromRGB(226, 209, 200),
		Muted = Color3.fromRGB(174, 146, 133), Dim = Color3.fromRGB(119, 92, 82),
		White = Color3.fromRGB(249, 241, 236), Accent = Color3.fromRGB(222, 126, 83),
	},
	Mint = {
		Shell = Color3.fromRGB(23, 31, 31), Header = Color3.fromRGB(18, 25, 25),
		Panel = Color3.fromRGB(30, 43, 42), Control = Color3.fromRGB(41, 59, 57),
		ControlHover = Color3.fromRGB(48, 70, 67), Tab = Color3.fromRGB(36, 53, 51),
		Line = Color3.fromRGB(57, 84, 80), Text = Color3.fromRGB(198, 220, 215),
		Muted = Color3.fromRGB(132, 164, 156), Dim = Color3.fromRGB(80, 109, 102),
		White = Color3.fromRGB(234, 247, 243), Accent = Color3.fromRGB(106, 205, 165),
	},
	Amber = {
		Shell = Color3.fromRGB(33, 29, 23), Header = Color3.fromRGB(27, 23, 18),
		Panel = Color3.fromRGB(46, 40, 30), Control = Color3.fromRGB(64, 54, 39),
		ControlHover = Color3.fromRGB(75, 64, 46), Tab = Color3.fromRGB(58, 49, 35),
		Line = Color3.fromRGB(91, 76, 54), Text = Color3.fromRGB(226, 215, 194),
		Muted = Color3.fromRGB(173, 154, 119), Dim = Color3.fromRGB(117, 99, 70),
		White = Color3.fromRGB(249, 244, 233), Accent = Color3.fromRGB(220, 171, 70),
	},
	Slate = {
		Shell = Color3.fromRGB(28, 30, 35), Header = Color3.fromRGB(22, 24, 29),
		Panel = Color3.fromRGB(37, 40, 48), Control = Color3.fromRGB(50, 54, 65),
		ControlHover = Color3.fromRGB(59, 64, 76), Tab = Color3.fromRGB(45, 49, 59),
		Line = Color3.fromRGB(72, 77, 91), Text = Color3.fromRGB(208, 212, 222),
		Muted = Color3.fromRGB(151, 156, 170), Dim = Color3.fromRGB(96, 102, 117),
		White = Color3.fromRGB(241, 243, 247), Accent = Color3.fromRGB(145, 151, 170),
	},
	Monochrome = {
		Shell = Color3.fromRGB(25, 25, 27), Header = Color3.fromRGB(20, 20, 22),
		Panel = Color3.fromRGB(34, 34, 37), Control = Color3.fromRGB(47, 47, 51),
		ControlHover = Color3.fromRGB(56, 56, 61), Tab = Color3.fromRGB(42, 42, 46),
		Line = Color3.fromRGB(68, 68, 74), Text = Color3.fromRGB(211, 211, 216),
		Muted = Color3.fromRGB(151, 151, 158), Dim = Color3.fromRGB(96, 96, 104),
		White = Color3.fromRGB(244, 244, 246), Accent = Color3.fromRGB(224, 224, 230),
	},
}
local presetNames = { "Cappuccino", "Matcha", "Rose", "Ocean", "Lavender", "Ember", "Mint", "Amber", "Slate", "Monochrome" }
local OptionsAccentSwatch = nil

local function applyAccent(color)
	State.Colors.Accent = color
	ModernAccentLine.BackgroundColor3 = color
	if OptionsAccentSwatch then OptionsAccentSwatch.BackgroundColor3 = color end
	for tabName, tabData in pairs(modernTabs) do
		if tabName == activeModernPage then tabData.Stroke.Color = color end
		if tabData.Shine then
			tabData.Shine.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, UI.Line),
				ColorSequenceKeypoint.new(0.45, color),
				ColorSequenceKeypoint.new(0.55, UI.White),
				ColorSequenceKeypoint.new(1, UI.Line),
			})
		end
	end
end

local themeRoles = { "Shell", "Header", "Panel", "Control", "ControlHover", "Tab", "Line", "Text", "Muted", "Dim", "White" }
local themeProperties = {
	"BackgroundColor3", "BorderColor3", "TextColor3", "ImageColor3",
	"ScrollBarImageColor3", "Color",
}

local function recolorObject(object, oldPalette, newPalette)
	for _, property in ipairs(themeProperties) do
		local ok, current = pcall(function() return object[property] end)
		if ok and typeof(current) == "Color3" then
			for _, role in ipairs(themeRoles) do
				if current == oldPalette[role] then
					pcall(function() object[property] = newPalette[role] end)
					break
				end
			end
		end
	end
end

local function applyPreset(name)
	local palette = presetPalettes[name]
	if not palette then return end
	local oldPalette = {}
	for _, role in ipairs(themeRoles) do oldPalette[role] = UI[role] end
	for _, root in ipairs({ InterfaceLayer, ScreenGui }) do
		recolorObject(root, oldPalette, palette)
		for _, object in ipairs(root:GetDescendants()) do
			recolorObject(object, oldPalette, palette)
		end
	end
	for _, role in ipairs(themeRoles) do UI[role] = palette[role] end
	local radarPanel = ScreenGui:FindFirstChild("PrivateUI_Radar")
	if radarPanel then
		radarPanel.BackgroundColor3 = palette.Header
		local radarStroke = radarPanel:FindFirstChildOfClass("UIStroke")
		if radarStroke then radarStroke.Color = palette.Line end
		for _, object in ipairs(radarPanel:GetDescendants()) do
			if object:IsA("TextLabel") or object:IsA("TextButton") then
				object.TextColor3 = object.Text:find("Radar") and palette.Accent or palette.Muted
			end
		end
	end
	applyAccent(palette.Accent)
	State.UIPreset = name
end

local function applyAccentStyle(style)
	State.UIStyle = style
	ModernAccentLine.AnchorPoint = Vector2.new(0, 0)
	ModernAccentLine.Rotation = 0
	if style == "Centered" then
		ModernAccentLine.AnchorPoint = Vector2.new(0.5, 0)
		ModernAccentLine.Position = UDim2.new(0.5, 0, 0, 0)
		ModernAccentLine.Size = UDim2.new(0.46, 0, 0, 2)
		ModernAccentLine.BackgroundTransparency = 0.12
	elseif style == "Edge" then
		ModernAccentLine.Position = UDim2.fromOffset(0, 12)
		ModernAccentLine.Size = UDim2.new(0, 2, 1, -24)
		ModernAccentLine.BackgroundTransparency = 0.16
	elseif style == "Glow Bar" then
		ModernAccentLine.Position = UDim2.fromOffset(18, 1)
		ModernAccentLine.Size = UDim2.new(1, -36, 0, 4)
		ModernAccentLine.BackgroundTransparency = 0.38
	elseif style == "Minimal" then
		ModernAccentLine.Position = UDim2.fromOffset(20, 0)
		ModernAccentLine.Size = UDim2.new(1, -40, 0, 1)
		ModernAccentLine.BackgroundTransparency = 0.5
	else
		ModernAccentLine.Position = UDim2.fromOffset(10, 0)
		ModernAccentLine.Size = UDim2.new(1, -20, 0, 2)
		ModernAccentLine.BackgroundTransparency = 0.18
	end
end

_G.PrivateUI_ApplyTextSize = function(value)
	local target = math.clamp(tonumber(value) or 12, 10, 18)
	for _, object in ipairs(InterfaceLayer:GetDescendants()) do
		if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
			local base = object:GetAttribute("PrivateUIBaseTextSize")
			if not base then
				base = object.TextSize
				object:SetAttribute("PrivateUIBaseTextSize", base)
			end
			object.TextSize = math.clamp(base + (target - 12), 9, 22)
		end
	end
end

_G.PrivateUI_SetFPS_Toggle = function(enabled)
	if type(setfpscap) ~= "function" then
		State.Toggles.SetRobloxFPS = false
		refreshToggleVisual("SetRobloxFPS")
		return
	end
	pcall(setfpscap, enabled and (State.Sliders.RobloxFPS or 60) or 60)
end
_G.PrivateUI_Background_Toggle = function(enabled)
	ModernShell.BackgroundTransparency = enabled and 0 or 0.14
end
_G.PrivateUI_AccentLine_Toggle = function(enabled)
	ModernAccentLine.Visible = enabled
end
_G.PrivateUI_Watermark_Toggle = function(enabled)
	State.Toggles.Watermark = enabled and true or false
	WatermarkRuntime.Panel.Visible = enabled
end
_G.PrivateUI_UpdateAtmosphere = function()
	local menuVisible = ModernShell.Visible and true or false
	_G.PrivateUIBootstrapRuntime.Dim.Visible = menuVisible and State.Toggles.UIDarkBackground
	_G.PrivateUIBootstrapRuntime.Snow.Visible = menuVisible and State.Toggles.UISnow
end
_G.PrivateUI_DarkBackground_Toggle = function(enabled)
	State.Toggles.UIDarkBackground = enabled and true or false
	_G.PrivateUI_UpdateAtmosphere()
end
_G.PrivateUI_Snow_Toggle = function(enabled)
	State.Toggles.UISnow = enabled and true or false
	_G.PrivateUI_UpdateAtmosphere()
end
_G.PrivateUI_Blur_Toggle = function(enabled)
	State.Toggles.UIBlur = enabled and true or false
	InterfaceHaze.Visible = enabled and ModernShell.Visible
	for _, stroke in ipairs(softEdgeStrokes) do
		if stroke and stroke.Parent then stroke.Enabled = enabled end
	end
end

local arrayListEntries = {
	{ "AimbotEnabled", "Camlock" },
	{ "ESPMaster", "ESP" },
	{ "CrosshairEnabled", "Crosshair" },
	{ "BoxESP", "Box ESP" },
	{ "NameESP", "Name ESP" },
	{ "HealthBars", "Health ESP" },
	{ "Outlines", "Chams" },
	{ "Tracers", "Tracers" },
	{ "OOFArrow", "OOF Arrow" },
	{ "Radar", "Radar" },
	{ "CamFOV", "Camera FOV" },
	{ "FullBright", "Full Bright" },
	{ "FreeCam", "Freecam" },
	{ "HitboxExtender", "Hitbox Extender" },
	{ "TargetHovering", "Target Hovering" },
	{ "Noclip", "No-Clip" },
	{ "ClickTP", "Click TP" },
	{ "TweenClickTP", "Tween Click TP" },
	{ "MoveSpeed", "Speed" },
	{ "Fly", "Flight" },
	{ "JumpBoost", "Jump" },
	{ "Float", "Float" },
	{ "TimerManipulation", "Timer Manipulation" },
}
local arrayListRows = {}

local function createArrayListRow(stateName, displayName, layoutOrder)
	local row = uiNew("Frame", {
		Name = stateName,
		Parent = ArrayList,
		LayoutOrder = layoutOrder,
		Size = UDim2.fromOffset(math.clamp((#displayName * 7) + 24, 76, 174), 21),
		Position = UDim2.fromOffset(-10, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 50001,
	})
	local shine = uiNew("UIGradient", {
		Parent = row,
		Offset = Vector2.new(-1.2, 0),
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(0, 0, 0)),
			ColorSequenceKeypoint.new(0.43, Color3.fromRGB(4, 4, 4)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(42, 42, 46)),
			ColorSequenceKeypoint.new(0.57, Color3.fromRGB(4, 4, 4)),
			ColorSequenceKeypoint.new(1, Color3.new(0, 0, 0)),
		}),
	})
	TweenService:Create(shine, TweenInfo.new(2.8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {
		Offset = Vector2.new(1.2, 0),
	}):Play()
	for pixel = 1, 5 do
		uiNew("Frame", {
			Parent = row,
			Position = UDim2.new(0, (pixel * 29) % 150, 0, (pixel * 7) % 19),
			Size = UDim2.fromOffset(pixel % 2 == 0 and 2 or 1, 1),
			BackgroundColor3 = UI.Line,
			BackgroundTransparency = 0.68,
			BorderSizePixel = 0,
			ZIndex = 50002,
		})
	end
	local text = uiNew("TextLabel", {
		Parent = row,
		Position = UDim2.fromOffset(7, 0),
		Size = UDim2.new(1, -12, 1, 0),
		BackgroundTransparency = 1,
		Text = displayName,
		TextColor3 = UI.White,
		TextTransparency = 1,
		TextSize = 11,
		Font = Enum.Font.Code,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 50003,
	})
	TweenService:Create(row, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 0.02,
	}):Play()
	TweenService:Create(text, TweenInfo.new(0.07, Enum.EasingStyle.Quad), { TextTransparency = 0 }):Play()
	return row, text
end

refreshArrayList = function()
	local enabled = State.Toggles.UIArrayList == true
	ArrayList.Visible = enabled or next(arrayListRows) ~= nil
	for order, entry in ipairs(arrayListEntries) do
		local stateName, displayName = entry[1], entry[2]
		local shouldShow = enabled and State.Toggles[stateName] == true
		local record = arrayListRows[stateName]
		if shouldShow and not record then
			local row, text = createArrayListRow(stateName, displayName, order)
			arrayListRows[stateName] = { Row = row, Text = text }
		elseif not shouldShow and record then
			arrayListRows[stateName] = nil
			local row, text = record.Row, record.Text
			TweenService:Create(row, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(-10, 0),
				BackgroundTransparency = 1,
			}):Play()
			TweenService:Create(text, TweenInfo.new(0.07, Enum.EasingStyle.Quad), { TextTransparency = 1 }):Play()
			task.delay(0.11, function()
				if row and row.Parent then row:Destroy() end
				if next(arrayListRows) == nil and not State.Toggles.UIArrayList then ArrayList.Visible = false end
			end)
		end
	end
	if enabled then ArrayList.Visible = true end
end
_G.PrivateUI_ArrayList_Toggle = function(enabled)
	State.Toggles.UIArrayList = enabled and true or false
	refreshArrayList()
end

applyPreset(State.UIPreset or "Cappuccino")
applyAccentStyle(State.UIStyle or "Underline")

local OptionsTheme = createSection(modernPages.Options.Left, "Theme")
addKeybind(OptionsTheme, "Menu Key", "MenuKey")
local _, accentSwatch = addColorSwatchRow(OptionsTheme, "Accent Color", "Accent")
OptionsAccentSwatch = accentSwatch
addDropdown(OptionsTheme, "Preset", function()
	return State.UIPreset or "Cappuccino"
end, presetNames, function(value)
	applyPreset(value)
end)

local OptionsGeneral = createSection(modernPages.Options.Left, "General")
addDisabledToggle(OptionsGeneral, "Streamproof")
addDisabledToggle(OptionsGeneral, "Vertical Sync")
addDisabledToggle(OptionsGeneral, "Auto Rescan Game")
addDisabledToggle(OptionsGeneral, "InGame Input Detection")
if type(setfpscap) == "function" then
	addToggle(OptionsGeneral, "Set Roblox FPS", "SetRobloxFPS")
	addSlider(OptionsGeneral, "FPS", "RobloxFPS")
else
	addDisabledToggle(OptionsGeneral, "Set Roblox FPS")
	addDisabledSlider(OptionsGeneral, "FPS", "60")
end
addDisabledToggle(OptionsGeneral, "Raycast Enable")
addDisabledSlider(OptionsGeneral, "Raycast update (ms)", "2500")
addDisabledToggle(OptionsGeneral, "Hybrid Mode")
addDisabledDropdown(OptionsGeneral, "Usage", "Mid")

local OptionsUserInterface = createSection(modernPages.Options.Left, "User Interface")
addToggle(OptionsUserInterface, "Dark Background", "UIDarkBackground")
addToggle(OptionsUserInterface, "Snow Effect", "UISnow")
addToggle(OptionsUserInterface, "Blur", "UIBlur")

local OptionsSession = createSection(modernPages.Options.Right, "Session")
local profileBlock = uiNew("Frame", {
	Parent = OptionsSession, LayoutOrder = nextControlOrder(),
	Size = UDim2.new(1, 0, 0, 70), BackgroundTransparency = 1, ZIndex = 24,
})
uiNew("TextLabel", {
	Parent = profileBlock, Size = UDim2.new(1, 0, 0, 27), BackgroundTransparency = 1,
	Text = LocalPlayer.DisplayName, TextColor3 = UI.Text, TextSize = 14,
	Font = Enum.Font.BuilderSansBold, ZIndex = 25,
})
local proPill = uiNew("TextLabel", {
	Parent = profileBlock, AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 31), Size = UDim2.fromOffset(42, 24),
	BackgroundColor3 = UI.Header, BackgroundTransparency = 0.08, BorderSizePixel = 0,
	Text = "Pro", TextColor3 = UI.Text, TextSize = 12, Font = Enum.Font.BuilderSansMedium, ZIndex = 25,
})
uiCorner(proPill, 12)
uiNew("UIStroke", { Parent = proPill, Color = UI.Line, Transparency = 0.42, Thickness = 1 })
addInfoRow(OptionsSession, "Game ID", game.GameId, game.GameId)
addInfoRow(OptionsSession, "Place ID", game.PlaceId, game.PlaceId)

local sessionButtonRow = uiNew("Frame", {
	Parent = OptionsSession, LayoutOrder = nextControlOrder(),
	Size = UDim2.new(1, 0, 0, 31), BackgroundTransparency = 1, ZIndex = 24,
})
local rejoinButton = uiNew("TextButton", {
	Parent = sessionButtonRow, Size = UDim2.new(0.5, -4, 0, 29), BackgroundColor3 = UI.Control,
	BorderSizePixel = 0, Text = "Rejoin", TextColor3 = UI.Text, TextSize = 12,
	Font = Enum.Font.BuilderSansMedium, AutoButtonColor = false, ZIndex = 25,
})
uiCorner(rejoinButton, 5)
uiNew("UIStroke", { Parent = rejoinButton, Color = UI.Line, Transparency = 0.78, Thickness = 1 })
local hopButton = uiNew("TextButton", {
	Parent = sessionButtonRow, Position = UDim2.new(0.5, 4, 0, 0), Size = UDim2.new(0.5, -4, 0, 29),
	BackgroundColor3 = HttpRequest and UI.Control or UI.Header,
	BackgroundTransparency = HttpRequest and 0 or 0.2, BorderSizePixel = 0, Text = "Server Hop",
	TextColor3 = HttpRequest and UI.Text or UI.Dim, TextSize = 12,
	Font = Enum.Font.BuilderSansMedium, AutoButtonColor = false, ZIndex = 25,
})
uiCorner(hopButton, 5)
uiNew("UIStroke", { Parent = hopButton, Color = UI.Line, Transparency = 0.78, Thickness = 1 })
rejoinButton.MouseButton1Click:Connect(function()
	pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
end)
if HttpRequest then hopButton.MouseButton1Click:Connect(function()
	task.spawn(function()
		local ok, body = pcall(HttpRequest, ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId))
		if not ok or type(body) ~= "string" then return end
		local decodedOk, data = pcall(HttpService.JSONDecode, HttpService, body)
		if not decodedOk or type(data) ~= "table" then return end
		for _, server in ipairs(data.data or {}) do
			if server.id ~= game.JobId and (server.playing or 0) < (server.maxPlayers or 0) then
				pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, server.id, LocalPlayer) end)
				break
			end
		end
	end)
end) end
addActionButton(OptionsSession, "Rescan", nil, true)

local function ejectInterface()
	for stateName in pairs(State.Toggles) do
		State.Toggles[stateName] = false
		pcall(dispatchToggleState, stateName)
	end
	pcall(function() TargetDisplay.Visible = false end)
	pcall(function() PriorityListPanel.Visible = false end)
	pcall(function() InterfaceHaze.Visible = false end)
	pcall(function() WatermarkRuntime.Connection:Disconnect() end)
	pcall(function() _G.PrivateUIBootstrapRuntime.Connection:Disconnect() end)
	pcall(function() InterfaceLayer:Destroy() end)
	pcall(function() _G.PrivateUIBootstrapRuntime.Layer:Destroy() end)
	_G.PrivateUIBootstrapRuntime = nil
	_G.PrivateUI_UpdateAtmosphere = nil
end
addActionButton(OptionsSession, "Eject", ejectInterface, false)
addToggleWithKeybind(OptionsSession, "Eject Bind", "EjectBind", "EjectKey")

local OptionsElements = createSection(modernPages.Options.Right, "UI Elements")
addToggle(OptionsElements, "Watermark", "Watermark")
addDisabledToggle(OptionsElements, "View Explorer")
addDisabledToggle(OptionsElements, "Keybind List")
addDisabledToggle(OptionsElements, "Notification Sound")
addDisabledToggle(OptionsElements, "Music Miniplayer")
addDisabledToggle(OptionsElements, "Keystroke")
addDisabledToggle(OptionsElements, "Lag Notifier")
addToggle(OptionsElements, "Array List", "UIArrayList")
addSlider(OptionsElements, "Text Size", "UITextSize")
addToggle(OptionsElements, "Background", "UIBackground")
addToggle(OptionsElements, "Accent Line", "UIAccentLine")
addDropdown(OptionsElements, "Style", function()
	return State.UIStyle or "Underline"
end, { "Underline", "Centered", "Edge", "Glow Bar", "Minimal" }, function(value)
	applyAccentStyle(value)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or UserInputService:GetFocusedTextBox() or waitingForKey then return end
	if not InterfaceLayer.Parent then return end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	local key = input.KeyCode.Name
	if State.Keybinds.MenuKey == key then
		ModernShell.Visible = not ModernShell.Visible
		_G.PrivateUI_UpdateAtmosphere()
		if State.Toggles.UIBlur then
			InterfaceHaze.Visible = ModernShell.Visible
		end
	elseif State.Toggles.EjectBind and State.Keybinds.EjectKey == key then
		ejectInterface()
	end
end)

do
	local hitboxSaved = {}
	local floatBody = nil
	local floatBaseY = nil
	local hoverTarget = nil
	local hoverAngle = 0
	local savedJumpPower = nil
	local savedUseJumpPower = nil
	local hoverCircle = Drawing.new("Circle")
	hoverCircle.Visible = false
	hoverCircle.Filled = false
	hoverCircle.Thickness = 1
	hoverCircle.NumSides = 64
	hoverCircle.Transparency = 0.75

	local function localCharacterParts()
		local character = LocalPlayer.Character
		return character, character and character:FindFirstChild("HumanoidRootPart"),
			character and character:FindFirstChildOfClass("Humanoid")
	end
	local function restoreHitboxes()
		for part, old in pairs(hitboxSaved) do
			if part and part.Parent then
				part.Size = old.Size
				part.Transparency = old.Transparency
				part.CanCollide = old.CanCollide
			end
			hitboxSaved[part] = nil
		end
	end
	local function toggleStateFromKey(stateName)
		State.Toggles[stateName] = not State.Toggles[stateName]
		refreshToggleVisual(stateName)
		pcall(dispatchToggleState, stateName)
	end

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or UserInputService:GetFocusedTextBox() then return end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		local key = input.KeyCode.Name
		if State.Keybinds.HitboxKey == key then toggleStateFromKey("HitboxExtender") end
		if State.Keybinds.HoverKey == key then toggleStateFromKey("TargetHovering") end
		if State.Keybinds.NoclipKey == key then toggleStateFromKey("Noclip") end
		if State.Keybinds.SpeedKey == key then toggleStateFromKey("MoveSpeed") end
		if State.Keybinds.TimerKey == key then toggleStateFromKey("TimerManipulation") end
		if State.Toggles.InfiniteJump and input.KeyCode == Enum.KeyCode.Space then
			local _, _, humanoid = localCharacterParts()
			if humanoid then humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
		end
	end)

	RunService.Heartbeat:Connect(function(deltaTime)
		local character, root, humanoid = localCharacterParts()
		if State.Toggles.AntiFling and root then
			if root.AssemblyAngularVelocity.Magnitude > 35 then root.AssemblyAngularVelocity = Vector3.zero end
			if root.AssemblyLinearVelocity.Magnitude > 250 then root.AssemblyLinearVelocity = Vector3.zero end
		end
		if State.Toggles.MoveSpeed and humanoid and root then
			local amount = State.Sliders.MoveSpeedAmount or 16
			if State.SpeedMethod == "WalkSpeed" then
				humanoid.WalkSpeed = amount
			elseif humanoid.MoveDirection.Magnitude > 0 then
				local direction = humanoid.MoveDirection.Unit * amount
				root.AssemblyLinearVelocity = Vector3.new(direction.X, root.AssemblyLinearVelocity.Y, direction.Z)
			end
		end
		if State.Toggles.JumpBoost and humanoid then
			if savedJumpPower == nil then
				savedJumpPower = humanoid.JumpPower
				savedUseJumpPower = humanoid.UseJumpPower
			end
			humanoid.UseJumpPower = true
			humanoid.JumpPower = State.Sliders.JumpPower or 50
		elseif humanoid and savedJumpPower ~= nil then
			humanoid.JumpPower = savedJumpPower
			humanoid.UseJumpPower = savedUseJumpPower
			savedJumpPower = nil
			savedUseJumpPower = nil
		end
		if State.Toggles.Float and root then
			if not floatBody or floatBody.Parent ~= root then
				if floatBody then floatBody:Destroy() end
				floatBaseY = root.Position.Y + (State.Sliders.FloatHeight or 10)
				floatBody = Instance.new("BodyPosition")
				floatBody.Name = "PrivateUI_Float"
				floatBody.MaxForce = Vector3.new(0, 100000, 0)
				floatBody.P = 6500
				floatBody.D = 800
				floatBody.Parent = root
			end
			floatBody.Position = Vector3.new(root.Position.X, floatBaseY, root.Position.Z)
		elseif floatBody then
			floatBody:Destroy()
			floatBody = nil
			floatBaseY = nil
		end

		if State.Toggles.HitboxExtender then
			local size = State.Sliders.HitboxSize or 20
			for _, player in ipairs(Players:GetPlayers()) do
				if player ~= LocalPlayer and player.Character then
					local targetHumanoid = player.Character:FindFirstChildOfClass("Humanoid")
					local part = player.Character:FindFirstChild("HumanoidRootPart")
					local allowed = part ~= nil
					if allowed and State.Toggles.HitboxTeamCheck and LocalPlayer.Team and player.Team == LocalPlayer.Team then allowed = false end
					if allowed and State.Toggles.HitboxHealthCheck and (not targetHumanoid or targetHumanoid.Health <= 0) then allowed = false end
					if allowed then
						if not hitboxSaved[part] then
							hitboxSaved[part] = { Size = part.Size, Transparency = part.Transparency, CanCollide = part.CanCollide }
						end
						part.Size = Vector3.new(size, size, size)
						part.CanCollide = false
						part.Transparency = State.Toggles.VisualizeHitbox and 0.62 or 1
					elseif part and hitboxSaved[part] then
						local old = hitboxSaved[part]
						part.Size, part.Transparency, part.CanCollide = old.Size, old.Transparency, old.CanCollide
						hitboxSaved[part] = nil
					end
				end
			end
		elseif next(hitboxSaved) then
			restoreHitboxes()
		end
	end)

	RunService.RenderStepped:Connect(function(deltaTime)
		hoverCircle.Visible = State.Toggles.TargetHovering and State.Toggles.HoverCircle
		if hoverCircle.Visible then
			local mouse = UserInputService:GetMouseLocation()
			hoverCircle.Position = Vector2.new(mouse.X, mouse.Y)
			hoverCircle.Radius = (State.Sliders.HoverRadius or 10) * 5
			hoverCircle.Color = State.Colors.Hover or Color3.new(1, 1, 1)
		end
		if State.Toggles.TargetHovering and State.HoverMethod == "Closest To Mouse" and Camera then
			local mouse = UserInputService:GetMouseLocation()
			local best, bestDistance = nil, (State.Sliders.HoverRadius or 10) * 5
			for _, player in ipairs(Players:GetPlayers()) do
				if player ~= LocalPlayer and player.Character then
					local targetRoot = player.Character:FindFirstChild("HumanoidRootPart")
					local targetHumanoid = player.Character:FindFirstChildOfClass("Humanoid")
					if targetRoot and targetHumanoid and targetHumanoid.Health > 0 then
						local point, onScreen = Camera:WorldToViewportPoint(targetRoot.Position)
						if onScreen then
							local distance = (Vector2.new(point.X, point.Y) - mouse).Magnitude
							if distance < bestDistance then best, bestDistance = player, distance end
						end
					end
				end
			end
			if best then
				camLockedTarget = best
				hoverTarget = best
			end
		elseif State.Toggles.TargetHovering and State.HoverMethod == "Locked Target" then
			hoverTarget = camLockedTarget
		end

		if State.Toggles.TargetHovering and hoverTarget and hoverTarget.Character then
			local targetRoot = hoverTarget.Character:FindFirstChild("HumanoidRootPart")
			local targetHumanoid = hoverTarget.Character:FindFirstChildOfClass("Humanoid")
			local _, localRoot = localCharacterParts()
			if targetRoot and targetHumanoid and targetHumanoid.Health > 0 and localRoot then
				local radius = math.max(State.Sliders.HoverRadius or 10, 2)
				local angularSpeed = math.max(State.Sliders.HoverSpeed or 5, 1) * 0.36
				hoverAngle = (hoverAngle + ((deltaTime or 0) * angularSpeed)) % (math.pi * 2)
				local offset = Vector3.new(math.cos(hoverAngle) * radius, 2.5, math.sin(hoverAngle) * radius)
				local position = targetRoot.Position + offset
				localRoot.CFrame = CFrame.lookAt(position, targetRoot.Position)
				local tangent = Vector3.new(-math.sin(hoverAngle), 0, math.cos(hoverAngle))
				localRoot.AssemblyLinearVelocity = tangent * radius * angularSpeed
				localRoot.AssemblyAngularVelocity = Vector3.zero
			else
				hoverTarget = nil
			end
		elseif not State.Toggles.TargetHovering then
			hoverTarget = nil
			hoverAngle = 0
		end
	end)
end

showModernPage("Combat")

local modernCameraConnection = nil
local function updateModernScale()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local viewport = camera.ViewportSize
	local fitX = (viewport.X - 24) / 608
	local fitY = (viewport.Y - 24) / 970
	ModernScale.Scale = math.clamp(math.min(fitX, fitY, 1), 0.42, 1)
	task.defer(function()
		if ModernShell.Parent and ModernShell.Visible then
			ModernShell.Position = clampGuiPosition(ModernShell, ModernShell.Position)
		end
		if WatermarkRuntime.Panel.Parent and WatermarkRuntime.Panel.Visible then
			WatermarkRuntime.Panel.Position = clampGuiPosition(WatermarkRuntime.Panel, WatermarkRuntime.Panel.Position)
		end
	end)
end
local function connectModernCamera()
	if modernCameraConnection then modernCameraConnection:Disconnect() end
	local camera = workspace.CurrentCamera
	if camera then
		modernCameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateModernScale)
	end
	updateModernScale()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(connectModernCamera)
connectModernCamera()

local minimumLoadingTime = 1.35
local remainingLoadTime = minimumLoadingTime - (os.clock() - _G.PrivateUIBootstrapRuntime.StartedAt)
if remainingLoadTime > 0 then task.wait(remainingLoadTime) end

local shellTarget = clampGuiPosition(ModernShell, UDim2.new(0, 4, 0.5, 0))
ModernShell.Position = UDim2.new(
	0,
	-(math.max(ModernShell.AbsoluteSize.X, 608 * ModernScale.Scale) + 28),
	shellTarget.Y.Scale,
	shellTarget.Y.Offset
)
ModernShell.GroupTransparency = 1
ModernShell.Visible = true
_G.PrivateUI_UpdateAtmosphere()
TweenService:Create(ModernShell, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
	Position = shellTarget,
	GroupTransparency = 0,
}):Play()

if State.Toggles.Watermark then
	local watermarkTarget = clampGuiPosition(WatermarkRuntime.Panel, UDim2.new(1, -18, 0, 18))
	WatermarkRuntime.Panel.Position = UDim2.new(
		watermarkTarget.X.Scale,
		watermarkTarget.X.Offset + 18,
		watermarkTarget.Y.Scale,
		watermarkTarget.Y.Offset
	)
	WatermarkRuntime.Panel.GroupTransparency = 1
	WatermarkRuntime.Panel.Visible = true
	TweenService:Create(WatermarkRuntime.Panel, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = watermarkTarget,
		GroupTransparency = 0,
	}):Play()
end

TweenService:Create(_G.PrivateUIBootstrapRuntime.Loading, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
	GroupTransparency = 1,
}):Play()
task.delay(0.20, function()
	if _G.PrivateUIBootstrapRuntime.Loading and _G.PrivateUIBootstrapRuntime.Loading.Parent then _G.PrivateUIBootstrapRuntime.Loading:Destroy() end
end)
end)
