#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <objc/runtime.h>
#import <objc/message.h>

static NSString * const kKTPSettingsDidChangeNotification = @"KTPSettingsDidChangeNotification";

static NSString * const kKTPKeyPhotoSaverEnabled = @"ktp_photo_saver_enabled";
static NSString * const kKTPKeyOneFingerEnabled = @"ktp_one_finger_enabled";
static NSString * const kKTPKeyTwoFingerEnabled = @"ktp_two_finger_enabled";
static NSString * const kKTPKeyVideoEnabled = @"ktp_video_enabled";
static NSString * const kKTPKeyGlassTabBarEnabled = @"ktp_glass_tabbar_enabled";
static NSString * const kKTPKeyGlassMargin = @"ktp_glass_margin";
static NSString * const kKTPKeyGlassHeight = @"ktp_glass_height";
static NSString * const kKTPKeyShowTabChats = @"ktp_tab_show_chats";
static NSString * const kKTPKeyShowTabOpenChats = @"ktp_tab_show_openchats";
static NSString * const kKTPKeyShowTabShopping = @"ktp_tab_show_shopping";
static NSString * const kKTPKeyShowTabMore = @"ktp_tab_show_more";

static const void *kKTPWindowInstalledKey = &kKTPWindowInstalledKey;
static const void *kKTPTabBarShadowViewKey = &kKTPTabBarShadowViewKey;
static const void *kKTPTabBarGlassViewKey = &kKTPTabBarGlassViewKey;
static const void *kKTPTabBarOrigStateKey = &kKTPTabBarOrigStateKey;
static const void *kKTPTabBarLongPressKey = &kKTPTabBarLongPressKey;
static const void *kKTPTabButtonOrigIndexKey = &kKTPTabButtonOrigIndexKey;

static NSHashTable<UITabBar *> *gKTPActiveTabBars = nil;

#pragma mark - Helpers

static UIViewController *ktp_topViewControllerInWindow(UIWindow *window) {
    UIViewController *vc = window.rootViewController;
    while (vc) {
        if (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) {
            vc = vc.presentedViewController;
        } else if ([vc isKindOfClass:[UINavigationController class]]) {
            vc = ((UINavigationController *)vc).visibleViewController;
        } else if ([vc isKindOfClass:[UITabBarController class]]) {
            vc = ((UITabBarController *)vc).selectedViewController;
        } else {
            break;
        }
    }
    return vc;
}

#pragma mark - KTPSettings

@interface KTPSettings : NSObject
@property (nonatomic, assign) BOOL photoSaverEnabled;
@property (nonatomic, assign) BOOL oneFingerEnabled;
@property (nonatomic, assign) BOOL twoFingerEnabled;
@property (nonatomic, assign) BOOL videoEnabled;
@property (nonatomic, assign) BOOL glassTabBarEnabled;
@property (nonatomic, assign) CGFloat glassMargin;
@property (nonatomic, assign) CGFloat glassHeight;
@property (nonatomic, assign) BOOL showTabChats;
@property (nonatomic, assign) BOOL showTabOpenChats;
@property (nonatomic, assign) BOOL showTabShopping;
@property (nonatomic, assign) BOOL showTabMore;
+ (instancetype)shared;
- (BOOL)isTabVisibleAtIndex:(NSInteger)idx;
- (void)resetDefaults;
@end

@implementation KTPSettings

+ (instancetype)shared {
    static KTPSettings *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{
            kKTPKeyPhotoSaverEnabled: @YES,
            kKTPKeyOneFingerEnabled: @YES,
            kKTPKeyTwoFingerEnabled: @YES,
            kKTPKeyVideoEnabled: @YES,
            kKTPKeyGlassTabBarEnabled: @YES,
            kKTPKeyGlassMargin: @(14.0),
            kKTPKeyGlassHeight: @(54.0),
            kKTPKeyShowTabChats: @YES,
            kKTPKeyShowTabOpenChats: @YES,
            kKTPKeyShowTabShopping: @YES,
            kKTPKeyShowTabMore: @YES,
        }];
    }
    return self;
}

- (void)postChange {
    [[NSNotificationCenter defaultCenter] postNotificationName:kKTPSettingsDidChangeNotification object:self];
}

- (BOOL)photoSaverEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kKTPKeyPhotoSaverEnabled];
}
- (void)setPhotoSaverEnabled:(BOOL)val {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyPhotoSaverEnabled];
    [self postChange];
}

- (BOOL)oneFingerEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kKTPKeyOneFingerEnabled];
}
- (void)setOneFingerEnabled:(BOOL)val {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyOneFingerEnabled];
    [self postChange];
}

- (BOOL)twoFingerEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kKTPKeyTwoFingerEnabled];
}
- (void)setTwoFingerEnabled:(BOOL)val {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyTwoFingerEnabled];
    [self postChange];
}

- (BOOL)videoEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kKTPKeyVideoEnabled];
}
- (void)setVideoEnabled:(BOOL)val {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyVideoEnabled];
    [self postChange];
}

- (BOOL)glassTabBarEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kKTPKeyGlassTabBarEnabled];
}
- (void)setGlassTabBarEnabled:(BOOL)val {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyGlassTabBarEnabled];
    [self postChange];
}

- (CGFloat)glassMargin {
    double v = [[NSUserDefaults standardUserDefaults] doubleForKey:kKTPKeyGlassMargin];
    return (CGFloat)MIN(28.0, MAX(6.0, v));
}
- (void)setGlassMargin:(CGFloat)val {
    CGFloat clamped = MIN(28.0, MAX(6.0, val));
    [[NSUserDefaults standardUserDefaults] setDouble:(double)clamped forKey:kKTPKeyGlassMargin];
    [self postChange];
}

- (CGFloat)glassHeight {
    double v = [[NSUserDefaults standardUserDefaults] doubleForKey:kKTPKeyGlassHeight];
    return (CGFloat)MIN(64.0, MAX(48.0, v));
}
- (void)setGlassHeight:(CGFloat)val {
    CGFloat clamped = MIN(64.0, MAX(48.0, val));
    [[NSUserDefaults standardUserDefaults] setDouble:(double)clamped forKey:kKTPKeyGlassHeight];
    [self postChange];
}

- (BOOL)showTabChats {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kKTPKeyShowTabChats];
}
- (void)setShowTabChats:(BOOL)val {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyShowTabChats];
    [self postChange];
}

- (BOOL)showTabOpenChats {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kKTPKeyShowTabOpenChats];
}
- (void)setShowTabOpenChats:(BOOL)val {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyShowTabOpenChats];
    [self postChange];
}

- (BOOL)showTabShopping {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kKTPKeyShowTabShopping];
}
- (void)setShowTabShopping:(BOOL)val {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyShowTabShopping];
    [self postChange];
}

- (BOOL)showTabMore {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kKTPKeyShowTabMore];
}
- (void)setShowTabMore:(BOOL)val {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyShowTabMore];
    [self postChange];
}

- (BOOL)isTabVisibleAtIndex:(NSInteger)idx {
    switch (idx) {
        case 0: return YES;
        case 1: return self.showTabChats;
        case 2: return self.showTabOpenChats;
        case 3: return self.showTabShopping;
        case 4: return self.showTabMore;
        default: return YES;
    }
}

- (void)resetDefaults {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setBool:YES forKey:kKTPKeyPhotoSaverEnabled];
    [ud setBool:YES forKey:kKTPKeyOneFingerEnabled];
    [ud setBool:YES forKey:kKTPKeyTwoFingerEnabled];
    [ud setBool:YES forKey:kKTPKeyVideoEnabled];
    [ud setBool:YES forKey:kKTPKeyGlassTabBarEnabled];
    [ud setDouble:14.0 forKey:kKTPKeyGlassMargin];
    [ud setDouble:54.0 forKey:kKTPKeyGlassHeight];
    [ud setBool:YES forKey:kKTPKeyShowTabChats];
    [ud setBool:YES forKey:kKTPKeyShowTabOpenChats];
    [ud setBool:YES forKey:kKTPKeyShowTabShopping];
    [ud setBool:YES forKey:kKTPKeyShowTabMore];
    [self postChange];
}

@end

#pragma mark - KTPSettingsViewController

@interface KTPSettingsViewController : UITableViewController
@property (nonatomic, weak) UILabel *marginValueLabel;
@property (nonatomic, weak) UILabel *heightValueLabel;
@property (nonatomic, weak) UISlider *marginSlider;
@property (nonatomic, weak) UISlider *heightSlider;
@end

@implementation KTPSettingsViewController

- (instancetype)init {
    UITableViewStyle style = UITableViewStyleGrouped;
    if (@available(iOS 13.0, *)) {
        style = UITableViewStyleInsetGrouped;
    }
    return [super initWithStyle:style];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"KaTalkPlus 설정";
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"완료"
                                         style:UIBarButtonItemStyleDone
                                        target:self
                                        action:@selector(closeTapped)];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 4;
    if (section == 1) return 3;
    if (section == 2) return 5;
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"프로필 사진 · 영상 저장";
    if (section == 1) return @"리퀴드 글래스 탭바";
    if (section == 2) return @"탭바 항목 표시";
    return @"초기화";
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) {
        return @"프로필 사진·배경 사진·영상을 전체화면으로 연 뒤 길게 누르면 원본 해상도로 사진첩에 저장할 수 있습니다.";
    }
    if (section == 2) {
        return @"원하는 탭만 선택해 표시할 수 있으며, 변경 즉시 반영됩니다.";
    }
    if (section == 3) {
        return @"홈 탭을 길게 누르면 언제든 이 설정 화면을 열 수 있습니다.";
    }
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1 && (indexPath.row == 1 || indexPath.row == 2)) {
        return 70.0;
    }
    return 48.0;
}

- (UITableViewCell *)makeSwitchCellWithTitle:(NSString *)title on:(BOOL)on tag:(NSInteger)tag {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.text = title;
    cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];

    UISwitch *sw = [[UISwitch alloc] init];
    sw.on = on;
    sw.tag = tag;
    [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (UITableViewCell *)makeSliderCellWithTitle:(NSString *)title
                                         min:(float)minVal
                                         max:(float)maxVal
                                       value:(float)value
                                         tag:(NSInteger)tag
                                    outLabel:(UILabel * __weak *)outLabel
                                   outSlider:(UISlider * __weak *)outSlider {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = title;
    titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *valLabel = [[UILabel alloc] init];
    valLabel.text = [NSString stringWithFormat:@"%ld pt", (long)llround(value)];
    valLabel.font = [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightMedium];
    if (@available(iOS 13.0, *)) {
        valLabel.textColor = [UIColor secondaryLabelColor];
    } else {
        valLabel.textColor = [UIColor grayColor];
    }
    valLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UISlider *slider = [[UISlider alloc] init];
    slider.minimumValue = minVal;
    slider.maximumValue = maxVal;
    slider.value = value;
    slider.tag = tag;
    slider.continuous = YES;
    [slider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
    slider.translatesAutoresizingMaskIntoConstraints = NO;

    [cell.contentView addSubview:titleLabel];
    [cell.contentView addSubview:valLabel];
    [cell.contentView addSubview:slider];

    [NSLayoutConstraint activateConstraints:@[
        [titleLabel.leadingAnchor constraintEqualToAnchor:cell.contentView.layoutMarginsGuide.leadingAnchor],
        [titleLabel.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:10.0],

        [valLabel.trailingAnchor constraintEqualToAnchor:cell.contentView.layoutMarginsGuide.trailingAnchor],
        [valLabel.centerYAnchor constraintEqualToAnchor:titleLabel.centerYAnchor],

        [slider.leadingAnchor constraintEqualToAnchor:cell.contentView.layoutMarginsGuide.leadingAnchor],
        [slider.trailingAnchor constraintEqualToAnchor:cell.contentView.layoutMarginsGuide.trailingAnchor],
        [slider.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:6.0],
        [slider.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-8.0],
    ]];

    if (outLabel) *outLabel = valLabel;
    if (outSlider) *outSlider = slider;
    return cell;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    KTPSettings *s = [KTPSettings shared];

    if (indexPath.section == 0) {
        switch (indexPath.row) {
            case 0: return [self makeSwitchCellWithTitle:@"기능 활성화" on:s.photoSaverEnabled tag:100];
            case 1: return [self makeSwitchCellWithTitle:@"한 손가락 길게 누르기 (전체화면)" on:s.oneFingerEnabled tag:101];
            case 2: return [self makeSwitchCellWithTitle:@"두 손가락 길게 누르기 (화면 스캔)" on:s.twoFingerEnabled tag:102];
            default: return [self makeSwitchCellWithTitle:@"영상(MP4) 저장 포함" on:s.videoEnabled tag:103];
        }
    }

    if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            return [self makeSwitchCellWithTitle:@"리퀴드 글래스 적용" on:s.glassTabBarEnabled tag:200];
        }
        if (indexPath.row == 1) {
            UILabel * __weak lbl = nil;
            UISlider * __weak sld = nil;
            UITableViewCell *cell = [self makeSliderCellWithTitle:@"좌우 여백"
                                                              min:6.0f
                                                              max:28.0f
                                                            value:(float)s.glassMargin
                                                              tag:201
                                                         outLabel:&lbl
                                                        outSlider:&sld];
            self.marginValueLabel = lbl;
            self.marginSlider = sld;
            return cell;
        }
        UILabel * __weak lbl = nil;
        UISlider * __weak sld = nil;
        UITableViewCell *cell = [self makeSliderCellWithTitle:@"캡슐 높이"
                                                          min:48.0f
                                                          max:64.0f
                                                        value:(float)s.glassHeight
                                                          tag:202
                                                     outLabel:&lbl
                                                    outSlider:&sld];
        self.heightValueLabel = lbl;
        self.heightSlider = sld;
        return cell;
    }

    if (indexPath.section == 2) {
        UITableViewCell *cell = nil;
        switch (indexPath.row) {
            case 0: {
                cell = [self makeSwitchCellWithTitle:@"홈 (친구) · 필수" on:YES tag:300];
                UISwitch *sw = (UISwitch *)cell.accessoryView;
                sw.enabled = NO;
                return cell;
            }
            case 1: return [self makeSwitchCellWithTitle:@"채팅" on:s.showTabChats tag:301];
            case 2: return [self makeSwitchCellWithTitle:@"오픈채팅 (지금)" on:s.showTabOpenChats tag:302];
            case 3: return [self makeSwitchCellWithTitle:@"쇼핑" on:s.showTabShopping tag:303];
            default: return [self makeSwitchCellWithTitle:@"설정 (더보기)" on:s.showTabMore tag:304];
        }
    }

    UITableViewCell *resetCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    resetCell.textLabel.text = @"기본값으로 초기화";
    resetCell.textLabel.textAlignment = NSTextAlignmentCenter;
    if (@available(iOS 13.0, *)) {
        resetCell.textLabel.textColor = [UIColor systemRedColor];
    } else {
        resetCell.textLabel.textColor = [UIColor redColor];
    }
    return resetCell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 3 && indexPath.row == 0) {
        [[KTPSettings shared] resetDefaults];
        [self.tableView reloadData];
    }
}

- (void)switchChanged:(UISwitch *)sender {
    KTPSettings *s = [KTPSettings shared];
    switch (sender.tag) {
        case 100: s.photoSaverEnabled = sender.isOn; break;
        case 101: s.oneFingerEnabled = sender.isOn; break;
        case 102: s.twoFingerEnabled = sender.isOn; break;
        case 103: s.videoEnabled = sender.isOn; break;
        case 200: s.glassTabBarEnabled = sender.isOn; break;
        case 301: s.showTabChats = sender.isOn; break;
        case 302: s.showTabOpenChats = sender.isOn; break;
        case 303: s.showTabShopping = sender.isOn; break;
        case 304: s.showTabMore = sender.isOn; break;
        default: break;
    }
}

- (void)sliderChanged:(UISlider *)sender {
    KTPSettings *s = [KTPSettings shared];
    CGFloat rounded = (CGFloat)llround(sender.value);
    if (sender.tag == 201) {
        self.marginValueLabel.text = [NSString stringWithFormat:@"%ld pt", (long)llround(rounded)];
        s.glassMargin = rounded;
    } else if (sender.tag == 202) {
        self.heightValueLabel.text = [NSString stringWithFormat:@"%ld pt", (long)llround(rounded)];
        s.glassHeight = rounded;
    }
}

@end

#pragma mark - Liquid Glass TabBar & Home Long-Press

@interface KTPTabBarOrigState : NSObject
@property (nonatomic, assign) BOOL translucent;
@property (nonatomic, strong) UIColor *backgroundColor;
@property (nonatomic, strong) UIColor *barTintColor;
@property (nonatomic, strong) UIImage *backgroundImage;
@property (nonatomic, strong) UIImage *shadowImage;
@property (nonatomic, strong) id standardAppearance;
@property (nonatomic, strong) id scrollEdgeAppearance;
@end

@implementation KTPTabBarOrigState
@end

static UIVisualEffect *ktp_createGlassEffect(void) {
    Class glassCls = NSClassFromString(@"UIGlassEffect");
    if (glassCls) {
        SEL styleSel = NSSelectorFromString(@"effectWithStyle:");
        if ([glassCls respondsToSelector:styleSel]) {
            UIVisualEffect *(*createFn)(id, SEL, NSInteger) =
                (UIVisualEffect *(*)(id, SEL, NSInteger))objc_msgSend;
            UIVisualEffect *effect = createFn(glassCls, styleSel, 0);
            if (effect) {
                SEL interactiveSel = NSSelectorFromString(@"setInteractive:");
                if ([effect respondsToSelector:interactiveSel]) {
                    void (*setBoolFn)(id, SEL, BOOL) =
                        (void (*)(id, SEL, BOOL))objc_msgSend;
                    setBoolFn(effect, interactiveSel, YES);
                }
                return effect;
            }
        }
    }
    if (@available(iOS 13.0, *)) {
        return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleLight];
}

static BOOL ktp_isDarkStyle(UITabBar *tabBar) {
    if (@available(iOS 13.0, *)) {
        return tabBar.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    }
    return NO;
}

static void ktp_saveOrigStateIfNeeded(UITabBar *tabBar) {
    if (objc_getAssociatedObject(tabBar, kKTPTabBarOrigStateKey)) return;
    KTPTabBarOrigState *st = [[KTPTabBarOrigState alloc] init];
    st.translucent = tabBar.translucent;
    st.backgroundColor = tabBar.backgroundColor;
    st.barTintColor = tabBar.barTintColor;
    st.backgroundImage = tabBar.backgroundImage;
    st.shadowImage = tabBar.shadowImage;
    if (@available(iOS 13.0, *)) {
        st.standardAppearance = tabBar.standardAppearance ? [tabBar.standardAppearance copy] : nil;
        if (@available(iOS 15.0, *)) {
            st.scrollEdgeAppearance = tabBar.scrollEdgeAppearance ? [tabBar.scrollEdgeAppearance copy] : nil;
        }
    }
    objc_setAssociatedObject(tabBar, kKTPTabBarOrigStateKey, st, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void ktp_restoreOrigState(UITabBar *tabBar) {
    KTPTabBarOrigState *st = objc_getAssociatedObject(tabBar, kKTPTabBarOrigStateKey);
    if (!st) return;
    tabBar.translucent = st.translucent;
    tabBar.backgroundColor = st.backgroundColor;
    tabBar.barTintColor = st.barTintColor;
    tabBar.backgroundImage = st.backgroundImage;
    tabBar.shadowImage = st.shadowImage;
    if (@available(iOS 13.0, *)) {
        if (st.standardAppearance) {
            tabBar.standardAppearance = [(UITabBarAppearance *)st.standardAppearance copy];
        }
        if (@available(iOS 15.0, *)) {
            tabBar.scrollEdgeAppearance = st.scrollEdgeAppearance
                ? [(UITabBarAppearance *)st.scrollEdgeAppearance copy]
                : nil;
        }
    }
    UIView *shadowContainer = objc_getAssociatedObject(tabBar, kKTPTabBarShadowViewKey);
    if (shadowContainer) {
        shadowContainer.hidden = YES;
    }
    for (UIView *sub in tabBar.subviews) {
        if (sub == shadowContainer) continue;
        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName containsString:@"_UIBarBackground"] ||
            [clsName containsString:@"TabBarBackground"]) {
            sub.hidden = NO;
            sub.alpha = 1.0;
        }
    }
}

static void ktp_clearBarBackground(UITabBar *tabBar) {
    tabBar.translucent = YES;
    tabBar.backgroundColor = [UIColor clearColor];
    tabBar.barTintColor = [UIColor clearColor];
    tabBar.backgroundImage = [[UIImage alloc] init];
    tabBar.shadowImage = [[UIImage alloc] init];

    if (@available(iOS 13.0, *)) {
        UITabBarAppearance *appearance = tabBar.standardAppearance
            ? [tabBar.standardAppearance copy]
            : [[UITabBarAppearance alloc] init];
        [appearance configureWithTransparentBackground];
        appearance.backgroundColor = [UIColor clearColor];
        appearance.backgroundEffect = nil;
        appearance.shadowColor = [UIColor clearColor];
        appearance.shadowImage = [[UIImage alloc] init];
        tabBar.standardAppearance = appearance;
        if (@available(iOS 15.0, *)) {
            tabBar.scrollEdgeAppearance = appearance;
        }
    }
}

static void ktp_hideOpaqueBackgroundSubviews(UITabBar *tabBar, UIView *shadowContainer) {
    CGFloat barW = tabBar.bounds.size.width;
    for (UIView *sub in tabBar.subviews) {
        if (sub == shadowContainer) continue;
        if ([sub isKindOfClass:[UIControl class]]) continue;

        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName containsString:@"_UIBarBackground"] ||
            [clsName containsString:@"TabBarBackground"]) {
            sub.hidden = YES;
            sub.alpha = 0.0;
            continue;
        }

        if (barW > 0 && sub.frame.size.width >= barW * 0.90 && sub.subviews.count <= 2) {
            UIColor *bg = sub.backgroundColor;
            if (bg) {
                CGFloat alpha = 0.0;
                if ([bg getRed:NULL green:NULL blue:NULL alpha:&alpha] && alpha > 0.05) {
                    sub.backgroundColor = [UIColor clearColor];
                }
            }
        }
    }
}

static void ktp_applyGlass(UITabBar *tabBar) {
    if (!tabBar.window || CGRectIsEmpty(tabBar.bounds)) return;

    ktp_saveOrigStateIfNeeded(tabBar);

    if (![KTPSettings shared].glassTabBarEnabled) {
        ktp_restoreOrigState(tabBar);
        return;
    }

    ktp_clearBarBackground(tabBar);

    UIView *shadowContainer = objc_getAssociatedObject(tabBar, kKTPTabBarShadowViewKey);
    UIVisualEffectView *glassView = objc_getAssociatedObject(tabBar, kKTPTabBarGlassViewKey);

    if (!shadowContainer) {
        shadowContainer = [[UIView alloc] initWithFrame:CGRectZero];
        shadowContainer.userInteractionEnabled = NO;
        shadowContainer.backgroundColor = [UIColor clearColor];
        shadowContainer.layer.shadowOffset = CGSizeMake(0.0, 6.0);
        shadowContainer.layer.shadowRadius = 18.0;

        glassView = [[UIVisualEffectView alloc] initWithEffect:ktp_createGlassEffect()];
        glassView.userInteractionEnabled = NO;
        glassView.clipsToBounds = YES;
        glassView.layer.borderWidth = 0.75;
        if (@available(iOS 13.0, *)) {
            glassView.layer.cornerCurve = kCACornerCurveContinuous;
            shadowContainer.layer.cornerCurve = kCACornerCurveContinuous;
        }
        [shadowContainer addSubview:glassView];
        [tabBar insertSubview:shadowContainer atIndex:0];

        objc_setAssociatedObject(tabBar, kKTPTabBarShadowViewKey, shadowContainer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(tabBar, kKTPTabBarGlassViewKey, glassView, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    shadowContainer.hidden = NO;
    ktp_hideOpaqueBackgroundSubviews(tabBar, shadowContainer);

    CGRect buttonsUnion = CGRectNull;
    for (UIView *sub in tabBar.subviews) {
        if (![sub isKindOfClass:[UIControl class]] || sub.hidden || sub.alpha < 0.05) continue;
        if (CGRectIsEmpty(sub.frame)) continue;
        buttonsUnion = CGRectIsNull(buttonsUnion) ? sub.frame : CGRectUnion(buttonsUnion, sub.frame);
    }

    CGFloat barW = tabBar.bounds.size.width;
    CGFloat barH = tabBar.bounds.size.height;
    CGFloat bottomInset = 0.0;
    if (@available(iOS 11.0, *)) {
        bottomInset = tabBar.safeAreaInsets.bottom;
    }

    CGFloat margin = [KTPSettings shared].glassMargin;
    CGFloat desiredH = [KTPSettings shared].glassHeight;

    CGRect pillFrame;
    if (!CGRectIsNull(buttonsUnion) && buttonsUnion.size.width > 40.0) {
        CGFloat x = MAX(6.0, MIN(CGRectGetMinX(buttonsUnion) - 8.0, margin));
        CGFloat right = MIN(barW - 6.0, MAX(CGRectGetMaxX(buttonsUnion) + 8.0, barW - margin));
        CGFloat w = MAX(0.0, right - x);
        CGFloat maxAllowedH = MAX(48.0, barH - MAX(bottomInset * 0.25, 0.0));
        CGFloat h = MIN(MAX(desiredH, buttonsUnion.size.height + 4.0), maxAllowedH);
        CGFloat y = CGRectGetMidY(buttonsUnion) - h * 0.5;
        y = MAX(0.0, MIN(y, barH - h));
        pillFrame = CGRectMake(x, y, w, h);
    } else {
        CGFloat contentH = MAX(barH - bottomInset, 49.0);
        CGFloat h = MIN(desiredH, contentH);
        CGFloat y = MAX(0.0, (contentH - h) * 0.5);
        pillFrame = CGRectMake(margin, y, MAX(0.0, barW - margin * 2.0), h);
    }

    CGFloat radius = pillFrame.size.height * 0.5;
    shadowContainer.frame = pillFrame;
    glassView.frame = shadowContainer.bounds;
    glassView.layer.cornerRadius = radius;

    BOOL isDark = ktp_isDarkStyle(tabBar);
    shadowContainer.layer.shadowColor = [UIColor blackColor].CGColor;
    shadowContainer.layer.shadowOpacity = isDark ? 0.35f : 0.14f;
    shadowContainer.layer.shadowPath =
        [UIBezierPath bezierPathWithRoundedRect:shadowContainer.bounds cornerRadius:radius].CGPath;

    glassView.layer.borderColor = isDark
        ? [UIColor colorWithWhite:1.0 alpha:0.22].CGColor
        : [UIColor colorWithWhite:1.0 alpha:0.60].CGColor;

    BOOL hasNativeGlass = (NSClassFromString(@"UIGlassEffect") != nil);
    if (!hasNativeGlass) {
        glassView.backgroundColor = isDark
            ? [UIColor colorWithWhite:0.12 alpha:0.25]
            : [UIColor colorWithWhite:1.0 alpha:0.28];
    } else {
        glassView.backgroundColor = [UIColor clearColor];
    }

    [tabBar sendSubviewToBack:shadowContainer];
}

static void ktp_registerTabBar(UITabBar *tabBar) {
    if (!gKTPActiveTabBars) {
        gKTPActiveTabBars = [NSHashTable weakObjectsHashTable];
    }
    [gKTPActiveTabBars addObject:tabBar];
}

static void ktp_presentSettingsFromWindow(UIWindow *window) {
    if (!window) return;
    UIViewController *topVC = ktp_topViewControllerInWindow(window);
    if (!topVC) return;
    if ([topVC isKindOfClass:[KTPSettingsViewController class]]) return;
    if ([topVC isKindOfClass:[UINavigationController class]] &&
        [((UINavigationController *)topVC).topViewController isKindOfClass:[KTPSettingsViewController class]]) {
        return;
    }

    if (@available(iOS 10.0, *)) {
        UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
        [gen impactOccurred];
    }

    KTPSettingsViewController *settingsVC = [[KTPSettingsViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settingsVC];
    nav.modalPresentationStyle = UIModalPresentationFormSheet;
    [topVC presentViewController:nav animated:YES completion:nil];
}

@interface KTPHomeLongPressDelegate : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end

@implementation KTPHomeLongPressDelegate
+ (instancetype)shared {
    static KTPHomeLongPressDelegate *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}
@end

static void ktp_attachHomeLongPressIfNeeded(UITabBar *tabBar) {
    if (objc_getAssociatedObject(tabBar, kKTPTabBarLongPressKey)) return;

    UILongPressGestureRecognizer *lp =
        [[UILongPressGestureRecognizer alloc] initWithTarget:tabBar action:@selector(ktp_handleHomeLongPress:)];
    lp.minimumPressDuration = 0.60;
    lp.cancelsTouchesInView = NO;
    lp.delaysTouchesBegan = NO;
    lp.delaysTouchesEnded = NO;
    lp.delegate = [KTPHomeLongPressDelegate shared];
    [tabBar addGestureRecognizer:lp];
    objc_setAssociatedObject(tabBar, kKTPTabBarLongPressKey, lp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void ktp_applyTabVisibility(UITabBar *tabBar) {
    if (!tabBar.window || CGRectIsEmpty(tabBar.bounds)) return;

    NSMutableArray<UIControl *> *buttons = [NSMutableArray array];
    for (UIView *sub in tabBar.subviews) {
        if ([sub isKindOfClass:[UIControl class]]) {
            [buttons addObject:(UIControl *)sub];
        }
    }
    if (buttons.count != 5) return;

    NSMutableSet<NSNumber *> *used = [NSMutableSet set];
    NSMutableArray<UIControl *> *untagged = [NSMutableArray array];
    for (UIControl *btn in buttons) {
        NSNumber *idxNum = objc_getAssociatedObject(btn, kKTPTabButtonOrigIndexKey);
        if (idxNum) {
            [used addObject:idxNum];
        } else {
            [untagged addObject:btn];
        }
    }

    if (untagged.count > 0) {
        [untagged sortUsingComparator:^NSComparisonResult(UIControl *a, UIControl *b) {
            CGFloat xa = CGRectGetMinX(a.frame);
            CGFloat xb = CGRectGetMinX(b.frame);
            if (xa < xb) return NSOrderedAscending;
            if (xa > xb) return NSOrderedDescending;
            return NSOrderedSame;
        }];
        NSMutableArray<NSNumber *> *available = [NSMutableArray array];
        for (NSInteger i = 0; i < 5; i++) {
            NSNumber *n = @(i);
            if (![used containsObject:n]) {
                [available addObject:n];
            }
        }
        NSUInteger count = MIN(untagged.count, available.count);
        for (NSUInteger i = 0; i < count; i++) {
            objc_setAssociatedObject(untagged[i], kKTPTabButtonOrigIndexKey, available[i], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }

    [buttons sortUsingComparator:^NSComparisonResult(UIControl *a, UIControl *b) {
        NSInteger ia = [objc_getAssociatedObject(a, kKTPTabButtonOrigIndexKey) integerValue];
        NSInteger ib = [objc_getAssociatedObject(b, kKTPTabButtonOrigIndexKey) integerValue];
        if (ia < ib) return NSOrderedAscending;
        if (ia > ib) return NSOrderedDescending;
        return NSOrderedSame;
    }];

    KTPSettings *s = [KTPSettings shared];
    NSMutableArray<UIControl *> *visible = [NSMutableArray array];
    for (UIControl *btn in buttons) {
        NSInteger origIdx = [objc_getAssociatedObject(btn, kKTPTabButtonOrigIndexKey) integerValue];
        BOOL show = [s isTabVisibleAtIndex:origIdx];
        btn.hidden = !show;
        btn.userInteractionEnabled = show;
        if (show) {
            [visible addObject:btn];
        }
    }

    if (visible.count == 0) return;

    CGFloat barW = tabBar.bounds.size.width;
    CGFloat pad = s.glassTabBarEnabled ? s.glassMargin : 0.0;
    CGFloat availW = MAX(0.0, barW - pad * 2.0);
    CGFloat itemW = availW / (CGFloat)visible.count;

    for (NSUInteger i = 0; i < visible.count; i++) {
        UIControl *btn = visible[i];
        CGRect f = btn.frame;
        f.origin.x = pad + itemW * (CGFloat)i;
        f.size.width = itemW;
        btn.frame = f;
    }
}

@implementation UITabBar (KaTalkPlus)

- (void)ktp_layoutSubviews {
    [self ktp_layoutSubviews];
    ktp_registerTabBar(self);
    ktp_attachHomeLongPressIfNeeded(self);
    ktp_applyTabVisibility(self);
    ktp_applyGlass(self);
}

- (void)ktp_didMoveToWindow {
    [self ktp_didMoveToWindow];
    ktp_registerTabBar(self);
    ktp_attachHomeLongPressIfNeeded(self);
    ktp_applyTabVisibility(self);
    ktp_applyGlass(self);
}

- (void)ktp_handleHomeLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    if (!self.window || CGRectIsEmpty(self.bounds)) return;

    CGPoint pt = [gr locationInView:self];
    if (pt.x > self.bounds.size.width * 0.24) {
        return;
    }

    ktp_presentSettingsFromWindow(self.window);
}

@end

#pragma mark - KTPMediaItem & KTPMediaSaver

@interface KTPMediaItem : NSObject
@property (nonatomic, assign) BOOL isVideo;
@property (nonatomic, strong) UIImage *image;
@property (nonatomic, strong) AVAsset *asset;
@property (nonatomic, strong) NSURL *videoURL;
@property (nonatomic, assign) CGSize pixelSize;
@property (nonatomic, assign) double duration;
@end

@implementation KTPMediaItem
@end

@interface KTPMediaSaver : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)start;
@end

@implementation KTPMediaSaver

+ (instancetype)shared {
    static KTPMediaSaver *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (void)start {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self
           selector:@selector(handleWindowNotification:)
               name:UIApplicationDidBecomeActiveNotification
             object:nil];
    [nc addObserver:self
           selector:@selector(handleWindowNotification:)
               name:UIWindowDidBecomeKeyNotification
             object:nil];
    [nc addObserver:self
           selector:@selector(handleSettingsChanged:)
               name:kKTPSettingsDidChangeNotification
             object:nil];

    dispatch_async(dispatch_get_main_queue(), ^{
        [self attachToAllWindows];
    });
}

- (void)handleSettingsChanged:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gKTPActiveTabBars) {
            for (UITabBar *tb in gKTPActiveTabBars.allObjects) {
                ktp_applyTabVisibility(tb);
                ktp_applyGlass(tb);
                [tb setNeedsLayout];
            }
        }
        [self ensureSelectedTabIsVisible];
    });
}

- (void)ensureSelectedTabIsVisible {
    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) continue;
            UIWindowScene *ws = (UIWindowScene *)scene;
            [windows addObjectsFromArray:ws.windows];
        }
    } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        [windows addObjectsFromArray:[UIApplication sharedApplication].windows];
#pragma clang diagnostic pop
    }
    KTPSettings *s = [KTPSettings shared];
    for (UIWindow *win in windows) {
        [self resetHiddenSelectedTabInController:win.rootViewController settings:s];
    }
}

- (void)resetHiddenSelectedTabInController:(UIViewController *)vc settings:(KTPSettings *)s {
    if (!vc) return;
    if ([vc isKindOfClass:[UITabBarController class]]) {
        UITabBarController *tbc = (UITabBarController *)vc;
        if (tbc.selectedIndex != NSNotFound && ![s isTabVisibleAtIndex:(NSInteger)tbc.selectedIndex]) {
            tbc.selectedIndex = 0;
        }
    }
    for (UIViewController *child in vc.childViewControllers) {
        [self resetHiddenSelectedTabInController:child settings:s];
    }
    if (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) {
        [self resetHiddenSelectedTabInController:vc.presentedViewController settings:s];
    }
}

- (void)handleWindowNotification:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        if ([note.object isKindOfClass:[UIWindow class]]) {
            [self attachToWindow:(UIWindow *)note.object];
        } else {
            [self attachToAllWindows];
        }
    });
}

- (void)attachToAllWindows {
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) continue;
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *window in ws.windows) {
                [self attachToWindow:window];
            }
        }
    } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        for (UIWindow *window in [UIApplication sharedApplication].windows) {
            [self attachToWindow:window];
        }
#pragma clang diagnostic pop
    }
}

- (void)attachToWindow:(UIWindow *)window {
    if (!window || objc_getAssociatedObject(window, kKTPWindowInstalledKey)) {
        return;
    }
    objc_setAssociatedObject(window, kKTPWindowInstalledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UILongPressGestureRecognizer *oneFinger =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleOneFingerLongPress:)];
    oneFinger.numberOfTouchesRequired = 1;
    oneFinger.minimumPressDuration = 0.65;
    oneFinger.cancelsTouchesInView = NO;
    oneFinger.delaysTouchesBegan = NO;
    oneFinger.delaysTouchesEnded = NO;
    oneFinger.delegate = self;
    [window addGestureRecognizer:oneFinger];

    UILongPressGestureRecognizer *twoFinger =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleTwoFingerLongPress:)];
    twoFinger.numberOfTouchesRequired = 2;
    twoFinger.minimumPressDuration = 0.50;
    twoFinger.cancelsTouchesInView = NO;
    twoFinger.delaysTouchesBegan = NO;
    twoFinger.delaysTouchesEnded = NO;
    twoFinger.delegate = self;
    [window addGestureRecognizer:twoFinger];
}

#pragma mark - UIGestureRecognizerDelegate

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}

#pragma mark - Gesture Handlers

- (BOOL)isOrInsideControlOrTabBar:(UIView *)view {
    UIView *cur = view;
    while (cur) {
        if ([cur isKindOfClass:[UIControl class]] || [cur isKindOfClass:[UITabBar class]]) {
            return YES;
        }
        cur = cur.superview;
    }
    return NO;
}

- (BOOL)isInsideAnyTabBar:(UIView *)view {
    UIView *cur = view;
    while (cur) {
        if ([cur isKindOfClass:[UITabBar class]]) {
            return YES;
        }
        NSString *clsName = NSStringFromClass([cur class]);
        if (clsName && [clsName rangeOfString:@"TabBar" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            return YES;
        }
        cur = cur.superview;
    }
    return NO;
}

- (BOOL)hasVisibleTabBarAtPoint:(CGPoint)pt inWindow:(UIWindow *)window {
    if (!gKTPActiveTabBars) return NO;
    for (UITabBar *tb in gKTPActiveTabBars.allObjects) {
        if (!tb || tb.window != window || tb.hidden || tb.alpha < 0.05) continue;
        CGRect rect = [tb convertRect:tb.bounds toView:window];
        if (CGRectContainsPoint(CGRectInset(rect, -8.0, -8.0), pt)) {
            return YES;
        }
    }
    return NO;
}

- (void)handleOneFingerLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    if (![gr.view isKindOfClass:[UIWindow class]]) return;

    UIWindow *window = (UIWindow *)gr.view;
    CGPoint pt = [gr locationInView:window];
    UIView *hitView = [window hitTest:pt withEvent:nil];

    CGFloat bottomSafe = 0.0;
    if (@available(iOS 11.0, *)) {
        bottomSafe = window.safeAreaInsets.bottom;
    }
    CGFloat tabZoneTop = window.bounds.size.height - (bottomSafe + 64.0);
    if (pt.y >= tabZoneTop && pt.x <= window.bounds.size.width * 0.24) {
        if ([self isInsideAnyTabBar:hitView] || [self hasVisibleTabBarAtPoint:pt inWindow:window]) {
            ktp_presentSettingsFromWindow(window);
            return;
        }
    }

    KTPSettings *s = [KTPSettings shared];
    if (!s.photoSaverEnabled || !s.oneFingerEnabled) return;

    UIViewController *topVC = ktp_topViewControllerInWindow(window);
    if (!topVC || [topVC isKindOfClass:[UIAlertController class]]) return;

    if ([self isOrInsideControlOrTabBar:hitView]) return;

    NSMutableArray<KTPMediaItem *> *items = [NSMutableArray array];

    if (s.videoEnabled) {
        KTPMediaItem *videoItem = [self findLargeVideoAtPoint:pt inWindow:window];
        if (videoItem) {
            [items addObject:videoItem];
        }
    }

    UIImage *image = [self findLargeImageAtPoint:pt inWindow:window];
    if (image) {
        KTPMediaItem *imgItem = [[KTPMediaItem alloc] init];
        imgItem.isVideo = NO;
        imgItem.image = image;
        imgItem.pixelSize = [self pixelSizeOfImage:image];
        [items addObject:imgItem];
    }

    if (items.count == 0) return;

    [self presentActionSheetForItems:items inWindow:window fromController:topVC];
}

- (void)handleTwoFingerLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    KTPSettings *s = [KTPSettings shared];
    if (!s.photoSaverEnabled || !s.twoFingerEnabled) return;
    if (![gr.view isKindOfClass:[UIWindow class]]) return;

    UIWindow *window = (UIWindow *)gr.view;
    UIViewController *topVC = ktp_topViewControllerInWindow(window);
    if (!topVC || [topVC isKindOfClass:[UIAlertController class]]) return;

    NSMutableArray<KTPMediaItem *> *items = [NSMutableArray array];
    if (s.videoEnabled) {
        NSArray<KTPMediaItem *> *videos = [self collectCandidateVideosInWindow:window maxCount:4];
        [items addObjectsFromArray:videos];
    }

    NSUInteger remaining = (items.count < 8) ? (8 - items.count) : 0;
    if (remaining > 0) {
        NSArray<KTPMediaItem *> *images = [self collectCandidateImageItemsInWindow:window maxCount:remaining];
        [items addObjectsFromArray:images];
    }

    if (items.count == 0) return;

    [self presentActionSheetForItems:items inWindow:window fromController:topVC];
}

#pragma mark - Visibility Helpers

- (BOOL)isViewVisible:(UIView *)view inWindow:(UIWindow *)window {
    if (!view || view.hidden || view.alpha < 0.05) return NO;
    CGRect frameInWin = [view convertRect:view.bounds toView:window];
    if (CGRectIsEmpty(frameInWin) || !CGRectIntersectsRect(frameInWin, window.bounds)) {
        return NO;
    }
    UIView *cur = view.superview;
    while (cur && cur != window) {
        if (cur.hidden || cur.alpha < 0.05) return NO;
        cur = cur.superview;
    }
    return YES;
}

- (BOOL)isLayerVisible:(CALayer *)layer inWindow:(UIWindow *)window {
    if (!layer || layer.hidden || layer.opacity < 0.05f) return NO;
    CGRect rectInWin = [layer convertRect:layer.bounds toLayer:window.layer];
    if (CGRectIsEmpty(rectInWin) || !CGRectIntersectsRect(rectInWin, window.layer.bounds)) {
        return NO;
    }
    CALayer *cur = layer.superlayer;
    while (cur && cur != window.layer) {
        if (cur.hidden || cur.opacity < 0.05f) return NO;
        cur = cur.superlayer;
    }
    return YES;
}

#pragma mark - Video Discovery (AVPlayerLayer)

- (void)collectPlayerLayersFromLayer:(CALayer *)root intoArray:(NSMutableArray<AVPlayerLayer *> *)outArray {
    if (!root) return;
    if ([root isKindOfClass:[AVPlayerLayer class]]) {
        [outArray addObject:(AVPlayerLayer *)root];
    }
    NSArray<CALayer *> *subs = [root.sublayers copy];
    for (CALayer *sub in subs) {
        [self collectPlayerLayersFromLayer:sub intoArray:outArray];
    }
}

- (KTPMediaItem *)videoItemFromPlayerLayer:(AVPlayerLayer *)playerLayer {
    AVPlayer *player = playerLayer.player;
    AVPlayerItem *playerItem = player.currentItem;
    AVAsset *asset = playerItem.asset;
    if (!asset) return nil;

    KTPMediaItem *item = [[KTPMediaItem alloc] init];
    item.isVideo = YES;
    item.asset = asset;

    if ([asset isKindOfClass:[AVURLAsset class]]) {
        item.videoURL = ((AVURLAsset *)asset).URL;
    }

    CGSize px = playerItem.presentationSize;
    if (px.width <= 0 || px.height <= 0) {
        px = playerLayer.videoRect.size;
    }
    item.pixelSize = px;

    CMTime dur = playerItem.duration;
    if (CMTIME_IS_NUMERIC(dur)) {
        double secs = CMTimeGetSeconds(dur);
        if (isfinite(secs) && secs > 0) {
            item.duration = secs;
        }
    }
    return item;
}

- (KTPMediaItem *)findLargeVideoAtPoint:(CGPoint)pt inWindow:(UIWindow *)window {
    CGFloat minW = window.bounds.size.width * 0.65;
    CGFloat minH = window.bounds.size.height * 0.30;

    NSMutableArray<AVPlayerLayer *> *layers = [NSMutableArray array];
    [self collectPlayerLayersFromLayer:window.layer intoArray:layers];

    KTPMediaItem *best = nil;
    CGFloat bestArea = 0;

    for (AVPlayerLayer *pl in layers) {
        if (![self isLayerVisible:pl inWindow:window]) continue;
        CGRect rectInWin = [pl convertRect:pl.bounds toLayer:window.layer];
        if (!CGRectContainsPoint(rectInWin, pt)) continue;
        if (rectInWin.size.width < minW || rectInWin.size.height < minH) continue;

        KTPMediaItem *item = [self videoItemFromPlayerLayer:pl];
        if (!item) continue;

        CGFloat area = rectInWin.size.width * rectInWin.size.height;
        if (area >= bestArea) {
            bestArea = area;
            best = item;
        }
    }
    return best;
}

- (NSArray<KTPMediaItem *> *)collectCandidateVideosInWindow:(UIWindow *)window maxCount:(NSUInteger)maxCount {
    NSMutableArray<AVPlayerLayer *> *layers = [NSMutableArray array];
    [self collectPlayerLayersFromLayer:window.layer intoArray:layers];

    NSMutableSet<NSString *> *seenURLs = [NSMutableSet set];
    NSHashTable<AVAsset *> *seenAssets =
        [NSHashTable hashTableWithOptions:NSHashTableObjectPointerPersonality | NSHashTableWeakMemory];
    NSMutableArray<KTPMediaItem *> *results = [NSMutableArray array];

    for (AVPlayerLayer *pl in layers) {
        if (![self isLayerVisible:pl inWindow:window]) continue;
        CGRect rectInWin = [pl convertRect:pl.bounds toLayer:window.layer];
        if (rectInWin.size.width < 40 || rectInWin.size.height < 40) continue;

        KTPMediaItem *item = [self videoItemFromPlayerLayer:pl];
        if (!item) continue;

        NSString *urlKey = item.videoURL.absoluteString;
        if (urlKey.length > 0) {
            if ([seenURLs containsObject:urlKey]) continue;
            [seenURLs addObject:urlKey];
        } else {
            if ([seenAssets containsObject:item.asset]) continue;
            [seenAssets addObject:item.asset];
        }

        [results addObject:item];
        if (results.count >= maxCount) break;
    }

    return results;
}

#pragma mark - Image Discovery (UIImageView)

- (CGSize)pixelSizeOfImage:(UIImage *)image {
    if (!image || !image.CGImage) return CGSizeZero;
    return CGSizeMake((CGFloat)CGImageGetWidth(image.CGImage),
                      (CGFloat)CGImageGetHeight(image.CGImage));
}

- (UIImage *)findLargeImageAtPoint:(CGPoint)pt inWindow:(UIWindow *)window {
    CGFloat minW = window.bounds.size.width * 0.65;
    CGFloat minH = window.bounds.size.height * 0.30;

    NSMutableArray<UIImageView *> *matches = [NSMutableArray array];
    [self collectImageViewsFromView:window intoArray:matches];

    UIImage *bestImage = nil;
    CGFloat bestPixelArea = 0;

    for (UIImageView *iv in matches) {
        if (![self isViewVisible:iv inWindow:window]) continue;
        UIImage *img = iv.image;
        CGSize px = [self pixelSizeOfImage:img];
        if (px.width <= 0 || px.height <= 0) continue;

        CGRect rectInWin = [iv convertRect:iv.bounds toView:window];
        if (!CGRectContainsPoint(rectInWin, pt)) continue;
        if (rectInWin.size.width < minW || rectInWin.size.height < minH) continue;

        CGFloat area = px.width * px.height;
        if (area >= bestPixelArea) {
            bestPixelArea = area;
            bestImage = img;
        }
    }
    return bestImage;
}

- (NSArray<KTPMediaItem *> *)collectCandidateImageItemsInWindow:(UIWindow *)window maxCount:(NSUInteger)maxCount {
    NSMutableArray<UIImageView *> *imageViews = [NSMutableArray array];
    [self collectImageViewsFromView:window intoArray:imageViews];

    NSHashTable<UIImage *> *seen =
        [NSHashTable hashTableWithOptions:NSHashTableObjectPointerPersonality | NSHashTableWeakMemory];
    NSMutableArray<UIImage *> *candidates = [NSMutableArray array];

    for (UIImageView *iv in imageViews) {
        if (![self isViewVisible:iv inWindow:window]) continue;
        UIImage *img = iv.image;
        CGSize px = [self pixelSizeOfImage:img];
        if (px.width < 200 || px.height < 200) continue;

        CGRect rectInWin = [iv convertRect:iv.bounds toView:window];
        if (rectInWin.size.width < 60 || rectInWin.size.height < 60) continue;

        if ([seen containsObject:img]) continue;
        [seen addObject:img];
        [candidates addObject:img];
    }

    [candidates sortUsingComparator:^NSComparisonResult(UIImage *a, UIImage *b) {
        CGSize pa = [self pixelSizeOfImage:a];
        CGSize pb = [self pixelSizeOfImage:b];
        CGFloat areaA = pa.width * pa.height;
        CGFloat areaB = pb.width * pb.height;
        if (areaA > areaB) return NSOrderedAscending;
        if (areaA < areaB) return NSOrderedDescending;
        return NSOrderedSame;
    }];

    NSMutableArray<KTPMediaItem *> *items = [NSMutableArray array];
    NSUInteger limit = MIN(candidates.count, maxCount);
    for (NSUInteger i = 0; i < limit; i++) {
        UIImage *img = candidates[i];
        KTPMediaItem *item = [[KTPMediaItem alloc] init];
        item.isVideo = NO;
        item.image = img;
        item.pixelSize = [self pixelSizeOfImage:img];
        [items addObject:item];
    }
    return items;
}

- (void)collectImageViewsFromView:(UIView *)root intoArray:(NSMutableArray<UIImageView *> *)outArray {
    if ([root isKindOfClass:[UIImageView class]]) {
        [outArray addObject:(UIImageView *)root];
    }
    for (UIView *sub in root.subviews) {
        [self collectImageViewsFromView:sub intoArray:outArray];
    }
}

#pragma mark - Presentation & Saving

- (void)presentActionSheetForItems:(NSArray<KTPMediaItem *> *)items
                          inWindow:(UIWindow *)window
                    fromController:(UIViewController *)vc {
    UIAlertController *sheet =
        [UIAlertController alertControllerWithTitle:@"원본 저장"
                                            message:nil
                                     preferredStyle:UIAlertControllerStyleActionSheet];

    __weak typeof(self) weakSelf = self;
    for (KTPMediaItem *item in items) {
        NSString *title = nil;
        if (item.isVideo) {
            if (item.pixelSize.width > 0 && item.pixelSize.height > 0) {
                title = [NSString stringWithFormat:@"영상 저장 (MP4 · %ld×%ld)",
                         (long)llround(item.pixelSize.width),
                         (long)llround(item.pixelSize.height)];
            } else {
                title = @"영상 저장 (MP4)";
            }
        } else {
            title = [NSString stringWithFormat:@"원본 저장 (%ld×%ld)",
                     (long)llround(item.pixelSize.width),
                     (long)llround(item.pixelSize.height)];
        }

        UIAlertAction *action =
            [UIAlertAction actionWithTitle:title
                                     style:UIAlertActionStyleDefault
                                   handler:^(UIAlertAction * _Nonnull act) {
                __strong typeof(weakSelf) strongSelf = weakSelf;
                if (!strongSelf) return;
                if (item.isVideo) {
                    [strongSelf saveVideoItem:item inWindow:window];
                } else {
                    UIImageWriteToSavedPhotosAlbum(item.image,
                                                   strongSelf,
                                                   @selector(ktp_image:didFinishSavingWithError:contextInfo:),
                                                   (__bridge_retained void *)window);
                }
            }];
        [sheet addAction:action];
    }

    [sheet addAction:[UIAlertAction actionWithTitle:@"취소" style:UIAlertActionStyleCancel handler:nil]];

    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = vc.view;
        sheet.popoverPresentationController.sourceRect =
            CGRectMake(CGRectGetMidX(vc.view.bounds), CGRectGetMidY(vc.view.bounds), 1, 1);
        sheet.popoverPresentationController.permittedArrowDirections = 0;
    }

    [vc presentViewController:sheet animated:YES completion:nil];
}

- (NSString *)newTempMP4Path {
    NSString *name = [NSString stringWithFormat:@"ktp_%@.mp4", [NSUUID UUID].UUIDString];
    return [NSTemporaryDirectory() stringByAppendingPathComponent:name];
}

- (void)saveVideoItem:(KTPMediaItem *)item inWindow:(UIWindow *)window {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self showToast:@"영상 저장 중..." isError:NO inWindow:window];
    });

    NSURL *url = item.videoURL;
    if (url && url.isFileURL) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSString *tmpPath = [self newTempMP4Path];
            NSError *copyError = nil;
            BOOL copied = [[NSFileManager defaultManager] copyItemAtPath:url.path toPath:tmpPath error:&copyError];
            if (copied && UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(tmpPath)) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    UISaveVideoAtPathToSavedPhotosAlbum(tmpPath,
                                                        self,
                                                        @selector(ktp_video:didFinishSavingWithError:contextInfo:),
                                                        (__bridge_retained void *)window);
                });
            } else {
                if (copied) {
                    [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:nil];
                }
                [self exportAssetToMP4AndSave:item.asset inWindow:window];
            }
        });
        return;
    }

    NSString *scheme = url.scheme.lowercaseString;
    NSString *ext = url.pathExtension.lowercaseString;
    BOOL isHTTP = ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]);
    BOOL isHLS = ([ext isEqualToString:@"m3u8"] || [ext isEqualToString:@"m3u"]);

    if (isHTTP && !isHLS) {
        NSURLSessionDownloadTask *task =
            [[NSURLSession sharedSession] downloadTaskWithURL:url
                                            completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
                if (error || !location) {
                    [self exportAssetToMP4AndSave:item.asset inWindow:window];
                    return;
                }
                NSString *tmpPath = [self newTempMP4Path];
                NSError *moveError = nil;
                BOOL moved = [[NSFileManager defaultManager] moveItemAtPath:location.path toPath:tmpPath error:&moveError];
                if (moved && UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(tmpPath)) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        UISaveVideoAtPathToSavedPhotosAlbum(tmpPath,
                                                            self,
                                                            @selector(ktp_video:didFinishSavingWithError:contextInfo:),
                                                            (__bridge_retained void *)window);
                    });
                } else {
                    if (moved) {
                        [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:nil];
                    }
                    [self exportAssetToMP4AndSave:item.asset inWindow:window];
                }
            }];
        [task resume];
        return;
    }

    [self exportAssetToMP4AndSave:item.asset inWindow:window];
}

- (void)exportAssetToMP4AndSave:(AVAsset *)asset inWindow:(UIWindow *)window {
    if (!asset) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:@"영상 저장 실패: 에셋 없음" isError:YES inWindow:window];
        });
        return;
    }

    NSArray<NSString *> *presets = [AVAssetExportSession exportPresetsCompatibleWithAsset:asset];
    NSString *preset = [presets containsObject:AVAssetExportPresetPassthrough]
        ? AVAssetExportPresetPassthrough
        : AVAssetExportPresetHighestQuality;

    AVAssetExportSession *session = [[AVAssetExportSession alloc] initWithAsset:asset presetName:preset];
    if (!session) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:@"영상 저장 실패: Export 불가" isError:YES inWindow:window];
        });
        return;
    }

    NSString *tmpPath = [self newTempMP4Path];
    session.outputURL = [NSURL fileURLWithPath:tmpPath];
    session.outputFileType = AVFileTypeMPEG4;
    session.shouldOptimizeForNetworkUse = YES;

    [session exportAsynchronouslyWithCompletionHandler:^{
        if (session.status == AVAssetExportSessionStatusCompleted &&
            UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(tmpPath)) {
            dispatch_async(dispatch_get_main_queue(), ^{
                UISaveVideoAtPathToSavedPhotosAlbum(tmpPath,
                                                    self,
                                                    @selector(ktp_video:didFinishSavingWithError:contextInfo:),
                                                    (__bridge_retained void *)window);
            });
        } else {
            [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:nil];
            NSString *reason = session.error.localizedDescription ?: @"MP4 변환 실패";
            dispatch_async(dispatch_get_main_queue(), ^{
                [self showToast:[NSString stringWithFormat:@"영상 저장 실패: %@", reason]
                        isError:YES
                       inWindow:window];
            });
        }
    }];
}

- (void)ktp_image:(UIImage *)image
didFinishSavingWithError:(NSError *)error
      contextInfo:(void *)contextInfo {
    UIWindow *window = contextInfo ? (__bridge_transfer UIWindow *)contextInfo : nil;
    NSString *msg = error
        ? [NSString stringWithFormat:@"저장 실패: %@", error.localizedDescription ?: @"알 수 없는 오류"]
        : @"사진첩에 저장되었습니다";
    dispatch_async(dispatch_get_main_queue(), ^{
        [self showToast:msg isError:(error != nil) inWindow:window];
    });
}

- (void)ktp_video:(NSString *)videoPath
didFinishSavingWithError:(NSError *)error
      contextInfo:(void *)contextInfo {
    if (videoPath.length > 0) {
        [[NSFileManager defaultManager] removeItemAtPath:videoPath error:nil];
    }
    UIWindow *window = contextInfo ? (__bridge_transfer UIWindow *)contextInfo : nil;
    NSString *msg = error
        ? [NSString stringWithFormat:@"영상 저장 실패: %@", error.localizedDescription ?: @"알 수 없는 오류"]
        : @"영상이 사진첩에 저장되었습니다";
    dispatch_async(dispatch_get_main_queue(), ^{
        [self showToast:msg isError:(error != nil) inWindow:window];
    });
}

- (void)showToast:(NSString *)message isError:(BOOL)isError inWindow:(UIWindow *)window {
    if (!window) return;

    UILabel *label = [[UILabel alloc] init];
    label.text = message;
    label.textColor = [UIColor whiteColor];
    label.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 2;
    label.backgroundColor = isError
        ? [UIColor colorWithRed:0.80 green:0.15 blue:0.15 alpha:0.90]
        : [UIColor colorWithWhite:0.0 alpha:0.82];
    label.layer.cornerRadius = 12.0;
    label.layer.masksToBounds = YES;
    label.alpha = 0.0;

    CGFloat maxWidth = MIN(window.bounds.size.width - 48.0, 320.0);
    CGSize textSize = [label sizeThatFits:CGSizeMake(maxWidth - 28.0, 120.0)];
    CGFloat w = MIN(maxWidth, textSize.width + 28.0);
    CGFloat h = textSize.height + 18.0;
    CGFloat bottomInset = 34.0;
    if (@available(iOS 11.0, *)) {
        bottomInset = MAX(window.safeAreaInsets.bottom, 20.0) + 24.0;
    }
    label.frame = CGRectMake((window.bounds.size.width - w) * 0.5,
                             window.bounds.size.height - bottomInset - h,
                             w,
                             h);
    [window addSubview:label];

    [UIView animateWithDuration:0.20 animations:^{
        label.alpha = 1.0;
    } completion:^(BOOL finished) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [UIView animateWithDuration:0.25 animations:^{
                label.alpha = 0.0;
            } completion:^(BOOL done) {
                [label removeFromSuperview];
            }];
        });
    }];
}

@end

#pragma mark - Entry Point

static void ktp_swizzle(Class cls, SEL origSel, SEL swizSel) {
    Method orig = class_getInstanceMethod(cls, origSel);
    Method swiz = class_getInstanceMethod(cls, swizSel);
    if (!orig || !swiz) return;
    BOOL didAdd = class_addMethod(cls, origSel, method_getImplementation(swiz), method_getTypeEncoding(swiz));
    if (didAdd) {
        class_replaceMethod(cls, swizSel, method_getImplementation(orig), method_getTypeEncoding(orig));
    } else {
        method_exchangeImplementations(orig, swiz);
    }
}

__attribute__((constructor))
static void ktp_init(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class tbCls = [UITabBar class];
        ktp_swizzle(tbCls, @selector(layoutSubviews), @selector(ktp_layoutSubviews));
        ktp_swizzle(tbCls, @selector(didMoveToWindow), @selector(ktp_didMoveToWindow));
        [[KTPMediaSaver shared] start];
    });
}
