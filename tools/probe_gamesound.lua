-- Proves gamesound.lua against the live game before it's deployed: loads the module from the
-- repo (dofile, not the installed copy) and posts the Revelio ping twice: 4 m to the camera's
-- right with the player controller as the world context (as world.lua passes it), then 2.5 s
-- later 4 m to its left with the pawn (world.lua's fallback). Both must report a playing ID.
-- No keys, no hooks, everything looked up afresh. In the world:
--   powershell -File tools\dev.ps1 -File tools\probe_gamesound.lua
local MODULE = MODULE or "C:/claudeProjects/wandsong/mod/Wandsong/Scripts/gamesound.lua"
local DIST_CM = DIST_CM or 400
local diag = require("diag")
local dispatch = require("dispatch")
local world = require("world")
local gs = dofile(MODULE)

local function path_of(o)
    local full
    pcall(function() if o:IsValid() then full = o:GetFullName() end end)
    return type(full) == "string" and full:match("^%S+%s+(.+)$") or nil
end

-- The controller as world.lua gets it: the pawn's Controller, looked up again by its path.
local function controller(pawn)
    local c
    pcall(function() c = pawn.Controller end)
    local path = c and path_of(c)
    if not path then return nil end
    local o
    pcall(function() o = StaticFindObject(path) end)
    if not o or path_of(o) ~= path then return nil end
    return o
end

local function beside(ctrl, side)
    local cx, cy, cz, yaw
    pcall(function()
        local pov = ctrl.PlayerCameraManager.CameraCachePrivate.POV
        cx, cy, cz, yaw = pov.Location.X, pov.Location.Y, pov.Location.Z, pov.Rotation.Yaw
    end)
    if type(cx) ~= "number" or type(yaw) ~= "number" then return nil end
    local r = math.rad(yaw + 90)
    return cx + side * DIST_CM * math.cos(r), cy + side * DIST_CM * math.sin(r), cz
end

local function attempt(side, use_pawn)
    local pawn = world.pawn()
    if not pawn then return "no pawn (not in the world?)" end
    local ctrl = controller(pawn)
    if not ctrl then return "no controller" end
    local x, y, z = beside(ctrl, side)
    if not x then return "camera unreadable" end
    local context = use_pawn and pawn or ctrl
    local id, why = gs.post("revelio", x, y, z, context)
    local result = string.format("%s, %s as context: %s", side > 0 and "right" or "left",
        use_pawn and "pawn" or "controller", id and ("playing ID " .. tostring(id)) or ("not played: " .. tostring(why)))
    diag.log("probe: gamesound " .. result)
    return result
end

local first = attempt(1, false)
dispatch.later(2500, function() attempt(-1, true) end, "gamesound probe")
return first .. "; the pawn's post follows in 2.5 s (see the log)"
