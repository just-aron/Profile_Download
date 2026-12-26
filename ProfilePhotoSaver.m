#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static const void *kPPSInstalledKey = &kPPSInstalledKey;

@interface PPSManager : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)sharedManager;
- (void)start;
@end

@implementation PPSManager

+ (instancetype)sharedManager {
    static PPSManager *instance = nil;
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

    dispatch_async(dispatch_get_main_queue(), ^{
        [self attachToAllWindows];
    });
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
    if (!window || objc_getAssociatedObject(window, kPPSInstalledKey)) {
        return;
    }
    objc_setAssociatedObject(window, kPPSInstalledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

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

- (void)handleOneFingerLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    if (![gr.view isKindOfClass:[UIWindow class]]) return;

    UIWindow *window = (UIWindow *)gr.view;
    UIViewController *topVC = [self topViewControllerInWindow:window];
    if (!topVC || [topVC isKindOfClass:[UIAlertController class]]) return;

    CGPoint pt = [gr locationInView:window];
    UIView *hitView = [window hitTest:pt withEvent:nil];
    if ([self isOrInsideControl:hitView]) return;

    UIImage *targetImage = [self findLargeImageAtPoint:pt inWindow:window];
    if (!targetImage) return;

    [self presentActionSheetForImages:@[targetImage] inWindow:window fromController:topVC];
}

- (void)handleTwoFingerLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    if (![gr.view isKindOfClass:[UIWindow class]]) return;

    UIWindow *window = (UIWindow *)gr.view;
    UIViewController *topVC = [self topViewControllerInWindow:window];
    if (!topVC || [topVC isKindOfClass:[UIAlertController class]]) return;

    NSArray<UIImage *> *images = [self collectCandidateImagesInWindow:window maxCount:6];
    if (images.count == 0) return;

    [self presentActionSheetForImages:images inWindow:window fromController:topVC];
}

#pragma mark - Image Discovery

- (BOOL)isOrInsideControl:(UIView *)view {
    UIView *cur = view;
    while (cur) {
        if ([cur isKindOfClass:[UIControl class]]) {
            return YES;
        }
        cur = cur.superview;
    }
    return NO;
}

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

- (NSArray<UIImage *> *)collectCandidateImagesInWindow:(UIWindow *)window maxCount:(NSUInteger)maxCount {
    NSMutableArray<UIImageView *> *imageViews = [NSMutableArray array];
    [self collectImageViewsFromView:window intoArray:imageViews];

    NSHashTable<UIImage *> *seen = [NSHashTable hashTableWithOptions:NSHashTableObjectPointerPersonality | NSHashTableWeakMemory];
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

    if (candidates.count > maxCount) {
        return [candidates subarrayWithRange:NSMakeRange(0, maxCount)];
    }
    return candidates;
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

- (UIViewController *)topViewControllerInWindow:(UIWindow *)window {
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

- (void)presentActionSheetForImages:(NSArray<UIImage *> *)images
                           inWindow:(UIWindow *)window
                     fromController:(UIViewController *)vc {
    UIAlertController *sheet =
        [UIAlertController alertControllerWithTitle:@"이미지 원본 저장"
                                            message:nil
                                     preferredStyle:UIAlertControllerStyleActionSheet];

    __weak typeof(self) weakSelf = self;
    for (UIImage *img in images) {
        CGSize px = [self pixelSizeOfImage:img];
        NSString *title = [NSString stringWithFormat:@"원본 저장 (%ld×%ld)",
                           (long)llround(px.width), (long)llround(px.height)];
        UIAlertAction *action =
            [UIAlertAction actionWithTitle:title
                                     style:UIAlertActionStyleDefault
                                   handler:^(UIAlertAction * _Nonnull act) {
                __strong typeof(weakSelf) strongSelf = weakSelf;
                if (!strongSelf) return;
                UIImageWriteToSavedPhotosAlbum(img,
                                               strongSelf,
                                               @selector(pps_image:didFinishSavingWithError:contextInfo:),
                                               (__bridge_retained void *)window);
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

- (void)pps_image:(UIImage *)image
didFinishSavingWithError:(NSError *)error
      contextInfo:(void *)contextInfo {
    UIWindow *window = nil;
    if (contextInfo) {
        window = (__bridge_transfer UIWindow *)contextInfo;
    }
    NSString *msg = error
        ? [NSString stringWithFormat:@"저장 실패: %@", error.localizedDescription ?: @"알 수 없는 오류"]
        : @"사진첩에 저장되었습니다";
    BOOL isError = (error != nil);

    dispatch_async(dispatch_get_main_queue(), ^{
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

__attribute__((constructor))
static void pps_init(void) {
    [[PPSManager sharedManager] start];
}
