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
// Township (梦想城镇) v41.1.0 CN (com.plrx.township-cn)
// All-in-One Ultra Anti-Ban & Black-Tech Ultimate Floating Menu (v6.2)
// Stealth Dylib Name: libCoreMetrics.dylib
//
// v6.2 (41.1.0 Full Adaptation on top of v6.1 FullFix):
//   1. Unified SP_Boost* Engine Bridges (0x102F039FC / 0x102F03D48 / 0x102F03F44 / 0x102F03FE4):
//      - 99% Harvest & Farms Speedup (Instant Crops & Animals)
//      - 99% Factory Production Speedup (All 40 Factories)
//      - 99% Train & Airplane Speedup + 2x Train Materials
//      - 99% Building Construction Speedup
//      - 1000% (10x) Helicopter Order Coins Bonus
//      - Full Golden Pass Perks (2x Market / Mine / Lab / Clover / Clan Help)
//   2. 99% Island Ship Speedup (Ship::SetTimer @ 0x1027A034C + in-flight instant boost).
//   3. Native All 7 Coupons (Load/Dealer/Factory/Train/Island/Expansion/Barn) +1000,
//      3-Color Gems (gem1/gem2/gem3, no barn space) +1000, Pearls (pearlCounter) +1000.
//   4. One-Tap Max Level for All 40 Factories + 3 Trains + 4 Islands (IndustryUpgradeManager).
//   5. Current Season Pass Golden Ticket Activation + Instant Max Points (claim all rewards).
//   6. Official set_level Real Level Customizer (up to Lv.1100, exact synced exp, anti-ban).
//   7. Live All Skins Unlock (0x1027BB730) + All Frames/Avatars/Signs/Badges/Styles Unlock.
// ============================================================================

static constexpr uintptr_t kVA_GameInfo          = 0x107CCF858ULL;
static constexpr uintptr_t kVA_GameInfoMap       = 0x107CCF898ULL;
static constexpr uintptr_t kVA_GameInfoDirty     = 0x107CCF9E8ULL;
static constexpr uintptr_t kVA_MaterialTableVec  = 0x107CCDA28ULL; // std::vector<MaterialInfo>, stride 0x140
static constexpr uintptr_t kVA_ActiveSPList      = 0x107C57810ULL; // { ptr* begin, uint64_t count }
static constexpr uintptr_t kVA_IslandsMgrPtr     = 0x107CC2068ULL;
static constexpr uintptr_t kVA_FactoryMgrPtr     = 0x107CB1848ULL;
static constexpr uintptr_t kVA_BuildingMgrPtr    = 0x107CC0280ULL;
static constexpr uintptr_t kVA_SaveGame          = 0x1033EFE70ULL;
static constexpr uintptr_t kVA_AddCoinsWrap      = 0x1033F97E8ULL;
static constexpr uintptr_t kVA_AddCashWrap       = 0x1033F98F4ULL;
static constexpr uintptr_t kVA_AddExperience     = 0x10341B490ULL;
static constexpr uintptr_t kVA_SetExperience     = 0x10342689CULL;
static constexpr uintptr_t kVA_SetMaterialCount  = 0x10341C0D0ULL;
static constexpr uintptr_t kVA_AddCoupons        = 0x10341C668ULL;
static constexpr uintptr_t kVA_AddBarnCoupon     = 0x10341B88CULL;
static constexpr uintptr_t kVA_AddExpandCoupon   = 0x10341BAA0ULL;
static constexpr uintptr_t kVA_LevelMgrUpdate    = 0x101E1D1D4ULL;
static constexpr uintptr_t kVA_LevelMgrExpNext   = 0x101E21B64ULL;
static constexpr uintptr_t kVA_BonusObjCtor      = 0x1012EBCFCULL;
static constexpr uintptr_t kVA_CostBufCtor       = 0x10297FDA8ULL;
static constexpr uintptr_t kVA_HasNextUpgrade    = 0x10297FEC8ULL;
static constexpr uintptr_t kVA_GetFactoryNextUp  = 0x102981CC8ULL;
static constexpr uintptr_t kVA_GetTrainNextUp    = 0x102981FDCULL;
static constexpr uintptr_t kVA_GetIslandNextUp   = 0x10298216CULL;
static constexpr uintptr_t kVA_UpgradeFactory    = 0x102980F8CULL;
static constexpr uintptr_t kVA_UpgradeTrain      = 0x10298148CULL;
static constexpr uintptr_t kVA_UpgradeIsland     = 0x10298172CULL;
static constexpr uintptr_t kVA_PostUpFactory     = 0x102982658ULL;
static constexpr uintptr_t kVA_IsHomeIsland      = 0x10027F428ULL;
static constexpr uintptr_t kVA_GetIslandsVec     = 0x10076053CULL;
static constexpr uintptr_t kVA_GetFactoriesVec   = 0x100366F38ULL;
static constexpr uintptr_t kVA_FreeStrVec        = 0x10008B8B0ULL;
static constexpr uintptr_t kVA_ShipTimerChanged  = 0x101D8F020ULL;
static constexpr uintptr_t kVA_SPEnsureList      = 0x102F01C88ULL;
static constexpr uintptr_t kVA_SPActivateTicket  = 0x1026AF7A0ULL;
static constexpr uintptr_t kVA_SPAddPoints       = 0x1026B9EF0ULL;
static constexpr uintptr_t kVA_SPGetMaxPoints    = 0x1026B6178ULL;
static constexpr uintptr_t kVA_SPIsRunning       = 0x1026BA8C4ULL;
static constexpr uintptr_t kVA_ProfRefreshAll    = 0x10223BDD8ULL;
static constexpr uintptr_t kVA_SendUIMessage     = 0x101C92248ULL;
static constexpr uintptr_t kVA_GetInt            = 0x1027B3604ULL;
static constexpr uintptr_t kVA_SetInt            = 0x1027B4274ULL;
static constexpr uintptr_t kVA_SetBool           = 0x1027B43BCULL;
static constexpr uintptr_t kVA_RemoveKey         = 0x1027B47D8ULL;
static constexpr uintptr_t kVA_GetLevel          = 0x1033DD52CULL;
static constexpr uintptr_t kVA_UpdateCashGHash   = 0x1001C4F80ULL;
static constexpr uintptr_t kVA_CheaterFlags      = 0x107BF64D8ULL;
static constexpr uintptr_t kVA_FlagTable         = 0x107D0E000ULL;
static constexpr uintptr_t kVA_TickCallbackSlot  = 0x107D0E010ULL; // void (*)(void)
static constexpr uintptr_t kVA_TickPendingFlag   = 0x107D0E018ULL; // volatile uint8_t
static constexpr uintptr_t kVA_SPActiveSlot      = 0x107D0E040ULL; // int32_t (*)(const CMCppString *)
static constexpr uintptr_t kVA_SPLevelSlot       = 0x107D0E048ULL; // int32_t (*)(const CMCppString *)
static constexpr uintptr_t kVA_SPValueSlot       = 0x107D0E050ULL; // double  (*)(const CMCppString *, int32_t)
static constexpr uintptr_t kVA_ProfilePtrSlot    = 0x107D0E058ULL; // void *PlayerProfile captured live
static constexpr int64_t   kShadowXorKey         = 0x1E5D6A06LL;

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
    // v6.0 Extended Flags (mapped to FLAG_TABLE_VA + 0x20 .. +0x28)
    kFlagSpeedHarvest  = 16, // 植物种植 & 畜牧 99% 秒成熟
    kFlagSpeedBuild    = 17, // 建筑建造 99% 秒建成
    kFlagSpeedFactory  = 18, // 全部 40 个工厂订单 99% 秒生产
    kFlagSpeedTrainAir = 19, // 火车 & 飞机订单 99% 秒到站 + 双倍建材
    kFlagSpeedIsland   = 20, // 海岛轮船 99% 秒返航
    kFlagHeliCoins10x  = 21, // 直升机订单额外获得金币 1000% (10倍)
    kFlagGoldenPass    = 22, // 黄金通行证解锁 & 全特权 (市场2x/矿井/实验/互助)
    kFlagAllSkins      = 23, // 全皮肤解锁 (火车/船/机/直升机/港口/车站/城镇)
    kFlagAllProfile    = 24, // 全头像框 / 彩色字体 / 徽章解锁
    kFlagCount         = 25,
};

// Apple arm64 libc++ std::string ABI layout (verified in binary: byte[23] >= 0 -> SSO short string)
struct CMCppString {
    union {
        struct {
            char data[23];
            uint8_t size;
        } s;
        struct {
            const char *ptr;
            uint64_t size;
            uint64_t cap;
        } l;
    } u;
};
static_assert(sizeof(CMCppString) == 24, "CMCppString must be 24 bytes");

static inline void CMInitCppString(CMCppString *out, const char *cstr) {
    memset(out, 0, sizeof(*out));
    if (!cstr) return;
    size_t n = strlen(cstr);
    if (n <= 22) {
        memcpy(out->u.s.data, cstr, n);
        out->u.s.data[n] = '\0';
        out->u.s.size = (uint8_t)n;
    } else {
        out->u.l.ptr  = cstr;
        out->u.l.size = (uint64_t)n;
        out->u.l.cap  = ((uint64_t)n + 1ULL) | (1ULL << 63);
    }
}

static inline const char *CMReadCppString(const uint8_t *raw, size_t *outLen) {
    if (!raw) { if (outLen) *outLen = 0; return ""; }
    int8_t tag = (int8_t)raw[23];
    if (tag < 0) {
        const char *p = *(const char *const *)raw;
        uint64_t sz   = *(const uint64_t *)(raw + 8);
        if (outLen) *outLen = (size_t)sz;
        return p ? p : "";
    } else {
        if (outLen) *outLen = (size_t)(uint8_t)tag;
        return (const char *)raw;
    }
}

struct CMXorInt {
    uint32_t enc;
    uint32_t key;
};
static_assert(sizeof(CMXorInt) == 8, "CMXorInt must be 8 bytes");

struct CMFactoryStrVec {
    CMCppString *beginPtr;
    CMCppString *endPtr;
    CMCppString *capPtr;
};
static_assert(sizeof(CMFactoryStrVec) == 24, "CMFactoryStrVec must be 24 bytes");

using FnGetInt           = int64_t (*)(void *map, const char *key, int64_t defaultVal);
using FnSetInt           = void (*)(void *map, const char *key, int64_t value);
using FnSetBool          = void (*)(void *map, const char *key, bool value);
using FnRemoveKey        = void (*)(void *map, const char *key);
using FnGetLevel         = int32_t (*)(void *gameInfo);
using FnUpdateCashGHash  = void (*)(int32_t cash);
using FnSaveGame         = void (*)(void *gameInfo, uint64_t params);
using FnAddCoinsWrap     = void (*)(void *gameInfo, int32_t amount, const CMCppString *src, bool notifyHUD);
using FnAddCashWrap      = void (*)(void *gameInfo, int32_t amount, const CMCppString *src, const CMXorInt *xParam, bool notifyHUD, bool isPaid);
using FnAddExperience    = void (*)(void *gameInfo, int32_t delta, const CMCppString *src);
using FnSetExperience    = void (*)(void *gameInfo, const int64_t *newExpPtr);
using FnSetMaterialCount = void (*)(void *gameInfo, const CMCppString *matId, int32_t newCount);
using FnAddCoupons       = void (*)(void *gameInfo, int32_t couponEnum, const CMXorInt *delta, const CMCppString *src);
using FnAddFreeCoupon    = void (*)(void *gameInfo, int32_t delta, const CMCppString *src);
using FnLevelMgrUpdate   = void (*)(void *levelMgr);
using FnLevelMgrExpNext  = int64_t (*)(void *levelMgr);
using FnBonusObjCtor     = void (*)(void *bonusObj);
using FnCostBufCtor      = void (*)(void *costBuf);
using FnHasNextUpgrade   = bool (*)(const void *bonusObj);
using FnGetFactoryNextUp = void (*)(void *upMgr, const CMCppString *factoryId, void *bonusObj, void *costBuf);
using FnGetTrainNextUp   = void (*)(void *upMgr, int32_t trainId, void *bonusObj, void *costBuf);
using FnGetIslandNextUp  = void (*)(void *upMgr, const CMCppString *islandId, void *bonusObj, void *costBuf);
using FnUpgradeFactory   = void (*)(void *upMgr, const CMCppString *factoryId, const void *bonusObj);
using FnUpgradeTrain     = void (*)(void *upMgr, int32_t trainId, const void *bonusObj);
using FnUpgradeIsland    = void (*)(void *upMgr, const CMCppString *islandId, const void *bonusObj);
using FnPostUpFactory    = void (*)(void *upMgr, int32_t arg);
using FnIsHomeIsland     = bool (*)(const void *islandPtr);
using FnGetIslandsVec    = const void *(*)(void *islandsMgr);
using FnFreeStrVec       = void (*)(CMFactoryStrVec **vecPtrAddr);
using FnShipTimerChanged = void (*)(void *islandsMgr, const CMCppString *islandId, double scale);
using FnSPEnsureList     = void (*)(void);
using FnSPActivateTicket = void (*)(void *spData, bool sendClanGift, bool flag2);
using FnSPAddPoints      = void (*)(void *spData, int32_t delta);
using FnSPGetMaxPoints   = int32_t (*)(void *spRewardsSub);
using FnSPIsRunning      = bool (*)(void *spEntry);
using FnProfRefreshAll   = void (*)(void *profilePtr);
using FnSendUIMessage    = void (*)(const CMCppString *target, const CMCppString *msg);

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

static inline volatile uint8_t *CMFlagSlotPtr(NSInteger idx) {
    volatile uint8_t *base = FlagTablePtr();
    if (idx < 16) return base + idx;
    return base + 0x20 + (idx - 16);
}

static inline void *GameInfoPtr(void) {
    return (void *)(MainImageSlide() + kVA_GameInfo);
}

static inline void *GameInfoMapPtr(void) {
    return (void *)(MainImageSlide() + kVA_GameInfoMap);
}

static inline BOOL CMIsGameLoaded(void) {
    uint8_t *gi = (uint8_t *)GameInfoPtr();
    return gi && gi[0x985] != 0;
}

static inline void CMMarkGameInfoDirty(void) {
    volatile uint8_t *dirty = (volatile uint8_t *)(MainImageSlide() + kVA_GameInfoDirty);
    *dirty = 1;
}

static inline int64_t CMGetInt(const char *key) {
    FnGetInt fn = (FnGetInt)(MainImageSlide() + kVA_GetInt);
    return fn(GameInfoMapPtr(), key, 0);
}

static inline void CMSetInt(const char *key, int64_t val) {
    FnSetInt fn = (FnSetInt)(MainImageSlide() + kVA_SetInt);
    fn(GameInfoMapPtr(), key, val);
    CMMarkGameInfoDirty();
}

static inline void CMSetBool(const char *key, bool val) {
    FnSetBool fn = (FnSetBool)(MainImageSlide() + kVA_SetBool);
    fn(GameInfoMapPtr(), key, val);
    CMMarkGameInfoDirty();
}

static inline void CMRemoveKey(const char *key) {
    FnRemoveKey fn = (FnRemoveKey)(MainImageSlide() + kVA_RemoveKey);
    fn(GameInfoMapPtr(), key);
    CMMarkGameInfoDirty();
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

// ================= Native Game-Thread Operations =================

static inline void CMNotifyMaterialUIUpdate(void) {
    CMCppString panel, msg;
    CMInitCppString(&panel, "OpenConditions");
    CMInitCppString(&msg,   "UpdateAddPanel");
    FnSendUIMessage fn = (FnSendUIMessage)(MainImageSlide() + kVA_SendUIMessage);
    fn(&panel, &msg);
}

static inline int64_t CMNativeApplyCoinsOnGameThread(int64_t amount, BOOL setMode) {
    int64_t cur = CMGetInt("money");
    int64_t target = setMode ? amount : (cur + amount);
    if (target < 0) target = 0;
    if (target > 2000000000LL) target = 2000000000LL;

    // Temporarily suppress 10x gain while calling native AddCoinsWrapper so amount is exact
    volatile uint8_t *flags = FlagTablePtr();
    uint8_t savedGain10x = flags[kFlagGain10x];
    flags[kFlagGain10x] = 0;

    CMCppString src;
    CMInitCppString(&src, "reward");
    FnAddCoinsWrap fnAdd = (FnAddCoinsWrap)(MainImageSlide() + kVA_AddCoinsWrap);

    if (target > cur) {
        int64_t diff = target - cur;
        int32_t delta = (diff > 2000000000LL) ? 2000000000 : (int32_t)diff;
        fnAdd(GameInfoPtr(), delta, &src, true);
    } else if (target < cur) {
        CMSetInt("money", target);
    }

    flags[kFlagGain10x] = savedGain10x;
    return CMGetInt("money");
}

static inline int64_t CMNativeApplyCashOnGameThread(int64_t amount, BOOL setMode) {
    int64_t cur = CMGetInt("moneyCash");
    int64_t target = setMode ? amount : (cur + amount);
    if (target < 0) target = 0;
    if (target > 1500000000LL) target = 1500000000LL;

    volatile uint8_t *flags = FlagTablePtr();
    uint8_t savedGain10x = flags[kFlagGain10x];
    flags[kFlagGain10x] = 0;

    CMCppString src;
    CMInitCppString(&src, "reward");
    CMXorInt xZero;
    xZero.key = 0x5A3C9E17U;
    xZero.enc = 0x5A3C9E17U; // decodes to 0
    FnAddCashWrap fnAdd = (FnAddCashWrap)(MainImageSlide() + kVA_AddCashWrap);

    if (target > cur) {
        int64_t diff = target - cur;
        int32_t delta = (diff > 1500000000LL) ? 1500000000 : (int32_t)diff;
        fnAdd(GameInfoPtr(), delta, &src, &xZero, true, false);
    } else if (target < cur) {
        CMSetInt("moneyCash", target);
    }

    flags[kFlagGain10x] = savedGain10x;
    int64_t finalCash = CMGetInt("moneyCash");
    CMRebalanceCashLedger(finalCash);
    return finalCash;
}

static inline int64_t CMNativeApplyExpOnGameThread(int64_t amount, BOOL setMode) {
    int64_t cur = CMGetInt("experience");
    int64_t next = setMode ? amount : (cur + amount);
    if (next < 0) next = 0;
    FnSetExperience fnExp = (FnSetExperience)(MainImageSlide() + kVA_SetExperience);
    fnExp(GameInfoPtr(), &next);
    CMSyncShadowIfNeeded("experience", next);
    CMMarkGameInfoDirty();
    return CMGetInt("experience");
}

static inline int64_t CMNativeApplyMaterialOnGameThread(const char *matKey, int64_t amount, BOOL setMode) {
    int64_t cur = CMGetInt(matKey);
    int64_t next = setMode ? amount : (cur + amount);
    if (next < 0) next = 0;
    if (next > 999999LL) next = 999999LL;

    CMCppString s;
    CMInitCppString(&s, matKey);
    FnSetMaterialCount fnMat = (FnSetMaterialCount)(MainImageSlide() + kVA_SetMaterialCount);
    fnMat(GameInfoPtr(), &s, (int32_t)next);
    CMSyncShadowIfNeeded(matKey, next);
    CMMarkGameInfoDirty();
    return CMGetInt(matKey);
}

static inline int64_t CMNativeApplyGenericKeyOnGameThread(const char *key, int64_t amount, BOOL setMode) {
    if (strcmp(key, "money") == 0)      return CMNativeApplyCoinsOnGameThread(amount, setMode);
    if (strcmp(key, "moneyCash") == 0)  return CMNativeApplyCashOnGameThread(amount, setMode);
    if (strcmp(key, "experience") == 0) return CMNativeApplyExpOnGameThread(amount, setMode);

    int64_t cur = CMGetInt(key);
    int64_t next = setMode ? amount : (cur + amount);
    if (next < 0) next = 0;
    CMSetInt(key, next);
    CMSyncShadowIfNeeded(key, next);
    return next;
}

static inline NSInteger CMNativeAddAllEngineMaterialsOnGameThread(int32_t delta) {
    // Read Township's runtime decrypted All_Materials.xml vector @ 0x107CE0AD0 (stride 0x140)
    uintptr_t vecAddr = MainImageSlide() + kVA_MaterialTableVec;
    const uint8_t *beginPtr = *(const uint8_t *const *)(vecAddr + 0);
    const uint8_t *endPtr   = *(const uint8_t *const *)(vecAddr + 8);
    if (!beginPtr || !endPtr || endPtr <= beginPtr) return 0;

    uintptr_t bytes = (uintptr_t)(endPtr - beginPtr);
    if ((bytes % 0x140) != 0) return 0;
    size_t count = bytes / 0x140;
    if (count == 0 || count > 500) return 0;

    NSInteger applied = 0;
    for (size_t i = 0; i < count; i++) {
        const uint8_t *elem = beginPtr + i * 0x140;
        // Official filter @ 0x1027FC4AC: only real storable materials have byte[+0x138] == 1
        if (elem[0x138] != 1) continue;
        size_t slen = 0;
        const char *idStr = CMReadCppString(elem, &slen);
        if (!idStr || slen == 0 || slen > 48) continue;
        // Sanity check printable ASCII identifier
        BOOL valid = YES;
        char buf[64];
        for (size_t k = 0; k < slen; k++) {
            unsigned char c = (unsigned char)idStr[k];
            if (c < 0x21 || c > 0x7E) { valid = NO; break; }
            buf[k] = (char)c;
        }
        if (!valid) continue;
        buf[slen] = '\0';
        // Skip pseudo-packs and special telemetry keys checked inside SetMaterialCount
        if (strcmp(buf, "materialsPack") == 0 || strcmp(buf, "levelup") == 0 || strcmp(buf, "AirScore") == 0) {
            continue;
        }
        CMNativeApplyMaterialOnGameThread(buf, delta, NO);
        applied++;
    }
    if (applied > 0) {
        CMNotifyMaterialUIUpdate();
    }
    return applied;
}

static inline void CMNativeSaveGameOnGameThread(void) {
    uint8_t *gi = (uint8_t *)GameInfoPtr();
    if (!gi) return;
    if (gi[0x985] != 0 && gi[0x6CD] == 0) {
        FnSaveGame fn = (FnSaveGame)(MainImageSlide() + kVA_SaveGame);
        fn(gi, 1ULL);
    }
}

// ================= v6.0 SP_Boost* Engine C++ Bridge Callbacks =================

static inline int32_t CMClassifySPPerk(const CMCppString *perkName, int32_t *outLevel, double *outValue) {
    if (!perkName) return 0;
    size_t len = 0;
    const char *s = CMReadCppString((const uint8_t *)perkName, &len);
    if (!s || len < 3 || len > 96) return 0;
    if (s[0] != 'S' || s[1] != 'P' || s[2] != '_') return 0;

    // 1. 植物种植 & 畜牧场 99% 秒成熟 (Flag #16)
    if (*CMFlagSlotPtr(kFlagSpeedHarvest)) {
        if ((len == 22 && memcmp(s, "SP_BoostSpeedUpHarvest", 22) == 0) ||
            (len == 20 && memcmp(s, "SP_BoostSpeedUpFarms", 20) == 0)) {
            if (outLevel) *outLevel = 99;
            if (outValue) *outValue = 0.01;
            return 1;
        }
    }
    // 2. 建筑建造 99% 秒建成 (Flag #17)
    if (*CMFlagSlotPtr(kFlagSpeedBuild)) {
        if (len == 24 && memcmp(s, "SP_BoostSpeedUpBuildings", 24) == 0) {
            if (outLevel) *outLevel = 99;
            if (outValue) *outValue = 0.01;
            return 1;
        }
    }
    // 3. 全部 40 个工厂订单 99% 秒生产 (Flag #18)
    if (*CMFlagSlotPtr(kFlagSpeedFactory)) {
        if (len >= 20 && memcmp(s, "SP_BoostTimeFactory_", 20) == 0) {
            if (outLevel) *outLevel = 99;
            if (outValue) *outValue = 0.01;
            return 1;
        }
    }
    // 4. 火车 & 飞机 99% 秒到站 + 双倍建材 (Flag #19)
    if (*CMFlagSlotPtr(kFlagSpeedTrainAir)) {
        if ((len == 21 && memcmp(s, "SP_BoostSpeedUpTrains", 21) == 0) ||
            (len == 18 && memcmp(s, "SP_BoostSpeedUpAir", 18) == 0)) {
            if (outLevel) *outLevel = 99;
            if (outValue) *outValue = 0.01;
            return 1;
        }
        // TrainMats uses level directly as multiplier/count (2 = double mats, never 100!)
        if (len >= 17 && memcmp(s, "SP_BoostTrainMats", 17) == 0) {
            if (outLevel) *outLevel = 2;
            if (outValue) *outValue = 2.0;
            return 1;
        }
        if (len == 17 && memcmp(s, "SP_LoadAirPremium", 17) == 0) {
            if (outLevel) *outLevel = 1;
            if (outValue) *outValue = 2.0;
            return 1;
        }
    }
    // 4b. 仓库扩容 SP_BoostStorageCapacity (Flag #6 联动显示)
    if (*CMFlagSlotPtr(kFlagUnlimBarn)) {
        if (len == 23 && memcmp(s, "SP_BoostStorageCapacity", 23) == 0) {
            if (outLevel) *outLevel = 10000;
            if (outValue) *outValue = 100.0;
            return 1;
        }
    }
    // 5. 直升机订单额外金币 1000% (10倍) (Flag #21)
    if (*CMFlagSlotPtr(kFlagHeliCoins10x)) {
        if (len == 18 && memcmp(s, "SP_BoostOrderCoins", 18) == 0) {
            if (outLevel) *outLevel = 900;
            if (outValue) *outValue = 10.0;
            return 1;
        }
    }
    // 6. 黄金通行证全特权 (市场2倍/矿井/实验室/四叶草/社团互助/飞机互助) (Flag #22)
    if (*CMFlagSlotPtr(kFlagGoldenPass)) {
        if ((len == 16 && memcmp(s, "SP_MarketPremium", 16) == 0) ||
            (len == 17 && memcmp(s, "SP_DiggingPremium", 17) == 0) ||
            (len == 17 && memcmp(s, "SP_LabSlotPremium", 17) == 0) ||
            (len == 16 && memcmp(s, "SP_CloverPremium", 16) == 0) ||
            (len == 18 && memcmp(s, "SP_ClanHelpPremium", 18) == 0) ||
            (len == 17 && memcmp(s, "SP_LoadAirPremium", 17) == 0) ||
            (len == 22 && memcmp(s, "SP_SwapProductsPremium", 22) == 0) ||
            (len == 18 && memcmp(s, "SP_FreeTimePremium", 18) == 0)) {
            if (outLevel) *outLevel = 100;
            if (outValue) *outValue = 2.0;
            return 1;
        }
    }
    return 0;
}

static int32_t CMHook_SPIsBoostActive(const CMCppString *perkName) {
    if (CMClassifySPPerk(perkName, NULL, NULL)) return 1;
    return -1;
}

static int32_t CMHook_SPGetBoostLevel(const CMCppString *perkName) {
    int32_t lvl = 0;
    if (CMClassifySPPerk(perkName, &lvl, NULL)) return lvl;
    return -1;
}

static double CMHook_SPGetBoostValue(const CMCppString *perkName, int32_t level) {
    (void)level;
    double val = 0.0;
    if (CMClassifySPPerk(perkName, NULL, &val)) return val;
    return -1.0;
}

// ================= v6.0 Native Black-Tech Game-Thread Actions =================

static inline void CMNativeAddCouponEnumOnGameThread(int32_t couponEnum, int32_t delta) {
    if (delta <= 0) return;
    CMXorInt xDelta;
    xDelta.key = 0x5A3C9E17U;
    xDelta.enc = ((uint32_t)delta) ^ xDelta.key;
    CMCppString src;
    CMInitCppString(&src, "reward");
    FnAddCoupons fn = (FnAddCoupons)(MainImageSlide() + kVA_AddCoupons);
    fn(GameInfoPtr(), couponEnum, &xDelta, &src);
    CMMarkGameInfoDirty();
}

static inline void CMNativeAddAll7CouponsOnGameThread(int32_t delta) {
    if (delta <= 0) return;
    // Enum 1: UpgradeFactory, 2: UpgradeTrain, 3: UpgradeIsland, 4: LoadTrainAirport, 5: HireDealer
    for (int32_t e = 1; e <= 5; e++) {
        CMNativeAddCouponEnumOnGameThread(e, delta);
    }
    // Expansion Coupon (freeExpansionCount) & Barn Upgrade Coupon (freeIncAmbarCapacity)
    CMCppString src;
    CMInitCppString(&src, "reward");
    uintptr_t slide = MainImageSlide();
    FnAddFreeCoupon fnExp  = (FnAddFreeCoupon)(slide + kVA_AddExpandCoupon);
    fnExp(GameInfoPtr(), delta, &src);
    // AddBarnCoupon accesses [BuildingMgrPtr] when gi[0x98D]==1 && gi[0xF4]==1; guard safely
    void *bldMgr = *(void **)(slide + kVA_BuildingMgrPtr);
    if (bldMgr) {
        FnAddFreeCoupon fnBarn = (FnAddFreeCoupon)(slide + kVA_AddBarnCoupon);
        fnBarn(GameInfoPtr(), delta, &src);
    } else {
        CMSetInt("freeIncAmbarCapacity", CMGetInt("freeIncAmbarCapacity") + delta);
    }
    CMNotifyMaterialUIUpdate();
    CMMarkGameInfoDirty();
}

static inline void CMNativeAdd3GemsOnGameThread(int32_t delta) {
    // Verify dynamic gem keys at GameInfo + 0x20/0x28/0x30 and fallback to gem1/gem2/gem3
    uint8_t *gi = (uint8_t *)GameInfoPtr();
    const char *dynKeys[3] = {
        *(const char *const *)(gi + 0x20),
        *(const char *const *)(gi + 0x28),
        *(const char *const *)(gi + 0x30),
    };
    const char *fallbacks[3] = {"gem1", "gem2", "gem3"};
    for (int i = 0; i < 3; i++) {
        uintptr_t p = (uintptr_t)dynKeys[i];
        const char *k = (p >= 0x100000000ULL && dynKeys[i][0] >= 0x21 && dynKeys[i][0] <= 0x7E)
                        ? dynKeys[i] : fallbacks[i];
        CMNativeApplyMaterialOnGameThread(k, delta, NO);
    }
    CMNotifyMaterialUIUpdate();
}

// Explicit ARM64 x8 indirect-return call for GetFactoriesVec (0x100EB3BBC) to guarantee exact C++ ABI
static inline void CMCallGetFactoriesVec(void *factoryMgr, CMFactoryStrVec *outVec) {
    memset(outVec, 0, sizeof(*outVec));
    uintptr_t fnAddr = MainImageSlide() + kVA_GetFactoriesVec;
#if defined(__aarch64__)
    register void *r_x0 __asm__("x0") = factoryMgr;
    register CMFactoryStrVec *r_x8 __asm__("x8") = outVec;
    register uintptr_t r_fn __asm__("x9") = fnAddr;
    __asm__ volatile(
        "blr x9"
        : "+r"(r_x0), "+r"(r_x8), "+r"(r_fn)
        :
        : "x1", "x2", "x3", "x4", "x5", "x6", "x7",
          "x10", "x11", "x12", "x13", "x14", "x15", "x16", "x17", "x30",
          "v0", "v1", "v2", "v3", "v4", "v5", "v6", "v7",
          "v16", "v17", "v18", "v19", "v20", "v21", "v22", "v23",
          "v24", "v25", "v26", "v27", "v28", "v29", "v30", "v31",
          "memory", "cc"
    );
#else
    (void)factoryMgr;
    (void)fnAddr;
#endif
}

static inline void CMNativeMaxAllUpgradesOnGameThread(NSInteger *outFactories, NSInteger *outTrains, NSInteger *outIslands) {
    NSInteger nFact = 0, nTrain = 0, nIsl = 0;
    if (outFactories) *outFactories = 0;
    if (outTrains)    *outTrains = 0;
    if (outIslands)   *outIslands = 0;

    uint8_t *gi = (uint8_t *)GameInfoPtr();
    if (!gi || gi[0x985] == 0 || gi[0xF4] == 0) return;
    void *upMgr = *(void **)(gi + 0x6F8);
    if (!upMgr) return;

    uintptr_t slide = MainImageSlide();
    FnBonusObjCtor     fnCtor     = (FnBonusObjCtor)(slide + kVA_BonusObjCtor);
    FnCostBufCtor      fnCostCtor = (FnCostBufCtor)(slide + kVA_CostBufCtor);
    FnHasNextUpgrade   fnHas      = (FnHasNextUpgrade)(slide + kVA_HasNextUpgrade);
    FnGetFactoryNextUp fnGetF     = (FnGetFactoryNextUp)(slide + kVA_GetFactoryNextUp);
    FnGetTrainNextUp   fnGetT     = (FnGetTrainNextUp)(slide + kVA_GetTrainNextUp);
    FnGetIslandNextUp  fnGetI     = (FnGetIslandNextUp)(slide + kVA_GetIslandNextUp);
    FnUpgradeFactory   fnUpF      = (FnUpgradeFactory)(slide + kVA_UpgradeFactory);
    FnUpgradeTrain     fnUpT      = (FnUpgradeTrain)(slide + kVA_UpgradeTrain);
    FnUpgradeIsland    fnUpI      = (FnUpgradeIsland)(slide + kVA_UpgradeIsland);
    FnPostUpFactory    fnPostF    = (FnPostUpFactory)(slide + kVA_PostUpFactory);
    FnIsHomeIsland     fnIsHome   = (FnIsHomeIsland)(slide + kVA_IsHomeIsland);

    alignas(16) uint8_t bonusObj[128];
    alignas(16) uint8_t costBuf[128];

    // 1. Max all 3 Trains (trainId 1..3, up to 35 upgrades each)
    for (int32_t tid = 1; tid <= 3; tid++) {
        BOOL upgraded = NO;
        for (int step = 0; step < 35; step++) {
            memset(bonusObj, 0, sizeof(bonusObj));
            memset(costBuf, 0, sizeof(costBuf));
            fnCtor(bonusObj);
            fnCostCtor(costBuf); // CRITICAL: initializes internal int32* pointers at +0x10..+0x28!
            fnGetT(upMgr, tid, bonusObj, costBuf);
            if (!fnHas(bonusObj)) break;
            fnUpT(upMgr, tid, bonusObj);
            upgraded = YES;
        }
        if (upgraded) nTrain++;
    }

    // 2. Max all 4 Islands via IslandsManager @ 0x107CD24D0 (skip "home" town!)
    void *islandsMgr = *(void **)(slide + kVA_IslandsMgrPtr);
    if (islandsMgr) {
        FnGetIslandsVec fnGetIsls = (FnGetIslandsVec)(slide + kVA_GetIslandsVec);
        const void *vecPtr = fnGetIsls(islandsMgr);
        if (vecPtr) {
            uint8_t *const *beg = *(uint8_t *const *const *)vecPtr;
            uint8_t *const *end = *((uint8_t *const *const *)vecPtr + 1);
            if (beg && end && end > beg && (uintptr_t)(end - beg) <= 32) {
                for (uint8_t *const *it = beg; it < end; ++it) {
                    uint8_t *isl = *it;
                    if (!isl || fnIsHome(isl)) continue;
                    const CMCppString *islName = (const CMCppString *)(isl + 8);
                    BOOL upgraded = NO;
                    for (int step = 0; step < 35; step++) {
                        memset(bonusObj, 0, sizeof(bonusObj));
                        memset(costBuf, 0, sizeof(costBuf));
                        fnCtor(bonusObj);
                        fnCostCtor(costBuf);
                        fnGetI(upMgr, islName, bonusObj, costBuf);
                        if (!fnHas(bonusObj)) break;
                        fnUpI(upMgr, islName, bonusObj);
                        upgraded = YES;
                    }
                    if (upgraded) nIsl++;
                }
            }
        }
    }

    // 3. Max all built Factories via FactoryManager @ 0x107CCB7D0
    void *factoryMgr = *(void **)(slide + kVA_FactoryMgrPtr);
    if (factoryMgr) {
        FnFreeStrVec fnFreeVec = (FnFreeStrVec)(slide + kVA_FreeStrVec);
        CMFactoryStrVec fvec;
        CMCallGetFactoriesVec(factoryMgr, &fvec);
        if (fvec.beginPtr && fvec.endPtr && fvec.endPtr > fvec.beginPtr &&
            (uintptr_t)(fvec.endPtr - fvec.beginPtr) <= 200) {
            for (const CMCppString *it = fvec.beginPtr; it < fvec.endPtr; ++it) {
                BOOL upgraded = NO;
                for (int step = 0; step < 60; step++) {
                    memset(bonusObj, 0, sizeof(bonusObj));
                    memset(costBuf, 0, sizeof(costBuf));
                    fnCtor(bonusObj);
                    fnCostCtor(costBuf);
                    fnGetF(upMgr, it, bonusObj, costBuf);
                    if (!fnHas(bonusObj)) break;
                    fnUpF(upMgr, it, bonusObj);
                    upgraded = YES;
                }
                if (upgraded) nFact++;
            }
            if (nFact > 0) {
                fnPostF(upMgr, 0);
            }
        }
        CMFactoryStrVec *vp = &fvec;
        fnFreeVec(&vp);
    }

    CMMarkGameInfoDirty();
    if (outFactories) *outFactories = nFact;
    if (outTrains)    *outTrains = nTrain;
    if (outIslands)   *outIslands = nIsl;
}

static inline NSInteger CMNativeSpeedUpInFlightShipsOnGameThread(void) {
    uintptr_t slide = MainImageSlide();
    void *islandsMgr = *(void **)(slide + kVA_IslandsMgrPtr);
    if (!islandsMgr) return 0;
    // Verify ships vector at [islandsMgr + 0] is non-empty before invoking ShipTimerChanged
    uint8_t *const *sBeg = *(uint8_t *const *const *)islandsMgr;
    uint8_t *const *sEnd = *((uint8_t *const *const *)islandsMgr + 1);
    if (!sBeg || !sEnd || sEnd <= sBeg || (uintptr_t)(sEnd - sBeg) > 64) return 0;

    FnGetIslandsVec    fnGetIsls = (FnGetIslandsVec)(slide + kVA_GetIslandsVec);
    FnIsHomeIsland     fnIsHome  = (FnIsHomeIsland)(slide + kVA_IsHomeIsland);
    FnShipTimerChanged fnSpeed   = (FnShipTimerChanged)(slide + kVA_ShipTimerChanged);
    const void *vecPtr = fnGetIsls(islandsMgr);
    if (!vecPtr) return 0;
    uint8_t *const *beg = *(uint8_t *const *const *)vecPtr;
    uint8_t *const *end = *((uint8_t *const *const *)vecPtr + 1);
    if (!beg || !end || end <= beg || (uintptr_t)(end - beg) > 32) return 0;
    NSInteger count = 0;
    for (uint8_t *const *it = beg; it < end; ++it) {
        uint8_t *isl = *it;
        if (!isl || fnIsHome(isl)) continue;
        fnSpeed(islandsMgr, (const CMCppString *)(isl + 8), 0.01);
        count++;
    }
    return count;
}

static inline NSInteger CMNativeMaxSeasonPassOnGameThread(void) {
    uintptr_t slide = MainImageSlide();
    FnSPEnsureList fnEnsure = (FnSPEnsureList)(slide + kVA_SPEnsureList);
    fnEnsure();

    uintptr_t listAddr = slide + kVA_ActiveSPList;
    uint8_t *const *arr = *(uint8_t *const *const *)(listAddr + 0);
    uint64_t count      = *(const uint64_t *)(listAddr + 8);
    if (!arr || count == 0 || count > 32) return 0;

    FnSPIsRunning      fnRun  = (FnSPIsRunning)(slide + kVA_SPIsRunning);
    FnSPActivateTicket fnAct  = (FnSPActivateTicket)(slide + kVA_SPActivateTicket);
    FnSPAddPoints      fnAddP = (FnSPAddPoints)(slide + kVA_SPAddPoints);
    FnSPGetMaxPoints   fnMaxP = (FnSPGetMaxPoints)(slide + kVA_SPGetMaxPoints);

    NSInteger affected = 0;
    for (uint64_t i = 0; i < count; i++) {
        uint8_t *entry = arr[i];
        if (!entry) continue;
        if (!fnRun(entry)) continue;
        uint8_t *spData = *(uint8_t **)(entry + 0x1E8);
        if (!spData) continue;

        // Refcount/lock spData+0x58 using official vtable +0x48 / +0x50
        uint8_t *lockObj = spData + 0x58;
        uintptr_t *vtbl  = *(uintptr_t **)lockObj;
        if (vtbl) {
            intptr_t adj = (intptr_t)vtbl[0];
            using FnRefOp = void (*)(void *);
            FnRefOp fnLock   = (FnRefOp)vtbl[0x48 / 8];
            FnRefOp fnUnlock = (FnRefOp)vtbl[0x50 / 8];
            if (fnLock) fnLock(lockObj + adj);

            // 1. Activate Golden Ticket cleanly (sendClanGift=false avoids clan crash & stealth broadcast)
            if (spData[0x320] == 0) {
                fnAct(spData, false, false);
            }
            // 2. Call official SeasonPassData::AddPoints (0x101FBB330) so rewards unlock & UI refreshes live!
            int32_t maxPts = fnMaxP(spData + 0x2C8);
            if (maxPts < 2000) maxPts = 5000;
            uint32_t curPts = (*(uint32_t *)(spData + 0x310)) ^ (*(uint32_t *)(spData + 0x314));
            int32_t targetPts = maxPts + 500;
            if ((int32_t)curPts < targetPts) {
                fnAddP(spData, targetPts - (int32_t)curPts);
            }
            affected++;

            if (fnUnlock) fnUnlock(lockObj + adj);
        }
    }
    if (affected > 0) CMMarkGameInfoDirty();
    return affected;
}

static inline NSInteger CMNativeActivateGoldenPassOnlyOnGameThread(void) {
    uintptr_t slide = MainImageSlide();
    FnSPEnsureList fnEnsure = (FnSPEnsureList)(slide + kVA_SPEnsureList);
    fnEnsure();

    uintptr_t listAddr = slide + kVA_ActiveSPList;
    uint8_t *const *arr = *(uint8_t *const *const *)(listAddr + 0);
    uint64_t count      = *(const uint64_t *)(listAddr + 8);
    if (!arr || count == 0 || count > 32) return 0;

    FnSPIsRunning      fnRun = (FnSPIsRunning)(slide + kVA_SPIsRunning);
    FnSPActivateTicket fnAct = (FnSPActivateTicket)(slide + kVA_SPActivateTicket);

    NSInteger affected = 0;
    for (uint64_t i = 0; i < count; i++) {
        uint8_t *entry = arr[i];
        if (!entry || !fnRun(entry)) continue;
        uint8_t *spData = *(uint8_t **)(entry + 0x1E8);
        if (!spData) continue;

        uint8_t *lockObj = spData + 0x58;
        uintptr_t *vtbl  = *(uintptr_t **)lockObj;
        if (vtbl) {
            intptr_t adj = (intptr_t)vtbl[0];
            using FnRefOp = void (*)(void *);
            FnRefOp fnLock   = (FnRefOp)vtbl[0x48 / 8];
            FnRefOp fnUnlock = (FnRefOp)vtbl[0x50 / 8];
            if (fnLock) fnLock(lockObj + adj);
            if (spData[0x320] == 0) {
                fnAct(spData, false, false);
            }
            affected++;
            if (fnUnlock) fnUnlock(lockObj + adj);
        }
    }
    if (affected > 0) CMMarkGameInfoDirty();
    return affected;
}

static inline BOOL CMNativeRefreshProfileUnlocksOnGameThread(void) {
    uintptr_t slide = MainImageSlide();
    void *prof = *(void *volatile *)(slide + kVA_ProfilePtrSlot);
    if (!prof) return NO;
    FnProfRefreshAll fnRef = (FnProfRefreshAll)(slide + kVA_ProfRefreshAll);
    fnRef(prof);
    CMMarkGameInfoDirty();
    return YES;
}

static inline int32_t CMNativeLevelUpBatchOnGameThread(int32_t targetLevel, int32_t maxStepsThisFrame) {
    if (targetLevel > 1100) targetLevel = 1100;
    uint8_t *gi = (uint8_t *)GameInfoPtr();
    if (!gi) return 0;
    void *lvlMgr = *(void **)(gi + 0x6F0);
    if (!lvlMgr) return CMGetLevel();

    uintptr_t slide = MainImageSlide();
    FnLevelMgrUpdate  fnUpd = (FnLevelMgrUpdate)(slide + kVA_LevelMgrUpdate);
    FnLevelMgrExpNext fnExp = (FnLevelMgrExpNext)(slide + kVA_LevelMgrExpNext);
    FnAddExperience   fnAdd = (FnAddExperience)(slide + kVA_AddExperience);

    // Temporarily force Exp multiplier to 1x so every loop advances exactly 1 real level
    volatile uint8_t *expMultSlot = CMFlagSlotPtr(kFlagExpMult);
    uint8_t savedMult = *expMultSlot;
    *expMultSlot = 1;

    CMCppString src;
    CMInitCppString(&src, "set_level");

    for (int32_t s = 0; s < maxStepsThisFrame; s++) {
        int32_t cur = CMGetLevel();
        if (cur >= targetLevel) break;
        fnUpd(lvlMgr);
        int64_t need = fnExp(lvlMgr);
        if (need <= 0) need = 1;
        if (need > 2000000000LL) need = 2000000000LL;
        fnAdd(gi, (int32_t)need, &src);
    }

    *expMultSlot = savedMult;
    CMSyncShadowIfNeeded("experience", CMGetInt("experience"));
    CMMarkGameInfoDirty();
    return CMGetLevel();
}

// ================= Thread-Safe Game-Thread Command Queue =================

static NSLock *gGameQueueLock = nil;
static NSMutableArray<dispatch_block_t> *gGameQueue = nil;
static volatile uint32_t gGameThreadTickCount = 0;

static void CMInitGameThreadQueue(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        gGameQueueLock = [[NSLock alloc] init];
        gGameQueue = [NSMutableArray array];
    });
}

static void CMRequestOverlayFromGameThread(void);

static volatile BOOL gBootAutoSyncedProfile = NO;
static volatile BOOL gBootAutoSyncedGolden  = NO;

static void CMGameThreadTick(void) {
    uint32_t tick = ++gGameThreadTickCount;
    if (tick == 1) {
        CMRequestOverlayFromGameThread();
    }
    if (!gBootAutoSyncedProfile && *CMFlagSlotPtr(kFlagAllProfile) && CMIsGameLoaded()) {
        if (CMNativeRefreshProfileUnlocksOnGameThread()) {
            gBootAutoSyncedProfile = YES;
        }
    }
    if (!gBootAutoSyncedGolden && *CMFlagSlotPtr(kFlagGoldenPass) && CMIsGameLoaded()) {
        if (CMNativeActivateGoldenPassOnlyOnGameThread() > 0) {
            gBootAutoSyncedGolden = YES;
        }
    }
    NSArray<dispatch_block_t> *batch = nil;
    [gGameQueueLock lock];
    if (gGameQueue.count > 0) {
        batch = [gGameQueue copy];
        [gGameQueue removeAllObjects];
    }
    *(volatile uint8_t *)(MainImageSlide() + kVA_TickPendingFlag) = 0;
    [gGameQueueLock unlock];

    if (batch.count > 0) {
        @autoreleasepool {
            for (dispatch_block_t blk in batch) {
                blk();
            }
        }
    }
}

static void CMInstallGameThreadHookPtr(void) {
    CMInitGameThreadQueue();
    uintptr_t slide = MainImageSlide();
    *(uintptr_t *)(slide + kVA_TickCallbackSlot) = (uintptr_t)&CMGameThreadTick;
    // Install v6.0 SP_Boost* C++ bridge callbacks
    *(uintptr_t *)(slide + kVA_SPActiveSlot)     = (uintptr_t)&CMHook_SPIsBoostActive;
    *(uintptr_t *)(slide + kVA_SPLevelSlot)      = (uintptr_t)&CMHook_SPGetBoostLevel;
    *(uintptr_t *)(slide + kVA_SPValueSlot)      = (uintptr_t)&CMHook_SPGetBoostValue;
    // Arm one bootstrap tick so the very first frame activates gGameThreadTickCount > 0 and clears flag to 0.
    *(volatile uint8_t *)(slide + kVA_TickPendingFlag) = 1;
}

static void CMEnqueueOnGameThread(dispatch_block_t blk, dispatch_block_t fallbackIfNotInWorld) {
    CMInitGameThreadQueue();
    if (gGameThreadTickCount > 0 || CMIsGameLoaded()) {
        __block BOOL ran = NO;
        dispatch_block_t copiedBlk = [blk copy];
        dispatch_block_t copiedFallback = [fallbackIfNotInWorld copy];
        dispatch_block_t wrapped = ^{
            BOOL shouldRun = NO;
            [gGameQueueLock lock];
            if (!ran) { ran = YES; shouldRun = YES; }
            [gGameQueueLock unlock];
            if (shouldRun && copiedBlk) copiedBlk();
        };
        [gGameQueueLock lock];
        [gGameQueue addObject:[wrapped copy]];
        *(volatile uint8_t *)(MainImageSlide() + kVA_TickPendingFlag) = 1;
        [gGameQueueLock unlock];

        if (copiedFallback) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.65 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                BOOL needFallback = NO;
                [gGameQueueLock lock];
                if (!ran) { ran = YES; needFallback = YES; }
                [gGameQueueLock unlock];
                if (needFallback) copiedFallback();
            });
        }
    } else if (fallbackIfNotInWorld) {
        fallbackIfNotInWorld();
    }
}

// ============================================================================
// Multi-Slot Save Manager & Per-Slot Identity Isolation (v5.2/v5.3)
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

- (NSSet<NSString *> *)handledOrSystemLibraryNames {
    return [NSSet setWithArray:@[@"CMProfiles", @"Application Support", @"Preferences", @"Caches", @"SplashBoard"]];
}

- (NSSet<NSString *> *)preservedAppSupportNames {
    return [NSSet setWithArray:@[@"Updates", @"Downloads", @"Assets", @"Content", @"com.apple.opengl", @"CrashReporter"]];
}

- (NSSet<NSString *> *)preservedCacheNames {
    return [NSSet setWithArray:@[@"Snapshots", @"com.apple.nsurlsessiond", @"com.apple.dyld", @"com.apple.Metal", @"com.apple.opengl"]];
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
        if (!forced && maxItemBytes > 0 && [self sizeOfPath:src limit:maxItemBytes] > maxItemBytes) continue;
        NSString *dst = [dstDir stringByAppendingPathComponent:name];
        [fm removeItemAtPath:dst error:nil];
        if ([fm copyItemAtPath:src toPath:dst error:nil]) copied++;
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
        if (!forced && maxItemBytes > 0 && [self sizeOfPath:full limit:maxItemBytes] > maxItemBytes) continue;
        if ([fm removeItemAtPath:full error:nil]) removed++;
    }
    return removed;
}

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
        (__bridge id)kSecClass, (__bridge id)kSecValueData, (__bridge id)kSecAttrAccessible,
        (__bridge id)kSecAttrLabel, (__bridge id)kSecAttrDescription, (__bridge id)kSecAttrComment,
        (__bridge id)kSecAttrSynchronizable, (__bridge id)kSecAttrService, (__bridge id)kSecAttrAccount,
        (__bridge id)kSecAttrGeneric, (__bridge id)kSecAttrServer, (__bridge id)kSecAttrProtocol,
        (__bridge id)kSecAttrPort, (__bridge id)kSecAttrPath, (__bridge id)kSecAttrAuthenticationType,
        (__bridge id)kSecAttrSecurityDomain, (__bridge id)kSecAttrApplicationTag,
        (__bridge id)kSecAttrApplicationLabel, (__bridge id)kSecAttrKeyClass, (__bridge id)kSecAttrKeyType,
        (__bridge id)kSecAttrKeySizeInBits, (__bridge id)kSecAttrEffectiveKeySize,
        (__bridge id)kSecAttrCanEncrypt, (__bridge id)kSecAttrCanDecrypt, (__bridge id)kSecAttrCanDerive,
        (__bridge id)kSecAttrCanSign, (__bridge id)kSecAttrCanVerify,
        (__bridge id)kSecAttrCanWrap, (__bridge id)kSecAttrCanUnwrap,
    ]];
}

- (BOOL)isPlistSafeValue:(id)v {
    return [v isKindOfClass:[NSString class]] || [v isKindOfClass:[NSData class]] ||
           [v isKindOfClass:[NSNumber class]] || [v isKindOfClass:[NSDate class]];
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
                        if ([allowed containsObject:k] && [self isPlistSafeValue:raw[k]]) {
                            clean[k] = raw[k];
                        }
                    }
                    if (clean.count > 1) [exported addObject:clean];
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
                    if (SecItemDelete((__bridge CFDictionaryRef)@{ (__bridge id)kSecValuePersistentRef: ref }) == errSecSuccess) {
                        deleted++;
                    }
                }
            }
        } else if (res) {
            CFRelease(res);
        }
    }
    for (id secClass in [self allSecClasses]) {
        SecItemDelete((__bridge CFDictionaryRef)@{ (__bridge id)kSecClass: secClass });
        SecItemDelete((__bridge CFDictionaryRef)@{
            (__bridge id)kSecClass: secClass,
            (__bridge id)kSecAttrSynchronizable: (__bridge id)kSecAttrSynchronizableAny,
        });
    }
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
    if (![fm createDirectoryAtPath:stagingDir withIntermediateDirectories:YES attributes:nil error:nil]) return NO;

    [[NSUserDefaults standardUserDefaults] synchronize];
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    NSSet *forceDocs = [NSSet setWithArray:@[@"GameInfo.xml", @"GameInfo.bak", @"GameInfo.sync.tmp"]];
    [self copyContentsOfDir:[self documentsDir] toDir:[stagingDir stringByAppendingPathComponent:@"Documents"]
                  skipNames:nil forceNames:forceDocs maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    NSSet *forceLib = [NSSet setWithArray:@[@"Saves", @"Write"]];
    [self copyContentsOfDir:[self libraryDir] toDir:[stagingDir stringByAppendingPathComponent:@"LibraryExtra"]
                  skipNames:[self handledOrSystemLibraryNames] forceNames:forceLib maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    [self copyContentsOfDir:[self appSupportDir] toDir:[stagingDir stringByAppendingPathComponent:@"AppSupport"]
                  skipNames:[self preservedAppSupportNames] forceNames:nil maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    [self copyContentsOfDir:[self preferencesDir] toDir:[stagingDir stringByAppendingPathComponent:@"Preferences"]
                  skipNames:nil forceNames:nil maxItemBytes:0];
    NSMutableDictionary *allDomains = [NSMutableDictionary dictionary];
    for (NSString *domName in [self allPreferenceDomainNames]) {
        NSDictionary *dom = [[NSUserDefaults standardUserDefaults] persistentDomainForName:domName];
        if ([dom isKindOfClass:[NSDictionary class]] && dom.count > 0) allDomains[domName] = dom;
    }
    [self writePlist:allDomains toPath:[stagingDir stringByAppendingPathComponent:@"domains.plist"]];

    NSSet *forceCache = [NSSet setWithArray:@[@"Saves"]];
    [self copyContentsOfDir:[self cachesDir] toDir:[stagingDir stringByAppendingPathComponent:@"Caches"]
                  skipNames:[self preservedCacheNames] forceNames:forceCache maxItemBytes:(25ULL * 1024ULL * 1024ULL)];

    NSArray<NSDictionary *> *kc = [self exportKeychainItems];
    [self writePlist:kc toPath:[stagingDir stringByAppendingPathComponent:@"keychain.plist"]];

    NSString *backupOld = [finalDir stringByAppendingString:@".prev"];
    [fm removeItemAtPath:backupOld error:nil];
    BOOL hadFinal = [fm fileExistsAtPath:finalDir];
    if (hadFinal) [fm moveItemAtPath:finalDir toPath:backupOld error:nil];
    BOOL ok = [fm moveItemAtPath:stagingDir toPath:finalDir error:nil];
    if (ok) {
        if (hadFinal) [fm removeItemAtPath:backupOld error:nil];
    } else if (hadFinal) {
        [fm moveItemAtPath:backupOld toPath:finalDir error:nil];
    }
    return ok;
}

- (NSString *)wipeLiveSandboxForFreshState {
    NSArray<NSString *> *domains = [self allPreferenceDomainNames];
    for (NSString *domName in domains) {
        [[NSUserDefaults standardUserDefaults] removePersistentDomainForName:domName];
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    NSSet *forceDocs = [NSSet setWithArray:@[@"GameInfo.xml", @"GameInfo.bak", @"GameInfo.sync.tmp"]];
    NSInteger cDocs = [self clearContentsOfDir:[self documentsDir] skipNames:nil forceNames:forceDocs maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    NSSet *forceLib = [NSSet setWithArray:@[@"Saves", @"Write"]];
    NSInteger cLib = [self clearContentsOfDir:[self libraryDir] skipNames:[self handledOrSystemLibraryNames] forceNames:forceLib maxItemBytes:(50ULL * 1024ULL * 1024ULL)];

    NSInteger cAppSup = [self clearContentsOfDir:[self appSupportDir] skipNames:[self preservedAppSupportNames] forceNames:nil maxItemBytes:(50ULL * 1024ULL * 1024ULL)];
    NSInteger cPrefs  = [self clearContentsOfDir:[self preferencesDir] skipNames:nil forceNames:nil maxItemBytes:0];
    for (NSString *domName in domains) {
        [[NSUserDefaults standardUserDefaults] removePersistentDomainForName:domName];
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    NSSet *forceCache = [NSSet setWithArray:@[@"Saves"]];
    NSInteger cCache = [self clearContentsOfDir:[self cachesDir] skipNames:[self preservedCacheNames] forceNames:forceCache maxItemBytes:(25ULL * 1024ULL * 1024ULL)];
    [self clearContentsOfDir:[self tmpDir] skipNames:nil forceNames:nil maxItemBytes:0];

    NSInteger cKCDel = [self clearKeychainWithCount];
    NSInteger cKCRem = [self countKeychainItems];

    return [NSString stringWithFormat:@"清Docs:%ld Lib:%ld AppSup:%ld Pref:%ld Cache:%ld KC:-%ld(余%ld)",
            (long)cDocs, (long)cLib, (long)cAppSup, (long)cPrefs, (long)cCache, (long)cKCDel, (long)cKCRem];
}

- (void)restoreSlotToLiveSandbox:(NSString *)slotId {
    NSString *slotDir = [self slotDirForId:slotId];
    if (![[NSFileManager defaultManager] fileExistsAtPath:slotDir]) return;

    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"Documents"] toDir:[self documentsDir] skipNames:nil forceNames:nil maxItemBytes:0];
    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"LibraryExtra"] toDir:[self libraryDir] skipNames:[self handledOrSystemLibraryNames] forceNames:nil maxItemBytes:0];
    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"AppSupport"] toDir:[self appSupportDir] skipNames:[self preservedAppSupportNames] forceNames:nil maxItemBytes:0];
    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"Preferences"] toDir:[self preferencesDir] skipNames:nil forceNames:nil maxItemBytes:0];
    [self copyContentsOfDir:[slotDir stringByAppendingPathComponent:@"Caches"] toDir:[self cachesDir] skipNames:[self preservedCacheNames] forceNames:nil maxItemBytes:0];

    NSDictionary *allDomains = [self readPlistAtPath:[slotDir stringByAppendingPathComponent:@"domains.plist"]];
    if ([allDomains isKindOfClass:[NSDictionary class]] && allDomains.count > 0) {
        for (NSString *domName in allDomains) {
            if ([allDomains[domName] isKindOfClass:[NSDictionary class]]) {
                [[NSUserDefaults standardUserDefaults] setPersistentDomain:allDomains[domName] forName:domName];
            }
        }
    } else {
        NSString *bundleId = [[NSBundle mainBundle] bundleIdentifier];
        if (bundleId.length > 0) {
            NSDictionary *dom = [self readPlistAtPath:[slotDir stringByAppendingPathComponent:@"userdefaults.plist"]];
            if ([dom isKindOfClass:[NSDictionary class]]) {
                [[NSUserDefaults standardUserDefaults] setPersistentDomain:dom forName:bundleId];
            }
        }
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    NSArray *kc = [self readPlistAtPath:[slotDir stringByAppendingPathComponent:@"keychain.plist"]];
    if ([kc isKindOfClass:[NSArray class]]) [self restoreKeychainItems:kc];
}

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
                NSString *finalName = (targetName.length > 0) ? targetName : [NSString stringWithFormat:@"新进度 #%ld", (long)seq];
                [slots addObject:[@{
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
                } mutableCopy]];
                manifest[@"nextSeq"] = @(seq + 1);
            }
            manifest[@"activeSlotId"] = targetId;
            logMsg = [NSString stringWithFormat:@"新开局成功 | %@", wipeStat];
        } else if (backedUp && [action isEqualToString:@"switch"] && targetId.length > 0) {
            if ([[NSFileManager defaultManager] fileExistsAtPath:[self slotDirForId:targetId]]) {
                NSString *wipeStat = [self wipeLiveSandboxForFreshState];
                [self restoreSlotToLiveSandbox:targetId];
                manifest[@"activeSlotId"] = targetId;
                logMsg = [NSString stringWithFormat:@"切档成功 | %@", wipeStat];
            } else {
                logMsg = @"切档失败: 目标槽位备份不存在";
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
                NSString *finalName = (targetName.length > 0) ? targetName : [NSString stringWithFormat:@"副本进度 #%ld", (long)seq];
                [slots addObject:[@{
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
                } mutableCopy]];
                manifest[@"nextSeq"] = @(seq + 1);
                manifest[@"activeSlotId"] = targetId;
                logMsg = [NSString stringWithFormat:@"复制副本成功 -> %@", finalName];
            } else {
                logMsg = @"复制副本失败";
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

    NSDictionary *active = [self activeSlotDict];
    NSString *vIDFV = [active[@"virtualIDFV"] isKindOfClass:[NSString class]] ? active[@"virtualIDFV"] : nil;
    NSString *vIDFA = [active[@"virtualIDFA"] isKindOfClass:[NSString class]] ? active[@"virtualIDFA"] : nil;
    if (![active[@"isMain"] boolValue] && vIDFV.length > 0 && vIDFA.length == 0) vIDFA = vIDFV;
    CMInstallIdentityHooks(vIDFV, vIDFA, [active[@"isolateGC"] boolValue]);
}

- (void)refreshMetaOnlySafe {
    if (CMIsGameLoaded()) {
        [self updateActiveSlotStatsWithLevel:CMGetLevel() coins:CMGetInt("money") cash:CMGetInt("moneyCash")];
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
    NSString *newId = [NSString stringWithFormat:@"slot_%lld_%ld", (long long)[[NSDate date] timeIntervalSince1970], (long)seq];
    NSDictionary *pending = @{
        @"action": @"new",
        @"fromSlotId": m[@"activeSlotId"] ?: @"slot_main",
        @"targetSlotId": newId,
        @"targetName": (name.length > 0 ? name : [NSString stringWithFormat:@"新进度 #%ld", (long)seq]),
        @"isolateGC": @(isolateGC),
    };
    return [self writePlist:pending toPath:[self pendingPath]] &&
           [[NSFileManager defaultManager] fileExistsAtPath:[self pendingPath]];
}

- (BOOL)scheduleSwitchToSlot:(NSString *)targetSlotId {
    if (targetSlotId.length == 0) return NO;
    NSMutableDictionary *m = [self loadManifest];
    NSString *curId = m[@"activeSlotId"] ?: @"slot_main";
    if ([curId isEqualToString:targetSlotId]) return NO;
    if (![[NSFileManager defaultManager] fileExistsAtPath:[self slotDirForId:targetSlotId]]) return NO;
    [self refreshMetaOnlySafe];
    NSDictionary *pending = @{
        @"action": @"switch",
        @"fromSlotId": curId,
        @"targetSlotId": targetSlotId,
    };
    return [self writePlist:pending toPath:[self pendingPath]] &&
           [[NSFileManager defaultManager] fileExistsAtPath:[self pendingPath]];
}

- (BOOL)scheduleCloneCurrentWithName:(NSString *)name isolateGC:(BOOL)isolateGC {
    [self refreshMetaOnlySafe];
    NSMutableDictionary *m = [self loadManifest];
    NSInteger seq = [m[@"nextSeq"] integerValue];
    if (seq < 2) seq = (NSInteger)[m[@"slots"] count] + 1;
    NSString *newId = [NSString stringWithFormat:@"slot_%lld_%ld", (long long)[[NSDate date] timeIntervalSince1970], (long)seq];
    NSDictionary *pending = @{
        @"action": @"clone",
        @"fromSlotId": m[@"activeSlotId"] ?: @"slot_main",
        @"targetSlotId": newId,
        @"targetName": (name.length > 0 ? name : [NSString stringWithFormat:@"副本进度 #%ld", (long)seq]),
        @"isolateGC": @(isolateGC),
    };
    return [self writePlist:pending toPath:[self pendingPath]] &&
           [[NSFileManager defaultManager] fileExistsAtPath:[self pendingPath]];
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
            if ([slotId isEqualToString:m[@"activeSlotId"]]) gActiveIsolateGC = next;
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
        if ([slots[i][@"id"] isEqualToString:slotId]) { foundIdx = i; break; }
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
// v6.3: Dedicated Passthrough Top-Level CMOverlayWindow + Auto-Rotation + Watchdog
// ============================================================================

@class CMOverlayController;

@interface CMOverlayRootViewController : UIViewController
@end

@interface CMOverlayWindow : UIWindow
@end

@interface CMOverlayController : NSObject <UITextFieldDelegate, UIGestureRecognizerDelegate>
@property (nonatomic, strong) CMOverlayWindow *overlayWindow;
@property (nonatomic, weak)   UIWindow *savedGameKeyWindow;
@property (nonatomic, strong) NSTimer *watchdogTimer;
@property (nonatomic, assign) CGSize lastLayoutSize;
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
@property (nonatomic, assign) BOOL observersInstalled;
+ (instancetype)shared;
- (void)restoreSavedFlags;
- (void)installLifecycleObservers;
- (void)installOverlay;
- (void)clampOverlayFramesToBounds:(CGRect)bounds safeArea:(UIEdgeInsets)insets;
@end

@implementation CMOverlayRootViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    self.view.opaque = NO;
}

- (BOOL)prefersStatusBarHidden {
    return YES;
}

- (BOOL)shouldAutorotate {
    return YES;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskAll;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.view.bounds.size.width > 100.0 && self.view.bounds.size.height > 100.0) {
        UIEdgeInsets insets = UIEdgeInsetsZero;
        if (@available(iOS 11.0, *)) {
            insets = self.view.safeAreaInsets;
        }
        [[CMOverlayController shared] clampOverlayFramesToBounds:self.view.bounds safeArea:insets];
    }
}

@end

@implementation CMOverlayWindow

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    if (!hit || hit == self || hit == self.rootViewController.view) {
        return nil; // Pass all non-overlay touches straight through to the game
    }
    return hit;
}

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
        if ([parsed isKindOfClass:[NSMutableDictionary class]]) dict = parsed;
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
    if (data) [data writeToFile:[[CMProfileManager shared] modPrefsPath] atomically:YES];
}

- (void)setFlagByte:(NSInteger)idx value:(uint8_t)val persist:(BOOL)persist {
    if (idx < 0 || idx >= kFlagCount) return;
    *CMFlagSlotPtr(idx) = val;
    if (persist) {
        NSMutableDictionary *prefs = [self loadModPrefs];
        prefs[[self defaultsKeyForFlag:idx]] = @(val);
        [self saveModPrefs:prefs];
    }
}

- (void)syncSwitchUIForFlag:(NSInteger)idx on:(BOOL)on {
    for (UISwitch *sw in self.switches) {
        if (sw.tag == idx) {
            [sw setOn:on animated:YES];
            break;
        }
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

- (UIWindowScene *)bestWindowScene API_AVAILABLE(ios(13.0)) {
    UIWindowScene *activeScene = nil;
    UIWindowScene *inactiveScene = nil;
    UIWindowScene *anyScene = nil;
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        if (!anyScene) anyScene = ws;
        if (scene.activationState == UISceneActivationStateForegroundActive) {
            activeScene = ws;
            break;
        } else if (scene.activationState == UISceneActivationStateForegroundInactive && !inactiveScene) {
            inactiveScene = ws;
        }
    }
    return activeScene ?: (inactiveScene ?: anyScene);
}

- (UIWindow *)activeKeyWindow {
    if (@available(iOS 13.0, *)) {
        UIWindowScene *ws = [self bestWindowScene];
        if (ws) {
            for (UIWindow *w in ws.windows) {
                if (w != self.overlayWindow && w.isKeyWindow && !w.hidden) return w;
            }
            for (UIWindow *w in ws.windows) {
                if (w != self.overlayWindow && !w.hidden && w.bounds.size.width > 100.0) return w;
            }
        }
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    UIWindow *kw = [UIApplication sharedApplication].keyWindow;
    if (kw && kw != self.overlayWindow) return kw;
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w != self.overlayWindow && !w.hidden && w.bounds.size.width > 100.0) return w;
    }
#pragma clang diagnostic pop
    return nil;
}

- (UIViewController *)topViewController {
    if (self.overlayWindow && self.overlayWindow.rootViewController) {
        UIWindow *gw = [self activeKeyWindow];
        if (gw) self.savedGameKeyWindow = gw;
        [self.overlayWindow makeKeyWindow];
        UIViewController *vc = self.overlayWindow.rootViewController;
        while (vc.presentedViewController) vc = vc.presentedViewController;
        return vc;
    }
    UIWindow *win = [self activeKeyWindow];
    UIViewController *vc = win.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

- (void)restoreGameKeyWindowIfNeeded {
    if (self.overlayWindow && self.overlayWindow.isKeyWindow) {
        UIWindow *gw = self.savedGameKeyWindow ?: [self activeKeyWindow];
        if (gw && gw != self.overlayWindow && !gw.hidden) {
            [gw makeKeyWindow];
        }
    }
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return YES;
}

- (void)attachThreeFingerTapToGameWindow:(UIWindow *)gameWin {
    if (!gameWin || gameWin == self.overlayWindow) return;
    for (UIGestureRecognizer *gr in gameWin.gestureRecognizers) {
        if ([gr isKindOfClass:[UITapGestureRecognizer class]] &&
            ((UITapGestureRecognizer *)gr).numberOfTouchesRequired == 3) {
            return;
        }
    }
    UITapGestureRecognizer *tripleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onThreeFingerTap)];
    tripleTap.numberOfTouchesRequired = 3;
    tripleTap.numberOfTapsRequired = 1;
    tripleTap.cancelsTouchesInView = NO;
    tripleTap.delegate = self;
    [gameWin addGestureRecognizer:tripleTap];
}

- (void)clampOverlayFramesToBounds:(CGRect)bounds safeArea:(UIEdgeInsets)insets {
    if (bounds.size.width < 100.0 || bounds.size.height < 100.0) return;
    CGFloat minX = MAX(10.0, insets.left + 8.0);
    CGFloat maxX = bounds.size.width - MAX(10.0, insets.right + 8.0);
    CGFloat minY = MAX(18.0, insets.top + 8.0);
    CGFloat maxY = bounds.size.height - MAX(18.0, insets.bottom + 8.0);

    if (self.floatButton) {
        CGFloat bw = self.floatButton.bounds.size.width;
        CGFloat bh = self.floatButton.bounds.size.height;
        CGPoint c = self.floatButton.center;
        if (c.x < minX + bw * 0.5 || c.x > maxX - bw * 0.5 || c.y < minY + bh * 0.5 || c.y > maxY - bh * 0.5) {
            CGFloat nx = MAX(minX + bw * 0.5, MIN(maxX - bw * 0.5, c.x));
            CGFloat ny = MAX(minY + bh * 0.5, MIN(maxY - bh * 0.5, c.y));
            self.floatButton.center = CGPointMake(nx, ny);
        }
    }

    if (self.panelView && (!CGSizeEqualToSize(self.lastLayoutSize, bounds.size))) {
        self.lastLayoutSize = bounds.size;
        CGFloat pw = self.panelView.bounds.size.width;
        CGFloat ph = self.panelView.bounds.size.height;
        CGFloat availW = bounds.size.width - 16.0;
        CGFloat availH = bounds.size.height - 16.0;
        CGFloat scale = 1.0;
        if (pw > availW && pw > 0) scale = MIN(scale, availW / pw);
        if (ph > availH && ph > 0) scale = MIN(scale, availH / ph);
        self.panelView.transform = (scale < 0.99) ? CGAffineTransformMakeScale(scale, scale) : CGAffineTransformIdentity;
        self.panelView.center = CGPointMake(bounds.size.width * 0.5, bounds.size.height * 0.5);
    }
}

- (void)installLifecycleObservers {
    if (self.observersInstalled) return;
    self.observersInstalled = YES;
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(onLifecycleTrigger:) name:UIApplicationDidFinishLaunchingNotification object:nil];
    [nc addObserver:self selector:@selector(onLifecycleTrigger:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [nc addObserver:self selector:@selector(onLifecycleTrigger:) name:UIWindowDidBecomeKeyNotification object:nil];
    if (@available(iOS 13.0, *)) {
        [nc addObserver:self selector:@selector(onLifecycleTrigger:) name:UISceneDidActivateNotification object:nil];
    }
}

- (void)onLifecycleTrigger:(NSNotification *)note {
    (void)note;
    [self installOverlay];
}

- (void)startWatchdogIfNeeded {
    if (self.watchdogTimer) return;
    self.watchdogTimer = [NSTimer scheduledTimerWithTimeInterval:2.0
                                                          target:self
                                                        selector:@selector(installOverlay)
                                                        userInfo:nil
                                                         repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:self.watchdogTimer forMode:NSRunLoopCommonModes];
}

- (void)installOverlay {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self startWatchdogIfNeeded];

        UIWindowScene *targetScene = nil;
        if (@available(iOS 13.0, *)) {
            targetScene = [self bestWindowScene];
        }
        UIWindow *gameWin = [self activeKeyWindow];
        if (gameWin) {
            [self attachThreeFingerTapToGameWindow:gameWin];
        }

        // Wait until either a UIWindowScene (iOS 13+) or a live game UIWindow exists
        if (!targetScene && !gameWin) {
            return;
        }

        // Create dedicated passthrough top-level UIWindow once
        if (!self.overlayWindow) {
            CMOverlayWindow *ow = nil;
            if (@available(iOS 13.0, *)) {
                if (targetScene) {
                    ow = [[CMOverlayWindow alloc] initWithWindowScene:targetScene];
                }
            }
            if (!ow) {
                CGRect f = gameWin ? gameWin.bounds : [UIScreen mainScreen].bounds;
                if (f.size.width < 100.0 || f.size.height < 100.0) f = [UIScreen mainScreen].bounds;
                ow = [[CMOverlayWindow alloc] initWithFrame:f];
            }
            ow.windowLevel = UIWindowLevelAlert + 500.0;
            ow.backgroundColor = [UIColor clearColor];
            ow.opaque = NO;
            ow.clipsToBounds = NO;
            CMOverlayRootViewController *rvc = [[CMOverlayRootViewController alloc] init];
            ow.rootViewController = rvc;
            ow.hidden = NO;
            self.overlayWindow = ow;
        } else {
            // Live-heal windowScene binding & frame if scene changed or rotated
            if (@available(iOS 13.0, *)) {
                if (targetScene && self.overlayWindow.windowScene != targetScene) {
                    self.overlayWindow.windowScene = targetScene;
                }
                if (targetScene) {
                    CGRect sb = targetScene.coordinateSpace.bounds;
                    if (sb.size.width > 100.0 && sb.size.height > 100.0 &&
                        !CGRectEqualToRect(self.overlayWindow.frame, sb)) {
                        self.overlayWindow.frame = sb;
                    }
                }
            }
            self.overlayWindow.windowLevel = UIWindowLevelAlert + 500.0;
            if (!self.stealthHidden) {
                self.overlayWindow.hidden = NO;
                self.overlayWindow.alpha = 1.0;
            }
        }

        UIView *container = self.overlayWindow.rootViewController.view;
        if (!container) return;
        if (container.bounds.size.width < 100.0 || container.bounds.size.height < 100.0) {
            container.frame = self.overlayWindow.bounds;
        }

        if (!self.floatButton) {
            UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
            btn.frame = CGRectMake(24, 72, 48, 48);
            btn.backgroundColor = [UIColor colorWithRed:0.10 green:0.54 blue:0.94 alpha:0.94];
            btn.layer.cornerRadius = 24;
            btn.layer.borderWidth = 2.2;
            btn.layer.borderColor = [UIColor whiteColor].CGColor;
            btn.layer.shadowColor = [UIColor blackColor].CGColor;
            btn.layer.shadowOpacity = 0.55;
            btn.layer.shadowRadius = 5;
            btn.layer.shadowOffset = CGSizeMake(0, 2);
            [btn setTitle:@"MOD" forState:UIControlStateNormal];
            [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
            btn.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
            [btn addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];

            UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
            [btn addGestureRecognizer:pan];

            UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleButtonLongPress:)];
            lp.minimumPressDuration = 0.6;
            [btn addGestureRecognizer:lp];

            self.floatButton = btn;
            [container addSubview:btn];
        } else if (self.floatButton.superview != container) {
            [container addSubview:self.floatButton];
        }

        if (!self.panelView) {
            [self buildPanelInContainer:container];
        } else if (self.panelView.superview != container) {
            [container addSubview:self.panelView];
        }

        if (!self.stealthHidden) {
            self.floatButton.hidden = NO;
            self.floatButton.alpha = 1.0;
            if (self.panelVisible) {
                [container bringSubviewToFront:self.panelView];
            }
            [container bringSubviewToFront:self.floatButton];
        }

        UIEdgeInsets insets = UIEdgeInsetsZero;
        if (@available(iOS 11.0, *)) {
            insets = container.safeAreaInsets;
        }
        [self clampOverlayFramesToBounds:container.bounds safeArea:insets];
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

- (void)buildPanelInContainer:(UIView *)win {
    CGFloat bw = win.bounds.size.width;
    CGFloat bh = win.bounds.size.height;
    if (bw < 300.0 || bh < 300.0) {
        CGRect sb = [UIScreen mainScreen].bounds;
        bw = sb.size.width;
        bh = sb.size.height;
    }
    CGFloat maxW = bw - 16;
    CGFloat maxH = bh - 20;
    CGFloat w = MIN(352.0, MAX(310.0, maxW));
    CGFloat h = MIN(504.0, MAX(310.0, maxH));
    CGFloat x = (bw - w) * 0.5;
    CGFloat y = (bh - h) * 0.5;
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
    title.text = @"Township 41.1.0 v6.4 全功能精修版";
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

    UISegmentedControl *tabs = [[UISegmentedControl alloc] initWithItems:@[@"功能(24)", @"数值/等级", @"顶级黑科技", @"新开局/存档"]];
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
        @{@"t": @"防封 0 消耗模式 (强烈推荐)",    @"d": @"开:花钱顶栏0扣不暴涨 / 关:花钱反加",    @"i": @(kFlagSafeZeroSpend), @"hi": @1},
        @{@"t": @"深度防封禁护盾 (31处拦截)",     @"d": @"反作弊/CWv2/上报/封号/包名伪装常驻",    @"i": @(kFlagBypassAC),      @"hi": @1},
        @{@"t": @"植物种植 & 畜牧 99% 秒成熟",    @"d": @"作物种植与畜牧场全系加速99%秒收",      @"i": @(kFlagSpeedHarvest),  @"hi": @3},
        @{@"t": @"工厂订单 99% 秒生产 (40工厂)",  @"d": @"全部工厂加工时间缩减99%瞬间完成",      @"i": @(kFlagSpeedFactory),  @"hi": @3},
        @{@"t": @"火车 & 飞机 99% 秒到+双倍材",   @"d": @"火车飞机往返加速99% + 火车双倍建材",   @"i": @(kFlagSpeedTrainAir), @"hi": @3},
        @{@"t": @"海岛轮船 99% 秒返航",           @"d": @"发船航行时间缩减99% (1秒即刻返港)",    @"i": @(kFlagSpeedIsland),   @"hi": @3},
        @{@"t": @"建筑建造 99% 秒建成",           @"d": @"新建筑/扩地建造时间直减99%秒成",       @"i": @(kFlagSpeedBuild),    @"hi": @3},
        @{@"t": @"直升机订单金币 1000% (10倍)",   @"d": @"通行证黑科技：直升机金币收益直接x10",  @"i": @(kFlagHeliCoins10x),  @"hi": @3},
        @{@"t": @"黄金通行证解锁 & 全特权生效",   @"d": @"免费开黄金券+市场2倍商品/矿井/实验室", @"i": @(kFlagGoldenPass),    @"hi": @3},
        @{@"t": @"全皮肤解锁 (火车/船/机/港/镇)", @"d": @"全部限定/赛季皮肤直接拥有自由切换",    @"i": @(kFlagAllSkins),      @"hi": @3},
        @{@"t": @"全头像 / 头像框 / 彩色字体 / 徽章",@"d": @"原生写入解锁全部头像/金框/彩字/徽章", @"i": @(kFlagAllProfile),    @"hi": @3},
        @{@"t": @"无视余额 0 元购 / 免费秒加速",  @"d": @"开启自动联动0消耗，秒买秒加速不扣钱",    @"i": @(kFlagFreeShop),      @"hi": @2},
        @{@"t": @"三消无限步数 (绝不卡结算)",     @"d": @"走棋不扣剩余步数，通关正常结算奖励",    @"i": @(kFlagInfMoves),      @"hi": @2},
        @{@"t": @"三消局内道具无限免费",          @"d": @"锤子/手套/十字锤/大锤 0个也能无限点",   @"i": @(kFlagFreeBoosters),  @"hi": @2},
        @{@"t": @"三消/小游戏体力不减",           @"d": @"消耗生命时不扣减 (无限体力)",           @"i": @(kFlagInfLives),      @"hi": @0},
        @{@"t": @"探险活动无限能量 (0能畅通)",    @"d": @"砍树清障碍不扣能量，0能量照常砍",       @"i": @(kFlagInfExpEnergy),  @"hi": @2},
        @{@"t": @"绿钞免扣 / 反加 (顶栏同步)",    @"d": @"随顶部模式 0 消耗或反加，顶栏实时同步", @"i": @(kFlagSpendCash),     @"hi": @0},
        @{@"t": @"金币免扣 / 反加 (顶栏同步)",    @"d": @"随顶部模式 0 消耗或反加，顶栏实时同步", @"i": @(kFlagSpendCoins),    @"hi": @0},
        @{@"t": @"活动/赛舟/通行证币免扣/反加",   @"d": @"Event / Regata / SP 同步受控",          @"i": @(kFlagSpendEvent),    @"hi": @0},
        @{@"t": @"仓库商品消耗不减",              @"d": @"农作物/工厂产品只增不减",               @"i": @(kFlagBarnProdNoDec), @"hi": @0},
        @{@"t": @"建筑与扩地材料不减",            @"d": @"砖/玻璃/板/钉/锤/斧/镐等不扣",          @"i": @(kFlagBarnMatNoDec),  @"hi": @0},
        @{@"t": @"无限仓库容量 (扩容1万倍/999万)",@"d": @"仓库上限锁定 9,999,999 (不改存档)",     @"i": @(kFlagUnlimBarn),     @"hi": @0},
        @{@"t": @"城镇人口上限解锁 (99.9万)",     @"d": @"免堆社区建筑，直接解锁全部工厂/扩地",   @"i": @(kFlagUnlimPop),      @"hi": @2},
        @{@"t": @"金币与绿钞 10 倍收益",          @"d": @"收获/订单/奖励自动 x10 (按需开启)",     @"i": @(kFlagGain10x),       @"hi": @0},
    ];

    [self.switches removeAllObjects];
    CGFloat rowY = 4;
    for (NSDictionary *def in toggleDefs) {
        NSInteger idx = [def[@"i"] integerValue];
        NSInteger hi  = [def[@"hi"] integerValue];
        UIView *row = [[UIView alloc] initWithFrame:CGRectMake(14, rowY, w - 28, 46)];
        row.backgroundColor = (hi == 1)
            ? [UIColor colorWithRed:0.10 green:0.20 blue:0.16 alpha:1.0]
            : (hi == 3) ? [UIColor colorWithRed:0.22 green:0.16 blue:0.08 alpha:1.0]
            : (hi == 2) ? [UIColor colorWithRed:0.12 green:0.16 blue:0.24 alpha:1.0]
                        : [UIColor colorWithWhite:0.14 alpha:1.0];
        row.layer.cornerRadius = 8;

        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(10, 5, w - 98, 20)];
        lbl.text = def[@"t"];
        lbl.textColor = (hi == 1)
            ? [UIColor colorWithRed:0.55 green:0.98 blue:0.72 alpha:1.0]
            : (hi == 3) ? [UIColor colorWithRed:1.00 green:0.84 blue:0.38 alpha:1.0]
            : (hi == 2) ? [UIColor colorWithRed:0.65 green:0.88 blue:1.00 alpha:1.0]
                        : [UIColor whiteColor];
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
        sw.on = (*CMFlagSlotPtr(idx) != 0);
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
    uint8_t curMult = *CMFlagSlotPtr(kFlagExpMult);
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
        @{@"t": @"Coins (金币·顶栏直刷)",   @"s": @"onCoins",      @"c": amber},
        @{@"t": @"Cash (绿钞·直刷平账)",    @"s": @"onCash",       @"c": green},
        @{@"t": @"Exp (经验·直接升级)",     @"s": @"onExp",        @"c": blue},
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

    CGFloat ly = gy + 3 * 34 + 6;
    UILabel *lvlTitle = [[UILabel alloc] initWithFrame:CGRectMake(14, ly, w - 28, 18)];
    lvlTitle.text = @"真实等级定制 (最高1100级 · 官方set_level同步经验不封号)";
    lvlTitle.textColor = [UIColor colorWithRed:1.0 green:0.84 blue:0.38 alpha:1.0];
    lvlTitle.font = [UIFont boldSystemFontOfSize:11];
    [rScroll addSubview:lvlTitle];
    ly += 22;

    [rScroll addSubview:[self makeButtonWithFrame:CGRectMake(14, ly, halfW, 29)
                                            title:@"真实 +10 级"
                                            color:teal
                                           action:@selector(onLevelPlus10)]];
    [rScroll addSubview:[self makeButtonWithFrame:CGRectMake(14 + halfW + 8, ly, halfW, 29)
                                            title:@"真实 +50 级"
                                            color:rose
                                           action:@selector(onLevelPlus50)]];
    ly += 34;
    [rScroll addSubview:[self makeButtonWithFrame:CGRectMake(14, ly, w - 28, 30)
                                            title:@"直达上方输入框目标等级 (1~1100级)"
                                            color:[UIColor colorWithRed:0.74 green:0.42 blue:0.10 alpha:1.0]
                                           action:@selector(onLevelSetTarget)]];

    CGFloat cy = ly + 38;
    UITextField *ck = [[UITextField alloc] initWithFrame:CGRectMake(14, cy, w - 28, 28)];
    ck.backgroundColor = [UIColor colorWithWhite:0.18 alpha:1.0];
    ck.textColor = [UIColor whiteColor];
    ck.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    ck.layer.cornerRadius = 6;
    ck.autocorrectionType = UITextAutocorrectionTypeNo;
    ck.autocapitalizationType = UITextAutocapitalizationTypeNone;
    ck.text = @"Brick";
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

    // ================= Page 3: Scrollable Anti-Ban Sanitizer & Verified Supply Kits =================
    UIView *kp = [[UIView alloc] initWithFrame:pageFrame];
    kp.hidden = YES;

    UIScrollView *kScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, pageFrame.size.height)];
    kScroll.showsVerticalScrollIndicator = YES;
    kScroll.alwaysBounceVertical = YES;

    UILabel *kHint = [[UILabel alloc] initWithFrame:CGRectMake(14, 2, w - 28, 34)];
    kHint.text = @"v6.0 顶级套餐全量原生直刷：7种券、三色宝石、珠子、40工厂/火车/海岛满级、通行证全奖";
    kHint.textColor = [UIColor colorWithRed:1.0 green:0.88 blue:0.48 alpha:1.0];
    kHint.font = [UIFont boldSystemFontOfSize:11];
    kHint.numberOfLines = 2;
    [kScroll addSubview:kHint];

    UIColor *gold   = [UIColor colorWithRed:0.80 green:0.50 blue:0.08 alpha:1.0];
    UIColor *crimson= [UIColor colorWithRed:0.72 green:0.16 blue:0.26 alpha:1.0];
    UIColor *emerald= [UIColor colorWithRed:0.10 green:0.58 blue:0.38 alpha:1.0];
    UIColor *indigo = [UIColor colorWithRed:0.28 green:0.32 blue:0.78 alpha:1.0];
    NSArray<NSDictionary *> *kits = @[
        @{@"t": @"一键 268 顶级全满套餐 (全币/全券/满级/通行证/99%加速)", @"s": @"onKitUltimate268",       @"c": crimson},
        @{@"t": @"一键当前赛季通行证黄金券 + 满级直接领全奖",              @"s": @"onKitSeasonPassMax",     @"c": gold},
        @{@"t": @"一键 40 工厂 + 3 火车 + 4 海岛全满级 (永久存档)",        @"s": @"onKitMaxAllIndustry",    @"c": indigo},
        @{@"t": @"一键全部在途海岛轮船 99% 秒返航",                       @"s": @"onKitSpeedInFlightShips",@"c": teal},
        @{@"t": @"全套 7 种券各 +1000 (装货/商人/工厂/火车/海岛/扩地/仓库)",@"s": @"onKitAll7Coupons",       @"c": [UIColor colorWithRed:0.12 green:0.48 blue:0.84 alpha:1.0]},
        @{@"t": @"土地全开专包: 扩地券 +1000 & 扩地铲斧锯 +1000",          @"s": @"onKitLandExpandPack",    @"c": emerald},
        @{@"t": @"红/绿/蓝三色宝石各 +1000 (gem1~3 · 不占仓库)",           @"s": @"onKit3ColorGems",        @"c": purple},
        @{@"t": @"珠子(珍珠) +1000 & 四叶草/宝石/礼券 +1000",              @"s": @"onKitPearlsAndClover",   @"c": rose},
        @{@"t": @"全仓库真实材料/建材/工具/矿具 各+1000 (动态真表)",        @"s": @"onKitAllRealMats",       @"c": [UIColor colorWithRed:0.14 green:0.54 blue:0.74 alpha:1.0]},
        @{@"t": @"消消乐全套道具 +1000 & 探险能量+1000/体力+100",          @"s": @"onKitM3Boosts",          @"c": [UIColor colorWithRed:0.56 green:0.24 blue:0.68 alpha:1.0]},
        @{@"t": @"全套金属锭 +1000 (铜/银/金/白金 · 自动同步影子)",         @"s": @"onKitBullions",          @"c": blue},
        @{@"t": @"一键官方级深度洗白 (清29封号键 + 7影子 + GHash对齐)",     @"s": @"onKitCleanBan",          @"c": [UIColor colorWithRed:0.10 green:0.62 blue:0.42 alpha:1.0]},
        @{@"t": @"富豪货币包 (金币+5000万 & 绿钞+5000万 · 平账OK)",        @"s": @"onKitRich",              @"c": amber},
        @{@"t": @"仓库升级三件套 +1000 (nailMat/hammer/paint)",           @"s": @"onKitBarnUp",            @"c": green},
        @{@"t": @"社区建材三件套 +1000 (Brick/Glass/Plita)",              @"s": @"onKitCommunity",         @"c": [UIColor colorWithRed:0.64 green:0.34 blue:0.18 alpha:1.0]},
        @{@"t": @"矿山工具三件套 +1000 (pick/axe/TNT/炸药)",              @"s": @"onKitMine",              @"c": [UIColor colorWithRed:0.45 green:0.35 blue:0.22 alpha:1.0]},
        @{@"t": @"工具交换建筑工具 +1000 (drill/powersaw/jackhammer)",     @"s": @"onKitExpand",            @"c": [UIColor colorWithRed:0.18 green:0.46 blue:0.56 alpha:1.0]},
        @{@"t": @"活动/赛舟/通行证币各 +100K & 探险能量 +500",             @"s": @"onKitEvents",            @"c": [UIColor colorWithRed:0.28 green:0.42 blue:0.72 alpha:1.0]},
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

    UILabel *toast = [[UILabel alloc] initWithFrame:CGRectMake(12, h - 24, w - 24, 18)];
    toast.textColor = [UIColor colorWithRed:1.0 green:0.86 blue:0.40 alpha:1.0];
    toast.font = [UIFont monospacedSystemFontOfSize:10.5 weight:UIFontWeightMedium];
    toast.textAlignment = NSTextAlignmentCenter;
    toast.text = @"v6.4 Ready | 0元购/无限体力道具能量/全厂冶炼99%/全皮肤资料全效";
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
    for (UIView *sub in [sScroll.subviews copy]) [sub removeFromSuperview];

    CGFloat w = sScroll.bounds.size.width;
    CGFloat halfW = (w - 28 - 8) / 2.0;
    CGFloat y = 4;

    CMProfileManager *pm = [CMProfileManager shared];
    if (CMIsGameLoaded()) {
        [pm updateActiveSlotStatsWithLevel:CMGetLevel() coins:CMGetInt("money") cash:CMGetInt("moneyCash")];
    }
    NSDictionary *active = [pm activeSlotDict];
    NSString *activeId = active[@"id"] ?: @"slot_main";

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
    int32_t curLvl   = CMIsGameLoaded() ? CMGetLevel() : [active[@"level"] intValue];
    int64_t curCoins = CMIsGameLoaded() ? CMGetInt("money") : [active[@"coins"] longLongValue];
    int64_t curCash  = CMIsGameLoaded() ? CMGetInt("moneyCash") : [active[@"cash"] longLongValue];
    bSub.text = [NSString stringWithFormat:@"Lv.%d  金币:%@  绿钞:%@  (泵:%u)",
                 curLvl, [self formatShortNumber:curCoins], [self formatShortNumber:curCash],
                 (unsigned)(gGameThreadTickCount > 0 ? 1 : 0)];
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

    [sScroll addSubview:[self makeButtonWithFrame:CGRectMake(14, y, halfW, 36)
                                            title:@"+ 开启全新进度 (新开局)"
                                            color:[UIColor colorWithRed:0.12 green:0.54 blue:0.90 alpha:1.0]
                                           action:@selector(onStartNewGameTap)]];
    [sScroll addSubview:[self makeButtonWithFrame:CGRectMake(14 + halfW + 8, y, halfW, 36)
                                            title:@"复制当前进度为新档"
                                            color:[UIColor colorWithRed:0.46 green:0.30 blue:0.76 alpha:1.0]
                                           action:@selector(onCloneCurrentTap)]];
    y += 42;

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

    NSArray<NSDictionary *> *slots = [pm allSlots];
    UILabel *secLbl = [[UILabel alloc] initWithFrame:CGRectMake(14, y, w - 28, 18)];
    secLbl.text = [NSString stringWithFormat:@"所有存档槽位 (%lu) · 全沙盒独立 · 保留热更包：", (unsigned long)slots.count];
    secLbl.textColor = [UIColor colorWithWhite:0.70 alpha:1.0];
    secLbl.font = [UIFont boldSystemFontOfSize:11];
    [sScroll addSubview:secLbl];
    y += 22;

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
        nameLbl.textColor = isCurrent ? [UIColor colorWithRed:0.58 green:0.90 blue:1.0 alpha:1.0] : [UIColor whiteColor];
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

        CGFloat bx = 10, by = 41, bh = 25;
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

- (void)performSaveAndCleanRestartWithMessage:(NSString *)msg {
    [self showToast:msg];
    // Queue native SaveGame on real game thread so latest changes flush cleanly before _exit(0);
    // 1.0s fallback ensures exit even if still on title/loading screen.
    CMEnqueueOnGameThread(^{
        CMNativeSaveGameOnGameThread();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            _exit(0);
        });
    }, ^{
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.40 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            _exit(0);
        });
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.1 * NSEC_PER_SEC)),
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
                         message:@"系统会先将当前进度原生落盘并完整归档，再清空全沙盒进入 Lv.1 全新教程！\n确认后将退出，重新点开图标即进入新进度。"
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
        if ([pm scheduleNewGameWithName:name isolateGC:[pm defaultIsolateGC]]) {
            [self performSaveAndCleanRestartWithMessage:@"指令已落盘！正在保存并退出，请重开游戏"];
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
        if ([pm scheduleCloneCurrentWithName:name isolateGC:[pm defaultIsolateGC]]) {
            [self performSaveAndCleanRestartWithMessage:@"副本指令已落盘！正在保存并退出"];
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
                         message:@"系统将先原生落盘并保存当前进度，再完整还原目标存档。\n确认后游戏将自动退出，重新点击桌面图标即进入目标进度。"
                  preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:@"保存并切换"
                                           style:UIAlertActionStyleDefault
                                         handler:^(UIAlertAction * _Nonnull action) {
        if ([pm scheduleSwitchToSlot:tid]) {
            [self performSaveAndCleanRestartWithMessage:[NSString stringWithFormat:@"已安排切换至「%@」，重开生效", tname]];
        } else {
            [self showToast:@"目标槽位尚未有备份文件，无法切换"];
        }
    }]];
    [[self topViewController] presentViewController:ac animated:YES completion:nil];
}

- (void)onBackupCurrentSlotTap:(UIButton *)sender {
    CMProfileManager *pm = [CMProfileManager shared];
    NSString *aid = [pm activeSlotId];
    CMEnqueueOnGameThread(^{
        CMNativeSaveGameOnGameThread();
        dispatch_async(dispatch_get_main_queue(), ^{
            BOOL ok = [pm backupCurrentLiveStateToSlot:aid];
            [self rebuildSavesPage];
            [self showToast:ok ? @"当前进度已原生落盘并快照备份成功" : @"备份失败，请稍后重试"];
        });
    }, ^{
        BOOL ok = [pm backupCurrentLiveStateToSlot:aid];
        [self rebuildSavesPage];
        [self showToast:ok ? @"当前进度已快照备份成功" : @"备份失败，请稍后重试"];
    });
}

- (void)onRenameSlotTap:(UIButton *)sender {
    CMProfileManager *pm = [CMProfileManager shared];
    NSArray<NSDictionary *> *slots = [pm allSlots];
    if (sender.tag < 0 || sender.tag >= (NSInteger)slots.count) return;
    NSDictionary *slot = slots[sender.tag];
    NSString *sid = slot[@"id"];
    NSString *oldName = slot[@"name"] ?: sid;

    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"重命名存档" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.text = oldName; }];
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
    [pm toggleIsolateGCForSlot:slots[sender.tag][@"id"]];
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
    [self restoreGameKeyWindowIfNeeded];
}

- (void)handleButtonLongPress:(UILongPressGestureRecognizer *)lp {
    if (lp.state == UIGestureRecognizerStateBegan) [self enterStealthHide];
}

- (void)onThreeFingerTap {
    self.stealthHidden = !self.stealthHidden;
    self.floatButton.hidden = self.stealthHidden;
    if (self.stealthHidden) {
        self.panelVisible = NO;
        self.panelView.hidden = YES;
        [self restoreGameKeyWindowIfNeeded];
    } else {
        if (self.overlayWindow) {
            self.overlayWindow.hidden = NO;
            self.overlayWindow.windowLevel = UIWindowLevelAlert + 500.0;
        }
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
        if (sw.isOn) {
            // Auto-link Safe Zero-Spend + Coins/Cash No-Decrease so spending never goes negative!
            [self setFlagByte:kFlagSafeZeroSpend value:1 persist:YES];
            [self setFlagByte:kFlagSpendCash     value:1 persist:YES];
            [self setFlagByte:kFlagSpendCoins    value:1 persist:YES];
            [self syncSwitchUIForFlag:kFlagSafeZeroSpend on:YES];
            [self syncSwitchUIForFlag:kFlagSpendCash     on:YES];
            [self syncSwitchUIForFlag:kFlagSpendCoins    on:YES];
            [self showToast:@"0元购已开 (已自动联动开启防封0消耗+免扣)"];
        } else {
            [self showToast:@"0元购已关 (恢复真实余额检查)"];
        }
    } else if (sw.tag == kFlagInfLives) {
        [self showToast:sw.isOn ? @"已开启官方原生 ∞ 无限体力 (0体力照常进关且不扣)" : @"已关闭无限体力"];
    } else if (sw.tag == kFlagFreeBoosters) {
        [self showToast:sw.isOn ? @"已开三消无限免费道具 (局前+局内0库存免费无限用)" : @"已关闭三消免费道具"];
    } else if (sw.tag == kFlagInfExpEnergy) {
        [self showToast:sw.isOn ? @"已开探险无限能量 (0能量直接砍任意障碍·不污档)" : @"已关闭探险无限能量"];
    } else if (sw.tag == kFlagUnlimPop) {
        [self showToast:sw.isOn ? @"已解锁人口上限99.9万 + 免人口建厂/扩地/建田" : @"已恢复真实人口限制"];
    } else if (sw.tag == kFlagSpeedIsland && sw.isOn) {
        CMEnqueueOnGameThread(^{
            NSInteger n = CMNativeSpeedUpInFlightShipsOnGameThread();
            dispatch_async(dispatch_get_main_queue(), ^{
                [self showToast:[NSString stringWithFormat:@"海岛99%%秒返航已开 (新发船3秒 + 在途%ld岛已秒返)", (long)n]];
            });
        }, ^{
            [self showToast:@"海岛99%秒返航已开 (发船即3秒返航)"];
        });
    } else if (sw.tag == kFlagGoldenPass && sw.isOn) {
        CMEnqueueOnGameThread(^{
            NSInteger n = CMNativeActivateGoldenPassOnlyOnGameThread();
            dispatch_async(dispatch_get_main_queue(), ^{
                [self showToast:n > 0 ? @"黄金通行证已原生激活 + 全特权生效 (直接领黄金奖励!)" : @"黄金通行证全特权已开 (进城自动激活黄金券)"];
            });
        }, ^{
            [self showToast:@"黄金通行证全特权已开 (进城自动激活)"];
        });
    } else if (sw.tag == kFlagAllProfile && sw.isOn) {
        CMEnqueueOnGameThread(^{
            BOOL refreshed = CMNativeRefreshProfileUnlocksOnGameThread();
            dispatch_async(dispatch_get_main_queue(), ^{
                [self showToast:refreshed ? @"全头像/头像框/招牌/彩字/徽章已立即原生解锁！" : @"全资料解锁已开 (打开个人资料页即全亮)"];
            });
        }, ^{
            [self showToast:@"全资料解锁已开 (进城打开资料页即全亮)"];
        });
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
    CMEnqueueOnGameThread(^{
        CMNativeActivateGoldenPassOnlyOnGameThread();
        CMNativeSpeedUpInFlightShipsOnGameThread();
        CMNativeRefreshProfileUnlocksOnGameThread();
    }, nil);
    [self showToast:@"v6.4 全功能推荐全开 (0元购+全系加速+无限体力道具能量+全皮肤资料)"];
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

- (void)textFieldDidBeginEditing:(UITextField *)textField {
    (void)textField;
    if (self.overlayWindow && !self.overlayWindow.isKeyWindow) {
        UIWindow *gw = [self activeKeyWindow];
        if (gw) self.savedGameKeyWindow = gw;
        [self.overlayWindow makeKeyWindow];
    }
}

- (void)textFieldDidEndEditing:(UITextField *)textField {
    (void)textField;
    [self restoreGameKeyWindowIfNeeded];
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
        if (self.overlayWindow) {
            self.overlayWindow.hidden = NO;
            self.overlayWindow.windowLevel = UIWindowLevelAlert + 500.0;
        }
        [self.panelView.superview bringSubviewToFront:self.panelView];
        [self.floatButton.superview bringSubviewToFront:self.floatButton];
        if (self.tabControl.selectedSegmentIndex == 1) [self refreshStatus];
        else if (self.tabControl.selectedSegmentIndex == 3) [self rebuildSavesPage];
    } else {
        [self.amountField resignFirstResponder];
        [self.customKeyField resignFirstResponder];
        [self restoreGameKeyWindowIfNeeded];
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
        CGFloat clampedY = MAX(50.0, MIN(sv.bounds.size.height - 50.0, v.center.y));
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

// ================= Native Game-Thread Resource Edits =================

- (void)applyKey:(const char *)key label:(NSString *)label {
    NSString *keyStr = [NSString stringWithUTF8String:key];
    int64_t amt = [self inputAmount];
    BOOL setMode = [self isSetMode];
    CMEnqueueOnGameThread(^{
        int64_t next = CMNativeApplyGenericKeyOnGameThread(keyStr.UTF8String, amt, setMode);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshStatus];
            [self showToast:[NSString stringWithFormat:@"%@ -> %lld (顶栏已同步)", label, next]];
        });
    }, ^{
        int64_t cur = CMGetInt(keyStr.UTF8String);
        int64_t next = setMode ? amt : (cur + amt);
        if (next < 0) next = 0;
        CMSetInt(keyStr.UTF8String, next);
        CMSyncShadowIfNeeded(keyStr.UTF8String, next);
        if (strcmp(keyStr.UTF8String, "moneyCash") == 0) CMRebalanceCashLedger(next);
        [self refreshStatus];
        [self showToast:[NSString stringWithFormat:@"%@ -> %lld (未进城·进城后生效)", label, next]];
    });
}

- (void)onCoins      { [self applyKey:"money"      label:@"Coins"]; }
- (void)onCash       { [self applyKey:"moneyCash"  label:@"Cash (GHash+账本OK)"]; }
- (void)onExp        { [self applyKey:"experience" label:@"Exp (原生升级OK)"]; }
- (void)onEventCash  { [self applyKey:"EventCash"  label:@"EventCash"]; }
- (void)onRegataCash { [self applyKey:"RegataCash" label:@"RegataCash"]; }
- (void)onSPCash     { [self applyKey:"SPCash"     label:@"SPCash"]; }

// ================= v6.0 Real Level Customizer (up to Lv.1100, synced exp) =================

- (void)runLevelUpToTarget:(int32_t)targetLvl {
    if (targetLvl > 1100) targetLvl = 1100;
    if (targetLvl < 1) targetLvl = 1;
    CMEnqueueOnGameThread(^{
        int32_t now = CMNativeLevelUpBatchOnGameThread(targetLvl, 10);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshStatus];
            if (now < targetLvl) {
                [self showToast:[NSString stringWithFormat:@"正在真实升级: Lv.%d -> 目标 Lv.%d ...", now, targetLvl]];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)),
                               dispatch_get_main_queue(), ^{
                    [self runLevelUpToTarget:targetLvl];
                });
            } else {
                [self showToast:[NSString stringWithFormat:@"真实等级定制完成: 当前 Lv.%d (经验与影子已同步)", now]];
            }
        });
    }, ^{
        [self showToast:@"请先进入主城镇地图后再进行真实等级定制"];
    });
}

- (void)onLevelPlus10 {
    int32_t cur = CMGetLevel();
    int32_t dst = MIN(1100, cur + 10);
    [self runLevelUpToTarget:dst];
}

- (void)onLevelPlus50 {
    int32_t cur = CMGetLevel();
    int32_t dst = MIN(1100, cur + 50);
    [self runLevelUpToTarget:dst];
}

- (void)onLevelSetTarget {
    int64_t val = [self inputAmount];
    if (val < 1 || val > 1100) {
        [self showToast:@"请在上方输入框填入 1 ~ 1100 的目标等级"];
        return;
    }
    int32_t cur = CMGetLevel();
    if ((int32_t)val <= cur) {
        [self showToast:[NSString stringWithFormat:@"当前已 Lv.%d，请输入高于当前等级的数字 (<=1100)", cur]];
        return;
    }
    [self runLevelUpToTarget:(int32_t)val];
}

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
    int64_t amt = [self inputAmount];
    BOOL setMode = [self isSetMode];
    CMEnqueueOnGameThread(^{
        int64_t next = CMNativeApplyMaterialOnGameThread(k.UTF8String, amt, setMode);
        CMNotifyMaterialUIUpdate();
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:[NSString stringWithFormat:@"%@ -> %lld (已刷UI)", k, next]];
        });
    }, ^{
        int64_t cur = CMGetInt(k.UTF8String);
        int64_t next = setMode ? amt : (cur + amt);
        if (next < 0) next = 0;
        CMSetInt(k.UTF8String, next);
        CMSyncShadowIfNeeded(k.UTF8String, next);
        [self showToast:[NSString stringWithFormat:@"%@ -> %lld", k, next]];
    });
}

// ================= Anti-Ban Sanitizer & Verified Real-Key Supply Kits =================

- (void)runMaterialKit:(NSArray<NSString *> *)keys delta:(int64_t)delta toast:(NSString *)toast {
    CMEnqueueOnGameThread(^{
        for (NSString *k in keys) {
            CMNativeApplyMaterialOnGameThread(k.UTF8String, delta, NO);
        }
        CMNotifyMaterialUIUpdate();
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:toast];
        });
    }, ^{
        for (NSString *k in keys) {
            int64_t next = CMGetInt(k.UTF8String) + delta;
            CMSetInt(k.UTF8String, next);
            CMSyncShadowIfNeeded(k.UTF8String, next);
        }
        [self showToast:toast];
    });
}

- (void)onKitUltimate268 {
    // Enable all v6.0 Black-Tech live switches immediately
    NSArray<NSNumber *> *enableFlags = @[
        @(kFlagSafeZeroSpend), @(kFlagBypassAC), @(kFlagSpendCash), @(kFlagSpendCoins),
        @(kFlagSpendEvent), @(kFlagBarnProdNoDec), @(kFlagBarnMatNoDec), @(kFlagUnlimBarn),
        @(kFlagUnlimPop), @(kFlagSpeedHarvest), @(kFlagSpeedBuild), @(kFlagSpeedFactory),
        @(kFlagSpeedTrainAir), @(kFlagSpeedIsland), @(kFlagHeliCoins10x),
        @(kFlagGoldenPass), @(kFlagAllSkins), @(kFlagAllProfile)
    ];
    for (NSNumber *fn in enableFlags) {
        [self setFlagByte:fn.integerValue value:1 persist:YES];
        [self syncSwitchUIForFlag:fn.integerValue on:YES];
    }

    CMEnqueueOnGameThread(^{
        // 1. 1亿金币 + 1亿绿钞 (原生顶栏同步 + 账本平账)
        CMNativeApplyCoinsOnGameThread(100000000LL, NO);
        CMNativeApplyCashOnGameThread(100000000LL, NO);
        // 2. 全套 7 种券各 +1000
        CMNativeAddAll7CouponsOnGameThread(1000);
        // 3. 三色宝石各 +1000 + 珠子 +1000 + 四叶草/礼券 +1000
        CMNativeAdd3GemsOnGameThread(1000);
        CMNativeApplyMaterialOnGameThread("pearlCounter", 1000, NO);
        CMNativeApplyMaterialOnGameThread("cloverCounter", 1000, NO);
        CMNativeApplyMaterialOnGameThread("couponsCounter", 1000, NO);
        // 4. 全仓库真实材料/矿具/建材/扩地 +1000 (动态真表)
        NSInteger nMats = CMNativeAddAllEngineMaterialsOnGameThread(1000);
        // 5. 金属锭 + 消消乐全套11种道具各 +1000
        static const char *kExtras[] = {
            "BronzeBullionCounter", "SilverBullionCounter", "GoldBullionCounter", "PlatinumBullionCounter",
            "m3_boosts_HammerBonus", "m3_boosts_Glove", "m3_boosts_HammerCross", "m3_boosts_MalletBooster",
            "m3_boosts_HorizontalLineBooster", "m3_boosts_VerticalLineBooster",
            "m3_boosts_ReshuffleBooster", "m3_boosts_FishMultiplier",
            "m3_boosts_rocket", "m3_boosts_bomb", "m3_boosts_lightning",
            "m1", "m2", "m3", "pick", "axe", "TNT", "Dynamite",
            "nailMat", "hammerMat", "paintRedMat", "Brick", "Glass", "Plita",
            "drill", "powersaw", "jackhammer"
        };
        for (size_t i = 0; i < sizeof(kExtras)/sizeof(kExtras[0]); i++) {
            CMNativeApplyMaterialOnGameThread(kExtras[i], 1000, NO);
        }
        // 6. 40工厂 + 3火车 + 4海岛全满级 + 在途船只秒返航 (已修CostBufCtor/skip home)
        NSInteger nF = 0, nT = 0, nI = 0;
        CMNativeMaxAllUpgradesOnGameThread(&nF, &nT, &nI);
        CMNativeSpeedUpInFlightShipsOnGameThread();
        // 7. 当前赛季通行证激活黄金券 + 原生AddPoints拉满全奖
        NSInteger nSP = CMNativeMaxSeasonPassOnGameThread();
        // 8. 原生刷新解锁全头像/头像框/彩字/徽章
        CMNativeRefreshProfileUnlocksOnGameThread();
        // 9. 深度洗白 + UI 刷新
        CMDeepSanitizeCheaterSave();
        CMNotifyMaterialUIUpdate();

        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshStatus];
            [self showToast:[NSString stringWithFormat:
                @"268顶级全满OK! 材料%ld种+7券+满级(厂%ld/车%ld/岛%ld)+通行证%ld",
                (long)nMats, (long)nF, (long)nT, (long)nI, (long)nSP]];
        });
    }, ^{
        [self showToast:@"请先进入主城镇地图后再点击 268 顶级全满套餐"];
    });
}

- (void)onKitSeasonPassMax {
    [self setFlagByte:kFlagGoldenPass value:1 persist:YES];
    [self syncSwitchUIForFlag:kFlagGoldenPass on:YES];
    CMEnqueueOnGameThread(^{
        NSInteger n = CMNativeMaxSeasonPassOnGameThread();
        dispatch_async(dispatch_get_main_queue(), ^{
            if (n > 0) {
                [self showToast:[NSString stringWithFormat:@"通行证已激活黄金券并拉满(%ld个赛季)，打开通行证直接领全奖！", (long)n]];
            } else {
                [self showToast:@"已开黄金通行证特权(未检测到进行中赛季，请进入主城刷新)"];
            }
        });
    }, ^{
        [self showToast:@"请先进入主城镇界面后再点击通行证满级"];
    });
}

- (void)onKitMaxAllIndustry {
    CMEnqueueOnGameThread(^{
        NSInteger nF = 0, nT = 0, nI = 0;
        CMNativeMaxAllUpgradesOnGameThread(&nF, &nT, &nI);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:[NSString stringWithFormat:@"已原生升满: 工厂%ld座 / 火车%ld列 / 海岛%ld个 (永久存档)", (long)nF, (long)nT, (long)nI]];
        });
    }, ^{
        [self showToast:@"请先进入主城镇地图后再一键升满工厂/火车/海岛"];
    });
}

- (void)onKitSpeedInFlightShips {
    [self setFlagByte:kFlagSpeedIsland value:1 persist:YES];
    [self syncSwitchUIForFlag:kFlagSpeedIsland on:YES];
    CMEnqueueOnGameThread(^{
        NSInteger n = CMNativeSpeedUpInFlightShipsOnGameThread();
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:[NSString stringWithFormat:@"已对 %ld 个海岛在途船只执行 99%% 秒返航并开启海岛加速开关", (long)n]];
        });
    }, ^{
        [self showToast:@"已开启海岛99%秒返航开关 (进城后新发船只自动秒返)"];
    });
}

- (void)onKitAll7Coupons {
    CMEnqueueOnGameThread(^{
        CMNativeAddAll7CouponsOnGameThread(1000);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:@"全套 7 种券各 +1000 OK (装货/商人/厂/车/岛/扩地/仓库)"];
        });
    }, ^{
        [self showToast:@"请先进入主城镇地图后再发放全套7种券"];
    });
}

- (void)onKitLandExpandPack {
    [self setFlagByte:kFlagSpeedBuild value:1 persist:YES];
    [self syncSwitchUIForFlag:kFlagSpeedBuild on:YES];
    CMEnqueueOnGameThread(^{
        CMCppString src;
        CMInitCppString(&src, "reward");
        FnAddFreeCoupon fnExp = (FnAddFreeCoupon)(MainImageSlide() + kVA_AddExpandCoupon);
        fnExp(GameInfoPtr(), 1000, &src);
        CMNativeApplyMaterialOnGameThread("m1", 1000, NO);
        CMNativeApplyMaterialOnGameThread("m2", 1000, NO);
        CMNativeApplyMaterialOnGameThread("m3", 1000, NO);
        CMNotifyMaterialUIUpdate();
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:@"土地全开专包OK: 扩地券+1000 + 铲斧锯+1000 + 已开建造99%秒开"];
        });
    }, ^{
        [self showToast:@"请先进入主城镇地图后再领取土地全开专包"];
    });
}

- (void)onKit3ColorGems {
    CMEnqueueOnGameThread(^{
        CMNativeAdd3GemsOnGameThread(1000);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:@"红/绿/蓝三色宝石各 +1000 OK (不占仓库容量)"];
        });
    }, ^{
        CMSetInt("gem1", CMGetInt("gem1") + 1000);
        CMSetInt("gem2", CMGetInt("gem2") + 1000);
        CMSetInt("gem3", CMGetInt("gem3") + 1000);
        [self showToast:@"红/绿/蓝三色宝石各 +1000 OK"];
    });
}

- (void)onKitPearlsAndClover {
    [self runMaterialKit:@[@"pearlCounter", @"cloverCounter", @"gemsCounter", @"couponsCounter"]
                   delta:1000
                   toast:@"珠子(珍珠)/四叶草/宝石/礼券 各 +1000 OK"];
}

- (void)onKitCleanBan {
    CMEnqueueOnGameThread(^{
        CMDeepSanitizeCheaterSave();
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:@"深度洗白OK: 29封号键已清 + 7影子校验 + GHash对齐"];
        });
    }, ^{
        CMDeepSanitizeCheaterSave();
        [self showToast:@"深度洗白OK: 29封号键已清 + 7影子校验 + GHash对齐"];
    });
}

- (void)onKitAllRealMats {
    CMEnqueueOnGameThread(^{
        NSInteger n = CMNativeAddAllEngineMaterialsOnGameThread(1000);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (n > 0) {
                [self showToast:[NSString stringWithFormat:@"真表发放成功: 全部 %ld 种仓库材料/工具各 +1000", (long)n]];
            } else {
                [self showToast:@"请先进入主城镇地图后再点击全材料真表发放"];
            }
        });
    }, ^{
        [self showToast:@"请先进入主城镇界面后再点击全材料真表发放"];
    });
}

- (void)onKitRich {
    CMEnqueueOnGameThread(^{
        int64_t c = CMNativeApplyCoinsOnGameThread(50000000LL, NO);
        int64_t k = CMNativeApplyCashOnGameThread(50000000LL, NO);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshStatus];
            [self showToast:[NSString stringWithFormat:@"富豪包OK: 金币=%lld 绿钞=%lld (平账OK)", c, k]];
        });
    }, ^{
        CMSetInt("money", CMGetInt("money") + 50000000LL);
        int64_t k = CMGetInt("moneyCash") + 50000000LL;
        CMSetInt("moneyCash", k);
        CMRebalanceCashLedger(k);
        [self refreshStatus];
        [self showToast:@"富豪包: +5000万 Coins, +5000万 Cash (平账OK)"];
    });
}

- (void)onKitBarnUp {
    [self runMaterialKit:@[@"nailMat", @"hammerMat", @"paintRedMat"]
                   delta:1000
                   toast:@"仓库升级三件套各 +1000 (nailMat/hammerMat/paintRedMat)"];
}

- (void)onKitCommunity {
    [self runMaterialKit:@[@"Brick", @"Glass", @"Plita"]
                   delta:1000
                   toast:@"社区建材三件套各 +1000 (Brick/Glass/Plita)"];
}

- (void)onKitMine {
    [self runMaterialKit:@[@"pick", @"axe", @"TNT", @"Dynamite", @"pickaxeMine"]
                   delta:1000
                   toast:@"矿山工具包各 +1000 (pick/axe/TNT/Dynamite)"];
}

- (void)onKitExpand {
    [self runMaterialKit:@[@"m1", @"m2", @"m3", @"drill", @"powersaw", @"jackhammer"]
                   delta:1000
                   toast:@"扩地(m1/m2/m3·同步影子)与工具交换钻头/电锯/电钻各 +1000"];
}

- (void)onKitM3Boosts {
    CMEnqueueOnGameThread(^{
        NSArray<NSString *> *keys = @[
            @"m3_boosts_HammerBonus", @"m3_boosts_Glove", @"m3_boosts_HammerCross",
            @"m3_boosts_MalletBooster", @"m3_boosts_HorizontalLineBooster",
            @"m3_boosts_VerticalLineBooster", @"m3_boosts_ReshuffleBooster",
            @"m3_boosts_FishMultiplier", @"m3_boosts_rocket", @"m3_boosts_bomb", @"m3_boosts_lightning"
        ];
        for (NSString *k in keys) {
            CMNativeApplyMaterialOnGameThread(k.UTF8String, 1000, NO);
        }
        CMNativeApplyGenericKeyOnGameThread("expeditionEnergy", 1000, NO);
        CMNativeApplyGenericKeyOnGameThread("match3LifeCounter", 100, NO);
        CMNotifyMaterialUIUpdate();
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:@"消消乐全套11种道具各 +1000 & 探险能量+1000 / 体力+100 OK"];
        });
    }, ^{
        [self showToast:@"请先进入主城镇界面后再发放消消乐道具"];
    });
}

- (void)onKitEnergyLife {
    CMEnqueueOnGameThread(^{
        int64_t e = CMNativeApplyGenericKeyOnGameThread("expeditionEnergy", 500, NO);
        int64_t l = CMNativeApplyGenericKeyOnGameThread("match3LifeCounter", 50, NO);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showToast:[NSString stringWithFormat:@"探险能量:%lld | 三消体力:%lld", e, l]];
        });
    }, ^{
        int64_t e = CMGetInt("expeditionEnergy") + 500;
        int64_t l = CMGetInt("match3LifeCounter") + 50;
        CMSetInt("expeditionEnergy", e);
        CMSetInt("match3LifeCounter", l);
        [self showToast:[NSString stringWithFormat:@"探险能量:%lld | 三消体力:%lld", e, l]];
    });
}

- (void)onKitBullions {
    [self runMaterialKit:@[
        @"BronzeBullionCounter", @"SilverBullionCounter",
        @"GoldBullionCounter", @"PlatinumBullionCounter"
    ] delta:1000 toast:@"铜/银/金/白金锭各 +1000 (影子校验已同步)"];
}

- (void)onKitEvents {
    CMEnqueueOnGameThread(^{
        CMNativeApplyGenericKeyOnGameThread("EventCash",  100000, NO);
        CMNativeApplyGenericKeyOnGameThread("RegataCash", 100000, NO);
        CMNativeApplyGenericKeyOnGameThread("SPCash",     100000, NO);
        CMNativeApplyGenericKeyOnGameThread("expeditionEnergy", 500, NO);
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshStatus];
            [self showToast:@"活动/赛舟/通行证币各 +100K & 探险能量 +500 OK"];
        });
    }, ^{
        CMSetInt("EventCash",  CMGetInt("EventCash") + 100000);
        CMSetInt("RegataCash", CMGetInt("RegataCash") + 100000);
        CMSetInt("SPCash",     CMGetInt("SPCash") + 100000);
        [self showToast:@"活动/赛舟/通行证币各 +100K OK"];
    });
}

@end

static void CMRequestOverlayFromGameThread(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[CMOverlayController shared] installOverlay];
    });
}

__attribute__((constructor))
static void CoreMetricsInit(void) {
    @autoreleasepool {
        @try {
            // 1. Register Game-Thread Tick callback pointer BEFORE main()
            CMInstallGameThreadHookPtr();

            // 2. Commit any pending New-Game / Slot-Switch / Clone transaction BEFORE main()
            //    and install per-slot IDFV, IDFA & GameCenter isolation hooks.
            [[CMProfileManager shared] bootstrapAndCommitPendingOnLaunch];

            // 3. Restore toggle flags from isolated mod_prefs.plist
            [[CMOverlayController shared] restoreSavedFlags];

            // 4. Zero in-memory cheater flags immediately on boot
            volatile uint8_t *cf = (volatile uint8_t *)(MainImageSlide() + kVA_CheaterFlags);
            cf[0] = 0; cf[1] = 0; cf[2] = 0;
        } @catch (NSException *e) {
            (void)e;
        }

        // 5. Register all UIApplication / UIScene / UIWindow lifecycle notifications
        [[CMOverlayController shared] installLifecycleObservers];
    }

    // 6. Multi-wave startup triggers (plus 2s watchdog + first game-frame tick backup)
    const double delays[3] = {1.0, 2.5, 5.0};
    for (int i = 0; i < 3; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delays[i] * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [[CMOverlayController shared] installOverlay];
        });
    }
}
