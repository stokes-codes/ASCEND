--!strict
-- Lets your own body drop with real physics. Your client already simulates your character, so no server is involved.
-- Nothing is put back: the server brings a new character two seconds later.
-- Degrees a joint may bend, for bodies that bring no ball joints of their own.
local BEND = 60
-- Radians per second the body tips over in the direction of the throw.
local TUMBLE = 5

local function noCollision(parent: BasePart, first: BasePart, second: BasePart)
    local pair = Instance.new("NoCollisionConstraint")
    pair.Part0 = first
    pair.Part1 = second
    pair.Parent = parent
end

-- An older body is held by Motor6Ds only. This puts a ball joint where the motor was.
local function addBall(motor: Motor6D, first: BasePart, second: BasePart)
    local from, to = Instance.new("Attachment"), Instance.new("Attachment")
    from.CFrame = motor.C0
    to.CFrame = motor.C1
    from.Parent = first
    to.Parent = second
    local ball = Instance.new("BallSocketConstraint")
    ball.Attachment0 = from
    ball.Attachment1 = to
    ball.LimitsEnabled = true
    ball.UpperAngle = BEND
    ball.Parent = second
end

local function drop(character: Model, root: BasePart, humanoid: Humanoid, velocity: Vector3)
    -- Without this a loose neck counts as a death.
    humanoid.RequiresNeck = false
    humanoid.AutoRotate = false
    humanoid:ChangeState(Enum.HumanoidStateType.Physics)
    for _, item in character:GetDescendants() do
        -- The root stays fixed to the hip, so the camera and the server follow the body.
        if item.Name == "Root" or not (item:IsA("Motor6D") or item:IsA("AnimationConstraint")) then
            continue
        end
        local joint = item :: any
        local first: BasePart?, second: BasePart? = joint.Part0, joint.Part1
        if not first or not second or first == root then
            continue
        end
        if item:IsA("Motor6D") then
            addBall(item, first, second)
        end
        joint.Enabled = false
        noCollision(second, first, second)
    end
    local axis = Vector3.yAxis:Cross(velocity)
    local spin = if axis.Magnitude > 1e-3 then axis.Unit * TUMBLE else Vector3.zero
    for _, part in character:GetChildren() do
        if part:IsA("BasePart") then
            -- The root is a tall invisible box that would prop the body up.
            part.CanCollide = part ~= root
            part.AssemblyLinearVelocity = velocity + spin:Cross(part.Position - root.Position)
            part.AssemblyAngularVelocity = spin
        end
    end
end

return table.freeze({ drop = drop })
