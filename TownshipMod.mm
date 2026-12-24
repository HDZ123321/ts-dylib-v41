#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <stdint.h>
#import <string.h>

// ============================================================================
// Township (梦想城镇) v41.0.0 (com.playrix.township-ios)
// All-in-One Ultra Anti-Ban Floating Mod Menu (v5.0)
// Stealth Dylib Name: libCoreMetrics.dylib
//
// Target Mach-O: Payload/t.app/t (arm64, base 0x100000000)
//   GameInfo::Instance()                  : 0x107CE5958
//   GameInfo::Instance() + 0x40 (DataMap) : 0x107CE5998
//   DataMap::GetInt(map, key, defaultVal) : 0x1020B225C
//   DataMap::SetInt(map, key, value)      : 0x1020B2ECC
//   DataMap::SetBool(map, key, value)     : 0x1020B3014
//   DataMap::RemoveKey(map, key)          : 0x1020B3430
//   GameInfo::GetLevel(gameInfo)          : 0x1033D1D34
//   UpdateCashGHash(int32_t cash)         : 0x10326C29C
//   LocalCheaterFlags (__DATA)            : 0x107C6B548..0x107C6B54A
//   Shared Toggle Flag Table (__DATA BSS) : 0x107D36000 (16 bytes)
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
    // 1. Zero global in-memory cheater flags (0x107C6B548..0x107C6B54A)
    volatile uint8_t *cf = (volatile uint8_t *)(MainImageSlide() + kVA_CheaterFlags);
    cf[0] = 0;
    cf[1] = 0;
    cf[2] = 0;

    // 2. Remove all 29 verified Playrix AntiCheat / CCSecret / CWv2 / Ban DataMap keys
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

    // 3. Mark official clean cloud flag
    CMSetBool("NotCheaterCloud", true);

    // 4. Rebalance cash ledger, re-sign GHash, and re-sign all 7 XOR shadow keys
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
@property (nonatomic, strong) NSMutableArray<UISwitch *> *switches;
@property (nonatomic, strong) UISegmentedControl *expMultControl;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *toastLabel;
@property (nonatomic, strong) UITextField *amountField;
@property (nonatomic, strong) UITextField *customKeyField;
@property (nonatomic, strong) UISegmentedControl *modeControl;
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

- (NSString *)defaultsKeyForFlag:(NSInteger)idx {
    return [NSString stringWithFormat:@"cm_v50_flag_%ld", (long)idx];
}

- (void)setFlagByte:(NSInteger)idx value:(uint8_t)val persist:(BOOL)persist {
    if (idx < 0 || idx >= kFlagCount) return;
    FlagTablePtr()[idx] = val;
    if (persist) {
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        [ud setInteger:val forKey:[self defaultsKeyForFlag:idx]];
        [ud synchronize];
    }
}

- (uint8_t)savedFlagByte:(NSInteger)idx {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    NSString *k = [self defaultsKeyForFlag:idx];
    if ([ud objectForKey:k] == nil) {
        if (idx == kFlagBypassAC || idx == kFlagSafeZeroSpend) return 1;
        if (idx == kFlagExpMult) return 1;
        return 0;
    }
    return (uint8_t)[ud integerForKey:k];
}

- (void)restoreSavedFlags {
    for (NSInteger i = 0; i < kFlagCount; i++) {
        uint8_t v = [self savedFlagByte:i];
        if (i == kFlagExpMult && v < 1) v = 1;
        [self setFlagByte:i value:v persist:NO];
    }
}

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

        // Global 3-finger tap gesture to toggle stealth hide/show (screenshot/co-op safe)
        UITapGestureRecognizer *tripleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onThreeFingerTap)];
        tripleTap.numberOfTouchesRequired = 3;
        tripleTap.numberOfTapsRequired = 1;
        tripleTap.cancelsTouchesInView = NO;
        tripleTap.delegate = self;
        [win addGestureRecognizer:tripleTap];

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(14, 110, 46, 46);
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
    b.titleLabel.font = [UIFont boldSystemFontOfSize:12];
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)buildPanelInWindow:(UIWindow *)win {
    CGFloat w = 338, h = 504;
    CGFloat x = (win.bounds.size.width - w) * 0.5;
    CGFloat y = (win.bounds.size.height - h) * 0.5;
    if (y < 28) y = 28;

    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(x, y, w, h)];
    panel.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.95];
    panel.layer.cornerRadius = 14;
    panel.layer.borderWidth = 1.0;
    panel.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
    panel.hidden = YES;

    // Draggable header
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 40)];
    UIPanGestureRecognizer *panelPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePanelPan:)];
    [header addGestureRecognizer:panelPan];
    [panel addSubview:header];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(14, 10, w - 92, 22)];
    title.text = @"Township 41.0.0 v5.0 全功能防封";
    title.textColor = [UIColor whiteColor];
    title.font = [UIFont boldSystemFontOfSize:14.5];
    [header addSubview:title];

    UIButton *hideBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    hideBtn.frame = CGRectMake(w - 78, 7, 38, 26);
    hideBtn.backgroundColor = [UIColor colorWithWhite:0.22 alpha:1.0];
    hideBtn.layer.cornerRadius = 6;
    [hideBtn setTitle:@"隐身" forState:UIControlStateNormal];
    [hideBtn setTitleColor:[UIColor colorWithRed:0.65 green:0.90 blue:1.0 alpha:1.0] forState:UIControlStateNormal];
    hideBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11];
    [hideBtn addTarget:self action:@selector(enterStealthHide) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:hideBtn];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(w - 36, 5, 30, 30);
    [closeBtn setTitle:@"X" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor lightGrayColor] forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    [closeBtn addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:closeBtn];

    // 3-Tab switcher
    UISegmentedControl *tabs = [[UISegmentedControl alloc] initWithItems:@[@"功能开关 (15)", @"数值修改", @"洗白/全套补给"]];
    tabs.frame = CGRectMake(14, 42, w - 28, 30);
    tabs.selectedSegmentIndex = 0;
    if (@available(iOS 13.0, *)) {
        tabs.selectedSegmentTintColor = [UIColor colorWithRed:0.14 green:0.50 blue:0.88 alpha:1.0];
    }
    [tabs setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor whiteColor],
                                   NSFontAttributeName: [UIFont boldSystemFontOfSize:11.5]}
                        forState:UIControlStateNormal];
    [tabs addTarget:self action:@selector(onTabChanged:) forControlEvents:UIControlEventValueChanged];
    self.tabControl = tabs;
    [panel addSubview:tabs];

    CGRect pageFrame = CGRectMake(0, 78, w, h - 108);
    CGFloat halfW = (w - 28 - 8) / 2.0;

    // ================= Page 1: Scrollable 15 Feature Toggles + Exp Multiplier =================
    UIView *tp = [[UIView alloc] initWithFrame:pageFrame];
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, pageFrame.size.height - 42)];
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

    // Exp Multiplier selector row (1x / 2x / 5x / 10x)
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

    CGFloat btnBarY = pageFrame.size.height - 36;
    [tp addSubview:[self makeButtonWithFrame:CGRectMake(14, btnBarY, halfW, 32)
                                       title:@"防封全开 (推荐组合)"
                                       color:[UIColor colorWithRed:0.14 green:0.55 blue:0.36 alpha:1.0]
                                      action:@selector(onAllTogglesOn)]];
    [tp addSubview:[self makeButtonWithFrame:CGRectMake(14 + halfW + 8, btnBarY, halfW, 32)
                                       title:@"纯护盾模式 (Reset)"
                                       color:[UIColor colorWithRed:0.62 green:0.22 blue:0.22 alpha:1.0]
                                      action:@selector(onAllTogglesOff)]];
    self.togglesPage = tp;
    [panel addSubview:tp];

    // ================= Page 2: Direct Resource Editor =================
    UIView *rp = [[UIView alloc] initWithFrame:pageFrame];
    rp.hidden = YES;

    UILabel *status = [[UILabel alloc] initWithFrame:CGRectMake(14, 2, w - 28, 48)];
    status.textColor = [UIColor colorWithRed:0.55 green:0.95 blue:0.65 alpha:1.0];
    status.font = [UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    status.numberOfLines = 3;
    status.text = @"Loading...";
    self.statusLabel = status;
    [rp addSubview:status];

    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"Add (+)", @"Set (=)"]];
    seg.frame = CGRectMake(14, 54, w - 28, 26);
    seg.selectedSegmentIndex = 0;
    if (@available(iOS 13.0, *)) {
        seg.selectedSegmentTintColor = [UIColor colorWithRed:0.16 green:0.48 blue:0.86 alpha:1.0];
    }
    [seg setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor whiteColor]} forState:UIControlStateNormal];
    self.modeControl = seg;
    [rp addSubview:seg];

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
    [rp addSubview:tf];

    NSArray<NSString *> *presets = @[@"1K", @"10K", @"100K", @"1M"];
    CGFloat pw = (w - 28 - 18) / 4.0;
    for (NSInteger i = 0; i < 4; i++) {
        UIButton *pb = [self makeButtonWithFrame:CGRectMake(14 + i * (pw + 6), 122, pw, 24)
                                           title:presets[i]
                                           color:[UIColor colorWithWhite:0.24 alpha:1.0]
                                          action:@selector(onPresetTap:)];
        pb.tag = i;
        [rp addSubview:pb];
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
        [rp addSubview:[self makeButtonWithFrame:CGRectMake(14 + col * (halfW + 8), gy + row * 34, halfW, 29)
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
    [rp addSubview:ck];

    [rp addSubview:[self makeButtonWithFrame:CGRectMake(14, cy + 34, halfW, 28)
                                       title:@"Read Key"
                                       color:[UIColor colorWithWhite:0.28 alpha:1.0]
                                      action:@selector(onCustomRead)]];
    [rp addSubview:[self makeButtonWithFrame:CGRectMake(14 + halfW + 8, cy + 34, halfW, 28)
                                       title:@"Apply Key"
                                       color:purple
                                      action:@selector(onCustomApply)]];
    [rp addSubview:[self makeButtonWithFrame:CGRectMake(14, cy + 68, w - 28, 28)
                                       title:@"Refresh Balance (刷新真实余额)"
                                       color:[UIColor colorWithWhite:0.22 alpha:1.0]
                                      action:@selector(refreshStatus)]];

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

    // Bottom Toast bar
    UILabel *toast = [[UILabel alloc] initWithFrame:CGRectMake(14, h - 28, w - 28, 20)];
    toast.textColor = [UIColor colorWithRed:1.0 green:0.86 blue:0.40 alpha:1.0];
    toast.font = [UIFont monospacedSystemFontOfSize:10.5 weight:UIFontWeightMedium];
    toast.textAlignment = NSTextAlignmentCenter;
    toast.text = @"v5.0 Ready | 长按球隐身 / 三指轻点唤出";
    self.toastLabel = toast;
    [panel addSubview:toast];

    self.panelView = panel;
    [win addSubview:panel];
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
    [self.amountField resignFirstResponder];
    [self.customKeyField resignFirstResponder];
    if (idx == 1) [self refreshStatus];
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
        // Keep Safe Zero-Spend ON; skip 10x Gain by default for anti-ban safety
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
    [[CMOverlayController shared] restoreSavedFlags];
    // Zero in-memory cheater flags immediately on boot
    volatile uint8_t *cf = (volatile uint8_t *)(MainImageSlide() + kVA_CheaterFlags);
    cf[0] = 0; cf[1] = 0; cf[2] = 0;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [[CMOverlayController shared] installOverlay];
    });
}
