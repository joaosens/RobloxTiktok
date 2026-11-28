local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local SoundManager = require(ReplicatedStorage:WaitForChild("SoundManager"))

local MiddlewareClient = {}

local MAX_POLL_BACKOFF = GameConfig.MAX_POLL_BACKOFF or 10.0

local pollingStarted = false
local warnedHttpOff = false
local warnedOffline = false
local lastHttpStatusWarned: number? = nil
local consecutivePollFailures = 0

local stateReportInFlight = false
local pendingState: { [string]: any }? = nil

function MiddlewareClient.startPolling(onAction: (action: { [string]: any }) -> ())
	if pollingStarted then
		return
	end
	pollingStarted = true

	task.spawn(function()
		while true do
			local waitInterval = GameConfig.POLL_INTERVAL

			local ok, response = pcall(function()
				return HttpService:RequestAsync({
					Url = GameConfig.MIDDLEWARE_URL .. "/api/roblox/poll?timeout=0",
					Method = "GET",
				})
			end)

			if not ok then
				consecutivePollFailures += 1
				waitInterval = math.min(
					MAX_POLL_BACKOFF,
					GameConfig.POLL_INTERVAL * (2 ^ math.min(consecutivePollFailures, 4))
				)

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
			elseif not response.Success then
				consecutivePollFailures += 1
				waitInterval = math.min(
					MAX_POLL_BACKOFF,
					GameConfig.POLL_INTERVAL * (2 ^ math.min(consecutivePollFailures, 4))
				)

				if lastHttpStatusWarned ~= response.StatusCode then
					lastHttpStatusWarned = response.StatusCode
					warn(string.format(
						"[MiddlewareClient] Poll HTTP error %s: %s",
						tostring(response.StatusCode),
						tostring(response.StatusMessage)
					))
				end
			else
				consecutivePollFailures = 0
				warnedOffline = false
				lastHttpStatusWarned = nil

				local decodedOk, data = pcall(function()
					return HttpService:JSONDecode(response.Body)
				end)
				if decodedOk and type(data) == "table" then
					if type(data.volumes) == "table" then
						SoundManager.applyDynamicVolumes(data.volumes)
					end
					if type(data.actions) == "table" then
						for _, action in ipairs(data.actions) do
							local actionOk, actionErr = pcall(onAction, action)
							if not actionOk then
								warn(string.format(
									"[MiddlewareClient] Erro ao executar ação '%s': %s",
									tostring(if type(action) == "table" then action.action else "unknown"),
									tostring(actionErr)
								))
							end
						end
					end
				end
			end

			task.wait(waitInterval)
		end
	end)
end

function MiddlewareClient.reportState(state: { [string]: any })
	if stateReportInFlight then
		-- Coalesce to the most recent snapshot instead of spawning concurrent HTTP requests
		pendingState = state
		return
	end

	stateReportInFlight = true
	task.spawn(function()
		local currentState: { [string]: any }? = state
		while currentState ~= nil do
			local payloadToSend = currentState
			currentState = nil

			local ok, response = pcall(function()
				return HttpService:RequestAsync({
					Url = GameConfig.MIDDLEWARE_URL .. "/api/roblox/state",
					Method = "POST",
					Headers = {
						["Content-Type"] = "application/json",
					},
					Body = HttpService:JSONEncode(payloadToSend),
				})
			end)

			local sentOk = ok and type(response) == "table" and response.Success == true
			if sentOk and pendingState ~= nil then
				currentState = pendingState
				pendingState = nil
			else
				-- Drop stale coalesced snapshot when offline/failing to avoid retry stampede
				pendingState = nil
			end
		end

		stateReportInFlight = false
	end)
end

return MiddlewareClient
