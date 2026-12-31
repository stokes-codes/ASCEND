--!strict
-- Who else is fighting, on this screen. The server writes every accepted move on the player (src/shared/Moves.luau).
-- This file only decides what is shown and when it ends. MoveShow draws it.
export type Move = { number: number, name: string, aim: vector }
-- Shows one move and returns what stops it. `ended` is false when the next move simply takes over.
export type Show = (character: Model, move: Move) -> (ended: boolean) -> ()

local function start(players: Players, me: Player, read: (value: any) -> Move?, show: Show)
    local here: { [Player]: boolean } = {}
    local last: { [Player]: number } = {}
    local stops: { [Player]: (ended: boolean) -> () } = {}

    local function stop(player: Player, ended: boolean)
        local current = stops[player]
        if current then
            stops[player] = nil
            current(ended)
        end
    end

    local function onMove(player: Player, isOld: boolean?)
        local move = read(player:GetAttribute("Move"))
        if not here[player] or not move or move.number == last[player] then
            return
        end
        last[player] = move.number
        stop(player, move.name == "End")
        local character = player.Character
        -- Both without a run are in the lobby together.
        if move.name == "End" or not character or player:GetAttribute("RunId") ~= me:GetAttribute("RunId") then
            return
        end
        -- Only a guard is still up when somebody arrives later.
        if not isOld or move.name == "Block" then
            stops[player] = show(character, move)
        end
    end

    local function onPlayer(player: Player)
        if player == me or here[player] then
            return
        end
        here[player] = true
        player:GetAttributeChangedSignal("Move"):Connect(function()
            onMove(player)
        end)
        player.CharacterRemoving:Connect(function()
            stop(player, true)
        end)
        onMove(player, true)
    end
    players.PlayerAdded:Connect(onPlayer)
    players.PlayerRemoving:Connect(function(player)
        here[player] = nil
        last[player] = nil
        stop(player, true)
    end)
    for _, player in players:GetPlayers() do
        onPlayer(player)
    end
end

return table.freeze({ start = start })
