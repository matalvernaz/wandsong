-- Is a game sound placed in 3D? Posts one of the game's own Wwise events (AkGameplayStatics
-- PostEventAtLocation, as probe_wwise_play.lua) DIST_CM to the right of the camera, then to its
-- left, alternating, GAP_MS apart. Run it under tools\game_audio_meter.ps1 -Channels: a placed
-- sound peaks in the right channel, then the left; a 2D one the same in both. Mute Wandsong's
-- own world sounds first (Shift+F5): they play in the game's process and the meter hears them.
-- One-shots only (nothing here stops a loop). In the world:
--   powershell -File tools\game_audio_meter.ps1 -Channels -Seconds 7 -Probe tools\probe_wwise_place.lua
--     -Before 'local EVENT = "/Game/WWise/Events/Spells/Revelio/revelio_ping.revelio_ping"'
local EVENT = EVENT or "/Game/WWise/Events/UI/Menu/UI_Menu_Select.UI_Menu_Select"
local DIST_CM = DIST_CM or 500
local TIMES = TIMES or 4
local GAP_MS = GAP_MS or 1000
local diag = require("diag")
local dispatch = require("dispatch")

local function live_name(o)
    local name = ""
    pcall(function() if o:IsValid() then name = o:GetFullName() end end)
    if name == "" or name:find("Default__", 1, true) then return nil end
    return name
end
local function ends_with(s, tail) return s ~= nil and s:sub(-#tail) == tail end

-- side: 1 right, -1 left. Everything is looked up afresh on every post.
local function post(side)
    local ev = StaticFindObject(EVENT)
    if not (ev and ends_with(live_name(ev), EVENT)) then return "not loaded: " .. EVENT end
    local pc = FindFirstOf("PlayerController")
    if not (pc and live_name(pc)) then
        pc = nil
        for _, o in ipairs(FindAllOf("PlayerController") or {}) do
            if live_name(o) then pc = o; break end
        end
    end
    if not pc then return "no live player controller" end
    local cx, cy, cz, yaw
    pcall(function()
        local pov = pc.PlayerCameraManager.CameraCachePrivate.POV
        cx, cy, cz, yaw = pov.Location.X, pov.Location.Y, pov.Location.Z, pov.Rotation.Yaw
    end)
    if type(cx) ~= "number" or type(yaw) ~= "number" then return "camera unreadable" end
    -- Unreal: X forward at yaw 0, Y to the right; the camera's right is yaw + 90 degrees.
    local r = math.rad(yaw + 90)
    local at = { X = cx + side * DIST_CM * math.cos(r), Y = cy + side * DIST_CM * math.sin(r), Z = cz }
    local statics = StaticFindObject("/Script/AkAudio.Default__AkGameplayStatics")
    if not (statics and statics:IsValid()) then return "AkGameplayStatics not found" end
    diag.trace("probe: wwise place " .. EVENT)
    local ok, id = pcall(function()
        return statics:PostEventAtLocation(ev, at, { Pitch = 0, Yaw = 0, Roll = 0 }, "", pc)
    end)
    local result = string.format("%s %s: %s (camera %.0f %.0f %.0f yaw %.0f)", side > 0 and "right" or "left",
        EVENT:match("([^/.]+)$") or EVENT, ok and ("playing ID " .. tostring(id)) or ("error: " .. tostring(id)),
        cx, cy, cz, yaw)
    diag.log("probe: wwise place " .. result)
    return result
end

local first = post(1)
for i = 2, TIMES do
    local side = (i % 2 == 0) and -1 or 1
    dispatch.later((i - 1) * GAP_MS, function() post(side) end, "wwise place repeat")
end
return first .. string.format("; then %d more, alternating left and right, %d ms apart", TIMES - 1, GAP_MS)
