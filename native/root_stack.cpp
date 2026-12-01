// UE4SS 3.0.1 keeps each Lua thread it makes for a hook alive by leaving it on the stack of the
// mod's root lua_State (LuaMod.cpp, make_hook_state: lua_newthread on LuaMod::m_lua). Most of
// its callers never take it off again: RegisterCustomEvent, RegisterLoadMapPreHook and
// PostHook, NotifyOnNewObject, the InitGameState, BeginPlay, ProcessConsoleExec,
// CallFunctionByNameWithArguments and ULocalPlayerExec hooks, and the console command
// handlers. Nothing makes room first (no lua_checkstack), and main.lua runs on another thread
// (m_main_lua), so nothing ever clears them either. A new state's stack is 40 slots plus 5
// spare: from the 46th such registration on, each one writes a thread over the heap block
// after the stack. Wandsong makes 51, and that was the intermittent startup heap corruption
// (the private notebook, Nov 30, 2026: a dump showed those 51 threads on the root stack plus
// the crashing ExecuteInGameThread's own, its top 8 slots past the end of the block, over the
// Lua registry).
//
// wandsong_anchor_root_stack moves whatever is on the idle root stack into a table in the
// registry, where the threads stay referenced (so they stay alive, as they did on the stack),
// and leaves the root stack empty. It never pushes onto the root stack. Only call it while
// nothing else can be using the root stack: UE4SS's ExecuteInGameThread and RegisterHook push
// a thread there and pop it again on whichever thread calls them. The mod calls it after each
// such registration while main.lua loads, before any game-thread work or fallback can start.
#include "root_stack.h"
#include "lua.h"

namespace {
const char *const kAnchor = "Wandsong.hook_threads";

int result(lua_State *L, lua_Integer n) {
    lua_pushinteger(L, n);
    return 1;
}
}  // namespace

int wandsong_anchor_root_stack(lua_State *L) {
    if (lua_rawgeti(L, LUA_REGISTRYINDEX, LUA_RIDX_MAINTHREAD) != LUA_TTHREAD) {
        lua_pop(L, 1);
        return result(L, -1);
    }
    lua_State *root = lua_tothread(L, -1);
    lua_pop(L, 1);
    // On the root itself, or with the root inside a call, its stack holds live frames.
    if (root == L) return result(L, -2);
    lua_Debug ar;
    if (lua_getstack(root, 0, &ar)) return result(L, -3);
    int n = lua_gettop(root);
    if (n <= 0) return result(L, 0);
    if (!lua_checkstack(L, n + 2)) return result(L, -4);
    if (lua_getfield(L, LUA_REGISTRYINDEX, kAnchor) != LUA_TTABLE) {
        lua_pop(L, 1);
        lua_newtable(L);
        lua_pushvalue(L, -1);
        lua_setfield(L, LUA_REGISTRYINDEX, kAnchor);
    }
    lua_Integer len = static_cast<lua_Integer>(lua_rawlen(L, -1));
    lua_xmove(root, L, n);  // the root stack is empty now; its n values sit above the table
    for (int i = n; i >= 1; i--) lua_rawseti(L, -(i + 1), len + i);
    lua_pop(L, 1);  // the table
    return result(L, n);
}
