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
container.Size = UDim2.new(0, 224, 0, 260)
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

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	for _, item in ipairs(KEYBINDS) do
		if input.KeyCode == item.key then
			triggerGift(item.giftId)
			break
		end
	end
end)
