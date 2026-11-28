local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local remotes = ReplicatedStorage:WaitForChild("BrainrotRemotes")
local simulateGiftEvent = remotes:WaitForChild("SimulateGiftEvent") :: RemoteEvent

local KEYBINDS = {
	{ key = Enum.KeyCode.One, label = "1", giftId = "rose", title = "Ramar (-75)", isHelp = false },
	{ key = Enum.KeyCode.Two, label = "2", giftId = "heart_me", title = "Patapim (+120)", isHelp = true },
	{ key = Enum.KeyCode.Three, label = "3", giftId = "corgi", title = "Lirili (-750)", isHelp = false },
	{ key = Enum.KeyCode.Four, label = "4", giftId = "doughnut", title = "Chimpanzini (+750)", isHelp = true },
	{ key = Enum.KeyCode.Five, label = "5", giftId = "galaxy", title = "Sahur (-2250 VIP)", isHelp = false },
	{ key = Enum.KeyCode.Six, label = "6", giftId = "universe", title = "Bombardino (+3000 VIP)", isHelp = true },
	{ key = Enum.KeyCode.Seven, label = "7", giftId = "finger_heart", title = "Trippi_Troppi (+150)", isHelp = true },
	{ key = Enum.KeyCode.Eight, label = "8", giftId = "ice_cream", title = "Tralalero (+250)", isHelp = true },
	{ key = Enum.KeyCode.Nine, label = "9", giftId = "gg", title = "Boneca (-100)", isHelp = false },
	{ key = Enum.KeyCode.Zero, label = "0", giftId = "money_gun", title = "Bombombini (-1250)", isHelp = false },
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local oldGui = playerGui:FindFirstChild("BrainrotGiftSimHud")
if oldGui then
	oldGui:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "BrainrotGiftSimHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 40
gui.Parent = playerGui

local container = Instance.new("Frame")
container.Name = "SimContainer"
container.AnchorPoint = Vector2.new(0, 1)
container.Position = UDim2.new(0, 14, 1, -14)
container.Size = UDim2.new(0, 224, 0, 294)
container.BackgroundColor3 = Color3.fromRGB(12, 14, 24)
container.BackgroundTransparency = 0.22
container.BorderSizePixel = 0
container.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = container

local stroke = Instance.new("UIStroke")
stroke.Thickness = 1.5
stroke.Color = Color3.fromRGB(80, 90, 130)
stroke.Transparency = 0.35
stroke.Parent = container

local header = Instance.new("TextLabel")
header.Size = UDim2.new(1, -12, 0, 20)
header.Position = UDim2.new(0, 6, 0, 4)
header.BackgroundTransparency = 1
header.Font = Enum.Font.GothamBold
header.TextSize = 11
header.TextXAlignment = Enum.TextXAlignment.Left
header.TextColor3 = Color3.fromRGB(190, 205, 245)
header.Text = "🎮 SIMULADOR (TECLAS 1–0)"
header.Parent = container

local rowButtons: { [string]: TextButton } = {}

local function triggerGift(giftId: string)
	simulateGiftEvent:FireServer(giftId)
	local btn = rowButtons[giftId]
	if btn then
		local origColor = btn.BackgroundColor3
		btn.BackgroundColor3 = Color3.fromRGB(255, 225, 95)
		btn.TextColor3 = Color3.fromRGB(15, 15, 20)
		task.delay(0.18, function()
			if btn.Parent then
				btn.BackgroundColor3 = origColor
				btn.TextColor3 = Color3.fromRGB(245, 245, 255)
			end
		end)
	end
end

for idx, item in ipairs(KEYBINDS) do
	local btn = Instance.new("TextButton")
	btn.Name = "SimBtn_" .. item.label
	btn.Position = UDim2.new(0, 6, 0, 24 + (idx - 1) * 23)
	btn.Size = UDim2.new(1, -12, 0, 20)
	btn.BackgroundColor3 = if item.isHelp
		then Color3.fromRGB(20, 75, 52)
		else Color3.fromRGB(82, 22, 38)
	btn.BackgroundTransparency = 0.15
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 11
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.TextColor3 = Color3.fromRGB(245, 245, 255)
	btn.Text = string.format(" [%s] %s", item.label, item.title)
	btn.Parent = container

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = btn

	btn.MouseButton1Click:Connect(function()
		triggerGift(item.giftId)
	end)

	rowButtons[item.giftId] = btn
end

local parasiteActive = false
local parasiteToken = 0
local parasiteSentCount = 0

local parasiteBtn = Instance.new("TextButton")
parasiteBtn.Name = "ParasiteToggleBtn"
parasiteBtn.Position = UDim2.new(0, 6, 0, 260)
parasiteBtn.Size = UDim2.new(1, -12, 0, 26)
parasiteBtn.BackgroundColor3 = Color3.fromRGB(68, 28, 105)
parasiteBtn.BackgroundTransparency = 0.08
parasiteBtn.BorderSizePixel = 0
parasiteBtn.Font = Enum.Font.GothamBlack
parasiteBtn.TextSize = 11
parasiteBtn.TextColor3 = Color3.fromRGB(245, 240, 255)
parasiteBtn.Text = "🦠 [P] TESTE PARASITA: OFF"
parasiteBtn.Parent = container

local parasiteCorner = Instance.new("UICorner")
parasiteCorner.CornerRadius = UDim.new(0, 6)
parasiteCorner.Parent = parasiteBtn

local HELP_GIFTS = { "heart_me", "finger_heart", "ice_cream", "doughnut", "universe" }
local SABOTAGE_GIFTS = { "rose", "gg", "corgi", "money_gun", "galaxy" }
local MOCK_DONORS = { "Parasita_1", "Troller_BR", "Anjo_Live", "Spammer_VIP" }

local function updateParasiteButton()
	if parasiteActive then
		parasiteBtn.BackgroundColor3 = Color3.fromRGB(32, 145, 72)
		parasiteBtn.Text = string.format("🦠 [P] PARASITA: ON (%d)", parasiteSentCount)
	else
		parasiteBtn.BackgroundColor3 = Color3.fromRGB(68, 28, 105)
		parasiteBtn.Text = "🦠 [P] TESTE PARASITA: OFF"
	end
end

local function fireMockGift(giftId: string, donor: string)
	parasiteSentCount += 1
	updateParasiteButton()
	simulateGiftEvent:FireServer(giftId, donor)
end

local function toggleParasiteMode()
	parasiteActive = not parasiteActive
	parasiteToken += 1
	local myToken = parasiteToken
	updateParasiteButton()

	if not parasiteActive then
		print("[GiftSimulator] Teste Parasita DESLIGADO.")
		return
	end

	print("[GiftSimulator] Teste Parasita LIGADO! Injetando presentes isolados e combos...")
	task.spawn(function()
		while parasiteActive and parasiteToken == myToken do
			local pattern = math.random(1, 4)
			local donor = MOCK_DONORS[math.random(1, #MOCK_DONORS)]
			if pattern == 1 then
				-- 1: Presente isolado do BEM
				fireMockGift(HELP_GIFTS[math.random(1, #HELP_GIFTS)], donor)
			elseif pattern == 2 then
				-- 2: Presente isolado do MAL
				fireMockGift(SABOTAGE_GIFTS[math.random(1, #SABOTAGE_GIFTS)], donor)
			elseif pattern == 3 then
				-- 3: Combo de Sabotagem (2 a 3 presentes seguidos do MAL)
				local burstCount = math.random(2, 3)
				for _ = 1, burstCount do
					if not parasiteActive or parasiteToken ~= myToken then
						break
					end
					fireMockGift(SABOTAGE_GIFTS[math.random(1, #SABOTAGE_GIFTS)], donor)
					task.wait(0.25)
				end
			else
				-- 4: Rajada mista (1 BEM + 1 MAL simultâneos para testar Fila Estrita)
				fireMockGift(HELP_GIFTS[math.random(1, #HELP_GIFTS)], donor)
				task.wait(0.20)
				if parasiteActive and parasiteToken == myToken then
					fireMockGift(SABOTAGE_GIFTS[math.random(1, #SABOTAGE_GIFTS)], MOCK_DONORS[math.random(1, #MOCK_DONORS)])
				end
			end

			local waitSec = 1.8 + math.random() * 1.4
			local waited = 0
			while waited < waitSec and parasiteActive and parasiteToken == myToken do
				task.wait(0.1)
				waited += 0.1
			end
		end
	end)
end

parasiteBtn.MouseButton1Click:Connect(toggleParasiteMode)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.P then
		toggleParasiteMode()
		return
	end
	for _, item in ipairs(KEYBINDS) do
		if input.KeyCode == item.key then
			triggerGift(item.giftId)
			break
		end
	end
end)
