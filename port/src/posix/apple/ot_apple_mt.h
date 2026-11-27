/* SPDX-License-Identifier: GPL-3.0-only
 * iOS/macOS port: SDL's window, event and display calls on the main thread.
 *
 * Linux and the Switch let any thread own the window; Apple's AppKit and UIKit
 * do not. The game runs on a thread of its own (ot_apple_main.c), and the
 * calls below are handed to the main thread, which keeps its run loop turning.
 * Force-included (port/posix.cmake) into the files that call them.
 */
#ifndef OT_APPLE_MT_H
#define OT_APPLE_MT_H
#if defined(__APPLE__) && !defined(OT_APPLE_MT_IMPL)
#include <SDL.h>
#include <SDL_vulkan.h>
#include <vulkan/vulkan.h>

int  ot_mt_SDL_InitSubSystem(Uint32 flags);
void ot_mt_SDL_QuitSubSystem(Uint32 flags);
SDL_Window *ot_mt_SDL_CreateWindow(const char *t, int x, int y, int w, int h, Uint32 f);
void ot_mt_SDL_DestroyWindow(SDL_Window *w);
SDL_bool ot_mt_SDL_Vulkan_CreateSurface(SDL_Window *w, VkInstance i, VkSurfaceKHR *s);
void ot_mt_SDL_Vulkan_GetDrawableSize(SDL_Window *w, int *x, int *y);
int  ot_mt_SDL_PollEvent(SDL_Event *e);
int  ot_mt_SDL_SetWindowFullscreen(SDL_Window *w, Uint32 f);
void ot_mt_SDL_SetWindowSize(SDL_Window *w, int x, int y);
void ot_mt_SDL_SetWindowTitle(SDL_Window *w, const char *t);
void ot_mt_SDL_RestoreWindow(SDL_Window *w);
int  ot_mt_SDL_ShowCursor(int toggle);
int  ot_mt_SDL_GetDisplayUsableBounds(int i, SDL_Rect *r);
int  ot_mt_SDL_GetDesktopDisplayMode(int i, SDL_DisplayMode *m);
int  ot_mt_SDL_GetWindowDisplayIndex(SDL_Window *w);
int  ot_mt_SDL_ShowSimpleMessageBox(Uint32 f, const char *t, const char *m, SDL_Window *w);
void ot_mt_SDL_GameControllerUpdate(void);

#define SDL_InitSubSystem          ot_mt_SDL_InitSubSystem
#define SDL_QuitSubSystem          ot_mt_SDL_QuitSubSystem
#define SDL_CreateWindow           ot_mt_SDL_CreateWindow
#define SDL_DestroyWindow          ot_mt_SDL_DestroyWindow
#define SDL_Vulkan_CreateSurface   ot_mt_SDL_Vulkan_CreateSurface
#define SDL_Vulkan_GetDrawableSize ot_mt_SDL_Vulkan_GetDrawableSize
#define SDL_PollEvent              ot_mt_SDL_PollEvent
#define SDL_SetWindowFullscreen    ot_mt_SDL_SetWindowFullscreen
#define SDL_SetWindowSize          ot_mt_SDL_SetWindowSize
#define SDL_SetWindowTitle         ot_mt_SDL_SetWindowTitle
#define SDL_RestoreWindow          ot_mt_SDL_RestoreWindow
#define SDL_ShowCursor             ot_mt_SDL_ShowCursor
#define SDL_GetDisplayUsableBounds ot_mt_SDL_GetDisplayUsableBounds
#define SDL_GetDesktopDisplayMode  ot_mt_SDL_GetDesktopDisplayMode
#define SDL_GetWindowDisplayIndex  ot_mt_SDL_GetWindowDisplayIndex
#define SDL_ShowSimpleMessageBox   ot_mt_SDL_ShowSimpleMessageBox
#define SDL_GameControllerUpdate   ot_mt_SDL_GameControllerUpdate

/* The game's own main (port/src/main.c, built with OT_GAME_MAIN_FILE) runs on
 * a thread of ours: named here, after SDL's headers, which on iOS rename
 * main to SDL_main for SDL2main. */
#ifdef OT_GAME_MAIN_FILE
#undef main
#define main ot_game_main
#endif
#endif
#endif
