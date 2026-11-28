local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local playerGui = player:WaitForChild("PlayerGui")

for _, name in ipairs({ "Peek144MainGui", "Peek144ConfigGui", "PeekExtrasGui" }) do
	local old = playerGui:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

-- Resimli MENU butonu icin Texture ID'ni buraya gir
local MENU_IMAGE = "rbxassetid://88009437924535"

local DEFAULTS = {
	speed = 16,
	jump = 50,
	fly = 60,
	gravity = math.floor(workspace.Gravity + 0.5),
	fov = camera and math.floor(camera.FieldOfView + 0.5) or 70,
	size = 100,
	time = math.floor(Lighting.ClockTime + 0.5) % 24,
	espRange = 1000,
	espLine = 2,
	espName = true,
	espBone = false,
	aimFov = 140,
	aimSmooth = 5
}

local state = {
	speed = DEFAULTS.speed,
	jump = DEFAULTS.jump,
	fly = DEFAULTS.fly,
	flyEnabled = false,
	gravity = DEFAULTS.gravity,
	fov = DEFAULTS.fov,
	size = DEFAULTS.size,
	time = DEFAULTS.time,
	espEnabled = false,
	espRange = DEFAULTS.espRange,
	espLine = DEFAULTS.espLine,
	espName = DEFAULTS.espName,
	espBone = DEFAULTS.espBone,
	aimEnabled = false,
	aimFov = DEFAULTS.aimFov,
	aimSmooth = DEFAULTS.aimSmooth
}

local function cloneTable(t)
	local copy = {}
	for k, v in pairs(t) do
		copy[k] = v
	end
	return copy
end

-- Config Kayit / Yukleme Altyapisi
local CONFIG_FOLDER = "144KmhPeek_Configs"
local memoryConfigs = {}

local function hasFileApi()
	return typeof(writefile) == "function"
		and typeof(readfile) == "function"
		and typeof(isfile) == "function"
		and typeof(makefolder) == "function"
		and typeof(isfolder) == "function"
end

if hasFileApi() and not isfolder(CONFIG_FOLDER) then
	pcall(makefolder, CONFIG_FOLDER)
end

local function sanitizeConfigName(raw)
	local cleaned = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
	cleaned = cleaned:gsub("[^%w_%-]", "_")
	if cleaned == "" then
		cleaned = "default"
	end
	return cleaned
end

local function getHumanoid()
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function applyAllSettings()
	camera = workspace.CurrentCamera
	local hum = getHumanoid()

	if hum then
		if hum.WalkSpeed ~= state.speed then
			hum.WalkSpeed = state.speed
		end
		hum.UseJumpPower = true
		if hum.JumpPower ~= state.jump then
			hum.JumpPower = state.jump
		end

		local scale = (tonumber(state.size) or 100) / 100
		for _, propName in ipairs({ "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }) do
			local sc = hum:FindFirstChild(propName)
			if sc and sc:IsA("NumberValue") then
				sc.Value = scale
			end
		end
	end

	if workspace.Gravity ~= state.gravity then
		workspace.Gravity = state.gravity
	end

	if camera and camera.FieldOfView ~= state.fov then
		camera.FieldOfView = state.fov
	end

	Lighting.ClockTime = (tonumber(state.time) or 14) % 24
	getgenv().Peek144State = state
end

local function saveConfig(name)
	local key = sanitizeConfigName(name)
	local snapshot = cloneTable(state)
	memoryConfigs[key] = snapshot

	if hasFileApi() then
		pcall(writefile, CONFIG_FOLDER .. "/" .. key .. ".json", HttpService:JSONEncode(snapshot))
	end
	return key
end

local function loadConfig(name)
	local key = sanitizeConfigName(name)
	local data = memoryConfigs[key]

	if not data and hasFileApi() then
		local path = CONFIG_FOLDER .. "/" .. key .. ".json"
		if isfile(path) then
			local ok, decoded = pcall(function()
				return HttpService:JSONDecode(readfile(path))
			end)
			if ok and type(decoded) == "table" then
				data = decoded
				memoryConfigs[key] = cloneTable(data)
			end
		end
	end

	if type(data) == "table" then
		for k, v in pairs(data) do
			if state[k] ~= nil then
				state[k] = v
			end
		end
		applyAllSettings()
		return true, key
	end

	return false, key
end

local function deleteConfig(name)
	local key = sanitizeConfigName(name)
	memoryConfigs[key] = nil
	if hasFileApi() then
		local path = CONFIG_FOLDER .. "/" .. key .. ".json"
		if isfile(path) and typeof(delfile) == "function" then
			pcall(delfile, path)
		end
	end
	return key
end

local function listConfigs()
	local names = {}
	local seen = {}

	for k in pairs(memoryConfigs) do
		seen[k] = true
		table.insert(names, k)
	end

	if hasFileApi() and typeof(listfiles) == "function" then
		local ok, files = pcall(listfiles, CONFIG_FOLDER)
		if ok and type(files) == "table" then
			for _, fPath in ipairs(files) do
				local base = tostring(fPath):match("([^/\\]+)%.json$")
				if base and not seen[base] then
					seen[base] = true
					table.insert(names, base)
				end
			end
		end
	end

	table.sort(names)
	return names
end

-- Ana UI Olusturma
local gui = Instance.new("ScreenGui")
gui.Name = "Peek144MainGui"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local menuBtn = Instance.new("ImageButton")
menuBtn.Name = "MenuToggleButton"
menuBtn.Size = UDim2.new(0, 56, 0, 56)
menuBtn.Position = UDim2.new(0, 14, 0.5, -28)
menuBtn.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
menuBtn.Image = MENU_IMAGE
menuBtn.ScaleType = Enum.ScaleType.Crop
menuBtn.Active = true
menuBtn.Draggable = true
menuBtn.Parent = gui
Instance.new("UICorner", menuBtn).CornerRadius = UDim.new(0, 12)

local menuStroke = Instance.new("UIStroke")
menuStroke.Color = Color3.fromRGB(45, 205, 255)
menuStroke.Thickness = 2
menuStroke.Parent = menuBtn

local fallbackLabel = Instance.new("TextLabel")
fallbackLabel.Size = UDim2.new(1, 0, 1, 0)
fallbackLabel.BackgroundTransparency = 1
fallbackLabel.TextColor3 = Color3.fromRGB(240, 245, 255)
fallbackLabel.Text = "MENU"
fallbackLabel.Font = Enum.Font.GothamBold
fallbackLabel.TextSize = 11
fallbackLabel.Visible = (MENU_IMAGE == "")
fallbackLabel.Parent = menuBtn

local mainWindow = Instance.new("Frame")
mainWindow.Name = "MainWindow"
mainWindow.Size = UDim2.new(0, 310, 0, 320)
mainWindow.Position = UDim2.new(0, 82, 0.5, -160)
mainWindow.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
mainWindow.BorderSizePixel = 0
mainWindow.Visible = false
mainWindow.Active = true
mainWindow.Draggable = true
mainWindow.Parent = gui
Instance.new("UICorner", mainWindow).CornerRadius = UDim.new(0, 12)

local winStroke = Instance.new("UIStroke")
winStroke.Color = Color3.fromRGB(45, 56, 74)
winStroke.Thickness = 1
winStroke.Parent = mainWindow

local titleBar = Instance.new("TextLabel")
titleBar.Size = UDim2.new(1, -16, 0, 28)
titleBar.Position = UDim2.new(0, 8, 0, 6)
titleBar.BackgroundTransparency = 1
titleBar.TextColor3 = Color3.fromRGB(245, 248, 252)
titleBar.Text = "144KmhPeek v1.00beta"
titleBar.Font = Enum.Font.GothamBold
titleBar.TextSize = 13
titleBar.TextXAlignment = Enum.TextXAlignment.Left
titleBar.Parent = mainWindow

-- Sekme Cubugu
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -16, 0, 28)
tabBar.Position = UDim2.new(0, 8, 0, 36)
tabBar.BackgroundColor3 = Color3.fromRGB(22, 26, 35)
tabBar.BorderSizePixel = 0
tabBar.Parent = mainWindow
Instance.new("UICorner", tabBar).CornerRadius = UDim.new(0, 8)

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabLayout.Padding = UDim.new(0, 4)
tabLayout.Parent = tabBar

local pages = {}
local tabButtons = {}
local refreshUiValues

local function createPage(pageName)
	local sf = Instance.new("ScrollingFrame")
	sf.Name = pageName .. "Page"
	sf.Size = UDim2.new(1, -16, 1, -76)
	sf.Position = UDim2.new(0, 8, 0, 70)
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 3
	sf.CanvasSize = UDim2.new(0, 0, 0, 0)
	sf.Visible = false
	sf.Parent = mainWindow

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = sf

	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		sf.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 10)
	end)

	pages[pageName] = sf
	return sf
end

local function switchTab(tabName)
	for name, page in pairs(pages) do
		page.Visible = (name == tabName)
	end
	for name, btn in pairs(tabButtons) do
		local active = (name == tabName)
		btn.BackgroundColor3 = active and Color3.fromRGB(40, 125, 195) or Color3.fromRGB(30, 35, 46)
		btn.TextColor3 = active and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(175, 185, 200)
	end
	if tabName == "Ayarlar" and type(refreshUiValues) == "function" then
		refreshUiValues()
	end
end

local function addTab(labelText, pageName)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 68, 1, -4)
	btn.Position = UDim2.new(0, 0, 0, 2)
	btn.BackgroundColor3 = Color3.fromRGB(30, 35, 46)
	btn.TextColor3 = Color3.fromRGB(175, 185, 200)
	btn.Text = labelText
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 10
	btn.Parent = tabBar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

	tabButtons[pageName] = btn
	btn.MouseButton1Click:Connect(function()
		switchTab(pageName)
	end)
end

local movePage = createPage("Hareket")
local visualPage = createPage("Gorsel")
local combatPage = createPage("Combat")
local configPage = createPage("Ayarlar")

addTab("HAREKET", "Hareket")
addTab("GORSEL", "Gorsel")
addTab("COMBAT", "Combat")
addTab("AYARLAR", "Ayarlar")

local valueUpdaters = {}

local function addNumberRow(parent, labelText, stateKey, step, minVal, maxVal)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 34)
	row.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
	row.BorderSizePixel = 0
	row.Parent = parent
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 7)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.54, -8, 1, 0)
	lbl.Position = UDim2.new(0, 8, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.fromRGB(235, 240, 248)
	lbl.Text = labelText .. ": " .. tostring(state[stateKey])
	lbl.Font = Enum.Font.GothamSemibold
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row

	local minusBtn = Instance.new("TextButton")
	minusBtn.Size = UDim2.new(0, 28, 0, 24)
	minusBtn.Position = UDim2.new(0.56, 0, 0.5, -12)
	minusBtn.BackgroundColor3 = Color3.fromRGB(38, 44, 58)
	minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	minusBtn.Text = "-"
	minusBtn.Font = Enum.Font.GothamBold
	minusBtn.TextSize = 13
	minusBtn.Parent = row
	Instance.new("UICorner", minusBtn).CornerRadius = UDim.new(0, 5)

	local plusBtn = Instance.new("TextButton")
	plusBtn.Size = UDim2.new(0, 28, 0, 24)
	plusBtn.Position = UDim2.new(0.56, 34, 0.5, -12)
	plusBtn.BackgroundColor3 = Color3.fromRGB(38, 44, 58)
	plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	plusBtn.Text = "+"
	plusBtn.Font = Enum.Font.GothamBold
	plusBtn.TextSize = 13
	plusBtn.Parent = row
	Instance.new("UICorner", plusBtn).CornerRadius = UDim.new(0, 5)

	local function syncLabel()
		lbl.Text = labelText .. ": " .. tostring(state[stateKey])
	end

	valueUpdaters[stateKey] = syncLabel

	minusBtn.MouseButton1Click:Connect(function()
		local nextVal = (tonumber(state[stateKey]) or 0) - step
		if minVal and nextVal < minVal then nextVal = minVal end
		state[stateKey] = nextVal
		applyAllSettings()
		syncLabel()
	end)

	plusBtn.MouseButton1Click:Connect(function()
		local nextVal = (tonumber(state[stateKey]) or 0) + step
		if maxVal and nextVal > maxVal then nextVal = maxVal end
		state[stateKey] = nextVal
		applyAllSettings()
		syncLabel()
	end)
end

local function addToggleRow(parent, labelText, stateKey)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.BackgroundColor3 = Color3.fromRGB(26, 30, 40)
	btn.TextColor3 = Color3.fromRGB(240, 244, 250)
	btn.Text = labelText .. ": " .. (state[stateKey] and "ACIK" or "KAPALI")
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 11
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)

	local function syncToggle()
		local on = state[stateKey] == true
		btn.Text = labelText .. ": " .. (on and "ACIK" or "KAPALI")
		btn.BackgroundColor3 = on and Color3.fromRGB(34, 110, 76) or Color3.fromRGB(26, 30, 40)
	end

	valueUpdaters[stateKey] = syncToggle

	btn.MouseButton1Click:Connect(function()
		state[stateKey] = not state[stateKey]
		applyAllSettings()
		syncToggle()
	end)
end

-- Hareket Sekmesi
addNumberRow(movePage, "Speed", "speed", 4, 4, 250)
addNumberRow(movePage, "Jump", "jump", 10, 10, 300)
addNumberRow(movePage, "Fly Speed", "fly", 10, 10, 300)
addToggleRow(movePage, "Fly", "flyEnabled")
addNumberRow(movePage, "Gravity", "gravity", 15, 0, 500)
addNumberRow(movePage, "Size (%)", "size", 10, 25, 300)

-- Gorsel Sekmesi
addNumberRow(visualPage, "FOV", "fov", 5, 30, 120)
addNumberRow(visualPage, "Time", "time", 1, 0, 23)
addToggleRow(visualPage, "ESP", "espEnabled")
addNumberRow(visualPage, "ESP Range", "espRange", 100, 100, 5000)
addNumberRow(visualPage, "ESP Line", "espLine", 1, 1, 8)
addToggleRow(visualPage, "ESP Name", "espName")
addToggleRow(visualPage, "ESP Bone", "espBone")

-- Combat Sekmesi
addToggleRow(combatPage, "Aim Assist", "aimEnabled")
addNumberRow(combatPage, "Aim FOV", "aimFov", 20, 20, 600)
addNumberRow(combatPage, "Aim Smooth", "aimSmooth", 1, 1, 30)

-- Ayarlar / Config Sekmesi
local cfgBox = Instance.new("TextBox")
cfgBox.Size = UDim2.new(1, 0, 0, 32)
cfgBox.BackgroundColor3 = Color3.fromRGB(30, 35, 46)
cfgBox.TextColor3 = Color3.fromRGB(255, 255, 255)
cfgBox.PlaceholderText = "Config ismi yaz (orn: ranked)"
cfgBox.PlaceholderColor3 = Color3.fromRGB(135, 145, 162)
cfgBox.Text = ""
cfgBox.ClearTextOnFocus = false
cfgBox.Font = Enum.Font.Gotham
cfgBox.TextSize = 11
cfgBox.Parent = configPage
Instance.new("UICorner", cfgBox).CornerRadius = UDim.new(0, 7)

local cfgStatus = Instance.new("TextLabel")
cfgStatus.Size = UDim2.new(1, 0, 0, 18)
cfgStatus.BackgroundTransparency = 1
cfgStatus.TextColor3 = Color3.fromRGB(130, 220, 175)
cfgStatus.Text = "Durum: Hazir"
cfgStatus.Font = Enum.Font.GothamMedium
cfgStatus.TextSize = 10
cfgStatus.TextXAlignment = Enum.TextXAlignment.Left
cfgStatus.Parent = configPage

local btnRow1 = Instance.new("Frame")
btnRow1.Size = UDim2.new(1, 0, 0, 32)
btnRow1.BackgroundTransparency = 1
btnRow1.Parent = configPage

local saveCfgBtn = Instance.new("TextButton")
saveCfgBtn.Size = UDim2.new(0.49, 0, 1, 0)
saveCfgBtn.Position = UDim2.new(0, 0, 0, 0)
saveCfgBtn.BackgroundColor3 = Color3.fromRGB(32, 115, 76)
saveCfgBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
saveCfgBtn.Text = "Save Config"
saveCfgBtn.Font = Enum.Font.GothamBold
saveCfgBtn.TextSize = 11
saveCfgBtn.Parent = btnRow1
Instance.new("UICorner", saveCfgBtn).CornerRadius = UDim.new(0, 7)

local loadCfgBtn = Instance.new("TextButton")
loadCfgBtn.Size = UDim2.new(0.49, 0, 1, 0)
loadCfgBtn.Position = UDim2.new(0.51, 0, 0, 0)
loadCfgBtn.BackgroundColor3 = Color3.fromRGB(36, 90, 155)
loadCfgBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
loadCfgBtn.Text = "Load Config"
loadCfgBtn.Font = Enum.Font.GothamBold
loadCfgBtn.TextSize = 11
loadCfgBtn.Parent = btnRow1
Instance.new("UICorner", loadCfgBtn).CornerRadius = UDim.new(0, 7)

local btnRow2 = Instance.new("Frame")
btnRow2.Size = UDim2.new(1, 0, 0, 32)
btnRow2.BackgroundTransparency = 1
btnRow2.Parent = configPage

local delCfgBtn = Instance.new("TextButton")
delCfgBtn.Size = UDim2.new(0.49, 0, 1, 0)
delCfgBtn.Position = UDim2.new(0, 0, 0, 0)
delCfgBtn.BackgroundColor3 = Color3.fromRGB(138, 42, 48)
delCfgBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
delCfgBtn.Text = "Sil"
delCfgBtn.Font = Enum.Font.GothamBold
delCfgBtn.TextSize = 11
delCfgBtn.Parent = btnRow2
Instance.new("UICorner", delCfgBtn).CornerRadius = UDim.new(0, 7)

local resetCfgBtn = Instance.new("TextButton")
resetCfgBtn.Size = UDim2.new(0.49, 0, 1, 0)
resetCfgBtn.Position = UDim2.new(0.51, 0, 0, 0)
resetCfgBtn.BackgroundColor3 = Color3.fromRGB(62, 68, 82)
resetCfgBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
resetCfgBtn.Text = "Sifirla"
resetCfgBtn.Font = Enum.Font.GothamBold
resetCfgBtn.TextSize = 11
resetCfgBtn.Parent = btnRow2
Instance.new("UICorner", resetCfgBtn).CornerRadius = UDim.new(0, 7)

local savedListHolder = Instance.new("Frame")
savedListHolder.Size = UDim2.new(1, 0, 0, 88)
savedListHolder.BackgroundColor3 = Color3.fromRGB(22, 26, 35)
savedListHolder.BorderSizePixel = 0
savedListHolder.Parent = configPage
Instance.new("UICorner", savedListHolder).CornerRadius = UDim.new(0, 7)

local savedScroll = Instance.new("ScrollingFrame")
savedScroll.Size = UDim2.new(1, -8, 1, -8)
savedScroll.Position = UDim2.new(0, 4, 0, 4)
savedScroll.BackgroundTransparency = 1
savedScroll.BorderSizePixel = 0
savedScroll.ScrollBarThickness = 2
savedScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
savedScroll.Parent = savedListHolder

local savedLayout = Instance.new("UIListLayout")
savedLayout.Padding = UDim.new(0, 4)
savedLayout.Parent = savedScroll

local function rebuildSavedConfigs()
	for _, child in ipairs(savedScroll:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local names = listConfigs()
	for _, cfgName in ipairs(names) do
		local item = Instance.new("TextButton")
		item.Size = UDim2.new(1, -4, 0, 24)
		item.BackgroundColor3 = Color3.fromRGB(34, 39, 52)
		item.TextColor3 = Color3.fromRGB(240, 244, 250)
		item.Text = "  " .. cfgName
		item.Font = Enum.Font.GothamSemibold
		item.TextSize = 11
		item.TextXAlignment = Enum.TextXAlignment.Left
		item.Parent = savedScroll
		Instance.new("UICorner", item).CornerRadius = UDim.new(0, 5)

		item.MouseButton1Click:Connect(function()
			cfgBox.Text = cfgName
			local ok, used = loadConfig(cfgName)
			refreshUiValues()
			cfgStatus.Text = ok and ("Yuklendi: " .. used) or ("Bulunamadi: " .. used)
		end)
	end

	savedScroll.CanvasSize = UDim2.new(0, 0, 0, #names * 28)
end

refreshUiValues = function()
	for _, fn in pairs(valueUpdaters) do
		if type(fn) == "function" then
			fn()
		end
	end
	rebuildSavedConfigs()
end

saveCfgBtn.MouseButton1Click:Connect(function()
	local savedKey = saveConfig(cfgBox.Text)
	rebuildSavedConfigs()
	cfgStatus.Text = "Kaydedildi: " .. savedKey
end)

loadCfgBtn.MouseButton1Click:Connect(function()
	local ok, usedKey = loadConfig(cfgBox.Text)
	refreshUiValues()
	cfgStatus.Text = ok and ("Yuklendi: " .. usedKey) or ("Kayit yok: " .. usedKey)
end)

delCfgBtn.MouseButton1Click:Connect(function()
	local deletedKey = deleteConfig(cfgBox.Text)
	rebuildSavedConfigs()
	cfgStatus.Text = "Silindi: " .. deletedKey
end)

resetCfgBtn.MouseButton1Click:Connect(function()
	for k, v in pairs(DEFAULTS) do
		state[k] = v
	end
	state.flyEnabled = false
	state.espEnabled = false
	state.aimEnabled = false
	applyAllSettings()
	refreshUiValues()
	cfgStatus.Text = "Varsayilana sifirlandi"
end)

-- Fly Hareket Dongusu
local flyBodyVel
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	camera = workspace.CurrentCamera

	if state.flyEnabled and root and hum and camera then
		hum.PlatformStand = true
		if not flyBodyVel or not flyBodyVel.Parent then
			flyBodyVel = Instance.new("BodyVelocity")
			flyBodyVel.MaxForce = Vector3.new(1e5, 1e5, 1e5)
			flyBodyVel.Parent = root
		end
		flyBodyVel.Velocity = hum.MoveDirection * state.fly
	else
		if flyBodyVel then
			flyBodyVel:Destroy()
			flyBodyVel = nil
		end
		if hum and hum.PlatformStand then
			hum.PlatformStand = false
		end
	end
end)

player.CharacterAdded:Connect(function()
	task.wait(0.6)
	applyAllSettings()
end)

menuBtn.MouseButton1Click:Connect(function()
	mainWindow.Visible = not mainWindow.Visible
	if mainWindow.Visible then
		refreshUiValues()
	end
end)

switchTab("Hareket")
applyAllSettings()
refreshUiValues()
