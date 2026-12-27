#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <ImageIO/ImageIO.h>
#import <Photos/Photos.h>
#import <WebKit/WebKit.h>
#import <SafariServices/SafariServices.h>
#import <CallKit/CallKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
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
static NSString * const kKTPKeyAdBlockEnabled = @"ktp_adblock_enabled"; // also read by AdBlock.c
static NSString * const kKTPKeyKeepDeleted = @"ktp_keep_deleted";      // also read by KeepDeleted.c
static NSString * const kKTPKeyBlockNewsTab = @"ktp_block_news_tab";
static NSString * const kKTPKeyBlockShortformTab = @"ktp_block_shortform_tab";
static NSString * const kKTPKeyBlockMoreSubTabs = @"ktp_block_more_subtabs";
static NSString * const kKTPKeyHideTyping = @"ktp_hide_typing";        // also read by HideTyping.c
extern int ktp_typing_hooked, ktp_typing_blocked;                        // HideTyping.c
static NSString * const kKTPKeyHideCommunity = @"ktp_hide_community";  // also read by AdBlock.c
static NSString * const kKTPKeyStripMetadata = @"ktp_strip_metadata";
static NSString * const kKTPKeyExpandOpenChats = @"ktp_expand_openchats";
static NSString * const kKTPKeyOpenLinksInSafari = @"ktp_open_links_safari";
static NSString * const kKTPKeyConfirmVoiceCall = @"ktp_confirm_voice_call";
static NSString * const kKTPKeyCleanLinkTracking = @"ktp_clean_link_tracking";
static NSString * const kKTPKeyDismissKeyboardOnScroll = @"ktp_dismiss_kb_scroll";
static NSString * const kKTPKeyMuteVideosByDefault = @"ktp_mute_videos";
static NSString * const kKTPKeyVideoSpeedControl = @"ktp_video_speed_control";

static const void *kKTPWindowInstalledKey = &kKTPWindowInstalledKey;
static const void *kKTPBarShadowViewKey = &kKTPBarShadowViewKey;
static const void *kKTPBarGlassViewKey = &kKTPBarGlassViewKey;
static const void *kKTPNativeBarKey = &kKTPNativeBarKey;
static const void *kKTPBarOrigStateKey = &kKTPBarOrigStateKey;
static const void *kKTPBarLongPressKey = &kKTPBarLongPressKey;
static const void *kKTPBarHandleKey = &kKTPBarHandleKey;
static const void *kKTPTabButtonOrigIndexKey = &kKTPTabButtonOrigIndexKey;
static const void *kKTPViewOrigBgColorKey = &kKTPViewOrigBgColorKey;
static const void *kKTPViewOrigHiddenKey = &kKTPViewOrigHiddenKey;
static const void *kKTPViewOrigAlphaKey = &kKTPViewOrigAlphaKey;
static const void *kKTPStackOrigMarginsKey = &kKTPStackOrigMarginsKey;

@class KTPTabBarHandle;
static NSHashTable<UIView *> *gKTPActiveBarViews = nil;
static NSMutableSet<NSString *> *gKTPSwizzledBarClasses = nil;
static BOOL gKTPInLayoutApply = NO;
static BOOL gKTPPoppingToRoot = NO;
static NSString *gKTPLastDetectedSummary = @"없음";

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

static NSArray<UIWindow *> *ktp_allWindows(void) {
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
    return windows;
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
@property (nonatomic, assign) BOOL adBlockEnabled;
@property (nonatomic, assign) BOOL keepDeleted;
@property (nonatomic, assign) BOOL blockNewsTab;
@property (nonatomic, assign) BOOL blockShortformTab;
@property (nonatomic, assign) BOOL blockMoreSubTabs;
@property (nonatomic, assign) BOOL hideTyping;
@property (nonatomic, assign) BOOL hideCommunity;
@property (nonatomic, assign) BOOL stripMetadata;
@property (nonatomic, assign) BOOL expandOpenChats;
@property (nonatomic, assign) BOOL openLinksInSafari;
@property (nonatomic, assign) BOOL confirmVoiceCall;
@property (nonatomic, assign) BOOL cleanLinkTracking;
@property (nonatomic, assign) BOOL dismissKeyboardOnScroll;
@property (nonatomic, assign) BOOL muteVideosByDefault;
@property (nonatomic, assign) BOOL videoSpeedControlEnabled;
+ (instancetype)shared;
- (BOOL)isTabVisibleAtIndex:(NSInteger)idx;
- (void)resetDefaults;
- (NSString *)exportJSONString;
- (BOOL)importJSONString:(NSString *)json;
@end

@implementation KTPSettings {
    BOOL _photoSaverEnabled;
    BOOL _oneFingerEnabled;
    BOOL _twoFingerEnabled;
    BOOL _videoEnabled;
    BOOL _glassTabBarEnabled;
    CGFloat _glassMargin;
    CGFloat _glassHeight;
    BOOL _showTabChats;
    BOOL _showTabOpenChats;
    BOOL _showTabShopping;
    BOOL _showTabMore;
    BOOL _adBlockEnabled;
    BOOL _hideCommunity;
    BOOL _keepDeleted;
    BOOL _blockNewsTab;
    BOOL _blockShortformTab;
    BOOL _blockMoreSubTabs;
    BOOL _hideTyping;
    BOOL _stripMetadata;
    BOOL _expandOpenChats;
    BOOL _openLinksInSafari;
    BOOL _confirmVoiceCall;
    BOOL _cleanLinkTracking;
    BOOL _dismissKeyboardOnScroll;
    BOOL _muteVideosByDefault;
    BOOL _videoSpeedControlEnabled;
}

+ (instancetype)shared {
    static KTPSettings *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (void)reloadFromDefaults {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    _photoSaverEnabled = [ud boolForKey:kKTPKeyPhotoSaverEnabled];
    _oneFingerEnabled = [ud boolForKey:kKTPKeyOneFingerEnabled];
    _twoFingerEnabled = [ud boolForKey:kKTPKeyTwoFingerEnabled];
    _videoEnabled = [ud boolForKey:kKTPKeyVideoEnabled];
    _glassTabBarEnabled = [ud boolForKey:kKTPKeyGlassTabBarEnabled];
    _glassMargin = (CGFloat)MIN(28.0, MAX(6.0, [ud doubleForKey:kKTPKeyGlassMargin]));
    _glassHeight = (CGFloat)MIN(68.0, MAX(48.0, [ud doubleForKey:kKTPKeyGlassHeight]));
    _showTabChats = [ud boolForKey:kKTPKeyShowTabChats];
    _showTabOpenChats = [ud boolForKey:kKTPKeyShowTabOpenChats];
    _showTabShopping = [ud boolForKey:kKTPKeyShowTabShopping];
    _showTabMore = [ud boolForKey:kKTPKeyShowTabMore];
    _adBlockEnabled = [ud boolForKey:kKTPKeyAdBlockEnabled];
    _hideCommunity = [ud boolForKey:kKTPKeyHideCommunity];
    _keepDeleted = [ud boolForKey:kKTPKeyKeepDeleted];
    _blockNewsTab = [ud boolForKey:kKTPKeyBlockNewsTab];
    _blockShortformTab = [ud boolForKey:kKTPKeyBlockShortformTab];
    _blockMoreSubTabs = [ud boolForKey:kKTPKeyBlockMoreSubTabs];
    _hideTyping = [ud boolForKey:kKTPKeyHideTyping];
    _stripMetadata = [ud boolForKey:kKTPKeyStripMetadata];
    _expandOpenChats = [ud boolForKey:kKTPKeyExpandOpenChats];
    _openLinksInSafari = [ud boolForKey:kKTPKeyOpenLinksInSafari];
    _confirmVoiceCall = [ud boolForKey:kKTPKeyConfirmVoiceCall];
    _cleanLinkTracking = [ud boolForKey:kKTPKeyCleanLinkTracking];
    _dismissKeyboardOnScroll = [ud boolForKey:kKTPKeyDismissKeyboardOnScroll];
    _muteVideosByDefault = [ud boolForKey:kKTPKeyMuteVideosByDefault];
    _videoSpeedControlEnabled = [ud boolForKey:kKTPKeyVideoSpeedControl];
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{
            kKTPKeyPhotoSaverEnabled: @YES,
            kKTPKeyOneFingerEnabled: @NO,
            kKTPKeyTwoFingerEnabled: @NO,
            kKTPKeyVideoEnabled: @NO,
            kKTPKeyGlassTabBarEnabled: @NO,
            kKTPKeyGlassMargin: @(14.0),
            kKTPKeyGlassHeight: @(58.0),
            kKTPKeyShowTabChats: @YES,
            kKTPKeyShowTabOpenChats: @YES,
            kKTPKeyShowTabShopping: @YES,
            kKTPKeyShowTabMore: @YES,
            kKTPKeyAdBlockEnabled: @NO,
            kKTPKeyHideCommunity: @NO,
            kKTPKeyKeepDeleted: @NO,
            kKTPKeyBlockNewsTab: @NO,
            kKTPKeyBlockShortformTab: @NO,
            kKTPKeyBlockMoreSubTabs: @NO,
            kKTPKeyHideTyping: @NO,
            kKTPKeyStripMetadata: @NO,
            kKTPKeyExpandOpenChats: @NO,
            kKTPKeyOpenLinksInSafari: @NO,
            kKTPKeyConfirmVoiceCall: @NO,
            kKTPKeyCleanLinkTracking: @NO,
            kKTPKeyDismissKeyboardOnScroll: @NO,
            kKTPKeyMuteVideosByDefault: @NO,
            kKTPKeyVideoSpeedControl: @NO,
        }];
        [self reloadFromDefaults];
    }
    return self;
}

- (void)postChange {
    [[NSNotificationCenter defaultCenter] postNotificationName:kKTPSettingsDidChangeNotification object:self];
}

- (BOOL)photoSaverEnabled { return _photoSaverEnabled; }
- (void)setPhotoSaverEnabled:(BOOL)val {
    if (_photoSaverEnabled == val) return;
    _photoSaverEnabled = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyPhotoSaverEnabled];
    [self postChange];
}

- (BOOL)oneFingerEnabled { return _oneFingerEnabled; }
- (void)setOneFingerEnabled:(BOOL)val {
    if (_oneFingerEnabled == val) return;
    _oneFingerEnabled = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyOneFingerEnabled];
    [self postChange];
}

- (BOOL)twoFingerEnabled { return _twoFingerEnabled; }
- (void)setTwoFingerEnabled:(BOOL)val {
    if (_twoFingerEnabled == val) return;
    _twoFingerEnabled = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyTwoFingerEnabled];
    [self postChange];
}

- (BOOL)videoEnabled { return _videoEnabled; }
- (void)setVideoEnabled:(BOOL)val {
    if (_videoEnabled == val) return;
    _videoEnabled = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyVideoEnabled];
    [self postChange];
}

- (BOOL)glassTabBarEnabled { return _glassTabBarEnabled; }
- (void)setGlassTabBarEnabled:(BOOL)val {
    if (_glassTabBarEnabled == val) return;
    _glassTabBarEnabled = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyGlassTabBarEnabled];
    [self postChange];
}

- (CGFloat)glassMargin { return _glassMargin; }
- (void)setGlassMargin:(CGFloat)val {
    CGFloat clamped = MIN(28.0, MAX(6.0, val));
    if (fabs(_glassMargin - clamped) < 0.001) return;
    _glassMargin = clamped;
    [[NSUserDefaults standardUserDefaults] setDouble:(double)clamped forKey:kKTPKeyGlassMargin];
    [self postChange];
}

- (CGFloat)glassHeight { return _glassHeight; }
- (void)setGlassHeight:(CGFloat)val {
    CGFloat clamped = MIN(68.0, MAX(48.0, val));
    if (fabs(_glassHeight - clamped) < 0.001) return;
    _glassHeight = clamped;
    [[NSUserDefaults standardUserDefaults] setDouble:(double)clamped forKey:kKTPKeyGlassHeight];
    [self postChange];
}

- (BOOL)showTabChats { return _showTabChats; }
- (void)setShowTabChats:(BOOL)val {
    if (_showTabChats == val) return;
    _showTabChats = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyShowTabChats];
    [self postChange];
}

- (BOOL)showTabOpenChats { return _showTabOpenChats; }
- (void)setShowTabOpenChats:(BOOL)val {
    if (_showTabOpenChats == val) return;
    _showTabOpenChats = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyShowTabOpenChats];
    [self postChange];
}

- (BOOL)showTabShopping { return _showTabShopping; }
- (void)setShowTabShopping:(BOOL)val {
    if (_showTabShopping == val) return;
    _showTabShopping = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyShowTabShopping];
    [self postChange];
}

- (BOOL)showTabMore { return _showTabMore; }
- (void)setShowTabMore:(BOOL)val {
    if (_showTabMore == val) return;
    _showTabMore = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyShowTabMore];
    [self postChange];
}

- (BOOL)adBlockEnabled { return _adBlockEnabled; }
- (void)setAdBlockEnabled:(BOOL)val {
    if (_adBlockEnabled == val) return;
    _adBlockEnabled = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyAdBlockEnabled];
    [self postChange];
}

- (BOOL)hideTyping { return _hideTyping; }
- (void)setHideTyping:(BOOL)val {
    if (_hideTyping == val) return;
    _hideTyping = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyHideTyping];
}

- (BOOL)blockNewsTab { return _blockNewsTab; }
- (void)setBlockNewsTab:(BOOL)val {
    if (_blockNewsTab == val) return;
    _blockNewsTab = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyBlockNewsTab];
}

- (BOOL)blockShortformTab { return _blockShortformTab; }
- (void)setBlockShortformTab:(BOOL)val {
    if (_blockShortformTab == val) return;
    _blockShortformTab = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyBlockShortformTab];
}

- (BOOL)blockMoreSubTabs { return _blockMoreSubTabs; }
- (void)setBlockMoreSubTabs:(BOOL)val {
    if (_blockMoreSubTabs == val) return;
    _blockMoreSubTabs = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyBlockMoreSubTabs];
}

- (BOOL)keepDeleted { return _keepDeleted; }
- (void)setKeepDeleted:(BOOL)val {
    if (_keepDeleted == val) return;
    _keepDeleted = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyKeepDeleted];
}

- (BOOL)hideCommunity { return _hideCommunity; }
- (void)setHideCommunity:(BOOL)val {
    if (_hideCommunity == val) return;
    _hideCommunity = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyHideCommunity];
    [self postChange];
}

- (BOOL)stripMetadata { return _stripMetadata; }
- (void)setStripMetadata:(BOOL)val {
    if (_stripMetadata == val) return;
    _stripMetadata = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyStripMetadata];
}

- (BOOL)expandOpenChats { return _expandOpenChats; }
- (void)setExpandOpenChats:(BOOL)val {
    if (_expandOpenChats == val) return;
    _expandOpenChats = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyExpandOpenChats];
}

- (BOOL)openLinksInSafari { return _openLinksInSafari; }
- (void)setOpenLinksInSafari:(BOOL)val {
    if (_openLinksInSafari == val) return;
    _openLinksInSafari = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyOpenLinksInSafari];
}

- (BOOL)confirmVoiceCall { return _confirmVoiceCall; }
- (void)setConfirmVoiceCall:(BOOL)val {
    if (_confirmVoiceCall == val) return;
    _confirmVoiceCall = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyConfirmVoiceCall];
}

- (BOOL)cleanLinkTracking { return _cleanLinkTracking; }
- (void)setCleanLinkTracking:(BOOL)val {
    if (_cleanLinkTracking == val) return;
    _cleanLinkTracking = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyCleanLinkTracking];
}

- (BOOL)dismissKeyboardOnScroll { return _dismissKeyboardOnScroll; }
- (void)setDismissKeyboardOnScroll:(BOOL)val {
    if (_dismissKeyboardOnScroll == val) return;
    _dismissKeyboardOnScroll = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyDismissKeyboardOnScroll];
}

- (BOOL)muteVideosByDefault { return _muteVideosByDefault; }
- (void)setMuteVideosByDefault:(BOOL)val {
    if (_muteVideosByDefault == val) return;
    _muteVideosByDefault = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyMuteVideosByDefault];
}

- (BOOL)videoSpeedControlEnabled { return _videoSpeedControlEnabled; }
- (void)setVideoSpeedControlEnabled:(BOOL)val {
    if (_videoSpeedControlEnabled == val) return;
    _videoSpeedControlEnabled = val;
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:kKTPKeyVideoSpeedControl];
    [self postChange];
}

- (NSArray<NSString *> *)allBoolKeys {
    return @[
        kKTPKeyOneFingerEnabled,
        kKTPKeyTwoFingerEnabled,
        kKTPKeyVideoEnabled,
        kKTPKeyGlassTabBarEnabled,
        kKTPKeyShowTabChats,
        kKTPKeyShowTabOpenChats,
        kKTPKeyShowTabShopping,
        kKTPKeyShowTabMore,
        kKTPKeyAdBlockEnabled,
        kKTPKeyHideCommunity,
        kKTPKeyKeepDeleted,
        kKTPKeyBlockNewsTab,
        kKTPKeyBlockShortformTab,
        kKTPKeyBlockMoreSubTabs,
        kKTPKeyHideTyping,
        kKTPKeyStripMetadata,
        kKTPKeyExpandOpenChats,
        kKTPKeyOpenLinksInSafari,
        kKTPKeyConfirmVoiceCall,
        kKTPKeyCleanLinkTracking,
        kKTPKeyDismissKeyboardOnScroll,
        kKTPKeyMuteVideosByDefault,
        kKTPKeyVideoSpeedControl,
    ];
}

- (NSString *)exportJSONString {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    for (NSString *key in [self allBoolKeys]) {
        dict[key] = @([ud boolForKey:key]);
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:dict options:NSJSONWritingPrettyPrinted error:nil];
    return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
}

- (BOOL)importJSONString:(NSString *)json {
    if (!json || json.length == 0) return NO;
    NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) return NO;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![obj isKindOfClass:[NSDictionary class]]) return NO;
    NSDictionary *dict = (NSDictionary *)obj;
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    BOOL appliedAny = NO;
    for (NSString *key in [self allBoolKeys]) {
        id val = dict[key];
        if ([val isKindOfClass:[NSNumber class]]) {
            [ud setBool:[val boolValue] forKey:key];
            appliedAny = YES;
        }
    }
    if (appliedAny) {
        [self reloadFromDefaults];
        [self postChange];
    }
    return appliedAny;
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
    [ud setBool:NO forKey:kKTPKeyOneFingerEnabled];
    [ud setBool:NO forKey:kKTPKeyTwoFingerEnabled];
    [ud setBool:NO forKey:kKTPKeyVideoEnabled];
    [ud setBool:NO forKey:kKTPKeyGlassTabBarEnabled];
    [ud setDouble:14.0 forKey:kKTPKeyGlassMargin];
    [ud setDouble:58.0 forKey:kKTPKeyGlassHeight];
    [ud setBool:YES forKey:kKTPKeyShowTabChats];
    [ud setBool:YES forKey:kKTPKeyShowTabOpenChats];
    [ud setBool:YES forKey:kKTPKeyShowTabShopping];
    [ud setBool:YES forKey:kKTPKeyShowTabMore];
    [ud setBool:NO forKey:kKTPKeyAdBlockEnabled];
    [ud setBool:NO forKey:kKTPKeyHideCommunity];
    [ud setBool:NO forKey:kKTPKeyKeepDeleted];
    [ud setBool:NO forKey:kKTPKeyBlockNewsTab];
    [ud setBool:NO forKey:kKTPKeyBlockShortformTab];
    [ud setBool:NO forKey:kKTPKeyBlockMoreSubTabs];
    [ud setBool:NO forKey:kKTPKeyHideTyping];
    [ud setBool:NO forKey:kKTPKeyStripMetadata];
    [ud setBool:NO forKey:kKTPKeyExpandOpenChats];
    [ud setBool:NO forKey:kKTPKeyOpenLinksInSafari];
    [ud setBool:NO forKey:kKTPKeyConfirmVoiceCall];
    [ud setBool:NO forKey:kKTPKeyCleanLinkTracking];
    [ud setBool:NO forKey:kKTPKeyDismissKeyboardOnScroll];
    [ud setBool:NO forKey:kKTPKeyMuteVideosByDefault];
    [ud setBool:NO forKey:kKTPKeyVideoSpeedControl];
    [self reloadFromDefaults];
    [self postChange];
}

@end

#pragma mark - Cache & Toast Helpers

static void ktp_showSimpleToast(UIWindow *window, NSString *message, BOOL isError) {
    if (!window || message.length == 0) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        UILabel *label = [[UILabel alloc] init];
        label.text = message;
        label.textColor = [UIColor whiteColor];
        label.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
        label.textAlignment = NSTextAlignmentCenter;
        label.numberOfLines = 2;
        label.backgroundColor = isError
            ? [UIColor colorWithRed:0.80 green:0.15 blue:0.15 alpha:0.90]
            : [UIColor colorWithWhite:0.0 alpha:0.84];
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
    });
}

static NSArray<NSString *> *ktp_cacheDirectories(void) {
    NSMutableArray<NSString *> *dirs = [NSMutableArray array];
    NSString *home = NSHomeDirectory();
    if (!home) return dirs;
    [dirs addObject:[home stringByAppendingPathComponent:@"Library/Caches"]];
    [dirs addObject:[home stringByAppendingPathComponent:@"tmp"]];

    NSString *fakeGroups = [home stringByAppendingPathComponent:@"Documents/FakeGroupContainers"];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSString *> *entries = [fm contentsOfDirectoryAtPath:fakeGroups error:nil];
    for (NSString *entry in entries) {
        NSString *gCaches = [[fakeGroups stringByAppendingPathComponent:entry] stringByAppendingPathComponent:@"Library/Caches"];
        BOOL isDir = NO;
        if ([fm fileExistsAtPath:gCaches isDirectory:&isDir] && isDir) {
            [dirs addObject:gCaches];
        }
        NSString *gTmp = [[fakeGroups stringByAppendingPathComponent:entry] stringByAppendingPathComponent:@"tmp"];
        if ([fm fileExistsAtPath:gTmp isDirectory:&isDir] && isDir) {
            [dirs addObject:gTmp];
        }
    }
    return dirs;
}

static unsigned long long ktp_directorySize(NSString *dirPath) {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:dirPath isDirectory:&isDir] || !isDir) return 0;
    unsigned long long total = 0;
    NSDirectoryEnumerator *en = [fm enumeratorAtURL:[NSURL fileURLWithPath:dirPath isDirectory:YES]
                         includingPropertiesForKeys:@[NSURLFileSizeKey, NSURLIsRegularFileKey]
                                            options:0
                                       errorHandler:nil];
    for (NSURL *url in en) {
        NSNumber *isReg = nil;
        [url getResourceValue:&isReg forKey:NSURLIsRegularFileKey error:nil];
        if ([isReg boolValue]) {
            NSNumber *sz = nil;
            [url getResourceValue:&sz forKey:NSURLFileSizeKey error:nil];
            total += [sz unsignedLongLongValue];
        }
    }
    return total;
}

static void ktp_calculateCacheSizeBytes(void (^completion)(unsigned long long bytes)) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        unsigned long long total = 0;
        for (NSString *dir in ktp_cacheDirectories()) {
            total += ktp_directorySize(dir);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(total);
        });
    });
}

static void ktp_clearCacheDirectories(void (^completion)(unsigned long long freedBytes)) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        unsigned long long before = 0;
        NSArray<NSString *> *dirs = ktp_cacheDirectories();
        for (NSString *dir in dirs) {
            before += ktp_directorySize(dir);
            NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:dir error:nil];
            for (NSString *name in items) {
                [fm removeItemAtPath:[dir stringByAppendingPathComponent:name] error:nil];
            }
        }
        unsigned long long after = 0;
        for (NSString *dir in dirs) {
            after += ktp_directorySize(dir);
        }
        unsigned long long freed = (before > after) ? (before - after) : 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(freed);
        });
    });
}

static NSString *ktp_formatBytes(unsigned long long bytes) {
    double mb = (double)bytes / (1024.0 * 1024.0);
    if (mb >= 1024.0) {
        return [NSString stringWithFormat:@"%.2f GB", mb / 1024.0];
    }
    return [NSString stringWithFormat:@"%.1f MB", mb];
}

#pragma mark - KTPSettingsViewController

typedef NS_ENUM(NSInteger, KTPSettingsPage) {
    KTPSettingsPageDownload = 0,
    KTPSettingsPageTabBar   = 1,
    KTPSettingsPageChat     = 2,
    KTPSettingsPageHomeFeed = 3,
};

@interface KTPSettingsDetailViewController : UITableViewController
@property (nonatomic, assign) KTPSettingsPage page;
- (instancetype)initWithPage:(KTPSettingsPage)page;
@end

@implementation KTPSettingsDetailViewController

- (instancetype)initWithPage:(KTPSettingsPage)page {
    UITableViewStyle style = UITableViewStyleGrouped;
    if (@available(iOS 13.0, *)) {
        style = UITableViewStyleInsetGrouped;
    }
    self = [super initWithStyle:style];
    if (self) {
        _page = page;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    switch (self.page) {
        case KTPSettingsPageDownload: self.title = @"다운로드"; break;
        case KTPSettingsPageTabBar:   self.title = @"탭 바"; break;
        case KTPSettingsPageChat:     self.title = @"채팅"; break;
        case KTPSettingsPageHomeFeed: self.title = @"홈 및 피드"; break;
    }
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
    return (self.page == KTPSettingsPageTabBar || self.page == KTPSettingsPageChat) ? 3 : 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (self.page) {
        case KTPSettingsPageDownload:
            return 3;
        case KTPSettingsPageTabBar:
            if (section == 0) return 1;
            if (section == 1) return 5;
            return 3;
        case KTPSettingsPageChat:
            if (section == 0) return 4;
            if (section == 1) return 3;
            return 2;
        case KTPSettingsPageHomeFeed:
            return 3;
    }
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (self.page) {
        case KTPSettingsPageDownload:
            return @"프로필 사진 · 영상 저장";
        case KTPSettingsPageTabBar:
            if (section == 0) return @"리퀴드 글래스 탭바";
            if (section == 1) return @"탭바 항목 표시";
            return @"탭 동작";
        case KTPSettingsPageChat:
            if (section == 0) return @"메시지";
            if (section == 1) return @"개인정보";
            return @"미디어 재생";
        case KTPSettingsPageHomeFeed:
            return @"광고 · 추천";
    }
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    switch (self.page) {
        case KTPSettingsPageDownload:
            return @"프로필 사진·배경 사진·영상을 전체화면으로 연 뒤 길게 누르면 원본 해상도로 사진첩에 저장할 수 있습니다.";
        case KTPSettingsPageTabBar:
            if (section == 1) {
                return @"원하는 탭만 선택해 표시할 수 있으며, 변경 즉시 반영됩니다.";
            }
            if (section == 2) {
                return @"선택된 탭을 다시 눌러도 소식·숏폼·더보기 서브탭(게임·이벤트 등)으로 넘어가지 않습니다. 목록이 내려가 있으면 맨 위로 올라갑니다.";
            }
            return nil;
        case KTPSettingsPageChat: {
            if (section == 0) {
                NSString *text = @"'삭제된 메시지 보기', '입력 중 표시 숨기기'는 앱을 완전히 종료했다가 다시 실행해야 적용되며, 나머지 옵션은 바로 적용됩니다.";
                return [text stringByAppendingFormat:@"\n입력 중 숨기기: %@ (막은 입력 신호 %d회)",
                        ktp_typing_hooked ? @"적용됨" : @"적용 안 됨", ktp_typing_blocked];
            }
            if (section == 1) {
                return @"사진·영상 전송 전 GPS·카메라 정보를 제거하고, 외부 링크의 추적 파라미터를 정리해 Safari로 엽니다.";
            }
            return @"영상은 무음으로 시작하며(음성메시지 제외), 영상 재생 화면의 재생 바 위에 배속 조절 UI(1.00x~2.00x, 0.05 단위)를 표시합니다. 영상을 닫으면 1.00x로 초기화됩니다.";
        }
        case KTPSettingsPageHomeFeed:
            return @"광고 배너와 오픈채팅 탭의 커뮤니티 영역을 숨깁니다. '오픈채팅 목록 자동 펼치기'는 바로 적용되며, 나머지는 앱을 완전히 종료했다가 다시 실행해야 적용됩니다.";
    }
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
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

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    KTPSettings *s = [KTPSettings shared];

    if (self.page == KTPSettingsPageDownload) {
        switch (indexPath.row) {
            case 0: return [self makeSwitchCellWithTitle:@"한 손가락 길게 누르기 (전체화면)" on:s.oneFingerEnabled tag:101];
            case 1: return [self makeSwitchCellWithTitle:@"두 손가락 길게 누르기 (화면 스캔)" on:s.twoFingerEnabled tag:102];
            default: return [self makeSwitchCellWithTitle:@"영상(MP4) 저장 포함" on:s.videoEnabled tag:103];
        }
    }

    if (self.page == KTPSettingsPageTabBar) {
        if (indexPath.section == 0) {
            return [self makeSwitchCellWithTitle:@"리퀴드 글래스 적용" on:s.glassTabBarEnabled tag:200];
        }
        if (indexPath.section == 1) {
            switch (indexPath.row) {
                case 0: {
                    UITableViewCell *cell = [self makeSwitchCellWithTitle:@"홈 (친구) · 필수" on:YES tag:300];
                    ((UISwitch *)cell.accessoryView).enabled = NO;
                    return cell;
                }
                case 1: return [self makeSwitchCellWithTitle:@"채팅" on:s.showTabChats tag:301];
                case 2: return [self makeSwitchCellWithTitle:@"오픈채팅" on:s.showTabOpenChats tag:302];
                case 3: return [self makeSwitchCellWithTitle:@"쇼핑" on:s.showTabShopping tag:303];
                default: return [self makeSwitchCellWithTitle:@"설정 (더보기)" on:s.showTabMore tag:304];
            }
        }
        if (indexPath.row == 0) {
            return [self makeSwitchCellWithTitle:@"소식 전환 끄기" on:s.blockNewsTab tag:305];
        }
        if (indexPath.row == 1) {
            return [self makeSwitchCellWithTitle:@"숏폼 전환 끄기" on:s.blockShortformTab tag:306];
        }
        return [self makeSwitchCellWithTitle:@"더보기 서브탭 전환 끄기" on:s.blockMoreSubTabs tag:307];
    }

    if (self.page == KTPSettingsPageChat) {
        if (indexPath.section == 0) {
            switch (indexPath.row) {
                case 0: return [self makeSwitchCellWithTitle:@"삭제된 메시지 보기" on:s.keepDeleted tag:402];
                case 1: return [self makeSwitchCellWithTitle:@"입력 중 표시 숨기기" on:s.hideTyping tag:403];
                case 2: return [self makeSwitchCellWithTitle:@"스크롤 시 키보드 자동 내리기" on:s.dismissKeyboardOnScroll tag:409];
                default: return [self makeSwitchCellWithTitle:@"보이스톡·페이스톡 발신 확인" on:s.confirmVoiceCall tag:407];
            }
        }
        if (indexPath.section == 1) {
            switch (indexPath.row) {
                case 0: return [self makeSwitchCellWithTitle:@"전송 시 사진·영상 위치/메타데이터 제거" on:s.stripMetadata tag:404];
                case 1: return [self makeSwitchCellWithTitle:@"외부 링크 Safari로 바로 열기" on:s.openLinksInSafari tag:406];
                default: return [self makeSwitchCellWithTitle:@"링크 추적 파라미터 제거" on:s.cleanLinkTracking tag:408];
            }
        }
        if (indexPath.row == 0) {
            return [self makeSwitchCellWithTitle:@"영상 기본 음소거 시작" on:s.muteVideosByDefault tag:410];
        }
        return [self makeSwitchCellWithTitle:@"영상 재생 화면 배속 조절 표시" on:s.videoSpeedControlEnabled tag:411];
    }

    if (indexPath.row == 0) {
        return [self makeSwitchCellWithTitle:@"광고 제거" on:s.adBlockEnabled tag:400];
    }
    if (indexPath.row == 1) {
        return [self makeSwitchCellWithTitle:@"오픈채팅 탭에 뜨는 커뮤니티 숨기기" on:s.hideCommunity tag:401];
    }
    return [self makeSwitchCellWithTitle:@"오픈채팅 목록 자동 펼치기" on:s.expandOpenChats tag:405];
}

- (void)switchChanged:(UISwitch *)sender {
    KTPSettings *s = [KTPSettings shared];
    switch (sender.tag) {
        case 101: s.oneFingerEnabled = sender.isOn; break;
        case 102: s.twoFingerEnabled = sender.isOn; break;
        case 103: s.videoEnabled = sender.isOn; break;
        case 200: s.glassTabBarEnabled = sender.isOn; break;
        case 301: s.showTabChats = sender.isOn; break;
        case 302: s.showTabOpenChats = sender.isOn; break;
        case 303: s.showTabShopping = sender.isOn; break;
        case 304: s.showTabMore = sender.isOn; break;
        case 305: s.blockNewsTab = sender.isOn; break;
        case 306: s.blockShortformTab = sender.isOn; break;
        case 307: s.blockMoreSubTabs = sender.isOn; break;
        case 400: s.adBlockEnabled = sender.isOn; break;
        case 401: s.hideCommunity = sender.isOn; break;
        case 402: s.keepDeleted = sender.isOn; break;
        case 403: s.hideTyping = sender.isOn; break;
        case 404: s.stripMetadata = sender.isOn; break;
        case 405: s.expandOpenChats = sender.isOn; break;
        case 406: s.openLinksInSafari = sender.isOn; break;
        case 407: s.confirmVoiceCall = sender.isOn; break;
        case 408: s.cleanLinkTracking = sender.isOn; break;
        case 409: s.dismissKeyboardOnScroll = sender.isOn; break;
        case 410: s.muteVideosByDefault = sender.isOn; break;
        case 411: s.videoSpeedControlEnabled = sender.isOn; break;
        default: break;
    }
}

@end

@interface KTPSettingsViewController : UITableViewController <UIDocumentPickerDelegate>
@property (nonatomic, copy) NSString *cacheSizeText;
@property (nonatomic, assign) BOOL isImportingBackup;
@property (nonatomic, copy) NSString *tempExportPath;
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
    self.cacheSizeText = @"계산 중...";
    self.tableView.estimatedRowHeight = 52.0;
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:@"완료"
                                         style:UIBarButtonItemStyleDone
                                        target:self
                                        action:@selector(closeTapped)];
    [self refreshCacheSize];
}

- (void)refreshCacheSize {
    __weak typeof(self) weakSelf = self;
    ktp_calculateCacheSizeBytes(^(unsigned long long bytes) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.cacheSizeText = ktp_formatBytes(bytes);
        [strongSelf.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:0 inSection:1]]
                                    withRowAnimation:UITableViewRowAnimationNone];
    });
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
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 1) return @"관리";
    if (section == 2) return @"초기화";
    if (section == 3) return @"주의사항";
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 2) {
        return [NSString stringWithFormat:@"홈 탭 길게 누르기 또는 화면 아무 곳이나 세 손가락 길게 누르기로 이 설정을 열 수 있습니다.\n감지된 탭바: %@",
                gKTPLastDetectedSummary ?: @"없음"];
    }
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 3) return UITableViewAutomaticDimension;
    return (indexPath.section == 0) ? 52.0 : 48.0;
}

static UIImage *ktp_settingsBadgeIcon(NSString *symbolName, UIColor *bgColor, UIColor *fgColor) {
    static NSMutableDictionary<NSString *, UIImage *> *iconCache = nil;
    if (!iconCache) {
        iconCache = [NSMutableDictionary dictionary];
    }
    UIImage *cached = iconCache[symbolName];
    if (cached) return cached;

    CGSize size = CGSizeMake(30.0, 30.0);
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size];
    UIImage *img = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGRect rect = CGRectInset(CGRectMake(0.0, 0.0, size.width, size.height), 0.25, 0.25);
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:8.0];
        [bgColor setFill];
        [path fill];
        [[UIColor colorWithWhite:1.0 alpha:0.12] setStroke];
        path.lineWidth = 0.5;
        [path stroke];

        if (@available(iOS 13.0, *)) {
            UIImageSymbolConfiguration *cfg =
                [UIImageSymbolConfiguration configurationWithPointSize:15.0 weight:UIImageSymbolWeightSemibold];
            UIImage *sym = [UIImage systemImageNamed:symbolName withConfiguration:cfg];
            if (sym) {
                sym = [sym imageWithTintColor:fgColor renderingMode:UIImageRenderingModeAlwaysOriginal];
                CGFloat maxSide = 18.0;
                CGFloat scale = MIN(maxSide / MAX(sym.size.width, 1.0), maxSide / MAX(sym.size.height, 1.0));
                CGSize drawSize = CGSizeMake(sym.size.width * scale, sym.size.height * scale);
                CGRect drawRect = CGRectMake((size.width - drawSize.width) / 2.0,
                                             (size.height - drawSize.height) / 2.0,
                                             drawSize.width,
                                             drawSize.height);
                [sym drawInRect:drawRect];
            }
        }
    }];
    UIImage *result = [img imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
    if (result && symbolName) {
        iconCache[symbolName] = result;
    }
    return result;
}

- (UITableViewCell *)makeMenuCellWithTitle:(NSString *)title symbol:(NSString *)symbolName bgColor:(UIColor *)bgColor fgColor:(UIColor *)fgColor {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.textLabel.text = title;
    cell.textLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightRegular];
    cell.imageView.image = ktp_settingsBadgeIcon(symbolName, bgColor, fgColor);
    return cell;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UIColor *kakaoYellow = [UIColor colorWithRed:0xFE / 255.0 green:0xE5 / 255.0 blue:0.0 alpha:1.0];
    UIColor *kakaoGold   = [UIColor colorWithRed:0xF5 / 255.0 green:0xB8 / 255.0 blue:0.0 alpha:1.0];
    UIColor *kakaoDark   = [UIColor colorWithRed:0x19 / 255.0 green:0x19 / 255.0 blue:0x19 / 255.0 alpha:1.0];
    UIColor *kakaoBrown  = [UIColor colorWithRed:0x3C / 255.0 green:0x1E / 255.0 blue:0x1E / 255.0 alpha:1.0];
    UIColor *kakaoSlate  = [UIColor colorWithRed:0x2C / 255.0 green:0x2C / 255.0 blue:0x2E / 255.0 alpha:1.0];
    UIColor *kakaoGray   = [UIColor colorWithRed:0x5C / 255.0 green:0x5C / 255.0 blue:0x60 / 255.0 alpha:1.0];

    if (indexPath.section == 0) {
        switch (indexPath.row) {
            case 0: return [self makeMenuCellWithTitle:@"다운로드" symbol:@"arrow.down.to.line" bgColor:kakaoSlate fgColor:kakaoYellow];
            case 1: return [self makeMenuCellWithTitle:@"탭 바" symbol:@"dock.rectangle" bgColor:kakaoBrown fgColor:kakaoYellow];
            case 2: return [self makeMenuCellWithTitle:@"채팅" symbol:@"message.fill" bgColor:kakaoYellow fgColor:kakaoDark];
            default: return [self makeMenuCellWithTitle:@"홈 및 피드" symbol:@"house.fill" bgColor:kakaoGold fgColor:kakaoDark];
        }
    }

    if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
            cell.textLabel.text = @"임시 캐시 정리";
            cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
            cell.detailTextLabel.text = self.cacheSizeText ?: @"계산 중...";
            cell.imageView.image = ktp_settingsBadgeIcon(@"trash.fill", kakaoGray, [UIColor whiteColor]);
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            return cell;
        }
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        if (indexPath.row == 1) {
            cell.textLabel.text = @"설정 백업 (파일로 저장)";
            cell.imageView.image = ktp_settingsBadgeIcon(@"square.and.arrow.up.fill", kakaoBrown, kakaoYellow);
        } else {
            cell.textLabel.text = @"설정 불러오기 (파일 선택)";
            cell.imageView.image = ktp_settingsBadgeIcon(@"folder.fill", kakaoBrown, kakaoYellow);
        }
        cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        if (@available(iOS 13.0, *)) {
            cell.textLabel.textColor = [UIColor labelColor];
        } else {
            cell.textLabel.textColor = [UIColor darkTextColor];
        }
        return cell;
    }

    if (indexPath.section == 2) {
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

    UITableViewCell *warnCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    warnCell.selectionStyle = UITableViewCellSelectionStyleNone;
    warnCell.textLabel.numberOfLines = 0;
    warnCell.textLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];
    if (@available(iOS 13.0, *)) {
        warnCell.textLabel.textColor = [UIColor secondaryLabelColor];
    } else {
        warnCell.textLabel.textColor = [UIColor darkGrayColor];
    }
    warnCell.textLabel.text = @"• 본 트윅은 비공식 변조(재서명) 환경에서 동작하므로 100% 안전을 보장할 수 없습니다.\n• UI·미디어 편의 기능은 로컬에서만 동작하지만, 입력 중 숨기기·삭제된 메시지 보기 등 내부 훅 기능이나 멀티카톡(번들 ID 변경)은 추후 앱 무결성 검사 강화 시 제재 대상이 될 수 있습니다.\n• 카톡 대규모 업데이트 직후에는 동향을 확인한 뒤 적용하고, 불안한 경우 보조 계정에서 먼저 테스트하거나 민감한 기능을 꺼두고 사용하세요.";
    return warnCell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        KTPSettingsDetailViewController *detail =
            [[KTPSettingsDetailViewController alloc] initWithPage:(KTPSettingsPage)indexPath.row];
        [self.navigationController pushViewController:detail animated:YES];
        return;
    }
    if (indexPath.section == 1) {
        UIWindow *win = self.view.window;
        if (indexPath.row == 0) {
            UIAlertController *alert =
                [UIAlertController alertControllerWithTitle:@"임시 캐시 정리"
                                                    message:@"대화 내역은 유지되며 이미지·임시 캐시만 삭제됩니다."
                                             preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"취소" style:UIAlertActionStyleCancel handler:nil]];
            [alert addAction:[UIAlertAction actionWithTitle:@"정리하기"
                                                      style:UIAlertActionStyleDestructive
                                                    handler:^(UIAlertAction * _Nonnull action) {
                __weak typeof(self) weakSelf = self;
                ktp_clearCacheDirectories(^(unsigned long long freedBytes) {
                    if (@available(iOS 10.0, *)) {
                        [[[UINotificationFeedbackGenerator alloc] init] notificationOccurred:UINotificationFeedbackTypeSuccess];
                    }
                    ktp_showSimpleToast(win,
                                        [NSString stringWithFormat:@"%@ 캐시를 정리했습니다", ktp_formatBytes(freedBytes)],
                                        NO);
                    [weakSelf refreshCacheSize];
                });
            }]];
            [self presentViewController:alert animated:YES completion:nil];
            return;
        }
        if (indexPath.row == 1) {
            NSString *json = [[KTPSettings shared] exportJSONString];
            NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
            if (data.length > 0) {
                NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"KaTalkPlus-Settings.json"];
                NSError *writeErr = nil;
                if ([data writeToFile:tmpPath options:NSDataWritingAtomic error:&writeErr]) {
                    self.isImportingBackup = NO;
                    self.tempExportPath = tmpPath;
                    UIDocumentPickerViewController *picker =
                        [[UIDocumentPickerViewController alloc] initForExportingURLs:@[[NSURL fileURLWithPath:tmpPath]]
                                                                              asCopy:YES];
                    picker.delegate = self;
                    [self presentViewController:picker animated:YES completion:nil];
                } else {
                    ktp_showSimpleToast(win, @"설정 백업 실패", YES);
                }
            } else {
                ktp_showSimpleToast(win, @"설정 백업 실패", YES);
            }
            return;
        }
        self.isImportingBackup = YES;
        UIDocumentPickerViewController *picker =
            [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON, UTTypePlainText]
                                                                        asCopy:YES];
        picker.delegate = self;
        picker.allowsMultipleSelection = NO;
        [self presentViewController:picker animated:YES completion:nil];
        return;
    }
    if (indexPath.section == 2 && indexPath.row == 0) {
        [[KTPSettings shared] resetDefaults];
        [self.tableView reloadData];
    }
}

- (void)cleanupTempExportFile {
    if (self.tempExportPath.length > 0) {
        [[NSFileManager defaultManager] removeItemAtPath:self.tempExportPath error:nil];
        self.tempExportPath = nil;
    }
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    UIWindow *win = self.view.window;
    if (!self.isImportingBackup) {
        [self cleanupTempExportFile];
        if (@available(iOS 10.0, *)) {
            [[[UINotificationFeedbackGenerator alloc] init] notificationOccurred:UINotificationFeedbackTypeSuccess];
        }
        ktp_showSimpleToast(win, @"설정 파일을 저장했습니다", NO);
        return;
    }
    NSURL *url = urls.firstObject;
    if (!url) return;
    BOOL accessing = [url startAccessingSecurityScopedResource];
    NSError *readErr = nil;
    NSString *text = [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:&readErr];
    if (accessing) {
        [url stopAccessingSecurityScopedResource];
    }
    if (text.length > 0 && [[KTPSettings shared] importJSONString:text]) {
        if (@available(iOS 10.0, *)) {
            [[[UINotificationFeedbackGenerator alloc] init] notificationOccurred:UINotificationFeedbackTypeSuccess];
        }
        ktp_showSimpleToast(win, @"설정을 불러왔습니다", NO);
        [self.tableView reloadData];
    } else {
        if (@available(iOS 10.0, *)) {
            [[[UINotificationFeedbackGenerator alloc] init] notificationOccurred:UINotificationFeedbackTypeError];
        }
        ktp_showSimpleToast(win, @"올바른 설정 파일이 아닙니다", YES);
    }
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    if (!self.isImportingBackup) {
        [self cleanupTempExportFile];
    }
}

@end

static void ktp_presentSettingsFromWindow(UIWindow *window) {
    if (!window) return;
    UIViewController *topVC = ktp_topViewControllerInWindow(window);
    if (!topVC) return;
    if ([topVC isKindOfClass:[KTPSettingsViewController class]] ||
        [topVC isKindOfClass:[KTPSettingsDetailViewController class]]) return;
    if ([topVC isKindOfClass:[UINavigationController class]]) {
        UIViewController *navTop = ((UINavigationController *)topVC).topViewController;
        if ([navTop isKindOfClass:[KTPSettingsViewController class]] ||
            [navTop isKindOfClass:[KTPSettingsDetailViewController class]]) {
            return;
        }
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

#pragma mark - Generic Tab Bar Discovery, Visibility & Liquid Glass

@interface KTPTabBarHandle : NSObject
@property (nonatomic, weak) UIView *barView;
@property (nonatomic, weak) UIView *itemsContainer;
@property (nonatomic, strong) NSArray<UIView *> *tabItems;
@end

@implementation KTPTabBarHandle
@end

@interface KTPTabBarOrigState : NSObject
@property (nonatomic, assign) BOOL isUITabBar;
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

static BOOL ktp_isDarkStyle(UIView *view) {
    if (@available(iOS 13.0, *)) {
        return view.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    }
    return NO;
}

static void ktp_saveViewOrigPropsIfNeeded(UIView *v) {
    if (!v) return;
    if (!objc_getAssociatedObject(v, kKTPViewOrigBgColorKey)) {
        id bg = v.backgroundColor ? (id)v.backgroundColor : (id)[NSNull null];
        objc_setAssociatedObject(v, kKTPViewOrigBgColorKey, bg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!objc_getAssociatedObject(v, kKTPViewOrigHiddenKey)) {
        objc_setAssociatedObject(v, kKTPViewOrigHiddenKey, @(v.hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!objc_getAssociatedObject(v, kKTPViewOrigAlphaKey)) {
        objc_setAssociatedObject(v, kKTPViewOrigAlphaKey, @(v.alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static void ktp_restoreViewOrigProps(UIView *v) {
    if (!v) return;
    id bg = objc_getAssociatedObject(v, kKTPViewOrigBgColorKey);
    if (bg) {
        v.backgroundColor = [bg isKindOfClass:[UIColor class]] ? (UIColor *)bg : nil;
    }
    NSNumber *hid = objc_getAssociatedObject(v, kKTPViewOrigHiddenKey);
    if (hid) {
        v.hidden = [hid boolValue];
    }
    NSNumber *alp = objc_getAssociatedObject(v, kKTPViewOrigAlphaKey);
    if (alp) {
        v.alpha = (CGFloat)[alp doubleValue];
    }
}

static void ktp_saveOrigStateIfNeeded(UIView *barView) {
    if (objc_getAssociatedObject(barView, kKTPBarOrigStateKey)) return;
    KTPTabBarOrigState *st = [[KTPTabBarOrigState alloc] init];
    st.backgroundColor = barView.backgroundColor;
    if ([barView isKindOfClass:[UITabBar class]]) {
        UITabBar *tb = (UITabBar *)barView;
        st.isUITabBar = YES;
        st.translucent = tb.translucent;
        st.barTintColor = tb.barTintColor;
        st.backgroundImage = tb.backgroundImage;
        st.shadowImage = tb.shadowImage;
        if (@available(iOS 13.0, *)) {
            st.standardAppearance = tb.standardAppearance ? [tb.standardAppearance copy] : nil;
            if (@available(iOS 15.0, *)) {
                st.scrollEdgeAppearance = tb.scrollEdgeAppearance ? [tb.scrollEdgeAppearance copy] : nil;
            }
        }
    }
    objc_setAssociatedObject(barView, kKTPBarOrigStateKey, st, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static BOOL ktp_viewContainsAnyTabItem(UIView *view, NSSet<UIView *> *itemSet) {
    if (!view || itemSet.count == 0) return NO;
    for (UIView *item in itemSet) {
        if (item == view || [item isDescendantOfView:view]) {
            return YES;
        }
    }
    return NO;
}

// Stack view as the app set it up: margins, margin-relative flag, safe-area flag.
static void ktp_restoreStack(UIStackView *sv) {
    NSArray *orig = objc_getAssociatedObject(sv, kKTPStackOrigMarginsKey);
    if (!orig) return;
    sv.layoutMargins = [orig[0] UIEdgeInsetsValue];
    sv.layoutMarginsRelativeArrangement = [orig[1] boolValue];
    sv.insetsLayoutMarginsFromSafeArea = [orig[2] boolValue];
}

static void ktp_restoreOrigState(UIView *barView, UIView *itemsContainer, NSArray<UIView *> *tabItems) {
    KTPTabBarOrigState *st = objc_getAssociatedObject(barView, kKTPBarOrigStateKey);
    if (st) {
        barView.backgroundColor = st.backgroundColor;
        if (st.isUITabBar && [barView isKindOfClass:[UITabBar class]]) {
            UITabBar *tb = (UITabBar *)barView;
            tb.translucent = st.translucent;
            tb.barTintColor = st.barTintColor;
            tb.backgroundImage = st.backgroundImage;
            tb.shadowImage = st.shadowImage;
            if (@available(iOS 13.0, *)) {
                if (st.standardAppearance) {
                    tb.standardAppearance = [(UITabBarAppearance *)st.standardAppearance copy];
                }
                if (@available(iOS 15.0, *)) {
                    tb.scrollEdgeAppearance = st.scrollEdgeAppearance
                        ? [(UITabBarAppearance *)st.scrollEdgeAppearance copy]
                        : nil;
                }
            }
        }
    }

    UIView *shadowContainer = objc_getAssociatedObject(barView, kKTPBarShadowViewKey);
    if (shadowContainer) {
        shadowContainer.hidden = YES;
    }

    if ([itemsContainer isKindOfClass:[UIStackView class]]) {
        ktp_restoreStack((UIStackView *)itemsContainer);
    }

    for (UIView *sub in barView.subviews) {
        if (sub == shadowContainer) continue;
        ktp_restoreViewOrigProps(sub);
    }
    if (itemsContainer && itemsContainer != barView) {
        ktp_restoreViewOrigProps(itemsContainer);
    }
}

static void ktp_clearBarBackground(UIView *barView, UIView *shadowContainer, UIView *itemsContainer, NSArray<UIView *> *tabItems) {
    barView.backgroundColor = [UIColor clearColor];

    if ([barView isKindOfClass:[UITabBar class]]) {
        UITabBar *tb = (UITabBar *)barView;
        tb.translucent = YES;
        tb.barTintColor = [UIColor clearColor];
        tb.backgroundImage = [[UIImage alloc] init];
        tb.shadowImage = [[UIImage alloc] init];
        if (@available(iOS 13.0, *)) {
            UITabBarAppearance *appearance = tb.standardAppearance
                ? [tb.standardAppearance copy]
                : [[UITabBarAppearance alloc] init];
            [appearance configureWithTransparentBackground];
            appearance.backgroundColor = [UIColor clearColor];
            appearance.backgroundEffect = nil;
            appearance.shadowColor = [UIColor clearColor];
            appearance.shadowImage = [[UIImage alloc] init];
            tb.standardAppearance = appearance;
            if (@available(iOS 15.0, *)) {
                tb.scrollEdgeAppearance = appearance;
            }
        }
    }

    NSSet<UIView *> *itemSet = [NSSet setWithArray:tabItems ?: @[]];
    CGFloat barW = barView.bounds.size.width;

    for (UIView *sub in barView.subviews) {
        if (sub == shadowContainer) continue;
        if ([sub isKindOfClass:[UIControl class]]) continue;
        if ([itemSet containsObject:sub]) continue;

        NSString *clsName = NSStringFromClass([sub class]);
        if ([clsName containsString:@"_UIBarBackground"] ||
            [clsName containsString:@"TabBarBackground"]) {
            ktp_saveViewOrigPropsIfNeeded(sub);
            sub.hidden = YES;
            sub.alpha = 0.0;
            continue;
        }

        BOOL containsItems = ktp_viewContainsAnyTabItem(sub, itemSet);
        if (!containsItems) {
            // Hide 1px top hairline / separator or standalone opaque background views.
            if (barW > 0 && sub.frame.size.width >= barW * 0.85) {
                // A full-width image view is the bar's own background and would cover the glass.
                if (sub.frame.size.height <= 2.5 || [sub isKindOfClass:[UIVisualEffectView class]] ||
                    [sub isKindOfClass:[UIImageView class]]) {
                    ktp_saveViewOrigPropsIfNeeded(sub);
                    sub.hidden = YES;
                    sub.alpha = 0.0;
                    continue;
                }
                if (sub.backgroundColor) {
                    CGFloat alpha = 0.0;
                    if ([sub.backgroundColor getRed:NULL green:NULL blue:NULL alpha:&alpha] && alpha > 0.05) {
                        ktp_saveViewOrigPropsIfNeeded(sub);
                        sub.backgroundColor = [UIColor clearColor];
                    }
                }
            }
        } else {
            // Clear backgroundColor on wrapper container holding the tab items so glass shows cleanly.
            if (sub.backgroundColor) {
                CGFloat alpha = 0.0;
                if ([sub.backgroundColor getRed:NULL green:NULL blue:NULL alpha:&alpha] && alpha > 0.05) {
                    ktp_saveViewOrigPropsIfNeeded(sub);
                    sub.backgroundColor = [UIColor clearColor];
                }
            }
        }
    }

    if (itemsContainer && itemsContainer != barView && itemsContainer.backgroundColor) {
        CGFloat alpha = 0.0;
        if ([itemsContainer.backgroundColor getRed:NULL green:NULL blue:NULL alpha:&alpha] && alpha > 0.05) {
            ktp_saveViewOrigPropsIfNeeded(itemsContainer);
            itemsContainer.backgroundColor = [UIColor clearColor];
        }
    }
}

static void ktp_applyTabVisibilityToHandle(KTPTabBarHandle *handle) {
    UIView *barView = handle.barView;
    UIView *itemsContainer = handle.itemsContainer;
    NSArray<UIView *> *tabItems = handle.tabItems;
    if (!barView || !barView.window || CGRectIsEmpty(barView.bounds)) return;
    if (tabItems.count != 5) return;

    KTPSettings *s = [KTPSettings shared];
    NSMutableArray<UIView *> *visible = [NSMutableArray array];

    for (NSUInteger i = 0; i < tabItems.count; i++) {
        UIView *item = tabItems[i];
        BOOL show = [s isTabVisibleAtIndex:(NSInteger)i];
        item.hidden = !show;
        item.userInteractionEnabled = show;
        if (show) {
            [visible addObject:item];
        }
    }

    if (visible.count == 0) return;

    CGFloat pad = s.glassTabBarEnabled ? s.glassMargin : 0.0;

    if ([itemsContainer isKindOfClass:[UIStackView class]]) {
        UIStackView *sv = (UIStackView *)itemsContainer;
        if (!objc_getAssociatedObject(sv, kKTPStackOrigMarginsKey)) {
            objc_setAssociatedObject(sv, kKTPStackOrigMarginsKey,
                                     @[[NSValue valueWithUIEdgeInsets:sv.layoutMargins],
                                       @(sv.isLayoutMarginsRelativeArrangement),
                                       @(sv.insetsLayoutMarginsFromSafeArea)],
                                     OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        // Never read the current margins back: with safe-area insets on, doing so
        // grew the bottom margin on every layout pass and pushed the icons up.
        CGFloat side = MAX(0.0, pad - CGRectGetMinX(sv.frame));
        if (side > 0.0) {
            sv.insetsLayoutMarginsFromSafeArea = NO;
            sv.layoutMarginsRelativeArrangement = YES;
            sv.layoutMargins = UIEdgeInsetsMake(0.0, side, 0.0, side);
        } else {
            ktp_restoreStack(sv);
        }
    } else if (itemsContainer) {
        CGFloat containerW = itemsContainer.bounds.size.width;
        if (containerW <= 0) containerW = barView.bounds.size.width;
        CGFloat availW = MAX(0.0, containerW - pad * 2.0);
        CGFloat itemW = availW / (CGFloat)visible.count;

        for (NSUInteger i = 0; i < visible.count; i++) {
            UIView *item = visible[i];
            CGRect f = item.frame;
            f.origin.x = pad + itemW * (CGFloat)i;
            f.size.width = itemW;
            item.frame = f;
        }
    }
}

#pragma mark - iOS 26 system tab bar

// KakaoTalk draws its own tab bar. On iOS 26 we lay a real UITabBar over it, so
// the system renders Liquid Glass; taps are forwarded to the app's own buttons.
@interface KTPNativeTabBar : UITabBar <UITabBarDelegate>
@property (nonatomic, weak) KTPTabBarHandle *handle;
@property (nonatomic, strong) NSTimer *badgeTimer;
- (void)ktp_sync;
- (void)ktp_syncBadges;
@end

static UIControl *ktp_controlIn(UIView *v) {
    if ([v isKindOfClass:[UIControl class]]) return (UIControl *)v;
    for (UIView *sub in v.subviews) {
        UIControl *found = ktp_controlIn(sub);
        if (found) return found;
    }
    return nil;
}

static BOOL ktp_isVisibleWithinRoot(UIView *v, UIView *root) {
    UIView *cur = v;
    while (cur && cur != root) {
        if (cur.hidden || cur.alpha < 0.05) return NO;
        cur = cur.superview;
    }
    return YES;
}

static void ktp_findBadgeInView(UIView *v, UIView *root, NSString **outText, BOOL *outHasDot) {
    if (!v || v.hidden || v.alpha < 0.05) return;
    if (*outText) return;

    if ([v isKindOfClass:[UILabel class]] && !CGRectIsEmpty(v.bounds) && ktp_isVisibleWithinRoot(v, root)) {
        UILabel *lbl = (UILabel *)v;
        NSString *txt = [lbl.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (txt.length >= 1 && txt.length <= 5) {
            unichar ch = [txt characterAtIndex:0];
            if ((ch >= '0' && ch <= '9') || [txt isEqualToString:@"N"]) {
                *outText = txt;
                return;
            }
        }
    }

    if (!*outHasDot && v.backgroundColor && ktp_isVisibleWithinRoot(v, root)) {
        CGFloat w = v.bounds.size.width;
        CGFloat h = v.bounds.size.height;
        if (w >= 3.0 && w <= 12.0 && h >= 3.0 && h <= 12.0 && fabs(w - h) <= 2.5) {
            CGFloat r = 0, g = 0, b = 0, a = 0;
            if ([v.backgroundColor getRed:&r green:&g blue:&b alpha:&a]) {
                if (a > 0.5 && r > 0.70 && g < 0.45 && b < 0.45) {
                    *outHasDot = YES;
                }
            }
        }
    }

    for (UIView *sub in v.subviews) {
        ktp_findBadgeInView(sub, root, outText, outHasDot);
        if (*outText) return;
    }
}

static NSString *ktp_badgeValueForTabItem(UIView *tabItem) {
    if (!tabItem) return nil;
    NSString *badgeText = nil;
    BOOL hasDot = NO;
    ktp_findBadgeInView(tabItem, tabItem, &badgeText, &hasDot);
    if (badgeText.length > 0) return badgeText;
    if (hasDot) return @"";
    return nil;
}

static BOOL ktp_scrollVisibleListToTop(UIView *view, UIWindow *window);

@implementation KTPNativeTabBar

- (void)dealloc {
    [self.badgeTimer invalidate];
    self.badgeTimer = nil;
}

- (void)willMoveToWindow:(UIWindow *)newWindow {
    [super willMoveToWindow:newWindow];
    if (!newWindow) {
        [self.badgeTimer invalidate];
        self.badgeTimer = nil;
    } else if (!self.badgeTimer) {
        __weak typeof(self) weakSelf = self;
        self.badgeTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                          repeats:YES
                                                            block:^(NSTimer * _Nonnull timer) {
            [weakSelf ktp_syncBadges];
        }];
    }
}

- (void)ktp_syncBadges {
    if ([UIApplication sharedApplication].applicationState != UIApplicationStateActive) return;
    if (!self.window || self.hidden || self.handle.tabItems.count != 5) return;
    for (UITabBarItem *item in self.items) {
        NSString *badge = ktp_badgeValueForTabItem(self.handle.tabItems[item.tag]);
        if (!(item.badgeValue == badge || [item.badgeValue isEqualToString:badge])) {
            item.badgeValue = badge;
        }
    }
}

- (void)ktp_sync {
    KTPTabBarHandle *h = self.handle;
    if (h.tabItems.count != 5) return;

    NSArray<NSString *> *titles = @[@"친구", @"채팅", @"오픈채팅", @"쇼핑", @"더보기"];
    NSArray<NSString *> *symbols = @[@"person.fill", @"message.fill",
                                     @"bubble.left.and.bubble.right.fill", @"bag.fill", @"ellipsis"];
    NSMutableArray<NSNumber *> *wanted = [NSMutableArray array];
    for (NSInteger i = 0; i < 5; i++) {
        if ([[KTPSettings shared] isTabVisibleAtIndex:i]) [wanted addObject:@(i)];
    }

    NSArray *current = [self.items valueForKey:@"tag"];
    if (![current isEqualToArray:wanted]) {
        NSMutableArray<UITabBarItem *> *items = [NSMutableArray array];
        for (NSNumber *n in wanted) {
            NSInteger i = n.integerValue;
            [items addObject:[[UITabBarItem alloc] initWithTitle:titles[i]
                                                           image:[UIImage systemImageNamed:symbols[i]]
                                                             tag:i]];
        }
        [self setItems:items animated:NO];
    }

    for (UITabBarItem *item in self.items) {
        if (ktp_controlIn(h.tabItems[item.tag]).isSelected) {
            if (self.selectedItem != item) self.selectedItem = item;
            break;
        }
    }

    [self ktp_syncBadges];
}

- (void)tabBar:(UITabBar *)tabBar didSelectItem:(UITabBarItem *)item {
    KTPTabBarHandle *h = self.handle;
    if (h.tabItems.count != 5) return;
    UIControl *button = ktp_controlIn(h.tabItems[item.tag]);
    if (button.isSelected &&
        ((item.tag == 0 && [KTPSettings shared].blockNewsTab) ||
         (item.tag == 2 && [KTPSettings shared].blockShortformTab) ||
         (item.tag == 4 && [KTPSettings shared].blockMoreSubTabs))) {
        ktp_scrollVisibleListToTop(self.window, self.window);
        return;
    }
    [button sendActionsForControlEvents:UIControlEventTouchDown];
    [button sendActionsForControlEvents:UIControlEventTouchUpInside];
    dispatch_async(dispatch_get_main_queue(), ^{ [self ktp_sync]; });
}

@end

// Follow tab changes the app makes on its own.
static void ktp_watchSelection(Class cls) {
    static NSMutableSet<NSString *> *done = nil;
    if (!done) done = [NSMutableSet set];
    NSString *name = NSStringFromClass(cls);
    if ([done containsObject:name]) return;
    [done addObject:name];

    SEL sel = @selector(setSelected:);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    IMP orig = method_getImplementation(m);
    id block = ^(UIControl *control, BOOL selected) {
        ((void (*)(id, SEL, BOOL))orig)(control, sel, selected);
        for (UIView *v = control.superview; v; v = v.superview) {
            KTPNativeTabBar *bar = objc_getAssociatedObject(v, kKTPNativeBarKey);
            if (bar) { [bar ktp_sync]; break; }
        }
    };
    IMP imp = imp_implementationWithBlock(block);
    if (!class_addMethod(cls, sel, imp, method_getTypeEncoding(m))) {
        method_setImplementation(m, imp);
    }
}

static UIView *ktp_nativeBarHostForBarView(UIView *barView) {
    UIWindow *window = barView.window;
    if (!window) return barView.superview;
    CGFloat hwBottom = window.safeAreaInsets.bottom;
    UIView *cur = barView.superview;
    while (cur && cur != window) {
        if (cur.safeAreaInsets.bottom <= hwBottom + 1.0) {
            return cur;
        }
        cur = cur.superview;
    }
    return window;
}

// Returns NO when the system bar cannot be used; the caller then draws its own.
static BOOL ktp_hasPushedNavInController(UIViewController *vc) {
    if (!vc || vc.presentingViewController != nil) return NO;
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UINavigationController *nav = (UINavigationController *)vc;
        if (nav.viewControllers.count > 1) return YES;
        return ktp_hasPushedNavInController(nav.topViewController);
    }
    if ([vc isKindOfClass:[UITabBarController class]]) {
        return ktp_hasPushedNavInController(((UITabBarController *)vc).selectedViewController);
    }
    for (UIViewController *child in vc.childViewControllers) {
        if (ktp_hasPushedNavInController(child)) return YES;
    }
    return NO;
}

static BOOL ktp_isTabNavPushedInWindow(UIWindow *window) {
    return ktp_hasPushedNavInController(window.rootViewController);
}

// Puts the bar at the bottom of host, adding it there first if needed.
static void ktp_placeNativeBar(UIView *bar, UIView *host) {
    if (bar.superview != host) [host addSubview:bar];
    CGFloat safeBottom = host.window.safeAreaInsets.bottom;
    CGFloat naturalH = [bar sizeThatFits:CGSizeMake(host.bounds.size.width, 0.0)].height;
    CGFloat barTotalH = MAX(naturalH, 62.0 + safeBottom);
    CGRect frame = CGRectMake(0.0, host.bounds.size.height - barTotalH, host.bounds.size.width, barTotalH);
    if (!CGRectEqualToRect(bar.frame, frame)) bar.frame = frame;
}

static BOOL ktp_applyNativeBar(KTPTabBarHandle *handle) {
    UIView *barView = handle.barView;
    UIView *container = handle.itemsContainer;
    UIWindow *window = barView.window;
    if (!window || !NSClassFromString(@"UIGlassEffect")) return NO;
    if ([barView isKindOfClass:[UITabBar class]] || !container || container == barView) return NO;
    if (handle.tabItems.count != 5) return NO;
    for (UIView *item in handle.tabItems) {
        if (!ktp_controlIn(item)) return NO;
    }

    UIView *hostView = ktp_nativeBarHostForBarView(barView);
    if (!hostView) return NO;

    KTPNativeTabBar *bar = objc_getAssociatedObject(barView, kKTPNativeBarKey);
    if (!bar) {
        bar = [[KTPNativeTabBar alloc] initWithFrame:CGRectZero];
        bar.delegate = bar;
        if (@available(iOS 13.0, *)) bar.tintColor = [UIColor labelColor];
        UILongPressGestureRecognizer *lp =
            [[UILongPressGestureRecognizer alloc] initWithTarget:bar action:@selector(ktp_handleHomeLongPress:)];
        lp.minimumPressDuration = 0.60;
        lp.cancelsTouchesInView = NO;
        lp.delaysTouchesBegan = NO;
        lp.delaysTouchesEnded = NO;
        lp.delegate = [KTPHomeLongPressDelegate shared];
        [bar addGestureRecognizer:lp];
        objc_setAssociatedObject(barView, kKTPNativeBarKey, bar, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        for (UIView *item in handle.tabItems) ktp_watchSelection([ktp_controlIn(item) class]);
    }
    bar.handle = handle;
    // During a pop the bar sits in the window; leave it there until it is over.
    if (!gKTPPoppingToRoot) ktp_placeNativeBar(bar, hostView);

    BOOL shouldHide = gKTPPoppingToRoot
        ? NO
        : (barView.hidden || !barView.window || ktp_isTabNavPushedInWindow(window));

    if (!gKTPPoppingToRoot) {
        bar.alpha = shouldHide ? 0.0 : barView.alpha;
        bar.hidden = shouldHide;
    }
    if (!shouldHide && !gKTPPoppingToRoot && hostView.subviews.lastObject != bar) {
        [hostView bringSubviewToFront:bar];
    }

    ktp_clearBarBackground(barView, nil, container, handle.tabItems);
    ktp_saveViewOrigPropsIfNeeded(container);
    container.alpha = 0.0; // the app's icons stay alive underneath, just invisible
    [bar ktp_sync];
    return YES;
}

static void ktp_applyGlassToHandle(KTPTabBarHandle *handle) {
    UIView *barView = handle.barView;
    if (!barView || !barView.window || CGRectIsEmpty(barView.bounds)) return;

    ktp_saveOrigStateIfNeeded(barView);

    if (![KTPSettings shared].glassTabBarEnabled) {
        UIView *nativeBar = objc_getAssociatedObject(barView, kKTPNativeBarKey);
        if (nativeBar) {
            [nativeBar removeFromSuperview];
            objc_setAssociatedObject(barView, kKTPNativeBarKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        ktp_restoreOrigState(barView, handle.itemsContainer, handle.tabItems);
        return;
    }

    if (ktp_applyNativeBar(handle)) return;

    if (handle.itemsContainer) {
        handle.itemsContainer.alpha = 1.0;
    }

    UIView *shadowContainer = objc_getAssociatedObject(barView, kKTPBarShadowViewKey);
    UIVisualEffectView *glassView = objc_getAssociatedObject(barView, kKTPBarGlassViewKey);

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
        [barView insertSubview:shadowContainer atIndex:0];

        objc_setAssociatedObject(barView, kKTPBarShadowViewKey, shadowContainer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(barView, kKTPBarGlassViewKey, glassView, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    shadowContainer.hidden = NO;
    ktp_clearBarBackground(barView, shadowContainer, handle.itemsContainer, handle.tabItems);

    CGRect itemsUnion = CGRectNull;
    for (UIView *item in handle.tabItems) {
        if (!item || item.hidden || item.alpha < 0.05) continue;
        CGRect r = [item convertRect:item.bounds toView:barView];
        if (CGRectIsEmpty(r)) continue;
        itemsUnion = CGRectIsNull(itemsUnion) ? r : CGRectUnion(itemsUnion, r);
    }

    CGFloat barW = barView.bounds.size.width;
    CGFloat barH = barView.bounds.size.height;
    CGFloat bottomInset = 0.0;
    if (@available(iOS 11.0, *)) {
        bottomInset = barView.safeAreaInsets.bottom;
    }

    CGFloat margin = [KTPSettings shared].glassMargin;
    CGFloat desiredH = [KTPSettings shared].glassHeight;

    CGFloat x = margin;
    CGFloat w = MAX(0.0, barW - margin * 2.0);
    CGFloat maxAllowedH = MAX(48.0, barH - 4.0);
    CGFloat minItemH = !CGRectIsNull(itemsUnion) ? (itemsUnion.size.height + 6.0) : 54.0;
    CGFloat h = MIN(MAX(desiredH, minItemH), maxAllowedH);
    CGFloat centerY = !CGRectIsNull(itemsUnion)
        ? CGRectGetMidY(itemsUnion)
        : (MAX(barH - bottomInset, 49.0) * 0.5);
    CGFloat y = MAX(0.0, MIN(centerY - h * 0.5, barH - h));
    CGRect pillFrame = CGRectMake(x, y, w, h);

    CGFloat radius = pillFrame.size.height * 0.5;
    shadowContainer.frame = pillFrame;
    glassView.frame = shadowContainer.bounds;
    glassView.layer.cornerRadius = radius;

    BOOL isDark = ktp_isDarkStyle(barView);
    shadowContainer.layer.shadowColor = [UIColor blackColor].CGColor;
    shadowContainer.layer.shadowOpacity = isDark ? 0.35f : 0.14f;
    shadowContainer.layer.shadowPath =
        [UIBezierPath bezierPathWithRoundedRect:shadowContainer.bounds cornerRadius:radius].CGPath;

    BOOL hasNativeGlass = (NSClassFromString(@"UIGlassEffect") != nil);
    if (hasNativeGlass) {
        glassView.layer.borderWidth = 0.0;
        glassView.backgroundColor = [UIColor clearColor];
    } else {
        glassView.layer.borderWidth = 0.75;
        glassView.layer.borderColor = isDark
            ? [UIColor colorWithWhite:1.0 alpha:0.22].CGColor
            : [UIColor colorWithWhite:1.0 alpha:0.60].CGColor;
        glassView.backgroundColor = isDark
            ? [UIColor colorWithWhite:0.12 alpha:0.25]
            : [UIColor colorWithWhite:1.0 alpha:0.28];
    }

    [barView sendSubviewToBack:shadowContainer];
}

static void ktp_applyAllToHandle(KTPTabBarHandle *handle) {
    if (!handle || !handle.barView || gKTPInLayoutApply) return;
    gKTPInLayoutApply = YES;
    ktp_applyTabVisibilityToHandle(handle);
    ktp_applyGlassToHandle(handle);
    gKTPInLayoutApply = NO;
}

static void ktp_swizzleBarLayoutSubviewsIfCustom(Class cls) {
    if (!cls) return;
    if (cls == [UIView class] || cls == [UIStackView class] || cls == [UITabBar class]) return;

    NSString *clsName = NSStringFromClass(cls);
    if (!gKTPSwizzledBarClasses) {
        gKTPSwizzledBarClasses = [NSMutableSet set];
    }
    if ([gKTPSwizzledBarClasses containsObject:clsName]) return;
    [gKTPSwizzledBarClasses addObject:clsName];

    SEL sel = @selector(layoutSubviews);
    Method origMethod = class_getInstanceMethod(cls, sel);
    if (origMethod) {
        IMP origIMP = method_getImplementation(origMethod);
        const char *types = method_getTypeEncoding(origMethod);
        id block = ^(UIView *selfView) {
            ((void (*)(id, SEL))origIMP)(selfView, sel);
            KTPTabBarHandle *h = objc_getAssociatedObject(selfView, kKTPBarHandleKey);
            if (h) {
                ktp_applyAllToHandle(h);
            }
        };
        IMP newIMP = imp_implementationWithBlock(block);
        if (!class_addMethod(cls, sel, newIMP, types)) {
            method_setImplementation(origMethod, newIMP);
        }
    }

    SEL hideSel = @selector(setHidden:);
    Method hideMethod = class_getInstanceMethod(cls, hideSel);
    if (hideMethod) {
        IMP origHideIMP = method_getImplementation(hideMethod);
        const char *hideTypes = method_getTypeEncoding(hideMethod);
        id hideBlock = ^(UIView *selfView, BOOL hidden) {
            ((void (*)(id, SEL, BOOL))origHideIMP)(selfView, hideSel, hidden);
            KTPTabBarHandle *h = objc_getAssociatedObject(selfView, kKTPBarHandleKey);
            if (h) {
                ktp_applyAllToHandle(h);
            }
        };
        IMP newHideIMP = imp_implementationWithBlock(hideBlock);
        if (!class_addMethod(cls, hideSel, newHideIMP, hideTypes)) {
            method_setImplementation(hideMethod, newHideIMP);
        }
    }

    SEL alphaSel = @selector(setAlpha:);
    Method alphaMethod = class_getInstanceMethod(cls, alphaSel);
    if (alphaMethod) {
        IMP origAlphaIMP = method_getImplementation(alphaMethod);
        const char *alphaTypes = method_getTypeEncoding(alphaMethod);
        id alphaBlock = ^(UIView *selfView, CGFloat alpha) {
            ((void (*)(id, SEL, CGFloat))origAlphaIMP)(selfView, alphaSel, alpha);
            KTPTabBarHandle *h = objc_getAssociatedObject(selfView, kKTPBarHandleKey);
            if (h) {
                ktp_applyAllToHandle(h);
            }
        };
        IMP newAlphaIMP = imp_implementationWithBlock(alphaBlock);
        if (!class_addMethod(cls, alphaSel, newAlphaIMP, alphaTypes)) {
            method_setImplementation(alphaMethod, newAlphaIMP);
        }
    }

    SEL frameSel = @selector(setFrame:);
    Method frameMethod = class_getInstanceMethod(cls, frameSel);
    if (frameMethod) {
        IMP origFrameIMP = method_getImplementation(frameMethod);
        const char *frameTypes = method_getTypeEncoding(frameMethod);
        id frameBlock = ^(UIView *selfView, CGRect frame) {
            ((void (*)(id, SEL, CGRect))origFrameIMP)(selfView, frameSel, frame);
            KTPTabBarHandle *h = objc_getAssociatedObject(selfView, kKTPBarHandleKey);
            if (h) {
                ktp_applyAllToHandle(h);
            }
        };
        IMP newFrameIMP = imp_implementationWithBlock(frameBlock);
        if (!class_addMethod(cls, frameSel, newFrameIMP, frameTypes)) {
            method_setImplementation(frameMethod, newFrameIMP);
        }
    }

    SEL centerSel = @selector(setCenter:);
    Method centerMethod = class_getInstanceMethod(cls, centerSel);
    if (centerMethod) {
        IMP origCenterIMP = method_getImplementation(centerMethod);
        const char *centerTypes = method_getTypeEncoding(centerMethod);
        id centerBlock = ^(UIView *selfView, CGPoint center) {
            ((void (*)(id, SEL, CGPoint))origCenterIMP)(selfView, centerSel, center);
            KTPTabBarHandle *h = objc_getAssociatedObject(selfView, kKTPBarHandleKey);
            if (h) {
                ktp_applyAllToHandle(h);
            }
        };
        IMP newCenterIMP = imp_implementationWithBlock(centerBlock);
        if (!class_addMethod(cls, centerSel, newCenterIMP, centerTypes)) {
            method_setImplementation(centerMethod, newCenterIMP);
        }
    }

    SEL xformSel = @selector(setTransform:);
    Method xformMethod = class_getInstanceMethod(cls, xformSel);
    if (xformMethod) {
        IMP origXformIMP = method_getImplementation(xformMethod);
        const char *xformTypes = method_getTypeEncoding(xformMethod);
        id xformBlock = ^(UIView *selfView, CGAffineTransform transform) {
            ((void (*)(id, SEL, CGAffineTransform))origXformIMP)(selfView, xformSel, transform);
            KTPTabBarHandle *h = objc_getAssociatedObject(selfView, kKTPBarHandleKey);
            if (h) {
                ktp_applyAllToHandle(h);
            }
        };
        IMP newXformIMP = imp_implementationWithBlock(xformBlock);
        if (!class_addMethod(cls, xformSel, newXformIMP, xformTypes)) {
            method_setImplementation(xformMethod, newXformIMP);
        }
    }
}

static void ktp_registerBarHandle(KTPTabBarHandle *handle) {
    if (!handle || !handle.barView) return;
    if (!gKTPActiveBarViews) {
        gKTPActiveBarViews = [NSHashTable weakObjectsHashTable];
    }
    [gKTPActiveBarViews addObject:handle.barView];
    objc_setAssociatedObject(handle.barView, kKTPBarHandleKey, handle, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    if (handle.tabItems.count > 0) {
        gKTPLastDetectedSummary = [NSString stringWithFormat:@"%@ (%lu개)",
                                   NSStringFromClass([handle.barView class]),
                                   (unsigned long)handle.tabItems.count];
    } else {
        gKTPLastDetectedSummary = [NSString stringWithFormat:@"%@", NSStringFromClass([handle.barView class])];
    }

    if (!objc_getAssociatedObject(handle.barView, kKTPBarLongPressKey)) {
        UILongPressGestureRecognizer *lp =
            [[UILongPressGestureRecognizer alloc] initWithTarget:handle.barView action:@selector(ktp_handleHomeLongPress:)];
        lp.minimumPressDuration = 0.60;
        lp.cancelsTouchesInView = NO;
        lp.delaysTouchesBegan = NO;
        lp.delaysTouchesEnded = NO;
        lp.delegate = [KTPHomeLongPressDelegate shared];
        [handle.barView addGestureRecognizer:lp];
        objc_setAssociatedObject(handle.barView, kKTPBarLongPressKey, lp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    ktp_swizzleBarLayoutSubviewsIfCustom([handle.barView class]);
}

@implementation UIView (KaTalkPlusBarLongPress)

- (void)ktp_handleHomeLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    if (!self.window || CGRectIsEmpty(self.bounds)) return;
    CGPoint pt = [gr locationInView:self];
    if (pt.x > self.bounds.size.width * 0.24) return;
    ktp_presentSettingsFromWindow(self.window);
}

@end

static NSArray<UIView *> *ktp_sortedLeftToRight(NSArray<UIView *> *views, UIView *coordView) {
    return [views sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat xa = CGRectGetMinX([a convertRect:a.bounds toView:coordView]);
        CGFloat xb = CGRectGetMinX([b convertRect:b.bounds toView:coordView]);
        if (xa < xb) return NSOrderedAscending;
        if (xa > xb) return NSOrderedDescending;
        return NSOrderedSame;
    }];
}

static BOOL ktp_looksLikeFiveTabRow(NSArray<UIView *> *children, UIView *window) {
    if (children.count != 5) return NO;
    CGFloat winW = window.bounds.size.width;
    if (winW <= 0) return NO;

    CGFloat firstMidY = 0.0;
    for (NSUInteger i = 0; i < 5; i++) {
        UIView *c = children[i];
        if (c.alpha < 0.05) return NO;
        CGRect r = [c convertRect:c.bounds toView:window];
        if (r.size.width < winW * 0.10 || r.size.width > winW * 0.30) return NO;
        if (r.size.height < 32.0) return NO;
        if (i == 0) {
            firstMidY = CGRectGetMidY(r);
        } else if (fabs(CGRectGetMidY(r) - firstMidY) > 16.0) {
            return NO;
        }
    }
    return YES;
}

static UIView *ktp_findOuterBarView(UIView *container, UIView *window, CGFloat bottomSafe) {
    CGFloat winW = window.bounds.size.width;
    CGFloat maxH = bottomSafe + 96.0;
    UIView *cur = container;
    while (cur.superview && cur.superview != window) {
        UIView *parent = cur.superview;
        CGRect pr = [parent convertRect:parent.bounds toView:window];
        if (pr.size.width >= winW * 0.85 && pr.size.height <= maxH && pr.size.height >= 40.0) {
            cur = parent;
        } else {
            break;
        }
    }
    return cur;
}

static KTPTabBarHandle *ktp_handleForUITabBar(UITabBar *tb) {
    KTPTabBarHandle *existing = objc_getAssociatedObject(tb, kKTPBarHandleKey);
    if (existing && existing.tabItems.count == 5) {
        return existing;
    }

    NSMutableArray<UIView *> *controls = [NSMutableArray array];
    for (UIView *sub in tb.subviews) {
        if ([sub isKindOfClass:[UIControl class]]) {
            [controls addObject:sub];
        }
    }

    KTPTabBarHandle *handle = [[KTPTabBarHandle alloc] init];
    handle.barView = tb;
    handle.itemsContainer = tb;
    handle.tabItems = (controls.count == 5) ? ktp_sortedLeftToRight(controls, tb) : controls;
    return handle;
}

static void ktp_scanCustomTabBarInView(UIView *view, UIView *window, CGFloat bottomSafe, NSMutableArray<KTPTabBarHandle *> *outHandles) {
    if (!view || view.hidden || view.alpha < 0.05) return;

    if ([view isKindOfClass:[KTPNativeTabBar class]]) return;

    if ([view isKindOfClass:[UITabBar class]]) {
        [outHandles addObject:ktp_handleForUITabBar((UITabBar *)view)];
        return;
    }

    CGFloat winW = window.bounds.size.width;
    CGFloat winH = window.bounds.size.height;
    CGRect r = [view convertRect:view.bounds toView:window];

    BOOL inBottomZone = (r.size.width >= winW * 0.85 &&
                         r.size.height >= 40.0 &&
                         r.size.height <= bottomSafe + 96.0 &&
                         CGRectGetMaxY(r) >= winH - bottomSafe - 16.0);

    if (inBottomZone) {
        if ([view isKindOfClass:[UIStackView class]]) {
            UIStackView *sv = (UIStackView *)view;
            if (sv.axis == UILayoutConstraintAxisHorizontal &&
                sv.arrangedSubviews.count == 5 &&
                ktp_looksLikeFiveTabRow(sv.arrangedSubviews, window)) {
                KTPTabBarHandle *h = [[KTPTabBarHandle alloc] init];
                h.itemsContainer = sv;
                h.barView = ktp_findOuterBarView(sv, window, bottomSafe);
                h.tabItems = ktp_sortedLeftToRight(sv.arrangedSubviews, window);
                [outHandles addObject:h];
                return;
            }
        } else {
            NSMutableArray<UIView *> *candidates = [NSMutableArray array];
            for (UIView *sub in view.subviews) {
                UIView *shadow = objc_getAssociatedObject(view, kKTPBarShadowViewKey);
                if (sub == shadow) continue;
                CGRect sr = [sub convertRect:sub.bounds toView:window];
                if (sr.size.width >= winW * 0.10 && sr.size.width <= winW * 0.30 && sr.size.height >= 32.0) {
                    [candidates addObject:sub];
                }
            }
            if (candidates.count == 5 && ktp_looksLikeFiveTabRow(candidates, window)) {
                KTPTabBarHandle *h = [[KTPTabBarHandle alloc] init];
                h.itemsContainer = view;
                h.barView = ktp_findOuterBarView(view, window, bottomSafe);
                h.tabItems = ktp_sortedLeftToRight(candidates, window);
                [outHandles addObject:h];
                return;
            }
        }
    }

    for (UIView *sub in view.subviews) {
        ktp_scanCustomTabBarInView(sub, window, bottomSafe, outHandles);
    }
}

static void ktp_discoverTabBarsInWindow(UIWindow *window) {
    if (!window || window.hidden || CGRectIsEmpty(window.bounds)) return;
    CGFloat bottomSafe = 0.0;
    if (@available(iOS 11.0, *)) {
        bottomSafe = window.safeAreaInsets.bottom;
    }

    NSMutableArray<KTPTabBarHandle *> *found = [NSMutableArray array];
    ktp_scanCustomTabBarInView(window, window, bottomSafe, found);

    for (KTPTabBarHandle *h in found) {
        ktp_registerBarHandle(h);
        ktp_applyAllToHandle(h);
    }
}

static void ktp_discoverAllTabBars(void) {
    for (UIWindow *win in ktp_allWindows()) {
        ktp_discoverTabBarsInWindow(win);
    }
}

@implementation UITabBar (KaTalkPlus)

- (void)ktp_layoutSubviews {
    [self ktp_layoutSubviews];
    if ([self isKindOfClass:[KTPNativeTabBar class]]) return;
    KTPTabBarHandle *h = ktp_handleForUITabBar(self);
    ktp_registerBarHandle(h);
    ktp_applyAllToHandle(h);
}

- (void)ktp_didMoveToWindow {
    [self ktp_didMoveToWindow];
    if (self.window && ![self isKindOfClass:[KTPNativeTabBar class]]) {
        KTPTabBarHandle *h = ktp_handleForUITabBar(self);
        ktp_registerBarHandle(h);
        ktp_applyAllToHandle(h);
    }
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
        ktp_discoverAllTabBars();
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        ktp_discoverAllTabBars();
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        ktp_discoverAllTabBars();
    });
}

- (void)handleSettingsChanged:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        ktp_discoverAllTabBars();
        if (gKTPActiveBarViews) {
            for (UIView *bv in gKTPActiveBarViews.allObjects) {
                KTPTabBarHandle *h = objc_getAssociatedObject(bv, kKTPBarHandleKey);
                if (h) {
                    ktp_applyAllToHandle(h);
                    [bv setNeedsLayout];
                }
            }
        }
        [self ensureSelectedTabIsVisible];
    });
}

- (void)ensureSelectedTabIsVisible {
    KTPSettings *s = [KTPSettings shared];
    for (UIWindow *win in ktp_allWindows()) {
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
            UIWindow *win = (UIWindow *)note.object;
            [self attachToWindow:win];
            ktp_discoverTabBarsInWindow(win);
        } else {
            [self attachToAllWindows];
            ktp_discoverAllTabBars();
        }
    });
}

- (void)attachToAllWindows {
    for (UIWindow *window in ktp_allWindows()) {
        [self attachToWindow:window];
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

    UILongPressGestureRecognizer *threeFinger =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleThreeFingerLongPress:)];
    threeFinger.numberOfTouchesRequired = 3;
    threeFinger.minimumPressDuration = 0.40;
    threeFinger.cancelsTouchesInView = NO;
    threeFinger.delaysTouchesBegan = NO;
    threeFinger.delaysTouchesEnded = NO;
    threeFinger.delegate = self;
    [window addGestureRecognizer:threeFinger];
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
        if ([cur isKindOfClass:[UITabBar class]]) return YES;
        if (gKTPActiveBarViews && [gKTPActiveBarViews containsObject:cur]) return YES;
        NSString *clsName = NSStringFromClass([cur class]);
        if (clsName && [clsName rangeOfString:@"TabBar" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            return YES;
        }
        cur = cur.superview;
    }
    return NO;
}

- (BOOL)hasVisibleTabBarAtPoint:(CGPoint)pt inWindow:(UIWindow *)window {
    if (!gKTPActiveBarViews) return NO;
    for (UIView *bv in gKTPActiveBarViews.allObjects) {
        if (!bv || bv.window != window || bv.hidden || bv.alpha < 0.05) continue;
        CGRect rect = [bv convertRect:bv.bounds toView:window];
        if (CGRectContainsPoint(CGRectInset(rect, -8.0, -8.0), pt)) {
            return YES;
        }
    }
    return NO;
}

- (void)handleThreeFingerLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    if (![gr.view isKindOfClass:[UIWindow class]]) return;
    ktp_discoverTabBarsInWindow((UIWindow *)gr.view);
    ktp_presentSettingsFromWindow((UIWindow *)gr.view);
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
    CGFloat tabZoneTop = window.bounds.size.height - (bottomSafe + 68.0);
    if (pt.y >= tabZoneTop && pt.x <= window.bounds.size.width * 0.24) {
        if ([self isInsideAnyTabBar:hitView] || [self hasVisibleTabBarAtPoint:pt inWindow:window]) {
            ktp_discoverTabBarsInWindow(window);
            ktp_presentSettingsFromWindow(window);
            return;
        }
    }

    KTPSettings *s = [KTPSettings shared];
    if (!s.oneFingerEnabled) return;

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
    if (!s.twoFingerEnabled) return;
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
    BOOL isError = (error != nil);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (@available(iOS 10.0, *)) {
            UINotificationFeedbackGenerator *gen = [[UINotificationFeedbackGenerator alloc] init];
            [gen notificationOccurred:isError ? UINotificationFeedbackTypeError : UINotificationFeedbackTypeSuccess];
        }
        [self showToast:msg isError:isError inWindow:window];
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
    BOOL isError = (error != nil);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (@available(iOS 10.0, *)) {
            UINotificationFeedbackGenerator *gen = [[UINotificationFeedbackGenerator alloc] init];
            [gen notificationOccurred:isError ? UINotificationFeedbackTypeError : UINotificationFeedbackTypeSuccess];
        }
        [self showToast:msg isError:isError inWindow:window];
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

#pragma mark - Navigation Transition Sync

static void ktp_setNativeBarsHiddenForWindow(UIWindow *window, BOOL hidden, BOOL animated) {
    if (!window || !gKTPActiveBarViews) return;
    for (UIView *bv in gKTPActiveBarViews.allObjects) {
        if (!bv || bv.window != window) continue;
        KTPNativeTabBar *bar = objc_getAssociatedObject(bv, kKTPNativeBarKey);
        if (!bar) continue;
        if (!hidden) {
            bar.hidden = NO;
        }
        void (^apply)(void) = ^{
            bar.alpha = hidden ? 0.0 : 1.0;
        };
        void (^done)(BOOL) = ^(BOOL finished) {
            if (hidden && bar.alpha <= 0.01) {
                bar.hidden = YES;
            }
        };
        if (animated) {
            NSTimeInterval dur = hidden ? 0.12 : 0.18;
            [UIView animateWithDuration:dur animations:apply completion:done];
        } else {
            apply();
            done(YES);
        }
    }
}

// While the pop animation runs, the page that normally holds the bar has a
// different bottom safe area, which squashes the system tab bar. So the bar
// moves to the window for the animation and fades in alongside it, then goes
// back to its usual place.
static void ktp_beginPopToRootTransition(UINavigationController *nav, BOOL animated) {
    UIWindow *win = nav.view.window;
    if (!win) return;
    gKTPPoppingToRoot = YES;

    NSMutableArray<UIView *> *barViews = [NSMutableArray array];
    NSMutableArray<KTPNativeTabBar *> *bars = [NSMutableArray array];
    for (UIView *bv in gKTPActiveBarViews.allObjects) {
        if (bv.window != win) continue;
        KTPNativeTabBar *bar = objc_getAssociatedObject(bv, kKTPNativeBarKey);
        if (!bar) continue;
        [UIView performWithoutAnimation:^{
            bar.alpha = 0.0;
            bar.hidden = NO;
            ktp_placeNativeBar(bar, win);
            [bar layoutIfNeeded];
        }];
        [barViews addObject:bv];
        [bars addObject:bar];
    }

    void (^fadeIn)(void) = ^{
        for (KTPNativeTabBar *bar in bars) bar.alpha = 1.0;
    };
    void (^settle)(BOOL) = ^(BOOL cancelled) {
        // A chat may have been opened again in the meantime.
        if (!cancelled && nav.viewControllers.count > 1) return;
        gKTPPoppingToRoot = NO;
        for (NSUInteger i = 0; i < bars.count; i++) {
            KTPNativeTabBar *bar = bars[i];
            UIView *host = ktp_nativeBarHostForBarView(barViews[i]);
            [UIView performWithoutAnimation:^{
                if (host) ktp_placeNativeBar(bar, host);
                [bar layoutIfNeeded];
            }];
            // A cancelled swipe back leaves the chat on screen.
            bar.alpha = cancelled ? 0.0 : 1.0;
            bar.hidden = cancelled;
        }
    };

    id<UIViewControllerTransitionCoordinator> tc = nav.transitionCoordinator;
    if (tc) {
        // The window is outside the transition's container, so name it here.
        [tc animateAlongsideTransitionInView:win
                                   animation:^(id<UIViewControllerTransitionCoordinatorContext> ctx) { fadeIn(); }
                                  completion:^(id<UIViewControllerTransitionCoordinatorContext> ctx) {
            BOOL cancelled = ctx.isCancelled;
            dispatch_async(dispatch_get_main_queue(), ^{ settle(cancelled); });
        }];
    } else {
        [UIView animateWithDuration:animated ? 0.20 : 0.0 animations:fadeIn
                         completion:^(BOOL finished) { settle(NO); }];
    }
}

@implementation UINavigationController (KaTalkPlusTransitions)

- (void)ktp_pushViewController:(UIViewController *)viewController animated:(BOOL)animated {
    if (self.presentingViewController == nil && self.viewControllers.count >= 1) {
        gKTPPoppingToRoot = NO;
        ktp_setNativeBarsHiddenForWindow(self.view.window, YES, animated);
    }
    [self ktp_pushViewController:viewController animated:animated];
}

- (UIViewController *)ktp_popViewControllerAnimated:(BOOL)animated {
    BOOL returningToRoot = (self.presentingViewController == nil && self.viewControllers.count <= 2);
    UIViewController *popped = [self ktp_popViewControllerAnimated:animated];
    if (returningToRoot && popped) {
        ktp_beginPopToRootTransition(self, animated);
    }
    return popped;
}

- (NSArray<UIViewController *> *)ktp_popToRootViewControllerAnimated:(BOOL)animated {
    BOOL returningToRoot = (self.presentingViewController == nil && self.viewControllers.count > 1);
    NSArray<UIViewController *> *popped = [self ktp_popToRootViewControllerAnimated:animated];
    if (returningToRoot && popped.count > 0) {
        ktp_beginPopToRootTransition(self, animated);
    }
    return popped;
}

- (NSArray<UIViewController *> *)ktp_popToViewController:(UIViewController *)viewController animated:(BOOL)animated {
    BOOL returningToRoot = (self.presentingViewController == nil &&
                            self.viewControllers.count > 1 &&
                            viewController == self.viewControllers.firstObject);
    NSArray<UIViewController *> *popped = [self ktp_popToViewController:viewController animated:animated];
    if (returningToRoot && popped.count > 0) {
        ktp_beginPopToRootTransition(self, animated);
    }
    return popped;
}

@end

#pragma mark - Deleted Message & Media Styling (called by KeepDeleted.c)

static const void *kKTPDimmedMediaViewKey = &kKTPDimmedMediaViewKey;
static const NSInteger kKTPDeletedBadgeTag = 90412;
static NSMutableSet<NSString *> *gKTPDeletedMediaTimeStrings = nil;

void ktp_registerDeletedMediaTime(long long sentAt) {
    if (sentAt <= 0) return;
    double ts = (sentAt > 100000000000LL) ? ((double)sentAt / 1000.0) : (double)sentAt;
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:ts];

    dispatch_async(dispatch_get_main_queue(), ^{
        if (!gKTPDeletedMediaTimeStrings) {
            gKTPDeletedMediaTimeStrings = [NSMutableSet set];
        }
        static NSDateFormatter *dfAMPM = nil;
        static NSDateFormatter *df24Padded = nil;
        static NSDateFormatter *df24Short = nil;
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            NSLocale *koLocale = [NSLocale localeWithLocaleIdentifier:@"ko_KR"];
            NSTimeZone *localTZ = [NSTimeZone localTimeZone];
            dfAMPM = [[NSDateFormatter alloc] init];
            dfAMPM.locale = koLocale;
            dfAMPM.timeZone = localTZ;
            dfAMPM.dateFormat = @"a h:mm";

            df24Padded = [[NSDateFormatter alloc] init];
            df24Padded.locale = koLocale;
            df24Padded.timeZone = localTZ;
            df24Padded.dateFormat = @"HH:mm";

            df24Short = [[NSDateFormatter alloc] init];
            df24Short.locale = koLocale;
            df24Short.timeZone = localTZ;
            df24Short.dateFormat = @"H:mm";
        });

        NSString *s1 = [dfAMPM stringFromDate:date];
        if (s1.length > 0) [gKTPDeletedMediaTimeStrings addObject:s1];

        NSString *s2 = [df24Padded stringFromDate:date];
        if (s2.length > 0) [gKTPDeletedMediaTimeStrings addObject:s2];

        NSString *s3 = [df24Short stringFromDate:date];
        if (s3.length > 0) [gKTPDeletedMediaTimeStrings addObject:s3];
    });
}

static BOOL ktp_styledLabelHasDeletedPrefix(UIView *view, int depth) {
    if (!view || depth >= 8) return NO;
    const char *clsName = object_getClassName(view);
    BOOL isStyled = (clsName && strcasestr(clsName, "StyledLabel") != NULL);
    if (isStyled || [view isKindOfClass:[UILabel class]]) {
        NSString *acc = view.accessibilityLabel;
        if (acc && [acc hasPrefix:@"\u200B[삭제됨]"]) return YES;
        if ([view isKindOfClass:[UILabel class]]) {
            NSString *txt = ((UILabel *)view).text;
            if (txt && [txt hasPrefix:@"\u200B[삭제됨]"]) return YES;
        }
    }
    for (UIView *sub in view.subviews) {
        if (ktp_styledLabelHasDeletedPrefix(sub, depth + 1)) return YES;
    }
    return NO;
}

static BOOL ktp_viewTreeHasDeletedMediaSignal(UIView *view, int depth) {
    if (!view || depth >= 10) return NO;

    NSString *acc = view.accessibilityLabel;
    if (acc.length > 0) {
        if ([acc rangeOfString:@"\u200B[삭제됨]"].location != NSNotFound) return YES;
        if (gKTPDeletedMediaTimeStrings.count > 0) {
            NSString *trimmed = [acc stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (trimmed.length > 0 && [gKTPDeletedMediaTimeStrings containsObject:trimmed]) {
                return YES;
            }
        }
    }

    if ([view isKindOfClass:[UILabel class]]) {
        NSString *txt = ((UILabel *)view).text;
        if (txt.length > 0) {
            if ([txt rangeOfString:@"\u200B[삭제됨]"].location != NSNotFound) return YES;
            if (gKTPDeletedMediaTimeStrings.count > 0) {
                NSString *trimmed = [txt stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (trimmed.length > 0 && [gKTPDeletedMediaTimeStrings containsObject:trimmed]) {
                    return YES;
                }
            }
        }
    }

    for (UIView *sub in view.subviews) {
        if (sub.tag == kKTPDeletedBadgeTag) continue;
        if (ktp_viewTreeHasDeletedMediaSignal(sub, depth + 1)) return YES;
    }
    return NO;
}

static void ktp_findLargestMediaImageView(UIView *root,
                                          UIView *coordView,
                                          UIImageView **outView,
                                          CGFloat *outArea,
                                          int depth) {
    if (!root || root.hidden || depth >= 10) return;
    if ([root isKindOfClass:[UIImageView class]]) {
        UIImageView *iv = (UIImageView *)root;
        CGRect r = [iv convertRect:iv.bounds toView:coordView];
        if (r.size.width >= 70.0 && r.size.height >= 70.0) {
            CGFloat area = r.size.width * r.size.height;
            if (area > *outArea) {
                *outArea = area;
                *outView = iv;
            }
        }
    }
    for (UIView *sub in root.subviews) {
        if (sub.tag == kKTPDeletedBadgeTag) continue;
        ktp_findLargestMediaImageView(sub, coordView, outView, outArea, depth + 1);
    }
}

void ktp_styleDeletedChatTable(UITableView *table) {
    if (!table || ![table isKindOfClass:[UITableView class]]) return;

    NSArray<UITableViewCell *> *cells = table.visibleCells;
    for (UITableViewCell *cell in cells) {
        UIView *content = cell.contentView;
        if (!content) continue;

        // Restore any previously dimmed media view on reused cells.
        UIView *prevMedia = objc_getAssociatedObject(cell, kKTPDimmedMediaViewKey);
        if (prevMedia) {
            prevMedia.alpha = 1.0;
            objc_setAssociatedObject(cell, kKTPDimmedMediaViewKey, nil, OBJC_ASSOCIATION_ASSIGN);
        }

        UILabel *badge = (UILabel *)[content viewWithTag:kKTPDeletedBadgeTag];

        // Text deleted messages keep their original full-cell dimming.
        if (ktp_styledLabelHasDeletedPrefix(content, 0)) {
            if (fabs(content.alpha - 0.5) > 0.01) content.alpha = 0.5;
            if (badge && !badge.hidden) badge.hidden = YES;
            continue;
        }

        UIImageView *mediaView = nil;
        CGFloat bestArea = 0.0;
        ktp_findLargestMediaImageView(content, content, &mediaView, &bestArea, 0);

        BOOL isDeletedMedia = NO;
        if (mediaView) {
            isDeletedMedia = ktp_viewTreeHasDeletedMediaSignal(content, 0);
        }

        if (isDeletedMedia && mediaView) {
            if (fabs(content.alpha - 1.0) > 0.01) content.alpha = 1.0;
            if (fabs(mediaView.alpha - 0.60) > 0.01) mediaView.alpha = 0.60;
            objc_setAssociatedObject(cell, kKTPDimmedMediaViewKey, mediaView, OBJC_ASSOCIATION_ASSIGN);

            if (!badge) {
                badge = [[UILabel alloc] initWithFrame:CGRectZero];
                badge.tag = kKTPDeletedBadgeTag;
                badge.text = @"삭제됨";
                badge.textColor = [UIColor whiteColor];
                badge.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightBold];
                badge.textAlignment = NSTextAlignmentCenter;
                badge.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.72];
                badge.layer.cornerRadius = 10.0;
                badge.clipsToBounds = YES;
                badge.userInteractionEnabled = NO;
                [content addSubview:badge];
            }

            CGRect mediaRect = [mediaView convertRect:mediaView.bounds toView:content];
            CGRect targetBadgeFrame = CGRectMake(mediaRect.origin.x + 8.0, mediaRect.origin.y + 8.0, 46.0, 20.0);
            if (!CGRectEqualToRect(badge.frame, targetBadgeFrame)) {
                badge.frame = targetBadgeFrame;
            }
            if (badge.hidden) badge.hidden = NO;
            if (content.subviews.lastObject != badge) {
                [content bringSubviewToFront:badge];
            }
        } else {
            if (fabs(content.alpha - 1.0) > 0.01) content.alpha = 1.0;
            if (badge && !badge.hidden) badge.hidden = YES;
        }
    }
}

#pragma mark - Entry Point

// Scroll any visible page-sized list away from its top back to the top.
static BOOL ktp_scrollVisibleListToTop(UIView *view, UIWindow *window) {
    if (!view || !window || view.hidden || view.alpha < 0.05) return NO;
    if ([view isKindOfClass:[UIScrollView class]]) {
        UIScrollView *scroll = (UIScrollView *)view;
        CGRect onScreen = CGRectIntersection([scroll convertRect:scroll.bounds toView:window], window.bounds);
        CGFloat topY = -scroll.adjustedContentInset.top;
        if (onScreen.size.width >= window.bounds.size.width * 0.8 &&
            onScreen.size.height >= window.bounds.size.height * 0.5 &&
            scroll.contentOffset.y > topY + 1.0) {
            [scroll setContentOffset:CGPointMake(scroll.contentOffset.x, topY) animated:YES];
            return YES;
        }
    }
    for (UIView *sub in view.subviews) {
        if (ktp_scrollVisibleListToTop(sub, window)) return YES;
    }
    return NO;
}

// Tapping the already selected 친구 / 오픈채팅 tab scrolls to the top ourselves
// and never forwards to KakaoTalk, so scrolling/bouncing can never trigger 소식 / 숏폼.
// The original tab order is 0 = 친구, 2 = 오픈채팅.
static void ktp_blockSubTabToggle(void) {
    Class cls = NSClassFromString(@"KakaoTalk.MainTabBarView");
    SEL sel = NSSelectorFromString(@"handleButtonTouchUpInside:");
    Method m = cls ? class_getInstanceMethod(cls, sel) : NULL;
    if (!m) return;
    IMP orig = method_getImplementation(m);
    IMP imp = imp_implementationWithBlock(^(id barView, UIControl *button) {
        if (button.isSelected && [button.superview isKindOfClass:[UIStackView class]]) {
            NSUInteger index = [((UIStackView *)button.superview).arrangedSubviews indexOfObject:button];
            if ((index == 0 && [KTPSettings shared].blockNewsTab) ||
                (index == 2 && [KTPSettings shared].blockShortformTab) ||
                (index == 4 && [KTPSettings shared].blockMoreSubTabs)) {
                ktp_scrollVisibleListToTop(button.window, button.window);
                return;
            }
        }
        ((void (*)(id, SEL, UIControl *))orig)(barView, sel, button);
    });
    method_setImplementation(m, imp);
}

#pragma mark - Metadata Stripping on Send

static NSData *ktp_stripImageMetadataFromData(NSData *data) {
    if (!data || data.length == 0) return data;
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (!source) return data;

    CFStringRef uti = CGImageSourceGetType(source);
    if (!uti || CGImageSourceGetCount(source) == 0) {
        CFRelease(source);
        return data;
    }

    NSMutableDictionary *props = [NSMutableDictionary dictionary];
    CFDictionaryRef origProps = CGImageSourceCopyPropertiesAtIndex(source, 0, NULL);
    if (origProps) {
        id orientation = CFDictionaryGetValue(origProps, kCGImagePropertyOrientation);
        if (orientation) {
            props[(__bridge NSString *)kCGImagePropertyOrientation] = orientation;
        }
        CFRelease(origProps);
    }

    props[(__bridge NSString *)kCGImagePropertyGPSDictionary] = [NSNull null];
    props[(__bridge NSString *)kCGImagePropertyExifDictionary] = [NSNull null];
    props[(__bridge NSString *)kCGImagePropertyExifAuxDictionary] = [NSNull null];
    props[(__bridge NSString *)kCGImagePropertyTIFFDictionary] = [NSNull null];
    props[(__bridge NSString *)kCGImagePropertyIPTCDictionary] = [NSNull null];
    props[@"{MakerApple}"] = [NSNull null];

    NSMutableData *output = [NSMutableData dataWithCapacity:data.length];
    CGImageDestinationRef dest = CGImageDestinationCreateWithData((__bridge CFMutableDataRef)output, uti, 1, NULL);
    if (!dest) {
        CFRelease(source);
        return data;
    }

    CGImageDestinationAddImageFromSource(dest, source, 0, (__bridge CFDictionaryRef)props);
    BOOL ok = CGImageDestinationFinalize(dest);
    CFRelease(dest);
    CFRelease(source);

    return (ok && output.length > 0) ? output : data;
}

static void ktp_stripVideoMetadataAtFileURL(NSURL *fileURL, void (^done)(void)) {
    if (!fileURL || !fileURL.isFileURL) {
        if (done) done();
        return;
    }
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:fileURL options:nil];
    NSArray<NSString *> *presets = [AVAssetExportSession exportPresetsCompatibleWithAsset:asset];
    if (![presets containsObject:AVAssetExportPresetPassthrough]) {
        if (done) done();
        return;
    }

    AVAssetExportSession *session = [[AVAssetExportSession alloc] initWithAsset:asset presetName:AVAssetExportPresetPassthrough];
    if (!session) {
        if (done) done();
        return;
    }

    NSString *ext = fileURL.pathExtension.lowercaseString;
    AVFileType fileType = ([ext isEqualToString:@"mov"] || [ext isEqualToString:@"qt"]) ? AVFileTypeQuickTimeMovie : AVFileTypeMPEG4;
    if (![session.supportedFileTypes containsObject:fileType]) {
        fileType = session.supportedFileTypes.firstObject;
    }
    if (!fileType) {
        if (done) done();
        return;
    }

    NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:
                         [NSString stringWithFormat:@"ktp_clean_%@.%@", [NSUUID UUID].UUIDString, ext.length ? ext : @"mp4"]];
    NSURL *tmpURL = [NSURL fileURLWithPath:tmpPath];
    session.outputURL = tmpURL;
    session.outputFileType = fileType;
    if (@available(iOS 10.0, *)) {
        session.metadataItemFilter = [AVMetadataItemFilter metadataItemFilterForSharing];
    }

    [session exportAsynchronouslyWithCompletionHandler:^{
        if (session.status == AVAssetExportSessionStatusCompleted) {
            NSFileManager *fm = [NSFileManager defaultManager];
            [fm replaceItemAtURL:fileURL
                   withItemAtURL:tmpURL
                  backupItemName:nil
                         options:0
                resultingItemURL:NULL
                           error:nil];
        } else {
            [[NSFileManager defaultManager] removeItemAtURL:tmpURL error:nil];
        }
        if (done) done();
    }];
}

@implementation PHImageManager (KaTalkPlusMetadata)

- (PHImageRequestID)ktp_requestImageDataAndOrientationForAsset:(PHAsset *)asset
                                                       options:(PHImageRequestOptions *)options
                                                 resultHandler:(void (^)(NSData * _Nullable imageData, NSString * _Nullable dataUTI, CGImagePropertyOrientation orientation, NSDictionary * _Nullable info))resultHandler {
    if (![KTPSettings shared].stripMetadata || !resultHandler) {
        return [self ktp_requestImageDataAndOrientationForAsset:asset options:options resultHandler:resultHandler];
    }
    return [self ktp_requestImageDataAndOrientationForAsset:asset
                                                    options:options
                                              resultHandler:^(NSData *imageData, NSString *dataUTI, CGImagePropertyOrientation orientation, NSDictionary *info) {
        NSData *clean = ktp_stripImageMetadataFromData(imageData);
        resultHandler(clean, dataUTI, orientation, info);
    }];
}

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
- (PHImageRequestID)ktp_requestImageDataForAsset:(PHAsset *)asset
                                         options:(PHImageRequestOptions *)options
                                   resultHandler:(void (^)(NSData * _Nullable imageData, NSString * _Nullable dataUTI, UIImageOrientation orientation, NSDictionary * _Nullable info))resultHandler {
    if (![KTPSettings shared].stripMetadata || !resultHandler) {
        return [self ktp_requestImageDataForAsset:asset options:options resultHandler:resultHandler];
    }
    return [self ktp_requestImageDataForAsset:asset
                                      options:options
                                resultHandler:^(NSData *imageData, NSString *dataUTI, UIImageOrientation orientation, NSDictionary *info) {
        NSData *clean = ktp_stripImageMetadataFromData(imageData);
        resultHandler(clean, dataUTI, orientation, info);
    }];
}
#pragma clang diagnostic pop

@end

@implementation PHAssetResourceManager (KaTalkPlusMetadata)

- (void)ktp_writeDataForAssetResource:(PHAssetResource *)resource
                               toFile:(NSURL *)fileURL
                              options:(PHAssetResourceRequestOptions *)options
                    completionHandler:(void (^)(NSError * _Nullable error))completionHandler {
    if (![KTPSettings shared].stripMetadata || !completionHandler) {
        [self ktp_writeDataForAssetResource:resource toFile:fileURL options:options completionHandler:completionHandler];
        return;
    }
    [self ktp_writeDataForAssetResource:resource
                                 toFile:fileURL
                                options:options
                      completionHandler:^(NSError *error) {
        if (error || !fileURL || !fileURL.isFileURL) {
            completionHandler(error);
            return;
        }
        PHAssetResourceType type = resource.type;
        BOOL isPhoto = (type == PHAssetResourceTypePhoto ||
                        type == PHAssetResourceTypeFullSizePhoto ||
                        type == PHAssetResourceTypeAlternatePhoto ||
                        type == PHAssetResourceTypeAdjustmentBasePhoto);
        BOOL isVideo = (type == PHAssetResourceTypeVideo ||
                        type == PHAssetResourceTypeFullSizeVideo ||
                        type == PHAssetResourceTypePairedVideo ||
                        type == PHAssetResourceTypeFullSizePairedVideo ||
                        type == PHAssetResourceTypeAdjustmentBaseVideo);
        if (isPhoto) {
            NSData *raw = [NSData dataWithContentsOfURL:fileURL];
            if (raw.length > 0) {
                NSData *clean = ktp_stripImageMetadataFromData(raw);
                if (clean && clean != raw) {
                    [clean writeToURL:fileURL atomically:YES];
                }
            }
            completionHandler(nil);
            return;
        }
        if (isVideo) {
            ktp_stripVideoMetadataAtFileURL(fileURL, ^{
                completionHandler(nil);
            });
            return;
        }
        completionHandler(nil);
    }];
}

@end

@implementation AVAssetExportSession (KaTalkPlusMetadata)

- (void)ktp_exportAsynchronouslyWithCompletionHandler:(void (^)(void))handler {
    if ([KTPSettings shared].stripMetadata && !self.metadataItemFilter) {
        NSString *last = self.outputURL.lastPathComponent ?: @"";
        if (![last hasPrefix:@"ktp_"]) {
            if (@available(iOS 10.0, *)) {
                self.metadataItemFilter = [AVMetadataItemFilter metadataItemFilterForSharing];
            }
        }
    }
    [self ktp_exportAsynchronouslyWithCompletionHandler:handler];
}

@end

#pragma mark - Open External Links in Safari

static const void *kKTPSafariURLKey = &kKTPSafariURLKey;
static NSString *gKTPLastSafariURL = nil;
static CFTimeInterval gKTPLastSafariTime = 0.0;

static BOOL ktp_isExternalSafariURL(NSURL *url) {
    if (!url) return NO;
    NSString *scheme = url.scheme.lowercaseString;
    if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) return NO;
    NSString *host = url.host.lowercaseString;
    if (host.length == 0) return NO;

    static NSArray<NSString *> *internalDomains = nil;
    static NSArray<NSString *> *internalSuffixes = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        internalDomains = @[
            @"kakao.com",
            @"kakaocorp.com",
            @"kakaopay.com",
            @"kakaobank.com",
            @"kakaomobility.com",
            @"kakaogames.com",
            @"kakaostyle.com",
            @"kakaopage.com",
            @"logins.daum.net",
        ];
        NSMutableArray<NSString *> *suffixes = [NSMutableArray arrayWithCapacity:internalDomains.count];
        for (NSString *domain in internalDomains) {
            [suffixes addObject:[@"." stringByAppendingString:domain]];
        }
        internalSuffixes = [suffixes copy];
    });
    for (NSUInteger i = 0; i < internalDomains.count; i++) {
        if ([host isEqualToString:internalDomains[i]] || [host hasSuffix:internalSuffixes[i]]) {
            return NO;
        }
    }
    return YES;
}

static NSURL *ktp_cleanTrackingURL(NSURL *url) {
    if (!url) return nil;
    NSURLComponents *comp = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    if (!comp || comp.queryItems.count == 0) return url;

    static NSSet<NSString *> *badParams = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        badParams = [NSSet setWithArray:@[
            @"fbclid", @"gclid", @"dclid", @"msclkid", @"yclid",
            @"mc_cid", @"mc_eid", @"igshid", @"igsh", @"si", @"spm",
            @"ref_src", @"ref_url", @"mkt_tok", @"fb_action_ids",
            @"fb_action_types", @"fb_source", @"ncid", @"srsltid",
        ]];
    });

    NSMutableArray<NSURLQueryItem *> *kept = [NSMutableArray array];
    BOOL removedAny = NO;
    for (NSURLQueryItem *item in comp.queryItems) {
        NSString *lower = item.name.lowercaseString;
        if ([lower hasPrefix:@"utm_"] || [badParams containsObject:lower]) {
            removedAny = YES;
        } else {
            [kept addObject:item];
        }
    }
    if (!removedAny) return url;
    comp.queryItems = (kept.count > 0) ? kept : nil;
    return comp.URL ?: url;
}

static void ktp_openInSafariIfNeeded(NSURL *url) {
    if (!url) return;
    if ([KTPSettings shared].cleanLinkTracking) {
        url = ktp_cleanTrackingURL(url);
    }
    NSString *abs = url.absoluteString;
    CFTimeInterval now = CACurrentMediaTime();
    if (gKTPLastSafariURL && [gKTPLastSafariURL isEqualToString:abs] && (now - gKTPLastSafariTime) < 1.0) {
        return;
    }
    gKTPLastSafariURL = abs;
    gKTPLastSafariTime = now;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    });
}

@implementation SFSafariViewController (KaTalkPlusSafari)

- (instancetype)ktp_initWithURL:(NSURL *)URL configuration:(SFSafariViewControllerConfiguration *)configuration {
    id inst = [self ktp_initWithURL:URL configuration:configuration];
    if (inst && URL) {
        objc_setAssociatedObject(inst, kKTPSafariURLKey, URL, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return inst;
}

@end

static CFTimeInterval gKTPLastTouchedDeletedMsgTime = 0;

static BOOL ktp_isDeletedMessageCell(UITableViewCell *cell) {
    if (!cell || !cell.contentView) return NO;
    if (cell.contentView.alpha < 0.7) return YES;
    UIView *badge = [cell.contentView viewWithTag:kKTPDeletedBadgeTag];
    if (badge && !badge.hidden) return YES;
    if (ktp_styledLabelHasDeletedPrefix(cell.contentView, 0)) return YES;
    return NO;
}

@implementation UIWindow (KaTalkPlusDeletedTouch)

- (void)ktp_sendEvent:(UIEvent *)event {
    if (event.type == UIEventTypeTouches && [KTPSettings shared].keepDeleted) {
        static Class chatTableCls = Nil;
        if (!chatTableCls) {
            chatTableCls = objc_getClass("KakaoTalk.ChattingTableView");
        }
        if (chatTableCls) {
            for (UITouch *touch in [event allTouches]) {
                if (touch.phase != UITouchPhaseBegan) continue;
                UIView *v = touch.view;
                UITableViewCell *foundCell = nil;
                BOOL insideChatTable = NO;
                while (v) {
                    if (!foundCell && [v isKindOfClass:[UITableViewCell class]]) {
                        foundCell = (UITableViewCell *)v;
                    }
                    if ([v isKindOfClass:chatTableCls]) {
                        insideChatTable = YES;
                        break;
                    }
                    v = v.superview;
                }
                if (insideChatTable && foundCell) {
                    gKTPLastTouchedDeletedMsgTime = ktp_isDeletedMessageCell(foundCell) ? CACurrentMediaTime() : 0;
                    break;
                }
            }
        }
    }
    [self ktp_sendEvent:event];
}

@end

@implementation UIViewController (KaTalkPlusSafari)

- (void)ktp_presentViewController:(UIViewController *)viewControllerToPresent
                         animated:(BOOL)flag
                       completion:(void (^)(void))completion {
    if ([KTPSettings shared].openLinksInSafari &&
        [viewControllerToPresent isKindOfClass:[SFSafariViewController class]]) {
        NSURL *url = objc_getAssociatedObject(viewControllerToPresent, kKTPSafariURLKey);
        if (ktp_isExternalSafariURL(url)) {
            ktp_openInSafariIfNeeded(url);
            if (completion) completion();
            return;
        }
    }
    if ([KTPSettings shared].keepDeleted &&
        [viewControllerToPresent isKindOfClass:[UIAlertController class]] &&
        gKTPLastTouchedDeletedMsgTime > 0 &&
        (CACurrentMediaTime() - gKTPLastTouchedDeletedMsgTime) < 20.0) {
        UIAlertController *origAlert = (UIAlertController *)viewControllerToPresent;
        NSMutableArray<UIAlertAction *> *keptActions = [NSMutableArray array];
        BOOL removedDeleteForAll = NO;
        for (UIAlertAction *act in origAlert.actions) {
            NSString *t = act.title ?: @"";
            if ([t containsString:@"모두에게서 삭제"] ||
                [t containsString:@"Delete for Everyone"] ||
                [t containsString:@"Delete for All"]) {
                removedDeleteForAll = YES;
                continue;
            }
            [keptActions addObject:act];
        }
        if (removedDeleteForAll && keptActions.count >= 2) {
            UIAlertController *filtered =
                [UIAlertController alertControllerWithTitle:origAlert.title
                                                    message:origAlert.message
                                             preferredStyle:origAlert.preferredStyle];
            for (UIAlertAction *act in keptActions) {
                [filtered addAction:[act copy]];
            }
            if (origAlert.popoverPresentationController && filtered.popoverPresentationController) {
                filtered.popoverPresentationController.sourceView = origAlert.popoverPresentationController.sourceView;
                filtered.popoverPresentationController.sourceRect = origAlert.popoverPresentationController.sourceRect;
                filtered.popoverPresentationController.barButtonItem = origAlert.popoverPresentationController.barButtonItem;
            }
            gKTPLastTouchedDeletedMsgTime = 0;
            [self ktp_presentViewController:filtered animated:flag completion:completion];
            return;
        }
    }
    [self ktp_presentViewController:viewControllerToPresent animated:flag completion:completion];
}

@end

@implementation WKWebView (KaTalkPlusSafari)

- (WKNavigation *)ktp_loadRequest:(NSURLRequest *)request {
    if ([KTPSettings shared].openLinksInSafari && ktp_isExternalSafariURL(request.URL)) {
        UIResponder *resp = self;
        UIViewController *ownerVC = nil;
        while (resp) {
            if ([resp isKindOfClass:[UIViewController class]]) {
                ownerVC = (UIViewController *)resp;
                break;
            }
            resp = resp.nextResponder;
        }
        if (ownerVC) {
            NSString *clsName = NSStringFromClass([ownerVC class]);
            BOOL isInAppBrowser = (ownerVC.presentingViewController != nil) ||
                                  (clsName && ([clsName rangeOfString:@"Browser" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                                               [clsName rangeOfString:@"WebView" options:NSCaseInsensitiveSearch].location != NSNotFound));
            if (isInAppBrowser) {
                ktp_openInSafariIfNeeded(request.URL);
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (ownerVC.navigationController && ownerVC.navigationController.viewControllers.count > 1) {
                        [ownerVC.navigationController popViewControllerAnimated:YES];
                    } else if (ownerVC.presentingViewController) {
                        [ownerVC dismissViewControllerAnimated:YES completion:nil];
                    }
                });
                return nil;
            }
        }
    }
    return [self ktp_loadRequest:request];
}

@end

#pragma mark - VoiceTalk / FaceTalk Call Confirmation

static BOOL gKTPCallConfirmed = NO;

static void ktp_presentCallConfirmAlert(UIWindow *window,
                                        NSString *callLabel,
                                        void (^onConfirm)(void),
                                        void (^onCancel)(void)) {
    if (!window) {
        if (onConfirm) onConfirm();
        return;
    }
    UIViewController *topVC = ktp_topViewControllerInWindow(window);
    if (!topVC || [topVC isKindOfClass:[UIAlertController class]]) {
        if (onConfirm) onConfirm();
        return;
    }
    NSString *msg = (callLabel.length > 0)
        ? [NSString stringWithFormat:@"%@을(를) 거시겠습니까?", callLabel]
        : @"통화를 거시겠습니까?";
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"통화 발신 확인"
                                            message:msg
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"취소"
                                              style:UIAlertActionStyleCancel
                                            handler:^(UIAlertAction * _Nonnull action) {
        if (onCancel) onCancel();
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"통화 걸기"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction * _Nonnull action) {
        if (onConfirm) onConfirm();
    }]];
    [topVC presentViewController:alert animated:YES completion:nil];
}

static NSString *ktp_findCallKeywordInView(UIView *view, int depth) {
    if (!view || depth >= 4) return nil;
    static NSArray<NSString *> *keywords = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        keywords = @[@"보이스톡", @"페이스톡", @"무료통화"];
    });

    NSString *acc = view.accessibilityLabel;
    if (acc.length > 0 && acc.length <= 12) {
        for (NSString *kw in keywords) {
            if ([acc containsString:kw]) return kw;
        }
    }
    if ([view isKindOfClass:[UILabel class]]) {
        NSString *txt = ((UILabel *)view).text;
        if (txt.length > 0 && txt.length <= 12) {
            for (NSString *kw in keywords) {
                if ([txt containsString:kw]) return kw;
            }
        }
    }
    if ([view isKindOfClass:[UIButton class]]) {
        NSString *title = [((UIButton *)view) titleForState:UIControlStateNormal];
        if (title.length > 0 && title.length <= 12) {
            for (NSString *kw in keywords) {
                if ([title containsString:kw]) return kw;
            }
        }
    }
    for (UIView *sub in view.subviews) {
        NSString *found = ktp_findCallKeywordInView(sub, depth + 1);
        if (found) return found;
    }
    return nil;
}

static BOOL ktp_isInsideAlertOrSettings(UIView *view) {
    UIResponder *resp = view;
    while (resp) {
        if ([resp isKindOfClass:[UIAlertController class]] ||
            [resp isKindOfClass:[KTPSettingsViewController class]] ||
            [resp isKindOfClass:[KTPSettingsDetailViewController class]]) {
            return YES;
        }
        resp = resp.nextResponder;
    }
    return NO;
}

@implementation UIApplication (KaTalkPlusCallConfirm)

- (BOOL)ktp_sendAction:(SEL)action to:(id)target from:(id)sender forEvent:(UIEvent *)event {
    if ([KTPSettings shared].confirmVoiceCall &&
        !gKTPCallConfirmed &&
        [sender isKindOfClass:[UIView class]]) {
        UIView *senderView = (UIView *)sender;
        if (!ktp_isInsideAlertOrSettings(senderView)) {
            NSString *kw = ktp_findCallKeywordInView(senderView, 0);
            if (kw.length > 0) {
                UIWindow *win = senderView.window;
                __weak typeof(self) weakSelf = self;
                ktp_presentCallConfirmAlert(win, kw, ^{
                    gKTPCallConfirmed = YES;
                    [weakSelf ktp_sendAction:action to:target from:sender forEvent:event];
                    gKTPCallConfirmed = NO;
                }, nil);
                return YES;
            }
        }
    }
    return [self ktp_sendAction:action to:target from:sender forEvent:event];
}

@end

@implementation CXCallController (KaTalkPlusCallConfirm)

- (void)ktp_requestTransaction:(CXTransaction *)transaction completion:(void (^)(NSError * _Nullable error))completion {
    if ([KTPSettings shared].confirmVoiceCall && !gKTPCallConfirmed) {
        BOOL hasStartCall = NO;
        BOOL isVideoCall = NO;
        for (CXAction *act in transaction.actions) {
            if ([act isKindOfClass:[CXStartCallAction class]]) {
                hasStartCall = YES;
                isVideoCall = ((CXStartCallAction *)act).isVideo;
                break;
            }
        }
        if (hasStartCall) {
            NSString *label = isVideoCall ? @"페이스톡" : @"보이스톡";
            __weak typeof(self) weakSelf = self;
            dispatch_async(dispatch_get_main_queue(), ^{
                UIWindow *win = nil;
                for (UIWindow *w in ktp_allWindows()) {
                    if (w.isKeyWindow) { win = w; break; }
                }
                if (!win) win = ktp_allWindows().firstObject;
                ktp_presentCallConfirmAlert(win, label, ^{
                    gKTPCallConfirmed = YES;
                    [weakSelf ktp_requestTransaction:transaction completion:completion];
                    gKTPCallConfirmed = NO;
                }, ^{
                    if (completion) {
                        NSError *err = [NSError errorWithDomain:@"KaTalkPlus"
                                                           code:1
                                                       userInfo:@{NSLocalizedDescriptionKey: @"사용자가 발신을 취소했습니다."}];
                        completion(err);
                    }
                });
            });
            return;
        }
    }
    [self ktp_requestTransaction:transaction completion:completion];
}

@end

#pragma mark - Keyboard Dismiss on Scroll & AVPlayer Controls

static const void *kKTPPlayerAutoMutedKey = &kKTPPlayerAutoMutedKey;

static void ktp_applyVideoAutoMute(AVPlayer *player) {
    if (!player || ![KTPSettings shared].muteVideosByDefault) return;
    if (objc_getAssociatedObject(player, kKTPPlayerAutoMutedKey)) return;
    AVPlayerItem *item = player.currentItem;
    if (!item) return;

    BOOL hasVideo = NO;
    if (item.presentationSize.width > 0 && item.presentationSize.height > 0) {
        hasVideo = YES;
    } else if (item.asset) {
        AVAsset *asset = item.asset;
        if ([asset statusOfValueForKey:@"tracks" error:nil] == AVKeyValueStatusLoaded) {
            hasVideo = ([asset tracksWithMediaType:AVMediaTypeVideo].count > 0);
        }
    }
    if (hasVideo) {
        objc_setAssociatedObject(player, kKTPPlayerAutoMutedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        player.muted = YES;
    }
}

@implementation UITableView (KaTalkPlusKeyboard)

- (void)ktp_kb_didMoveToWindow {
    [self ktp_kb_didMoveToWindow];
    if (self.window && [KTPSettings shared].dismissKeyboardOnScroll &&
        self.keyboardDismissMode == UIScrollViewKeyboardDismissModeNone) {
        self.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    }
}

@end

static BOOL gKTPSettingRateInternally = NO;
static const NSInteger kKTPVideoSpeedOverlayTag = 90881;

static BOOL ktp_isTimecodeText(NSString *s) {
    if (!s) return NO;
    NSString *trimmed = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length < 4 || trimmed.length > 8) return NO;
    if ([trimmed rangeOfString:@":"].location == NSNotFound) return NO;
    for (NSUInteger i = 0; i < trimmed.length; i++) {
        unichar c = [trimmed characterAtIndex:i];
        if (!((c >= '0' && c <= '9') || c == ':')) return NO;
    }
    return YES;
}

static void ktp_findLargeVideoPlayerLayerInLayer(CALayer *layer,
                                                 UIWindow *win,
                                                 AVPlayerLayer **bestLayer,
                                                 CGFloat *bestArea) {
    if (!layer || layer.hidden || layer.opacity < 0.05f) return;
    if ([layer isKindOfClass:[AVPlayerLayer class]]) {
        AVPlayerLayer *pl = (AVPlayerLayer *)layer;
        if (pl.player && pl.player.currentItem) {
            CGRect r = [pl convertRect:pl.bounds toLayer:win.layer];
            if (r.size.width >= 200.0 && r.size.height >= 200.0) {
                CGFloat area = r.size.width * r.size.height;
                if (area > *bestArea) {
                    *bestArea = area;
                    *bestLayer = pl;
                }
            }
        }
    }
    for (CALayer *sub in [layer.sublayers copy]) {
        ktp_findLargeVideoPlayerLayerInLayer(sub, win, bestLayer, bestArea);
    }
}

static void ktp_collectScrubberCandidates(UIView *view,
                                          UIWindow *win,
                                          CGFloat winH,
                                          CGRect *sliderRect,
                                          NSMutableArray<NSValue *> *timecodeRects) {
    if (!view || view.hidden || view.alpha < 0.05f || view.tag == kKTPVideoSpeedOverlayTag) return;
    if ([view isKindOfClass:[UISlider class]]) {
        CGRect r = [view convertRect:view.bounds toView:win];
        if (r.size.width >= 80.0 && r.size.height <= 60.0 &&
            CGRectGetMinY(r) >= winH * 0.55 && CGRectGetMaxY(r) <= winH - 30.0) {
            if (CGRectIsNull(*sliderRect) || r.size.width > sliderRect->size.width) {
                *sliderRect = r;
            }
        }
    } else if ([view isKindOfClass:[UILabel class]]) {
        UILabel *lbl = (UILabel *)view;
        if (ktp_isTimecodeText(lbl.text)) {
            CGRect r = [lbl convertRect:lbl.bounds toView:win];
            if (CGRectGetMinY(r) >= winH * 0.55 && CGRectGetMaxY(r) <= winH - 30.0) {
                [timecodeRects addObject:[NSValue valueWithCGRect:r]];
            }
        }
    }
    for (UIView *sub in [view.subviews copy]) {
        ktp_collectScrubberCandidates(sub, win, winH, sliderRect, timecodeRects);
    }
}

static CGRect ktp_findVideoScrubberRectInWindow(UIWindow *win) {
    if (!win) return CGRectNull;
    CGFloat winH = win.bounds.size.height;
    CGRect sliderRect = CGRectNull;
    NSMutableArray<NSValue *> *timecodeRects = [NSMutableArray array];
    ktp_collectScrubberCandidates(win, win, winH, &sliderRect, timecodeRects);
    if (!CGRectIsNull(sliderRect)) {
        return sliderRect;
    }
    if (timecodeRects.count >= 2) {
        CGRect bestUnion = CGRectNull;
        CGFloat bestSpan = 0.0;
        for (NSUInteger i = 0; i < timecodeRects.count; i++) {
            CGRect a = [timecodeRects[i] CGRectValue];
            for (NSUInteger j = i + 1; j < timecodeRects.count; j++) {
                CGRect b = [timecodeRects[j] CGRectValue];
                if (fabs(CGRectGetMidY(a) - CGRectGetMidY(b)) <= 20.0) {
                    CGRect u = CGRectUnion(a, b);
                    if (u.size.width >= 80.0 && u.size.width > bestSpan) {
                        bestSpan = u.size.width;
                        bestUnion = u;
                    }
                }
            }
        }
        return bestUnion;
    }
    return CGRectNull;
}

@interface KTPVideoSpeedController : NSObject
@property (nonatomic, weak) AVPlayer *activePlayer;
@property (nonatomic, weak) AVPlayerItem *activeItem;
@property (nonatomic, assign) float sessionRate;
@property (nonatomic, assign) float lastSyncedRate;
@property (nonatomic, assign) BOOL expanded;
@property (nonatomic, assign) BOOL lastSyncedExpanded;
@property (nonatomic, assign) NSInteger missCount;
@property (nonatomic, strong) NSTimer *pollTimer;
@property (nonatomic, strong) UIVisualEffectView *overlayView;
@property (nonatomic, strong) UIButton *pillButton;
@property (nonatomic, strong) UIView *panelView;
@property (nonatomic, strong) UILabel *rateLabel;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, strong) NSArray<UIButton *> *presetButtons;
+ (instancetype)shared;
- (void)playerDidActivity:(AVPlayer *)player;
- (float)targetRateForPlayer:(AVPlayer *)player;
@end

@implementation KTPVideoSpeedController

+ (instancetype)shared {
    static KTPVideoSpeedController *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _sessionRate = 1.0f;
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(settingsChanged)
                                                     name:kKTPSettingsDidChangeNotification
                                                   object:nil];
    }
    return self;
}

- (void)settingsChanged {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![KTPSettings shared].videoSpeedControlEnabled) {
            [self hideAndReset];
        } else {
            [self refreshOverlay];
        }
    });
}

- (float)targetRateForPlayer:(AVPlayer *)player {
    if (!player || ![KTPSettings shared].videoSpeedControlEnabled) return 1.0f;
    if (player == self.activePlayer && player.currentItem == self.activeItem) {
        return self.sessionRate;
    }
    return 1.0f;
}

- (void)playerDidActivity:(AVPlayer *)player {
    if (!player) return;
    if (![KTPSettings shared].videoSpeedControlEnabled) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self hideAndReset];
        });
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        self.missCount = 0;
        if (!self.pollTimer) {
            self.pollTimer = [NSTimer scheduledTimerWithTimeInterval:0.20
                                                              target:self
                                                            selector:@selector(refreshOverlay)
                                                            userInfo:nil
                                                             repeats:YES];
        }
        [self refreshOverlay];
    });
}

- (void)stopPolling {
    [self.pollTimer invalidate];
    self.pollTimer = nil;
}

- (void)hideAndReset {
    self.activePlayer = nil;
    self.activeItem = nil;
    self.sessionRate = 1.0f;
    self.expanded = NO;
    self.missCount = 0;
    [self stopPolling];
    if (self.overlayView) {
        self.overlayView.hidden = YES;
        self.overlayView.alpha = 0.0;
    }
}

- (UIColor *)accentYellow {
    return [UIColor colorWithRed:0xFE / 255.0 green:0xE5 / 255.0 blue:0.0 alpha:1.0];
}

- (void)ensureOverlayBuilt {
    if (self.overlayView) return;

    UIBlurEffectStyle style = UIBlurEffectStyleDark;
    if (@available(iOS 13.0, *)) {
        style = UIBlurEffectStyleSystemChromeMaterialDark;
    }
    UIVisualEffectView *container = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:style]];
    container.tag = kKTPVideoSpeedOverlayTag;
    container.layer.cornerRadius = 16.0;
    container.layer.masksToBounds = YES;
    container.layer.borderWidth = 0.5;
    container.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
    container.hidden = YES;
    container.alpha = 0.0;

    UIButton *pill = [UIButton buttonWithType:UIButtonTypeSystem];
    pill.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightSemibold];
    [pill setTitle:@"1.00x" forState:UIControlStateNormal];
    [pill setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [pill addTarget:self action:@selector(pillTapped) forControlEvents:UIControlEventTouchUpInside];
    [container.contentView addSubview:pill];

    UIView *panel = [[UIView alloc] init];
    panel.hidden = YES;
    [container.contentView addSubview:panel];

    UILabel *rateLbl = [[UILabel alloc] init];
    rateLbl.text = @"1.00x";
    rateLbl.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightBold];
    rateLbl.textColor = [UIColor whiteColor];
    rateLbl.translatesAutoresizingMaskIntoConstraints = NO;
    [panel addSubview:rateLbl];

    UIButton *minusBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [minusBtn setTitle:@"−" forState:UIControlStateNormal];
    minusBtn.titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightMedium];
    [minusBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [minusBtn addTarget:self action:@selector(stepMinusTapped) forControlEvents:UIControlEventTouchUpInside];
    minusBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [panel addSubview:minusBtn];

    UISlider *slider = [[UISlider alloc] init];
    slider.minimumValue = 1.0f;
    slider.maximumValue = 2.0f;
    slider.value = 1.0f;
    slider.continuous = YES;
    slider.minimumTrackTintColor = [self accentYellow];
    slider.maximumTrackTintColor = [UIColor colorWithWhite:1.0 alpha:0.28];
    [slider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
    slider.translatesAutoresizingMaskIntoConstraints = NO;
    [panel addSubview:slider];

    UIButton *plusBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [plusBtn setTitle:@"+" forState:UIControlStateNormal];
    plusBtn.titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightMedium];
    [plusBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [plusBtn addTarget:self action:@selector(stepPlusTapped) forControlEvents:UIControlEventTouchUpInside];
    plusBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [panel addSubview:plusBtn];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [closeBtn setTitle:@"✕" forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    [closeBtn setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.8] forState:UIControlStateNormal];
    [closeBtn addTarget:self action:@selector(closePanelTapped) forControlEvents:UIControlEventTouchUpInside];
    closeBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [panel addSubview:closeBtn];

    UIStackView *presetStack = [[UIStackView alloc] init];
    presetStack.axis = UILayoutConstraintAxisHorizontal;
    presetStack.distribution = UIStackViewDistributionFillEqually;
    presetStack.spacing = 6.0;
    presetStack.translatesAutoresizingMaskIntoConstraints = NO;
    [panel addSubview:presetStack];

    NSArray<NSNumber *> *presets = @[@(1.0f), @(1.25f), @(1.5f), @(1.75f), @(2.0f)];
    NSMutableArray<UIButton *> *presetBtns = [NSMutableArray array];
    for (NSUInteger i = 0; i < presets.count; i++) {
        float val = [presets[i] floatValue];
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.tag = (NSInteger)lrintf(val * 100.0f);
        b.layer.cornerRadius = 8.0;
        b.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightSemibold];
        NSString *title = (fabsf(val - roundf(val)) < 0.01f)
            ? [NSString stringWithFormat:@"%.1fx", val]
            : [NSString stringWithFormat:@"%.2fx", val];
        title = [title stringByReplacingOccurrencesOfString:@".50x" withString:@".5x"];
        [b setTitle:title forState:UIControlStateNormal];
        [b addTarget:self action:@selector(presetTapped:) forControlEvents:UIControlEventTouchUpInside];
        [presetStack addArrangedSubview:b];
        [presetBtns addObject:b];
    }

    [NSLayoutConstraint activateConstraints:@[
        [rateLbl.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:12.0],
        [rateLbl.topAnchor constraintEqualToAnchor:panel.topAnchor constant:12.0],
        [rateLbl.widthAnchor constraintEqualToConstant:44.0],

        [minusBtn.leadingAnchor constraintEqualToAnchor:rateLbl.trailingAnchor constant:2.0],
        [minusBtn.centerYAnchor constraintEqualToAnchor:rateLbl.centerYAnchor],
        [minusBtn.widthAnchor constraintEqualToConstant:28.0],
        [minusBtn.heightAnchor constraintEqualToConstant:28.0],

        [slider.leadingAnchor constraintEqualToAnchor:minusBtn.trailingAnchor constant:4.0],
        [slider.centerYAnchor constraintEqualToAnchor:rateLbl.centerYAnchor],

        [plusBtn.leadingAnchor constraintEqualToAnchor:slider.trailingAnchor constant:4.0],
        [plusBtn.centerYAnchor constraintEqualToAnchor:rateLbl.centerYAnchor],
        [plusBtn.widthAnchor constraintEqualToConstant:28.0],
        [plusBtn.heightAnchor constraintEqualToConstant:28.0],

        [closeBtn.leadingAnchor constraintEqualToAnchor:plusBtn.trailingAnchor constant:4.0],
        [closeBtn.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-8.0],
        [closeBtn.centerYAnchor constraintEqualToAnchor:rateLbl.centerYAnchor],
        [closeBtn.widthAnchor constraintEqualToConstant:26.0],
        [closeBtn.heightAnchor constraintEqualToConstant:28.0],

        [presetStack.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:12.0],
        [presetStack.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-12.0],
        [presetStack.bottomAnchor constraintEqualToAnchor:panel.bottomAnchor constant:-10.0],
        [presetStack.heightAnchor constraintEqualToConstant:28.0],
    ]];

    self.overlayView = container;
    self.pillButton = pill;
    self.panelView = panel;
    self.rateLabel = rateLbl;
    self.slider = slider;
    self.presetButtons = presetBtns;
}

- (void)syncUIToRate {
    NSString *text = [NSString stringWithFormat:@"%.2fx", self.sessionRate];
    BOOL boosted = (self.sessionRate > 1.001f);
    UIColor *accent = [self accentYellow];
    [self.pillButton setTitle:text forState:UIControlStateNormal];
    [self.pillButton setTitleColor:(boosted ? accent : [UIColor whiteColor]) forState:UIControlStateNormal];
    self.rateLabel.text = text;
    self.rateLabel.textColor = boosted ? accent : [UIColor whiteColor];
    self.slider.value = self.sessionRate;

    NSInteger currentTag = (NSInteger)lrintf(self.sessionRate * 100.0f);
    for (UIButton *b in self.presetButtons) {
        BOOL selected = (b.tag == currentTag);
        b.backgroundColor = selected ? accent : [UIColor colorWithWhite:1.0 alpha:0.14];
        [b setTitleColor:(selected ? [UIColor blackColor] : [UIColor whiteColor]) forState:UIControlStateNormal];
    }
}

- (void)applyRate:(float)rawRate {
    float clamped = MIN(2.0f, MAX(1.0f, rawRate));
    float snapped = roundf(clamped * 20.0f) / 20.0f;
    self.sessionRate = snapped;
    [self syncUIToRate];
    AVPlayer *player = self.activePlayer;
    if (player && player.rate > 0.0f) {
        gKTPSettingRateInternally = YES;
        player.rate = snapped;
        gKTPSettingRateInternally = NO;
    }
}

- (void)pillTapped {
    self.expanded = YES;
    [self refreshOverlay];
}

- (void)closePanelTapped {
    self.expanded = NO;
    [self refreshOverlay];
}

- (void)sliderChanged:(UISlider *)sender {
    [self applyRate:sender.value];
}

- (void)stepMinusTapped {
    [self applyRate:self.sessionRate - 0.05f];
}

- (void)stepPlusTapped {
    [self applyRate:self.sessionRate + 0.05f];
}

- (void)presetTapped:(UIButton *)sender {
    [self applyRate:(float)sender.tag / 100.0f];
}

- (NSArray<UIWindow *> *)candidateWindows {
    NSMutableArray<UIWindow *> *wins = [NSMutableArray array];
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *ws = (UIWindowScene *)scene;
                for (UIWindow *w in ws.windows) {
                    if (!w.hidden && w.alpha > 0.05 && w.windowLevel == UIWindowLevelNormal) {
                        [wins addObject:w];
                    }
                }
            }
        }
    } else {
        for (UIWindow *w in [UIApplication sharedApplication].windows) {
            if (!w.hidden && w.alpha > 0.05 && w.windowLevel == UIWindowLevelNormal) {
                [wins addObject:w];
            }
        }
    }
    return [[wins reverseObjectEnumerator] allObjects];
}

- (void)refreshOverlay {
    if (![KTPSettings shared].videoSpeedControlEnabled) {
        [self hideAndReset];
        return;
    }

    UIWindow *foundWin = nil;
    AVPlayerLayer *bestLayer = nil;
    CGFloat bestArea = 0.0;
    for (UIWindow *w in [self candidateWindows]) {
        AVPlayerLayer *layer = nil;
        CGFloat area = 0.0;
        ktp_findLargeVideoPlayerLayerInLayer(w.layer, w, &layer, &area);
        if (layer && area > bestArea) {
            bestArea = area;
            bestLayer = layer;
            foundWin = w;
        }
    }

    if (!bestLayer || !foundWin) {
        self.activePlayer = nil;
        self.activeItem = nil;
        self.sessionRate = 1.0f;
        self.expanded = NO;
        if (self.overlayView) {
            self.overlayView.hidden = YES;
            self.overlayView.alpha = 0.0;
        }
        self.missCount++;
        if (self.missCount >= 4) {
            [self stopPolling];
        }
        return;
    }

    self.missCount = 0;
    AVPlayer *foundPlayer = bestLayer.player;
    AVPlayerItem *foundItem = foundPlayer.currentItem;
    if (foundPlayer != self.activePlayer || foundItem != self.activeItem) {
        self.activePlayer = foundPlayer;
        self.activeItem = foundItem;
        self.sessionRate = 1.0f;
        self.expanded = NO;
    }

    [self ensureOverlayBuilt];

    CGRect scrubberRect = ktp_findVideoScrubberRectInWindow(foundWin);
    if (CGRectIsNull(scrubberRect)) {
        self.expanded = NO;
        if (!self.overlayView.hidden) {
            [UIView animateWithDuration:0.15 animations:^{
                self.overlayView.alpha = 0.0;
            } completion:^(BOOL finished) {
                if (self.overlayView.alpha <= 0.01) {
                    self.overlayView.hidden = YES;
                }
            }];
        }
        return;
    }

    if (self.overlayView.superview != foundWin) {
        [foundWin addSubview:self.overlayView];
    }
    if (foundWin.subviews.lastObject != self.overlayView) {
        [foundWin bringSubviewToFront:self.overlayView];
    }

    CGFloat winW = foundWin.bounds.size.width;
    CGFloat safeTop = 44.0;
    if (@available(iOS 11.0, *)) {
        safeTop = foundWin.safeAreaInsets.top;
    }

    BOOL wasVisible = (!self.overlayView.hidden && self.overlayView.alpha >= 0.99);
    CGRect targetFrame;
    if (self.expanded) {
        CGFloat panelW = MIN(winW - 32.0, 360.0);
        CGFloat panelH = 88.0;
        CGFloat x = (winW - panelW) / 2.0;
        CGFloat y = MAX(safeTop + 60.0, scrubberRect.origin.y - 10.0 - panelH);
        targetFrame = CGRectMake(x, y, panelW, panelH);
        if (!self.pillButton.hidden) self.pillButton.hidden = YES;
        if (self.panelView.hidden) self.panelView.hidden = NO;
    } else {
        CGFloat pillW = 72.0;
        CGFloat pillH = 32.0;
        CGFloat x = winW - 16.0 - pillW;
        CGFloat y = MAX(safeTop + 60.0, scrubberRect.origin.y - 10.0 - pillH);
        targetFrame = CGRectMake(x, y, pillW, pillH);
        if (self.pillButton.hidden) self.pillButton.hidden = NO;
        if (!self.panelView.hidden) self.panelView.hidden = YES;
    }

    if (!CGRectEqualToRect(self.overlayView.frame, targetFrame)) {
        self.overlayView.frame = targetFrame;
        self.pillButton.frame = self.overlayView.bounds;
        self.panelView.frame = self.overlayView.bounds;
    }
    if (!wasVisible ||
        fabsf(self.lastSyncedRate - self.sessionRate) > 0.001f ||
        self.lastSyncedExpanded != self.expanded) {
        [self syncUIToRate];
        self.lastSyncedRate = self.sessionRate;
        self.lastSyncedExpanded = self.expanded;
    }

    if (!wasVisible) {
        self.overlayView.hidden = NO;
        [UIView animateWithDuration:0.15 animations:^{
            self.overlayView.alpha = 1.0;
        }];
    }
}

@end

@implementation AVPlayer (KaTalkPlusMedia)

- (void)ktp_play {
    ktp_applyVideoAutoMute(self);
    [self ktp_play];
    [[KTPVideoSpeedController shared] playerDidActivity:self];
    if (!gKTPSettingRateInternally) {
        float targetRate = [[KTPVideoSpeedController shared] targetRateForPlayer:self];
        if (targetRate > 1.001f) {
            gKTPSettingRateInternally = YES;
            [self ktp_setRate:targetRate];
            gKTPSettingRateInternally = NO;
        }
    }
}

- (void)ktp_playImmediatelyAtRate:(float)rate {
    ktp_applyVideoAutoMute(self);
    [[KTPVideoSpeedController shared] playerDidActivity:self];
    if (!gKTPSettingRateInternally) {
        float targetRate = [[KTPVideoSpeedController shared] targetRateForPlayer:self];
        if (targetRate > 1.001f && fabsf(rate - 1.0f) < 0.01f) {
            rate = targetRate;
        }
    }
    [self ktp_playImmediatelyAtRate:rate];
}

- (void)ktp_setRate:(float)rate {
    if (rate > 0.0f) {
        ktp_applyVideoAutoMute(self);
        [[KTPVideoSpeedController shared] playerDidActivity:self];
    }
    if (!gKTPSettingRateInternally) {
        float targetRate = [[KTPVideoSpeedController shared] targetRateForPlayer:self];
        if (targetRate > 1.001f && fabsf(rate - 1.0f) < 0.01f) {
            rate = targetRate;
        }
    }
    [self ktp_setRate:rate];
}

@end

@implementation AVPlayerLayer (KaTalkPlusMedia)

- (void)ktp_setPlayer:(AVPlayer *)player {
    [self ktp_setPlayer:player];
    if (player) {
        [[KTPVideoSpeedController shared] playerDidActivity:player];
    }
}

@end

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

#pragma mark - OpenChat Auto-Expand

static BOOL ktp_viewHasMoreText(UIView *view, int depth) {
    if (!view || view.hidden || view.alpha < 0.05 || depth >= 8) return NO;
    if ([view isKindOfClass:[UILabel class]]) {
        NSString *txt = ((UILabel *)view).text;
        if (txt.length > 0) {
            if ([txt containsString:@"접기"]) return NO;
            if ([txt containsString:@"더보기"]) return YES;
        }
    }
    if ([view isKindOfClass:[UIButton class]]) {
        NSString *title = [((UIButton *)view) titleForState:UIControlStateNormal];
        if (title.length > 0) {
            if ([title containsString:@"접기"]) return NO;
            if ([title containsString:@"더보기"]) return YES;
        }
    }
    for (UIView *sub in view.subviews) {
        if (ktp_viewHasMoreText(sub, depth + 1)) return YES;
    }
    return NO;
}

static BOOL ktp_fireTapGestureInView(UIView *view) {
    if (!view) return NO;
    for (UIGestureRecognizer *gr in view.gestureRecognizers) {
        if (![gr isKindOfClass:[UITapGestureRecognizer class]]) continue;
        @try {
            NSArray *targets = [gr valueForKey:@"_targets"];
            for (id pair in targets) {
                Ivar targetIvar = class_getInstanceVariable([pair class], "_target");
                Ivar actionIvar = class_getInstanceVariable([pair class], "_action");
                if (!targetIvar || !actionIvar) continue;
                id target = object_getIvar(pair, targetIvar);
                SEL action = *(SEL *)((uint8_t *)(__bridge void *)pair + ivar_getOffset(actionIvar));
                if (!target || !action) continue;
                if ([target respondsToSelector:action]) {
                    ((void (*)(id, SEL, id))objc_msgSend)(target, action, gr);
                    return YES;
                }
            }
        } @catch (NSException *e) {
            (void)e;
        }
    }
    for (UIView *sub in view.subviews) {
        if (ktp_fireTapGestureInView(sub)) return YES;
    }
    return NO;
}

static void ktp_installAutoExpandOpenChats(void) {
    Class cls = NSClassFromString(@"OpenLink.OpenChatsChatListMoreFooterView");
    if (!cls) {
        cls = NSClassFromString(@"_TtC8OpenLink31OpenChatsChatListMoreFooterView");
    }
    if (!cls) return;

    SEL sel = @selector(layoutSubviews);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;

    static CFTimeInterval sLastExpandTime = 0.0;
    IMP orig = method_getImplementation(m);
    const char *types = method_getTypeEncoding(m);
    id block = ^(UIView *selfView) {
        ((void (*)(id, SEL))orig)(selfView, sel);
        if (![KTPSettings shared].expandOpenChats) return;
        if (!selfView.window || selfView.hidden || selfView.alpha < 0.05) return;
        if (selfView.bounds.size.height <= 15.0) return;
        if (!ktp_viewHasMoreText(selfView, 0)) return;

        CFTimeInterval now = CACurrentMediaTime();
        if (now - sLastExpandTime < 0.35) return;
        sLastExpandTime = now;

        __weak UIView *weakView = selfView;
        dispatch_async(dispatch_get_main_queue(), ^{
            UIView *v = weakView;
            if (!v || !v.window || v.hidden || v.alpha < 0.05) return;
            if (!ktp_viewHasMoreText(v, 0)) return;
            UIControl *ctrl = ktp_controlIn(v);
            if (ctrl) {
                [ctrl sendActionsForControlEvents:UIControlEventTouchUpInside];
                return;
            }
            ktp_fireTapGestureInView(v);
        });
    };
    IMP newIMP = imp_implementationWithBlock(block);
    if (!class_addMethod(cls, sel, newIMP, types)) {
        method_setImplementation(m, newIMP);
    }
}

__attribute__((constructor))
static void ktp_init(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class tbCls = [UITabBar class];
        ktp_swizzle(tbCls, @selector(layoutSubviews), @selector(ktp_layoutSubviews));
        ktp_swizzle(tbCls, @selector(didMoveToWindow), @selector(ktp_didMoveToWindow));
        Class navCls = [UINavigationController class];
        ktp_swizzle(navCls, @selector(pushViewController:animated:), @selector(ktp_pushViewController:animated:));
        ktp_swizzle(navCls, @selector(popViewControllerAnimated:), @selector(ktp_popViewControllerAnimated:));
        ktp_swizzle(navCls, @selector(popToRootViewControllerAnimated:), @selector(ktp_popToRootViewControllerAnimated:));
        ktp_swizzle(navCls, @selector(popToViewController:animated:), @selector(ktp_popToViewController:animated:));
        Class phMgrCls = [PHImageManager class];
        ktp_swizzle(phMgrCls,
                    @selector(requestImageDataAndOrientationForAsset:options:resultHandler:),
                    @selector(ktp_requestImageDataAndOrientationForAsset:options:resultHandler:));
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        ktp_swizzle(phMgrCls,
                    @selector(requestImageDataForAsset:options:resultHandler:),
                    @selector(ktp_requestImageDataForAsset:options:resultHandler:));
#pragma clang diagnostic pop
        ktp_swizzle([PHAssetResourceManager class],
                    @selector(writeDataForAssetResource:toFile:options:completionHandler:),
                    @selector(ktp_writeDataForAssetResource:toFile:options:completionHandler:));
        ktp_swizzle([AVAssetExportSession class],
                    @selector(exportAsynchronouslyWithCompletionHandler:),
                    @selector(ktp_exportAsynchronouslyWithCompletionHandler:));
        ktp_swizzle([SFSafariViewController class],
                    @selector(initWithURL:configuration:),
                    @selector(ktp_initWithURL:configuration:));
        ktp_swizzle([UIWindow class],
                    @selector(sendEvent:),
                    @selector(ktp_sendEvent:));
        ktp_swizzle([UIViewController class],
                    @selector(presentViewController:animated:completion:),
                    @selector(ktp_presentViewController:animated:completion:));
        ktp_swizzle([WKWebView class],
                    @selector(loadRequest:),
                    @selector(ktp_loadRequest:));
        ktp_swizzle([UIApplication class],
                    @selector(sendAction:to:from:forEvent:),
                    @selector(ktp_sendAction:to:from:forEvent:));
        ktp_swizzle([CXCallController class],
                    @selector(requestTransaction:completion:),
                    @selector(ktp_requestTransaction:completion:));
        ktp_swizzle([UITableView class],
                    @selector(didMoveToWindow),
                    @selector(ktp_kb_didMoveToWindow));
        Class avCls = [AVPlayer class];
        ktp_swizzle(avCls, @selector(play), @selector(ktp_play));
        ktp_swizzle(avCls, @selector(playImmediatelyAtRate:), @selector(ktp_playImmediatelyAtRate:));
        ktp_swizzle(avCls, @selector(setRate:), @selector(ktp_setRate:));
        ktp_swizzle([AVPlayerLayer class], @selector(setPlayer:), @selector(ktp_setPlayer:));
        ktp_blockSubTabToggle();
        ktp_installAutoExpandOpenChats();
        [[KTPMediaSaver shared] start];
    });
}
