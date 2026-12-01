/* luahost: a minimal Lua 5.4.4 runner for testing the native modules outside the game.
 * Usage: luahost.exe script.lua   (modules are found beside the exe via package.cpath)
 *
 * Like UE4SS 3.0.1 with main.lua (LuaMod.cpp: main_lua()->execute_file), the script runs on a
 * thread of the state, not on the root lua_State, so the root stack is idle as in the game.
 * Test globals: luahost_push_root_threads(n) does what UE4SS's make_hook_state does n times
 * (a new thread left on the root stack; unlike UE4SS, after making room for it),
 * luahost_root_top() is the root stack's height, and wandsong_anchor_root_stack is
 * native/root_stack.cpp's function, as input_bridge.anchor_root_stack in the game. */
#include <stdio.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#include "root_stack.h"

static lua_State* root_of(lua_State* L) {
    lua_State* root;
    lua_rawgeti(L, LUA_REGISTRYINDEX, LUA_RIDX_MAINTHREAD);
    root = lua_tothread(L, -1);
    lua_pop(L, 1);
    return root;
}

static int push_root_threads(lua_State* L) {
    lua_State* root = root_of(L);
    int n = (int)luaL_checkinteger(L, 1), i;
    if (root == L) return luaL_error(L, "the script runs on the root state");
    if (n < 0 || !lua_checkstack(root, n)) return luaL_error(L, "no room for %d threads", n);
    for (i = 0; i < n; i++) lua_newthread(root);
    return 0;
}

static int root_top(lua_State* L) {
    lua_pushinteger(L, lua_gettop(root_of(L)));
    return 1;
}

int main(int argc, char** argv) {
    lua_State* L;
    lua_State* T;
    if (argc < 2) { fprintf(stderr, "usage: luahost script.lua\n"); return 2; }
    L = luaL_newstate();
    luaL_openlibs(L);
    lua_register(L, "luahost_push_root_threads", push_root_threads);
    lua_register(L, "luahost_root_top", root_top);
    lua_register(L, "wandsong_anchor_root_stack", wandsong_anchor_root_stack);
    T = lua_newthread(L);
    lua_setfield(L, LUA_REGISTRYINDEX, "luahost.script_thread");  /* alive, and off the root stack */
    if (luaL_dofile(T, argv[1]) != LUA_OK) {
        fprintf(stderr, "%s\n", lua_tostring(T, -1));
        lua_close(L);
        return 1;
    }
    lua_close(L);
    return 0;
}
