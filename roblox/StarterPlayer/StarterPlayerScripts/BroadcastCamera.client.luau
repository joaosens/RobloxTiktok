local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local camera = Workspace.CurrentCamera
local remotes = ReplicatedStorage:WaitForChild("BrainrotRemotes")
local broadcastEvent = remotes:WaitForChild("BroadcastEvent") :: RemoteEvent

local shakeIntensity = 0
local zoomBonus = 0

broadcastEvent.OnClientEvent:Connect(function(eventName: string, data: { [string]: any }?)
	if eventName == "CameraShake" and data then
		shakeIntensity = math.max(shakeIntensity, tonumber(data.intensity) or 0.5)
	elseif eventName == "TimeFreeze" and data then
		local dur = tonumber(data.duration) or 2.0
		zoomBonus = 8
		task.delay(dur, function()
			zoomBonus = 0
		end)
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local npc = Workspace:FindFirstChild("BrainrotProtagonist")
	local root = if npc then npc:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root or not camera then
		return
	end

	camera.CameraType = Enum.CameraType.Scriptable

	local offsetDistance = 20 - zoomBonus
	local desiredPos = root.Position + Vector3.new(12, 8.5, -offsetDistance)
	local lookTarget = root.Position + Vector3.new(0, 2.5, 4)

	if shakeIntensity > 0.01 then
		desiredPos += Vector3.new(
			(math.random() - 0.5) * shakeIntensity * 2,
			(math.random() - 0.5) * shakeIntensity * 2,
			(math.random() - 0.5) * shakeIntensity * 2
		)
		shakeIntensity = math.max(0, shakeIntensity - dt * 2.5)
	end

	local targetCFrame = CFrame.lookAt(desiredPos, lookTarget)
	camera.CFrame = camera.CFrame:Lerp(targetCFrame, math.clamp(dt * 8, 0, 1))
end)
