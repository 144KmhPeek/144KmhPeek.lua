local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")

local player = Players.LocalPlayer
while not player do
	Players.PlayerAdded:Wait()
	player = Players.LocalPlayer
end

local TOGGLE_KEY = Enum.KeyCode.M

-- Menü butonunun resmi: Roblox'a yüklediğin resmin ID'sini yaz
-- Örnek: "rbxassetid://1234567890"  (boş bırakırsan yazı gösterir)
local MENU_IMAGE = "rbxassetid://88009437924535"

local function getGuiParent()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		pg = player:WaitForChild("PlayerGui", 10)
	end
	if pg then
		return pg
	end
	if typeof(gethui) == "function" then
		local ok, res = pcall(gethui)
		if ok and res then
			return res
		end
	end
	return game:GetService("CoreGui")
end

local guiParent = getGuiParent()

-- Ayarlar
local DEFAULTS = {
	speed = 17,
	jump = 50,
	fly = 50,
	cframeSpeed = 35,
	freeCamSpeed = 50,
	gravity = math.floor(workspace.Gravity + 0.5),
	fov = math.floor((workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView or 70) + 0.5),
	camSmooth = 10,
	size = 100, -- yüzde
	time = math.floor(Lighting.ClockTime + 0.5) % 25,
	espRange = 1000,
	espLine = 2,
	espName = 12,
	espBone = 2,
	aimFov = 140,
	aimSmooth = 5,
	hitboxSize = 6,
	spinSpeed = 25,
}
local LIMITS = {
	speed = { 0, 300 },
	jump = { 0, 300 },
	fly = { 10, 300 },
	cframeSpeed = { 5, 250 },
	freeCamSpeed = { 10, 250 },
	gravity = { 0, 400 },
	fov = { 30, 120 },
	camSmooth = { 1, 30 },
	size = { 20, 600 },
	time = { 0, 24 },
	espRange = { 50, 3000 },
	espLine = { 1, 8 },
	espName = { 8, 24 },
	espBone = { 1, 6 },
	aimFov = { 30, 500 },
	aimSmooth = { 1, 20 },
	hitboxSize = { 2, 30 },
	spinSpeed = { 5, 1000 },
}

local values = {}
for k, v in pairs(DEFAULTS) do
	values[k] = v
end

local touched = { speed = false, jump = false, fov = false, size = false, time = false }
local loopSpeed, loopJump, flying, cframeSpeedEnabled, walkOnWater = false, false, false, false, false
local noclip, infJump, clickTP = false, false, false
local antiAFK, freeCamEnabled = false, false
local thirdPerson = false
local camLockFov, noCamShake = false, false
local camOriginal = nil
local fullbright, fogOff = false, false
local fbOriginal, fogOriginal = nil, nil
local FB_COLOR = Color3.new(1, 1, 1)
local antiKnock = false

local esp = {
	highlight = false,
	names = false,
	dist = false,
	health = false,
	tracers = false,
	skeleton = false,
	team = false,
}
local espObjects = {}

local ESP_COLORS = {
	{ "Cyan", Color3.fromRGB(0, 220, 255) },
	{ "Red", Color3.fromRGB(255, 60, 60) },
	{ "Green", Color3.fromRGB(60, 255, 100) },
	{ "Yellow", Color3.fromRGB(255, 230, 60) },
	{ "Magenta", Color3.fromRGB(255, 60, 220) },
	{ "White", Color3.new(1, 1, 1) },
}
local espColorIndex = 1
local espColor = ESP_COLORS[1][2]

local R15_BONES = {
	{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
	{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
	{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
	{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}
local R6_BONES = {
	{ "Head", "Torso" },
	{ "Torso", "Left Arm" }, { "Torso", "Right Arm" },
	{ "Torso", "Left Leg" }, { "Torso", "Right Leg" },
}

local combat = {
	aimbot = false,
	showFov = true,
	wallCheck = false,
	teamCheck = false,
	headTarget = true,
	hitbox = false,
	spinbot = false,
	antiAim = false,
}

---------------------------------------------------------------------
-- KARAKTER, DÜNYA VE IŞINLANMA MANTIĞI
---------------------------------------------------------------------
local function getHumanoid()
	local char = player and player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function teleportRootToCFrame(targetCFrame)
	local char = player and player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = targetCFrame
	return true
end

local function applyStats()
	local hum = getHumanoid()
	if not hum then return end
	if touched.speed then
		hum.WalkSpeed = values.speed
	end
	if touched.jump then
		hum.UseJumpPower = true
		hum.JumpPower = values.jump
	end
end

local function applySize()
	local char = player and player.Character
	if not char then return end
	if not player:HasAppearanceLoaded() then
		player.CharacterAppearanceLoaded:Wait()
	end
	if char ~= player.Character or not char.Parent then return end
	pcall(function()
		char:ScaleTo(values.size / 100)
	end)
end

local function returnToSpawn()
	local spawnPoint = player and player.RespawnLocation
	if not spawnPoint then
		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("SpawnLocation") then
				spawnPoint = obj
				break
			end
		end
	end
	if not spawnPoint then
		warn("SpawnLocation bulunamadı")
		return
	end

	teleportRootToCFrame(spawnPoint.CFrame + Vector3.new(0, spawnPoint.Size.Y / 2 + 4, 0))
end

local function rejoinServer()
	local placeId = game.PlaceId
	local jobId = game.JobId
	if jobId and jobId ~= "" then
		pcall(function()
			TeleportService:TeleportToPlaceInstance(placeId, jobId, player)
		end)
	else
		pcall(function()
			TeleportService:Teleport(placeId, player)
		end)
	end
end

player.Idled:Connect(function()
	if not antiAFK then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.zero)
	end)
end)

local savedPositions = {}
local refreshTeleportUI = nil

local function saveCurrentPosition(customName)
	local char = player and player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local cleanName = customName and customName:gsub("^%s+", ""):gsub("%s+$", "") or ""
	if cleanName == "" then
		cleanName = "Pos " .. (#savedPositions + 1)
	end

	table.insert(savedPositions, {
		name = cleanName,
		cframe = root.CFrame,
	})
	if refreshTeleportUI then
		refreshTeleportUI()
	end
end

local function teleportToSavedIndex(index)
	local entry = savedPositions[index]
	if not entry then return end
	teleportRootToCFrame(entry.cframe + Vector3.new(0, 1.5, 0))
end

local function deleteSavedIndex(index)
	if not savedPositions[index] then return end
	table.remove(savedPositions, index)
	if refreshTeleportUI then
		refreshTeleportUI()
	end
end

local function teleportToPlayer(targetPlr)
	if not targetPlr or targetPlr == player then return end
	local myChar = player and player.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local targetChar = targetPlr.Character
	local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
	if not (myRoot and targetRoot) then return end

	local behindPos = targetRoot.Position - targetRoot.CFrame.LookVector * 4 + Vector3.new(0, 2, 0)
	teleportRootToCFrame(CFrame.lookAt(behindPos, targetRoot.Position))
end

local function enableThirdPerson()
	camOriginal = {
		mode = player.CameraMode,
		min = player.CameraMinZoomDistance,
		max = player.CameraMaxZoomDistance,
	}
	player.CameraMode = Enum.CameraMode.Classic
	player.CameraMaxZoomDistance = math.max(128, camOriginal.max)
	player.CameraMinZoomDistance = 12
	task.delay(0.15, function()
		if thirdPerson and player then
			player.CameraMinZoomDistance = 2
		end
	end)
end

local function disableThirdPerson()
	if camOriginal then
		player.CameraMode = camOriginal.mode
		player.CameraMinZoomDistance = camOriginal.min
		player.CameraMaxZoomDistance = camOriginal.max
		camOriginal = nil
	end
end

local freeCamConn = nil
local freeCamSavedType = nil
local freeCamSavedSubject = nil
local freeCamSavedCFrame = nil

local function stopFreeCam()
	if freeCamConn then
		freeCamConn:Disconnect()
		freeCamConn = nil
	end
	local hum = getHumanoid()
	if hum then
		hum.WalkSpeed = touched.speed and values.speed or 16
	end
	local cam = workspace.CurrentCamera
	if cam and freeCamSavedType then
		cam.CameraType = freeCamSavedType
		if freeCamSavedSubject then
			cam.CameraSubject = freeCamSavedSubject
		end
		if freeCamSavedCFrame then
			cam.CFrame = freeCamSavedCFrame
		end
	end
	freeCamSavedType = nil
	freeCamSavedSubject = nil
	freeCamSavedCFrame = nil
end

local function startFreeCam()
	stopFreeCam()
	local cam = workspace.CurrentCamera
	if not cam then return end

	freeCamSavedType = cam.CameraType
	freeCamSavedSubject = cam.CameraSubject
	freeCamSavedCFrame = cam.CFrame

	local hum = getHumanoid()
	if hum then
		hum.WalkSpeed = 0
	end

	cam.CameraType = Enum.CameraType.Scriptable
	local camPos = cam.CFrame.Position

	freeCamConn = RunService.RenderStepped:Connect(function(dt)
		local currentCam = workspace.CurrentCamera
		if not currentCam or not freeCamEnabled then return end
		currentCam.CameraType = Enum.CameraType.Scriptable

		local look = currentCam.CFrame.LookVector
		local right = currentCam.CFrame.RightVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		local flatRight = Vector3.new(right.X, 0, right.Z)

		local moveVec = Vector3.zero
		if hum and hum.MoveDirection.Magnitude > 0.01 then
			local m = hum.MoveDirection
			local f = flatLook.Magnitude > 0.01 and m:Dot(flatLook.Unit) or 0
			local r = flatRight.Magnitude > 0.01 and m:Dot(flatRight.Unit) or 0
			moveVec += look * f + right * r
		end

		if not UserInputService:GetFocusedTextBox() then
			if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
				moveVec += look
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
				moveVec -= look
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
				moveVec += right
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
				moveVec -= right
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
				moveVec += Vector3.yAxis
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
				moveVec -= Vector3.yAxis
			end
		end

		if moveVec.Magnitude > 1 then
			moveVec = moveVec.Unit
		end

		camPos += moveVec * values.freeCamSpeed * dt
		currentCam.CFrame = CFrame.lookAt(camPos, camPos + look)
	end)
end

local waterPart = nil
local waterLockY = nil

local function ensureWaterPart()
	if waterPart and waterPart.Parent then
		return waterPart
	end
	local p = Instance.new("Part")
	p.Name = "WalkOnWaterPlatform"
	p.Size = Vector3.new(24, 6, 24)
	p.Anchored = true
	p.CanCollide = true
	p.Transparency = 1
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = workspace
	waterPart = p
	return p
end

local function resetWaterPlatform()
	waterLockY = nil
	if waterPart then
		waterPart.Position = Vector3.new(0, -5000, 0)
	end
end

local function isWalkableSupport(part)
	if not (part and part:IsA("BasePart")) then return false end
	if not part.CanCollide then return false end
	if part.Transparency >= 0.95 then return false end
	return true
end

local function updateWalkOnWater(char, hum, root)
	if not (walkOnWater and not flying and not noclip and char and hum and root and hum.Health > 0) then
		resetWaterPlatform()
		return
	end

	local footY = root.Position.Y - (hum.HipHeight + 1.5)
	local rayOrigin = root.Position + Vector3.new(0, 1.5, 0)
	local rayDir = Vector3.new(0, -24, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, waterPart }
	params.IgnoreWater = false

	local result = workspace:Raycast(rayOrigin, rayDir, params)
	local hasSolidGroundBelow = result and result.Material ~= Enum.Material.Water and isWalkableSupport(result.Instance)

	if not hasSolidGroundBelow then
		local part = ensureWaterPart()
		if waterLockY == nil then
			if result and result.Material == Enum.Material.Water then
				waterLockY = math.min(footY, result.Position.Y)
			else
				waterLockY = footY
			end
		end

		part.CFrame = CFrame.new(root.Position.X, waterLockY - (part.Size.Y / 2), root.Position.Z)

		if root.Position.Y < waterLockY + 1.0 then
			if root.AssemblyLinearVelocity.Y < 0 then
				root.AssemblyLinearVelocity = Vector3.new(
					root.AssemblyLinearVelocity.X,
					0,
					root.AssemblyLinearVelocity.Z
				)
			end
		end
	else
		waterLockY = nil
		if waterPart then
			waterPart.Position = Vector3.new(0, -5000, 0)
		end
	end
end

local function enableFullbright()
	fbOriginal = {
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		GlobalShadows = Lighting.GlobalShadows,
	}
end

local function disableFullbright()
	if fbOriginal then
		for prop, value in pairs(fbOriginal) do
			Lighting[prop] = value
		end
		fbOriginal = nil
	end
end

local function enableFogOff()
	fogOriginal = { FogStart = Lighting.FogStart, FogEnd = Lighting.FogEnd }
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		fogOriginal.atm = atm
		fogOriginal.Density = atm.Density
		fogOriginal.Haze = atm.Haze
	end
end

local function disableFogOff()
	if fogOriginal then
		Lighting.FogStart = fogOriginal.FogStart
		Lighting.FogEnd = fogOriginal.FogEnd
		local atm = fogOriginal.atm
		if atm and atm.Parent then
			atm.Density = fogOriginal.Density
			atm.Haze = fogOriginal.Haze
		end
		fogOriginal = nil
	end
end

local function setKnockStates(enabled)
	local hum = getHumanoid()
	if not hum then return end
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, enabled)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, enabled)
end

local function uprightFix(root)
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.2 then
		local cam = workspace.CurrentCamera
		local camLook = cam and cam.CFrame.LookVector or Vector3.zAxis
		flat = Vector3.new(camLook.X, 0, camLook.Z)
	end
	local pos = root.Position + Vector3.new(0, 2, 0)
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(pos, pos + flat.Unit)
end

---------------------------------------------------------------------
-- ESP SİSTEMİ
---------------------------------------------------------------------
local espGui = Instance.new("ScreenGui")
espGui.Name = "ModMenuESP"
espGui.ResetOnSpawn = false
espGui.IgnoreGuiInset = true
espGui.DisplayOrder = 5
espGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
espGui.Parent = guiParent

local function makeLine()
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BorderSizePixel = 0
	line.BackgroundColor3 = espColor
	line.Visible = false
	line.Parent = espGui
	return line
end

local function setLine(line, from, to, thickness)
	local diff = to - from
	line.Size = UDim2.fromOffset(diff.Magnitude, thickness)
	line.Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
	line.Rotation = math.deg(math.atan2(diff.Y, diff.X))
	line.Visible = true
end

local function espActive()
	return esp.highlight or esp.names or esp.dist or esp.health or esp.tracers or esp.skeleton
end

local function destroyESP(plr)
	local obj = espObjects[plr]
	if not obj then return end
	obj.highlight:Destroy()
	obj.gui:Destroy()
	obj.line:Destroy()
	for _, bone in pairs(obj.bones) do
		bone:Destroy()
	end
	espObjects[plr] = nil
end

local function clearESP()
	for plr in pairs(espObjects) do
		destroyESP(plr)
	end
end

local function applyESPColor()
	for _, obj in pairs(espObjects) do
		obj.highlight.FillColor = espColor
		obj.highlight.OutlineColor = espColor
		obj.nameLabel.TextColor3 = espColor
		obj.line.BackgroundColor3 = espColor
		for _, bone in pairs(obj.bones) do
			bone.BackgroundColor3 = espColor
		end
	end
end

local function buildESP(plr, char, root)
	local old = espObjects[plr]
	local line, bones
	if old then
		line = old.line
		bones = old.bones
		old.highlight:Destroy()
		old.gui:Destroy()
	end
	line = line or makeLine()
	bones = bones or {}

	local highlight = Instance.new("Highlight")
	highlight.Adornee = char
	highlight.FillColor = espColor
	highlight.OutlineColor = espColor
	highlight.FillTransparency = 0.6
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = char

	local head = char:FindFirstChild("Head")
	local anchor = (head and head:IsA("BasePart")) and head or root
	local billboard = Instance.new("BillboardGui")
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(180, 44)
	billboard.StudsOffset = Vector3.new(0, (head and head.Size.Y or 1.5) + 0.65, 0)
	billboard.Parent = anchor

	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0, 2)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = billboard

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 14)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 12
	nameLabel.TextColor3 = espColor
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.LayoutOrder = 1
	nameLabel.Parent = billboard

	local healthBack = Instance.new("Frame")
	healthBack.Size = UDim2.fromOffset(48, 7)
	healthBack.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	healthBack.BorderSizePixel = 0
	healthBack.LayoutOrder = 2
	healthBack.Parent = billboard

	local healthFill = Instance.new("Frame")
	healthFill.Size = UDim2.fromScale(1, 1)
	healthFill.BackgroundColor3 = Color3.fromRGB(60, 255, 100)
	healthFill.BorderSizePixel = 0
	healthFill.ZIndex = 1
	healthFill.Parent = healthBack

	local healthText = Instance.new("TextLabel")
	healthText.Size = UDim2.fromScale(1, 1)
	healthText.BackgroundTransparency = 1
	healthText.Font = Enum.Font.GothamBold
	healthText.TextSize = 7
	healthText.TextColor3 = Color3.new(1, 1, 1)
	healthText.TextStrokeTransparency = 0.2
	healthText.Text = "100%"
	healthText.ZIndex = 2
	healthText.Parent = healthBack

	local obj = {
		char = char,
		highlight = highlight,
		gui = billboard,
		nameLabel = nameLabel,
		healthBack = healthBack,
		healthFill = healthFill,
		healthText = healthText,
		line = line,
		bones = bones,
	}
	espObjects[plr] = obj
	return obj
end

local function hideBones(obj)
	for _, bone in pairs(obj.bones) do
		bone.Visible = false
	end
end

local function hideESP(plr)
	local obj = espObjects[plr]
	if obj then
		obj.highlight.Enabled = false
		obj.gui.Enabled = false
		obj.line.Visible = false
		hideBones(obj)
	end
end

local function updateSkeleton(obj, char, cam)
	local bones = char:FindFirstChild("UpperTorso") and R15_BONES or R6_BONES
	for i, pair in ipairs(bones) do
		local a = char:FindFirstChild(pair[1])
		local b = char:FindFirstChild(pair[2])
		local drawn = false
		if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
			local pa = cam:WorldToViewportPoint(a.Position)
			local pb = cam:WorldToViewportPoint(b.Position)
			if pa.Z > 0 and pb.Z > 0 then
				if not obj.bones[i] then
					obj.bones[i] = makeLine()
				end
				setLine(obj.bones[i], Vector2.new(pa.X, pa.Y), Vector2.new(pb.X, pb.Y), values.espBone)
				drawn = true
			end
		end
		if not drawn and obj.bones[i] then
			obj.bones[i].Visible = false
		end
	end
end

local function updateESP(plr)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) or hum.Health <= 0 then
		hideESP(plr)
		return
	end

	local myRoot = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local dist = myRoot and (root.Position - myRoot.Position).Magnitude or 0

	local sameTeam = esp.team and plr.Team ~= nil and player and plr.Team == player.Team
	if sameTeam or dist > values.espRange then
		hideESP(plr)
		return
	end

	local obj = espObjects[plr]
	if not obj or obj.char ~= char then
		obj = buildESP(plr, char, root)
	end

	obj.highlight.Enabled = esp.highlight

	local nameSize = values.espName
	local text = ""
	if esp.names then
		text = plr.DisplayName
	end
	if esp.dist then
		text = (text ~= "" and text .. " " or "") .. "[" .. math.floor(dist) .. " m]"
	end
	obj.gui.Enabled = esp.names or esp.dist or esp.health
	obj.nameLabel.Visible = esp.names or esp.dist
	obj.nameLabel.Text = text
	obj.nameLabel.TextSize = nameSize
	obj.nameLabel.Size = UDim2.new(1, 0, 0, nameSize + 2)
	obj.healthBack.Visible = esp.health
	local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
	obj.healthFill.Size = UDim2.fromScale(ratio, 1)
	obj.healthFill.BackgroundColor3 = Color3.fromHSV(0.33 * ratio, 1, 1)
	obj.healthText.TextSize = 7
	obj.healthText.Text = math.floor(ratio * 100 + 0.5) .. "%"

	local cam = workspace.CurrentCamera

	if esp.tracers and cam then
		local pos, onScreen = cam:WorldToViewportPoint(root.Position)
		if onScreen then
			local vp = cam.ViewportSize
			setLine(obj.line, Vector2.new(vp.X / 2, vp.Y), Vector2.new(pos.X, pos.Y), values.espLine)
		else
			obj.line.Visible = false
		end
	else
		obj.line.Visible = false
	end

	if esp.skeleton and cam then
		updateSkeleton(obj, char, cam)
	else
		hideBones(obj)
	end
end

Players.PlayerRemoving:Connect(destroyESP)

---------------------------------------------------------------------
-- COMBAT SİSTEMİ (Aimbot, Hitbox Expander, Spinbot, Anti-Aim)
---------------------------------------------------------------------
local fovCircle = Instance.new("Frame")
fovCircle.Name = "AimFovCircle"
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.Position = UDim2.fromScale(0.5, 0.5)
fovCircle.Size = UDim2.fromOffset(values.aimFov * 2, values.aimFov * 2)
fovCircle.BackgroundTransparency = 1
fovCircle.Visible = false
fovCircle.Parent = espGui

local fovCorner = Instance.new("UICorner")
fovCorner.CornerRadius = UDim.new(1, 0)
fovCorner.Parent = fovCircle

local fovStroke = Instance.new("UIStroke")
fovStroke.Color = Color3.fromRGB(0, 220, 255)
fovStroke.Thickness = 1.5
fovStroke.Transparency = 0.25
fovStroke.Parent = fovCircle

local function isPartVisible(part, targetChar)
	local cam = workspace.CurrentCamera
	if not cam then return false end
	local origin = cam.CFrame.Position
	local direction = part.Position - origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player and player.Character, targetChar }
	local hit = workspace:Raycast(origin, direction, params)
	return hit == nil
end

local function getClosestTarget()
	local cam = workspace.CurrentCamera
	if not cam then return nil end

	local center = cam.ViewportSize / 2
	local bestPart = nil
	local bestDist = values.aimFov

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == player then continue end
		if combat.teamCheck and plr.Team ~= nil and player and plr.Team == player.Team then
			continue
		end

		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then continue end

		local part = combat.headTarget and char:FindFirstChild("Head")
			or char:FindFirstChild("HumanoidRootPart")
			or char:FindFirstChild("UpperTorso")
			or char:FindFirstChild("Torso")
		if not (part and part:IsA("BasePart")) then continue end

		local screenPos, onScreen = cam:WorldToViewportPoint(part.Position)
		if not onScreen or screenPos.Z <= 0 then continue end

		local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
		if dist <= bestDist then
			if not combat.wallCheck or isPartVisible(part, char) then
				bestDist = dist
				bestPart = part
			end
		end
	end

	return bestPart
end

local hitboxOriginal = setmetatable({}, { __mode = "k" })

local function restoreHitboxes()
	for part, data in pairs(hitboxOriginal) do
		if part and part.Parent then
			part.Size = data.size
			part.Transparency = data.transparency
			part.Material = data.material
			part.CanCollide = data.canCollide
		end
		hitboxOriginal[part] = nil
	end
end

local function updateHitboxes()
	if not combat.hitbox then return end
	local s = values.hitboxSize
	local targetSize = Vector3.new(s, s, s)

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == player then continue end
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then continue end

		local sameTeam = combat.teamCheck and plr.Team ~= nil and player and plr.Team == player.Team
		if not hum or hum.Health <= 0 or sameTeam then
			local orig = hitboxOriginal[root]
			if orig then
				root.Size = orig.size
				root.Transparency = orig.transparency
				root.Material = orig.material
				root.CanCollide = orig.canCollide
				hitboxOriginal[root] = nil
			end
			continue
		end

		if not hitboxOriginal[root] then
			hitboxOriginal[root] = {
				size = root.Size,
				transparency = root.Transparency,
				material = root.Material,
				canCollide = root.CanCollide,
			}
		end

		if root.Size ~= targetSize then
			root.Size = targetSize
			root.Transparency = 0.7
			root.Material = Enum.Material.ForceField
			root.CanCollide = false
		end
	end
end

---------------------------------------------------------------------
-- HAREKET, UÇMA, CFRAME SPEED, WALK ON WATER, NOCLIP VE IŞINLANMA
---------------------------------------------------------------------
local flyBV, flyBG, flyConn

local function stopFly()
	if flyConn then
		flyConn:Disconnect()
		flyConn = nil
	end
	if flyBV then
		flyBV:Destroy()
		flyBV = nil
	end
	if flyBG then
		flyBG:Destroy()
		flyBG = nil
	end
	local hum = getHumanoid()
	if hum then
		hum.PlatformStand = false
	end
end

local function startFly()
	stopFly()
	local char = player and player.Character
	local hum = getHumanoid()
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) then return end

	hum.PlatformStand = true

	flyBV = Instance.new("BodyVelocity")
	flyBV.MaxForce = Vector3.new(1e6, 1e6, 1e6)
	flyBV.Velocity = Vector3.zero
	flyBV.Parent = root

	flyBG = Instance.new("BodyGyro")
	flyBG.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
	flyBG.P = 1e4
	flyBG.CFrame = root.CFrame
	flyBG.Parent = root

	flyConn = RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam or not root.Parent or not flyBV then return end

		local look = cam.CFrame.LookVector
		local right = cam.CFrame.RightVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		local flatRight = Vector3.new(right.X, 0, right.Z)
		local move = hum.MoveDirection

		local f, r = 0, 0
		if flatLook.Magnitude > 0.01 then
			f = move:Dot(flatLook.Unit)
		end
		if flatRight.Magnitude > 0.01 then
			r = move:Dot(flatRight.Unit)
		end

		local dir = look * f + right * r

		if not UserInputService:GetFocusedTextBox() then
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) or hum.Jump then
				dir += Vector3.yAxis
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
				dir -= Vector3.yAxis
			end
		end

		if dir.Magnitude > 1 then
			dir = dir.Unit
		end

		flyBV.Velocity = dir * values.fly
		flyBG.CFrame = CFrame.new(root.Position, root.Position + look)
	end)
end

local function applyCFrameSpeed(dt, char, hum, root)
	if not (cframeSpeedEnabled and not flying and char and hum and root and hum.Health > 0) then
		return
	end
	local moveDir = hum.MoveDirection
	local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
	if flatMove.Magnitude < 0.05 then
		return
	end
	local dir = flatMove.Unit
	local extraSpeed = math.max(0, values.cframeSpeed - hum.WalkSpeed)
	if extraSpeed <= 0 then
		return
	end
	local stepVec = dir * extraSpeed * dt
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, waterPart }
	local hit = workspace:Raycast(root.Position, dir * (stepVec.Magnitude + 1.5), params)
	if hit then
		local allowedDist = math.max(0, hit.Distance - 1.5)
		stepVec = dir * math.min(stepVec.Magnitude, allowedDist)
	end
	if stepVec.Magnitude > 0.0001 then
		root.CFrame = root.CFrame + stepVec
	end
end

player.CharacterAdded:Connect(function(char)
	char:WaitForChild("Humanoid")
	char:WaitForChild("HumanoidRootPart")
	resetWaterPlatform()
	applyStats()
	if touched.size then
		task.spawn(applySize)
	end
	if antiKnock then
		setKnockStates(false)
	end
	if flying then
		startFly()
	end
	if freeCamEnabled then
		startFreeCam()
	end
end)

local noclipOriginal = setmetatable({}, { __mode = "k" })

local function restoreCollision()
	for part, original in pairs(noclipOriginal) do
		if part.Parent then
			part.CanCollide = original
		end
		noclipOriginal[part] = nil
	end
end

UserInputService.JumpRequest:Connect(function()
	if not infJump then return end
	local hum = getHumanoid()
	if hum then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)

local tapStart = {}

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		tapStart[input] = { pos = input.Position, time = os.clock() }
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local data = tapStart[input]
	tapStart[input] = nil
	if not data or not clickTP then return end
	if (input.Position - data.pos).Magnitude > 10 or os.clock() - data.time > 0.35 then
		return
	end

	local cam = workspace.CurrentCamera
	local char = player and player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (cam and root) then return end

	local ray = cam:ScreenPointToRay(input.Position.X, input.Position.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, waterPart }

	local result = workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
	if result then
		local rotation = root.CFrame - root.CFrame.Position
		root.CFrame = CFrame.new(result.Position + Vector3.new(0, 3, 0)) * rotation
	end
end)

---------------------------------------------------------------------
-- TEKLEŞTİRİLMİŞ RENDERSTEPPED VE HEARTBEAT DÖNGÜLERİ
---------------------------------------------------------------------
local spinAngle = 0
local jitterSide = 1

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if cam and (touched.fov or camLockFov) then
		local alpha = math.clamp(dt * values.camSmooth, 0.1, 1)
		if math.abs(cam.FieldOfView - values.fov) > 0.05 then
			cam.FieldOfView = cam.FieldOfView + (values.fov - cam.FieldOfView) * alpha
		end
	end

	if noCamShake and cam and not freeCamEnabled then
		local hum = getHumanoid()
		if hum and hum.CameraOffset.Magnitude > 0.01 then
			hum.CameraOffset = hum.CameraOffset:Lerp(Vector3.zero, math.clamp(dt * 15, 0, 1))
		end
	end

	if espActive() then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= player then
				updateESP(plr)
			end
		end
	elseif next(espObjects) then
		clearESP()
	end

	fovCircle.Size = UDim2.fromOffset(values.aimFov * 2, values.aimFov * 2)
	fovCircle.Visible = combat.aimbot and combat.showFov

	if combat.aimbot then
		local target = cam and getClosestTarget()
		if target then
			local goal = CFrame.lookAt(cam.CFrame.Position, target.Position)
			local alpha = math.clamp(dt * (22 - values.aimSmooth), 0.08, 1)
			cam.CFrame = cam.CFrame:Lerp(goal, alpha)
		end
	end
end)

RunService.Heartbeat:Connect(function(dt)
	local char = player and player.Character
	local hum = getHumanoid()
	local root = char and char:FindFirstChild("HumanoidRootPart")

	if thirdPerson then
		if player.CameraMode ~= Enum.CameraMode.Classic then
			player.CameraMode = Enum.CameraMode.Classic
		end
		if player.CameraMaxZoomDistance < 128 then
			player.CameraMaxZoomDistance = 128
		end
	end

	if touched.time and math.abs(Lighting.ClockTime - values.time) > 0.001 then
		Lighting.ClockTime = values.time
	end

	if fullbright then
		if Lighting.Brightness ~= 2 then Lighting.Brightness = 2 end
		if Lighting.Ambient ~= FB_COLOR then Lighting.Ambient = FB_COLOR end
		if Lighting.OutdoorAmbient ~= FB_COLOR then Lighting.OutdoorAmbient = FB_COLOR end
		if Lighting.GlobalShadows then Lighting.GlobalShadows = false end
	end

	if fogOff then
		if Lighting.FogEnd < 1e5 then
			Lighting.FogStart = 0
			Lighting.FogEnd = 1e6
		end
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if atm and (atm.Density ~= 0 or atm.Haze ~= 0) then
			atm.Density = 0
			atm.Haze = 0
		end
	end

	if hum then
		if freeCamEnabled then
			hum.WalkSpeed = 0
		else
			if loopSpeed and hum.WalkSpeed ~= values.speed then
				hum.WalkSpeed = values.speed
			end
		end
		if loopJump then
			if not hum.UseJumpPower then
				hum.UseJumpPower = true
			end
			if hum.JumpPower ~= values.jump then
				hum.JumpPower = values.jump
			end
		end
	end

	if not freeCamEnabled then
		applyCFrameSpeed(dt, char, hum, root)
	end
	updateWalkOnWater(char, hum, root)

	if antiKnock and not flying and hum and root and hum.Health > 0 then
		if hum.PlatformStand then
			hum.PlatformStand = false
		end
		local state = hum:GetState()
		if state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.Ragdoll then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
		if root.CFrame.UpVector.Y < 0.7 then
			uprightFix(root)
		end
	end

	updateHitboxes()

	if (combat.spinbot or combat.antiAim) and not flying and hum and root and hum.Health > 0 then
		hum.AutoRotate = false
		if combat.spinbot then
			spinAngle = (spinAngle + values.spinSpeed * 20 * dt) % 360
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(spinAngle), 0)
		elseif combat.antiAim then
			local cam = workspace.CurrentCamera
			local look = cam and cam.CFrame.LookVector or root.CFrame.LookVector
			local baseYaw = math.atan2(-look.X, -look.Z)
			jitterSide = -jitterSide
			local offset = math.rad(180 + jitterSide * 55)
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, baseYaw + offset, 0)
		end
	end
end)

RunService.Stepped:Connect(function()
	if not noclip then return end
	local char = player and player.Character
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			if noclipOriginal[part] == nil then
				noclipOriginal[part] = part.CanCollide
			end
			part.CanCollide = false
		end
	end
end)

---------------------------------------------------------------------
-- GUI YARDIMCILARI
---------------------------------------------------------------------
local CYAN = Color3.fromRGB(0, 220, 255)
local TEXT = Color3.fromRGB(200, 240, 255)
local BG = Color3.fromRGB(8, 22, 38)
local PANEL = Color3.fromRGB(12, 36, 58)
local OFF = Color3.fromRGB(30, 50, 70)
local ON = Color3.fromRGB(0, 170, 210)
local FONT = Enum.Font.GothamBold

local function new(class, props, parent)
	local obj = Instance.new(class)
	for k, v in pairs(props) do
		pcall(function()
			obj[k] = v
		end)
	end
	obj.Parent = parent
	return obj
end

local function corner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function stroke(parent, color, thickness)
	return new("UIStroke", {
		Color = color,
		Thickness = thickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch
end

local function nextOrder(page)
	local n = (page:GetAttribute("n") or 0) + 1
	page:SetAttribute("n", n)
	return n
end

---------------------------------------------------------------------
-- ANA PENCERE
---------------------------------------------------------------------
local CONFIG_FOLDER = "144KmhPeekConfigs"

local gui = new("ScreenGui", {
	Name = "ModMenu",
	ResetOnSpawn = false,
	DisplayOrder = 100,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, guiParent)

local toggleBtn = new("ImageButton", {
	Size = UDim2.fromOffset(52, 52),
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 10, 0.5, 0),
	BackgroundColor3 = Color3.fromRGB(30, 30, 40),
	Image = MENU_IMAGE,
	ScaleType = Enum.ScaleType.Crop,
	AutoButtonColor = true,
	ZIndex = 10,
}, gui)
corner(toggleBtn, 10)
stroke(toggleBtn, CYAN, 2)

if MENU_IMAGE == "" then
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		Text = "MENU",
		ZIndex = 11,
	}, toggleBtn)
end

local main = new("Frame", {
	Size = UDim2.fromOffset(400, 300),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.08,
	Visible = true,
	ZIndex = 5,
}, gui)
corner(main, 8)
stroke(main, CYAN, 2)

local mainScale = new("UIScale", {
	Scale = 1,
}, main)

local animToken = 0

local function tweenProp(obj, info, goal)
	local ok, tw = pcall(function()
		local t = TweenService:Create(obj, info, goal)
		t:Play()
		return t
	end)
	return ok and tw or nil
end

local function setMenuVisible(v)
	animToken += 1
	local token = animToken
	local openInfo = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local closeInfo = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

	if v then
		mainScale.Scale = 0.86
		main.Visible = true
		tweenProp(mainScale, openInfo, { Scale = 1 })
	else
		local closeTween = tweenProp(mainScale, closeInfo, { Scale = 0.88 })
		if closeTween then
			closeTween.Completed:Connect(function(playbackState)
				if playbackState == Enum.PlaybackState.Completed and token == animToken then
					main.Visible = false
					mainScale.Scale = 1
				end
			end)
		else
			main.Visible = false
		end
	end
end

local titleBar = new("Frame", {
	Size = UDim2.new(1, 0, 0, 36),
	BackgroundTransparency = 1,
}, main)

new("Frame", {
	Size = UDim2.new(1, -16, 0, 1),
	Position = UDim2.new(0, 8, 1, 0),
	BackgroundColor3 = CYAN,
	BackgroundTransparency = 0.6,
	BorderSizePixel = 0,
}, titleBar)

local dragArea = new("Frame", {
	Size = UDim2.new(1, -80, 1, 0),
	BackgroundTransparency = 1,
}, titleBar)

new("TextLabel", {
	Size = UDim2.new(1, -14, 1, 0),
	Position = UDim2.fromOffset(14, 0),
	BackgroundTransparency = 1,
	TextColor3 = CYAN,
	Font = FONT,
	TextSize = 18,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "144KmhPeek v1.2beta",
}, dragArea)

local minBtn = new("TextButton", {
	Size = UDim2.fromOffset(24, 24),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -38, 0.5, 0),
	BackgroundTransparency = 1,
	Text = "",
}, titleBar)
new("Frame", {
	Size = UDim2.fromOffset(12, 2),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 4),
	BackgroundColor3 = CYAN,
	BorderSizePixel = 0,
}, minBtn)

local maxBtn = new("TextButton", {
	Size = UDim2.fromOffset(24, 24),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -62, 0.5, 0),
	BackgroundTransparency = 1,
	Text = "",
}, titleBar)
local maxIcon = new("Frame", {
	Size = UDim2.fromOffset(11, 11),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
}, maxBtn)
stroke(maxIcon, CYAN, 2)

local closeBtn = new("TextButton", {
	Size = UDim2.fromOffset(30, 30),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -4, 0, 4),
	BackgroundColor3 = Color3.fromRGB(60, 10, 15),
	TextColor3 = Color3.fromRGB(255, 70, 80),
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	Text = "X",
	ZIndex = 12,
}, main)
corner(closeBtn, 15)
stroke(closeBtn, Color3.fromRGB(255, 70, 80), 2)

local body = new("Frame", {
	Size = UDim2.new(1, 0, 1, -36),
	Position = UDim2.fromOffset(0, 36),
	BackgroundTransparency = 1,
}, main)

local tabBar = new("ScrollingFrame", {
	Size = UDim2.new(1, -24, 0, 28),
	Position = UDim2.fromOffset(12, 6),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 0,
	ScrollingDirection = Enum.ScrollingDirection.X,
	AutomaticCanvasSize = Enum.AutomaticSize.X,
	CanvasSize = UDim2.new(),
}, body)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, tabBar)

local content = new("Frame", {
	Size = UDim2.new(1, -24, 1, -84),
	Position = UDim2.fromOffset(12, 40),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.5,
	ClipsDescendants = true,
}, body)
corner(content, 6)
stroke(content, CYAN, 1)

local footer = new("Frame", {
	Size = UDim2.new(1, -24, 0, 28),
	Position = UDim2.new(0, 12, 1, -34),
	BackgroundTransparency = 1,
}, body)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, footer)

local function createFooterButton(text, width, order, callback)
	local btn = new("TextButton", {
		Size = UDim2.fromOffset(width, 26),
		BackgroundColor3 = PANEL,
		TextColor3 = CYAN,
		Font = FONT,
		TextSize = 13,
		Text = text,
		LayoutOrder = order,
	}, footer)
	corner(btn, 4)
	stroke(btn, CYAN, 1)
	btn.MouseButton1Click:Connect(callback)
	return btn
end

---------------------------------------------------------------------
-- PENCERE SEÇENEKLERİ
---------------------------------------------------------------------
local minimized, maximized = false, false

local function updateSize(instant)
	local vp = gui.AbsoluteSize
	local vx = vp.X > 0 and vp.X or 1280
	local vy = vp.Y > 0 and vp.Y or 720
	local w, h = math.min(400, vx - 20), 300
	if maximized then
		w = math.min(620, vx - 20)
		h = math.min(360, vy - 20)
	end
	if minimized then
		h = 36
	end
	body.Visible = not minimized
	local targetSize = UDim2.fromOffset(w, h)
	if instant then
		main.Size = targetSize
	else
		tweenProp(main, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Size = targetSize,
		})
	end
end

minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	updateSize()
end)

maxBtn.MouseButton1Click:Connect(function()
	minimized = false
	maximized = not maximized
	updateSize()
end)

closeBtn.MouseButton1Click:Connect(function()
	setMenuVisible(false)
end)

local dragging = false
local dragStart, startPos

dragArea.InputBegan:Connect(function(input)
	if isPress(input) then
		dragging = true
		dragStart = input.Position
		startPos = main.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and isMove(input) then
		local delta = input.Position - dragStart
		main.Position = UDim2.new(
			startPos.X.Scale, startPos.X.Offset + delta.X,
			startPos.Y.Scale, startPos.Y.Offset + delta.Y
		)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if isPress(input) then
		dragging = false
	end
end)

---------------------------------------------------------------------
-- SEKME VE SATIR ELEMANLARI
---------------------------------------------------------------------
local tabs = {}
local firstTab = nil

local function selectTab(name)
	local tabInfo = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for tabName, tab in pairs(tabs) do
		local active = tabName == name
		tab.page.Visible = active
		if active then
			tab.page.CanvasPosition = Vector2.new(0, 0)
		end
		tweenProp(tab.btn, tabInfo, {
			BackgroundColor3 = active and ON or PANEL,
			BackgroundTransparency = active and 0.45 or 0,
			TextColor3 = active and Color3.new(1, 1, 1) or CYAN,
		})
	end
end

local function createTab(name)
	local btn = new("TextButton", {
		Size = UDim2.fromOffset(110, 26),
		BackgroundColor3 = PANEL,
		TextColor3 = CYAN,
		Font = FONT,
		TextSize = 14,
		Text = string.upper(name),
		LayoutOrder = #tabBar:GetChildren(),
	}, tabBar)
	corner(btn, 4)
	stroke(btn, CYAN, 1)

	local page = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = CYAN,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = false,
	}, content)
	new("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, page)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 14),
	}, page)

	tabs[name] = { btn = btn, page = page }
	btn.MouseButton1Click:Connect(function()
		selectTab(name)
	end)

	if not firstTab then
		firstTab = name
		selectTab(name)
	end
	return page
end

local function createHeader(page, text)
	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		TextColor3 = CYAN,
		Font = FONT,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = nextOrder(page),
	}, page)
end

local sliderSetters = {}
local toggleSetters = {}
local resetFns = {}

local function createSlider(page, key, labelText, onChange, onReset)
	local min, max = LIMITS[key][1], LIMITS[key][2]

	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(page),
	}, page)

	new("TextLabel", {
		Size = UDim2.new(1, -80, 0, 22),
		BackgroundTransparency = 1,
		TextColor3 = TEXT,
		Font = FONT,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = labelText,
	}, row)

	local box = new("TextBox", {
		Size = UDim2.fromOffset(64, 22),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		BackgroundColor3 = PANEL,
		TextColor3 = CYAN,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		Text = tostring(values[key]),
		ClearTextOnFocus = false,
	}, row)
	corner(box, 4)
	stroke(box, CYAN, 1)

	local hit = new("Frame", {
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.fromOffset(0, 26),
		BackgroundTransparency = 1,
		Active = true,
	}, row)

	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 8),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = OFF,
		BorderSizePixel = 0,
	}, hit)
	corner(bar, 4)

	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = CYAN,
		BorderSizePixel = 0,
	}, bar)
	corner(fill, 4)

	local knob = new("Frame", {
		Size = UDim2.fromOffset(16, 16),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, bar)
	corner(knob, 8)
	stroke(knob, CYAN, 2)

	local function set(v, silent)
		v = math.clamp(math.floor(v + 0.5), min, max)
		values[key] = v
		local rel = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(rel, 1)
		knob.Position = UDim2.fromScale(rel, 0.5)
		box.Text = tostring(v)
		if not silent and onChange then
			onChange(v)
		end
	end

	sliderSetters[key] = set

	local sliding = false

	local function updateFromX(x)
		local rel = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		set(min + (max - min) * rel)
	end

	hit.InputBegan:Connect(function(input)
		if isPress(input) then
			sliding = true
			updateFromX(input.Position.X)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if sliding and isMove(input) then
			updateFromX(input.Position.X)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			sliding = false
		end
	end)

	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then
			set(n)
		else
			box.Text = tostring(values[key])
		end
	end)

	set(values[key], true)
	table.insert(resetFns, function()
		set(DEFAULTS[key], true)
		if onReset then
			onReset()
		elseif onChange then
			onChange(values[key])
		end
	end)
	return set
end

local function createToggle(page, labelText, onChange, defaultOn, syncId)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(page),
	}, page)

	new("TextLabel", {
		Size = UDim2.new(1, -60, 1, 0),
		BackgroundTransparency = 1,
		TextColor3 = TEXT,
		Font = FONT,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = labelText,
	}, row)

	local track = new("TextButton", {
		Size = UDim2.fromOffset(44, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		BackgroundColor3 = defaultOn and ON or OFF,
		Text = "",
		AutoButtonColor = false,
	}, row)
	corner(track, 10)
	stroke(track, CYAN, 1)

	local knob = new("Frame", {
		Size = UDim2.fromOffset(14, 14),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = defaultOn and UDim2.new(0, 27, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, track)
	corner(knob, 7)

	local state = defaultOn or false
	local function set(on, silent)
		state = not not on
		track.BackgroundColor3 = state and ON or OFF
		knob.Position = state and UDim2.new(0, 27, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		if not silent and onChange then
			onChange(state)
		end
	end

	if syncId then
		toggleSetters[syncId] = set
	end

	track.MouseButton1Click:Connect(function()
		set(not state)
	end)
	return set
end

local function createButton(page, text, callback)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(page),
	}, page)

	local btn = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = PANEL,
		TextColor3 = CYAN,
		Font = FONT,
		TextSize = 14,
		Text = text,
	}, row)
	corner(btn, 4)
	stroke(btn, CYAN, 1)
	btn.MouseButton1Click:Connect(function()
		callback(btn)
	end)
	return btn
end

---------------------------------------------------------------------
-- SEKMELER
---------------------------------------------------------------------
local movement = createTab("Movement")
createHeader(movement, "Movement")

createSlider(movement, "speed", "Speed", function()
	touched.speed = true
	applyStats()
end)

createSlider(movement, "jump", "Jump", function()
	touched.jump = true
	applyStats()
end)

createSlider(movement, "gravity", "Gravity", function(v)
	workspace.Gravity = v
end)

createSlider(movement, "fly", "Fly Speed")

createToggle(movement, "Fly", function(on)
	flying = on
	if on then
		startFly()
	else
		stopFly()
	end
end, false, "flying")

createSlider(movement, "cframeSpeed", "CFrame Speed")

createToggle(movement, "CFrame Speed", function(on)
	cframeSpeedEnabled = on
end, false, "cframeSpeedEnabled")

createToggle(movement, "Walk on Water", function(on)
	walkOnWater = on
	if not on then
		resetWaterPlatform()
	end
end, false, "walkOnWater")

createToggle(movement, "Noclip", function(on)
	noclip = on
	if not on then
		restoreCollision()
	end
end, false, "noclip")

createToggle(movement, "Infinite Jump", function(on)
	infJump = on
end, false, "infJump")

createToggle(movement, "Click Teleport", function(on)
	clickTP = on
end, false, "clickTP")

createToggle(movement, "LoopSpeed", function(on)
	loopSpeed = on
	if on then
		touched.speed = true
		applyStats()
	end
end, false, "loopSpeed")

createToggle(movement, "LoopJump", function(on)
	loopJump = on
	if on then
		touched.jump = true
		applyStats()
	end
end, false, "loopJump")

local playerPage = createTab("Player")
createHeader(playerPage, "Player")

createSlider(playerPage, "fov", "FOV", function(v)
	touched.fov = true
	local cam = workspace.CurrentCamera
	if cam then
		cam.FieldOfView = v
	end
end)

createSlider(playerPage, "size", "Character Size (%)", function()
	touched.size = true
	task.spawn(applySize)
end)

createToggle(playerPage, "Anti Knockdown", function(on)
	antiKnock = on
	setKnockStates(not on)
end, false, "antiKnock")

createToggle(playerPage, "Anti-AFK", function(on)
	antiAFK = on
end, false, "antiAFK")

createToggle(playerPage, "Third Person", function(on)
	thirdPerson = on
	if on then
		enableThirdPerson()
	else
		disableThirdPerson()
	end
end, false, "thirdPerson")

createButton(playerPage, "RETURN TO SPAWN", returnToSpawn)

local teleportPage = createTab("Teleport")
createHeader(teleportPage, "Teleport")

createButton(teleportPage, "RETURN TO SPAWN", returnToSpawn)
createButton(teleportPage, "REJOIN SERVER", rejoinServer)

local saveRow = new("Frame", {
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundTransparency = 1,
	LayoutOrder = nextOrder(teleportPage),
}, teleportPage)

local posNameBox = new("TextBox", {
	Size = UDim2.new(1, -96, 1, 0),
	BackgroundColor3 = PANEL,
	TextColor3 = TEXT,
	PlaceholderText = "Position name...",
	PlaceholderColor3 = Color3.fromRGB(110, 165, 190),
	Font = FONT,
	TextSize = 14,
	Text = "",
	ClearTextOnFocus = false,
}, saveRow)
corner(posNameBox, 4)
stroke(posNameBox, CYAN, 1)

local savePosBtn = new("TextButton", {
	Size = UDim2.fromOffset(88, 30),
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	BackgroundColor3 = PANEL,
	TextColor3 = CYAN,
	Font = FONT,
	TextSize = 14,
	Text = "SAVE POS",
}, saveRow)
corner(savePosBtn, 4)
stroke(savePosBtn, CYAN, 1)

savePosBtn.MouseButton1Click:Connect(function()
	saveCurrentPosition(posNameBox.Text)
	posNameBox.Text = ""
end)

new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	TextColor3 = CYAN,
	Font = FONT,
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Saved Positions",
	LayoutOrder = nextOrder(teleportPage),
}, teleportPage)

local savedListHolder = new("Frame", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	LayoutOrder = nextOrder(teleportPage),
}, teleportPage)
new("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, savedListHolder)

local playerTpHeaderRow = new("Frame", {
	Size = UDim2.new(1, 0, 0, 22),
	BackgroundTransparency = 1,
	LayoutOrder = nextOrder(teleportPage),
}, teleportPage)

new("TextLabel", {
	Size = UDim2.new(1, -86, 1, 0),
	BackgroundTransparency = 1,
	TextColor3 = CYAN,
	Font = FONT,
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Player Teleport",
}, playerTpHeaderRow)

local refreshPlrBtn = new("TextButton", {
	Size = UDim2.fromOffset(80, 22),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, 0, 0.5, 0),
	BackgroundColor3 = PANEL,
	TextColor3 = CYAN,
	Font = FONT,
	TextSize = 12,
	Text = "REFRESH",
}, playerTpHeaderRow)
corner(refreshPlrBtn, 4)
stroke(refreshPlrBtn, CYAN, 1)

local playerListHolder = new("Frame", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	LayoutOrder = nextOrder(teleportPage),
}, teleportPage)
new("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, playerListHolder)

local function clearHolder(holder)
	for _, child in ipairs(holder:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function rebuildSavedPositions()
	clearHolder(savedListHolder)
	if #savedPositions == 0 then
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			TextColor3 = TEXT,
			Font = FONT,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "No saved positions yet.",
			LayoutOrder = 1,
		}, savedListHolder)
		return
	end

	for i, item in ipairs(savedPositions) do
		local itemRow = new("Frame", {
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundTransparency = 1,
			LayoutOrder = i,
		}, savedListHolder)

		local tpBtn = new("TextButton", {
			Size = UDim2.new(1, -34, 1, 0),
			BackgroundColor3 = PANEL,
			TextColor3 = CYAN,
			Font = FONT,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "  " .. item.name,
			ClipsDescendants = true,
		}, itemRow)
		corner(tpBtn, 4)
		stroke(tpBtn, CYAN, 1)
		tpBtn.MouseButton1Click:Connect(function()
			teleportToSavedIndex(i)
		end)

		local delBtn = new("TextButton", {
			Size = UDim2.fromOffset(28, 28),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			BackgroundColor3 = Color3.fromRGB(60, 10, 15),
			TextColor3 = Color3.fromRGB(255, 70, 80),
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			Text = "X",
		}, itemRow)
		corner(delBtn, 4)
		stroke(delBtn, Color3.fromRGB(255, 70, 80), 1)
		delBtn.MouseButton1Click:Connect(function()
			deleteSavedIndex(i)
		end)
	end
end

local function rebuildPlayerList()
	clearHolder(playerListHolder)
	local others = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			table.insert(others, plr)
		end
	end

	if #others == 0 then
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			TextColor3 = TEXT,
			Font = FONT,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "No other players in server.",
			LayoutOrder = 1,
		}, playerListHolder)
		return
	end

	for i, plr in ipairs(others) do
		local label = plr.DisplayName
		if plr.Name ~= plr.DisplayName then
			label = label .. " (@" .. plr.Name .. ")"
		end
		local btn = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundColor3 = PANEL,
			TextColor3 = CYAN,
			Font = FONT,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "  TP -> " .. label,
			ClipsDescendants = true,
			LayoutOrder = i,
		}, playerListHolder)
		corner(btn, 4)
		stroke(btn, CYAN, 1)
		btn.MouseButton1Click:Connect(function()
			teleportToPlayer(plr)
		end)
	end
end

refreshTeleportUI = function()
	rebuildSavedPositions()
	rebuildPlayerList()
end

refreshPlrBtn.MouseButton1Click:Connect(rebuildPlayerList)
Players.PlayerAdded:Connect(rebuildPlayerList)
Players.PlayerRemoving:Connect(rebuildPlayerList)
refreshTeleportUI()

local worldPage = createTab("World")
createHeader(worldPage, "World")

createSlider(worldPage, "time", "Time of Day (hour)", function(v)
	touched.time = true
	Lighting.ClockTime = v
end, function()
	touched.time = false
	Lighting.ClockTime = DEFAULTS.time
end)

createToggle(worldPage, "Fullbright", function(on)
	fullbright = on
	if on then
		enableFullbright()
	else
		disableFullbright()
	end
end, false, "fullbright")

createToggle(worldPage, "Fog Off", function(on)
	fogOff = on
	if on then
		enableFogOff()
	else
		disableFogOff()
	end
end, false, "fogOff")

createSlider(worldPage, "freeCamSpeed", "Free Cam Speed")

createToggle(worldPage, "Free Cam", function(on)
	freeCamEnabled = on
	if on then
		startFreeCam()
	else
		stopFreeCam()
	end
end, false, "freeCamEnabled")

local cameraPage = createTab("Camera")
createHeader(cameraPage, "Camera")

createToggle(cameraPage, "Lock FOV", function(on)
	camLockFov = on
	if on then
		touched.fov = true
	end
end, false, "camLockFov")

createToggle(cameraPage, "Reduce Camera Shake", function(on)
	noCamShake = on
end, false, "noCamShake")

createSlider(cameraPage, "camSmooth", "Camera Smoothing")

createButton(cameraPage, "RESET CAMERA", function()
	camLockFov = false
	noCamShake = false
	stopFreeCam()
	disableThirdPerson()
	if toggleSetters.camLockFov then toggleSetters.camLockFov(false, true) end
	if toggleSetters.noCamShake then toggleSetters.noCamShake(false, true) end
	if toggleSetters.freeCamEnabled then toggleSetters.freeCamEnabled(false, true) end
	if toggleSetters.thirdPerson then toggleSetters.thirdPerson(false, true) end

	local cam = workspace.CurrentCamera
	local hum = getHumanoid()
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		if hum then
			cam.CameraSubject = hum
		end
	end
end)

local combatPage = createTab("Combat")
createHeader(combatPage, "Combat")

createToggle(combatPage, "Aimbot (Camera Lock)", function(on)
	combat.aimbot = on
end, false, "combat.aimbot")

createToggle(combatPage, "Show FOV Circle", function(on)
	combat.showFov = on
end, true, "combat.showFov")

local targetPartBtn
local function syncTargetPartText()
	if targetPartBtn then
		targetPartBtn.Text = combat.headTarget and "AIM TARGET: HEAD" or "AIM TARGET: BODY"
	end
end

targetPartBtn = createButton(combatPage, "AIM TARGET: HEAD", function()
	combat.headTarget = not combat.headTarget
	syncTargetPartText()
end)

createToggle(combatPage, "Aim Wall Check", function(on)
	combat.wallCheck = on
end, false, "combat.wallCheck")

createToggle(combatPage, "Team Check", function(on)
	combat.teamCheck = on
end, false, "combat.teamCheck")

createSlider(combatPage, "aimFov", "Aim FOV")
createSlider(combatPage, "aimSmooth", "Aim Smoothness")

createToggle(combatPage, "Hitbox Expander", function(on)
	combat.hitbox = on
	if not on then
		restoreHitboxes()
	end
end, false, "combat.hitbox")

createSlider(combatPage, "hitboxSize", "Hitbox Size")

createToggle(combatPage, "Spinbot", function(on)
	combat.spinbot = on
	if not on and not combat.antiAim then
		local hum = getHumanoid()
		if hum then hum.AutoRotate = true end
	end
end, false, "combat.spinbot")

createToggle(combatPage, "Anti-Aim (Jitter)", function(on)
	combat.antiAim = on
	if not on and not combat.spinbot then
		local hum = getHumanoid()
		if hum then hum.AutoRotate = true end
	end
end, false, "combat.antiAim")

createSlider(combatPage, "spinSpeed", "Spin Speed")

local espPage = createTab("ESP")
createHeader(espPage, "ESP")

createToggle(espPage, "Highlight", function(on)
	esp.highlight = on
end, false, "esp.highlight")

createToggle(espPage, "Names", function(on)
	esp.names = on
end, false, "esp.names")

createToggle(espPage, "Distance", function(on)
	esp.dist = on
end, false, "esp.dist")

createToggle(espPage, "Health Bar", function(on)
	esp.health = on
end, false, "esp.health")

createToggle(espPage, "Tracers", function(on)
	esp.tracers = on
end, false, "esp.tracers")

createToggle(espPage, "Skeleton", function(on)
	esp.skeleton = on
end, false, "esp.skeleton")

createToggle(espPage, "Team Check (hide teammates)", function(on)
	esp.team = on
end, false, "esp.team")

createSlider(espPage, "espRange", "Max Distance")
createSlider(espPage, "espName", "Name Size")
createSlider(espPage, "espLine", "Tracer Thickness")
createSlider(espPage, "espBone", "Skeleton Thickness")

local colorBtn
local function syncColorBtnText()
	if colorBtn then
		colorBtn.Text = "COLOR: " .. string.upper(ESP_COLORS[espColorIndex][1])
	end
end

colorBtn = createButton(espPage, "COLOR: " .. string.upper(ESP_COLORS[1][1]), function()
	espColorIndex = espColorIndex % #ESP_COLORS + 1
	espColor = ESP_COLORS[espColorIndex][2]
	syncColorBtnText()
	applyESPColor()
end)

---------------------------------------------------------------------
-- VEHICLE MODÜLÜ
---------------------------------------------------------------------
local vehicleState = {
	chams = {
		enabled = false,
		key = nil,
		myCar = true,
		otherCars = false,
		style = "ForceField", -- "ForceField" | "Highlight"
		transparency = 0,
		myColorIndex = 1,
		myColor = Color3.fromRGB(130, 140, 255),
		otherColorIndex = 2,
		otherColor = Color3.fromRGB(255, 95, 85),
		maxDist = 300,
	},
	reverse = {
		enabled = false,
		key = nil,
		speed = 100,
	},
	omni = {
		enabled = false,
		key = nil,
		speed = 90,
		noseFollowsCamera = false,
		jumpEnabled = true,
		jumpPower = 60,
	},
	noclip = {
		enabled = false,
		key = nil,
	},
	handling = {
		customEnabled = false,
		key = nil,
		value = 10.0,
		slipEnabled = false,
		slipKey = nil,
		slip = 0.0,
	},
	fastCar = {
		enabled = false,
		key = nil,
		multiplier = 1.5,
	},
	fly = {
		enabled = false,
		key = nil,
		speed = 120,
	},
	boost = {
		enabled = false,
		key = Enum.KeyCode.LeftShift,
		mode = "Hold", -- "Hold" | "Toggle"
		speedMult = 3.0,
		topSpeedMult = 3.0,
		instantLaunch = true,
		launchSpeed = 200,
		launchBuildUp = 0.0,
		active = false,
		holdTime = 0,
	},
}

local VEH_PALETTE = {
	{ "INDIGO", Color3.fromRGB(130, 140, 255) },
	{ "CORAL", Color3.fromRGB(255, 95, 85) },
	{ "CYAN", Color3.fromRGB(0, 220, 255) },
	{ "GREEN", Color3.fromRGB(60, 255, 110) },
	{ "YELLOW", Color3.fromRGB(255, 225, 60) },
	{ "MAGENTA", Color3.fromRGB(255, 70, 220) },
	{ "WHITE", Color3.new(1, 1, 1) },
}

local vehKeyButtons = {}
local listeningKeyAction = nil

local function keyName(kc)
	return kc and kc.Name or "None"
end

local function getVehicleModelFromSeat(seat)
	if not seat then return nil end
	local cur = seat.Parent
	while cur and cur ~= workspace do
		if cur:IsA("Model") and cur.PrimaryPart then
			return cur
		end
		if cur:IsA("Model") then
			for _, d in ipairs(cur:GetDescendants()) do
				if d:IsA("VehicleSeat") or d:IsA("Seat") then
					return cur
				end
			end
		end
		cur = cur.Parent
	end
	return seat.Parent
end

local function getActiveVehicle()
	local hum = getHumanoid()
	if not hum then return nil, nil end
	local seat = hum.SeatPart
	if not seat or not (seat:IsA("VehicleSeat") or seat:IsA("Seat")) then
		return nil, nil
	end
	return getVehicleModelFromSeat(seat), seat
end

local function getVehicleParts(model)
	local parts = {}
	if not model then return parts end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	return parts
end

local chamsSavedParts = {}
local chamsHighlights = {}

local function restoreVehicleChams()
	for part, orig in pairs(chamsSavedParts) do
		if part and part.Parent then
			part.Material = orig.Material
			part.Color = orig.Color
			part.Transparency = orig.Transparency
		end
	end
	table.clear(chamsSavedParts)

	for model, hl in pairs(chamsHighlights) do
		if hl and hl.Parent then
			hl:Destroy()
		end
		chamsHighlights[model] = nil
	end
end

local function applyChamsToModel(model, color)
	if not model then return end
	local cfg = vehicleState.chams
	if cfg.style == "Highlight" then
		local hl = chamsHighlights[model]
		if not hl or not hl.Parent then
			hl = Instance.new("Highlight")
			hl.Name = "VehicleChamsHL"
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = model
			chamsHighlights[model] = hl
		end
		hl.FillColor = color
		hl.OutlineColor = color
		hl.FillTransparency = math.clamp(cfg.transparency, 0, 0.95)
		hl.OutlineTransparency = 0
	else
		for _, part in ipairs(getVehicleParts(model)) do
			if not chamsSavedParts[part] then
				chamsSavedParts[part] = {
					Material = part.Material,
					Color = part.Color,
					Transparency = part.Transparency,
				}
			end
			part.Material = Enum.Material.ForceField
			part.Color = color
			part.Transparency = math.clamp(cfg.transparency, 0, 0.95)
		end
	end
end

local function findClosestOtherVehicles(myModel, originPos, maxDist, limit)
	local candidates = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("VehicleSeat") and d.Occupant then
			local model = getVehicleModelFromSeat(d)
			if model and model ~= myModel and model.PrimaryPart then
				local dist = (model.PrimaryPart.Position - originPos).Magnitude
				if dist <= maxDist then
					table.insert(candidates, { model = model, dist = dist })
				end
			end
		end
	end
	table.sort(candidates, function(a, b) return a.dist < b.dist end)
	local out = {}
	for i = 1, math.min(limit, #candidates) do
		table.insert(out, candidates[i].model)
	end
	return out
end

local function updateVehicleChams(myModel, myRoot)
	local cfg = vehicleState.chams
	if not cfg.enabled then
		if next(chamsSavedParts) or next(chamsHighlights) then
			restoreVehicleChams()
		end
		return
	end

	local activeModels = {}
	if cfg.myCar and myModel then
		applyChamsToModel(myModel, cfg.myColor)
		activeModels[myModel] = true
	end

	if cfg.otherCars and myRoot then
		local others = findClosestOtherVehicles(myModel, myRoot.Position, cfg.maxDist, 8)
		for _, m in ipairs(others) do
			applyChamsToModel(m, cfg.otherColor)
			activeModels[m] = true
		end
	end

	for model, hl in pairs(chamsHighlights) do
		if not activeModels[model] then
			if hl and hl.Parent then hl:Destroy() end
			chamsHighlights[model] = nil
		end
	end
end

local handlingSaved = {}

local function restoreVehicleHandling()
	for seat, orig in pairs(handlingSaved) do
		if seat and seat.Parent then
			pcall(function()
				if orig.MaxSpeed then seat.MaxSpeed = orig.MaxSpeed end
				if orig.Torque then seat.Torque = orig.Torque end
				if orig.TurnSpeed then seat.TurnSpeed = orig.TurnSpeed end
			end)
		end
	end
	table.clear(handlingSaved)
end

local function applyVehicleHandling(model, seat)
	if not seat or not seat:IsA("VehicleSeat") then return end
	local h = vehicleState.handling
	if not handlingSaved[seat] then
		handlingSaved[seat] = {
			MaxSpeed = seat.MaxSpeed,
			Torque = seat.Torque,
			TurnSpeed = seat.TurnSpeed,
		}
	end

	if h.customEnabled then
		seat.TurnSpeed = math.clamp(h.value * 0.35, 0.2, 8)
		seat.Torque = math.clamp(h.value * 1.8, 2, 40)
	end

	if h.slipEnabled and model then
		local friction = math.clamp(1.0 - (h.slip / 10) * 0.85, 0.12, 1.0)
		for _, part in ipairs(getVehicleParts(model)) do
			if part.Name:lower():find("wheel") or part.Name:lower():find("tire") then
				part.CustomPhysicalProperties = PhysicalProperties.new(friction, 0.3, 0.5, 1, 1)
			end
		end
	end
end

local vehNoclipSaved = {}

local function restoreVehicleNoclip()
	for part, canCollide in pairs(vehNoclipSaved) do
		if part and part.Parent then
			part.CanCollide = canCollide
		end
	end
	table.clear(vehNoclipSaved)
end

local function applyVehicleNoclip(model)
	if not vehicleState.noclip.enabled or not model then
		if next(vehNoclipSaved) then restoreVehicleNoclip() end
		return
	end
	for _, part in ipairs(getVehicleParts(model)) do
		local isWheel = part.Name:lower():find("wheel") or part.Name:lower():find("tire")
		if not isWheel then
			if vehNoclipSaved[part] == nil then
				vehNoclipSaved[part] = part.CanCollide
			end
			part.CanCollide = false
		end
	end
end

local vehFlyBV, vehFlyBG

local function stopVehicleFlyMovers()
	if vehFlyBV then vehFlyBV:Destroy(); vehFlyBV = nil end
	if vehFlyBG then vehFlyBG:Destroy(); vehFlyBG = nil end
end

local function ensureVehicleFlyMovers(root)
	if not vehFlyBV or vehFlyBV.Parent ~= root then
		stopVehicleFlyMovers()
		vehFlyBV = Instance.new("BodyVelocity")
		vehFlyBV.Name = "VehFlyBV"
		vehFlyBV.MaxForce = Vector3.new(1e7, 1e7, 1e7)
		vehFlyBV.Velocity = Vector3.zero
		vehFlyBV.Parent = root

		vehFlyBG = Instance.new("BodyGyro")
		vehFlyBG.Name = "VehFlyBG"
		vehFlyBG.MaxTorque = Vector3.new(1e7, 1e7, 1e7)
		vehFlyBG.P = 1e4
		vehFlyBG.CFrame = root.CFrame
		vehFlyBG.Parent = root
	end
end

local function toggleVehicleFeature(name)
	local s = vehicleState[name]
	if not s then return end
	s.enabled = not s.enabled
	local sync = toggleSetters["veh." .. name]
	if sync then sync(s.enabled, true) end
	if name == "chams" and not s.enabled then restoreVehicleChams() end
	if name == "noclip" and not s.enabled then restoreVehicleNoclip() end
	if name == "fly" and not s.enabled then stopVehicleFlyMovers() end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	local kc = input.KeyCode

	if listeningKeyAction then
		local action = listeningKeyAction
		listeningKeyAction = nil
		local chosen = (kc == Enum.KeyCode.Escape or kc == Enum.KeyCode.Backspace) and nil or kc

		if action == "chams" then vehicleState.chams.key = chosen
		elseif action == "reverse" then vehicleState.reverse.key = chosen
		elseif action == "omni" then vehicleState.omni.key = chosen
		elseif action == "noclip" then vehicleState.noclip.key = chosen
		elseif action == "handling" then vehicleState.handling.key = chosen
		elseif action == "slip" then vehicleState.handling.slipKey = chosen
		elseif action == "fastCar" then vehicleState.fastCar.key = chosen
		elseif action == "fly" then vehicleState.fly.key = chosen
		elseif action == "boost" then vehicleState.boost.key = chosen
		end

		if vehKeyButtons[action] then
			vehKeyButtons[action].Text = keyName(chosen)
		end
		return
	end

	if vehicleState.boost.enabled and vehicleState.boost.key == kc then
		if vehicleState.boost.mode == "Toggle" then
			vehicleState.boost.active = not vehicleState.boost.active
		else
			vehicleState.boost.active = true
		end
	end

	if vehicleState.chams.key == kc then toggleVehicleFeature("chams") end
	if vehicleState.reverse.key == kc then toggleVehicleFeature("reverse") end
	if vehicleState.omni.key == kc then toggleVehicleFeature("omni") end
	if vehicleState.noclip.key == kc then toggleVehicleFeature("noclip") end
	if vehicleState.fastCar.key == kc then toggleVehicleFeature("fastCar") end
	if vehicleState.fly.key == kc then toggleVehicleFeature("fly") end
	if vehicleState.handling.key == kc then
		vehicleState.handling.customEnabled = not vehicleState.handling.customEnabled
		if not vehicleState.handling.customEnabled then restoreVehicleHandling() end
		if toggleSetters["veh.handling"] then toggleSetters["veh.handling"](vehicleState.handling.customEnabled, true) end
	end
	if vehicleState.handling.slipKey == kc then
		vehicleState.handling.slipEnabled = not vehicleState.handling.slipEnabled
		if toggleSetters["veh.slip"] then toggleSetters["veh.slip"](vehicleState.handling.slipEnabled, true) end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if vehicleState.boost.mode == "Hold" and input.KeyCode == vehicleState.boost.key then
			vehicleState.boost.active = false
			vehicleState.boost.holdTime = 0
		end
	end
end)

RunService.Heartbeat:Connect(function(dt)
	local model, seat = getActiveVehicle()
	local char = player and player.Character
	local root = (model and model.PrimaryPart) or (seat and seat:IsA("BasePart") and seat) or (char and char:FindFirstChild("HumanoidRootPart"))

	updateVehicleChams(model, root)

	if not (model and seat and root) then
		stopVehicleFlyMovers()
		return
	end

	applyVehicleHandling(model, seat)
	applyVehicleNoclip(model)

	local cam = workspace.CurrentCamera
	local throttle = seat:IsA("VehicleSeat") and seat.ThrottleFloat or 0
	local steer = seat:IsA("VehicleSeat") and seat.SteerFloat or 0

	if vehicleState.fly.enabled then
		ensureVehicleFlyMovers(root)
		local look = cam and cam.CFrame.LookVector or root.CFrame.LookVector
		local right = cam and cam.CFrame.RightVector or root.CFrame.RightVector
		local dir = (look * throttle) + (right * steer)
		if not UserInputService:GetFocusedTextBox() then
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
		end
		if dir.Magnitude > 1 then dir = dir.Unit end
		vehFlyBV.Velocity = dir * vehicleState.fly.speed
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude > 0.01 then
			vehFlyBG.MaxTorque = Vector3.new(1e7, 1e7, 1e7)
			vehFlyBG.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
		end
		return
	end

	if vehicleState.omni.enabled then
		ensureVehicleFlyMovers(root)
		local camCF = cam and cam.CFrame or root.CFrame
		local forward = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
		local right = Vector3.new(camCF.RightVector.X, 0, camCF.RightVector.Z)
		if forward.Magnitude > 0.01 then forward = forward.Unit end
		if right.Magnitude > 0.01 then right = right.Unit end

		local move = (forward * throttle) + (right * steer)
		if move.Magnitude > 1 then move = move.Unit end
		local vy = root.AssemblyLinearVelocity.Y
		if vehicleState.omni.jumpEnabled and not UserInputService:GetFocusedTextBox() and UserInputService:IsKeyDown(Enum.KeyCode.Space) then
			vy = math.max(vy, vehicleState.omni.jumpPower)
		end
		vehFlyBV.Velocity = Vector3.new(move.X * vehicleState.omni.speed, vy, move.Z * vehicleState.omni.speed)
		if vehicleState.omni.noseFollowsCamera and forward.Magnitude > 0.01 then
			vehFlyBG.MaxTorque = Vector3.new(1e7, 1e7, 1e7)
			vehFlyBG.CFrame = CFrame.lookAt(root.Position, root.Position + forward)
		else
			vehFlyBG.MaxTorque = Vector3.zero
		end
		return
	end

	stopVehicleFlyMovers()

	if vehicleState.reverse.enabled and throttle < -0.05 then
		local revDir = -root.CFrame.LookVector
		root.AssemblyLinearVelocity = Vector3.new(
			revDir.X * vehicleState.reverse.speed,
			root.AssemblyLinearVelocity.Y,
			revDir.Z * vehicleState.reverse.speed
		)
	end

	if vehicleState.fastCar.enabled and math.abs(throttle) > 0.05 then
		local v = root.AssemblyLinearVelocity
		local mult = 1 + (vehicleState.fastCar.multiplier - 1) * math.clamp(dt * 4, 0, 0.35)
		root.AssemblyLinearVelocity = Vector3.new(v.X * mult, v.Y, v.Z * mult)
	end

	if vehicleState.boost.enabled and vehicleState.boost.active then
		vehicleState.boost.holdTime += dt
		local fwd = root.CFrame.LookVector
		local targetSpeed = vehicleState.boost.launchSpeed * (vehicleState.boost.topSpeedMult / 3.0)
		if vehicleState.boost.instantLaunch and vehicleState.boost.holdTime <= 0.12 then
			root.AssemblyLinearVelocity = Vector3.new(fwd.X * vehicleState.boost.launchSpeed, root.AssemblyLinearVelocity.Y, fwd.Z * vehicleState.boost.launchSpeed)
		else
			local alpha = vehicleState.boost.launchBuildUp > 0 and math.clamp(dt / vehicleState.boost.launchBuildUp, 0, 1) or 1
			local cur = root.AssemblyLinearVelocity
			local goal = fwd * targetSpeed
			local blend = alpha * (vehicleState.boost.speedMult / 3.0)
			root.AssemblyLinearVelocity = Vector3.new(
				cur.X + (goal.X - cur.X) * blend,
				cur.Y,
				cur.Z + (goal.Z - cur.Z) * blend
			)
		end
	end
end)

local vehiclePage = createTab("Vehicle")
createHeader(vehiclePage, "Vehicle")

local function createKeybindRow(page, labelText, actionKey, initialCode)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, LayoutOrder = nextOrder(page) }, page)
	new("TextLabel", { Size = UDim2.new(0.55, 0, 1, 0), BackgroundTransparency = 1, TextColor3 = TEXT, Font = FONT, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Text = labelText }, row)
	local btn = new("TextButton", { Size = UDim2.fromOffset(110, 26), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), BackgroundColor3 = PANEL, TextColor3 = CYAN, Font = FONT, TextSize = 13, Text = keyName(initialCode) }, row)
	corner(btn, 4); stroke(btn, CYAN, 1)
	vehKeyButtons[actionKey] = btn
	btn.MouseButton1Click:Connect(function()
		listeningKeyAction = actionKey
		btn.Text = "Press key..."
	end)
end

local function createCustomSliderRow(page, labelText, minV, maxV, stepDec, initialVal, onChanged)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, LayoutOrder = nextOrder(page) }, page)
	local valLbl = new("TextLabel", { Size = UDim2.fromOffset(72, 20), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, TextColor3 = CYAN, Font = FONT, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, Text = string.format(stepDec and "%.2f" or "%.0f", initialVal) }, row)
	new("TextLabel", { Size = UDim2.new(1, -80, 0, 20), BackgroundTransparency = 1, TextColor3 = TEXT, Font = FONT, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Text = labelText }, row)
	local hit = new("Frame", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 24), BackgroundTransparency = 1, Active = true }, row)
	local bar = new("Frame", { Size = UDim2.new(1, 0, 0, 7), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = OFF, BorderSizePixel = 0 }, hit)
	corner(bar, 4)
	local rel0 = math.clamp((initialVal - minV) / (maxV - minV), 0, 1)
	local fill = new("Frame", { Size = UDim2.fromScale(rel0, 1), BackgroundColor3 = CYAN, BorderSizePixel = 0 }, bar)
	corner(fill, 4)
	local knob = new("Frame", { Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(rel0, 0.5), BackgroundColor3 = Color3.new(1, 1, 1) }, bar)
	corner(knob, 7)

	local draggingSlider = false
	local function setFromX(x)
		local rel = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		local v = minV + (maxV - minV) * rel
		if not stepDec then v = math.floor(v + 0.5) else v = math.floor(v * 100 + 0.5) / 100 end
		fill.Size = UDim2.fromScale((v - minV) / (maxV - minV), 1)
		knob.Position = UDim2.fromScale((v - minV) / (maxV - minV), 0.5)
		valLbl.Text = stepDec and string.format("%.2f", v) or tostring(v)
		onChanged(v)
	end
	hit.InputBegan:Connect(function(inp) if isPress(inp) then draggingSlider = true; setFromX(inp.Position.X) end end)
	UserInputService.InputChanged:Connect(function(inp) if draggingSlider and isMove(inp) then setFromX(inp.Position.X) end end)
	UserInputService.InputEnded:Connect(function(inp) if isPress(inp) then draggingSlider = false end end)
end

-- CAR CHAMS
createHeader(vehiclePage, "CAR CHAMS")
createToggle(vehiclePage, "Car Chams", function(on) vehicleState.chams.enabled = on; if not on then restoreVehicleChams() end end, false, "veh.chams")
createKeybindRow(vehiclePage, "Toggle Key", "chams", vehicleState.chams.key)
createToggle(vehiclePage, "My Car", function(on) vehicleState.chams.myCar = on; if not on then restoreVehicleChams() end end, true, "veh.myCar")
createToggle(vehiclePage, "Other Cars", function(on) vehicleState.chams.otherCars = on; if not on then restoreVehicleChams() end end, false, "veh.otherCars")
createButton(vehiclePage, "STYLE: FORCE FIELD", function(btn)
	vehicleState.chams.style = vehicleState.chams.style == "ForceField" and "Highlight" or "ForceField"
	btn.Text = "STYLE: " .. (vehicleState.chams.style == "ForceField" and "FORCE FIELD" or "HIGHLIGHT")
	restoreVehicleChams()
end)
createCustomSliderRow(vehiclePage, "Transparency", 0, 0.95, true, 0, function(v) vehicleState.chams.transparency = v end)
createButton(vehiclePage, "MY CAR COLOR: INDIGO", function(btn)
	vehicleState.chams.myColorIndex = vehicleState.chams.myColorIndex % #VEH_PALETTE + 1
	local entry = VEH_PALETTE[vehicleState.chams.myColorIndex]
	vehicleState.chams.myColor = entry[2]
	btn.Text = "MY CAR COLOR: " .. entry[1]
end)
createButton(vehiclePage, "OTHER CARS COLOR: CORAL", function(btn)
	vehicleState.chams.otherColorIndex = vehicleState.chams.otherColorIndex % #VEH_PALETTE + 1
	local entry = VEH_PALETTE[vehicleState.chams.otherColorIndex]
	vehicleState.chams.otherColor = entry[2]
	btn.Text = "OTHER CARS COLOR: " .. entry[1]
end)
createCustomSliderRow(vehiclePage, "Other Cars Distance (m)", 50, 1000, false, 300, function(v) vehicleState.chams.maxDist = v end)

-- FAST REVERSE
createHeader(vehiclePage, "FAST REVERSE")
createToggle(vehiclePage, "Fast Reverse", function(on) vehicleState.reverse.enabled = on end, false, "veh.reverse")
createKeybindRow(vehiclePage, "Toggle Key", "reverse", vehicleState.reverse.key)
createCustomSliderRow(vehiclePage, "Reverse Speed", 10, 300, false, 100, function(v) vehicleState.reverse.speed = v end)

-- CAR OMNI MOVEMENT
createHeader(vehiclePage, "CAR OMNI MOVEMENT")
createToggle(vehiclePage, "Car Omni Movement", function(on) vehicleState.omni.enabled = on; if not on then stopVehicleFlyMovers() end end, false, "veh.omni")
createKeybindRow(vehiclePage, "Toggle Key", "omni", vehicleState.omni.key)
createCustomSliderRow(vehiclePage, "Omni Speed", 10, 300, false, 90, function(v) vehicleState.omni.speed = v end)
createToggle(vehiclePage, "Nose Follows Camera", function(on) vehicleState.omni.noseFollowsCamera = on end, false, "veh.omniNose")
createToggle(vehiclePage, "Car Jump (Space)", function(on) vehicleState.omni.jumpEnabled = on end, true, "veh.omniJump")
createCustomSliderRow(vehiclePage, "Jump Power", 10, 250, false, 60, function(v) vehicleState.omni.jumpPower = v end)

-- CAR NOCLIP
createHeader(vehiclePage, "CAR NOCLIP")
createToggle(vehiclePage, "Car Noclip", function(on) vehicleState.noclip.enabled = on; if not on then restoreVehicleNoclip() end end, false, "veh.noclip")
createKeybindRow(vehiclePage, "Toggle Key", "noclip", vehicleState.noclip.key)

-- HANDLING
createHeader(vehiclePage, "HANDLING")
createToggle(vehiclePage, "Custom Handling", function(on) vehicleState.handling.customEnabled = on; if not on then restoreVehicleHandling() end end, false, "veh.handling")
createKeybindRow(vehiclePage, "Handling Key", "handling", vehicleState.handling.key)
createCustomSliderRow(vehiclePage, "Handling", 1, 20, true, 10.0, function(v) vehicleState.handling.value = v end)
createToggle(vehiclePage, "Custom Slip", function(on) vehicleState.handling.slipEnabled = on end, false, "veh.slip")
createKeybindRow(vehiclePage, "Slip Key", "slip", vehicleState.handling.slipKey)
createCustomSliderRow(vehiclePage, "Slip (0=Grip, 10=Drift)", 0, 10, true, 0.0, function(v) vehicleState.handling.slip = v end)

-- FAST CAR
createHeader(vehiclePage, "FAST CAR")
createToggle(vehiclePage, "Fast Car", function(on) vehicleState.fastCar.enabled = on end, false, "veh.fastCar")
createKeybindRow(vehiclePage, "Toggle Key", "fastCar", vehicleState.fastCar.key)
createCustomSliderRow(vehiclePage, "Speed Multiplier", 1.0, 5.0, true, 1.5, function(v) vehicleState.fastCar.multiplier = v end)

-- CAR FLY
createHeader(vehiclePage, "CAR FLY")
createToggle(vehiclePage, "Car Fly", function(on) vehicleState.fly.enabled = on; if not on then stopVehicleFlyMovers() end end, false, "veh.fly")
createKeybindRow(vehiclePage, "Toggle Key", "fly", vehicleState.fly.key)
createCustomSliderRow(vehiclePage, "Fly Speed", 20, 400, false, 120, function(v) vehicleState.fly.speed = v end)

-- CAR BOOST
createHeader(vehiclePage, "CAR BOOST")
createToggle(vehiclePage, "Car Boost", function(on) vehicleState.boost.enabled = on; if not on then vehicleState.boost.active = false end end, false, "veh.boost")
createKeybindRow(vehiclePage, "Boost Key", "boost", vehicleState.boost.key)
createButton(vehiclePage, "KEY MODE: HOLD", function(btn)
	vehicleState.boost.mode = vehicleState.boost.mode == "Hold" and "Toggle" or "Hold"
	btn.Text = "KEY MODE: " .. string.upper(vehicleState.boost.mode)
end)
createCustomSliderRow(vehiclePage, "Speed Multiplier", 1.0, 8.0, true, 3.0, function(v) vehicleState.boost.speedMult = v end)
createCustomSliderRow(vehiclePage, "Top Speed Multiplier", 1.0, 8.0, true, 3.0, function(v) vehicleState.boost.topSpeedMult = v end)
createToggle(vehiclePage, "Instant Launch", function(on) vehicleState.boost.instantLaunch = on end, true, "veh.instantLaunch")
createCustomSliderRow(vehiclePage, "Launch Speed", 50, 500, false, 200, function(v) vehicleState.boost.launchSpeed = v end)
createCustomSliderRow(vehiclePage, "Launch Build-up (s)", 0, 5, true, 0.0, function(v) vehicleState.boost.launchBuildUp = v end)

---------------------------------------------------------------------
-- CONFIG / SETTINGS SEKMESİ
---------------------------------------------------------------------
local memoryConfigs = {}
local rebuildConfigList = nil

local function hasFileIO()
	return typeof(writefile) == "function"
		and typeof(readfile) == "function"
		and typeof(isfile) == "function"
		and typeof(makefolder) == "function"
		and typeof(isfolder) == "function"
end

if hasFileIO() then
	pcall(function()
		if not isfolder(CONFIG_FOLDER) then
			makefolder(CONFIG_FOLDER)
		end
	end)
end

local function normalizeConfigName(raw)
	local s = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
	s = s:gsub("[^%w_%-]", "_")
	if s == "" then
		s = "default"
	end
	return s
end

local function serializeConfig()
	return {
		values = {
			speed = values.speed,
			jump = values.jump,
			fly = values.fly,
			cframeSpeed = values.cframeSpeed,
			freeCamSpeed = values.freeCamSpeed,
			gravity = values.gravity,
			fov = values.fov,
			camSmooth = values.camSmooth,
			size = values.size,
			time = values.time,
			espRange = values.espRange,
			espLine = values.espLine,
			espName = values.espName,
			espBone = values.espBone,
			aimFov = values.aimFov,
			aimSmooth = values.aimSmooth,
			hitboxSize = values.hitboxSize,
			spinSpeed = values.spinSpeed,
		},
		touched = {
			speed = touched.speed,
			jump = touched.jump,
			fov = touched.fov,
			size = touched.size,
			time = touched.time,
		},
		toggles = {
			flying = flying,
			cframeSpeedEnabled = cframeSpeedEnabled,
			walkOnWater = walkOnWater,
			noclip = noclip,
			infJump = infJump,
			clickTP = clickTP,
			loopSpeed = loopSpeed,
			loopJump = loopJump,
			antiKnock = antiKnock,
			antiAFK = antiAFK,
			freeCamEnabled = freeCamEnabled,
			thirdPerson = thirdPerson,
			camLockFov = camLockFov,
			noCamShake = noCamShake,
			fullbright = fullbright,
			fogOff = fogOff,
		},
		combat = {
			aimbot = combat.aimbot,
			showFov = combat.showFov,
			wallCheck = combat.wallCheck,
			teamCheck = combat.teamCheck,
			headTarget = combat.headTarget,
			hitbox = combat.hitbox,
			spinbot = combat.spinbot,
			antiAim = combat.antiAim,
		},
		esp = {
			highlight = esp.highlight,
			names = esp.names,
			dist = esp.dist,
			health = esp.health,
			tracers = esp.tracers,
			skeleton = esp.skeleton,
			team = esp.team,
		},
		espColorIndex = espColorIndex,
	}
end

local function applyLoadedConfig(cfg)
	if type(cfg) ~= "table" then return end

	if type(cfg.touched) == "table" then
		for k, v in pairs(cfg.touched) do
			if touched[k] ~= nil then
				touched[k] = not not v
			end
		end
	end

	if type(cfg.values) == "table" then
		for k, v in pairs(cfg.values) do
			if values[k] ~= nil and tonumber(v) then
				local min = LIMITS[k] and LIMITS[k][1] or -math.huge
				local max = LIMITS[k] and LIMITS[k][2] or math.huge
				values[k] = math.clamp(math.floor(tonumber(v) + 0.5), min, max)
				if sliderSetters[k] then
					sliderSetters[k](values[k], true)
				end
			end
		end
	end

	if type(cfg.espColorIndex) == "number" then
		espColorIndex = math.clamp(math.floor(cfg.espColorIndex), 1, #ESP_COLORS)
		espColor = ESP_COLORS[espColorIndex][2]
		syncColorBtnText()
		applyESPColor()
	end

	if type(cfg.combat) == "table" then
		for k, v in pairs(cfg.combat) do
			if combat[k] ~= nil then
				combat[k] = not not v
				if toggleSetters["combat." .. k] then
					toggleSetters["combat." .. k](combat[k], true)
				end
			end
		end
		syncTargetPartText()
		if not combat.hitbox then
			restoreHitboxes()
		end
	end

	if type(cfg.esp) == "table" then
		for k, v in pairs(cfg.esp) do
			if esp[k] ~= nil then
				esp[k] = not not v
				if toggleSetters["esp." .. k] then
					toggleSetters["esp." .. k](esp[k], true)
				end
			end
		end
	end

	if type(cfg.toggles) == "table" then
		local t = cfg.toggles
		if t.loopSpeed ~= nil then
			loopSpeed = not not t.loopSpeed
			if toggleSetters.loopSpeed then toggleSetters.loopSpeed(loopSpeed, true) end
		end
		if t.loopJump ~= nil then
			loopJump = not not t.loopJump
			if toggleSetters.loopJump then toggleSetters.loopJump(loopJump, true) end
		end
		if t.cframeSpeedEnabled ~= nil then
			cframeSpeedEnabled = not not t.cframeSpeedEnabled
			if toggleSetters.cframeSpeedEnabled then toggleSetters.cframeSpeedEnabled(cframeSpeedEnabled, true) end
		end
		if t.walkOnWater ~= nil then
			walkOnWater = not not t.walkOnWater
			if toggleSetters.walkOnWater then toggleSetters.walkOnWater(walkOnWater, true) end
			if not walkOnWater then resetWaterPlatform() end
		end
		if t.infJump ~= nil then
			infJump = not not t.infJump
			if toggleSetters.infJump then toggleSetters.infJump(infJump, true) end
		end
		if t.clickTP ~= nil then
			clickTP = not not t.clickTP
			if toggleSetters.clickTP then toggleSetters.clickTP(clickTP, true) end
		end
		if t.noclip ~= nil then
			noclip = not not t.noclip
			if toggleSetters.noclip then toggleSetters.noclip(noclip, true) end
			if not noclip then restoreCollision() end
		end
		if t.flying ~= nil then
			flying = not not t.flying
			if toggleSetters.flying then toggleSetters.flying(flying, true) end
			if flying then startFly() else stopFly() end
		end
		if t.antiKnock ~= nil then
			antiKnock = not not t.antiKnock
			if toggleSetters.antiKnock then toggleSetters.antiKnock(antiKnock, true) end
			setKnockStates(not antiKnock)
		end
		if t.antiAFK ~= nil then
			antiAFK = not not t.antiAFK
			if toggleSetters.antiAFK then toggleSetters.antiAFK(antiAFK, true) end
		end
		if t.freeCamEnabled ~= nil then
			freeCamEnabled = not not t.freeCamEnabled
			if toggleSetters.freeCamEnabled then toggleSetters.freeCamEnabled(freeCamEnabled, true) end
			if freeCamEnabled then startFreeCam() else stopFreeCam() end
		end
		if t.thirdPerson ~= nil then
			thirdPerson = not not t.thirdPerson
			if toggleSetters.thirdPerson then toggleSetters.thirdPerson(thirdPerson, true) end
			if thirdPerson then enableThirdPerson() else disableThirdPerson() end
		end
		if t.camLockFov ~= nil then
			camLockFov = not not t.camLockFov
			if toggleSetters.camLockFov then toggleSetters.camLockFov(camLockFov, true) end
		end
		if t.noCamShake ~= nil then
			noCamShake = not not t.noCamShake
			if toggleSetters.noCamShake then toggleSetters.noCamShake(noCamShake, true) end
		end
		if t.fullbright ~= nil then
			fullbright = not not t.fullbright
			if toggleSetters.fullbright then toggleSetters.fullbright(fullbright, true) end
			if fullbright then enableFullbright() else disableFullbright() end
		end
		if t.fogOff ~= nil then
			fogOff = not not t.fogOff
			if toggleSetters.fogOff then toggleSetters.fogOff(fogOff, true) end
			if fogOff then enableFogOff() else disableFogOff() end
		end
	end

	touched.speed = true
	touched.jump = true
	applyStats()

	if touched.size then
		task.spawn(applySize)
	end

	workspace.Gravity = values.gravity

	local cam = workspace.CurrentCamera
	if cam then
		touched.fov = true
		cam.FieldOfView = values.fov
	end

	touched.time = true
	Lighting.ClockTime = values.time

	if not (combat.spinbot or combat.antiAim) then
		local hum = getHumanoid()
		if hum then hum.AutoRotate = true end
	end
end

local function saveConfigProfile(rawName)
	local key = normalizeConfigName(rawName)
	local payload = serializeConfig()
	memoryConfigs[key] = payload
	if hasFileIO() then
		pcall(writefile, CONFIG_FOLDER .. "/" .. key .. ".json", HttpService:JSONEncode(payload))
	end
	return key
end

local function loadConfigProfile(rawName)
	local key = normalizeConfigName(rawName)
	local data = memoryConfigs[key]

	if not data and hasFileIO() then
		local path = CONFIG_FOLDER .. "/" .. key .. ".json"
		local ok, decoded = pcall(function()
			if isfile(path) then
				return HttpService:JSONDecode(readfile(path))
			end
			return nil
		end)
		if ok and type(decoded) == "table" then
			data = decoded
			memoryConfigs[key] = decoded
		end
	end

	if type(data) == "table" then
		applyLoadedConfig(data)
		return true, key
	end
	return false, key
end

local function deleteConfigProfile(rawName)
	local key = normalizeConfigName(rawName)
	memoryConfigs[key] = nil
	if hasFileIO() then
		local path = CONFIG_FOLDER .. "/" .. key .. ".json"
		if typeof(delfile) == "function" then
			pcall(function()
				if isfile(path) then
					delfile(path)
				end
			end)
		end
	end
	return key
end

local function listConfigProfiles()
	local names, seen = {}, {}
	for k in pairs(memoryConfigs) do
		seen[k] = true
		table.insert(names, k)
	end
	if hasFileIO() and typeof(listfiles) == "function" then
		local ok, files = pcall(listfiles, CONFIG_FOLDER)
		if ok and type(files) == "table" then
			for _, f in ipairs(files) do
				local n = tostring(f):match("([^/\\]+)%.json$")
				if n and not seen[n] then
					seen[n] = true
					table.insert(names, n)
				end
			end
		end
	end
	table.sort(names)
	return names
end

local settingsPage = createTab("Settings")
createHeader(settingsPage, "Config Manager")

local cfgNameRow = new("Frame", {
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundTransparency = 1,
	LayoutOrder = nextOrder(settingsPage),
}, settingsPage)

local cfgNameBox = new("TextBox", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = PANEL,
	TextColor3 = TEXT,
	PlaceholderText = "Config name (e.g. ranked)...",
	PlaceholderColor3 = Color3.fromRGB(110, 165, 190),
	Font = FONT,
	TextSize = 14,
	Text = "",
	ClearTextOnFocus = false,
}, cfgNameRow)
corner(cfgNameBox, 4)
stroke(cfgNameBox, CYAN, 1)

local cfgStatusLbl = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	TextColor3 = CYAN,
	Font = FONT,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = hasFileIO() and "Storage: File + Memory" or "Storage: Memory",
	LayoutOrder = nextOrder(settingsPage),
}, settingsPage)

local cfgBtnRow = new("Frame", {
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundTransparency = 1,
	LayoutOrder = nextOrder(settingsPage),
}, settingsPage)

local saveConfBtn = new("TextButton", {
	Size = UDim2.new(0.49, 0, 1, 0),
	Position = UDim2.fromScale(0, 0),
	BackgroundColor3 = PANEL,
	TextColor3 = CYAN,
	Font = FONT,
	TextSize = 13,
	Text = "SAVE CONF",
}, cfgBtnRow)
corner(saveConfBtn, 4)
stroke(saveConfBtn, CYAN, 1)

local loadConfBtn = new("TextButton", {
	Size = UDim2.new(0.49, 0, 1, 0),
	Position = UDim2.fromScale(0.51, 0),
	BackgroundColor3 = PANEL,
	TextColor3 = CYAN,
	Font = FONT,
	TextSize = 13,
	Text = "LOAD CONF",
}, cfgBtnRow)
corner(loadConfBtn, 4)
stroke(loadConfBtn, CYAN, 1)

local delConfBtn = createButton(settingsPage, "DELETE CONF", function()
	local deleted = deleteConfigProfile(cfgNameBox.Text)
	if rebuildConfigList then
		rebuildConfigList()
	end
	cfgStatusLbl.Text = "Deleted: " .. deleted
end)

new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	TextColor3 = CYAN,
	Font = FONT,
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Saved Configs",
	LayoutOrder = nextOrder(settingsPage),
}, settingsPage)

local cfgListHolder = new("Frame", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	LayoutOrder = nextOrder(settingsPage),
}, settingsPage)
new("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, cfgListHolder)

rebuildConfigList = function()
	clearHolder(cfgListHolder)
	local names = listConfigProfiles()
	if #names == 0 then
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			TextColor3 = TEXT,
			Font = FONT,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "No saved configs yet.",
			LayoutOrder = 1,
		}, cfgListHolder)
		return
	end

	for i, cfgName in ipairs(names) do
		local b = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundColor3 = PANEL,
			TextColor3 = CYAN,
			Font = FONT,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "  Load -> " .. cfgName,
			ClipsDescendants = true,
			LayoutOrder = i,
		}, cfgListHolder)
		corner(b, 4)
		stroke(b, CYAN, 1)
		b.MouseButton1Click:Connect(function()
			cfgNameBox.Text = cfgName
			local ok, used = loadConfigProfile(cfgName)
			cfgStatusLbl.Text = ok and ("Loaded: " .. used) or ("Not found: " .. used)
		end)
	end
end

saveConfBtn.MouseButton1Click:Connect(function()
	local savedKey = saveConfigProfile(cfgNameBox.Text)
	rebuildConfigList()
	cfgStatusLbl.Text = "Saved: " .. savedKey
end)

loadConfBtn.MouseButton1Click:Connect(function()
	local ok, usedKey = loadConfigProfile(cfgNameBox.Text)
	cfgStatusLbl.Text = ok and ("Loaded: " .. usedKey) or ("Not found: " .. usedKey)
end)

rebuildConfigList()

---------------------------------------------------------------------
-- ALT BUTONLAR VE MENÜ AÇ/KAPA
---------------------------------------------------------------------
createFooterButton("RESET DEFAULTS", 120, 1, function()
	freeCamEnabled = false
	stopFreeCam()
	if toggleSetters.freeCamEnabled then
		toggleSetters.freeCamEnabled(false, true)
	end
	walkOnWater = false
	resetWaterPlatform()
	if toggleSetters.walkOnWater then
		toggleSetters.walkOnWater(false, true)
	end
	camLockFov = false
	noCamShake = false
	if toggleSetters.camLockFov then toggleSetters.camLockFov(false, true) end
	if toggleSetters.noCamShake then toggleSetters.noCamShake(false, true) end

	-- Vehicle sıfırlama
	vehicleState.chams.enabled = false
	vehicleState.reverse.enabled = false
	vehicleState.omni.enabled = false
	vehicleState.noclip.enabled = false
	vehicleState.handling.customEnabled = false
	vehicleState.handling.slipEnabled = false
	vehicleState.fastCar.enabled = false
	vehicleState.fly.enabled = false
	vehicleState.boost.enabled = false
	vehicleState.boost.active = false
	restoreVehicleChams()
	restoreVehicleNoclip()
	restoreVehicleHandling()
	stopVehicleFlyMovers()
	for _, id in ipairs({ "veh.chams", "veh.reverse", "veh.omni", "veh.noclip", "veh.handling", "veh.slip", "veh.fastCar", "veh.fly", "veh.boost" }) do
		if toggleSetters[id] then toggleSetters[id](false, true) end
	end

	for _, fn in ipairs(resetFns) do
		fn()
	end
end)

createFooterButton("BACK", 60, 2, function()
	setMenuVisible(false)
end)

local function toggleMenu()
	setMenuVisible(not main.Visible)
end

local btnDragging, btnMoved = false, false
local btnDragStart, btnStartPos

toggleBtn.InputBegan:Connect(function(input)
	if isPress(input) then
		btnDragging = true
		btnMoved = false
		btnDragStart = input.Position
		btnStartPos = toggleBtn.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if btnDragging and isMove(input) then
		local delta = input.Position - btnDragStart
		if delta.Magnitude > 6 then
			btnMoved = true
		end
		if btnMoved then
			toggleBtn.Position = UDim2.new(
				btnStartPos.X.Scale, btnStartPos.X.Offset + delta.X,
				btnStartPos.Y.Scale, btnStartPos.Y.Offset + delta.Y
			)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if isPress(input) then
		btnDragging = false
	end
end)

toggleBtn.MouseButton1Click:Connect(function()
	if btnMoved then
		btnMoved = false
		return
	end
	toggleMenu()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == TOGGLE_KEY then
		toggleMenu()
	end
end)

updateSize(true)
main.Visible = true
mainScale.Scale = 1
