-- Wandsong: blind accessibility for Hogwarts Legacy.
-- Speech goes through the player's screen reader (via wandsong_helper.exe and Prism).

local diag = require("diag")   -- first: it captures every later log line
-- Before any native module loads: they're only safe on the Lua they were built with.
local host = require("host")
host.guard()
-- Before the first hook: UE4SS 3.0.1 leaves a Lua thread on its root Lua stack for every
-- RegisterCustomEvent and the like, and past 45 they overwrote the heap (host.lua).
host.guard_root_stack()
-- No game-thread work until every module below has loaded (dispatch.lua, M.close): loading
-- runs on UE4SS's event-loop thread, taking registry references the game thread mustn't race.
local dispatch = require("dispatch")
dispatch.close()
local speech = require("speech")
speech.start()

require("gamesettings")
require("menus")
require("scanner")
require("world")
require("surroundings")
require("path")
require("gamecues")
require("feedback")
require("combat")
require("hotspots")
require("markers")
require("target")
require("places")
require("sorting")
require("subtitles")
require("spells")
require("statues")
require("ai_walk")

-- Diagnostics mark: the player says "something odd just happened"; the log records the
-- moment, with what was spoken just before, so it's easy to find afterwards.
local keys = require("keys")
keys.action{
    id = "diag_mark", name = "Mark this moment in the diagnostic log", group = "Menus and screens",
    -- F8: the game uses none of F5-F8. (Ctrl+Shift+M was also the game's M, which opens the map.)
    default = "f8", any_time = true,
    run = function()
        local said = {}
        for i = 3, 1, -1 do
            local s = speech.recent(i)
            if s then said[#said + 1] = '"' .. s .. '"' end
        end
        diag.mark("last spoken: " .. table.concat(said, " / "))
        speech.say("Marked in the log")
    end,
}

-- Developer console (Ctrl+Shift+F11): run dev_eval.lua from the mod folder on the game
-- thread and log what it returns. Lets a tester explore live game objects without
-- restarting the game; does nothing unless that file exists.
local function dev_run(chunk)
    local ok, res = pcall(chunk)
    if type(res) == "table" then
        local out = {}
        for k, v in pairs(res) do out[#out + 1] = tostring(k) .. "=" .. tostring(v) end
        table.sort(out)
        res = table.concat(out, "; ")
    end
    return ok, tostring(res)
end
keys.action{
    id = "dev_eval", name = "Developer: run dev_eval.lua and log the result", group = "Menus and screens",
    default = "ctrl+shift+f11",   -- F12 is dev_sdk
    run = function()
        local path = require("files").runtime("dev_eval.lua")
        local chunk, err = loadfile(path)
        if not chunk then diag.log("dev_eval: " .. tostring(err)); speech.say("No developer script"); return end
        local ok, res = dev_run(chunk)
        diag.log("dev_eval " .. (ok and "ok: " or "error: ") .. res)
        speech.say("Developer script " .. (ok and "ran" or "failed"))
    end,
}

-- The same without a key press: tools/dev.ps1 drops dev_request.lua into the mod folder, and
-- within a second it runs on the game thread (never during a load) and its result goes to
-- dev_result.txt. Testing then never has to send keystrokes to the game. Silent: the player
-- hears nothing. Never register hooks from a request (UE4SS keeps the request's Lua thread).
local files = require("files")
local REQUEST, RESULT = files.runtime("dev_request.lua"), files.runtime("dev_result.txt")
dispatch.every(1000, function()
    local f = io.open(REQUEST, "r")
    if not f then return end
    local src = f:read("a")
    f:close()
    os.remove(REQUEST)
    local chunk, err = load(src, "=dev_request")
    local ok, res = false, tostring(err)
    if chunk then ok, res = dev_run(chunk) end
    diag.log("dev_request " .. (ok and "ok: " or "error: ") .. res)
    local out = io.open(RESULT, "w")
    if out then out:write((ok and "ok\n" or "error\n") .. res .. "\n"); out:close() end
end, "dev request")

-- Which lock each native module's Lua copy takes (native/lua_lock.cpp): UE4SS 3.0.1's, or why not.
for _, name in ipairs(host.NATIVE) do
    local m = package.loaded[name]
    if type(m) == "table" and m.lua_lock then diag.log(name .. ": " .. tostring(m.lua_lock())) end
end

speech.say("Wandsong ready. Semicolon for help.")
if host.problem then speech.say(host.problem, true) end
-- Everything is registered: the root Lua stack is UE4SS's again, then game-thread work may start.
host.root_stack_loaded()
dispatch.open()
print("[Wandsong] loaded\n")
