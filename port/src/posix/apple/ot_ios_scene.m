/* SPDX-License-Identifier: GPL-3.0-only
 * iOS port: the scene the app declares (port/ios/Info.plist.in,
 * UIApplicationSceneManifest). iOS 26+ ends an app that does not adopt the
 * scene lifecycle; SDL2 (patched, SDL_iosport_attach_scene) puts each of its
 * windows in this scene. Nothing else happens here. */
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <GameController/GameController.h>
#include <stdio.h>
void ot_touch_tick(UIWindowScene *scene);

@interface OTSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (strong, nonatomic) UIWindow *window;
@end

/* Auto pause: the game stops at the end of its frame (d3d8_PresentFrame)
 * and its sound pauses while the app is not in front -- the app switcher,
 * the home screen, a call, Notification Centre -- and both go on where they
 * were when it is back. */
extern volatile int g_ot_app_away;
void ot_audio_pause(int on);
void ot_gc_rumble_stop_all(void);

extern volatile unsigned g_ot_race_hud_ms;   /* hud_anchor.c */
extern volatile int g_ot_inject_start;      /* ot_apple_gc.m */
unsigned int GetTickCount(void);
static BOOL s_was_racing;

static void app_away(BOOL away, const char *why)
{
    if (away == (BOOL)g_ot_app_away) return;
    if (away) s_was_racing = g_ot_race_hud_ms && GetTickCount() - g_ot_race_hud_ms < 600;
    printf("[ios] %s: %s\n", why, away ? "pausing" : "resuming");
    fflush(stdout);
    if (away) {
        g_ot_app_away = 1;
        ot_audio_pause(1);
        ot_gc_rumble_stop_all();
    } else {
        /* a call or Siri may have taken the audio session */
        [[AVAudioSession sharedInstance] setActive:YES error:nil];
        ot_audio_pause(0);
        g_ot_app_away = 0;
        /* back in a race: open its pause menu, so play does not just go on
         * (Settings: "Pause menu on return") */
        if (s_was_racing) {
            id v = [[NSUserDefaults standardUserDefaults] objectForKey:@"pause_on_return"];
            if (!v || [v boolValue])
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                    g_ot_inject_start = 8;
                    printf("[ios] back in a race: pause menu\n");
                    fflush(stdout);
                });
        }
    }
}

@implementation OTSceneDelegate
/* Hot phone: at 120 fps, 60 while iOS calls the heat serious or critical
 * (the step before it slows the processors), the chosen rate again once it
 * is back to nominal or fair. Settings: "60 fps when hot". */
void fps_cap_set_live(int cap);
int fps_cap_current(void);
static int s_chosen_cap;

/* The frame rate the game should have now: the chosen one (above 60) in a
 * race, 60 in the menus (nothing there gains from more, and they kept the
 * phone hot), and 60 in a race too while the phone is hot. Every second. */
extern volatile unsigned g_ot_race_hud_ms;
unsigned int GetTickCount(void);
static void thermal_check(void)
{
    NSProcessInfoThermalState t = [NSProcessInfo processInfo].thermalState;
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:@"cool_down"];
    const char *names[] = { "nominal", "fair", "serious", "critical" };
    int hot = t >= NSProcessInfoThermalStateSerious && !(v && ![v boolValue]);
    int racing = g_ot_race_hud_ms && GetTickCount() - g_ot_race_hud_ms < 1000;
    int want;
    static int said = -1;
    if (!s_chosen_cap) s_chosen_cap = fps_cap_current();
    if (s_chosen_cap <= 60) return;
    want = racing && !hot ? s_chosen_cap : 60;
    if (want != fps_cap_current()) {
        fps_cap_set_live(want);
        printf("[ios] %s, phone %s: %d fps\n", racing ? "race" : "menus", names[t & 3], want);
        fflush(stdout);
    }
    (void)said;
}

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session
      options:(UISceneConnectionOptions *)options
{
    (void)scene; (void)session; (void)options;
    /* the heat, logged for measuring (no change of frame rate) */
    [[NSNotificationCenter defaultCenter] addObserverForName:NSProcessInfoThermalStateDidChangeNotification
                                                      object:nil queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) {
        const char *names[] = { "nominal", "fair", "serious", "critical" };
        (void)n;
        printf("[ios] phone heat: %s\n", names[[NSProcessInfo processInfo].thermalState & 3]);
        fflush(stdout);
    }];
    /* No automatic 60 / 120 switching (the player picks one: Frame rate).
     * thermal_check is kept for a later, opt-in use. */
    (void)thermal_check;
    /* The on-screen controls (ot_ios_touch.m): put over SDL's view once it
     * exists, shown or hidden as controllers come and go. */
    if ([scene isKindOfClass:[UIWindowScene class]]) {
        UIWindowScene *ws = (UIWindowScene *)scene;
        [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
            (void)t;
            ot_touch_tick(ws);
        }];
    }
}
- (void)sceneWillResignActive:(UIScene *)scene     { (void)scene; app_away(YES, "app inactive"); }
- (void)sceneDidEnterBackground:(UIScene *)scene     { (void)scene; app_away(YES, "app in background"); }
- (void)sceneDidBecomeActive:(UIScene *)scene        { (void)scene; app_away(NO, "app active"); }
@end
