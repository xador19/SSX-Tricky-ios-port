/* SPDX-License-Identifier: GPL-3.0-only
 * iOS port: the app's page in the Settings app (port/ios/Settings.bundle)
 * turned into the game's XBOX_* options before it starts.
 *
 * Order (ot_apple_main.c, ios_prepare): Documents/"SSX Tricky env.txt" first
 * and wins; then these, without overwriting; then the built-in defaults.
 *
 * The picture: "Fill screen" renders at the screen's own shape (the Duo's
 * inner screen is about 1.42:1 in landscape) with XBOX_ASPECT=auto, so the
 * game draws a wider view rather than a stretched one; "Original 4:3" renders
 * 4:3 and the picture is pillarboxed. The resolution is a share of the
 * screen's pixels (or the Xbox's 640x480). */
#import <UIKit/UIKit.h>
#include <stdio.h>
#include <stdlib.h>

static NSString *pref(NSString *key, NSString *def)
{
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    if ([v isKindOfClass:[NSString class]]) return v;
    if ([v isKindOfClass:[NSNumber class]]) return [v stringValue];
    return def;
}

static int pref_bool(NSString *key, int def)
{
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    return v ? [v boolValue] : def;
}

static void set(const char *k, const char *v)
{
    if (setenv(k, v, 0) == 0 && !strcmp(getenv(k), v))
        printf("[ios] setting %s=%s\n", k, v);
}

/* The touch controls read these (ot_ios_touch.m). */
int   g_ot_touch_mode = 0;          /* 0 automatic, 1 always, 2 off */
float g_ot_touch_opacity = 0.6f;
float g_ot_touch_size = 1.0f;

void ot_ios_settings_apply(void)
{
    @autoreleasepool {
        /* The screen the app is on: on the iPhone Duo [UIScreen mainScreen]
         * reported the outer screen (2034x1398) while the app was on the
         * inner one (2670x1878 drawable). The window scene knows. */
        UIScreen *scr = [UIScreen mainScreen];
        for (UIScene *s in [UIApplication sharedApplication].connectedScenes)
            if ([s isKindOfClass:[UIWindowScene class]]) { scr = ((UIWindowScene *)s).screen; break; }
        CGSize px = CGSizeMake(scr.bounds.size.width * scr.nativeScale, scr.bounds.size.height * scr.nativeScale);
        double sw = fmax(px.width, px.height), sh = fmin(px.width, px.height);
        NSString *mode = pref(@"screen_mode", @"fill");
        NSString *scale = pref(@"render_scale", @"75");
        int fill = ![mode isEqualToString:@"43"];
        char buf[64];
        unsigned w, h;

        if ([scale isEqualToString:@"xbox"]) {
            h = 480;
        } else {
            double s = [scale doubleValue] / 100.0;
            if (s < 0.25 || s > 1.0) s = 0.75;
            h = (unsigned)(sh * s);
        }
        h &= ~1u;
        if (h < 480) h = 480;
        w = fill ? ((unsigned)(h * (sw / sh)) & ~1u) : (h * 4 / 3) & ~1u;
        snprintf(buf, sizeof buf, "%ux%u", w, h);
        set("XBOX_RENDER", buf);
        if (fill) set("XBOX_ASPECT", "auto");
        /* menus: their 4:3 frame widened to the whole screen ("stretch",
         * 6.5% on the Duo's inner screen: drawn as a race is, from 0,0) or
         * with bars at the sides. ("fill", zoomed with the top and bottom
         * off the screen, drew a black bar at the top on the iPhone: test
         * only, through "SSX Tricky env.txt".) */
        set("OT_MENU_FIT", pref_bool(@"menu_fill", 1) ? "stretch" : "fit");
        /* the menus across the whole screen too (the game's widescreen menus) */
        if (fill && pref_bool(@"wide_menus", 0)) set("XBOX_WIDE_MENUS", "169");
        printf("[ios] screen %.0fx%.0f px, picture %s\n", sw, sh, fill ? "fill (wider view)" : "4:3");

        {   extern int g_ot_vibration; g_ot_vibration = pref_bool(@"vibration", 1); }
        set("XBOX_FPS_CAP", pref(@"fps", @"60").UTF8String);   /* 120: ProMotion (Info.plist) */
        set("XBOX_MSAA", pref(@"msaa", @"1").UTF8String);
        /* sharp textures on surfaces seen at a shallow angle (the snow) */
        set("XBOX_ANISO", pref(@"aniso", @"16").UTF8String);
        set("XBOX_SHOW_FPS", pref_bool(@"show_fps", 0) ? "1" : "0");

        if (!pref_bool(@"hd_textures", 1)) set("XBOX_HD_TEXTURES", "0");
        set("XBOX_HD_TEXTURES_MENUS", pref_bool(@"hd_menus", 1) ? "1" : "0");
        set("XBOX_HD_TEXTURES_MB", pref(@"hd_mb", @"1024").UTF8String);
        set("XBOX_HD_TEXTURES_THREADS", "3");

        {
            NSString *t = pref(@"touch_mode", @"auto");
            const char *e = getenv("OT_TOUCH");          /* the env file can say auto/on/off */
            if (e) t = [NSString stringWithUTF8String:e];
            g_ot_touch_mode = [t isEqualToString:@"on"] ? 1 : [t isEqualToString:@"off"] ? 2 : 0;
            g_ot_touch_opacity = [pref(@"touch_opacity", @"0.6") floatValue];
            g_ot_touch_size = [pref(@"touch_size", @"1.0") floatValue];
            if (g_ot_touch_opacity < 0.1f || g_ot_touch_opacity > 1.0f) g_ot_touch_opacity = 0.6f;
            if (g_ot_touch_size < 0.7f || g_ot_touch_size > 1.5f) g_ot_touch_size = 1.0f;
        }
        fflush(stdout);
    }
}
