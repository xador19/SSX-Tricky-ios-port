/* SPDX-License-Identifier: GPL-3.0-only
 * iOS port: on-screen controls, after JSRF Unleashed's NvTouchPad
 * (port/ios/jsrf_ios.m there): a stick under the left thumb, centred where
 * the thumb lands, and the pad's buttons under the right. Drawn, not images.
 *
 * SSX's layout: A B X Y as on the controller; LB and LT above the stick, RB
 * and RT above the face buttons (grabs and tweaks); Back and Start at the top.
 * A thumb can slide from one button to the next.
 *
 * The state goes out through ot_touch_poll (ot_apple_gc.m reads it for player
 * 1 when no controller is connected). Settings (ot_ios_settings.m): Automatic
 * shows the controls only while no controller is connected; Always; Off. */
#import <UIKit/UIKit.h>
#import <GameController/GameController.h>
#include <math.h>
#include <stdio.h>

extern int   g_ot_touch_mode;
extern float g_ot_touch_opacity;
extern float g_ot_touch_size;

enum { TB_A, TB_B, TB_X, TB_Y, TB_LB, TB_RB, TB_LT, TB_RT, TB_BACK, TB_START, TB_COUNT };
static NSString *const k_label[TB_COUNT] = { @"A", @"B", @"X", @"Y", @"LB", @"RB", @"LT", @"RT", @"BACK", @"START" };
static const unsigned short k_bit[TB_COUNT] = { 0x1000, 0x2000, 0x4000, 0x8000, 0x0100, 0x0200, 0, 0, 0x0020, 0x0010 };
#define TT_TOUCHES 12

/* What the pad holds, for the game thread (plain stores: one writer). */
static volatile unsigned short g_tb;
static volatile unsigned char  g_tlt, g_trt;
static volatile short g_tx, g_ty;
static volatile int   g_tvisible;

int ot_touch_poll(unsigned short *buttons, unsigned char *lt, unsigned char *rt, short axes[4])
{
    if (!g_tvisible) return 0;
    *buttons = g_tb;
    *lt = g_tlt;
    *rt = g_trt;
    axes[0] = g_tx; axes[1] = g_ty; axes[2] = 0; axes[3] = 0;
    return 1;
}

@interface OTTouchPad : UIView
- (void)reset;
@end

@implementation OTTouchPad {
    CGPoint _c[TB_COUNT];
    CGFloat _r[TB_COUNT];
    int     _held[TB_COUNT];
    const void *_touch[TT_TOUCHES];
    int         _on[TT_TOUCHES];      /* a button, or -1 for the stick */
    const void *_stick;
    CGPoint _home, _centre, _at;
    CGFloat _reach;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        self.multipleTouchEnabled = YES;
        self.contentMode = UIViewContentModeRedraw;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    }
    return self;
}

- (void)layoutSubviews
{
    UIEdgeInsets in = self.safeAreaInsets;
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat k = g_ot_touch_size * fmin(1.25, fmax(0.8, fmin(W, H) / 390.0));
    CGFloat r = 29 * k, gap = r * 1.78, sh = r * 0.9;
    CGFloat cx = W - in.right - 22 * k - gap - r, cy = H - fmax(in.bottom, 10) - 12 * k - gap - r;
    int i;
    [super layoutSubviews];
    _c[TB_A] = CGPointMake(cx, cy + gap);
    _c[TB_B] = CGPointMake(cx + gap, cy);
    _c[TB_X] = CGPointMake(cx - gap, cy);
    _c[TB_Y] = CGPointMake(cx, cy - gap);
    for (i = TB_A; i <= TB_Y; i++) _r[i] = r;
    _c[TB_RB] = CGPointMake(cx - gap * 0.8, cy - gap * 2.1);   _r[TB_RB] = sh;
    _c[TB_RT] = CGPointMake(cx + gap * 0.8, cy - gap * 2.3);   _r[TB_RT] = sh;
    _reach = 58 * k;
    _home = CGPointMake(in.left + 26 * k + _reach, H - fmax(in.bottom, 10) - 16 * k - _reach);
    _c[TB_LB] = CGPointMake(_home.x + gap * 0.8, _home.y - _reach - gap * 1.1);  _r[TB_LB] = sh;
    _c[TB_LT] = CGPointMake(_home.x - gap * 0.6, _home.y - _reach - gap * 1.3);  _r[TB_LT] = sh;
    _c[TB_BACK]  = CGPointMake(W * 0.5 - 52 * k, fmax(in.top, 8) + 22 * k);      _r[TB_BACK] = 21 * k;
    _c[TB_START] = CGPointMake(W * 0.5 + 52 * k, fmax(in.top, 8) + 22 * k);      _r[TB_START] = 21 * k;
    [self setNeedsDisplay];
}

- (void)reset
{
    int i;
    for (i = 0; i < TT_TOUCHES; i++) _touch[i] = NULL;
    _stick = NULL;
    [self publish];
}

static void draw_circle(CGPoint c, CGFloat r, CGFloat fill, CGFloat line)
{
    UIBezierPath *p = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x - r, c.y - r, 2 * r, 2 * r)];
    [[UIColor colorWithWhite:1 alpha:fill * g_ot_touch_opacity] setFill];
    [p fill];
    [[UIColor colorWithWhite:1 alpha:line * g_ot_touch_opacity] setStroke];
    p.lineWidth = 2;
    [p stroke];
}

- (void)drawRect:(CGRect)rect
{
    int i;
    (void)rect;
    for (i = 0; i < TB_COUNT; i++) {
        CGFloat fs = _r[i] * (i >= TB_LB ? (i >= TB_BACK ? 0.42 : 0.56) : 0.78);
        NSDictionary *at = @{ NSFontAttributeName : [UIFont systemFontOfSize:fs weight:UIFontWeightBold],
                              NSForegroundColorAttributeName : [UIColor colorWithWhite:1 alpha:0.95 * g_ot_touch_opacity] };
        CGSize sz = [k_label[i] sizeWithAttributes:at];
        draw_circle(_c[i], _r[i], _held[i] ? 0.45 : 0.16, 0.6);
        [k_label[i] drawAtPoint:CGPointMake(_c[i].x - sz.width / 2, _c[i].y - sz.height / 2) withAttributes:at];
    }
    {
        CGPoint c = _stick ? _centre : _home, kn = c;
        if (_stick) {
            CGFloat dx = _at.x - c.x, dy = _at.y - c.y, d = sqrt(dx * dx + dy * dy);
            if (d > _reach) { dx *= _reach / d; dy *= _reach / d; }
            kn = CGPointMake(c.x + dx, c.y + dy);
        }
        draw_circle(c, _reach, 0.08, _stick ? 0.45 : 0.3);
        draw_circle(kn, _reach * 0.42, _stick ? 0.45 : 0.25, 0.6);
    }
}

- (int)buttonAt:(CGPoint)p
{
    int i, best = -1;
    CGFloat bd = 1e9;
    for (i = 0; i < TB_COUNT; i++) {
        CGFloat dx = p.x - _c[i].x, dy = p.y - _c[i].y, d = sqrt(dx * dx + dy * dy);
        if (d < _r[i] * 1.3 && d < bd) { bd = d; best = i; }
    }
    return best;
}

- (void)publish
{
    int i, held[TB_COUNT] = { 0 };
    unsigned short b = 0;
    for (i = 0; i < TT_TOUCHES; i++)
        if (_touch[i] && _on[i] >= 0) held[_on[i]] = 1;
    for (i = 0; i < TB_COUNT; i++) {
        _held[i] = held[i];
        if (held[i]) b |= k_bit[i];
    }
    g_tlt = held[TB_LT] ? 255 : 0;
    g_trt = held[TB_RT] ? 255 : 0;
    if (_stick) {
        CGFloat dx = (_at.x - _centre.x) / _reach, dy = (_at.y - _centre.y) / _reach;
        CGFloat d = sqrt(dx * dx + dy * dy);
        if (d > 1) { dx /= d; dy /= d; }
        g_tx = (short)(dx * 32767);
        g_ty = (short)(-dy * 32767);                  /* the pad's y is up */
        if (dx < -0.6) b |= 0x0004;                   /* and the d-pad, for menus */
        if (dx >  0.6) b |= 0x0008;
        if (dy < -0.6) b |= 0x0001;
        if (dy >  0.6) b |= 0x0002;
    } else {
        g_tx = g_ty = 0;
    }
    g_tb = b;
    [self setNeedsDisplay];
}

- (int)slotOf:(UITouch *)t
{
    int i;
    for (i = 0; i < TT_TOUCHES; i++) if (_touch[i] == (__bridge const void *)t) return i;
    return -1;
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event
{
    (void)event;
    for (UITouch *t in touches) {
        CGPoint p = [t locationInView:self];
        int k = [self buttonAt:p], i;
        for (i = 0; i < TT_TOUCHES && _touch[i]; i++) { }
        if (i == TT_TOUCHES) break;
        if (k >= 0) {
            _touch[i] = (__bridge const void *)t; _on[i] = k;
        } else if (!_stick && p.x < self.bounds.size.width * 0.5) {
            CGFloat lo = self.safeAreaInsets.left + _reach * 0.6;
            _touch[i] = (__bridge const void *)t; _on[i] = -1;
            _stick = (__bridge const void *)t;
            _centre = CGPointMake(fmax(p.x, lo), fmin(p.y, self.bounds.size.height - _reach * 0.6));
            _at = p;
        }
    }
    [self publish];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event
{
    (void)event;
    for (UITouch *t in touches) {
        int i = [self slotOf:t], k;
        CGPoint p = [t locationInView:self];
        if (i < 0) continue;
        if (_on[i] < 0) { _at = p; continue; }
        k = [self buttonAt:p];
        if (k >= 0) _on[i] = k;                        /* slid onto another button */
    }
    [self publish];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event
{
    (void)event;
    for (UITouch *t in touches) {
        int i = [self slotOf:t];
        if (i < 0) continue;
        if (_touch[i] == _stick) _stick = NULL;
        _touch[i] = NULL;
    }
    [self publish];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event
{
    [self touchesEnded:touches withEvent:event];
}
@end

/* Put the pad over SDL's view once there is one, and show or hide it as
 * controllers come and go. Main thread (a timer from the scene delegate). */
static OTTouchPad *s_pad;

static BOOL controller_connected(void)
{
    for (GCController *c in [GCController controllers])
        if (c.extendedGamepad) return YES;
    return NO;
}

void ot_panel_attach(UIView *host);
void ot_panel_front(void);

/* the panel changed the touch controls' settings: show them as they now are */
void ot_touch_refresh(void)
{
    if (!s_pad) return;
    if (g_ot_touch_mode == 2) { [s_pad reset]; s_pad.hidden = YES; g_tvisible = 0; }
    [s_pad setNeedsLayout];
    [s_pad setNeedsDisplay];
}

void ot_touch_tick(UIWindowScene *scene)
{
    UIView *host = nil;
    BOOL show;
    /* SDL's own window: the one whose view controller is SDL's. iOS adds
     * windows of its own to the scene (a UITrackingWindowView's, on an
     * iPhone Duo), and the last window with a view controller was one of
     * them -- the controls and the settings button went there, unseen. */
    for (UIWindow *w in scene.windows)
        if (!w.hidden && w.rootViewController.view &&
            [NSStringFromClass([w.rootViewController class]) hasPrefix:@"SDL"])
            host = w.rootViewController.view;
    if (!host) return;
    ot_panel_attach(host);                    /* the settings gear (ot_ios_panel.m) */
    if (g_ot_touch_mode == 2) {
        if (s_pad && !s_pad.hidden) { [s_pad reset]; s_pad.hidden = YES; }
        g_tvisible = 0;
        ot_panel_front();
        return;
    }
    if (!s_pad || s_pad.superview != host) {
        [s_pad removeFromSuperview];
        s_pad = [[OTTouchPad alloc] initWithFrame:host.bounds];
        [host addSubview:s_pad];
        printf("[ios] touch controls attached (%s)\n", g_ot_touch_mode == 1 ? "always" : "automatic");
        fflush(stdout);
    }
    [host bringSubviewToFront:s_pad];
    ot_panel_front();
    show = g_ot_touch_mode == 1 || !controller_connected();
    if (show != !s_pad.hidden || show != (BOOL)g_tvisible) {
        if (!show) [s_pad reset];
        s_pad.hidden = !show;
        g_tvisible = show;
        printf("[ios] touch controls %s\n", show ? "shown" : "hidden (controller)");
        fflush(stdout);
    }
}
