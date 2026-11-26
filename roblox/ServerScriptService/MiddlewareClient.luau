local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local MiddlewareClient = {}

local warnedHttpOff = false
local warnedOffline = false

function MiddlewareClient.startPolling(onAction: (action: { [string]: any }) -> ())
	task.spawn(function()
		while true do
			local ok, response = pcall(function()
				return HttpService:RequestAsync({
					Url = GameConfig.MIDDLEWARE_URL .. "/api/roblox/poll?timeout=0",
					Method = "GET",
				})
			end)

			if not ok then
				local msg = tostring(response)
				if string.find(msg, "Http requests are not enabled") then
					if not warnedHttpOff then
						warnedHttpOff = true
						warn("[MiddlewareClient] HTTP Requests desabilitado! Ative em Game Settings -> Security -> Allow HTTP Requests.")
					end
				elseif not warnedOffline then
					warnedOffline = true
					warn("[MiddlewareClient] Middleware offline em " .. GameConfig.MIDDLEWARE_URL .. " (tentando reconectar...)")
				end
			elseif response.Success then
				warnedOffline = false
				local decodedOk, data = pcall(function()
					return HttpService:JSONDecode(response.Body)
				end)
				if decodedOk and type(data) == "table" and type(data.actions) == "table" then
					for _, action in ipairs(data.actions) do
						onAction(action)
					end
				end
			end

			task.wait(GameConfig.POLL_INTERVAL)
		end
	end)
end

function MiddlewareClient.reportState(state: { [string]: any })
	task.spawn(function()
		pcall(function()
			HttpService:RequestAsync({
				Url = GameConfig.MIDDLEWARE_URL .. "/api/roblox/state",
				Method = "POST",
				Headers = {
					["Content-Type"] = "application/json",
				},
				Body = HttpService:JSONEncode(state),
			})
		end)
	end)
end

return MiddlewareClient
