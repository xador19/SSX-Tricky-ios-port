/* SPDX-License-Identifier: GPL-3.0-only
 * iOS/macOS port: controllers read straight from Apple's GameController
 * framework, as JSRF Unleashed's src/input/xinput_gc.m does. SDL2's iOS
 * driver opened the Xbox pad here but never saw a button change, while
 * GameController itself reported every press (measured on an iPhone).
 *
 * Port n is the n-th controller with an extended gamepad -- every modern pad
 * (Xbox, DualSense, DualShock 4, Switch Pro, MFi). Values in the Xbox pad's
 * terms (port/src/posix/ot_pad.c fills XINPUT_GAMEPAD from them). */
#import <GameController/GameController.h>
#include <stdio.h>

enum {
    GC_DPAD_UP = 0x0001, GC_DPAD_DOWN = 0x0002, GC_DPAD_LEFT = 0x0004, GC_DPAD_RIGHT = 0x0008,
    GC_START = 0x0010, GC_BACK = 0x0020, GC_LTHUMB = 0x0040, GC_RTHUMB = 0x0080,
    GC_LSHOULDER = 0x0100, GC_RSHOULDER = 0x0200,
    GC_A = 0x1000, GC_B = 0x2000, GC_X = 0x4000, GC_Y = 0x8000
};

static void note_pad(unsigned port, GCController *c)
{
    static const void *seen[4];
    const void *id = (__bridge const void *)c;
    if (port >= 4 || seen[port] == id) return;
    if (c) printf("[PAD] port %u: %s (GameController)\n", port, c.vendorName ? c.vendorName.UTF8String : "controller");
    else if (seen[port]) printf("[PAD] port %u: controller gone\n", port);
    fflush(stdout);
    seen[port] = id;
}

static GCExtendedGamepad *pad_for(unsigned port)
{
    NSUInteger slot = 0;
    for (GCController *c in [GCController controllers]) {
        GCExtendedGamepad *g = c.extendedGamepad;
        if (!g) continue;
        if (slot == (NSUInteger)port) { note_pad(port, c); return g; }
        slot++;
    }
    note_pad(port, nil);
    return nil;
}

static unsigned char b255(GCControllerButtonInput *b)
{
    float v = b ? b.value : 0.0f;
    if (v <= 0.0f) return 0;
    if (v >= 1.0f) return 255;
    return (unsigned char)(v * 255.0f + 0.5f);
}

static short axis16(GCControllerAxisInput *a)
{
    float v = a ? a.value : 0.0f;
    if (v >= 1.0f) return 32767;
    if (v <= -1.0f) return -32768;
    return (short)(v * 32767.0f);
}

/* 1 and the pad's state if a controller serves this port, 0 if none. */
/* Polls left with Start pressed for player 1 (ot_ios_scene.m: the pause menu
 * on coming back to the app in a race). */
volatile int g_ot_inject_start;

static int poll_inner(unsigned port, unsigned short *buttons, unsigned char *lt, unsigned char *rt, short axes[4]);

int ot_gc_poll(unsigned port, unsigned short *buttons, unsigned char *lt, unsigned char *rt, short axes[4])
{
    int r = poll_inner(port, buttons, lt, rt, axes);
    if (port == 0 && g_ot_inject_start > 0) {
        g_ot_inject_start--;
        if (!r) { *buttons = 0; *lt = *rt = 0; axes[0] = axes[1] = axes[2] = axes[3] = 0; }
        *buttons |= GC_START;
        return 1;
    }
    return r;
}

static int poll_inner(unsigned port, unsigned short *buttons, unsigned char *lt, unsigned char *rt, short axes[4])
{
    @autoreleasepool {
        GCExtendedGamepad *g = pad_for(port);
        unsigned short b = 0;
        extern int ot_touch_poll(unsigned short *, unsigned char *, unsigned char *, short[4]) __attribute__((weak));
        unsigned short tb = 0;
        unsigned char tlt = 0, trt = 0;
        short tax[4] = { 0, 0, 0, 0 };
        /* player 1: the on-screen controls too, whenever they are showing
         * (ot_ios_touch.m), together with a controller if there is one */
        int touch = port == 0 && ot_touch_poll && ot_touch_poll(&tb, &tlt, &trt, tax);
        if (!g) {
            if (!touch) return 0;
            *buttons = tb; *lt = tlt; *rt = trt;
            axes[0] = tax[0]; axes[1] = tax[1]; axes[2] = tax[2]; axes[3] = tax[3];
            return 1;
        }
        if (g.dpad.up.pressed)          b |= GC_DPAD_UP;
        if (g.dpad.down.pressed)        b |= GC_DPAD_DOWN;
        if (g.dpad.left.pressed)        b |= GC_DPAD_LEFT;
        if (g.dpad.right.pressed)       b |= GC_DPAD_RIGHT;
        if (g.buttonMenu.pressed)       b |= GC_START;
        if (g.buttonOptions.pressed)    b |= GC_BACK;
        if (g.leftThumbstickButton.pressed)  b |= GC_LTHUMB;
        if (g.rightThumbstickButton.pressed) b |= GC_RTHUMB;
        if (g.leftShoulder.pressed)     b |= GC_LSHOULDER;
        if (g.rightShoulder.pressed)    b |= GC_RSHOULDER;
        {   /* View + Menu held a second: the settings panel (ot_ios_panel.m) */
            static CFAbsoluteTime since;
            static int fired;
            if (port == 0 && g.buttonMenu.pressed && g.buttonOptions.pressed) {
                if (!since) since = CFAbsoluteTimeGetCurrent();
                if (!fired && CFAbsoluteTimeGetCurrent() - since > 1.0) {
                    extern void ot_panel_open(void) __attribute__((weak));
                    fired = 1;
                    if (ot_panel_open) dispatch_async(dispatch_get_main_queue(), ^{ ot_panel_open(); });
                }
            } else {
                since = 0;
                fired = 0;
            }
        }
        if (g.buttonA.pressed)          b |= GC_A;
        if (g.buttonB.pressed)          b |= GC_B;
        if (g.buttonX.pressed)          b |= GC_X;
        if (g.buttonY.pressed)          b |= GC_Y;
        *buttons = b;
        *lt = b255(g.leftTrigger);
        *rt = b255(g.rightTrigger);
        axes[0] = axis16(g.leftThumbstick.xAxis);      /* both APIs: Y up */
        axes[1] = axis16(g.leftThumbstick.yAxis);
        axes[2] = axis16(g.rightThumbstick.xAxis);
        axes[3] = axis16(g.rightThumbstick.yAxis);
        if (touch) {
            int i;
            *buttons |= tb;
            if (tlt > *lt) *lt = tlt;
            if (trt > *rt) *rt = trt;
            if (tax[0] || tax[1]) for (i = 0; i < 2; i++) axes[i] = tax[i];   /* a thumb on the stick wins */
        }
        return 1;
    }
}

/* ---- vibration -------------------------------------------------------------
 * After JSRF Unleashed's src/input/xinput_gc.m (nv_gc_rumble). The game sets
 * two motor speeds, as on the Xbox pad: the left slow and heavy, the right
 * fast and light. Core Haptics has no motors: each controller (its
 * GCDeviceHaptics) gets an engine playing one long continuous event whose
 * strength follows the stronger motor and whose sharpness follows how much
 * of it is the light one. With no controller and the on-screen controls in
 * use, the phone itself. A failure worth another try is tried again after
 * 1, 2, 4... up to 30 seconds. Settings: "Vibration" (g_ot_vibration). */
#import <CoreHaptics/CoreHaptics.h>

int g_ot_vibration = 1;
#define RUMBLE_SLOTS 5                  /* 4 controller ports, then the phone */
static CHHapticEngine *g_rb_engine[RUMBLE_SLOTS];
static id g_rb_player[RUMBLE_SLOTS];
static const void *g_rb_owner[RUMBLE_SLOTS];
static int    g_rb_failed[RUMBLE_SLOTS], g_rb_running[RUMBLE_SLOTS], g_rb_tries[RUMBLE_SLOTS];
static double g_rb_next[RUMBLE_SLOTS];
static float  g_rb_level[RUMBLE_SLOTS], g_rb_sharp[RUMBLE_SLOTS];

static void rumble_retry_later(int s, const char *what, NSError *err)
{
    double wait = g_rb_tries[s] >= 5 ? 30.0 : (double)(1 << g_rb_tries[s]);
    g_rb_tries[s]++;
    g_rb_next[s] = CFAbsoluteTimeGetCurrent() + wait;
    if (g_rb_tries[s] <= 6)
        printf("[RUMBLE] %s: %s -- tried again in %.0f s\n", what, err ? err.localizedDescription.UTF8String : "?", wait);
    fflush(stdout);
}

static GCController *controller_for(unsigned port)
{
    NSUInteger slot = 0;
    for (GCController *c in [GCController controllers]) {
        if (!c.extendedGamepad) continue;
        if (slot == (NSUInteger)port) return c;
        slot++;
    }
    return nil;
}

static void rumble_drop(int s)
{
    if (g_rb_player[s]) [(id<CHHapticPatternPlayer>)g_rb_player[s] stopAtTime:CHHapticTimeImmediate error:nil];
    if (g_rb_engine[s]) [g_rb_engine[s] stopWithCompletionHandler:nil];
    g_rb_player[s] = nil;
    g_rb_engine[s] = nil;
    g_rb_running[s] = 0;
    g_rb_level[s] = g_rb_sharp[s] = -1.0f;
}

static int rumble_ready(int s, GCController *c)
{
    NSError *err = nil;
    CHHapticEngine *e = nil;
    if (g_rb_player[s]) return 1;
    if (g_rb_failed[s]) return 0;
    if (g_rb_tries[s] && CFAbsoluteTimeGetCurrent() < g_rb_next[s]) return 0;
    if (c) {
        GCDeviceHaptics *h = c.haptics;
        if (h) e = [h createEngineWithLocality:GCHapticsLocalityDefault];
    } else if (CHHapticEngine.capabilitiesForHardware.supportsHaptics) {
        e = [[CHHapticEngine alloc] initAndReturnError:&err];
    }
    if (!e) {
        g_rb_failed[s] = 1;
        printf("[RUMBLE] %s: no haptics\n", c ? (c.vendorName ? c.vendorName.UTF8String : "the controller") : "this phone");
        fflush(stdout);
        return 0;
    }
    e.playsHapticsOnly = YES;
    {
        int slot = s;
        e.resetHandler = ^{ g_rb_player[slot] = nil; g_rb_running[slot] = 0; g_rb_level[slot] = -1.0f; };
        e.stoppedHandler = ^(CHHapticEngineStoppedReason r) { (void)r; g_rb_running[slot] = 0; g_rb_level[slot] = -1.0f; };
    }
    if (![e startAndReturnError:&err]) {
        rumble_retry_later(s, "the haptic engine did not start", err);
        return 0;
    }
    {
        CHHapticEventParameter *in = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:1.0f];
        CHHapticEventParameter *sh = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:0.5f];
        id pl = nil;
        if (c) {    /* a controller: a plain player (no advanced one there), one hour long */
            CHHapticEvent *ev = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous
                                                              parameters:@[in, sh] relativeTime:0 duration:3600.0];
            CHHapticPattern *p = [[CHHapticPattern alloc] initWithEvents:@[ev] parameters:@[] error:&err];
            pl = p ? [e createPlayerWithPattern:p error:&err] : nil;
        } else {    /* the phone: an advanced player that loops */
            CHHapticEvent *ev = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous
                                                              parameters:@[in, sh] relativeTime:0 duration:30.0];
            CHHapticPattern *p = [[CHHapticPattern alloc] initWithEvents:@[ev] parameters:@[] error:&err];
            id<CHHapticAdvancedPatternPlayer> ap = p ? [e createAdvancedPlayerWithPattern:p error:&err] : nil;
            ap.loopEnabled = YES;
            pl = ap;
        }
        if (!pl) {
            rumble_retry_later(s, "no pattern player", err);
            [e stopWithCompletionHandler:nil];
            return 0;
        }
        g_rb_engine[s] = e;
        g_rb_player[s] = pl;
    }
    printf("[RUMBLE] %s: haptics ready\n", c ? (c.vendorName ? c.vendorName.UTF8String : "the controller") : "this phone");
    fflush(stdout);
    g_rb_tries[s] = 0;
    return 1;
}

/* The game's two motors (0..1) for this port; allow_device: the phone may
 * shake (no controller there, on-screen controls in use). */
int ot_gc_rumble(unsigned port, float lo, float hi, int allow_device)
{
    if (port >= 4) return 0;
    @autoreleasepool {
        GCController *c = controller_for(port);
        int s = c ? (int)port : (allow_device && port == 0 ? 4 : -1);
        const void *owner = (__bridge const void *)c;
        float level = lo > hi ? lo : hi, sharp;
        id<CHHapticPatternPlayer> pl;
        NSError *err = nil;
        if (!g_ot_vibration) level = 0.0f;
        if (c && g_rb_owner[port] != owner) {
            rumble_drop((int)port);
            g_rb_owner[port] = owner;
            g_rb_failed[port] = 0;
            g_rb_tries[port] = 0;
        }
        if (!c && g_rb_engine[port]) { rumble_drop((int)port); g_rb_owner[port] = NULL; }
        if (s != 4 && g_rb_engine[4] && g_rb_running[4]) {
            [(id<CHHapticPatternPlayer>)g_rb_player[4] stopAtTime:CHHapticTimeImmediate error:nil];
            g_rb_running[4] = 0;
        }
        if (s < 0) return 0;
        if (level < 0.02f) {
            if (g_rb_running[s]) {
                [(id<CHHapticPatternPlayer>)g_rb_player[s] stopAtTime:CHHapticTimeImmediate error:nil];
                g_rb_running[s] = 0;
            }
            return 1;
        }
        if (!rumble_ready(s, c)) return 0;
        pl = g_rb_player[s];
        if (level > 1.0f) level = 1.0f;
        sharp = (lo + hi) > 0.0f ? hi / (lo + hi) : 0.5f;
        if (!g_rb_running[s]) {
            if (![pl startAtTime:CHHapticTimeImmediate error:&err]) {
                [g_rb_engine[s] startAndReturnError:nil];   /* stopped while the app was away */
                if (![pl startAtTime:CHHapticTimeImmediate error:&err]) { g_rb_player[s] = nil; return 0; }
            }
            g_rb_running[s] = 1;
            g_rb_level[s] = g_rb_sharp[s] = -1.0f;
        }
        if (fabsf(level - g_rb_level[s]) > 0.03f || fabsf(sharp - g_rb_sharp[s]) > 0.05f) {
            CHHapticDynamicParameter *pi = [[CHHapticDynamicParameter alloc]
                initWithParameterID:CHHapticDynamicParameterIDHapticIntensityControl value:level relativeTime:0];
            CHHapticDynamicParameter *ps = [[CHHapticDynamicParameter alloc]
                initWithParameterID:CHHapticDynamicParameterIDHapticSharpnessControl value:(sharp - 0.5f) * 0.8f relativeTime:0];
            [pl sendParameters:@[pi, ps] atTime:CHHapticTimeImmediate error:nil];
            g_rb_level[s] = level;
            g_rb_sharp[s] = sharp;
        }
        return 1;
    }
}

/* Everything still: the app going away (ot_ios_scene.m). Main thread. */
void ot_gc_rumble_stop_all(void)
{
    int s;
    for (s = 0; s < RUMBLE_SLOTS; s++)
        if (g_rb_running[s]) {
            [(id<CHHapticPatternPlayer>)g_rb_player[s] stopAtTime:CHHapticTimeImmediate error:nil];
            g_rb_running[s] = 0;
        }
}
