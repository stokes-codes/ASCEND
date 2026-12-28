--!strict
-- Passive B01 recovery for already-admitted journal entries. Request on join
-- or offline discovery, never per frame. Tower owns unadmitted live clears.
-- Share the same journal with live grants. Only shutdown stops this worker:
-- leave, Skip and run cleanup must not discard a scheduled recovery.
local DataService = require("./DataService")
type Job = { discovered: boolean, delaySeconds: number, running: boolean, rescan: boolean, lastReason: string? }
type Schedule = (seconds: number, callback: () -> ()) -> ()
type Resume = (uid: number) -> DataService.Result

-- One worker per server. Rejoins share any existing backoff, so repeated
-- connects cannot reset it. Only admitted recovery scans count against this pool.
local MAX_ACTIVE = 4
-- Leave two slots available to unrelated Floor 1 joins when only discovery
-- is stalled. Explicit work can still occupy all slots.
local DISCOVERY_CEILING = MAX_ACTIVE - 2
local function new(resume: Resume, schedule: Schedule, report: (number, string) -> (), random: (() -> number)?)
    local jobs: { [number]: Job } = {}
    local stopped = false
    local active = 0
    local discoveredJobs = 0
    local function retire(uid: number, job: Job)
        if jobs[uid] ~= job then return end
        jobs[uid] = nil
        if job.discovered then discoveredJobs -= 1 end
    end

    -- Track job origin through retries. Continuous join traffic must not
    -- prevent discovery from ever entering the shared FIFO. A joining user
    -- already under discovery retains the same job and backoff.
    local function canDiscover(uid: number): boolean
        return not stopped and (jobs[uid] ~= nil or discoveredJobs < DISCOVERY_CEILING)
    end
    local function jitter(seconds: number): number
        local sample = if random then random() else math.random()
        return seconds * (0.75 + 0.25 * math.clamp(sample, 0, 1))
    end

    -- Store ready users once, in timer-ready order. Head/tail indices avoid
    -- shifting the entire queue when offline discovery supplies a large batch.
    local waiting: { [number]: number } = {}
    local head, tail = 1, 0
    local function queue(uid: number, job: Job, seconds: number, reserved: boolean): boolean
        local function releaseSlot()
            -- Transfer this slot before scheduling retries. A newer timer
            -- cannot take it while the oldest ready callback is deferred.
            local handedOff = false
            while not stopped and head <= tail do
                local nextUid = waiting[head]
                waiting[head] = nil
                head += 1
                local nextJob = jobs[nextUid]
                if nextJob and queue(nextUid, nextJob, 0, true) then
                    handedOff = true
                    break
                end
            end
            if head > tail then head, tail = 1, 0 end
            if not handedOff then active -= 1 end
        end
        local scheduling = true
        local consumed = false
        local inline = false
        local function attempt()
            if scheduling then
                inline = true
                return
            end
            -- Only one delivery owns a reservation. A failed schedule already
            -- returned it to the handing-off worker.
            if stopped or consumed then return end
            consumed = true
            if jobs[uid] ~= job or job.running then
                if reserved then releaseSlot() end
                return
            end
            if not reserved then
                if active >= MAX_ACTIVE then
                    tail += 1
                    waiting[tail] = uid
                    return
                end
                active += 1
            end
            job.running = true
            local ok, result = pcall(resume, uid)
            releaseSlot()
            job.running = false
            if stopped then return end
            if ok and type(result) == "table" and result.ok == true then
                if job.rescan then
                    -- A request while the scan yielded may refer to newer debt.
                    job.rescan = false
                    job.delaySeconds = 1
                    job.lastReason = nil
                    queue(uid, job, 0, false)
                else
                    retire(uid, job)
                end
                return
            end
            local reason = if ok and type(result) == "table" and result.ok == false and type(result.reason) == "string"
                then result.reason else "Unavailable"
            if reason == "Invalid" then
                retire(uid, job)
                pcall(report, uid, reason)
                return
            end
            -- Backoff is independent of the arena timer. Every retry scans
            -- the latest journal, including debt added during the last scan.
            job.rescan = false
            local delaySeconds = job.delaySeconds
            job.delaySeconds = math.min(30, delaySeconds * 2)
            queue(uid, job, jitter(delaySeconds), false)
            if job.lastReason ~= reason then
                job.lastReason = reason
                pcall(report, uid, reason)
            end
        end
        local ok = pcall(schedule, seconds, attempt)
        scheduling = false
        if not ok or inline then
            consumed = true
            retire(uid, job)
            pcall(report, uid, "ScheduleFailed")
            return false
        end
        return true
    end

    local function request(uid: number, discovery: boolean?): boolean
        if stopped or type(uid) ~= "number" or uid == 0 or uid % 1 ~= 0 or math.abs(uid) > 9007199254740991 then
            return false
        end
        local existing = jobs[uid]
        if existing then
            if existing.running then existing.rescan = true end
            return true
        end
        if discovery and not canDiscover(uid) then return false end
        local job: Job = {
            discovered = discovery == true, delaySeconds = 1, running = false, rescan = false, lastReason = nil,
        }
        jobs[uid] = job
        if job.discovered then discoveredJobs += 1 end
        return queue(uid, job, 0, false)
    end

    return table.freeze({
        request = request,
        canDiscover = canDiscover,
        stop = function()
            stopped = true
            discoveredJobs = 0
            table.clear(jobs)
            table.clear(waiting)
        end,
    })
end

return table.freeze({ new = new })
