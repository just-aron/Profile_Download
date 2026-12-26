#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <objc/runtime.h>

static const void *kPPSInstalledKey = &kPPSInstalledKey;

@interface PPSMediaItem : NSObject
@property (nonatomic, assign) BOOL isVideo;
@property (nonatomic, strong) UIImage *image;
@property (nonatomic, strong) AVAsset *asset;
@property (nonatomic, strong) NSURL *videoURL;
@property (nonatomic, assign) CGSize pixelSize;
@property (nonatomic, assign) double duration;
@end

@implementation PPSMediaItem
@end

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

    NSMutableArray<PPSMediaItem *> *items = [NSMutableArray array];

    PPSMediaItem *videoItem = [self findLargeVideoAtPoint:pt inWindow:window];
    if (videoItem) {
        [items addObject:videoItem];
    }

    UIImage *image = [self findLargeImageAtPoint:pt inWindow:window];
    if (image) {
        PPSMediaItem *imgItem = [[PPSMediaItem alloc] init];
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
    if (![gr.view isKindOfClass:[UIWindow class]]) return;

    UIWindow *window = (UIWindow *)gr.view;
    UIViewController *topVC = [self topViewControllerInWindow:window];
    if (!topVC || [topVC isKindOfClass:[UIAlertController class]]) return;

    NSMutableArray<PPSMediaItem *> *items = [NSMutableArray array];
    NSArray<PPSMediaItem *> *videos = [self collectCandidateVideosInWindow:window maxCount:4];
    [items addObjectsFromArray:videos];

    NSUInteger remaining = (items.count < 8) ? (8 - items.count) : 0;
    if (remaining > 0) {
        NSArray<PPSMediaItem *> *images = [self collectCandidateImageItemsInWindow:window maxCount:remaining];
        [items addObjectsFromArray:images];
    }

    if (items.count == 0) return;

    [self presentActionSheetForItems:items inWindow:window fromController:topVC];
}

#pragma mark - Visibility Helpers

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

- (PPSMediaItem *)videoItemFromPlayerLayer:(AVPlayerLayer *)playerLayer {
    AVPlayer *player = playerLayer.player;
    AVPlayerItem *playerItem = player.currentItem;
    AVAsset *asset = playerItem.asset;
    if (!asset) return nil;

    PPSMediaItem *item = [[PPSMediaItem alloc] init];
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

- (PPSMediaItem *)findLargeVideoAtPoint:(CGPoint)pt inWindow:(UIWindow *)window {
    CGFloat minW = window.bounds.size.width * 0.65;
    CGFloat minH = window.bounds.size.height * 0.30;

    NSMutableArray<AVPlayerLayer *> *layers = [NSMutableArray array];
    [self collectPlayerLayersFromLayer:window.layer intoArray:layers];

    PPSMediaItem *best = nil;
    CGFloat bestArea = 0;

    for (AVPlayerLayer *pl in layers) {
        if (![self isLayerVisible:pl inWindow:window]) continue;
        CGRect rectInWin = [pl convertRect:pl.bounds toLayer:window.layer];
        if (!CGRectContainsPoint(rectInWin, pt)) continue;
        if (rectInWin.size.width < minW || rectInWin.size.height < minH) continue;

        PPSMediaItem *item = [self videoItemFromPlayerLayer:pl];
        if (!item) continue;

        CGFloat area = rectInWin.size.width * rectInWin.size.height;
        if (area >= bestArea) {
            bestArea = area;
            best = item;
        }
    }
    return best;
}

- (NSArray<PPSMediaItem *> *)collectCandidateVideosInWindow:(UIWindow *)window maxCount:(NSUInteger)maxCount {
    NSMutableArray<AVPlayerLayer *> *layers = [NSMutableArray array];
    [self collectPlayerLayersFromLayer:window.layer intoArray:layers];

    NSMutableSet<NSString *> *seenURLs = [NSMutableSet set];
    NSHashTable<AVAsset *> *seenAssets =
        [NSHashTable hashTableWithOptions:NSHashTableObjectPointerPersonality | NSHashTableWeakMemory];
    NSMutableArray<PPSMediaItem *> *results = [NSMutableArray array];

    for (AVPlayerLayer *pl in layers) {
        if (![self isLayerVisible:pl inWindow:window]) continue;
        CGRect rectInWin = [pl convertRect:pl.bounds toLayer:window.layer];
        if (rectInWin.size.width < 40 || rectInWin.size.height < 40) continue;

        PPSMediaItem *item = [self videoItemFromPlayerLayer:pl];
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

- (NSArray<PPSMediaItem *> *)collectCandidateImageItemsInWindow:(UIWindow *)window maxCount:(NSUInteger)maxCount {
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

    NSMutableArray<PPSMediaItem *> *items = [NSMutableArray array];
    NSUInteger limit = MIN(candidates.count, maxCount);
    for (NSUInteger i = 0; i < limit; i++) {
        UIImage *img = candidates[i];
        PPSMediaItem *item = [[PPSMediaItem alloc] init];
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

- (void)presentActionSheetForItems:(NSArray<PPSMediaItem *> *)items
                          inWindow:(UIWindow *)window
                    fromController:(UIViewController *)vc {
    UIAlertController *sheet =
        [UIAlertController alertControllerWithTitle:@"원본 저장"
                                            message:nil
                                     preferredStyle:UIAlertControllerStyleActionSheet];

    __weak typeof(self) weakSelf = self;
    for (PPSMediaItem *item in items) {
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
                                                   @selector(pps_image:didFinishSavingWithError:contextInfo:),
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

#pragma mark - Video Save Pipeline

- (NSString *)newTempMP4Path {
    NSString *name = [NSString stringWithFormat:@"pps_%@.mp4", [NSUUID UUID].UUIDString];
    return [NSTemporaryDirectory() stringByAppendingPathComponent:name];
}

- (void)saveVideoItem:(PPSMediaItem *)item inWindow:(UIWindow *)window {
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
                                                        @selector(pps_video:didFinishSavingWithError:contextInfo:),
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
                                                            @selector(pps_video:didFinishSavingWithError:contextInfo:),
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
    NSURL *outURL = [NSURL fileURLWithPath:tmpPath];
    session.outputURL = outURL;
    session.outputFileType = AVFileTypeMPEG4;
    session.shouldOptimizeForNetworkUse = YES;

    [session exportAsynchronouslyWithCompletionHandler:^{
        if (session.status == AVAssetExportSessionStatusCompleted &&
            UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(tmpPath)) {
            dispatch_async(dispatch_get_main_queue(), ^{
                UISaveVideoAtPathToSavedPhotosAlbum(tmpPath,
                                                    self,
                                                    @selector(pps_video:didFinishSavingWithError:contextInfo:),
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

#pragma mark - Save Callbacks & Toast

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

- (void)pps_video:(NSString *)videoPath
didFinishSavingWithError:(NSError *)error
      contextInfo:(void *)contextInfo {
    if (videoPath.length > 0) {
        [[NSFileManager defaultManager] removeItemAtPath:videoPath error:nil];
    }
    UIWindow *window = nil;
    if (contextInfo) {
        window = (__bridge_transfer UIWindow *)contextInfo;
    }
    NSString *msg = error
        ? [NSString stringWithFormat:@"영상 저장 실패: %@", error.localizedDescription ?: @"알 수 없는 오류"]
        : @"영상이 사진첩에 저장되었습니다";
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
