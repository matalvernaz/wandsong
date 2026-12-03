-- A listening test for the player: the game's own Revelio ping beside the camera, right then
-- left, then the mod's own "something is here" sound (the scanner's pick: "item", pitch 1.25)
-- at the same spots, so the two can be compared by ear. Each step is named first through the
-- screen reader when the game is in front (speech is silent otherwise; the sounds still play).
-- No keys, no hooks; everything is looked up afresh at every step. In the world:
--   powershell -File tools\dev.ps1 -File tools\probe_audition_ping.lua
-- Options (set before the probe, as with the other probes): LEAD_MS before the first step,
-- DIST_CM from the camera, STEP_MS between steps, SAY_MS from a step's name to its sound.
local EVENT = EVENT or "/Game/WWise/Events/Spells/Revelio/revelio_ping.revelio_ping"
local LEAD_MS = LEAD_MS or 6000
local DIST_CM = DIST_CM or 500
local STEP_MS = STEP_MS or 3000
local SAY_MS = SAY_MS or 1000
local MOD_SOUND, MOD_PITCH, MOD_VOLUME = "item", 1.25, 0.7
local diag = require("diag")
local dispatch = require("dispatch")
local speech = require("speech")
local ok_audio, audio = pcall(require, "audio_bridge")
if not ok_audio then audio = nil end

local function live_name(o)
    local name = ""
    pcall(function() if o:IsValid() then name = o:GetFullName() end end)
    if name == "" or name:find("Default__", 1, true) then return nil end
    return name
end
local function ends_with(s, tail) return s ~= nil and s:sub(-#tail) == tail end

local function controller()
    local pc = FindFirstOf("PlayerController")
    if pc and live_name(pc) then return pc end
    for _, o in ipairs(FindAllOf("PlayerController") or {}) do
        if live_name(o) then return o end
    end
    return nil
end

-- The point DIST_CM to the camera's right (side 1) or left (side -1), and the controller.
local function beside(side)
    local pc = controller()
    if not pc then return nil, "no live player controller" end
    local cx, cy, cz, yaw
    pcall(function()
        local pov = pc.PlayerCameraManager.CameraCachePrivate.POV
        cx, cy, cz, yaw = pov.Location.X, pov.Location.Y, pov.Location.Z, pov.Rotation.Yaw
    end)
    if type(cx) ~= "number" or type(yaw) ~= "number" then return nil, "camera unreadable" end
    -- Unreal: X forward at yaw 0, Y to the right; the camera's right is yaw + 90 degrees.
    local r = math.rad(yaw + 90)
    return { X = cx + side * DIST_CM * math.cos(r), Y = cy + side * DIST_CM * math.sin(r), Z = cz }, pc
end

local function game_ping(side)
    local at, pc = beside(side)
    if not at then return pc end
    local ev = StaticFindObject(EVENT)
    if not (ev and ends_with(live_name(ev), EVENT)) then return "not loaded: " .. EVENT end
    local statics = StaticFindObject("/Script/AkAudio.Default__AkGameplayStatics")
    if not (statics and statics:IsValid()) then return "AkGameplayStatics not found" end
    diag.trace("probe: audition game ping")
    local ok, id = pcall(function()
        return statics:PostEventAtLocation(ev, at, { Pitch = 0, Yaw = 0, Roll = 0 }, "", pc)
    end)
    return ok and ("playing ID " .. tostring(id)) or ("error: " .. tostring(id))
end

local function mod_sound(side)
    if not audio then return "audio_bridge not loaded" end
    local at, err = beside(side)
    if not at then return err end
    local ok, res = pcall(audio.play, MOD_SOUND, at.X, at.Y, at.Z, MOD_VOLUME, MOD_PITCH)
    return ok and ("played " .. tostring(res)) or ("error: " .. tostring(res))
end

local STEPS = {
    { say = "Game sound, right", side = 1, play = game_ping },
    { say = "left", side = -1, play = game_ping },
    { say = "Mod sound, right", side = 1, play = mod_sound },
    { say = "left", side = -1, play = mod_sound },
}

for i, step in ipairs(STEPS) do
    local at_ms = LEAD_MS + (i - 1) * STEP_MS
    dispatch.later(at_ms, function() speech.say(step.say, true) end, "audition say")
    dispatch.later(at_ms + SAY_MS, function()
        local result = step.play(step.side)
        diag.log(string.format("probe: audition %d (%s): %s", i, step.say, tostring(result)))
    end, "audition sound")
end
return string.format("audition queued: %d steps, first in %d ms, %d ms apart, %d cm from the camera",
    #STEPS, LEAD_MS, STEP_MS, DIST_CM)
