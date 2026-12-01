/* Wandsong: the Lua threads UE4SS 3.0.1 leaves on the root Lua stack (root_stack.cpp). */
#ifndef WANDSONG_ROOT_STACK_H
#define WANDSONG_ROOT_STACK_H

struct lua_State;
/* Lua: anchor_root_stack() -> how many values it moved off the root stack (0: none there),
   or a negative reason it moved nothing: -1 no main thread in the registry, -2 called on the
   root itself, -3 the root is in the middle of a call, -4 no room on the caller's stack. */
int wandsong_anchor_root_stack(struct lua_State *L);

#endif
