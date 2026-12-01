-- UE4SS 3.0.1 leaves a Lua thread on the root Lua stack for every RegisterCustomEvent and the
-- like, and past 45 they overwrote the heap (native/root_stack.cpp, host.lua). luahost runs this
-- script on a thread of the state, as UE4SS runs main.lua, and luahost_push_root_threads(n)
-- does what UE4SS's make_hook_state does (after making room, which UE4SS doesn't).
assert(os.getenv("WANDSONG_TEST_DIR"), "Run tests with tools/run_tests.py (isolated settings required)")
package.path = "mod/Wandsong/Scripts/?.lua;" .. package.path
assert(type(wandsong_anchor_root_stack) == "function", "luahost exposes root_stack.cpp")
assert(luahost_root_top() == 0, "the root stack starts empty: the script runs on its own thread")

-- The native function: everything on the idle root stack moves into the registry, in order.
assert(wandsong_anchor_root_stack() == 0, "nothing there, nothing moved")
luahost_push_root_threads(60)
assert(luahost_root_top() == 60)
assert(wandsong_anchor_root_stack() == 60)
assert(luahost_root_top() == 0, "the root stack is empty again")
local kept = debug.getregistry()["Wandsong.hook_threads"]
assert(type(kept) == "table" and #kept == 60)
for i = 1, 60 do assert(type(kept[i]) == "thread", "slot " .. i .. " holds a thread") end
local weak = setmetatable({}, { __mode = "v" })
for i = 1, 60 do weak[i] = kept[i] end
collectgarbage(); collectgarbage()
for i = 1, 60 do assert(weak[i] ~= nil, "thread " .. i .. " is still referenced: not collected") end
luahost_push_root_threads(3)
assert(wandsong_anchor_root_stack() == 3 and #kept == 63, "later threads are added after the first")

-- host.lua: while main.lua loads, each leaky registration is followed by a sweep, so the root
-- stack never holds more than the one thread just made, however many hooks there are.
local registered, highest = {}, 0
function RegisterCustomEvent(name, fn)          -- what UE4SS 3.0.1 does
    if name == "Bad" then error("No overload found for function 'RegisterCustomEvent'.") end
    luahost_push_root_threads(1)
    highest = math.max(highest, luahost_root_top())
    registered[#registered + 1] = name
end
function RegisterLoadMapPostHook(fn) luahost_push_root_threads(1) end
local balanced = 0
function RegisterHook(path, fn) balanced = balanced + 1; return 1, 2 end  -- pops its own thread: left alone

local host = require("host")
local before = RegisterCustomEvent
assert(host.guard_root_stack(wandsong_anchor_root_stack) == true)
assert(RegisterCustomEvent ~= before, "the leaky function is wrapped")
local hook_before = RegisterHook
assert(RegisterHook == hook_before, "RegisterHook (which pops its own thread) is not wrapped")
for i = 1, 100 do RegisterCustomEvent("Event" .. i, function() end) end
RegisterLoadMapPostHook(function() end)
assert(#registered == 100 and highest == 1, "never more than one thread on the root stack: " .. highest)
assert(luahost_root_top() == 0)
local ok, err = pcall(RegisterCustomEvent, "Bad", function() end)
assert(not ok and tostring(err):find("No overload found", 1, true), "UE4SS's errors still reach the caller")
local a, b = RegisterHook("/Script/Engine.Actor:ReceiveTick", function() end)
assert(a == 1 and b == 2 and balanced == 1, "other functions and their results are untouched")
assert(host.root_stack_loaded() == 101, "100 custom events and one load-map hook were moved")
assert(#kept == 63 + 101)

-- After loading, UE4SS's ExecuteInGameThread uses the root stack from other threads: a late
-- registration is logged and its thread left where UE4SS put it.
RegisterCustomEvent("Late", function() end)
assert(luahost_root_top() == 1, "not moved after loading")
local moved, late = host.root_stack_stats()
assert(moved == 101 and late == 1)
assert(wandsong_anchor_root_stack() == 1)   -- clean up

-- Without the native function the guard stays off and wraps nothing.
package.loaded.host = nil
RegisterCustomEvent = before
local host2 = require("host")
package.preload.input_bridge = function() error("no input_bridge here", 0) end
package.loaded.input_bridge = nil
assert(host2.guard_root_stack() == false)
assert(RegisterCustomEvent == before, "nothing wrapped without the native function")
package.preload.input_bridge = nil
print("root stack test passed")
