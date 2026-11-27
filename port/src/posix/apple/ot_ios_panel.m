/* SPDX-License-Identifier: GPL-3.0-only
 * iOS port: the in-game settings. A tap anywhere shows a gear button in the
 * top-right corner for a few seconds; the gear opens a panel over the game
 * with the same choices as the Settings app's page (port/ios/Settings.bundle,
 * the same NSUserDefaults keys, read at start by ot_ios_settings.m).
 *
 * The touch controls' choices take effect at once; the picture and the HD
 * textures are set when the game starts, so the panel offers to quit (open
 * SSX Tricky again from the home screen). */
#import <UIKit/UIKit.h>
#include <stdio.h>
#include <stdlib.h>
#include <objc/runtime.h>

extern int   g_ot_touch_mode;
extern float g_ot_touch_opacity;
extern float g_ot_touch_size;
void ot_touch_refresh(void);

static NSUserDefaults *ud(void) { return [NSUserDefaults standardUserDefaults]; }

static NSString *pref(NSString *k, NSString *def)
{
    id v = [ud() objectForKey:k];
    if ([v isKindOfClass:[NSString class]]) return v;
    if ([v isKindOfClass:[NSNumber class]]) return [v stringValue];
    return def;
}

/* ---- the panel ----------------------------------------------------------- */
@interface OTSettingsController : UIViewController
@end

@implementation OTSettingsController {
    UIStackView *_rows;
    BOOL _needsRestart;
    UILabel *_restartNote;
}

- (UILabel *)label:(NSString *)t bold:(BOOL)bold size:(CGFloat)s
{
    UILabel *l = [UILabel new];
    l.text = t;
    l.textColor = [UIColor whiteColor];
    l.font = bold ? [UIFont systemFontOfSize:s weight:UIFontWeightBold] : [UIFont systemFontOfSize:s];
    l.numberOfLines = 0;
    return l;
}

- (void)section:(NSString *)title
{
    UILabel *l = [self label:title bold:YES size:13];
    l.textColor = [UIColor colorWithWhite:1 alpha:0.6];
    [_rows addArrangedSubview:l];
    [_rows setCustomSpacing:4 afterView:l];
}

- (void)row:(NSString *)title control:(UIView *)c
{
    UIStackView *h = [[UIStackView alloc] initWithArrangedSubviews:@[ [self label:title bold:NO size:16], c ]];
    h.axis = UILayoutConstraintAxisHorizontal;
    h.alignment = UIStackViewAlignmentCenter;
    h.spacing = 12;
    [c setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_rows addArrangedSubview:h];
}

/* A segmented choice stored as one of values[] under key. */
- (void)choice:(NSString *)title key:(NSString *)key titles:(NSArray<NSString *> *)titles
        values:(NSArray<NSString *> *)values def:(NSString *)def restart:(BOOL)restart
{
    UISegmentedControl *s = [[UISegmentedControl alloc] initWithItems:titles];
    NSUInteger i = [values indexOfObject:pref(key, def)];
    s.selectedSegmentIndex = i == NSNotFound ? 0 : (NSInteger)i;
    [s addAction:[UIAction actionWithHandler:^(UIAction *a) {
        UISegmentedControl *sc = (UISegmentedControl *)a.sender;
        [ud() setObject:values[(NSUInteger)sc.selectedSegmentIndex] forKey:key];
        [self changed:restart];
    }] forControlEvents:UIControlEventValueChanged];
    [self row:title control:s];
}

- (void)toggle:(NSString *)title key:(NSString *)key def:(BOOL)def restart:(BOOL)restart
{
    UISwitch *sw = [UISwitch new];
    id v = [ud() objectForKey:key];
    sw.on = v ? [v boolValue] : def;
    [sw addAction:[UIAction actionWithHandler:^(UIAction *a) {
        [ud() setBool:((UISwitch *)a.sender).on forKey:key];
        [self changed:restart];
    }] forControlEvents:UIControlEventValueChanged];
    [self row:title control:sw];
}

- (void)changed:(BOOL)restart
{
    NSString *t = pref(@"touch_mode", @"auto");
    g_ot_touch_mode = [t isEqualToString:@"on"] ? 1 : [t isEqualToString:@"off"] ? 2 : 0;
    g_ot_touch_size = [pref(@"touch_size", @"1.0") floatValue];
    ot_touch_refresh();
    if (restart) { _needsRestart = YES; _restartNote.hidden = NO; }
}

- (void)viewDidLoad
{
    UIScrollView *sv = [UIScrollView new];
    UIButton *done = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButton *quit = [UIButton buttonWithType:UIButtonTypeSystem];
    UISlider *op = [UISlider new];
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.94];

    _rows = [UIStackView new];
    _rows.axis = UILayoutConstraintAxisVertical;
    _rows.spacing = 14;
    _rows.translatesAutoresizingMaskIntoConstraints = NO;
    sv.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:sv];
    [sv addSubview:_rows];
    [NSLayoutConstraint activateConstraints:@[
        [sv.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [sv.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [sv.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [sv.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],
        [_rows.topAnchor constraintEqualToAnchor:sv.contentLayoutGuide.topAnchor constant:18],
        [_rows.bottomAnchor constraintEqualToAnchor:sv.contentLayoutGuide.bottomAnchor constant:-18],
        [_rows.leadingAnchor constraintEqualToAnchor:sv.frameLayoutGuide.leadingAnchor constant:24],
        [_rows.trailingAnchor constraintEqualToAnchor:sv.frameLayoutGuide.trailingAnchor constant:-24],
    ]];

    [_rows addArrangedSubview:[self label:@"SSX Tricky settings" bold:YES size:22]];

    [self section:@"PICTURE"];
    [self choice:@"Screen" key:@"screen_mode" titles:@[ @"Fill screen", @"Original 4:3" ]
          values:@[ @"fill", @"43" ] def:@"fill" restart:YES];
    [self toggle:@"Menus fill the screen" key:@"menu_fill" def:YES restart:YES];
    [self toggle:@"Wide menus" key:@"wide_menus" def:NO restart:YES];
    [self choice:@"Resolution" key:@"render_scale" titles:@[ @"100%", @"75%", @"50%", @"Xbox" ]
          values:@[ @"100", @"75", @"50", @"xbox" ] def:@"75" restart:YES];
    [self choice:@"Anti-aliasing" key:@"msaa" titles:@[ @"Off", @"2×", @"4×" ]
          values:@[ @"1", @"2", @"4" ] def:@"1" restart:YES];
    [self choice:@"Frame rate" key:@"fps" titles:@[ @"60 (Xbox)", @"120" ]
          values:@[ @"60", @"120" ] def:@"60" restart:YES];
    [self choice:@"Texture filtering" key:@"aniso" titles:@[ @"Xbox", @"4×", @"8×", @"16×" ]
          values:@[ @"0", @"4", @"8", @"16" ] def:@"16" restart:YES];
    [self toggle:@"Show frame rate" key:@"show_fps" def:NO restart:YES];

    [self section:@"HD TEXTURES"];
    [self toggle:@"HD textures" key:@"hd_textures" def:YES restart:YES];
    [self toggle:@"HD menus" key:@"hd_menus" def:YES restart:YES];
    [self choice:@"Texture memory" key:@"hd_mb" titles:@[ @"512 MB", @"1 GB", @"1.5 GB", @"2 GB" ]
          values:@[ @"512", @"1024", @"1536", @"2048" ] def:@"1024" restart:YES];

    [self section:@"PLAY"];
    [self toggle:@"Pause menu on return" key:@"pause_on_return" def:YES restart:NO];
    {
        UISwitch *sw = [UISwitch new];
        id v = [ud() objectForKey:@"vibration"];
        extern int g_ot_vibration;
        sw.on = v ? [v boolValue] : YES;
        [sw addAction:[UIAction actionWithHandler:^(UIAction *a) {
            g_ot_vibration = ((UISwitch *)a.sender).on;
            [ud() setBool:g_ot_vibration forKey:@"vibration"];
        }] forControlEvents:UIControlEventValueChanged];
        [self row:@"Vibration" control:sw];
    }

    [self section:@"TOUCH CONTROLS"];
    [self choice:@"Show" key:@"touch_mode" titles:@[ @"Automatic", @"Always", @"Off" ]
          values:@[ @"auto", @"on", @"off" ] def:@"auto" restart:NO];
    op.minimumValue = 0.15f; op.maximumValue = 1.0f; op.value = g_ot_touch_opacity;
    [op.widthAnchor constraintEqualToConstant:200].active = YES;
    [op addAction:[UIAction actionWithHandler:^(UIAction *a) {
        g_ot_touch_opacity = ((UISlider *)a.sender).value;
        [ud() setFloat:g_ot_touch_opacity forKey:@"touch_opacity"];
        ot_touch_refresh();
    }] forControlEvents:UIControlEventValueChanged];
    [self row:@"Opacity" control:op];
    [self choice:@"Button size" key:@"touch_size" titles:@[ @"Small", @"Medium", @"Large" ]
          values:@[ @"0.85", @"1.0", @"1.2" ] def:@"1.0" restart:NO];

    _restartNote = [self label:@"Picture and texture changes take effect after a restart: quit, then open SSX Tricky again."
                          bold:NO size:13];
    _restartNote.textColor = [UIColor colorWithRed:1 green:0.8 blue:0.3 alpha:1];
    _restartNote.hidden = YES;
    [_rows addArrangedSubview:_restartNote];

    [done setTitle:@"Done" forState:UIControlStateNormal];
    done.titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    [done addAction:[UIAction actionWithHandler:^(UIAction *a) {
        (void)a;
        [self dismissViewControllerAnimated:YES completion:nil];
    }] forControlEvents:UIControlEventTouchUpInside];
    [quit setTitle:@"Quit game" forState:UIControlStateNormal];
    [quit setTitleColor:[UIColor systemRedColor] forState:UIControlStateNormal];
    [quit addAction:[UIAction actionWithHandler:^(UIAction *a) {
        (void)a;
        [ud() synchronize];
        printf("[ios] quit from the settings panel\n");
        fflush(stdout);
        exit(0);
    }] forControlEvents:UIControlEventTouchUpInside];
    {
        UIStackView *b = [[UIStackView alloc] initWithArrangedSubviews:@[ quit, [UIView new], done ]];
        b.axis = UILayoutConstraintAxisHorizontal;
        [_rows addArrangedSubview:b];
    }
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }
@end

/* ---- the gear and the tap that shows it ---------------------------------- */
static UIButton *s_gear;
static UIView *s_host;
static NSTimer *s_hide;

static void gear_hide_later(void)
{
    [s_hide invalidate];
    s_hide = [NSTimer scheduledTimerWithTimeInterval:3.5 repeats:NO block:^(NSTimer *t) {
        (void)t;
        [UIView animateWithDuration:0.3 animations:^{ s_gear.alpha = 0; }];
    }];
}

@interface OTPanelTarget : NSObject <UIGestureRecognizerDelegate>
@end
void ot_panel_open(void);
@implementation OTPanelTarget
- (void)tapped:(UITapGestureRecognizer *)g
{
    (void)g;
    printf("[ios] tap: showing the settings button\n");
    fflush(stdout);
    [s_host bringSubviewToFront:s_gear];
    [UIView animateWithDuration:0.2 animations:^{ s_gear.alpha = 1; }];
    gear_hide_later();
}
- (void)gear:(UIButton *)b
{
    (void)b;
    ot_panel_open();
}
@end

@implementation OTPanelTarget (Open)
+ (void)open
{
    UIViewController *vc = s_host.window.rootViewController;
    OTSettingsController *p = [OTSettingsController new];
    if (!vc) return;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    p.modalPresentationStyle = UIModalPresentationOverFullScreen;
    p.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    if ([vc isKindOfClass:[OTSettingsController class]]) return;   /* already open */
    [vc presentViewController:p animated:YES completion:nil];
    s_gear.alpha = 0;
    printf("[ios] settings panel opened\n");
    fflush(stdout);
}
/* alongside the touch controls' own touches, never instead of them */
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b
{
    (void)a; (void)b;
    return YES;
}
@end

static OTPanelTarget *s_target;

/* the panel itself, from the gear or the controller (ot_apple_gc.m: View and
 * Menu held together). Main thread. */
void ot_panel_open(void)
{
    [OTPanelTarget open];
}

void ot_panel_attach(UIView *host)
{
    UITapGestureRecognizer *tap;
    if (s_host == host) return;
    printf("[ios] settings button on %s (%p)\n", class_getName([host class]), (__bridge void *)host);
    s_host = host;
    if (!s_target) s_target = [OTPanelTarget new];
    tap = [[UITapGestureRecognizer alloc] initWithTarget:s_target action:@selector(tapped:)];
    tap.cancelsTouchesInView = NO;
    tap.delaysTouchesBegan = NO;
    tap.delaysTouchesEnded = NO;
    tap.delegate = s_target;
    [host addGestureRecognizer:tap];

    [s_gear removeFromSuperview];
    s_gear = [UIButton buttonWithType:UIButtonTypeSystem];
    [s_gear setImage:[UIImage systemImageNamed:@"gearshape.fill"
                             withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22
                                                                                                weight:UIImageSymbolWeightSemibold]]
            forState:UIControlStateNormal];
    s_gear.tintColor = [UIColor whiteColor];
    s_gear.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
    s_gear.layer.cornerRadius = 24;
    s_gear.alpha = 0;
    s_gear.translatesAutoresizingMaskIntoConstraints = NO;
    [s_gear addTarget:s_target action:@selector(gear:) forControlEvents:UIControlEventTouchUpInside];
    [host addSubview:s_gear];
    [NSLayoutConstraint activateConstraints:@[
        [s_gear.widthAnchor constraintEqualToConstant:48],
        [s_gear.heightAnchor constraintEqualToConstant:48],
        [s_gear.topAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.topAnchor constant:10],
        [s_gear.trailingAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.trailingAnchor constant:-14],
    ]];
    printf("[ios] settings button attached (tap the screen to show it)\n");
    fflush(stdout);
}

/* the gear stays above the touch controls */
void ot_panel_front(void)
{
    if (s_gear && s_host) [s_host bringSubviewToFront:s_gear];
}
