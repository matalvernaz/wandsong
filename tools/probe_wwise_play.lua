-- Plays one of the game's own sound events through its Wwise engine: AkGameplayStatics'
-- PostEventAtLocation, called on its class default object (as the mod calls LineTraceSingle on
-- the Kismet one), at the camera, with the live player controller as the world. All its
-- parameters are plain values; PostEvent would need an actor, a delegate and an array.
-- Returns Wwise's playing ID: nonzero means Wwise accepted the event, not that anyone heard it.
-- One-shots only: nothing here stops a looping event (the game's loop data reads empty, so go
-- by the name). Never a Stop*, SetState, SetRTPC or LoadBank from a probe.
--   powershell -ExecutionPolicy Bypass -File tools\dev.ps1 -File tools\probe_wwise_play.lua
-- Settings: put  local EVENT = "<object path>"  local TIMES = 4  local GAP_MS = 700  in front
-- (dev.ps1 -Code, or game_audio_meter.ps1 -Before). Repeats are looked up afresh each time
-- and logged to Wandsong.log.
local EVENT = EVENT or "/Game/WWise/Events/UI/Menu/UI_Menu_Select.UI_Menu_Select"
local TIMES = TIMES or 1
local GAP_MS = GAP_MS or 700
local diag = require("diag")
local dispatch = require("dispatch")

local function live_name(o)
    local name = ""
    pcall(function() if o:IsValid() then name = o:GetFullName() end end)
    if name == "" or name:find("Default__", 1, true) then return nil end
    return name
end
local function ends_with(s, tail) return s ~= nil and s:sub(-#tail) == tail end

local function post()
    -- The event, by its path, checked to still be that object.
    local ev = StaticFindObject(EVENT)
    if not (ev and ends_with(live_name(ev), EVENT)) then return "not loaded: " .. EVENT end

    -- The world: the live player controller (the title screen has one, and no pawn).
    local pc = FindFirstOf("PlayerController")
    local pc_name = pc and live_name(pc)
    if not pc_name then
        for _, o in ipairs(FindAllOf("PlayerController") or {}) do
            pc_name = live_name(o)
            if pc_name then pc = o; break end
        end
    end
    if not pc_name then return "no live player controller" end

    -- Where the listener is: the camera's cached view (property reads only).
    local at = { X = 0, Y = 0, Z = 0 }
    local where = "camera unreadable, posted at the origin"
    pcall(function()
        local l = pc.PlayerCameraManager.CameraCachePrivate.POV.Location
        if type(l.X) == "number" then
            at = { X = l.X, Y = l.Y, Z = l.Z }
            where = string.format("camera at %.0f %.0f %.0f", l.X, l.Y, l.Z)
        end
    end)

    local statics = StaticFindObject("/Script/AkAudio.Default__AkGameplayStatics")
    if not (statics and statics:IsValid()) then return "AkGameplayStatics not found" end
    diag.trace("probe: wwise post " .. EVENT)
    local ok, id = pcall(function()
        return statics:PostEventAtLocation(ev, at, { Pitch = 0, Yaw = 0, Roll = 0 }, "", pc)
    end)
    local result = ok and ("playing ID " .. tostring(id)) or ("error: " .. tostring(id))
    diag.log("probe: wwise post " .. EVENT .. ": " .. result)
    return string.format("%s: %s; %s; world %s", EVENT, result, where, pc_name)
end

local first = post()
for i = 2, TIMES do
    dispatch.later((i - 1) * GAP_MS, function() post() end, "wwise probe repeat")
end
if TIMES > 1 then first = first .. string.format("; %d more follow, %d ms apart", TIMES - 1, GAP_MS) end
return first
