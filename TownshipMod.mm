#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <stdint.h>
#import <string.h>
#import <unistd.h>

// ============================================================================
// Township (梦想城镇) v41.0.0 (com.playrix.township-ios)
// All-in-One Ultra Anti-Ban & Multi-Slot Save Manager Floating Menu (v5.2)
// Stealth Dylib Name: libCoreMetrics.dylib
//
// v5.2 Critical Multi-Slot Fixes (Reverse-Engineered & Verified):
//   1. Removed unsafe UIKit-thread direct C++ GameInfo::SaveGame call that could
//      crash before writing pending.plist; now writes & verifies pending.plist FIRST.
//   2. Full Library root sweep: backs up, wipes & restores Library/Saves (M3GameInfo.db),
//      Library/Write (DeviceID 4th store / engine write dir), Library/Caches/Saves,
//      Library/Cookies, Library/HTTPStorages, Library/WebKit, plus Documents/,
//      Library/Application Support/ (preserving Updates/Assets!), and ALL NSUserDefaults
//      suite domains in cfprefsd.
//   3. Exact Keychain persistent-ref deletion + class-wide fallback (wipes DeviceID &
//      UniqueDeviceIdentifier cleanly) + per-slot IDFV & IDFA & GameCenter isolation.
//   4. Displays live last-commit diagnostic receipt directly in the Saves tab.
// ============================================================================

static constexpr uintptr_t kVA_GameInfo        = 0x107CE5958ULL;
static constexpr uintptr_t kVA_GameInfoMap     = 0x107CE5998ULL;
static constexpr uintptr_t kVA_GetInt          = 0x1020B225CULL;
static constexpr uintptr_t kVA_SetInt          = 0x1020B2ECCULL;
static constexpr uintptr_t kVA_SetBool         = 0x1020B3014ULL;
static constexpr uintptr_t kVA_RemoveKey       = 0x1020B3430ULL;
static constexpr uintptr_t kVA_GetLevel        = 0x1033D1D34ULL;
static constexpr uintptr_t kVA_UpdateCashGHash = 0x10326C29CULL;
static constexpr uintptr_t kVA_CheaterFlags    = 0x107C6B548ULL;
static constexpr uintptr_t kVA_FlagTable       = 0x107D36000ULL;
static constexpr int64_t   kShadowXorKey       = 0x1E5D6A06LL;

enum CMFlagIndex : NSInteger {
    kFlagSpendCash     = 0,  // 绿钞免扣/反加 (受 Flag #9 控制)
    kFlagSpendCoins    = 1,  // 金币免扣/反加 (受 Flag #9 控制)
    kFlagSpendEvent    = 2,  // 活动/赛舟/通行证币免扣/反加
    kFlagBarnProdNoDec = 3,  // 仓库商品/农作物消耗不减
    kFlagBarnMatNoDec  = 4,  // 建材/扩地/矿井工具消耗不减
    kFlagBypassAC      = 5,  // 深度防封禁护盾 (默认 ON)
    kFlagUnlimBarn     = 6,  // 无限仓库容量 (9,999,999)
    kFlagInfLives      = 7,  // 三消/小游戏体力不减
    kFlagGain10x       = 8,  // 金币与绿钞获取 10 倍
    kFlagSafeZeroSpend = 9,  // 防封 0 消耗模式 (默认 ON: 不扣不暴涨; OFF: 反加)
    kFlagFreeShop      = 10, // 无视余额 0 元购 / 免费秒加速 (不污染存档)
    kFlagInfMoves      = 11, // 三消无限步数 (不卡过关结算)
    kFlagFreeBoosters  = 12, // 三消道具无限免费 (锤子/手套/十字锤/大锤)
    kFlagInfExpEnergy  = 13, // 探险活动无限能量 (0 能量可砍障碍)
    kFlagExpMult       = 14, // 经验倍率值: 1 / 2 / 5 / 10 (默认 1)
    kFlagUnlimPop      = 15, // 城镇人口上限解锁 (999,999)
    kFlagCount         = 16,
};

using FnGetInt          = int64_t (*)(void *map, const char *key, int64_t defaultVal);
using FnSetInt          = void (*)(void *map, const char *key, int64_t value);
using FnSetBool         = void (*)(void *map, const char *key, bool value);
using FnRemoveKey       = void (*)(void *map, const char *key);
using FnGetLevel        = int32_t (*)(void *gameInfo);
using FnUpdateCashGHash = void (*)(int32_t cash);

static inline uintptr_t MainImageSlide(void) {
    static uintptr_t slide = 0;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        uint32_t count = _dyld_image_count();
        for (uint32_t i = 0; i < count; i++) {
            const struct mach_header *mh = _dyld_get_image_header(i);
            if (mh && mh->filetype == MH_EXECUTE) {
                slide = (uintptr_t)_dyld_get_image_vmaddr_slide(i);
                return;
            }
        }
        slide = (uintptr_t)_dyld_get_image_vmaddr_slide(0);
    });
    return slide;
}

static inline volatile uint8_t *FlagTablePtr(void) {
    return (volatile uint8_t *)(MainImageSlide() + kVA_FlagTable);
}

static inline void *GameInfoPtr(void) {
    return (void *)(MainImageSlide() + kVA_GameInfo);
}

static inline void *GameInfoMapPtr(void) {
    return (void *)(MainImageSlide() + kVA_GameInfoMap);
}

static inline BOOL CMIsGameLoaded(void) {
    uint8_t *gi = (uint8_t *)GameInfoPtr();
    return gi && gi[0x98D] != 0;
}

static inline int64_t CMGetInt(const char *key) {
    FnGetInt fn = (FnGetInt)(MainImageSlide() + kVA_GetInt);
    return fn(GameInfoMapPtr(), key, 0);
}

static inline void CMSetInt(const char *key, int64_t val) {
    FnSetInt fn = (FnSetInt)(MainImageSlide() + kVA_SetInt);
    fn(GameInfoMapPtr(), key, val);
}

static inline void CMSetBool(const char *key, bool val) {
    FnSetBool fn = (FnSetBool)(MainImageSlide() + kVA_SetBool);
    fn(GameInfoMapPtr(), key, val);
}

static inline void CMRemoveKey(const char *key) {
    FnRemoveKey fn = (FnRemoveKey)(MainImageSlide() + kVA_RemoveKey);
    fn(GameInfoMapPtr(), key);
}

static inline int32_t CMGetLevel(void) {
    FnGetLevel fn = (FnGetLevel)(MainImageSlide() + kVA_GetLevel);
    return fn(GameInfoPtr());
}

static inline void CMUpdateCashGHash(int32_t cash) {
    FnUpdateCashGHash fn = (FnUpdateCashGHash)(MainImageSlide() + kVA_UpdateCashGHash);
    fn(cash);
}

struct CMShadowPair {
    const char *key;
    const char *shadow;
};

static const CMShadowPair kShadowPairs[] = {
    {"BronzeBullionCounter",   "sbbcx"},
    {"PlatinumBullionCounter", "spbcx"},
    {"m1",                     "sm1x"},
    {"m2",                     "sm2x"},
    {"m3",                     "sm3x"},
    {"zoo_level",              "szlx"},
    {"experience",             "sexpx"},
};

static inline void CMSyncShadowIfNeeded(const char *key, int64_t val) {
    const size_t n = sizeof(kShadowPairs) / sizeof(kShadowPairs[0]);
    for (size_t i = 0; i < n; i++) {
        if (strcmp(key, kShadowPairs[i].key) == 0) {
            CMSetInt(kShadowPairs[i].shadow, val ^ kShadowXorKey);
            return;
        }
    }
}

static inline void CMSyncAllShadows(void) {
    const size_t n = sizeof(kShadowPairs) / sizeof(kShadowPairs[0]);
    for (size_t i = 0; i < n; i++) {
        int64_t v = CMGetInt(kShadowPairs[i].key);
        CMSetInt(kShadowPairs[i].shadow, v ^ kShadowXorKey);
    }
}

static inline void CMRebalanceCashLedger(int64_t cashNow) {
    if (cashNow < 0) cashNow = 0;
    int64_t earned = CMGetInt("earnedCash");
    int64_t spent  = CMGetInt("spentCash");
    if (spent < 0) spent = 0;
    int64_t minEarned = cashNow + spent;
    if (earned < minEarned) {
        CMSetInt("earnedCash", minEarned);
    }
    CMUpdateCashGHash((int32_t)cashNow);
}

static inline void CMDeepSanitizeCheaterSave(void) {
    volatile uint8_t *cf = (volatile uint8_t *)(MainImageSlide() + kVA_CheaterFlags);
    cf[0] = 0;
    cf[1] = 0;
    cf[2] = 0;

    static const char *kDirtyKeys[] = {
        "CCSecret", "CCSecretB", "CCSecretC", "CCSecretI", "CCSecretM",
        "CCSecretV", "CCSecretX", "CCSecretRF", "CCSecretInstall", "CCSecretApps",
        "CCSecretAndroidI", "CCSecretAndroidS",
        "CeReas", "ServerCeReas", "XHashCh",
        "Banned", "BannedFromServer", "ChRegataCalcFlag", "VFCounter",
        "trchecked", "trchecked2", "trchecked3",
        "cheater", "cheater_reason", "cheater_status_source",
        "isHardCheater", "isSoftCheater", "localCheaterType", "serverCheaterType",
    };
    const size_t n = sizeof(kDirtyKeys) / sizeof(kDirtyKeys[0]);
    for (size_t i = 0; i < n; i++) {
        CMRemoveKey(kDirtyKeys[i]);
    }

    CMSetBool("NotCheaterCloud", true);
    CMRebalanceCashLedger(CMGetInt("moneyCash"));
    CMSyncAllShadows();
}

static inline int64_t CMApplyValue(const char *key, int64_t amount, BOOL setMode) {
    int64_t oldVal = CMGetInt(key);
    int64_t next = setMode ? amount : (oldVal + amount);
    if (next < 0) next = 0;
    CMSetInt(key, next);
    CMSyncShadowIfNeeded(key, next);
    if (strcmp(key, "moneyCash") == 0) {
        int64_t delta = next - oldVal;
        if (delta > 0) {
            CMSetInt("earnedCash", CMGetInt("earnedCash") + delta);
        }
        CMRebalanceCashLedger(next);
    }
    return next;
}

// ============================================================================
// Multi-Slot Save Manager & Per-Slot Identity Isolation (v5.2)
//
// Isolated storage root (never wiped):
//   <AppContainer>/Library/CMProfiles/
//     ├── manifest.plist          (activeSlotId, slots metadata, lastCommitLog)
//     ├── mod_prefs.plist         (16 mod toggle bytes, persists across slot switch)
//     ├── pending.plist           (two-phase next-launch atomic transaction)
//     └── slots/<slotId>/
//           ├── Documents/        (GameInfo.xml, .bak, .sync.tmp, obfuscated saves)
//           ├── LibraryExtra/     (Library/Saves [M3GameInfo.db], Library/Write, Cookies, HTTPStorages, ...)
//           ├── AppSupport/       (Application Support excluding Updates/Assets)
//           ├── Preferences/      (all *.plist + cfprefsd domain snapshots)
//           ├── domains.plist     (all cfprefsd persistent domains)
//           ├── Caches/           (Caches/Saves unconditionally + <=25MB caches)
//           └── keychain.plist    (sanitized private Keychain items)
// ============================================================================

static NSString *gActiveVirtualIDFV = nil;
static NSString *gActiveVirtualIDFA = nil;
static BOOL      gActiveIsolateGC   = NO;

static IMP gOrigIDFVIMP = NULL;
static NSUUID *CM_Swizzled_identifierForVendor(id self, SEL _cmd) {
    if (gActiveVirtualIDFV.length > 0) {
        NSUUID *u = [[NSUUID alloc] initWithUUIDString:gActiveVirtualIDFV];
        if (u) return u;
    }
    if (gOrigIDFVIMP) {
        return ((NSUUID *(*)(id, SEL))gOrigIDFVIMP)(self, _cmd);
    }
    return nil;
}

static IMP gOrigIDFAIMP = NULL;
static NSUUID *CM_Swizzled_advertisingIdentifier(id self, SEL _cmd) {
    if (gActiveVirtualIDFA.length > 0) {
        NSUUID *u = [[NSUUID alloc] initWithUUIDString:gActiveVirtualIDFA];
        if (u) return u;
    }
    if (gOrigIDFAIMP) {
        return ((NSUUID *(*)(id, SEL))gOrigIDFAIMP)(self, _cmd);
    }
    return nil;
}

static IMP gOrigGCIsAuthIMP = NULL;
static BOOL CM_Swizzled_GC_isAuthenticated(id self, SEL _cmd) {
    if (gActiveIsolateGC) return NO;
    if (gOrigGCIsAuthIMP) {
        return ((BOOL (*)(id, SEL))gOrigGCIsAuthIMP)(self, _cmd);
    }
    return NO;
}

static IMP gOrigGCSetAuthHandlerIMP = NULL;
static void CM_Swizzled_GC_setAuthenticateHandler(id self, SEL _cmd, id handler) {
    if (gActiveIsolateGC) {
        if (handler) {
            void (^blk)(UIViewController *, NSError *) = (void (^)(UIViewController *, NSError *))handler;
            NSError *err = [NSError errorWithDomain:@"GKErrorDomain" code:2 userInfo:nil];
            dispatch_async(dispatch_get_main_queue(), ^{
                blk(nil, err);
            });
        }
        return;
    }
    if (gOrigGCSetAuthHandlerIMP) {
        ((void (*)(id, SEL, id))gOrigGCSetAuthHandlerIMP)(self, _cmd, handler);
    }
}

static void CMInstallIdentityHooks(NSString *virtualIDFV, NSString *virtualIDFA, BOOL isolateGC) {
    gActiveVirtualIDFV = (virtualIDFV.length > 0) ? [virtualIDFV copy] : nil;
    gActiveVirtualIDFA = (virtualIDFA.length > 0) ? [virtualIDFA copy] : nil;
    gActiveIsolateGC   = isolateGC;

    static dispatch_once_t idfvOnce;
    dispatch_once(&idfvOnce, ^{
        Method m = class_getInstanceMethod([UIDevice class], @selector(identifierForVendor));
        if (m) {
            gOrigIDFVIMP = method_setImplementation(m, (IMP)CM_Swizzled_identifierForVendor);
        }
    });

    if (gActiveVirtualIDFA.length > 0) {
        static dispatch_once_t idfaOnce;
        dispatch_once(&idfaOnce, ^{
            Class asCls = NSClassFromString(@"ASIdentifierManager");
            if (!asCls) {
                dlopen("/System/Library/Frameworks/AdSupport.framework/AdSupport", RTLD_LAZY);
                asCls = NSClassFromString(@"ASIdentifierManager");
            }
            if (asCls) {
                Method mIdfa = class_getInstanceMethod(asCls, NSSelectorFromString(@"advertisingIdentifier"));
                if (mIdfa) {
                    gOrigIDFAIMP = method_setImplementation(mIdfa, (IMP)CM_Swizzled_advertisingIdentifier);
                }
            }
        });
    }

    if (isolateGC) {
        static dispatch_once_t gcOnce;
        dispatch_once(&gcOnce, ^{
            Class gkCls = NSClassFromString(@"GKLocalPlayer");
            if (!gkCls) {
                dlopen("/System/Library/Frameworks/GameKit.framework/GameKit", RTLD_LAZY);
                gkCls = NSClassFromString(@"GKLocalPlayer");
            }
            if (gkCls) {
                Method mAuth = class_getInstanceMethod(gkCls, NSSelectorFromString(@"isAuthenticated"));
                if (mAuth) {
                    gOrigGCIsAuthIMP = method_setImplementation(mAuth, (IMP)CM_Swizzled_GC_isAuthenticated);
                }
                Method mSetH = class_getInstanceMethod(gkCls, NSSelectorFromString(@"setAuthenticateHandler:"));
                if (mSetH) {
                    gOrigGCSetAuthHandlerIMP = method_setImplementation(mSetH, (IMP)CM_Swizzled_GC_setAuthenticateHandler);
                }
            }
        });
    }
}

@interface CMProfileManager : NSObject
+ (instancetype)shared;
- (NSString *)profilesRootDir;
- (NSString *)modPrefsPath;
- (void)bootstrapAndCommitPendingOnLaunch;
- (NSMutableDictionary *)loadManifest;
- (void)saveManifest:(NSDictionary *)manifest;
- (NSString *)activeSlotId;
- (NSDictionary *)activeSlotDict;
- (NSArray<NSDictionary *> *)allSlots;
- (NSString *)lastCommitLog;
- (BOOL)defaultIsolateGC;
- (void)setDefaultIsolateGC:(BOOL)val;
- (void)updateActiveSlotStatsWithLevel:(int32_t)lvl coins:(int64_t)coins cash:(int64_t)cash;
- (BOOL)backupCurrentLiveStateToSlot:(NSString *)slotId;
- (BOOL)scheduleNewGameWithName:(NSString *)name isolateGC:(BOOL)isolateGC;
- (BOOL)scheduleSwitchToSlot:(NSString *)targetSlotId;
- (BOOL)scheduleCloneCurrentWithName:(NSString *)name isolateGC:(BOOL)isolateGC;
- (BOOL)renameSlot:(NSString *)slotId toName:(NSString *)newName;
- (BOOL)toggleIsolateGCForSlot:(NSString *)slotId;
- (BOOL)deleteSlot:(NSString *)slotId;
@end

@implementation CMProfileManager

+ (instancetype)shared {
    static CMProfileManager *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[CMProfileManager alloc] init];
    });
    return inst;
}

- (NSString *)homeDir        { return NSHomeDirectory(); }
- (NSString *)documentsDir   { return [[self homeDir] stringByAppendingPathComponent:@"Documents"]; }
- (NSString *)libraryDir     { return [[self homeDir] stringByAppendingPathComponent:@"Library"]; }
- (NSString *)appSupportDir  { return [[self libraryDir] stringByAppendingPathComponent:@"Application Support"]; }
- (NSString *)preferencesDir { return [[self libraryDir] stringByAppendingPathComponent:@"Preferences"]; }
- (NSString *)cachesDir      { return [[self libraryDir] stringByAppendingPathComponent:@"Caches"]; }
- (NSString *)tmpDir         { return [[self homeDir] stringByAppendingPathComponent:@"tmp"]; }

- (NSString *)profilesRootDir {
    NSString *dir = [[self libraryDir] stringByAppendingPathComponent:@"CMProfiles"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    return dir;
}

- (NSString *)slotsRootDir {
    NSString *dir = [[self profilesRootDir] stringByAppendingPathComponent:@"slots"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    return dir;
}

- (NSString *)slotDirForId:(NSString *)slotId {
    return [[self slotsRootDir] stringByAppendingPathComponent:slotId];
}

- (NSString *)manifestPath { return [[self profilesRootDir] stringByAppendingPathComponent:@"manifest.plist"]; }
- (NSString *)pendingPath  { return [[self profilesRootDir] stringByAppendingPathComponent:@"pending.plist"]; }
- (NSString *)modPrefsPath { return [[self profilesRootDir] stringByAppendingPathComponent:@"mod_prefs.plist"]; }

- (BOOL)writePlist:(id)obj toPath:(NSString *)path {
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:obj
                                                              format:NSPropertyListBinaryFormat_v1_0
                                                             options:0
                                                               error:nil];
    if (!data) return NO;
    return [data writeToFile:path atomically:YES];
}

- (id)readPlistAtPath:(NSString *)path {
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return nil;
    return [NSPropertyListSerialization propertyListWithData:data
                                                     options:NSPropertyListMutableContainersAndLeaves
                                                      format:NULL
                                                       error:nil];
}

- (NSMutableDictionary *)loadManifest {
    NSMutableDictionary *m = [self readPlistAtPath:[self manifestPath]];
    if (![m isKindOfClass:[NSMutableDictionary class]]) {
        m = [NSMutableDictionary dictionary];
    }
    NSMutableArray *slots = [m[@"slots"] isKindOfClass:[NSMutableArray class]]
        ? m[@"slots"]
        : [NSMutableArray array];
    if (slots.count == 0) {
        NSMutableDictionary *mainSlot = [@{
            @"id": @"slot_main",
            @"name": @"原进度 (主存档)",
            @"isMain": @YES,
            @"virtualIDFV": @"",
            @"virtualIDFA": @"",
            @"isolateGC": @NO,
            @"level": @0,
            @"coins": @0,
            @"cash": @0,
            @"updatedAt": @([[NSDate date] timeIntervalSince1970]),
        } mutableCopy];
        [slots addObject:mainSlot];
        m[@"slots"] = slots;
        m[@"activeSlotId"] = @"slot_main";
        m[@"nextSeq"] = @2;
        m[@"defaultIsolateGC"] = @YES;
        m[@"lastCommitLog"] = @"就绪 (首次启用多档位管理)";
        [self saveManifest:m];
    } else {
        m[@"slots"] = slots;
        if (![m[@"activeSlotId"] isKindOfClass:[NSString class]]) {
            m[@"activeSlotId"] = slots.firstObject[@"id"];
        }
        if (!m[@"nextSeq"]) m[@"nextSeq"] = @(slots.count + 1);
        if (!m[@"defaultIsolateGC"]) m[@"defaultIsolateGC"] = @YES;
        if (!m[@"lastCommitLog"]) m[@"lastCommitLog"] = @"就绪";
    }
    return m;
}

- (void)saveManifest:(NSDictionary *)manifest {
    [self writePlist:manifest toPath:[self manifestPath]];
}

- (NSString *)activeSlotId {
    return [self loadManifest][@"activeSlotId"] ?: @"slot_main";
}

- (NSDictionary *)activeSlotDict {
    NSMutableDictionary *m = [self loadManifest];
    NSString *aid = m[@"activeSlotId"];
    for (NSDictionary *s in m[@"slots"]) {
        if ([s[@"id"] isEqualToString:aid]) return s;
    }
    return [m[@"slots"] firstObject];
}

- (NSArray<NSDictionary *> *)allSlots {
    return [self loadManifest][@"slots"] ?: @[];
}

- (NSString *)lastCommitLog {
    NSString *s = [self loadManifest][@"lastCommitLog"];
    return [s isKindOfClass:[NSString class]] ? s : @"就绪";
}

- (BOOL)defaultIsolateGC {
    NSNumber *v = [self loadManifest][@"defaultIsolateGC"];
    return v ? [v boolValue] : YES;
}

- (void)setDefaultIsolateGC:(BOOL)val {
    NSMutableDictionary *m = [self loadManifest];
    m[@"defaultIsolateGC"] = @(val);
    [self saveManifest:m];
}

- (void)updateActiveSlotStatsWithLevel:(int32_t)lvl coins:(int64_t)coins cash:(int64_t)cash {
    NSMutableDictionary *m = [self loadManifest];
    NSString *aid = m[@"activeSlotId"];
    for (NSMutableDictionary *s in m[@"slots"]) {
        if ([s[@"id"] isEqualToString:aid]) {
            if (lvl > 0) s[@"level"] = @(lvl);
            s[@"coins"] = @(coins);
            s[@"cash"]  = @(cash);
            s[@"updatedAt"] = @([[NSDate date] timeIntervalSince1970]);
            break;
        }
    }
    [self saveManifest:m];
}

// ================= Directory Preservation & Size Helpers =================

- (NSSet<NSString *> *)handledOrSystemLibraryNames {
    // Handled explicitly or must never be touched
    return [NSSet setWithArray:@[
        @"CMProfiles",
        @"Application Support",
        @"Preferences",
        @"Caches",
        @"SplashBoard",
    ]];
}

- (NSSet<NSString *> *)preservedAppSupportNames {
    return [NSSet setWithArray:@[
        @"Updates",
        @"Downloads",
        @"Assets",
        @"Content",
        @"com.apple.opengl",
        @"CrashReporter",
    ]];
}

- (NSSet<NSString *> *)preservedCacheNames {
    return [NSSet setWithArray:@[
        @"Snapshots",
        @"com.apple.nsurlsessiond",
        @"com.apple.dyld",
        @"com.apple.Metal",
        @"com.apple.opengl",
    ]];
}

- (uint64_t)sizeOfPath:(NSString *)path limit:(uint64_t)limit {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:path isDirectory:&isDir]) return 0;
    if (!isDir) {
        NSDictionary *attr = [fm attributesOfItemAtPath:path error:nil];
        return [attr fileSize];
    }
    uint64_t total = 0;
    NSDirectoryEnumerator *en = [fm enumeratorAtPath:path];
    NSString *rel = nil;
    while ((rel = [en nextObject]) != nil) {
        NSString *full = [path stringByAppendingPathComponent:rel];
        NSDictionary *attr = [fm attributesOfItemAtPath:full error:nil];
        if ([attr[NSFileType] isEqualToString:NSFileTypeRegular]) {
            total += [attr fileSize];
            if (total > limit) return total;
        }
    }
    return total;
}

- (NSInteger)copyContentsOfDir:(NSString *)srcDir
                         toDir:(NSString *)dstDir
                     skipNames:(NSSet<NSString *> *)skipNames
                forceNames:(NSSet<NSString *> *)forceNames
                  maxItemBytes:(uint64_t)maxItemBytes {
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:srcDir]) return 0;
    [fm createDirectoryAtPath:dstDir withIntermediateDirectories:YES attributes:nil error:nil];
    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:srcDir error:nil];
    NSInteger copied = 0;
    for (NSString *name in items) {
        if ([name isEqualToString:@".DS_Store"]) continue;
        if (skipNames && [skipNames containsObject:name]) continue;
        BOOL forced = (forceNames && [forceNames containsObject:name]);
        NSString *src = [srcDir stringByAppendingPathComponent:name];
        if (!forced && maxItemBytes > 0 && [self sizeOfPath:src limit:maxItemBytes] > maxItemBytes) {
            continue;
        }
        NSString *dst = [dstDir stringByAppendingPathComponent:name];
        [fm removeItemAtPath:dst error:nil];
        if ([fm copyItemAtPath:src toPath:dst error:nil]) {
            copied++;
        }
    }
    return copied;
}

- (NSInteger)clearContentsOfDir:(NSString *)dir
                      skipNames:(NSSet<NSString *> *)skipNames
                     forceNames:(NSSet<NSString *> *)forceNames
                   maxItemBytes:(uint64_t)maxItemBytes {
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:dir]) return 0;
    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:dir error:nil];
    NSInteger removed = 0;
    for (NSString *name in items) {
        if (skipNames && [skipNames containsObject:name]) continue;
        BOOL forced = (forceNames && [forceNames containsObject:name]);
        NSString *full = [dir stringByAppendingPathComponent:name];
        if (!forced && maxItemBytes > 0 && [self sizeOfPath:full limit:maxItemBytes] > maxItemBytes) {
            continue;
        }
        if ([fm removeItemAtPath:full error:nil]) {
            removed++;
        }
    }
    return removed;
}

// ================= Keychain Snapshot / Exact Persistent-Ref Wipe / Restore =================

- (NSArray *)allSecClasses {
    return @[
        (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecClassInternetPassword,
        (__bridge id)kSecClassKey,
        (__bridge id)kSecClassCertificate,
        (__bridge id)kSecClassIdentity,
    ];
}

- (NSSet *)allowedKeychainExportKeys {
    return [NSSet setWithArray:@[
        (__bridge id)kSecClass,
        (__bridge id)kSecValueData,
        (__bridge id)kSecAttrAccessible,
        (__bridge id)kSecAttrLabel,
        (__bridge id)kSecAttrDescription,
        (__bridge id)kSecAttrComment,
        (__bridge id)kSecAttrSynchronizable,
        (__bridge id)kSecAttrService,
        (__bridge id)kSecAttrAccount,
        (__bridge id)kSecAttrGeneric,
        (__bridge id)kSecAttrServer,
        (__bridge id)kSecAttrProtocol,
        (__bridge id)kSecAttrPort,
        (__bridge id)kSecAttrPath,
        (__bridge id)kSecAttrAuthenticationType,
        (__bridge id)kSecAttrSecurityDomain,
        (__bridge id)kSecAttrApplicationTag,
        (__bridge id)kSecAttrApplicationLabel,
        (__bridge id)kSecAttrKeyClass,
        (__bridge id)kSecAttrKeyType,
        (__bridge id)kSecAttrKeySizeInBits,
        (__bridge id)kSecAttrEffectiveKeySize,
        (__bridge id)kSecAttrCanEncrypt,
        (__bridge id)kSecAttrCanDecrypt,
        (__bridge id)kSecAttrCanDerive,
        (__bridge id)kSecAttrCanSign,
        (__bridge id)kSecAttrCanVerify,
        (__bridge id)kSecAttrCanWrap,
        (__bridge id)kSecAttrCanUnwrap,
    ]];
}

- (BOOL)isPlistSafeValue:(id)v {
    return [v isKindOfClass:[NSString class]] ||
           [v isKindOfClass:[NSData class]] ||
           [v isKindOfClass:[NSNumber class]] ||
           [v isKindOfClass:[NSDate class]];
}

- (NSArray<NSDictionary *> *)exportKeychainItems {
    NSMutableArray<NSDictionary *> *exported = [NSMutableArray array];
    NSSet *allowed = [self allowedKeychainExportKeys];
    for (id secClass in [self allSecClasses]) {
        NSDictionary *query = @{
            (__bridge id)kSecClass: secClass,
            (__bridge id)kSecReturnAttributes: @YES,
            (__bridge id)kSecReturnData: @YES,
            (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitAll,
            (__bridge id)kSecAttrSynchronizable: (__bridge id)kSecAttrSynchronizableAny,
        };
        CFTypeRef result = NULL;
        OSStatus st = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
        if (st == errSecSuccess && result) {
            NSArray *items = CFBridgingRelease(result);
            if ([items isKindOfClass:[NSArray class]]) {
                for (NSDictionary *raw in items) {
                    if (![raw isKindOfClass:[NSDictionary class]]) continue;
                    NSMutableDictionary *clean = [NSMutableDictionary dictionary];
                    clean[(__bridge id)kSecClass] = secClass;
                    for (id k in raw) {
                        if ([allowed containsObject:k]) {
                            id v = raw[k];
                            if ([self isPlistSafeValue:v]) {
                                clean[k] = v;
                            }
                        }
                    }
                    if (clean.count > 1) {
                        [exported addObject:clean];
                    }
                }
            }
        } else if (result) {
            CFRelease(result);
        }
    }
    return exported;
}

- (NSInteger)countKeychainItems {
    NSInteger total = 0;
    for (id secClass in [self allSecClasses]) {
        NSDictionary *q = @{
            (__bridge id)kSecClass: secClass,
            (__bridge id)kSecReturnPersistentRef: @YES,
            (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitAll,
            (__bridge id)kSecAttrSynchronizable: (__bridge id)kSecAttrSynchronizableAny,
        };
        CFTypeRef res = NULL;
        if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &res) == errSecSuccess && res) {
            NSArray *arr = CFBridgingRelease(res);
            if ([arr isKindOfClass:[NSArray class]]) total += arr.count;
        } else if (res) {
            CFRelease(res);
        }
    }
    return total;
}

- (NSInteger)clearKeychainWithCount {
    NSInteger deleted = 0;
    // Pass 1: Exact persistent-ref deletion (works across all access groups & sync modes)
    for (id secClass in [self allSecClasses]) {
        NSDictionary *q = @{
            (__bridge id)kSecClass: secClass,
            (__bridge id)kSecReturnPersistentRef: @YES,
            (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitAll,
            (__bridge id)kSecAttrSynchronizable: (__bridge id)kSecAttrSynchronizableAny,
        };
        CFTypeRef res = NULL;
        if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &res) == errSecSuccess && res) {
            NSArray *refs = CFBridgingRelease(res);
            if ([refs isKindOfClass:[NSArray class]]) {
                for (id ref in refs) {
                    NSDictionary *dq = @{ (__bridge id)kSecValuePersistentRef: ref };
                    if (SecItemDelete((__bridge CFDictionaryRef)dq) == errSecSuccess) {
                        deleted++;
                    }
                }
            }
        } else if (res) {
            CFRelease(res);
        }
    }
    // Pass 2: Class-wide sweep (both local & synchronizable)
    for (id secClass in [self allSecClasses]) {
        SecItemDelete((__bridge CFDictionaryRef)@{ (__bridge id)kSecClass: secClass });
        SecItemDelete((__bridge CFDictionaryRef)@{
            (__bridge id)kSecClass: secClass,
            (__bridge id)kSecAttrSynchronizable: (__bridge id)kSecAttrSynchronizableAny,
        });
    }
    // Pass 3: Explicit Playrix DeviceID keys
    for (NSString *acct in @[@"DeviceID", @"UniqueDeviceIdentifier"]) {
        SecItemDelete((__bridge CFDictionaryRef)@{
            (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
            (__bridge id)kSecAttrAccount: acct,
        });
        SecItemDelete((__bridge CFDictionaryRef)@{
            (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
            (__bridge id)kSecAttrService: acct,
        });
    }
    return deleted;
}

- (void)restoreKeychainItems:(NSArray<NSDictionary *> *)items {
    if (![items isKindOfClass:[NSArray class]]) return;
    for (NSDictionary *item in items) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;
        NSMutableDictionary *addDict = [item mutableCopy];
        [addDict removeObjectForKey:(__bridge id)kSecAttrAccessGroup];
        OSStatus st = SecItemAdd((__bridge CFDictionaryRef)addDict, NULL);
        if (st == errSecDuplicateItem) {
            NSMutableDictionary *delQ = [addDict mutableCopy];
            [delQ removeObjectForKey:(__bridge id)kSecValueData];
            [delQ removeObjectForKey:(__bridge id)kSecAttrAccessible];
            SecItemDelete((__bridge CFDictionaryRef)delQ);
            st = SecItemAdd((__bridge CFDictionaryRef)addDict, NULL);
        }
        if (st != errSecSuccess && addDict[(__bridge id)kSecAttrSynchronizable]) {
            [addDict removeObjectForKey:(__bridge id)kSecAttrSynchronizable];
            SecItemAdd((__bridge CFDictionaryRef)addDict, NULL);
        }
    }
}

// ================= Full Sandbox Snapshot / Wipe / Restore =================

- (NSArray<NSString *> *)allPreferenceDomainNames {
    NSMutableSet<NSString *> *domains = [NSMutableSet set];
    NSString *bundleId = [[NSBundle mainBundle] bundleIdentifier];
    if (bundleId.length > 0) [domains addObject:bundleId];
    NSArray<NSString *> *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:[self preferencesDir] error:nil];
    for (NSString *fn in files) {
        if ([fn hasSuffix:@".plist"] && fn.length > 6) {
            [domains addObject:[fn substringToIndex:fn.length - 6]];
        }
    }
    return [domains allObjects];
}

- (BOOL)backupLiveSandboxToSlot:(NSString *)slotId {
    if (slotId.length == 0) return NO;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *finalDir   = [self slotDirForId:slotId];
    NSString *stagingDir = [finalDir stringByAppendingString:@".staging"];
    [fm removeItemAtPath:stagingDir error:nil];
    if (![fm createDirectoryAtPath:stagingDir withIntermediateDirectories:YES attributes:nil error:nil]) {
        return NO;
    }

    [[NSUserDefaults standardUserDefaults] synchronize];
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    // 1. Documents (skip >50MB static downloads folder if any; always backup GameInfo.xml/.bak/obfuscated saves)
    NSSet *forceDocs = [NSSet setWithArray:@[@"GameInfo.xml", @"GameInfo.bak", @"GameInfo.sync.tmp"]];
    [self copyContentsOfDir:[self documentsDir]
                      toDir:[stagingDir stringByAppendingPathComponent:@"Documents"]
                  skipNames:nil
                 forceNames:forceDocs
               maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    // 2. Library root extras: Saves (M3GameInfo.db!), Write (DeviceID/settings!), Cookies, HTTPStorages, WebKit, etc.
    NSSet *forceLib = [NSSet setWithArray:@[@"Saves", @"Write"]];
    [self copyContentsOfDir:[self libraryDir]
                      toDir:[stagingDir stringByAppendingPathComponent:@"LibraryExtra"]
                  skipNames:[self handledOrSystemLibraryNames]
                 forceNames:forceLib
               maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    // 3. Application Support (preserve Updates / Assets so zero re-download)
    [self copyContentsOfDir:[self appSupportDir]
                      toDir:[stagingDir stringByAppendingPathComponent:@"AppSupport"]
                  skipNames:[self preservedAppSupportNames]
                 forceNames:nil
               maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    // 4. Preferences (.plist files + ALL cfprefsd domains)
    [self copyContentsOfDir:[self preferencesDir]
                      toDir:[stagingDir stringByAppendingPathComponent:@"Preferences"]
                  skipNames:nil
                 forceNames:nil
               maxItemBytes:0];
    NSMutableDictionary *allDomains = [NSMutableDictionary dictionary];
    for (NSString *domName in [self allPreferenceDomainNames]) {
        NSDictionary *dom = [[NSUserDefaults standardUserDefaults] persistentDomainForName:domName];
        if ([dom isKindOfClass:[NSDictionary class]] && dom.count > 0) {
            allDomains[domName] = dom;
        }
    }
    [self writePlist:allDomains toPath:[stagingDir stringByAppendingPathComponent:@"domains.plist"]];

    // 5. Caches (always mirror Caches/Saves unconditionally + small <=25MB caches)
    NSSet *forceCache = [NSSet setWithArray:@[@"Saves"]];
    [self copyContentsOfDir:[self cachesDir]
                      toDir:[stagingDir stringByAppendingPathComponent:@"Caches"]
                  skipNames:[self preservedCacheNames]
                 forceNames:forceCache
               maxItemBytes:(25ULL * 1024ULL * 1024ULL)];

    // 6. Keychain
    NSArray<NSDictionary *> *kc = [self exportKeychainItems];
    [self writePlist:kc toPath:[stagingDir stringByAppendingPathComponent:@"keychain.plist"]];

    // Atomic swap staging -> final
    NSString *backupOld = [finalDir stringByAppendingString:@".prev"];
    [fm removeItemAtPath:backupOld error:nil];
    BOOL hadFinal = [fm fileExistsAtPath:finalDir];
    if (hadFinal) {
        [fm moveItemAtPath:finalDir toPath:backupOld error:nil];
    }
    NSError *mvErr = nil;
    BOOL ok = [fm moveItemAtPath:stagingDir toPath:finalDir error:&mvErr];
    if (ok) {
        if (hadFinal) [fm removeItemAtPath:backupOld error:nil];
    } else if (hadFinal) {
        [fm moveItemAtPath:backupOld toPath:finalDir error:nil];
    }
    return ok;
}

- (NSString *)wipeLiveSandboxForFreshState {
    // 1. Wipe ALL cfprefsd domains BEFORE removing files
    NSArray<NSString *> *domains = [self allPreferenceDomainNames];
    for (NSString *domName in domains) {
        [[NSUserDefaults standardUserDefaults] removePersistentDomainForName:domName];
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    // 2. Wipe Documents (force delete GameInfo files; skip >50MB static downloads folder if any)
    NSSet *forceDocs = [NSSet setWithArray:@[@"GameInfo.xml", @"GameInfo.bak", @"GameInfo.sync.tmp"]];
    NSInteger cDocs = [self clearContentsOfDir:[self documentsDir]
                                     skipNames:nil
                                    forceNames:forceDocs
                                  maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    // 3. Wipe Library root extras (CRITICAL: Library/Saves, Library/Write, Cookies, HTTPStorages, ...)
    NSSet *forceLib = [NSSet setWithArray:@[@"Saves", @"Write"]];
    NSInteger cLib = [self clearContentsOfDir:[self libraryDir]
                                    skipNames:[self handledOrSystemLibraryNames]
                                   forceNames:forceLib
                                 maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    // 4. Wipe Application Support (preserving Updates / Assets!)
    NSInteger cAppSup = [self clearContentsOfDir:[self appSupportDir]
                                       skipNames:[self preservedAppSupportNames]
                                      forceNames:nil
                                    maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    // 5. Wipe Preferences files & flush cfprefsd again
    NSInteger cPrefs = [self clearContentsOfDir:[self preferencesDir]
                                      skipNames:nil
                                     forceNames:nil
                                   maxItemBytes:0];
    for (NSString *domName in domains) {
        [[NSUserDefaults standardUserDefaults] removePersistentDomainForName:domName];
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    // 6. Wipe Caches (unconditionally wipe Caches/Saves + <=25MB caches)
    NSSet *forceCache = [NSSet setWithArray:@[@"Saves"]];
    NSInteger cCache = [self clearContentsOfDir:[self cachesDir]
                                      skipNames:[self preservedCacheNames]
                                     forceNames:forceCache
                                   maxItemBytes:(25ULL * 1024ULL * 1024ULL)];

    // 7. Wipe tmp
    [self clearContentsOfDir:[self tmpDir] skipNames:nil forceNames:nil maxItemBytes:0];

    // 8. Wipe Keychain (exact persistent-ref + class sweep + Playrix DeviceID keys)
    NSInteger cKCDel = [self clearKeychainWithCount];
    NSInteger cKCRem = [self countKeychainItems];

    return [NSString stringWithFormat:@"清Docs:%ld Lib:%ld AppSup:%ld Pref:%ld Cache:%ld KC:-%ld(余%ld)",
            (long)cDocs, (long)cLib, (long)cAppSup, (long)cPrefs, (long)cCache, (long)cKCDel, (long)cKCRem];
}

- (void)restoreSlotToLiveSandbox:(NSString *)slotId {
    NSString *slotDir = [self slotDirForId:slotId];
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:slotDir]) return;

    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"Documents"]
                      toDir:[self documentsDir]
                  skipNames:nil
                 forceNames:nil
               maxItemBytes:0];
    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"LibraryExtra"]
                      toDir:[self libraryDir]
                  skipNames:[self handledOrSystemLibraryNames]
                 forceNames:nil
               maxItemBytes:0];
    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"AppSupport"]
                      toDir:[self appSupportDir]
                  skipNames:[self preservedAppSupportNames]
                 forceNames:nil
               maxItemBytes:0];
    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"Preferences"]
                      toDir:[self preferencesDir]
                  skipNames:nil
                 forceNames:nil
               maxItemBytes:0];
    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"Caches"]
                      toDir:[self cachesDir]
                  skipNames:[self preservedCacheNames]
                 forceNames:nil
               maxItemBytes:0];

    // Push all restored domains into cfprefsd memory
    NSDictionary *allDomains = [self readPlistAtPath:[slotDir stringByAppendingPathComponent:@"domains.plist"]];
    if ([allDomains isKindOfClass:[NSDictionary class]] && allDomains.count > 0) {
        for (NSString *domName in allDomains) {
            NSDictionary *dom = allDomains[domName];
            if ([dom isKindOfClass:[NSDictionary class]]) {
                [[NSUserDefaults standardUserDefaults] setPersistentDomain:dom forName:domName];
            }
        }
    } else {
        // Backward compatibility with v5.1 slot backup
        NSString *bundleId = [[NSBundle mainBundle] bundleIdentifier];
        if (bundleId.length > 0) {
            NSDictionary *dom = [self readPlistAtPath:[slotDir stringByAppendingPathComponent:@"userdefaults.plist"]];
            if (![dom isKindOfClass:[NSDictionary class]]) {
                NSString *plistFile = [[self preferencesDir] stringByAppendingPathComponent:
                                       [bundleId stringByAppendingString:@".plist"]];
                dom = [NSDictionary dictionaryWithContentsOfFile:plistFile];
            }
            if ([dom isKindOfClass:[NSDictionary class]]) {
                [[NSUserDefaults standardUserDefaults] setPersistentDomain:dom forName:bundleId];
            }
        }
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    NSArray *kc = [self readPlistAtPath:[slotDir stringByAppendingPathComponent:@"keychain.plist"]];
    if ([kc isKindOfClass:[NSArray class]]) {
        [self restoreKeychainItems:kc];
    }
}

// ================= Constructor-Time Atomic Transaction Commit =================

- (void)bootstrapAndCommitPendingOnLaunch {
    [self profilesRootDir];
    NSMutableDictionary *manifest = [self loadManifest];

    NSDictionary *pending = [self readPlistAtPath:[self pendingPath]];
    if ([pending isKindOfClass:[NSDictionary class]]) {
        NSString *action     = pending[@"action"];
        NSString *fromId     = pending[@"fromSlotId"] ?: manifest[@"activeSlotId"];
        NSString *targetId   = pending[@"targetSlotId"];
        NSString *targetName = pending[@"targetName"];
        BOOL isolateGC       = pending[@"isolateGC"] ? [pending[@"isolateGC"] boolValue] : YES;

        // 1. Always snapshot the quiet, resting previous slot first
        BOOL backedUp = [self backupLiveSandboxToSlot:fromId];
        NSString *logMsg = nil;

        if (backedUp && [action isEqualToString:@"new"] && targetId.length > 0) {
            NSString *wipeStat = [self wipeLiveSandboxForFreshState];
            NSMutableArray *slots = manifest[@"slots"];
            BOOL exists = NO;
            for (NSDictionary *s in slots) {
                if ([s[@"id"] isEqualToString:targetId]) { exists = YES; break; }
            }
            if (!exists) {
                NSInteger seq = [manifest[@"nextSeq"] integerValue];
                if (seq < 2) seq = (NSInteger)slots.count + 1;
                NSString *finalName = (targetName.length > 0)
                    ? targetName
                    : [NSString stringWithFormat:@"新进度 #%ld", (long)seq];
                NSMutableDictionary *ns = [@{
                    @"id": targetId,
                    @"name": finalName,
                    @"isMain": @NO,
                    @"virtualIDFV": [[NSUUID UUID] UUIDString],
                    @"virtualIDFA": [[NSUUID UUID] UUIDString],
                    @"isolateGC": @(isolateGC),
                    @"level": @1,
                    @"coins": @0,
                    @"cash": @0,
                    @"updatedAt": @([[NSDate date] timeIntervalSince1970]),
                } mutableCopy];
                [slots addObject:ns];
                manifest[@"nextSeq"] = @(seq + 1);
            }
            manifest[@"activeSlotId"] = targetId;
            logMsg = [NSString stringWithFormat:@"新开局成功 | %@", wipeStat];
        } else if (backedUp && [action isEqualToString:@"switch"] && targetId.length > 0) {
            NSString *targetDir = [self slotDirForId:targetId];
            if ([[NSFileManager defaultManager] fileExistsAtPath:targetDir]) {
                NSString *wipeStat = [self wipeLiveSandboxForFreshState];
                [self restoreSlotToLiveSandbox:targetId];
                manifest[@"activeSlotId"] = targetId;
                logMsg = [NSString stringWithFormat:@"切档成功 | %@", wipeStat];
            } else {
                logMsg = @"切档失败: 目标槽位备份目录不存在";
            }
        } else if (backedUp && [action isEqualToString:@"clone"] && targetId.length > 0) {
            NSFileManager *fm = [NSFileManager defaultManager];
            NSString *srcDir = [self slotDirForId:fromId];
            NSString *dstDir = [self slotDirForId:targetId];
            [fm removeItemAtPath:dstDir error:nil];
            if ([fm copyItemAtPath:srcDir toPath:dstDir error:nil]) {
                NSMutableArray *slots = manifest[@"slots"];
                NSDictionary *srcMeta = nil;
                for (NSDictionary *s in slots) {
                    if ([s[@"id"] isEqualToString:fromId]) { srcMeta = s; break; }
                }
                NSInteger seq = [manifest[@"nextSeq"] integerValue];
                if (seq < 2) seq = (NSInteger)slots.count + 1;
                NSString *finalName = (targetName.length > 0)
                    ? targetName
                    : [NSString stringWithFormat:@"副本进度 #%ld", (long)seq];
                NSMutableDictionary *cs = [@{
                    @"id": targetId,
                    @"name": finalName,
                    @"isMain": @NO,
                    @"virtualIDFV": [[NSUUID UUID] UUIDString],
                    @"virtualIDFA": [[NSUUID UUID] UUIDString],
                    @"isolateGC": @(isolateGC),
                    @"level": srcMeta[@"level"] ?: @0,
                    @"coins": srcMeta[@"coins"] ?: @0,
                    @"cash":  srcMeta[@"cash"] ?: @0,
                    @"updatedAt": @([[NSDate date] timeIntervalSince1970]),
                } mutableCopy];
                [slots addObject:cs];
                manifest[@"nextSeq"] = @(seq + 1);
                manifest[@"activeSlotId"] = targetId;
                logMsg = [NSString stringWithFormat:@"复制副本成功 -> %@", finalName];
            } else {
                logMsg = @"复制副本失败: 拷贝目录出错";
            }
        } else {
            logMsg = [NSString stringWithFormat:@"事务中止: backedUp=%d action=%@", backedUp ? 1 : 0, action ?: @"nil"];
        }

        if (logMsg) {
            manifest[@"lastCommitLog"] = logMsg;
            [self saveManifest:manifest];
        }
        [[NSFileManager defaultManager] removeItemAtPath:[self pendingPath] error:nil];
    }

    // Install per-slot IDFV, IDFA & Game Center isolation hooks BEFORE main()
    NSDictionary *active = [self activeSlotDict];
    NSString *vIDFV = [active[@"virtualIDFV"] isKindOfClass:[NSString class]] ? active[@"virtualIDFV"] : nil;
    NSString *vIDFA = [active[@"virtualIDFA"] isKindOfClass:[NSString class]] ? active[@"virtualIDFA"] : nil;
    // Backfill virtualIDFA for v5.1 non-main slots if missing
    if (![active[@"isMain"] boolValue] && vIDFV.length > 0 && vIDFA.length == 0) {
        vIDFA = vIDFV;
    }
    BOOL isoGC = [active[@"isolateGC"] boolValue];
    CMInstallIdentityHooks(vIDFV, vIDFA, isoGC);
}

// ================= Runtime Scheduling APIs (100% UIKit-Thread Safe!) =================

- (void)refreshMetaOnlySafe {
    if (CMIsGameLoaded()) {
        [self updateActiveSlotStatsWithLevel:CMGetLevel()
                                       coins:CMGetInt("money")
                                        cash:CMGetInt("moneyCash")];
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);
}

- (BOOL)backupCurrentLiveStateToSlot:(NSString *)slotId {
    [self refreshMetaOnlySafe];
    return [self backupLiveSandboxToSlot:slotId];
}

- (BOOL)scheduleNewGameWithName:(NSString *)name isolateGC:(BOOL)isolateGC {
    [self refreshMetaOnlySafe];
    NSMutableDictionary *m = [self loadManifest];
    NSInteger seq = [m[@"nextSeq"] integerValue];
    if (seq < 2) seq = (NSInteger)[m[@"slots"] count] + 1;
    NSString *newId = [NSString stringWithFormat:@"slot_%lld_%ld",
                       (long long)[[NSDate date] timeIntervalSince1970], (long)seq];
    NSDictionary *pending = @{
        @"action": @"new",
        @"fromSlotId": m[@"activeSlotId"] ?: @"slot_main",
        @"targetSlotId": newId,
        @"targetName": (name.length > 0 ? name : [NSString stringWithFormat:@"新进度 #%ld", (long)seq]),
        @"isolateGC": @(isolateGC),
    };
    BOOL ok = [self writePlist:pending toPath:[self pendingPath]];
    return ok && [[NSFileManager defaultManager] fileExistsAtPath:[self pendingPath]];
}

- (BOOL)scheduleSwitchToSlot:(NSString *)targetSlotId {
    if (targetSlotId.length == 0) return NO;
    NSMutableDictionary *m = [self loadManifest];
    NSString *curId = m[@"activeSlotId"] ?: @"slot_main";
    if ([curId isEqualToString:targetSlotId]) return NO;
    if (![[NSFileManager defaultManager] fileExistsAtPath:[self slotDirForId:targetSlotId]]) {
        return NO;
    }
    [self refreshMetaOnlySafe];
    NSDictionary *pending = @{
        @"action": @"switch",
        @"fromSlotId": curId,
        @"targetSlotId": targetSlotId,
    };
    BOOL ok = [self writePlist:pending toPath:[self pendingPath]];
    return ok && [[NSFileManager defaultManager] fileExistsAtPath:[self pendingPath]];
}

- (BOOL)scheduleCloneCurrentWithName:(NSString *)name isolateGC:(BOOL)isolateGC {
    [self refreshMetaOnlySafe];
    NSMutableDictionary *m = [self loadManifest];
    NSInteger seq = [m[@"nextSeq"] integerValue];
    if (seq < 2) seq = (NSInteger)[m[@"slots"] count] + 1;
    NSString *newId = [NSString stringWithFormat:@"slot_%lld_%ld",
                       (long long)[[NSDate date] timeIntervalSince1970], (long)seq];
    NSDictionary *pending = @{
        @"action": @"clone",
        @"fromSlotId": m[@"activeSlotId"] ?: @"slot_main",
        @"targetSlotId": newId,
        @"targetName": (name.length > 0 ? name : [NSString stringWithFormat:@"副本进度 #%ld", (long)seq]),
        @"isolateGC": @(isolateGC),
    };
    BOOL ok = [self writePlist:pending toPath:[self pendingPath]];
    return ok && [[NSFileManager defaultManager] fileExistsAtPath:[self pendingPath]];
}

- (BOOL)renameSlot:(NSString *)slotId toName:(NSString *)newName {
    if (slotId.length == 0 || newName.length == 0) return NO;
    NSMutableDictionary *m = [self loadManifest];
    for (NSMutableDictionary *s in m[@"slots"]) {
        if ([s[@"id"] isEqualToString:slotId]) {
            s[@"name"] = newName;
            [self saveManifest:m];
            return YES;
        }
    }
    return NO;
}

- (BOOL)toggleIsolateGCForSlot:(NSString *)slotId {
    NSMutableDictionary *m = [self loadManifest];
    for (NSMutableDictionary *s in m[@"slots"]) {
        if ([s[@"id"] isEqualToString:slotId]) {
            BOOL next = ![s[@"isolateGC"] boolValue];
            s[@"isolateGC"] = @(next);
            [self saveManifest:m];
            if ([slotId isEqualToString:m[@"activeSlotId"]]) {
                gActiveIsolateGC = next;
            }
            return YES;
        }
    }
    return NO;
}

- (BOOL)deleteSlot:(NSString *)slotId {
    NSMutableDictionary *m = [self loadManifest];
    if ([slotId isEqualToString:m[@"activeSlotId"]]) return NO;
    NSMutableArray *slots = m[@"slots"];
    NSInteger foundIdx = NSNotFound;
    for (NSInteger i = 0; i < (NSInteger)slots.count; i++) {
        if ([slots[i][@"id"] isEqualToString:slotId]) {
            foundIdx = i;
            break;
        }
    }
    if (foundIdx == NSNotFound) return NO;
    [slots removeObjectAtIndex:foundIdx];
    [[NSFileManager defaultManager] removeItemAtPath:[self slotDirForId:slotId] error:nil];
    [self saveManifest:m];
    return YES;
}

@end

// ============================================================================
// Floating Overlay UI (Stealth ObjC class name: CMOverlayController)
// Long-press MOD button -> hide completely; 3-finger tap anywhere -> toggle show/hide
// ============================================================================

@interface CMOverlayController : NSObject <UITextFieldDelegate, UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIButton *floatButton;
@property (nonatomic, strong) UIView *panelView;
@property (nonatomic, strong) UISegmentedControl *tabControl;
@property (nonatomic, strong) UIView *togglesPage;
@property (nonatomic, strong) UIView *resourcesPage;
@property (nonatomic, strong) UIView *kitsPage;
@property (nonatomic, strong) UIView *savesPage;
@property (nonatomic, strong) UIScrollView *savesScroll;
@property (nonatomic, strong) UILabel *activeSlotSummaryLabel;
@property (nonatomic, strong) UISwitch *defaultIsolateGCSwitch;
@property (nonatomic, strong) NSMutableArray<UISwitch *> *switches;
@property (nonatomic, strong) UISegmentedControl *expMultControl;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *toastLabel;
@property (nonatomic, strong) UITextField *amountField;
@property (nonatomic, strong) UITextField *customKeyField;
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) NSMutableDictionary *modPrefsCache;
@property (nonatomic, assign) BOOL panelVisible;
@property (nonatomic, assign) BOOL stealthHidden;
+ (instancetype)shared;
- (void)restoreSavedFlags;
- (void)installOverlay;
@end

@implementation CMOverlayController

+ (instancetype)shared {
    static CMOverlayController *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[CMOverlayController alloc] init];
        inst.switches = [NSMutableArray array];
    });
    return inst;
}

// ================= Independent Mod Preferences (Survives Slot Switch!) =================

- (NSString *)defaultsKeyForFlag:(NSInteger)idx {
    return [NSString stringWithFormat:@"cm_v50_flag_%ld", (long)idx];
}

- (NSMutableDictionary *)loadModPrefs {
    if (self.modPrefsCache) return self.modPrefsCache;
    NSString *path = [[CMProfileManager shared] modPrefsPath];
    NSMutableDictionary *dict = nil;
    NSData *raw = [NSData dataWithContentsOfFile:path];
    if (raw) {
        id parsed = [NSPropertyListSerialization propertyListWithData:raw
                                                              options:NSPropertyListMutableContainersAndLeaves
                                                               format:NULL
                                                                error:nil];
        if ([parsed isKindOfClass:[NSMutableDictionary class]]) {
            dict = parsed;
        }
    }
    if (!dict) {
        dict = [NSMutableDictionary dictionary];
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        for (NSInteger i = 0; i < kFlagCount; i++) {
            NSString *k = [self defaultsKeyForFlag:i];
            id v = [ud objectForKey:k];
            if (v) dict[k] = v;
        }
        [self saveModPrefs:dict];
    }
    self.modPrefsCache = dict;
    return dict;
}

- (void)saveModPrefs:(NSDictionary *)dict {
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:dict
                                                              format:NSPropertyListBinaryFormat_v1_0
                                                             options:0
                                                               error:nil];
    if (data) {
        [data writeToFile:[[CMProfileManager shared] modPrefsPath] atomically:YES];
    }
}

- (void)setFlagByte:(NSInteger)idx value:(uint8_t)val persist:(BOOL)persist {
    if (idx < 0 || idx >= kFlagCount) return;
    FlagTablePtr()[idx] = val;
    if (persist) {
        NSMutableDictionary *prefs = [self loadModPrefs];
        prefs[[self defaultsKeyForFlag:idx]] = @(val);
        [self saveModPrefs:prefs];
    }
}

- (uint8_t)savedFlagByte:(NSInteger)idx {
    NSMutableDictionary *prefs = [self loadModPrefs];
    NSString *k = [self defaultsKeyForFlag:idx];
    if (prefs[k] == nil) {
        if (idx == kFlagBypassAC || idx == kFlagSafeZeroSpend) return 1;
        if (idx == kFlagExpMult) return 1;
        return 0;
    }
    return (uint8_t)[prefs[k] integerValue];
}

- (void)restoreSavedFlags {
    for (NSInteger i = 0; i < kFlagCount; i++) {
        uint8_t v = [self savedFlagByte:i];
        if (i == kFlagExpMult && v < 1) v = 1;
        [self setFlagByte:i value:v persist:NO];
    }
}

// ================= Window / Alert Helpers =================

- (UIWindow *)activeKeyWindow {
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *ws = (UIWindowScene *)scene;
                for (UIWindow *w in ws.windows) {
                    if (w.isKeyWindow) return w;
                }
                if (ws.windows.count > 0) return ws.windows.firstObject;
            }
        }
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    return [UIApplication sharedApplication].keyWindow;
#pragma clang diagnostic pop
}

- (UIViewController *)topViewController {
    UIWindow *win = [self activeKeyWindow];
    UIViewController *vc = win.rootViewController;
    while (vc.presentedViewController) {
        vc = vc.presentedViewController;
    }
    return vc;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return YES;
}

- (void)installOverlay {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *win = [self activeKeyWindow];
        if (!win) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                [self installOverlay];
            });
            return;
        }
        if (self.floatButton.superview) return;

        UITapGestureRecognizer *tripleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onThreeFingerTap)];
        tripleTap.numberOfTouchesRequired = 3;
        tripleTap.numberOfTapsRequired = 1;
        tripleTap.cancelsTouchesInView = NO;
        tripleTap.delegate = self;
        [win addGestureRecognizer:tripleTap];

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(14, 90, 46, 46);
        btn.backgroundColor = [UIColor colorWithRed:0.10 green:0.54 blue:0.94 alpha:0.90];
        btn.layer.cornerRadius = 23;
        btn.layer.borderWidth = 2.0;
        btn.layer.borderColor = [UIColor whiteColor].CGColor;
        btn.layer.shadowColor = [UIColor blackColor].CGColor;
        btn.layer.shadowOpacity = 0.4;
        btn.layer.shadowRadius = 4;
        btn.layer.shadowOffset = CGSizeMake(0, 2);
        [btn setTitle:@"MOD" forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:11.5];
        [btn addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [btn addGestureRecognizer:pan];

        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleButtonLongPress:)];
        lp.minimumPressDuration = 0.6;
        [btn addGestureRecognizer:lp];

        self.floatButton = btn;
        [win addSubview:btn];
        [self buildPanelInWindow:win];
    });
}

- (UIButton *)makeButtonWithFrame:(CGRect)frame title:(NSString *)title color:(UIColor *)color action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = frame;
    b.backgroundColor = color;
    b.layer.cornerRadius = 7;
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:11.5];
    b.titleLabel.adjustsFontSizeToFitWidth = YES;
    b.titleLabel.minimumScaleFactor = 0.75;
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)buildPanelInWindow:(UIWindow *)win {
    CGFloat maxW = win.bounds.size.width - 16;
    CGFloat maxH = win.bounds.size.height - 20;
    CGFloat w = MIN(352.0, MAX(310.0, maxW));
    CGFloat h = MIN(504.0, MAX(310.0, maxH));
    CGFloat x = (win.bounds.size.width - w) * 0.5;
    CGFloat y = (win.bounds.size.height - h) * 0.5;
    if (y < 10) y = 10;

    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(x, y, w, h)];
    panel.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.95];
    panel.layer.cornerRadius = 14;
    panel.layer.borderWidth = 1.0;
    panel.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
    panel.hidden = YES;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 38)];
    UIPanGestureRecognizer *panelPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePanelPan:)];
    [header addGestureRecognizer:panelPan];
    [panel addSubview:header];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(14, 9, w - 92, 22)];
    title.text = @"Township 41.0.0 v5.2 多档防封";
    title.textColor = [UIColor whiteColor];
    title.font = [UIFont boldSystemFontOfSize:14.0];
    [header addSubview:title];

    UIButton *hideBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    hideBtn.frame = CGRectMake(w - 78, 6, 38, 26);
    hideBtn.backgroundColor = [UIColor colorWithWhite:0.22 alpha:1.0];
    hideBtn.layer.cornerRadius = 6;
    [hideBtn setTitle:@"隐身" forState:UIControlStateNormal];
    [hideBtn setTitleColor:[UIColor colorWithRed:0.65 green:0.90 blue:1.0 alpha:1.0] forState:UIControlStateNormal];
    hideBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11];
    [hideBtn addTarget:self action:@selector(enterStealthHide) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:hideBtn];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(w - 36, 4, 30, 30);
    [closeBtn setTitle:@"X" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor lightGrayColor] forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    [closeBtn addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:closeBtn];

    UISegmentedControl *tabs = [[UISegmentedControl alloc] initWithItems:@[@"功能(15)", @"数值修改", @"洗白补给", @"新开局/存档"]];
    tabs.frame = CGRectMake(12, 40, w - 24, 28);
    tabs.selectedSegmentIndex = 0;
    if (@available(iOS 13.0, *)) {
        tabs.selectedSegmentTintColor = [UIColor colorWithRed:0.14 green:0.50 blue:0.88 alpha:1.0];
    }
    [tabs setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor whiteColor],
                                   NSFontAttributeName: [UIFont boldSystemFontOfSize:11.0]}
                        forState:UIControlStateNormal];
    [tabs addTarget:self action:@selector(onTabChanged:) forControlEvents:UIControlEventValueChanged];
    self.tabControl = tabs;
    [panel addSubview:tabs];

    CGRect pageFrame = CGRectMake(0, 74, w, h - 102);
    CGFloat halfW = (w - 28 - 8) / 2.0;

    // ================= Page 1: Scrollable 15 Feature Toggles + Exp Multiplier =================
    UIView *tp = [[UIView alloc] initWithFrame:pageFrame];
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, pageFrame.size.height - 40)];
    scroll.showsVerticalScrollIndicator = YES;
    scroll.alwaysBounceVertical = YES;

    NSArray<NSDictionary *> *toggleDefs = @[
        @{@"t": @"防封 0 消耗模式 (强烈推荐)",    @"d": @"开:花钱不扣不暴涨 / 关:花钱反加",       @"i": @(kFlagSafeZeroSpend), @"hi": @1},
        @{@"t": @"深度防封禁护盾 (31处拦截)",     @"d": @"反作弊/CWv2/上报/封号/包名伪装常驻",    @"i": @(kFlagBypassAC),      @"hi": @1},
        @{@"t": @"无视余额 0 元购 / 免费秒加速",  @"d": @"虚标余额秒建筑火车商店，不污染存档",    @"i": @(kFlagFreeShop),      @"hi": @2},
        @{@"t": @"三消无限步数 (绝不卡结算)",     @"d": @"走棋不扣剩余步数，通关正常结算奖励",    @"i": @(kFlagInfMoves),      @"hi": @2},
        @{@"t": @"三消局内道具无限免费",          @"d": @"锤子/手套/十字锤/大锤 0个也能无限点",   @"i": @(kFlagFreeBoosters),  @"hi": @2},
        @{@"t": @"三消/小游戏体力不减",           @"d": @"消耗生命时不扣减 (无限体力)",           @"i": @(kFlagInfLives),      @"hi": @0},
        @{@"t": @"探险活动无限能量 (0能畅通)",    @"d": @"砍树清障碍不扣能量，0能量照常砍",       @"i": @(kFlagInfExpEnergy),  @"hi": @2},
        @{@"t": @"绿钞免扣 / 反加 (Cash)",        @"d": @"随顶部模式切换 0 消耗或反加",           @"i": @(kFlagSpendCash),     @"hi": @0},
        @{@"t": @"金币免扣 / 反加 (Coins)",       @"d": @"随顶部模式切换 0 消耗或反加",           @"i": @(kFlagSpendCoins),    @"hi": @0},
        @{@"t": @"活动/赛舟/通行证币免扣/反加",   @"d": @"Event / Regata / SP 同步受控",          @"i": @(kFlagSpendEvent),    @"hi": @0},
        @{@"t": @"仓库商品消耗不减",              @"d": @"农作物/工厂产品只增不减",               @"i": @(kFlagBarnProdNoDec), @"hi": @0},
        @{@"t": @"建筑与扩地材料不减",            @"d": @"砖/玻璃/板/钉/锤/斧/镐等不扣",          @"i": @(kFlagBarnMatNoDec),  @"hi": @0},
        @{@"t": @"无限仓库容量 (999万)",          @"d": @"仓库上限锁定 9,999,999 (不改存档)",     @"i": @(kFlagUnlimBarn),     @"hi": @0},
        @{@"t": @"城镇人口上限解锁 (99.9万)",     @"d": @"免堆社区建筑，直接解锁全部工厂/扩地",   @"i": @(kFlagUnlimPop),      @"hi": @2},
        @{@"t": @"金币与绿钞 10 倍收益",          @"d": @"收获/订单/奖励自动 x10 (按需开启)",     @"i": @(kFlagGain10x),       @"hi": @0},
    ];

    [self.switches removeAllObjects];
    CGFloat rowY = 4;
    for (NSDictionary *def in toggleDefs) {
        NSInteger idx = [def[@"i"] integerValue];
        NSInteger hi  = [def[@"hi"] integerValue];
        UIView *row = [[UIView alloc] initWithFrame:CGRectMake(14, rowY, w - 28, 46)];
        if (hi == 1) {
            row.backgroundColor = [UIColor colorWithRed:0.10 green:0.20 blue:0.16 alpha:1.0];
        } else if (hi == 2) {
            row.backgroundColor = [UIColor colorWithRed:0.12 green:0.16 blue:0.24 alpha:1.0];
        } else {
            row.backgroundColor = [UIColor colorWithWhite:0.14 alpha:1.0];
        }
        row.layer.cornerRadius = 8;

        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(10, 5, w - 98, 20)];
        lbl.text = def[@"t"];
        if (hi == 1) {
            lbl.textColor = [UIColor colorWithRed:0.55 green:0.98 blue:0.72 alpha:1.0];
        } else if (hi == 2) {
            lbl.textColor = [UIColor colorWithRed:0.65 green:0.88 blue:1.00 alpha:1.0];
        } else {
            lbl.textColor = [UIColor whiteColor];
        }
        lbl.font = [UIFont boldSystemFontOfSize:13];
        [row addSubview:lbl];

        UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(10, 25, w - 98, 16)];
        sub.text = def[@"d"];
        sub.textColor = [UIColor colorWithWhite:0.68 alpha:1.0];
        sub.font = [UIFont systemFontOfSize:10.5];
        [row addSubview:sub];

        UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectMake(w - 28 - 60, 7, 51, 31)];
        sw.tag = idx;
        sw.onTintColor = [UIColor colorWithRed:0.18 green:0.75 blue:0.42 alpha:1.0];
        sw.on = (FlagTablePtr()[idx] != 0);
        [sw addTarget:self action:@selector(onToggleSwitch:) forControlEvents:UIControlEventValueChanged];
        [row addSubview:sw];
        [self.switches addObject:sw];

        [scroll addSubview:row];
        rowY += 50;
    }

    UIView *expRow = [[UIView alloc] initWithFrame:CGRectMake(14, rowY, w - 28, 56)];
    expRow.backgroundColor = [UIColor colorWithRed:0.16 green:0.14 blue:0.24 alpha:1.0];
    expRow.layer.cornerRadius = 8;

    UILabel *expLbl = [[UILabel alloc] initWithFrame:CGRectMake(10, 4, w - 48, 18)];
    expLbl.text = @"自定义经验倍率 (自然触发升级 + 自动同步 sexpx)";
    expLbl.textColor = [UIColor colorWithRed:0.86 green:0.75 blue:1.0 alpha:1.0];
    expLbl.font = [UIFont boldSystemFontOfSize:11.5];
    [expRow addSubview:expLbl];

    UISegmentedControl *expSeg = [[UISegmentedControl alloc] initWithItems:@[@"1x (原版)", @"2x", @"5x", @"10x"]];
    expSeg.frame = CGRectMake(10, 25, w - 48, 25);
    uint8_t curMult = FlagTablePtr()[kFlagExpMult];
    expSeg.selectedSegmentIndex = (curMult == 2) ? 1 : (curMult == 5) ? 2 : (curMult >= 10) ? 3 : 0;
    if (@available(iOS 13.0, *)) {
        expSeg.selectedSegmentTintColor = [UIColor colorWithRed:0.48 green:0.30 blue:0.82 alpha:1.0];
    }
    [expSeg setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor whiteColor],
                                     NSFontAttributeName: [UIFont boldSystemFontOfSize:11]}
                          forState:UIControlStateNormal];
    [expSeg addTarget:self action:@selector(onExpMultChanged:) forControlEvents:UIControlEventValueChanged];
    self.expMultControl = expSeg;
    [expRow addSubview:expSeg];
    [scroll addSubview:expRow];
    rowY += 62;

    scroll.contentSize = CGSizeMake(w, rowY + 4);
    [tp addSubview:scroll];

    CGFloat btnBarY = pageFrame.size.height - 34;
    [tp addSubview:[self makeButtonWithFrame:CGRectMake(14, btnBarY, halfW, 30)
                                       title:@"防封全开 (推荐组合)"
                                       color:[UIColor colorWithRed:0.14 green:0.55 blue:0.36 alpha:1.0]
                                      action:@selector(onAllTogglesOn)]];
    [tp addSubview:[self makeButtonWithFrame:CGRectMake(14 + halfW + 8, btnBarY, halfW, 30)
                                       title:@"纯护盾模式 (Reset)"
                                       color:[UIColor colorWithRed:0.62 green:0.22 blue:0.22 alpha:1.0]
                                      action:@selector(onAllTogglesOff)]];
    self.togglesPage = tp;
    [panel addSubview:tp];

    // ================= Page 2: Scrollable Direct Resource Editor =================
    UIView *rp = [[UIView alloc] initWithFrame:pageFrame];
    rp.hidden = YES;

    UIScrollView *rScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, pageFrame.size.height)];
    rScroll.showsVerticalScrollIndicator = YES;
    rScroll.alwaysBounceVertical = YES;

    UILabel *status = [[UILabel alloc] initWithFrame:CGRectMake(14, 2, w - 28, 48)];
    status.textColor = [UIColor colorWithRed:0.55 green:0.95 blue:0.65 alpha:1.0];
    status.font = [UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    status.numberOfLines = 3;
    status.text = @"Loading...";
    self.statusLabel = status;
    [rScroll addSubview:status];

    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"Add (+)", @"Set (=)"]];
    seg.frame = CGRectMake(14, 54, w - 28, 26);
    seg.selectedSegmentIndex = 0;
    if (@available(iOS 13.0, *)) {
        seg.selectedSegmentTintColor = [UIColor colorWithRed:0.16 green:0.48 blue:0.86 alpha:1.0];
    }
    [seg setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor whiteColor]} forState:UIControlStateNormal];
    self.modeControl = seg;
    [rScroll addSubview:seg];

    UITextField *tf = [[UITextField alloc] initWithFrame:CGRectMake(14, 86, w - 28, 30)];
    tf.backgroundColor = [UIColor colorWithWhite:0.18 alpha:1.0];
    tf.textColor = [UIColor whiteColor];
    tf.font = [UIFont monospacedSystemFontOfSize:13.5 weight:UIFontWeightMedium];
    tf.layer.cornerRadius = 6;
    tf.keyboardType = UIKeyboardTypeNumberPad;
    tf.text = @"10000";
    tf.delegate = self;
    tf.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 8, 30)];
    tf.leftViewMode = UITextFieldViewModeAlways;
    self.amountField = tf;
    [rScroll addSubview:tf];

    NSArray<NSString *> *presets = @[@"1K", @"10K", @"100K", @"1M"];
    CGFloat pw = (w - 28 - 18) / 4.0;
    for (NSInteger i = 0; i < 4; i++) {
        UIButton *pb = [self makeButtonWithFrame:CGRectMake(14 + i * (pw + 6), 122, pw, 24)
                                           title:presets[i]
                                           color:[UIColor colorWithWhite:0.24 alpha:1.0]
                                          action:@selector(onPresetTap:)];
        pb.tag = i;
        [rScroll addSubview:pb];
    }

    UIColor *blue   = [UIColor colorWithRed:0.15 green:0.44 blue:0.80 alpha:1.0];
    UIColor *green  = [UIColor colorWithRed:0.14 green:0.55 blue:0.36 alpha:1.0];
    UIColor *amber  = [UIColor colorWithRed:0.68 green:0.46 blue:0.12 alpha:1.0];
    UIColor *purple = [UIColor colorWithRed:0.52 green:0.28 blue:0.74 alpha:1.0];
    UIColor *teal   = [UIColor colorWithRed:0.12 green:0.54 blue:0.62 alpha:1.0];
    UIColor *rose   = [UIColor colorWithRed:0.72 green:0.24 blue:0.36 alpha:1.0];
    NSArray<NSDictionary *> *grid = @[
        @{@"t": @"Coins (金币)",           @"s": @"onCoins",      @"c": amber},
        @{@"t": @"Cash (绿钞·自动平账)",    @"s": @"onCash",       @"c": green},
        @{@"t": @"Exp (经验·自动校验)",     @"s": @"onExp",        @"c": blue},
        @{@"t": @"EventCash (活动币)",     @"s": @"onEventCash",  @"c": blue},
        @{@"t": @"Regata (赛舟币)",        @"s": @"onRegataCash", @"c": blue},
        @{@"t": @"SPCash (通行证币)",      @"s": @"onSPCash",     @"c": blue},
    ];
    CGFloat gy = 152;
    for (NSInteger i = 0; i < (NSInteger)grid.count; i++) {
        NSInteger col = i % 2, row = i / 2;
        NSDictionary *item = grid[i];
        [rScroll addSubview:[self makeButtonWithFrame:CGRectMake(14 + col * (halfW + 8), gy + row * 34, halfW, 29)
                                                title:item[@"t"]
                                                color:item[@"c"]
                                               action:NSSelectorFromString(item[@"s"])]];
    }

    CGFloat cy = gy + 3 * 34 + 6;
    UITextField *ck = [[UITextField alloc] initWithFrame:CGRectMake(14, cy, w - 28, 28)];
    ck.backgroundColor = [UIColor colorWithWhite:0.18 alpha:1.0];
    ck.textColor = [UIColor whiteColor];
    ck.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    ck.layer.cornerRadius = 6;
    ck.autocorrectionType = UITextAutocorrectionTypeNo;
    ck.autocapitalizationType = UITextAutocapitalizationTypeNone;
    ck.text = @"brickCounter";
    ck.delegate = self;
    ck.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 8, 28)];
    ck.leftViewMode = UITextFieldViewModeAlways;
    self.customKeyField = ck;
    [rScroll addSubview:ck];

    [rScroll addSubview:[self makeButtonWithFrame:CGRectMake(14, cy + 34, halfW, 28)
                                            title:@"Read Key"
                                            color:[UIColor colorWithWhite:0.28 alpha:1.0]
                                           action:@selector(onCustomRead)]];
    [rScroll addSubview:[self makeButtonWithFrame:CGRectMake(14 + halfW + 8, cy + 34, halfW, 28)
                                            title:@"Apply Key"
                                            color:purple
                                           action:@selector(onCustomApply)]];
    [rScroll addSubview:[self makeButtonWithFrame:CGRectMake(14, cy + 68, w - 28, 28)
                                            title:@"Refresh Balance (刷新真实余额)"
                                            color:[UIColor colorWithWhite:0.22 alpha:1.0]
                                           action:@selector(refreshStatus)]];

    rScroll.contentSize = CGSizeMake(w, cy + 104);
    [rp addSubview:rScroll];
    self.resourcesPage = rp;
    [panel addSubview:rp];

    // ================= Page 3: Scrollable Anti-Ban Sanitizer & Complete Supply Kits =================
    UIView *kp = [[UIView alloc] initWithFrame:pageFrame];
    kp.hidden = YES;

    UIScrollView *kScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, pageFrame.size.height)];
    kScroll.showsVerticalScrollIndicator = YES;
    kScroll.alwaysBounceVertical = YES;

    UILabel *kHint = [[UILabel alloc] initWithFrame:CGRectMake(14, 2, w - 28, 34)];
    kHint.text = @"长按悬浮球或点右上「隐身」可隐藏菜单，三指轻点屏幕随时唤出";
    kHint.textColor = [UIColor colorWithWhite:0.78 alpha:1.0];
    kHint.font = [UIFont systemFontOfSize:11];
    kHint.numberOfLines = 2;
    [kScroll addSubview:kHint];

    NSArray<NSDictionary *> *kits = @[
        @{@"t": @"一键官方级深度洗白 (清29键+7影子+GHash)",  @"s": @"onKitCleanBan",   @"c": [UIColor colorWithRed:0.10 green:0.62 blue:0.42 alpha:1.0]},
        @{@"t": @"防封安全富豪包 (金币+200K & 绿钞+10K)",    @"s": @"onKitRich",       @"c": amber},
        @{@"t": @"仓库升级三件套 +100 (钉/锤/红油漆)",       @"s": @"onKitBarnUp",     @"c": green},
        @{@"t": @"社区建材三件套 +100 (砖/玻璃/水泥板)",     @"s": @"onKitCommunity",  @"c": [UIColor colorWithRed:0.64 green:0.34 blue:0.18 alpha:1.0]},
        @{@"t": @"矿山工具三件套 +100 (矿镐/炸药/TNT)",      @"s": @"onKitMine",       @"c": [UIColor colorWithRed:0.45 green:0.35 blue:0.22 alpha:1.0]},
        @{@"t": @"扩地与高级工具 +100 (斧/锯/铲/电钻/风镐)", @"s": @"onKitExpand",     @"c": teal},
        @{@"t": @"三消全套开局+局内道具 +50 (锤/手套/炸弹)", @"s": @"onKitM3Boosts",   @"c": purple},
        @{@"t": @"探险能量 +500 & 三消体力 +50",             @"s": @"onKitEnergyLife", @"c": rose},
        @{@"t": @"全套金属锭 +100 (铜/银/金/白金·自动校验)", @"s": @"onKitBullions",   @"c": blue},
        @{@"t": @"四叶草/宝石/礼券 +100 & 活动币各 +50K",    @"s": @"onKitEvents",     @"c": [UIColor colorWithRed:0.28 green:0.42 blue:0.72 alpha:1.0]},
    ];
    CGFloat ky = 40;
    for (NSDictionary *k in kits) {
        [kScroll addSubview:[self makeButtonWithFrame:CGRectMake(14, ky, w - 28, 38)
                                                title:k[@"t"]
                                                color:k[@"c"]
                                               action:NSSelectorFromString(k[@"s"])]];
        ky += 44;
    }
    kScroll.contentSize = CGSizeMake(w, ky + 6);
    [kp addSubview:kScroll];
    self.kitsPage = kp;
    [panel addSubview:kp];

    // ================= Page 4: New Game & Multi-Slot Switcher =================
    UIView *sp = [[UIView alloc] initWithFrame:pageFrame];
    sp.hidden = YES;

    UIScrollView *sScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, pageFrame.size.height)];
    sScroll.showsVerticalScrollIndicator = YES;
    sScroll.alwaysBounceVertical = YES;
    self.savesScroll = sScroll;
    [sp addSubview:sScroll];
    self.savesPage = sp;
    [panel addSubview:sp];
    [self rebuildSavesPage];

    // Bottom Toast bar
    UILabel *toast = [[UILabel alloc] initWithFrame:CGRectMake(12, h - 24, w - 24, 18)];
    toast.textColor = [UIColor colorWithRed:1.0 green:0.86 blue:0.40 alpha:1.0];
    toast.font = [UIFont monospacedSystemFontOfSize:10.5 weight:UIFontWeightMedium];
    toast.textAlignment = NSTextAlignmentCenter;
    toast.text = @"v5.2 Ready | 全沙盒隔离新开局 + 长按隐身/三指唤出";
    self.toastLabel = toast;
    [panel addSubview:toast];

    self.panelView = panel;
    [win addSubview:panel];
}

// ================= Page 4: Multi-Slot Save Manager UI =================

- (NSString *)formatShortNumber:(int64_t)n {
    if (n >= 1000000) return [NSString stringWithFormat:@"%.1fM", (double)n / 1000000.0];
    if (n >= 1000)    return [NSString stringWithFormat:@"%.1fK", (double)n / 1000.0];
    return [NSString stringWithFormat:@"%lld", n];
}

- (NSString *)formatTimestamp:(NSTimeInterval)ts {
    if (ts <= 0) return @"--";
    NSDate *d = [NSDate dateWithTimeIntervalSince1970:ts];
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    df.dateFormat = @"MM-dd HH:mm";
    return [df stringFromDate:d];
}

- (void)rebuildSavesPage {
    UIScrollView *sScroll = self.savesScroll;
    if (!sScroll) return;
    for (UIView *sub in [sScroll.subviews copy]) {
        [sub removeFromSuperview];
    }

    CGFloat w = sScroll.bounds.size.width;
    CGFloat halfW = (w - 28 - 8) / 2.0;
    CGFloat y = 4;

    CMProfileManager *pm = [CMProfileManager shared];
    if (CMIsGameLoaded()) {
        [pm updateActiveSlotStatsWithLevel:CMGetLevel()
                                     coins:CMGetInt("money")
                                      cash:CMGetInt("moneyCash")];
    }
    NSDictionary *active = [pm activeSlotDict];
    NSString *activeId = active[@"id"] ?: @"slot_main";

    // Active Slot Banner Card + Last Commit Receipt
    UIView *banner = [[UIView alloc] initWithFrame:CGRectMake(14, y, w - 28, 70)];
    banner.backgroundColor = [UIColor colorWithRed:0.10 green:0.22 blue:0.18 alpha:1.0];
    banner.layer.cornerRadius = 9;
    banner.layer.borderWidth = 1.0;
    banner.layer.borderColor = [UIColor colorWithRed:0.25 green:0.78 blue:0.52 alpha:0.65].CGColor;

    UILabel *bTitle = [[UILabel alloc] initWithFrame:CGRectMake(10, 5, w - 48, 19)];
    BOOL isMain = [active[@"isMain"] boolValue];
    BOOL isoGC  = [active[@"isolateGC"] boolValue];
    bTitle.text = [NSString stringWithFormat:@"当前：%@  %@",
                   active[@"name"] ?: @"主存档",
                   isMain ? @"[原机身份]" : (isoGC ? @"[新机+隔绝GC]" : @"[独立新机]")];
    bTitle.textColor = [UIColor colorWithRed:0.55 green:0.98 blue:0.72 alpha:1.0];
    bTitle.font = [UIFont boldSystemFontOfSize:12.5];
    [banner addSubview:bTitle];

    UILabel *bSub = [[UILabel alloc] initWithFrame:CGRectMake(10, 26, w - 48, 17)];
    int32_t curLvl = CMIsGameLoaded() ? CMGetLevel() : [active[@"level"] intValue];
    int64_t curCoins = CMIsGameLoaded() ? CMGetInt("money") : [active[@"coins"] longLongValue];
    int64_t curCash  = CMIsGameLoaded() ? CMGetInt("moneyCash") : [active[@"cash"] longLongValue];
    bSub.text = [NSString stringWithFormat:@"Lv.%d  金币:%@  绿钞:%@",
                 curLvl, [self formatShortNumber:curCoins], [self formatShortNumber:curCash]];
    bSub.textColor = [UIColor colorWithWhite:0.88 alpha:1.0];
    bSub.font = [UIFont monospacedSystemFontOfSize:11.0 weight:UIFontWeightRegular];
    self.activeSlotSummaryLabel = bSub;
    [banner addSubview:bSub];

    UILabel *bLog = [[UILabel alloc] initWithFrame:CGRectMake(10, 45, w - 48, 20)];
    bLog.text = [NSString stringWithFormat:@"状态：%@", [pm lastCommitLog]];
    bLog.textColor = [UIColor colorWithRed:1.0 green:0.90 blue:0.55 alpha:1.0];
    bLog.font = [UIFont monospacedSystemFontOfSize:9.5 weight:UIFontWeightRegular];
    bLog.adjustsFontSizeToFitWidth = YES;
    bLog.minimumScaleFactor = 0.7;
    [banner addSubview:bLog];

    [sScroll addSubview:banner];
    y += 76;

    // Primary Action Row: New Game + Clone Current
    [sScroll addSubview:[self makeButtonWithFrame:CGRectMake(14, y, halfW, 36)
                                            title:@"+ 开启全新进度 (新开局)"
                                            color:[UIColor colorWithRed:0.12 green:0.54 blue:0.90 alpha:1.0]
                                           action:@selector(onStartNewGameTap)]];
    [sScroll addSubview:[self makeButtonWithFrame:CGRectMake(14 + halfW + 8, y, halfW, 36)
                                            title:@"复制当前进度为新档"
                                            color:[UIColor colorWithRed:0.46 green:0.30 blue:0.76 alpha:1.0]
                                           action:@selector(onCloneCurrentTap)]];
    y += 42;

    // Default Isolation Toggle Row
    UIView *isoRow = [[UIView alloc] initWithFrame:CGRectMake(14, y, w - 28, 38)];
    isoRow.backgroundColor = [UIColor colorWithWhite:0.14 alpha:1.0];
    isoRow.layer.cornerRadius = 8;
    UILabel *isoLbl = [[UILabel alloc] initWithFrame:CGRectMake(10, 4, w - 96, 30)];
    isoLbl.text = @"新开局隔离IDFV/IDFA/GameCenter\n(防Playrix服务器与Apple云端拉回旧号)";
    isoLbl.textColor = [UIColor colorWithWhite:0.86 alpha:1.0];
    isoLbl.font = [UIFont systemFontOfSize:10.5];
    isoLbl.numberOfLines = 2;
    [isoRow addSubview:isoLbl];

    UISwitch *isoSw = [[UISwitch alloc] initWithFrame:CGRectMake(w - 28 - 60, 4, 51, 31)];
    isoSw.onTintColor = [UIColor colorWithRed:0.18 green:0.75 blue:0.42 alpha:1.0];
    isoSw.on = [pm defaultIsolateGC];
    [isoSw addTarget:self action:@selector(onDefaultIsolateGCChanged:) forControlEvents:UIControlEventValueChanged];
    self.defaultIsolateGCSwitch = isoSw;
    [isoRow addSubview:isoSw];
    [sScroll addSubview:isoRow];
    y += 44;

    // Section Label
    NSArray<NSDictionary *> *slots = [pm allSlots];
    UILabel *secLbl = [[UILabel alloc] initWithFrame:CGRectMake(14, y, w - 28, 18)];
    secLbl.text = [NSString stringWithFormat:@"所有存档槽位 (%lu) · 全沙盒独立 · 保留热更包：",
                   (unsigned long)slots.count];
    secLbl.textColor = [UIColor colorWithWhite:0.70 alpha:1.0];
    secLbl.font = [UIFont boldSystemFontOfSize:11];
    [sScroll addSubview:secLbl];
    y += 22;

    // Slot Cards
    for (NSInteger i = 0; i < (NSInteger)slots.count; i++) {
        NSDictionary *slot = slots[i];
        NSString *sid = slot[@"id"];
        BOOL isCurrent = [sid isEqualToString:activeId];
        BOOL slotMain  = [slot[@"isMain"] boolValue];
        BOOL slotGC    = [slot[@"isolateGC"] boolValue];

        UIView *card = [[UIView alloc] initWithFrame:CGRectMake(14, y, w - 28, 72)];
        card.backgroundColor = isCurrent
            ? [UIColor colorWithRed:0.12 green:0.20 blue:0.26 alpha:1.0]
            : [UIColor colorWithWhite:0.14 alpha:1.0];
        card.layer.cornerRadius = 8;
        card.layer.borderWidth = isCurrent ? 1.0 : 0.0;
        card.layer.borderColor = [UIColor colorWithRed:0.30 green:0.72 blue:1.0 alpha:0.65].CGColor;

        UILabel *nameLbl = [[UILabel alloc] initWithFrame:CGRectMake(10, 5, w - 48, 18)];
        nameLbl.text = [NSString stringWithFormat:@"%@%@  %@",
                        slot[@"name"] ?: sid,
                        isCurrent ? @"  [使用中]" : @"",
                        slotMain ? @"• 原机" : (slotGC ? @"• 新机隔GC" : @"• 新机")];
        nameLbl.textColor = isCurrent
            ? [UIColor colorWithRed:0.58 green:0.90 blue:1.0 alpha:1.0]
            : [UIColor whiteColor];
        nameLbl.font = [UIFont boldSystemFontOfSize:12.5];
        [card addSubview:nameLbl];

        UILabel *metaLbl = [[UILabel alloc] initWithFrame:CGRectMake(10, 23, w - 48, 15)];
        metaLbl.text = [NSString stringWithFormat:@"Lv.%d | 金币:%@ | 绿钞:%@ | %@",
                        [slot[@"level"] intValue],
                        [self formatShortNumber:[slot[@"coins"] longLongValue]],
                        [self formatShortNumber:[slot[@"cash"] longLongValue]],
                        [self formatTimestamp:[slot[@"updatedAt"] doubleValue]]];
        metaLbl.textColor = [UIColor colorWithWhite:0.70 alpha:1.0];
        metaLbl.font = [UIFont monospacedSystemFontOfSize:10.0 weight:UIFontWeightRegular];
        [card addSubview:metaLbl];

        CGFloat bx = 10;
        CGFloat by = 41;
        CGFloat bh = 25;
        if (isCurrent) {
            UIButton *bkBtn = [self makeButtonWithFrame:CGRectMake(bx, by, 86, bh)
                                                  title:@"立即备份"
                                                  color:[UIColor colorWithRed:0.16 green:0.50 blue:0.72 alpha:1.0]
                                                 action:@selector(onBackupCurrentSlotTap:)];
            bkBtn.tag = i;
            [card addSubview:bkBtn];
            bx += 92;

            UIButton *rnBtn = [self makeButtonWithFrame:CGRectMake(bx, by, 54, bh)
                                                  title:@"改名"
                                                  color:[UIColor colorWithWhite:0.28 alpha:1.0]
                                                 action:@selector(onRenameSlotTap:)];
            rnBtn.tag = i;
            [card addSubview:rnBtn];
            bx += 60;

            if (!slotMain) {
                UIButton *gcBtn = [self makeButtonWithFrame:CGRectMake(bx, by, w - 28 - bx - 10, bh)
                                                      title:(slotGC ? @"GC隔离:开" : @"GC隔离:关")
                                                      color:(slotGC ? [UIColor colorWithRed:0.18 green:0.52 blue:0.36 alpha:1.0]
                                                                    : [UIColor colorWithWhite:0.30 alpha:1.0])
                                                     action:@selector(onToggleSlotGCTap:)];
                gcBtn.tag = i;
                [card addSubview:gcBtn];
            }
        } else {
            UIButton *swBtn = [self makeButtonWithFrame:CGRectMake(bx, by, 92, bh)
                                                  title:@"一键切换"
                                                  color:[UIColor colorWithRed:0.14 green:0.60 blue:0.38 alpha:1.0]
                                                 action:@selector(onSwitchSlotTap:)];
            swBtn.tag = i;
            [card addSubview:swBtn];
            bx += 98;

            UIButton *rnBtn = [self makeButtonWithFrame:CGRectMake(bx, by, 54, bh)
                                                  title:@"改名"
                                                  color:[UIColor colorWithWhite:0.28 alpha:1.0]
                                                 action:@selector(onRenameSlotTap:)];
            rnBtn.tag = i;
            [card addSubview:rnBtn];
            bx += 60;

            UIButton *delBtn = [self makeButtonWithFrame:CGRectMake(bx, by, 54, bh)
                                                   title:@"删除"
                                                   color:[UIColor colorWithRed:0.68 green:0.20 blue:0.22 alpha:1.0]
                                                  action:@selector(onDeleteSlotTap:)];
            delBtn.tag = i;
            [card addSubview:delBtn];
        }

        [sScroll addSubview:card];
        y += 78;
    }

    sScroll.contentSize = CGSizeMake(w, y + 6);
}

- (void)performCleanRestartWithMessage:(NSString *)msg {
    [self showToast:msg];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        _exit(0);
    });
}

- (void)onDefaultIsolateGCChanged:(UISwitch *)sw {
    [[CMProfileManager shared] setDefaultIsolateGC:sw.isOn];
    [self showToast:sw.isOn ? @"新开局将自动隔离IDFV/IDFA/GameCenter" : @"已关闭默认GameCenter隔离"];
}

- (void)onStartNewGameTap {
    CMProfileManager *pm = [CMProfileManager shared];
    NSInteger nextSeq = [[pm loadManifest][@"nextSeq"] integerValue];
    if (nextSeq < 2) nextSeq = (NSInteger)[pm allSlots].count + 1;
    NSString *defaultName = [NSString stringWithFormat:@"新进度 #%ld", (long)nextSeq];

    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"开启全新进度 (新开局)"
                         message:@"系统会完整归档当前旧进度（Documents + Library/Saves + Library/Write + Keychain），并彻底清空进入 Lv.1 全新教程！\n确认后游戏将退出，重新点开图标即进入新进度。"
                  preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = defaultName;
        tf.text = defaultName;
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:@"保存旧档并立即新开局"
                                           style:UIAlertActionStyleDefault
                                         handler:^(UIAlertAction * _Nonnull action) {
        NSString *name = [ac.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (name.length == 0) name = defaultName;
        BOOL ok = [pm scheduleNewGameWithName:name isolateGC:[pm defaultIsolateGC]];
        if (ok) {
            [self performCleanRestartWithMessage:@"指令已落盘！正在退出，请重开游戏进入 Lv.1 新进度"];
        } else {
            [self showToast:@"写入切换指令失败，请检查存储空间"];
        }
    }]];
    [[self topViewController] presentViewController:ac animated:YES completion:nil];
}

- (void)onCloneCurrentTap {
    CMProfileManager *pm = [CMProfileManager shared];
    NSInteger nextSeq = [[pm loadManifest][@"nextSeq"] integerValue];
    if (nextSeq < 2) nextSeq = (NSInteger)[pm allSlots].count + 1;
    NSString *defaultName = [NSString stringWithFormat:@"副本进度 #%ld", (long)nextSeq];

    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"复制当前进度为新槽位"
                         message:@"将当前完整存档复制一份并切入副本（分配独立新机指纹），原进度保持不变！确认后将退出，重开图标生效。"
                  preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = defaultName;
        tf.text = defaultName;
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:@"复制并切入副本"
                                           style:UIAlertActionStyleDefault
                                         handler:^(UIAlertAction * _Nonnull action) {
        NSString *name = [ac.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (name.length == 0) name = defaultName;
        BOOL ok = [pm scheduleCloneCurrentWithName:name isolateGC:[pm defaultIsolateGC]];
        if (ok) {
            [self performCleanRestartWithMessage:@"副本指令已落盘！重开游戏即进入副本"];
        } else {
            [self showToast:@"复制存档失败"];
        }
    }]];
    [[self topViewController] presentViewController:ac animated:YES completion:nil];
}

- (void)onSwitchSlotTap:(UIButton *)sender {
    CMProfileManager *pm = [CMProfileManager shared];
    NSArray<NSDictionary *> *slots = [pm allSlots];
    if (sender.tag < 0 || sender.tag >= (NSInteger)slots.count) return;
    NSDictionary *target = slots[sender.tag];
    NSString *tid   = target[@"id"];
    NSString *tname = target[@"name"] ?: tid;

    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:[NSString stringWithFormat:@"切换到「%@」", tname]
                         message:@"系统将先自动备份当前进度，再完整还原目标存档。\n确认后游戏将自动退出，重新点击桌面图标即进入目标进度。"
                  preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:@"保存并切换"
                                           style:UIAlertActionStyleDefault
                                         handler:^(UIAlertAction * _Nonnull action) {
        BOOL ok = [pm scheduleSwitchToSlot:tid];
        if (ok) {
            [self performCleanRestartWithMessage:[NSString stringWithFormat:@"已安排切换至「%@」，重开即生效", tname]];
        } else {
            [self showToast:@"目标槽位尚未有备份文件，无法切换"];
        }
    }]];
    [[self topViewController] presentViewController:ac animated:YES completion:nil];
}

- (void)onBackupCurrentSlotTap:(UIButton *)sender {
    CMProfileManager *pm = [CMProfileManager shared];
    NSString *aid = [pm activeSlotId];
    BOOL ok = [pm backupCurrentLiveStateToSlot:aid];
    [self rebuildSavesPage];
    [self showToast:ok ? @"当前进度已快照备份成功" : @"备份失败，请稍后重试"];
}

- (void)onRenameSlotTap:(UIButton *)sender {
    CMProfileManager *pm = [CMProfileManager shared];
    NSArray<NSDictionary *> *slots = [pm allSlots];
    if (sender.tag < 0 || sender.tag >= (NSInteger)slots.count) return;
    NSDictionary *slot = slots[sender.tag];
    NSString *sid = slot[@"id"];
    NSString *oldName = slot[@"name"] ?: sid;

    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"重命名存档"
                                                                message:nil
                                                         preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.text = oldName;
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:@"保存"
                                           style:UIAlertActionStyleDefault
                                         handler:^(UIAlertAction * _Nonnull action) {
        NSString *n = [ac.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (n.length > 0 && [pm renameSlot:sid toName:n]) {
            [self rebuildSavesPage];
            [self showToast:[NSString stringWithFormat:@"已改名为「%@」", n]];
        }
    }]];
    [[self topViewController] presentViewController:ac animated:YES completion:nil];
}

- (void)onToggleSlotGCTap:(UIButton *)sender {
    CMProfileManager *pm = [CMProfileManager shared];
    NSArray<NSDictionary *> *slots = [pm allSlots];
    if (sender.tag < 0 || sender.tag >= (NSInteger)slots.count) return;
    NSString *sid = slots[sender.tag][@"id"];
    [pm toggleIsolateGCForSlot:sid];
    [self rebuildSavesPage];
    [self showToast:@"已切换该槽位 GameCenter 隔离 (重启后完全生效)"];
}

- (void)onDeleteSlotTap:(UIButton *)sender {
    CMProfileManager *pm = [CMProfileManager shared];
    NSArray<NSDictionary *> *slots = [pm allSlots];
    if (sender.tag < 0 || sender.tag >= (NSInteger)slots.count) return;
    NSDictionary *slot = slots[sender.tag];
    NSString *sid = slot[@"id"];
    NSString *sname = slot[@"name"] ?: sid;

    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:[NSString stringWithFormat:@"删除存档「%@」？", sname]
                         message:@"删除后该槽位本地备份不可恢复，是否继续？"
                  preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:@"确认删除"
                                           style:UIAlertActionStyleDestructive
                                         handler:^(UIAlertAction * _Nonnull action) {
        if ([pm deleteSlot:sid]) {
            [self rebuildSavesPage];
            [self showToast:[NSString stringWithFormat:@"已删除存档「%@」", sname]];
        } else {
            [self showToast:@"无法删除当前运行中的存档"];
        }
    }]];
    [[self topViewController] presentViewController:ac animated:YES completion:nil];
}

// ================= Stealth Hide / Show =================

- (void)enterStealthHide {
    self.stealthHidden = YES;
    self.panelVisible = NO;
    self.panelView.hidden = YES;
    self.floatButton.hidden = YES;
    [self.amountField resignFirstResponder];
    [self.customKeyField resignFirstResponder];
}

- (void)handleButtonLongPress:(UILongPressGestureRecognizer *)lp {
    if (lp.state == UIGestureRecognizerStateBegan) {
        [self enterStealthHide];
    }
}

- (void)onThreeFingerTap {
    self.stealthHidden = !self.stealthHidden;
    self.floatButton.hidden = self.stealthHidden;
    if (self.stealthHidden) {
        self.panelVisible = NO;
        self.panelView.hidden = YES;
    } else {
        [self.floatButton.superview bringSubviewToFront:self.floatButton];
        [self showToast:@"已唤出悬浮窗 (长按球或三指轻点可隐藏)"];
    }
}

// ================= Actions =================

- (void)onTabChanged:(UISegmentedControl *)sender {
    NSInteger idx = sender.selectedSegmentIndex;
    self.togglesPage.hidden   = (idx != 0);
    self.resourcesPage.hidden = (idx != 1);
    self.kitsPage.hidden      = (idx != 2);
    self.savesPage.hidden     = (idx != 3);
    [self.amountField resignFirstResponder];
    [self.customKeyField resignFirstResponder];
    if (idx == 1) [self refreshStatus];
    if (idx == 3) [self rebuildSavesPage];
}

- (void)onToggleSwitch:(UISwitch *)sw {
    [self setFlagByte:sw.tag value:(sw.isOn ? 1 : 0) persist:YES];
    if (sw.tag == kFlagSafeZeroSpend) {
        [self showToast:sw.isOn ? @"已切回【防封 0 消耗模式】" : @"已切为【消费反加模式】"];
    } else if (sw.tag == kFlagFreeShop) {
        [self showToast:sw.isOn ? @"0元购已开 (不改存档·建议配0消耗)" : @"0元购已关 (恢复显示真实余额)"];
    } else {
        [self showToast:[NSString stringWithFormat:@"Toggle #%ld -> %@", (long)sw.tag, sw.isOn ? @"ON" : @"OFF"]];
    }
}

- (void)onExpMultChanged:(UISegmentedControl *)sender {
    static const uint8_t mults[4] = {1, 2, 5, 10};
    NSInteger idx = sender.selectedSegmentIndex;
    uint8_t m = (idx >= 0 && idx < 4) ? mults[idx] : 1;
    [self setFlagByte:kFlagExpMult value:m persist:YES];
    [self showToast:[NSString stringWithFormat:@"经验倍率已设为 %ux", (unsigned)m]];
}

- (void)onAllTogglesOn {
    for (UISwitch *sw in self.switches) {
        BOOL on = (sw.tag != kFlagGain10x);
        [sw setOn:on animated:YES];
        [self setFlagByte:sw.tag value:(on ? 1 : 0) persist:YES];
    }
    [self showToast:@"防封推荐全开 (0消耗+0元购+三消+探险+人口+仓库)"];
}

- (void)onAllTogglesOff {
    for (UISwitch *sw in self.switches) {
        BOOL keep = (sw.tag == kFlagBypassAC || sw.tag == kFlagSafeZeroSpend);
        [sw setOn:keep animated:YES];
        [self setFlagByte:sw.tag value:(keep ? 1 : 0) persist:YES];
    }
    self.expMultControl.selectedSegmentIndex = 0;
    [self setFlagByte:kFlagExpMult value:1 persist:YES];
    [self showToast:@"纯护盾模式 (仅留防封与0消耗保护)"];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

- (int64_t)inputAmount {
    [self.amountField resignFirstResponder];
    [self.customKeyField resignFirstResponder];
    int64_t v = [self.amountField.text longLongValue];
    return v >= 0 ? v : 0;
}

- (BOOL)isSetMode {
    return self.modeControl.selectedSegmentIndex == 1;
}

- (void)showToast:(NSString *)msg {
    self.toastLabel.text = msg;
}

- (void)refreshStatus {
    int32_t lvl   = CMGetLevel();
    int64_t coins = CMGetInt("money");
    int64_t cash  = CMGetInt("moneyCash");
    int64_t exp   = CMGetInt("experience");
    int64_t ev    = CMGetInt("EventCash");
    int64_t reg   = CMGetInt("RegataCash");
    self.statusLabel.text = [NSString stringWithFormat:
        @"Lv.%d  Exp: %lld\nCoins: %lld  Cash: %lld\nEvent: %lld  Regata: %lld",
        lvl, exp, coins, cash, ev, reg];
}

- (void)togglePanel {
    self.panelVisible = !self.panelVisible;
    self.panelView.hidden = !self.panelVisible;
    if (self.panelVisible) {
        [self.panelView.superview bringSubviewToFront:self.panelView];
        [self.floatButton.superview bringSubviewToFront:self.floatButton];
        if (self.tabControl.selectedSegmentIndex == 1) {
            [self refreshStatus];
        } else if (self.tabControl.selectedSegmentIndex == 3) {
            [self rebuildSavesPage];
        }
    } else {
        [self.amountField resignFirstResponder];
        [self.customKeyField resignFirstResponder];
    }
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    UIView *v = pan.view;
    UIView *sv = v.superview;
    CGPoint t = [pan translationInView:sv];
    v.center = CGPointMake(v.center.x + t.x, v.center.y + t.y);
    [pan setTranslation:CGPointZero inView:sv];

    if (pan.state == UIGestureRecognizerStateEnded) {
        CGFloat margin = 12.0;
        CGFloat targetX = (v.center.x < sv.bounds.size.width * 0.5)
            ? (margin + v.bounds.size.width * 0.5)
            : (sv.bounds.size.width - margin - v.bounds.size.width * 0.5);
        CGFloat minY = 50.0, maxY = sv.bounds.size.height - 50.0;
        CGFloat clampedY = MAX(minY, MIN(maxY, v.center.y));
        [UIView animateWithDuration:0.2 animations:^{
            v.center = CGPointMake(targetX, clampedY);
        }];
    }
}

- (void)handlePanelPan:(UIPanGestureRecognizer *)pan {
    UIView *v = self.panelView;
    CGPoint t = [pan translationInView:v.superview];
    v.center = CGPointMake(v.center.x + t.x, v.center.y + t.y);
    [pan setTranslation:CGPointZero inView:v.superview];
}

- (void)onPresetTap:(UIButton *)sender {
    static const char *vals[4] = {"1000", "10000", "100000", "1000000"};
    if (sender.tag >= 0 && sender.tag < 4) {
        self.amountField.text = [NSString stringWithUTF8String:vals[sender.tag]];
        [self showToast:[NSString stringWithFormat:@"Amount = %@", self.amountField.text]];
    }
}

- (void)applyKey:(const char *)key label:(NSString *)label {
    int64_t next = CMApplyValue(key, [self inputAmount], [self isSetMode]);
    [self refreshStatus];
    [self showToast:[NSString stringWithFormat:@"%@ -> %lld", label, next]];
}

- (void)onCoins      { [self applyKey:"money"      label:@"Coins"]; }
- (void)onCash       { [self applyKey:"moneyCash"  label:@"Cash (GHash+账本OK)"]; }
- (void)onExp        { [self applyKey:"experience" label:@"Exp (sexpx已同步)"]; }
- (void)onEventCash  { [self applyKey:"EventCash"  label:@"EventCash"]; }
- (void)onRegataCash { [self applyKey:"RegataCash" label:@"RegataCash"]; }
- (void)onSPCash     { [self applyKey:"SPCash"     label:@"SPCash"]; }

- (void)onCustomRead {
    [self.customKeyField resignFirstResponder];
    NSString *k = [self.customKeyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (k.length == 0) return;
    int64_t val = CMGetInt(k.UTF8String);
    [self showToast:[NSString stringWithFormat:@"%@ = %lld", k, val]];
}

- (void)onCustomApply {
    NSString *k = [self.customKeyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (k.length == 0) return;
    int64_t next = CMApplyValue(k.UTF8String, [self inputAmount], [self isSetMode]);
    [self showToast:[NSString stringWithFormat:@"%@ -> %lld", k, next]];
}

// ================= Anti-Ban Sanitizer & Complete Supply Kits =================

- (void)onKitCleanBan {
    CMDeepSanitizeCheaterSave();
    [self showToast:@"深度洗白OK: 29封号键已清 + 7影子校验 + GHash对齐"];
}

- (void)onKitRich {
    CMApplyValue("money",     200000, NO);
    CMApplyValue("moneyCash", 10000,  NO);
    [self showToast:@"安全包: +200K Coins, +10K Cash (平账+GHash OK)"];
}

- (void)onKitBarnUp {
    CMApplyValue("nailMatCounter",     100, NO);
    CMApplyValue("hammerMatCounter",   100, NO);
    CMApplyValue("paintRedMatCounter", 100, NO);
    [self showToast:@"仓库升级三件套各 +100 (钉/锤/红油漆)"];
}

- (void)onKitCommunity {
    CMApplyValue("brickCounter", 100, NO);
    CMApplyValue("glassCounter", 100, NO);
    CMApplyValue("plitaCounter", 100, NO);
    [self showToast:@"社区建材三件套各 +100 (砖/玻璃/水泥板)"];
}

- (void)onKitMine {
    CMApplyValue("pickaxeMineCounter",  100, NO);
    CMApplyValue("dynamiteMineCounter", 100, NO);
    CMApplyValue("tntMineCounter",      100, NO);
    [self showToast:@"矿山工具三件套各 +100 (矿镐/炸药/TNT)"];
}

- (void)onKitExpand {
    CMApplyValue("axeCounter",        100, NO);
    CMApplyValue("sawCounter",        100, NO);
    CMApplyValue("shovelCounter",     100, NO);
    CMApplyValue("m1",                100, NO);
    CMApplyValue("m2",                100, NO);
    CMApplyValue("m3",                100, NO);
    CMApplyValue("drillCounter",      100, NO);
    CMApplyValue("powersawCounter",   100, NO);
    CMApplyValue("jackhammerCounter", 100, NO);
    [self showToast:@"扩地与社区高级工具包各 +100"];
}

- (void)onKitM3Boosts {
    CMApplyValue("m3_boosts_HammerBonus",   50, NO);
    CMApplyValue("m3_boosts_Glove",         50, NO);
    CMApplyValue("m3_boosts_HammerCross",   50, NO);
    CMApplyValue("m3_boosts_MalletBooster", 50, NO);
    CMApplyValue("m3_boosts_rocket",        50, NO);
    CMApplyValue("m3_boosts_bomb",          50, NO);
    CMApplyValue("m3_boosts_lightning",     50, NO);
    [self showToast:@"三消全套开局+局内道具各 +50"];
}

- (void)onKitEnergyLife {
    int64_t e = CMApplyValue("expeditionEnergy",  500, NO);
    int64_t l = CMApplyValue("match3LifeCounter", 50,  NO);
    [self showToast:[NSString stringWithFormat:@"探险能量:%lld | 三消体力:%lld", e, l]];
}

- (void)onKitBullions {
    CMApplyValue("BronzeBullionCounter",   100, NO);
    CMApplyValue("SilverBullionCounter",   100, NO);
    CMApplyValue("GoldBullionCounter",     100, NO);
    CMApplyValue("PlatinumBullionCounter", 100, NO);
    [self showToast:@"铜/银/金/白金锭各 +100 (影子校验已同步)"];
}

- (void)onKitEvents {
    CMApplyValue("cloverCounter",  100,   NO);
    CMApplyValue("gemsCounter",    100,   NO);
    CMApplyValue("couponsCounter", 100,   NO);
    CMApplyValue("EventCash",      50000, NO);
    CMApplyValue("RegataCash",     50000, NO);
    CMApplyValue("SPCash",         50000, NO);
    [self showToast:@"四叶草/宝石/礼券+100 & 活动币各+50K"];
}

@end

__attribute__((constructor))
static void CoreMetricsInit(void) {
    @autoreleasepool {
        // 1. Commit any pending New-Game / Slot-Switch / Clone transaction BEFORE main()
        //    and install per-slot IDFV, IDFA & GameCenter isolation hooks.
        [[CMProfileManager shared] bootstrapAndCommitPendingOnLaunch];

        // 2. Restore toggle flags from isolated mod_prefs.plist
        [[CMOverlayController shared] restoreSavedFlags];

        // 3. Zero in-memory cheater flags immediately on boot
        volatile uint8_t *cf = (volatile uint8_t *)(MainImageSlide() + kVA_CheaterFlags);
        cf[0] = 0; cf[1] = 0; cf[2] = 0;
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [[CMOverlayController shared] installOverlay];
    });
}
