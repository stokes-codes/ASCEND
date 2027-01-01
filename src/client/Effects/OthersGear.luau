--!strict
-- The armor and the sword of everybody else, on this screen. The server writes what they wear on the player.
-- The own body belongs to GearController, because a chest scene undresses it for a moment.
export type Body = {
    hasLimbs: (character: Model) -> boolean,
    dress: (character: Model, armorId: string?) -> (),
    hold: (character: Model, swordId: string?) -> (),
    -- Runs an act after everything that happens now. Several changes at once are one new outfit.
    later: (act: () -> ()) -> (),
}

local function start(players: Players, me: Player, body: Body)
    local here: { [Player]: boolean } = {}
    -- What listens to the body somebody has now.
    local links: { [Player]: RBXScriptConnection } = {}
    local waiting: { [Player]: boolean } = {}

    local function worn(player: Player, name: string): string?
        local id = player:GetAttribute(name)
        return if type(id) == "string" then id else nil
    end

    local function refresh(player: Player)
        if waiting[player] then
            return
        end
        waiting[player] = true
        body.later(function()
            waiting[player] = nil
            local character = player.Character
            if here[player] and character and body.hasLimbs(character) then
                body.dress(character, worn(player, "WornArmor"))
                body.hold(character, worn(player, "WornSword"))
            end
        end)
    end

    local function unlink(player: Player)
        if links[player] then
            links[player]:Disconnect()
            links[player] = nil
        end
    end

    local function onCharacter(player: Player, character: Model)
        -- Late news of a body that is already replaced.
        if player.Character ~= character then
            return
        end
        unlink(player)
        -- A new body arrives part by part. Armor and swords are models, so they do not start this again.
        links[player] = character.ChildAdded:Connect(function(child)
            if child:IsA("BasePart") then
                refresh(player)
            end
        end)
        refresh(player)
    end

    local function onPlayer(player: Player)
        if player == me or here[player] then
            return
        end
        here[player] = true
        for _, name in { "WornArmor", "WornSword" } do
            player:GetAttributeChangedSignal(name):Connect(function()
                refresh(player)
            end)
        end
        player.CharacterAdded:Connect(function(character)
            onCharacter(player, character)
        end)
        -- The player's own look can change the size of the body after that.
        player.CharacterAppearanceLoaded:Connect(function()
            refresh(player)
        end)
        if player.Character then
            onCharacter(player, player.Character)
        end
    end
    players.PlayerAdded:Connect(onPlayer)
    players.PlayerRemoving:Connect(function(player)
        here[player] = nil
        unlink(player)
    end)
    for _, player in players:GetPlayers() do
        onPlayer(player)
    end
end

return table.freeze({ start = start })
