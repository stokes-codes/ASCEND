--!strict
-- Passive B01 recovery for already-admitted journal entries. Request on join
-- or offline discovery, never per frame. Tower owns unadmitted live clears.
-- Share the same journal with live grants. Only shutdown stops this worker:
-- leave, Skip and run cleanup must not discard a scheduled recovery.
local DataService = require("./DataService")
type Job = { delaySeconds: number, running: boolean, rescan: boolean, lastReason: string? }
type Schedule = (seconds: number, callback: () -> ()) -> ()
type Resume = (uid: number) -> DataService.Result

-- One worker per server. Rejoins share any existing backoff, so repeated
-- connects cannot reset it. Only admitted recovery scans count against this pool.
local MAX_ACTIVE = 4
local function new(resume: Resume, schedule: Schedule, report: (number, string) -> (), random: (() -> number)?)
    local jobs: { [number]: Job } = {}
    local stopped = false
    local active = 0
    local function jitter(seconds: number): number
        local sample = if random then random() else math.random()
        return seconds * (0.75 + 0.25 * math.clamp(sample, 0, 1))
    end

    -- The injected scheduler must defer, including for a zero-second delay.
    local function queue(uid: number, job: Job, seconds: number): boolean
        local scheduling = true
        local inline = false
        local function attempt()
            if scheduling then
                inline = true
                return
            end
            if stopped or jobs[uid] ~= job or job.running then return end
            if active >= MAX_ACTIVE then
                queue(uid, job, jitter(1))
                return
            end
            active += 1
            job.running = true
            local ok, result = pcall(resume, uid)
            active -= 1
            job.running = false
            if stopped then return end
            if ok and type(result) == "table" and result.ok == true then
                if job.rescan then
                    -- A request while the scan yielded may refer to newer debt.
                    job.rescan = false
                    job.delaySeconds = 1
                    job.lastReason = nil
                    queue(uid, job, 0)
                else
                    jobs[uid] = nil
                end
                return
            end
            local reason = if ok and type(result) == "table" and result.ok == false and type(result.reason) == "string"
                then result.reason else "Unavailable"
            if reason == "Invalid" then
                jobs[uid] = nil
                pcall(report, uid, reason)
                return
            end
            -- Backoff is independent of the arena timer. Every retry scans
            -- the latest journal, including debt added during the last scan.
            job.rescan = false
            local delaySeconds = job.delaySeconds
            job.delaySeconds = math.min(30, delaySeconds * 2)
            queue(uid, job, jitter(delaySeconds))
            if job.lastReason ~= reason then
                job.lastReason = reason
                pcall(report, uid, reason)
            end
        end
        local ok = pcall(schedule, seconds, attempt)
        scheduling = false
        if not ok or inline then
            jobs[uid] = nil
            pcall(report, uid, "ScheduleFailed")
            return false
        end
        return true
    end

    local function request(uid: number): boolean
        if stopped or type(uid) ~= "number" or uid == 0 or uid % 1 ~= 0 or math.abs(uid) > 9007199254740991 then
            return false
        end
        local existing = jobs[uid]
        if existing then
            if existing.running then existing.rescan = true end
            return true
        end
        local job: Job = { delaySeconds = 1, running = false, rescan = false, lastReason = nil }
        jobs[uid] = job
        return queue(uid, job, 0)
    end

    return table.freeze({
        request = request,
        stop = function()
            stopped = true
            table.clear(jobs)
        end,
    })
end

return table.freeze({ new = new })
