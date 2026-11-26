# Roblox Studio Layer (Luau)

Os scripts desta pasta espelham diretamente a hierarquia inserida no `Place1` do Roblox Studio via MCP:

- `ReplicatedStorage/Shared/GameConfig.luau` -> `ReplicatedStorage.Shared.GameConfig` (`ModuleScript`)
- `ServerScriptService/SkyManager.luau` -> `ServerScriptService.SkyManager` (`ModuleScript`)
- `ServerScriptService/MapBuilder.luau` -> `ServerScriptService.MapBuilder` (`ModuleScript`)
- `ServerScriptService/ProtagonistAI.luau` -> `ServerScriptService.ProtagonistAI` (`ModuleScript`)
- `ServerScriptService/EffectsManager.luau` -> `ServerScriptService.EffectsManager` (`ModuleScript`)
- `ServerScriptService/MiddlewareClient.luau` -> `ServerScriptService.MiddlewareClient` (`ModuleScript`)
- `ServerScriptService/GameLoopManager.server.luau` -> `ServerScriptService.GameLoopManager` (`Script`)
- `StarterPlayer/StarterPlayerScripts/BroadcastCamera.client.luau` -> `StarterPlayer.StarterPlayerScripts.BroadcastCamera` (`LocalScript`)

## Requisito no Roblox Studio
Para que o jogo consulte `http://127.0.0.1:3001/api/roblox/poll`, ative **Allow HTTP Requests** em `Home -> Game Settings -> Security` (ou via `HttpService.HttpEnabled = true`).
