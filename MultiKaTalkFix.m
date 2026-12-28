#import <Foundation/Foundation.h>
#import <Intents/Intents.h>
#import <Security/Security.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import <pthread.h>
#import "fishhook.h"

static OSStatus (*orig_SecItemCopyMatching)(CFDictionaryRef query, CFTypeRef *result);
static OSStatus (*orig_SecItemAdd)(CFDictionaryRef attributes, CFTypeRef *result);
static OSStatus (*orig_SecItemUpdate)(CFDictionaryRef query, CFDictionaryRef attributesToUpdate);
static OSStatus (*orig_SecItemDelete)(CFDictionaryRef query);

static NSString *gAppKeychainAccessGroup = nil;
static pthread_mutex_t gAccessGroupLock = PTHREAD_MUTEX_INITIALIZER;

static NSString *resolveCurrentAccessGroup(void) {
    pthread_mutex_lock(&gAccessGroupLock);
    if (gAppKeychainAccessGroup.length > 0) {
        NSString *cached = gAppKeychainAccessGroup;
        pthread_mutex_unlock(&gAccessGroupLock);
        return cached;
    }

    NSDictionary *probe = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrAccount: @"mkf_probe_account",
        (__bridge id)kSecAttrService: @"mkf_probe_service",
        (__bridge id)kSecReturnAttributes: @YES,
    };

    if (orig_SecItemDelete) {
        orig_SecItemDelete((__bridge CFDictionaryRef)probe);
    }

    CFTypeRef added = NULL;
    OSStatus addStatus = orig_SecItemAdd
        ? orig_SecItemAdd((__bridge CFDictionaryRef)probe, &added)
        : errSecUnimplemented;

    NSString *resolved = nil;
    if (addStatus == errSecSuccess && added && CFGetTypeID(added) == CFDictionaryGetTypeID()) {
        NSDictionary *attrs = (__bridge NSDictionary *)added;
        id grp = attrs[(__bridge id)kSecAttrAccessGroup];
        if ([grp isKindOfClass:[NSString class]] && ((NSString *)grp).length > 0) {
            resolved = [grp copy];
        }
    } else if (orig_SecItemCopyMatching) {
        CFTypeRef matched = NULL;
        if (orig_SecItemCopyMatching((__bridge CFDictionaryRef)probe, &matched) == errSecSuccess &&
            matched && CFGetTypeID(matched) == CFDictionaryGetTypeID()) {
            NSDictionary *attrs = (__bridge NSDictionary *)matched;
            id grp = attrs[(__bridge id)kSecAttrAccessGroup];
            if ([grp isKindOfClass:[NSString class]] && ((NSString *)grp).length > 0) {
                resolved = [grp copy];
            }
        }
        if (matched) CFRelease(matched);
    }

    if (added) CFRelease(added);
    if (orig_SecItemDelete) {
        orig_SecItemDelete((__bridge CFDictionaryRef)probe);
    }

    if (resolved.length > 0) {
        gAppKeychainAccessGroup = resolved;
    }
    pthread_mutex_unlock(&gAccessGroupLock);
    return gAppKeychainAccessGroup;
}

static NSString *mkf_rewriteStaleFakeGroupString(NSString *str, NSString *currentHome) {
    if (![str isKindOfClass:[NSString class]] || str.length == 0 || currentHome.length == 0) {
        return str;
    }
    NSString *marker = @"/Documents/FakeGroupContainers/";
    NSRange r = [str rangeOfString:marker];
    if (r.location == NSNotFound) return str;

    NSString *suffix = [str substringFromIndex:r.location];
    NSString *candidate = [str hasPrefix:@"file://"]
        ? [NSString stringWithFormat:@"file://%@%@", currentHome, suffix]
        : [currentHome stringByAppendingString:suffix];
    return [candidate isEqualToString:str] ? str : candidate;
}

static id mkf_healValue(id val, NSString *currentHome, BOOL *didChange) {
    if ([val isKindOfClass:[NSString class]]) {
        NSString *fixed = mkf_rewriteStaleFakeGroupString((NSString *)val, currentHome);
        if (fixed != val) {
            *didChange = YES;
            return fixed;
        }
        return val;
    }
    if ([val isKindOfClass:[NSArray class]]) {
        NSArray *arr = (NSArray *)val;
        BOOL localChange = NO;
        NSMutableArray *out = [NSMutableArray arrayWithCapacity:arr.count];
        for (id elem in arr) {
            if ([elem isKindOfClass:[NSString class]]) {
                NSString *fixed = mkf_rewriteStaleFakeGroupString((NSString *)elem, currentHome);
                if (fixed != elem) localChange = YES;
                [out addObject:fixed];
            } else {
                [out addObject:elem];
            }
        }
        if (localChange) {
            *didChange = YES;
            return out;
        }
        return val;
    }
    if ([val isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)val;
        BOOL localChange = NO;
        NSMutableDictionary *out = [NSMutableDictionary dictionaryWithCapacity:dict.count];
        for (id k in dict) {
            id v = dict[k];
            if ([v isKindOfClass:[NSString class]]) {
                NSString *fixed = mkf_rewriteStaleFakeGroupString((NSString *)v, currentHome);
                if (fixed != v) localChange = YES;
                out[k] = fixed;
            } else {
                out[k] = v;
            }
        }
        if (localChange) {
            *didChange = YES;
            return out;
        }
        return val;
    }
    return val;
}

static pthread_mutex_t gHealLock = PTHREAD_MUTEX_INITIALIZER;
static NSMutableSet<NSString *> *gHealedSuites = nil;

static void mkf_healStalePathsInDefaults(NSUserDefaults *ud, NSString *suiteKey) {
    if (!ud || suiteKey.length == 0) return;
    pthread_mutex_lock(&gHealLock);
    if (!gHealedSuites) gHealedSuites = [NSMutableSet set];
    if ([gHealedSuites containsObject:suiteKey]) {
        pthread_mutex_unlock(&gHealLock);
        return;
    }
    [gHealedSuites addObject:suiteKey];
    pthread_mutex_unlock(&gHealLock);

    NSString *currentHome = NSHomeDirectory();
    if (currentHome.length == 0) return;

    NSDictionary *all = [ud dictionaryRepresentation];
    for (NSString *key in all) {
        id orig = all[key];
        BOOL changed = NO;
        id fixed = mkf_healValue(orig, currentHome, &changed);
        if (changed) {
            [ud setObject:fixed forKey:key];
        }
    }
}

static CFDictionaryRef copyRewrittenSecDictionary(CFDictionaryRef dict) {
    if (!dict) return NULL;

    NSString *targetGroup = resolveCurrentAccessGroup();
    if (!targetGroup.length || !CFDictionaryContainsKey(dict, kSecAttrAccessGroup)) {
        return (CFDictionaryRef)CFRetain(dict);
    }

    CFMutableDictionaryRef mutable = CFDictionaryCreateMutableCopy(kCFAllocatorDefault, 0, dict);
    if (!mutable) {
        return (CFDictionaryRef)CFRetain(dict);
    }

    CFDictionarySetValue(mutable, kSecAttrAccessGroup, (__bridge const void *)targetGroup);
    return mutable;
}

static OSStatus hook_SecItemCopyMatching(CFDictionaryRef query, CFTypeRef *result) {
    if (!orig_SecItemCopyMatching) return errSecUnimplemented;
    CFDictionaryRef fixed = copyRewrittenSecDictionary(query);
    OSStatus status = orig_SecItemCopyMatching(fixed ?: query, result);
    if (fixed) CFRelease(fixed);
    return status;
}

static OSStatus hook_SecItemAdd(CFDictionaryRef attributes, CFTypeRef *result) {
    if (!orig_SecItemAdd) return errSecUnimplemented;
    CFDictionaryRef fixed = copyRewrittenSecDictionary(attributes);
    OSStatus status = orig_SecItemAdd(fixed ?: attributes, result);
    if (fixed) CFRelease(fixed);
    return status;
}

static OSStatus hook_SecItemUpdate(CFDictionaryRef query, CFDictionaryRef attributesToUpdate) {
    if (!orig_SecItemUpdate) return errSecUnimplemented;
    CFDictionaryRef fixedQuery = copyRewrittenSecDictionary(query);
    CFDictionaryRef fixedAttrs = copyRewrittenSecDictionary(attributesToUpdate);
    OSStatus status = orig_SecItemUpdate(fixedQuery ?: query, fixedAttrs ?: attributesToUpdate);
    if (fixedQuery) CFRelease(fixedQuery);
    if (fixedAttrs) CFRelease(fixedAttrs);
    return status;
}

static OSStatus hook_SecItemDelete(CFDictionaryRef query) {
    if (!orig_SecItemDelete) return errSecUnimplemented;
    CFDictionaryRef fixed = copyRewrittenSecDictionary(query);
    OSStatus status = orig_SecItemDelete(fixed ?: query);
    if (fixed) CFRelease(fixed);
    return status;
}

static BOOL mkf_dirHasLegacyNonGroupEntries(NSFileManager *fm, NSString *basePath) {
    NSArray<NSString *> *entries = [fm contentsOfDirectoryAtPath:basePath error:nil];
    for (NSString *entry in entries) {
        if ([entry hasPrefix:@"."] || [entry hasPrefix:@"group."]) continue;
        return YES;
    }
    return NO;
}

@implementation NSFileManager (MKFAppGroup)

- (NSURL *)mkf_containerURLForSecurityApplicationGroupIdentifier:(NSString *)groupIdentifier {
    if (!groupIdentifier.length) {
        return [self mkf_containerURLForSecurityApplicationGroupIdentifier:groupIdentifier];
    }

    NSString *sanitized = [[groupIdentifier stringByReplacingOccurrencesOfString:@"/" withString:@"_"]
                           stringByReplacingOccurrencesOfString:@".." withString:@"_"];
    NSString *base = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/FakeGroupContainers"];
    BOOL useLegacyRoot = mkf_dirHasLegacyNonGroupEntries(self, base);
    NSString *targetPath = useLegacyRoot ? base : [base stringByAppendingPathComponent:sanitized];
    NSURL *targetURL = [NSURL fileURLWithPath:targetPath isDirectory:YES];

    if (!useLegacyRoot) {
        NSURL *origURL = [self mkf_containerURLForSecurityApplicationGroupIdentifier:groupIdentifier];
        if (origURL.path.length > 0 &&
            ![self fileExistsAtPath:targetPath] &&
            [self isWritableFileAtPath:origURL.path]) {
            return origURL;
        }
    }

    if (![self fileExistsAtPath:targetPath]) {
        [self createDirectoryAtURL:targetURL withIntermediateDirectories:YES attributes:nil error:nil];
    }
    for (NSString *sub in @[@"Library/Caches", @"Library/Preferences", @"Library/Application Support", @"Documents", @"tmp"]) {
        NSString *subPath = [targetPath stringByAppendingPathComponent:sub];
        if (![self fileExistsAtPath:subPath]) {
            [self createDirectoryAtPath:subPath withIntermediateDirectories:YES attributes:nil error:nil];
        }
    }
    return targetURL;
}

@end

@implementation NSURLSessionConfiguration (MKFAppGroup)

- (void)mkf_setSharedContainerIdentifier:(NSString *)identifier {
    if (identifier.length && [identifier hasPrefix:@"group."]) {
        [self mkf_setSharedContainerIdentifier:nil];
        return;
    }
    [self mkf_setSharedContainerIdentifier:identifier];
}

@end

@implementation NSUserDefaults (MKFAppGroup)

- (instancetype)initWithMKFSuiteName:(NSString *)suitename {
    if (suitename.length && [suitename hasPrefix:@"group."]) {
        NSString *bundleID = [NSBundle mainBundle].bundleIdentifier ?: @"app.sideload";
        NSString *localSuite = [NSString stringWithFormat:@"%@.fakegroup.%@", bundleID, suitename];
        NSUserDefaults *ud = [self initWithMKFSuiteName:localSuite];
        if (ud) {
            mkf_healStalePathsInDefaults(ud, localSuite);
        }
        return ud;
    }
    return [self initWithMKFSuiteName:suitename];
}

@end

@implementation INPreferences (MKFSiri)

+ (INSiriAuthorizationStatus)mkf_siriAuthorizationStatus {
    return INSiriAuthorizationStatusDenied;
}

@end

static void exchangeInstanceMethod(Class cls, SEL originalSel, SEL swizzledSel) {
    if (!cls) return;
    Method originalMethod = class_getInstanceMethod(cls, originalSel);
    Method swizzledMethod = class_getInstanceMethod(cls, swizzledSel);
    if (!originalMethod || !swizzledMethod) return;
    method_exchangeImplementations(originalMethod, swizzledMethod);
}

static void exchangeClassMethod(Class cls, SEL originalSel, SEL swizzledSel) {
    if (!cls) return;
    Method originalMethod = class_getClassMethod(cls, originalSel);
    Method swizzledMethod = class_getClassMethod(cls, swizzledSel);
    if (!originalMethod || !swizzledMethod) return;
    method_exchangeImplementations(originalMethod, swizzledMethod);
}

__attribute__((constructor))
static void MultiKaTalkFixInit(void) {
    orig_SecItemCopyMatching = dlsym(RTLD_DEFAULT, "SecItemCopyMatching");
    orig_SecItemAdd          = dlsym(RTLD_DEFAULT, "SecItemAdd");
    orig_SecItemUpdate       = dlsym(RTLD_DEFAULT, "SecItemUpdate");
    orig_SecItemDelete       = dlsym(RTLD_DEFAULT, "SecItemDelete");

    struct rebinding rebindings[] = {
        {"SecItemCopyMatching", (void *)hook_SecItemCopyMatching, NULL},
        {"SecItemAdd",          (void *)hook_SecItemAdd,          NULL},
        {"SecItemUpdate",       (void *)hook_SecItemUpdate,       NULL},
        {"SecItemDelete",       (void *)hook_SecItemDelete,       NULL},
    };
    rebind_symbols(rebindings, sizeof(rebindings) / sizeof(rebindings[0]));

    exchangeInstanceMethod([NSFileManager class],
                           @selector(containerURLForSecurityApplicationGroupIdentifier:),
                           @selector(mkf_containerURLForSecurityApplicationGroupIdentifier:));

    exchangeInstanceMethod([NSUserDefaults class],
                           @selector(initWithSuiteName:),
                           @selector(initWithMKFSuiteName:));

    exchangeInstanceMethod([NSURLSessionConfiguration class],
                           @selector(setSharedContainerIdentifier:),
                           @selector(mkf_setSharedContainerIdentifier:));

    Class inPreferences = NSClassFromString(@"INPreferences");
    if (inPreferences) {
        exchangeClassMethod(inPreferences,
                            @selector(siriAuthorizationStatus),
                            @selector(mkf_siriAuthorizationStatus));
    }

    dispatch_async(dispatch_get_main_queue(), ^{
        mkf_healStalePathsInDefaults([NSUserDefaults standardUserDefaults], @"__standard__");
    });

    NSLog(@"[MultiKaTalkFix] Loaded (Keychain + AppGroup + AppGroupUserDefaults + Siri)");
}
