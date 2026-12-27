--!strict
-- Moves a body a fixed distance along the ground without touching its vertical motion. Returns a cancel function.
-- EnemyRuntime still uses this for Stalker lunges. Player dodges no longer call it.
local function groundDash(root: BasePart, direction: vector, distance: number, duration: number): () -> ()
    local speed = distance / duration
    local attachment = Instance.new("Attachment")
    attachment.Name = "DashAttachment"
    attachment.Parent = root
    local velocity = Instance.new("LinearVelocity")
    velocity.Name = "DashVelocity"
    velocity.Attachment0 = attachment
    velocity.RelativeTo = Enum.ActuatorRelativeTo.World
    velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
    velocity.PrimaryTangentAxis = Vector3.xAxis
    velocity.SecondaryTangentAxis = Vector3.zAxis
    velocity.PlaneVelocity = Vector2.new(direction.x * speed, direction.z * speed)
    velocity.MaxForce = math.huge
    velocity.Parent = root
    local function cancel()
        velocity:Destroy()
        attachment:Destroy()
    end
    task.delay(duration, cancel)
    return cancel
end

return groundDash
