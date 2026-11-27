/* SPDX-License-Identifier: GPL-3.0-only
 * iOS/macOS port: the main thread owns the window; the game runs beside it.
 *
 * main() here starts the game's own main (port/src/main.c, renamed
 * ot_game_main for Apple builds) on a thread with a large stack, then turns
 * the main run loop -- which serves the work ot_apple_mt.h hands it through
 * the main dispatch queue -- and pumps SDL's events, until the game returns.
 */
#define OT_APPLE_MT_IMPL 1
#include <SDL.h>
#include <SDL_vulkan.h>
#include <CoreFoundation/CoreFoundation.h>
#include <dispatch/dispatch.h>
#include <pthread.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <TargetConditionals.h>
/* The build force-includes ot_apple_mt.h here too: the real calls, not the
 * wrappers, in this file. */
#undef SDL_InitSubSystem
#undef SDL_QuitSubSystem
#undef SDL_CreateWindow
#undef SDL_DestroyWindow
#undef SDL_Vulkan_CreateSurface
#undef SDL_Vulkan_GetDrawableSize
#undef SDL_PollEvent
#undef SDL_SetWindowFullscreen
#undef SDL_SetWindowSize
#undef SDL_SetWindowTitle
#undef SDL_RestoreWindow
#undef SDL_ShowCursor
#undef SDL_GetDisplayUsableBounds
#undef SDL_GetDesktopDisplayMode
#undef SDL_GetWindowDisplayIndex
#undef SDL_ShowSimpleMessageBox
#undef SDL_GameControllerUpdate

int ot_game_main(int argc, char **argv);

/* ---- handing a call to the main thread ---------------------------------- */
#define ON_MAIN(body) do { \
    if (pthread_main_np()) { body; } \
    else dispatch_sync(dispatch_get_main_queue(), ^{ body; }); \
} while (0)

int ot_mt_SDL_InitSubSystem(Uint32 f) { __block int r; ON_MAIN(r = SDL_InitSubSystem(f)); return r; }
void ot_mt_SDL_QuitSubSystem(Uint32 f) { ON_MAIN(SDL_QuitSubSystem(f)); }
SDL_Window *ot_mt_SDL_CreateWindow(const char *t, int x, int y, int w, int h, Uint32 f)
{ __block SDL_Window *r; ON_MAIN(r = SDL_CreateWindow(t, x, y, w, h, f)); return r; }
void ot_mt_SDL_DestroyWindow(SDL_Window *w) { ON_MAIN(SDL_DestroyWindow(w)); }
SDL_bool ot_mt_SDL_Vulkan_CreateSurface(SDL_Window *w, VkInstance i, VkSurfaceKHR *s)
{ __block SDL_bool r; ON_MAIN(r = SDL_Vulkan_CreateSurface(w, i, s)); return r; }
void ot_mt_SDL_Vulkan_GetDrawableSize(SDL_Window *w, int *x, int *y) { ON_MAIN(SDL_Vulkan_GetDrawableSize(w, x, y)); }
int ot_mt_SDL_SetWindowFullscreen(SDL_Window *w, Uint32 f) { __block int r; ON_MAIN(r = SDL_SetWindowFullscreen(w, f)); return r; }
void ot_mt_SDL_SetWindowSize(SDL_Window *w, int x, int y) { ON_MAIN(SDL_SetWindowSize(w, x, y)); }
void ot_mt_SDL_SetWindowTitle(SDL_Window *w, const char *t) { ON_MAIN(SDL_SetWindowTitle(w, t)); }
void ot_mt_SDL_RestoreWindow(SDL_Window *w) { ON_MAIN(SDL_RestoreWindow(w)); }
int ot_mt_SDL_ShowCursor(int t) { __block int r; ON_MAIN(r = SDL_ShowCursor(t)); return r; }
int ot_mt_SDL_GetDisplayUsableBounds(int i, SDL_Rect *rc) { __block int r; ON_MAIN(r = SDL_GetDisplayUsableBounds(i, rc)); return r; }
int ot_mt_SDL_GetDesktopDisplayMode(int i, SDL_DisplayMode *m) { __block int r; ON_MAIN(r = SDL_GetDesktopDisplayMode(i, m)); return r; }
int ot_mt_SDL_GetWindowDisplayIndex(SDL_Window *w) { __block int r; ON_MAIN(r = SDL_GetWindowDisplayIndex(w)); return r; }
int ot_mt_SDL_ShowSimpleMessageBox(Uint32 f, const char *t, const char *m, SDL_Window *w)
{ __block int r; ON_MAIN(r = SDL_ShowSimpleMessageBox(f, t, m, w)); return r; }
void ot_mt_SDL_GameControllerUpdate(void) { ON_MAIN(SDL_GameControllerUpdate()); }

/* Events: the main thread pumps them into SDL's (thread-safe) queue; the
 * game takes them from there. */
int ot_mt_SDL_PollEvent(SDL_Event *e)
{
    if (pthread_main_np()) return SDL_PollEvent(e);
    return SDL_PeepEvents(e, 1, SDL_GETEVENT, SDL_FIRSTEVENT, SDL_LASTEVENT) > 0;
}

/* ---- the game's thread ---------------------------------------------------- */
static int s_argc, s_ret;
static char **s_argv;
static volatile int s_done;

static void *game_thread(void *arg)
{
    (void)arg;
    s_ret = ot_game_main(s_argc, s_argv);
    s_done = 1;
    CFRunLoopStop(CFRunLoopGetMain());
    return NULL;
}

#if TARGET_OS_IPHONE
/* iOS: Documents holds the game (game/), romfs/, the HD pack, the saves and
 * "SSX Tricky env.txt"; the log goes to "SSX Tricky.log" there. Defaults for
 * the phone, each overridable from the env file. */
void w32_set_module_path(const char *path);

/* KEY=VALUE per line ('#' comments) in Documents/"SSX Tricky env.txt": each
 * becomes an environment variable before the game reads its settings. */
static void ios_env_load(const char *docs)
{
    char path[1200], line[512];
    FILE *f;
    snprintf(path, sizeof path, "%s/SSX Tricky env.txt", docs);
    if (!(f = fopen(path, "r"))) return;
    while (fgets(line, sizeof line, f)) {
        char *k = line, *eq, *e;
        while (*k == ' ' || *k == '\t') k++;
        if (*k == '#' || !*k || *k == '\n' || *k == '\r' || !(eq = strchr(k, '='))) continue;
        *eq = 0;
        for (e = eq; e > k && (e[-1] == ' ' || e[-1] == '\t'); e--) e[-1] = 0;
        for (e = eq + 1; *e && *e != '\r' && *e != '\n'; e++) {}
        *e = 0;
        if (*k) { setenv(k, eq + 1, 1); printf("[ios] env %s=%s\n", k, eq + 1); }
    }
    fclose(f);
}
static void ios_prepare(void)
{
    char docs[1024], p[1200];
    const char *home = getenv("HOME");
    snprintf(docs, sizeof docs, "%s/Documents", home ? home : ".");
    chdir(docs);
    snprintf(p, sizeof p, "%s/SSX Tricky.log", docs);
    freopen(p, "w", stdout);
    freopen(p, "a", stderr);
    setvbuf(stdout, NULL, _IOLBF, 0);
    setvbuf(stderr, NULL, _IONBF, 0);
    snprintf(p, sizeof p, "%s/ssx_tricky", docs);
    w32_set_module_path(p);
    ios_env_load(docs);                        /* Documents/SSX Tricky env.txt wins */
    {   /* then the Settings app's page (ot_ios_settings.m) */
        extern void ot_ios_settings_apply(void);
        ot_ios_settings_apply();
    }
    setenv("XBOX_RENDER", "1440x1080", 0);
    setenv("XBOX_FULLSCREEN", "1", 0);
    /* the pack's SLUS-20326 folder, in hdpack/ or hdpack/SSX Tricky/ */
    snprintf(p, sizeof p, "%s/hdpack/SLUS-20326", docs);
    if (access(p, R_OK) != 0)
        snprintf(p, sizeof p, "%s/hdpack/SSX Tricky/SLUS-20326", docs);
    if (access(p, R_OK) == 0) {
        setenv("XBOX_HD_TEXTURES", p, 0);
        setenv("XBOX_HD_TEXTURES_MENUS", "1", 0);
        setenv("XBOX_HD_TEXTURES_MB", "384", 0);
    }
    SDL_SetHint(SDL_HINT_ORIENTATIONS, "LandscapeLeft LandscapeRight");
    SDL_SetHint(SDL_HINT_IOS_HIDE_HOME_INDICATOR, "2");
    printf("SSX Tricky (OpenTrickyNX, iOS) starting in %s\n", docs);
}
#endif

int main(int argc, char **argv)
{
    pthread_attr_t at;
    pthread_t t;
    s_argc = argc;
    s_argv = argv;
#if TARGET_OS_IPHONE
    ios_prepare();
#endif
    SDL_SetMainReady();
    SDL_InitSubSystem(SDL_INIT_VIDEO);          /* AppKit, on the main thread */
    pthread_attr_init(&at);
    pthread_attr_setstacksize(&at, 64u << 20);  /* the Xbox main thread's frames run deep */
    if (pthread_create(&t, &at, game_thread, NULL) != 0) return ot_game_main(argc, argv);
    while (!s_done) {
        CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.004, true);
        if (SDL_WasInit(SDL_INIT_VIDEO)) SDL_PumpEvents();
    }
    pthread_join(t, NULL);
    return s_ret;
}
