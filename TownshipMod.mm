#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <stdint.h>
#import <string.h>

// ============================================================================
// Township (梦想城镇) v41.0.0 (com.playrix.township-ios)
// Non-Jailbreak Floating Mod Menu with Anti-Ban Shield (v4.1)
//
// Target Mach-O: Payload/t.app/t (arm64, base 0x100000000)
//   GameInfo::Instance()                  : 0x107CE5958
//   GameInfo::Instance() + 0x40 (DataMap) : 0x107CE5998
//   DataMap::GetInt(map, key, defaultVal) : 0x1020B225C
//   DataMap::SetInt(map, key, value)      : 0x1020B2ECC
//   GameInfo::GetLevel(gameInfo)          : 0x1033D1D34
//   UpdateCashGHash(int32_t cash)         : 0x10326C29C
//   LocalCheaterFlags (__DATA)            : 0x107C6B548..0x107C6B54A
//   Shared Toggle Flag Table (__DATA BSS) : 0x107D36000 (9 bytes)
// ============================================================================

static constexpr uintptr_t kVA_GameInfo        = 0x107CE5958ULL;
static constexpr uintptr_t kVA_GameInfoMap     = 0x107CE5998ULL;
static constexpr uintptr_t kVA_GetInt          = 0x1020B225CULL;
static constexpr uintptr_t kVA_SetInt          = 0x1020B2ECCULL;
static constexpr uintptr_t kVA_GetLevel        = 0x1033D1D34ULL;
static constexpr uintptr_t kVA_UpdateCashGHash = 0x10326C29CULL;
static constexpr uintptr_t kVA_CheaterFlags    = 0x107C6B548ULL;
static constexpr uintptr_t kVA_FlagTable       = 0x107D36000ULL;

enum TSFlagIndex : NSInteger {
    kFlagSpendCashAdd  = 0, // 绿钞消费反加
    kFlagSpendCoinsAdd = 1, // 金币消费反加
    kFlagSpendEventAdd = 2, // 活动/赛舟/通行证币反加
    kFlagBarnProdNoDec = 3, // 仓库商品/农作物消耗不减
    kFlagBarnMatNoDec  = 4, // 建材/扩地/矿井工具消耗不减
    kFlagBypassAC      = 5, // 屏蔽反作弊日志上报
    kFlagUnlimBarn     = 6, // 无限仓库容量 (9,999,999)
    kFlagInfLives      = 7, // 三消/小游戏体力不减
    kFlagGain10x       = 8, // 金币与绿钞获取 10 倍
    kFlagCount         = 9,
};

using FnGetInt          = int64_t (*)(void *map, const char *key, int64_t defaultVal);
using FnSetInt          = void (*)(void *map, const char *key, int64_t value);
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

static inline int64_t TSGetInt(const char *key) {
    FnGetInt fn = (FnGetInt)(MainImageSlide() + kVA_GetInt);
    return fn(GameInfoMapPtr(), key, 0);
}

static inline void TSSetInt(const char *key, int64_t val) {
    FnSetInt fn = (FnSetInt)(MainImageSlide() + kVA_SetInt);
    fn(GameInfoMapPtr(), key, val);
}

static inline int32_t TSGetLevel(void) {
    FnGetLevel fn = (FnGetLevel)(MainImageSlide() + kVA_GetLevel);
    return fn(GameInfoPtr());
}

static inline void TSUpdateCashGHash(int32_t cash) {
    FnUpdateCashGHash fn = (FnUpdateCashGHash)(MainImageSlide() + kVA_UpdateCashGHash);
    fn(cash);
}

static inline void TSCleanCheaterState(void) {
    volatile uint8_t *cf = (volatile uint8_t *)(MainImageSlide() + kVA_CheaterFlags);
    cf[0] = 0;
    cf[1] = 0;
    cf[2] = 0;
    TSSetInt("cheater", 0);
    TSSetInt("isHardCheater", 0);
    TSSetInt("isSoftCheater", 0);
    TSSetInt("localCheaterType", 0);
    TSSetInt("serverCheaterType", 0);
    int64_t curCash = TSGetInt("moneyCash");
    if (curCash >= 0) {
        TSUpdateCashGHash((int32_t)curCash);
    }
}

static inline int64_t TSApplyValue(const char *key, int64_t amount, BOOL setMode) {
    int64_t next = setMode ? amount : (TSGetInt(key) + amount);
    if (next < 0) next = 0;
    TSSetInt(key, next);
    if (strcmp(key, "moneyCash") == 0) {
        TSUpdateCashGHash((int32_t)next);
    }
    return next;
}

// ============================================================================
// Floating Mod Menu UI (3 Tabs: Toggles + Resources + Quick Kits)
// ============================================================================

@interface TSModMenuController : NSObject <UITextFieldDelegate>
@property (nonatomic, strong) UIButton *floatButton;
@property (nonatomic, strong) UIView *panelView;
@property (nonatomic, strong) UISegmentedControl *tabControl;
@property (nonatomic, strong) UIView *togglesPage;
@property (nonatomic, strong) UIView *resourcesPage;
@property (nonatomic, strong) UIView *kitsPage;
@property (nonatomic, strong) NSMutableArray<UISwitch *> *switches;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *toastLabel;
@property (nonatomic, strong) UITextField *amountField;
@property (nonatomic, strong) UITextField *customKeyField;
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, assign) BOOL panelVisible;
+ (instancetype)shared;
- (void)restoreSavedFlags;
- (void)installOverlay;
@end

@implementation TSModMenuController

+ (instancetype)shared {
    static TSModMenuController *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[TSModMenuController alloc] init];
        inst.switches = [NSMutableArray array];
    });
    return inst;
}

- (NSString *)defaultsKeyForFlag:(NSInteger)idx {
    return [NSString stringWithFormat:@"tsmod_v40_flag_%ld", (long)idx];
}

- (void)setFlag:(NSInteger)idx enabled:(BOOL)enabled persist:(BOOL)persist {
    if (idx < 0 || idx >= kFlagCount) return;
    FlagTablePtr()[idx] = enabled ? 1 : 0;
    if (persist) {
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        [ud setBool:enabled forKey:[self defaultsKeyForFlag:idx]];
        [ud synchronize];
    }
}

- (BOOL)savedFlag:(NSInteger)idx {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    NSString *k = [self defaultsKeyForFlag:idx];
    if ([ud objectForKey:k] == nil) {
        // Safe default boot: only anti-cheat telemetry mute ON initially
        return (idx == kFlagBypassAC);
    }
    return [ud boolForKey:k];
}

- (void)restoreSavedFlags {
    for (NSInteger i = 0; i < kFlagCount; i++) {
        BOOL on = [self savedFlag:i];
        [self setFlag:i enabled:on persist:NO];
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

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(14, 110, 48, 48);
        btn.backgroundColor = [UIColor colorWithRed:0.10 green:0.54 blue:0.94 alpha:0.92];
        btn.layer.cornerRadius = 24;
        btn.layer.borderWidth = 2.0;
        btn.layer.borderColor = [UIColor whiteColor].CGColor;
        btn.layer.shadowColor = [UIColor blackColor].CGColor;
        btn.layer.shadowOpacity = 0.4;
        btn.layer.shadowRadius = 4;
        btn.layer.shadowOffset = CGSizeMake(0, 2);
        [btn setTitle:@"MOD" forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:12];
        [btn addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [btn addGestureRecognizer:pan];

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
    CGFloat w = 330, h = 486;
    CGFloat x = (win.bounds.size.width - w) * 0.5;
    CGFloat y = (win.bounds.size.height - h) * 0.5;
    if (y < 32) y = 32;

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

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(14, 10, w - 54, 22)];
    title.text = @"Township 41.0.0 Mod v4.1 防封版";
    title.textColor = [UIColor whiteColor];
    title.font = [UIFont boldSystemFontOfSize:15];
    [header addSubview:title];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(w - 38, 5, 30, 30);
    [closeBtn setTitle:@"X" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor lightGrayColor] forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    [closeBtn addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:closeBtn];

    // 3-Tab switcher
    UISegmentedControl *tabs = [[UISegmentedControl alloc] initWithItems:@[@"功能开关", @"数值修改", @"快捷补给"]];
    tabs.frame = CGRectMake(14, 42, w - 28, 30);
    tabs.selectedSegmentIndex = 0;
    if (@available(iOS 13.0, *)) {
        tabs.selectedSegmentTintColor = [UIColor colorWithRed:0.14 green:0.50 blue:0.88 alpha:1.0];
    }
    [tabs setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor whiteColor],
                                   NSFontAttributeName: [UIFont boldSystemFontOfSize:12]}
                        forState:UIControlStateNormal];
    [tabs addTarget:self action:@selector(onTabChanged:) forControlEvents:UIControlEventValueChanged];
    self.tabControl = tabs;
    [panel addSubview:tabs];

    CGRect pageFrame = CGRectMake(0, 78, w, h - 108);
    CGFloat halfW = (w - 28 - 8) / 2.0;

    // ================= Page 1: Scrollable 9 Feature Toggles =================
    UIView *tp = [[UIView alloc] initWithFrame:pageFrame];
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, pageFrame.size.height - 42)];
    scroll.showsVerticalScrollIndicator = YES;
    scroll.alwaysBounceVertical = YES;

    NSArray<NSDictionary *> *toggleDefs = @[
        @{@"t": @"绿钞消费反加",           @"d": @"花绿钞改为增加 (moneyCash)",         @"i": @(kFlagSpendCashAdd)},
        @{@"t": @"金币消费反加",           @"d": @"花金币改为增加 (money)",             @"i": @(kFlagSpendCoinsAdd)},
        @{@"t": @"活动/赛舟/通行证反加",   @"d": @"Event / Regata / SP 消费反加",       @"i": @(kFlagSpendEventAdd)},
        @{@"t": @"仓库商品消耗不减",       @"d": @"农作物/工厂产品只增不减",            @"i": @(kFlagBarnProdNoDec)},
        @{@"t": @"建筑与扩地材料不减",     @"d": @"砖/玻璃/钉/锤/油漆等不扣",           @"i": @(kFlagBarnMatNoDec)},
        @{@"t": @"无限仓库容量 (999万)",   @"d": @"仓库上限锁定 9,999,999 (不改档)",    @"i": @(kFlagUnlimBarn)},
        @{@"t": @"三消/小游戏体力不减",    @"d": @"消耗生命时不扣减 (无限体力)",        @"i": @(kFlagInfLives)},
        @{@"t": @"金币与绿钞 10 倍收益",   @"d": @"收获/订单/奖励获取自动 x10",         @"i": @(kFlagGain10x)},
        @{@"t": @"深度防封禁护盾 (Anti-Ban)", @"d": @"20处反作弊/封号/上报已全局阻断", @"i": @(kFlagBypassAC)},
    ];

    [self.switches removeAllObjects];
    CGFloat rowY = 4;
    for (NSDictionary *def in toggleDefs) {
        NSInteger idx = [def[@"i"] integerValue];
        UIView *row = [[UIView alloc] initWithFrame:CGRectMake(14, rowY, w - 28, 46)];
        row.backgroundColor = [UIColor colorWithWhite:0.14 alpha:1.0];
        row.layer.cornerRadius = 8;

        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(10, 5, w - 98, 20)];
        lbl.text = def[@"t"];
        lbl.textColor = [UIColor whiteColor];
        lbl.font = [UIFont boldSystemFontOfSize:13];
        [row addSubview:lbl];

        UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(10, 25, w - 98, 16)];
        sub.text = def[@"d"];
        sub.textColor = [UIColor colorWithWhite:0.66 alpha:1.0];
        sub.font = [UIFont systemFontOfSize:11];
        [row addSubview:sub];

        UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectMake(w - 28 - 60, 7, 51, 31)];
        sw.tag = idx;
        sw.onTintColor = [UIColor colorWithRed:0.18 green:0.75 blue:0.42 alpha:1.0];
        sw.on = (FlagTablePtr()[idx] != 0);
        [sw addTarget:self action:@selector(onToggleSwitch:) forControlEvents:UIControlEventValueChanged];
        [row addSubview:sw];
        [self.switches addObject:sw];

        [scroll addSubview:row];
        rowY += 51;
    }
    scroll.contentSize = CGSizeMake(w, rowY + 4);
    [tp addSubview:scroll];

    CGFloat btnBarY = pageFrame.size.height - 36;
    [tp addSubview:[self makeButtonWithFrame:CGRectMake(14, btnBarY, halfW, 32)
                                       title:@"一键全开 (All ON)"
                                       color:[UIColor colorWithRed:0.14 green:0.55 blue:0.36 alpha:1.0]
                                      action:@selector(onAllTogglesOn)]];
    [tp addSubview:[self makeButtonWithFrame:CGRectMake(14 + halfW + 8, btnBarY, halfW, 32)
                                       title:@"仅保留防上报 (Safe)"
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
    tf.text = @"100000";
    tf.delegate = self;
    tf.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 8, 30)];
    tf.leftViewMode = UITextFieldViewModeAlways;
    self.amountField = tf;
    [rp addSubview:tf];

    NSArray<NSString *> *presets = @[@"10K", @"100K", @"1M", @"10M"];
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
    NSArray<NSDictionary *> *grid = @[
        @{@"t": @"Coins (金币)",       @"s": @"onCoins",      @"c": amber},
        @{@"t": @"Cash (绿钞)",        @"s": @"onCash",       @"c": green},
        @{@"t": @"Exp (经验)",         @"s": @"onExp",        @"c": blue},
        @{@"t": @"EventCash (活动币)", @"s": @"onEventCash",  @"c": blue},
        @{@"t": @"Regata (赛舟币)",    @"s": @"onRegataCash", @"c": blue},
        @{@"t": @"SPCash (通行证币)",  @"s": @"onSPCash",     @"c": blue},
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
    ck.text = @"nailMatCounter";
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
                                       title:@"Refresh Balance (刷新)"
                                       color:[UIColor colorWithWhite:0.22 alpha:1.0]
                                      action:@selector(refreshStatus)]];

    self.resourcesPage = rp;
    [panel addSubview:rp];

    // ================= Page 3: Quick Supply Kits =================
    UIView *kp = [[UIView alloc] initWithFrame:pageFrame];
    kp.hidden = YES;

    UILabel *kHint = [[UILabel alloc] initWithFrame:CGRectMake(14, 4, w - 28, 34)];
    kHint.text = @"点击即刻发放常用物资与豪包（直接写入 DataMap，立即生效）";
    kHint.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    kHint.font = [UIFont systemFontOfSize:11.5];
    kHint.numberOfLines = 2;
    [kp addSubview:kHint];

    NSArray<NSDictionary *> *kits = @[
        @{@"t": @"一键清理作弊标记 & 对齐绿钞哈希",    @"s": @"onKitCleanBan", @"c": [UIColor colorWithRed:0.12 green:0.62 blue:0.44 alpha:1.0]},
        @{@"t": @"防封安全富豪包 (金币+500K 绿钞+50K)", @"s": @"onKitRich",     @"c": amber},
        @{@"t": @"仓库升级三件套 +100 (钉/锤/红油漆)",   @"s": @"onKitBarnUp",   @"c": green},
        @{@"t": @"全套金属锭 +100 (铜/银/金/白金锭)",   @"s": @"onKitBullions", @"c": blue},
        @{@"t": @"幸运屋四叶草 +100 (cloverCounter)",   @"s": @"onKitClover",   @"c": purple},
        @{@"t": @"三消体力补满 +50 (match3Life)",       @"s": @"onKitLives",    @"c": [UIColor colorWithRed:0.74 green:0.24 blue:0.36 alpha:1.0]},
        @{@"t": @"宝石礼券 +100 & 活动币各 +100K",      @"s": @"onKitEvents",   @"c": [UIColor colorWithRed:0.12 green:0.56 blue:0.64 alpha:1.0]},
    ];
    CGFloat ky = 44;
    for (NSDictionary *k in kits) {
        [kp addSubview:[self makeButtonWithFrame:CGRectMake(14, ky, w - 28, 40)
                                           title:k[@"t"]
                                           color:k[@"c"]
                                          action:NSSelectorFromString(k[@"s"])]];
        ky += 47;
    }

    self.kitsPage = kp;
    [panel addSubview:kp];

    // Bottom Toast bar
    UILabel *toast = [[UILabel alloc] initWithFrame:CGRectMake(14, h - 28, w - 28, 20)];
    toast.textColor = [UIColor colorWithRed:1.0 green:0.86 blue:0.40 alpha:1.0];
    toast.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightMedium];
    toast.textAlignment = NSTextAlignmentCenter;
    toast.text = @"v4.1 Anti-Ban Shield Active";
    self.toastLabel = toast;
    [panel addSubview:toast];

    self.panelView = panel;
    [win addSubview:panel];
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
    [self setFlag:sw.tag enabled:sw.isOn persist:YES];
    [self showToast:[NSString stringWithFormat:@"Toggle #%ld -> %@", (long)sw.tag, sw.isOn ? @"ON" : @"OFF"]];
}

- (void)onAllTogglesOn {
    for (UISwitch *sw in self.switches) {
        [sw setOn:YES animated:YES];
        [self setFlag:sw.tag enabled:YES persist:YES];
    }
    [self showToast:@"All 9 Features -> ON"];
}

- (void)onAllTogglesOff {
    for (UISwitch *sw in self.switches) {
        BOOL keep = (sw.tag == kFlagBypassAC);
        [sw setOn:keep animated:YES];
        [self setFlag:sw.tag enabled:keep persist:YES];
    }
    [self showToast:@"Cheats OFF (Anti-Report ON)"];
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
    int32_t lvl   = TSGetLevel();
    int64_t coins = TSGetInt("money");
    int64_t cash  = TSGetInt("moneyCash");
    int64_t exp   = TSGetInt("experience");
    int64_t ev    = TSGetInt("EventCash");
    int64_t reg   = TSGetInt("RegataCash");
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
    static const char *vals[4] = {"10000", "100000", "1000000", "10000000"};
    if (sender.tag >= 0 && sender.tag < 4) {
        self.amountField.text = [NSString stringWithUTF8String:vals[sender.tag]];
        [self showToast:[NSString stringWithFormat:@"Amount = %@", self.amountField.text]];
    }
}

- (void)applyKey:(const char *)key label:(NSString *)label {
    int64_t next = TSApplyValue(key, [self inputAmount], [self isSetMode]);
    [self refreshStatus];
    [self showToast:[NSString stringWithFormat:@"%@ -> %lld", label, next]];
}

- (void)onCoins      { [self applyKey:"money"      label:@"Coins"]; }
- (void)onCash       { [self applyKey:"moneyCash"  label:@"Cash"]; }
- (void)onExp        { [self applyKey:"experience" label:@"Exp"]; }
- (void)onEventCash  { [self applyKey:"EventCash"  label:@"EventCash"]; }
- (void)onRegataCash { [self applyKey:"RegataCash" label:@"RegataCash"]; }
- (void)onSPCash     { [self applyKey:"SPCash"     label:@"SPCash"]; }

- (void)onCustomRead {
    [self.customKeyField resignFirstResponder];
    NSString *k = [self.customKeyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (k.length == 0) return;
    int64_t val = TSGetInt(k.UTF8String);
    [self showToast:[NSString stringWithFormat:@"%@ = %lld", k, val]];
}

- (void)onCustomApply {
    NSString *k = [self.customKeyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (k.length == 0) return;
    int64_t next = TSApplyValue(k.UTF8String, [self inputAmount], [self isSetMode]);
    [self showToast:[NSString stringWithFormat:@"%@ -> %lld", k, next]];
}

// ================= Quick Kits =================

- (void)onKitCleanBan {
    TSCleanCheaterState();
    [self showToast:@"已清零作弊标记并同步合法 GHash"];
}

- (void)onKitRich {
    TSApplyValue("money",     500000, NO);
    TSApplyValue("moneyCash", 50000,  NO);
    [self showToast:@"安全包已发: +500K Coins, +50K Cash (GHash OK)"];
}

- (void)onKitBarnUp {
    TSApplyValue("nailMatCounter",     100, NO);
    TSApplyValue("hammerMatCounter",   100, NO);
    TSApplyValue("paintRedMatCounter", 100, NO);
    [self showToast:@"仓库升级三件套各 +100"];
}

- (void)onKitBullions {
    TSApplyValue("BronzeBullionCounter",   100, NO);
    TSApplyValue("SilverBullionCounter",   100, NO);
    TSApplyValue("GoldBullionCounter",     100, NO);
    TSApplyValue("PlatinumBullionCounter", 100, NO);
    [self showToast:@"铜/银/金/白金锭各 +100"];
}

- (void)onKitClover {
    int64_t v = TSApplyValue("cloverCounter", 100, NO);
    [self showToast:[NSString stringWithFormat:@"四叶草 +100 (当前: %lld)", v]];
}

- (void)onKitLives {
    int64_t v = TSApplyValue("match3LifeCounter", 50, NO);
    [self showToast:[NSString stringWithFormat:@"三消体力 +50 (当前: %lld)", v]];
}

- (void)onKitGems {
    TSApplyValue("gemsCounter",    100, NO);
    TSApplyValue("couponsCounter", 100, NO);
    [self showToast:@"宝石与礼券各 +100"];
}

- (void)onKitEvents {
    TSApplyValue("gemsCounter",    100,    NO);
    TSApplyValue("couponsCounter", 100,    NO);
    TSApplyValue("EventCash",      100000, NO);
    TSApplyValue("RegataCash",     100000, NO);
    TSApplyValue("SPCash",         100000, NO);
    [self showToast:@"宝石礼券+100 & 活动/赛舟/通行证币+100K"];
}

@end

__attribute__((constructor))
static void TownshipModEntry(void) {
    [[TSModMenuController shared] restoreSavedFlags];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [[TSModMenuController shared] installOverlay];
    });
}
