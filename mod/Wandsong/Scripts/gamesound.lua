-- The game's own sounds, played by the mod from a point in the world through the game's Wwise
-- (AkGameplayStatics PostEventAtLocation, called on its class default object). They come
-- through the game's mixer: its volume sliders, its 3D placement, its sound. Matt (Dec 3, after
-- hearing both beside him): the game's Revelio ping "was clearer than the mod one".
--
-- Everything is looked up afresh on every post (the event, the statics object); the world
-- context comes from the caller, freshly resolved. Nothing is held between ticks. A posted
-- sound plays at the game's own volume and pitch, so meaning the mod codes in pitch or volume
-- stays with audio_bridge. A playing ID doesn't prove a sound is audible: audition each event
-- in the world (tools/probe_audition_ping.lua, tools/game_audio_meter.ps1) before using it.
--
-- post() returns the playing ID, or nil and a reason; callers fall back to the mod's own sound.
-- After MAX_ERRORS failed calls in a session the game's sounds are left alone until the next
-- start (each failure is logged), so a bad call can't repeat on every beat.
local M = {}
local diag = require("diag")

-- Auditioned events (Nov 30: placed in 3D, still placed at 20 m; Dec 3: Matt heard it).
M.EVENTS = {
    revelio = "/Game/WWise/Events/Spells/Revelio/revelio_ping.revelio_ping",
}

local STATICS = "/Script/AkAudio.Default__AkGameplayStatics"
local MAX_ERRORS = 3
local errors, off = 0, false
local noted = {}          -- "reason event" -> true once logged: each way of not playing, once
local playing = {}        -- event path -> true once it has played this session (logged once)

local function full_path(o)
    local full
    pcall(function() if o:IsValid() then full = o:GetFullName() end end)
    return type(full) == "string" and full:match("^%S+%s+(.+)$") or nil
end

-- The object at path, only if it is live and still has that name (an object being destroyed
-- can come back from the lookup with its name already cleared).
local function find(path)
    local o
    pcall(function() o = StaticFindObject(path) end)
    if not o then return nil end
    if full_path(o) ~= path then return nil end
    return o
end

local function fail(why)
    errors = errors + 1
    diag.log(string.format("game sound failed (%d of %d): %s", errors, MAX_ERRORS, why))
    if errors >= MAX_ERRORS then
        off = true
        diag.log("game sounds: left alone until the next start; the mod's own sounds stand in")
    end
end

local function short(path) return type(path) == "string" and (path:match("([^/.]+)$") or path) or "?" end

-- Every way of not playing is logged once per event, so the log says which the player got.
local function skip(reason, path)
    local key = reason .. " " .. tostring(path)
    if not noted[key] then
        noted[key] = true
        diag.log("game sound " .. short(path) .. " not played: " .. reason .. " (the mod's own sound stands in)")
    end
    return nil, reason
end

--- Plays the event (a key of M.EVENTS or a full object path) at x, y, z in centimetres.
--- context: a live object in the world (the player controller, else the pawn), resolved
--- this tick. Returns the playing ID, or nil and why not.
function M.post(event, x, y, z, context)
    local path = M.EVENTS[event] or event
    if off then return nil, "off this session" end
    if type(path) ~= "string" then return skip("no such event", event) end
    if not context then return skip("no world context", path) end
    local ev = find(path)
    if not ev then return skip("not loaded here", path) end
    local statics = find(STATICS)
    if not statics then return skip("AkGameplayStatics not found", path) end
    diag.trace("game sound " .. short(path))
    local ok, id = pcall(function()
        return statics:PostEventAtLocation(ev, { X = x, Y = y, Z = z }, { Pitch = 0, Yaw = 0, Roll = 0 }, "", context)
    end)
    if not ok then
        fail(tostring(id))
        return nil, "error"
    end
    -- Wwise's AK_INVALID_PLAYING_ID: refused, nothing plays (not counted as an error).
    if type(id) ~= "number" or id == 0 then return skip("refused by the game (" .. tostring(id) .. ")", path) end
    if not playing[path] then
        playing[path] = true
        diag.log(string.format("game sound %s playing (ID %d), the first this session", short(path), id))
    end
    return id
end

--- For the tests: the session's state.
function M.status() return { off = off, errors = errors } end

return M
