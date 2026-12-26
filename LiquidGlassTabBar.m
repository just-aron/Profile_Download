#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>

static const void *kLGTBShadowViewKey = &kLGTBShadowViewKey;
static const void *kLGTBGlassViewKey = &kLGTBGlassViewKey;
static const void *kLGTBAppearanceSetKey = &kLGTBAppearanceSetKey;

static UIVisualEffect *lgtb_createGlassEffect(void) {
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

static BOOL lgtb_isDarkStyle(UITabBar *tabBar) {
    if (@available(iOS 13.0, *)) {
        return tabBar.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    }
    return NO;
}

static void lgtb_clearBarBackground(UITabBar *tabBar) {
    tabBar.translucent = YES;
    tabBar.backgroundColor = [UIColor clearColor];
    tabBar.barTintColor = [UIColor clearColor];
    tabBar.backgroundImage = [[UIImage alloc] init];
    tabBar.shadowImage = [[UIImage alloc] init];

    if (@available(iOS 13.0, *)) {
        if (!objc_getAssociatedObject(tabBar, kLGTBAppearanceSetKey)) {
            objc_setAssociatedObject(tabBar, kLGTBAppearanceSetKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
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
}

static void lgtb_hideOpaqueBackgroundSubviews(UITabBar *tabBar, UIView *shadowContainer) {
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

static void lgtb_applyGlass(UITabBar *tabBar) {
    if (!tabBar.window || CGRectIsEmpty(tabBar.bounds)) return;

    lgtb_clearBarBackground(tabBar);

    UIView *shadowContainer = objc_getAssociatedObject(tabBar, kLGTBShadowViewKey);
    UIVisualEffectView *glassView = objc_getAssociatedObject(tabBar, kLGTBGlassViewKey);

    if (!shadowContainer) {
        shadowContainer = [[UIView alloc] initWithFrame:CGRectZero];
        shadowContainer.userInteractionEnabled = NO;
        shadowContainer.backgroundColor = [UIColor clearColor];
        shadowContainer.layer.shadowOffset = CGSizeMake(0.0, 6.0);
        shadowContainer.layer.shadowRadius = 18.0;

        glassView = [[UIVisualEffectView alloc] initWithEffect:lgtb_createGlassEffect()];
        glassView.userInteractionEnabled = NO;
        glassView.clipsToBounds = YES;
        glassView.layer.borderWidth = 0.75;
        if (@available(iOS 13.0, *)) {
            glassView.layer.cornerCurve = kCACornerCurveContinuous;
            shadowContainer.layer.cornerCurve = kCACornerCurveContinuous;
        }
        [shadowContainer addSubview:glassView];
        [tabBar insertSubview:shadowContainer atIndex:0];

        objc_setAssociatedObject(tabBar, kLGTBShadowViewKey, shadowContainer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(tabBar, kLGTBGlassViewKey, glassView, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    lgtb_hideOpaqueBackgroundSubviews(tabBar, shadowContainer);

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

    CGRect pillFrame;
    if (!CGRectIsNull(buttonsUnion) && buttonsUnion.size.width > 40.0) {
        CGFloat x = MAX(10.0, CGRectGetMinX(buttonsUnion) - 14.0);
        CGFloat maxRight = barW - 10.0;
        CGFloat right = MIN(maxRight, CGRectGetMaxX(buttonsUnion) + 14.0);
        CGFloat w = MAX(0.0, right - x);
        CGFloat h = MIN(MAX(buttonsUnion.size.height + 8.0, 52.0), barH - MAX(bottomInset * 0.25, 0.0));
        CGFloat y = CGRectGetMidY(buttonsUnion) - h * 0.5;
        y = MAX(0.0, MIN(y, barH - h));
        pillFrame = CGRectMake(x, y, w, h);
    } else {
        CGFloat contentH = MAX(barH - bottomInset, 49.0);
        CGFloat h = MIN(56.0, contentH);
        CGFloat y = MAX(0.0, (contentH - h) * 0.5);
        pillFrame = CGRectMake(14.0, y, MAX(0.0, barW - 28.0), h);
    }

    CGFloat radius = pillFrame.size.height * 0.5;
    shadowContainer.frame = pillFrame;
    glassView.frame = shadowContainer.bounds;
    glassView.layer.cornerRadius = radius;

    BOOL isDark = lgtb_isDarkStyle(tabBar);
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

@implementation UITabBar (LiquidGlassTabBar)

- (void)lgtb_layoutSubviews {
    [self lgtb_layoutSubviews];
    lgtb_applyGlass(self);
}

- (void)lgtb_didMoveToWindow {
    [self lgtb_didMoveToWindow];
    lgtb_applyGlass(self);
}

@end

static void lgtb_swizzle(Class cls, SEL origSel, SEL swizSel) {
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
static void lgtb_init(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class cls = [UITabBar class];
        lgtb_swizzle(cls, @selector(layoutSubviews), @selector(lgtb_layoutSubviews));
        lgtb_swizzle(cls, @selector(didMoveToWindow), @selector(lgtb_didMoveToWindow));
    });
}
