#!/usr/bin/env python3
r"""
Township (梦想城镇) v41.0.0 IPA Patcher & Stealth Dylib Injector (v6.0 Ultimate Black-Tech Edition).

v5.0 Complete Architecture:
  1) Permanent Sideload Compatibility, Ultra Anti-Ban Shield & BundleID Spoof (31 verified ARM64 sites):
     - 9 Resign / Piracy / Jailbreak / AntiDebug / CryptId / Keychain fixes
     - 21 Anti-Cheat / Anti-Ban / CWv2 Ledger Audit / Network Cutoff / Social Unlock patches
     - 1 Backend 'Package' BundleID spoof @ 0x101D9D784 -> "com.playrix.township-ios"
  2) Live-Toggleable Feature Trampolines (23 hooks in __TEXT cave 0x106D44100, controlled by
     16-byte flag table in __DATA BSS 0x107D36000..0x107D3600F):
     - Flag #0 : SpendCash (Flag #9 ON -> 0-spend; OFF -> add)
     - Flag #1 : SpendCoins (Flag #9 ON -> 0-spend; OFF -> add)
     - Flag #2 : EventCash / RegataCash / SPCash (Flag #9 ON -> 0-spend; OFF -> add)
     - Flag #3 : BarnProducts (addProductImpl: never decrease on spend)
     - Flag #4 : BarnMaterials (addMaterialImpl: never decrease on spend)
     - Flag #5 : AntiCheatReport (0x10326BCE0: mute telemetry report)
     - Flag #6 : UnlimitedBarnCapacity (Barn::GetCapacity 0x102809298 -> 9,999,999)
     - Flag #7 : InfiniteMiniGameLives (LivesManager::SpendLife 0x1018EC0C8: sub -> mov)
     - Flag #8 : 10x Coins & Cash Gain (AddCoins 0x10341D3F0 & AddCash 0x10341F78C)
     - Flag #9 : Safe Zero-Spend Mode (governs Flags #0/#1/#2: 0-spend vs reverse-add)
     - Flag #10: Free Shop / Bypass Balance Check (DataMap::GetInt 0x1020B22A4: non-persistent
                 virtual balance floor for "money"/"moneyCash" outside GameInfo/dylib)
     - Flag #11: Match-3 Infinite Moves (MovesCounter 0x104678EEC & 0x104678F64: clamp negative delta)
     - Flag #12: Match-3 Free Unlimited Boosters (all 6 Booster::isFree +0x41 read sites)
     - Flag #13: Expedition Infinite Energy (TsExpeditionEnergyComponent::SpendEnergy 0x100776A18 -> 1)
     - Flag #14: Custom Exp Multiplier 1x/2x/5x/10x (GameInfo::AddExperience 0x10340DBC0)
     - Flag #15: Unlimited Town Population Cap (GameInfo::GetMaxPopulation 0x10341A21C -> 999,999)
  3) Stealth Dylib Packaging:
     - Strips legacy TownshipMod.dylib & injects disguised libCoreMetrics.dylib BEFORE
       LC_CODE_SIGNATURE with Unix mode 0755.
"""
import argparse
import os
import struct
import zipfile

BASE_VA = 0x100000000
CODE_CAVE_VA = 0x106D44100   # Verified 16KB zero padding inside __TEXT (r-x)
FLAG_TABLE_VA = 0x107D36000  # Verified 11KB zero BSS tail inside __DATA (rw-)

LC_LOAD_DYLIB = 0x0000000C
LC_SEGMENT_64 = 0x00000019
LC_CODE_SIGNATURE = 0x0000001D

LEGACY_DYLIB_NAMES = {"TownshipMod.dylib", "libCoreMetrics.dylib"}

# Original Township 41.0.0 instructions at all known patch sites (clean idempotent re-patching)
ORIG_INSNS = {
    0x3420C30: [0x4B140008],
    0x341E58C: [0x1B1A8368],
    0x3422CB4: [0x4B140009],
    0x3423038: [0xCB080122],
    0x342361C: [0xCB080122],
    0x341C704: [0x2B0002F8, 0x54000625, 0x39C05E68, 0xF9400269],
    0x341B9B8: [0x2B000338, 0x54000645, 0xB9000FFC, 0x39C05EA8],
    0x3275FD0: [0xA9BD57F6],
    0x326BCE0: [0xD102C3FF],
    0x2809298: [0x37000940],
    0x18EC0C8: [0xCB080122],
    0x341D3F0: [0x8B20C102],
    0x341F78C: [0x8B20C102],
    # v5.0 new hook sites
    0x20B22A4: [0xA9437BFD],
    0x4678EEC: [0x1E212801],
    0x4678F64: [0x1E212801],
    0x48B53BC: [0x39410508],
    0x48CC0A0: [0x39410408],
    0x48CE17C: [0x39410418],
    0x48CFD04: [0x39410676],
    0x48D4B34: [0x39410416],
    0x48D5008: [0x39410508],
    0x0776A18: [0xD10203FF],
    0x340DBC0: [0x8B35C015],
    0x341A21C: [0xA9BF7BFD],
    0x1D9D784: [0x945CFECE],
    # v5.3 Game-Thread Tick & Spend HUD live-sync sites
    0x1336068: [0x97CC7FD4],
    0x1336074: [0x946D4F3A],
    0x341E5B0: [0x1B1AFF69],
    0x341E5DC: [0x1B0AFD29],
    0x3420C54: [0x4B1403F7],
    # v6.0/v6.1 Black-Tech Perks, SeasonPass, Train/Ship Speed, Skins & Profile Unlocks
    0x2881308: [0xA9BC5FF8],
    0x2881654: [0xD101C3FF],
    0x2881850: [0x6DBC23E9],
    0x28818F0: [0xD10183FF],
    0x1C0D0A8: [0xD101C3FF],
    0x1EAA4E8: [0xF9402C08],
    0x20BA388: [0xD10103FF],
    # Legacy v6.0 Profile config sites (restored cleanly if present)
    0x1A991E0: [0xD10183FF],
    0x1A993C0: [0xD10183FF],
    0x1A994B0: [0xD10183FF],
    # v6.1 Real PlayerProfile unlock loops (Frames/Avatars/Signs/Badges/Styles) & instance capture
    0x1A962C4: [0xA9BE4FF4],
    0x1A963B4: [0x3940A2A8],
    0x1A96494: [0x394142A8],
    0x1A96580: [0x394142A8],
    0x1A96674: [0x394382A8],
    0x1A96760: [0x394142A8],
    0x209EB98: [0xBD002000],
    # Resign compat sites
    0x34D4D1C: [0xD10203FF, 0x6D0223E9],
    0x34D4CF0: [0xA9BE4FF4, 0xA9017BFD],
    0x326B694: [0x90025008, 0x39552100],
    0x3894C44: [0xD10143FF, 0xA90257F6],
    0x34F2C68: [0xA9BB67FA, 0xA9015FF8],
    0x5C27B8C: [0x1A9F07E8],
    0x5D76490: [0x1A9F07E0],
    0x38A44D0: [0xD10143FF, 0xA9034FF4, 0xA9047BFD],
    0x38A440C: [0xD10143FF, 0xA9034FF4, 0xA9047BFD],
    # v4.1 Anti-Ban sites
    0x3269E2C: [0xD0025008, 0x911CE108],
    0x3269078: [0xA9BF7BFD, 0x910003FD],
    0x32696C0: [0xA9BF7BFD, 0x910003FD],
    0x326970C: [0xD0025008, 0x39552900],
    0x0385C98: [0xA9BE4FF4, 0xA9017BFD],
    0x0385CDC: [0xA9BE4FF4, 0xA9017BFD],
    0x326C30C: [0xD101C3FF],
    0x326E1B4: [0xD10583FF],
    0x5711314: [0xD10503FF],
    0x57116BC: [0xD10703FF],
    0x5711980: [0xA9BA6FFC],
    # v4.2 Ultra Anti-Ban sites
    0x326AE00: [0xA9BD57F6, 0xA9014FF4, 0xA9027BFD, 0x910083FD, 0xB0025008],
    0x32690E0: [0xD105C3FF],
    0x32697A8: [0xD10203FF, 0xA90557F6],
    0x326C214: [0xD10103FF],
    0x326CECC: [0xD101C3FF],
    0x326D184: [0xD10583FF],
    0x326D44C: [0xA9BC5FF8],
    0x326A5E8: [0xA9BF7BFD, 0x910003FD],
    0x326A620: [0xA9BF7BFD, 0x910003FD],
    0x3269FDC: [0xA9BF7BFD, 0x910003FD],
}

# Always-on sideload compatibility + Ultra Anti-Ban Shield (30 static sites; BundleID spoof #31 uses cave)
RESIGN_COMPAT_PATCHES = [
    # 1) Resign / Piracy / Jailbreak / AntiDebug / CryptId / Keychain (9 sites)
    ("IsPiratedCheck -> return 0",        0x34D4D1C, [0xD10203FF, 0x6D0223E9], [0x52800000, 0xD65F03C0]),
    ("IsJailbrokenOrPirated -> return 0", 0x34D4CF0, [0xA9BE4FF4, 0xA9017BFD], [0x52800000, 0xD65F03C0]),
    ("HSSuspectJB -> return 0",           0x326B694, [0x90025008, 0x39552100], [0x52800000, 0xD65F03C0]),
    ("IsAppStoreBuild -> return 1",       0x3894C44, [0xD10143FF, 0xA90257F6], [0x52800020, 0xD65F03C0]),
    ("IsDebuggerOrDylib -> return 0",     0x34F2C68, [0xA9BB67FA, 0xA9015FF8], [0x52800000, 0xD65F03C0]),
    ("CryptIdCheck1 -> w8=1",             0x5C27B8C, [0x1A9F07E8],             [0x52800028]),
    ("CryptIdCheck2 -> w0=1",             0x5D76490, [0x1A9F07E0],             [0x52800020]),
    ("GetSharedKeychainGroupID -> ''",    0x38A44D0, [0xD10143FF, 0xA9034FF4, 0xA9047BFD], [0xA9007D1F, 0xF900091F, 0xD65F03C0]),
    ("GetLocalKeychainGroupID  -> ''",    0x38A440C, [0xD10143FF, 0xA9034FF4, 0xA9047BFD], [0xA9007D1F, 0xF900091F, 0xD65F03C0]),
    # 2) Core Anti-Ban & Network Report Cutoffs (11 sites)
    ("IsAntiCheatEnabled -> return 0",    0x3269E2C, [0xD0025008, 0x911CE108], [0x52800000, 0xD65F03C0]),
    ("IsCheater -> return 0",             0x3269078, [0xA9BF7BFD, 0x910003FD], [0x52800000, 0xD65F03C0]),
    ("IsHardCheater -> return 0",         0x32696C0, [0xA9BF7BFD, 0x910003FD], [0x52800000, 0xD65F03C0]),
    ("IsLocalCheaterFlag -> return 0",    0x326970C, [0xD0025008, 0x39552900], [0x52800000, 0xD65F03C0]),
    ("IsServerCheaterType2 -> return 0",  0x0385C98, [0xA9BE4FF4, 0xA9017BFD], [0x52800000, 0xD65F03C0]),
    ("IsServerCheaterType1 -> return 0",  0x0385CDC, [0xA9BE4FF4, 0xA9017BFD], [0x52800000, 0xD65F03C0]),
    ("VerifyCashGHash -> ret",            0x326C30C, [0xD101C3FF],             [0xD65F03C0]),
    ("AntiCheatLogService::Log -> ret",   0x326E1B4, [0xD10583FF],             [0xD65F03C0]),
    ("ClientAntiCheat::Send0 -> ret",     0x5711314, [0xD10503FF],             [0xD65F03C0]),
    ("ClientAntiCheat::Send1 -> ret",     0x57116BC, [0xD10703FF],             [0xD65F03C0]),
    ("ClientAntiCheat::Send2 -> ret",     0x5711980, [0xA9BA6FFC],             [0xD65F03C0]),
    # 3) Ultra Anti-Ban: Local State Machine, CWv2 Ledger Audit & Social Unlocks (10 sites)
    (
        "UpdateLocalCheaterFlags -> zero 0x548..54a & ret",
        0x326AE00,
        [0xA9BD57F6, 0xA9014FF4, 0xA9027BFD, 0x910083FD, 0xB0025008],
        [0xB0025008, 0x3915211F, 0x3915251F, 0x3915291F, 0xD65F03C0],
    ),
    ("OnCheaterDetected -> ret",          0x32690E0, [0xD105C3FF],             [0xD65F03C0]),
    ("CheckCashAudit -> return 0",        0x32697A8, [0xD10203FF, 0xA90557F6], [0x52800000, 0xD65F03C0]),
    ("ReportBanCheater -> ret",           0x326C214, [0xD10103FF],             [0xD65F03C0]),
    ("CWv2CashAudit -> ret",              0x326CECC, [0xD101C3FF],             [0xD65F03C0]),
    ("SendCWv2CashEvent -> ret",          0x326D184, [0xD10583FF],             [0xD65F03C0]),
    ("SendCWv2Audit2 -> ret",             0x326D44C, [0xA9BC5FF8],             [0xD65F03C0]),
    ("CheckFriendsAvail -> return 1",     0x326A5E8, [0xA9BF7BFD, 0x910003FD], [0x52800020, 0xD65F03C0]),
    ("CheckClansAvail -> return 1",       0x326A620, [0xA9BF7BFD, 0x910003FD], [0x52800020, 0xD65F03C0]),
    ("IsPlayerVisitBlocked -> return 0",  0x3269FDC, [0xA9BF7BFD, 0x910003FD], [0x52800000, 0xD65F03C0]),
]

CURRENCY_PATCHES = [
    ("SpendCash  (moneyCash: sub -> add)",   0x3420C30, [0x4B140008], [0x0B140008]),
    ("SpendCoins (money:     msub -> madd)", 0x341E58C, [0x1B1A8368], [0x1B1A0368]),
    ("EventCash  (EventCash: sub -> add)",   0x3422CB4, [0x4B140009], [0x0B140009]),
    ("RegataCash (Regata:    sub -> add)",   0x3423038, [0xCB080122], [0x8B080122]),
    ("SPCash     (SPCash:    sub -> add)",   0x342361C, [0xCB080122], [0x8B080122]),
]

BARN_PATCHES = [
    (
        "BarnProducts (addProductImpl: no decrease on spend)",
        0x341C704,
        [0x2B0002F8, 0x54000625, 0x39C05E68, 0xF9400269],
        [0x710002FF, 0x1A97B3E8, 0x0B000118, 0x1400002F],
    ),
    (
        "BarnMaterials (addMaterialImpl: no decrease on spend)",
        0x341B9B8,
        [0x2B000338, 0x54000645, 0xB9000FFC, 0x39C05EA8],
        [0x7100033F, 0x1A99B3E8, 0x0B000118, 0x14000030],
    ),
]

ANTICHEAT_PATCHES = RESIGN_COMPAT_PATCHES + [
    ("AntiCheatReport (ret)", 0x326BCE0, [0xD102C3FF], [0xD65F03C0]),
]


# ================= ARM64 Encoders =================

def enc_adrp(pc: int, target_page: int, rd: int = 16) -> int:
    delta = (target_page - (pc & ~0xFFF)) >> 12
    immlo = delta & 3
    immhi = (delta >> 2) & 0x7FFFF
    return 0x90000000 | (immlo << 29) | (immhi << 5) | rd


def enc_adr(pc: int, target_va: int, rd: int) -> int:
    delta = target_va - pc
    immlo = delta & 3
    immhi = (delta >> 2) & 0x7FFFF
    return 0x10000000 | (immlo << 29) | (immhi << 5) | rd


def enc_ldrb_uimm(rt: int, rn: int, imm12: int) -> int:
    return 0x39400000 | ((imm12 & 0xFFF) << 10) | (rn << 5) | rt


def enc_cmp_w_imm(rn: int, imm12: int) -> int:
    return 0x7100001F | ((imm12 & 0xFFF) << 10) | (rn << 5)


def enc_cbz(rt: int, insn_off: int, nz: bool = False, is64: bool = False) -> int:
    imm19 = insn_off & 0x7FFFF
    base = (0xB5000000 if nz else 0xB4000000) if is64 else (0x35000000 if nz else 0x34000000)
    return base | (imm19 << 5) | rt


def enc_tbz(rt: int, bit: int, insn_off: int, nz: bool = False) -> int:
    b5 = (bit >> 5) & 1
    b40 = bit & 0x1F
    imm14 = insn_off & 0x3FFF
    base = 0x37000000 if nz else 0x36000000
    return base | (b5 << 31) | (b40 << 19) | (imm14 << 5) | rt


def enc_bcond(cond: int, insn_off: int) -> int:
    imm19 = insn_off & 0x7FFFF
    return 0x54000000 | (imm19 << 5) | (cond & 0xF)


def enc_b(pc: int, dst: int) -> int:
    imm26 = ((dst - pc) >> 2) & 0x03FFFFFF
    return 0x14000000 | imm26


def enc_bl(pc: int, dst: int) -> int:
    imm26 = ((dst - pc) >> 2) & 0x03FFFFFF
    return 0x94000000 | imm26


# ARM64 condition codes
COND_EQ = 0x0
COND_NE = 0x1
COND_HS = 0x2
COND_LO = 0x3
COND_GE = 0xA
COND_LT = 0xB


def restore_previous_patches(macho: bytearray) -> None:
    """Restore any prior patch sites and zero the code cave cleanly."""
    restored = 0
    for off, words in ORIG_INSNS.items():
        cur = list(struct.unpack_from(f"<{len(words)}I", macho, off))
        if cur != words:
            struct.pack_into(f"<{len(words)}I", macho, off, *words)
            restored += 1
    cave_foff = CODE_CAVE_VA - BASE_VA
    if any(b != 0 for b in macho[cave_foff : cave_foff + 8192]):
        macho[cave_foff : cave_foff + 8192] = b"\x00" * 8192
        restored += 1
    if restored:
        print(f"[CLEAN] Restored {restored} prior patch region(s) to original Township 41.0.0 state")


def apply_static_patch_list(macho: bytearray, patches: list) -> None:
    for name, off, orig_list, new_list in patches:
        n = len(orig_list)
        cur = list(struct.unpack_from(f"<{n}I", macho, off))
        if cur == new_list:
            print(f"[SKIP]  {name} already patched @ {hex(off)}")
            continue
        if cur != orig_list:
            raise RuntimeError(
                f"Opcode mismatch @ {hex(off)} ({name}): "
                f"expected {[hex(x) for x in orig_list]}, got {[hex(x) for x in cur]}"
            )
        struct.pack_into(f"<{n}I", macho, off, *new_list)
        print(f"[SHIELD] {name} @ {hex(BASE_VA + off)} ({n * 4} bytes)")


def apply_toggleable_trampolines(macho: bytearray) -> None:
    """
    1) Apply 30 permanent static Ultra Anti-Ban & resign compatibility patches.
    2) Install 1 permanent backend BundleID spoof helper in cave (@ 0x101D9D784).
    3) Install 23 live-toggleable ARM64 trampolines in __TEXT cave (0x106D44100),
       gated by 16-byte flag table in __DATA (0x107D36000..0x107D3600F).
    """
    apply_static_patch_list(macho, RESIGN_COMPAT_PATCHES)

    cave_foff = CODE_CAVE_VA - BASE_VA
    if any(b != 0 for b in macho[cave_foff : cave_foff + 8192]):
        raise RuntimeError(f"Code cave at {hex(CODE_CAVE_VA)} is not zero-filled!")

    cursor_va = CODE_CAVE_VA

    def emit(words: list[int]) -> int:
        nonlocal cursor_va
        start_va = cursor_va
        foff = start_va - BASE_VA
        struct.pack_into(f"<{len(words)}I", macho, foff, *words)
        cursor_va += len(words) * 4
        return start_va

    def emit_bytes(raw: bytes) -> int:
        nonlocal cursor_va
        aligned = raw + b"\x00" * ((4 - (len(raw) % 4)) % 4)
        start_va = cursor_va
        foff = start_va - BASE_VA
        macho[foff : foff + len(aligned)] = aligned
        cursor_va += len(aligned)
        return start_va

    def hook_dual_mode_spend(
        name: str, hook_foff: int, flag_idx: int, orig_u32: int, zero_spend_u32: int, add_u32: int
    ) -> None:
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),
            enc_ldrb_uimm(17, 16, flag_idx),
            enc_cbz(17, 3, nz=True),
            orig_u32,
            enc_b(pc + 16, ret_va),
            enc_ldrb_uimm(17, 16, 9),               # Flag #9: Safe Zero-Spend Mode
            enc_cbz(17, 3, nz=True),
            add_u32,
            enc_b(pc + 32, ret_va),
            zero_spend_u32,
            enc_b(pc + 40, ret_va),
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)} (dual)")

    def hook_single_insn(name: str, hook_foff: int, flag_idx: int, orig_u32: int, on_u32: int) -> None:
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),
            enc_ldrb_uimm(16, 16, flag_idx),
            enc_cbz(16, 3, nz=True),
            orig_u32,
            enc_b(pc + 16, ret_va),
            on_u32,
            enc_b(pc + 24, ret_va),
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

    def hook_barn_adds(name: str, hook_foff: int, flag_idx: int, orig_u32: int, cmp_u32: int, csel_x17_u32: int) -> None:
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),
            enc_ldrb_uimm(16, 16, flag_idx),
            enc_cbz(16, 5, nz=False),
            cmp_u32,
            csel_x17_u32,
            0x2B000238,                    # adds w24, w17, w0
            enc_b(pc + 24, ret_va),
            orig_u32,
            enc_b(pc + 32, ret_va),
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

    def hook_mute_void(name: str, hook_foff: int, flag_idx: int, orig_u32: int) -> None:
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),
            enc_ldrb_uimm(16, 16, flag_idx),
            enc_cbz(16, 2, nz=False),
            0xD65F03C0,                    # ret
            orig_u32,
            enc_b(pc + 20, ret_va),
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

    def hook_ret_const32(name: str, hook_foff: int, flag_idx: int, orig_u32: int, ret_val: int) -> None:
        """When flag != 0, immediately return ret_val in w0; else run orig_u32 and resume."""
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        lo = ret_val & 0xFFFF
        hi = (ret_val >> 16) & 0xFFFF
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),
            enc_ldrb_uimm(16, 16, flag_idx),
            enc_cbz(16, 4 if hi else 3, nz=False),
            0x52800000 | (lo << 5),        # movz w0, #lo
        ]
        if hi:
            tramp.append(0x72A00000 | (hi << 5))  # movk w0, #hi, lsl #16
        tramp.append(0xD65F03C0)           # ret
        tramp.append(orig_u32)
        tramp.append(enc_b(pc + len(tramp) * 4, ret_va))
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)} (ret {ret_val})")

    def hook_unlim_barn(name: str, hook_foff: int, flag_idx: int, orig_u32: int, unlim_dst_va: int) -> None:
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),
            enc_ldrb_uimm(16, 16, flag_idx),
            enc_cbz(16, 3, nz=True),
            enc_tbz(0, 0, 2, nz=True),
            enc_b(pc + 16, ret_va),
            enc_b(pc + 20, unlim_dst_va),
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

    def hook_gain_10x(name: str, hook_foff: int, flag_idx: int, orig_u32: int) -> None:
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),
            enc_ldrb_uimm(16, 16, flag_idx),
            enc_cbz(16, 3, nz=True),
            orig_u32,
            enc_b(pc + 16, ret_va),
            0x8B080911,                    # add x17, x8, x8, lsl #2
            0x8B110231,                    # add x17, x17, x17
            0x8B20C222,                    # add x2, x17, w0, sxtw
            enc_b(pc + 32, ret_va),
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

    def hook_moves_no_dec(name: str, hook_foff: int, flag_idx: int, orig_u32: int) -> None:
        """
        At Collapse::MovesCounter::AddMoves(Direct):
          orig: fadd s1, s0, s1 (0x1E212801), where s0=delta, s1=currentMoves
        When flag != 0 and s0 < 0.0 -> skip fadd (keep s1 unchanged).
        Positive deltas (adding moves) still execute normally.
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),        # +0
            enc_ldrb_uimm(16, 16, flag_idx),        # +4
            enc_cbz(16, 3, nz=False),               # +8  if flag == 0 -> +20 (orig)
            0x1E202008,                             # +12 fcmp s0, #0.0
            enc_bcond(COND_LT, 3),                  # +16 if s0 < 0.0 -> +28 (skip fadd!)
            orig_u32,                               # +20 fadd s1, s0, s1
            enc_b(pc + 24, ret_va),                 # +24
            enc_b(pc + 28, ret_va),                 # +28 (s1 unchanged!)
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

    def hook_exp_multiplier(name: str, hook_foff: int, flag_idx: int, orig_u32: int) -> None:
        """
        At GameInfo::AddExperience (0x10340DBC0):
          orig: add x21, x0, w21, sxtw (0x8B35C015), where x0=curExp, w21=delta
        Reads multiplier M = flag[flag_idx]:
          if M <= 1 -> orig_u32
          else      -> mul w17, w21, w16; add x21, x0, w17, sxtw
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),        # +0
            enc_ldrb_uimm(16, 16, flag_idx),        # +4  w16 = M
            enc_cmp_w_imm(16, 1),                   # +8  cmp w16, #1
            enc_bcond(COND_HS, 1),                  # (unused placeholder replaced below)
        ]
        # Cleanly build with exact offsets:
        # +0  adrp x16, FLAG_TABLE_VA
        # +4  ldrb w16, [x16, #flag_idx]
        # +8  cmp  w16, #2
        # +12 b.lt +2 (to +20 orig)
        # +16 b    +3 (to +28 mult)
        # +20 orig_u32 (add x21, x0, w21, sxtw)
        # +24 b ret_va
        # +28 mul  w17, w21, w16      (0x1B107EB1)
        # +32 add  x21, x0, w17, sxtw (0x8B31C015)
        # +36 b ret_va
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),
            enc_ldrb_uimm(16, 16, flag_idx),
            enc_cmp_w_imm(16, 2),
            enc_bcond(COND_LT, 2),
            enc_b(pc + 16, pc + 28),
            orig_u32,
            enc_b(pc + 24, ret_va),
            0x1B107EB1,                             # mul w17, w21, w16
            0x8B31C015,                             # add x21, x0, w17, sxtw
            enc_b(pc + 36, ret_va),
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

    def hook_free_shop_getint(name: str, hook_foff: int, flag_idx: int, orig_u32: int) -> None:
        """
        At DataMap::GetInt epilogue (0x1020B22A4):
          orig: ldp x29, x30, [sp, #0x30] (0xA9437BFD)
          At entry: x0 = actual value, x20 = const char* key, [sp+0x38] = caller LR.
        When Flag #10 (Free Shop) == 1:
          - Bypass if caller LR is outside main binary __TEXT (0x100000000..0x106D44000) -> preserves real UI readout in dylib
          - Bypass if caller LR is inside GameInfo internal mutation range (0x103418000..0x103425000) -> prevents save pollution!
          - Byte-by-byte NUL-safe match for "money\\0" (floor 9,999,999) or "moneyCash\\0" (floor 999,999)
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")

        pc = cursor_va
        ret_va = hook_va + 4

        # Build with symbolic labels for zero offset errors
        insns: list[tuple] = []

        def emit_op(word: int) -> None:
            insns.append(("raw", word))

        def emit_br(kind: str, label: str, arg1=0, arg2=0) -> None:
            insns.append((kind, label, arg1, arg2))

        labels: dict[str, int] = {}

        def mark(label: str) -> None:
            labels[label] = len(insns)

        # 0) Check Flag #10
        emit_op(enc_adrp(pc + len(insns) * 4, FLAG_TABLE_VA, 16))
        emit_op(enc_ldrb_uimm(16, 16, flag_idx))
        emit_br("cbz", "done", 16, False)

        # 1) Null-check key pointer x20
        emit_br("cbz64", "done", 20, False)

        # 2) Check caller LR = [sp, #0x38] in x17
        emit_op(0xF9401FF1)                                         # ldr x17, [sp, #0x38]
        # Must be >= BASE_VA (slided) and < CODE_CAVE_VA (slided)
        emit_op(enc_adrp(pc + len(insns) * 4, BASE_VA, 16))
        emit_op(0xEB10023F)                                         # cmp x17, x16
        emit_br("bcond", "done", COND_LO)
        emit_op(enc_adrp(pc + len(insns) * 4, CODE_CAVE_VA, 16))
        emit_op(0xEB10023F)                                         # cmp x17, x16
        emit_br("bcond", "done", COND_HS)

        # Skip if LR is inside GameInfo internal range [0x103418000, 0x103425000)
        emit_op(enc_adrp(pc + len(insns) * 4, 0x103418000, 16))
        emit_op(0xEB10023F)                                         # cmp x17, x16
        emit_br("bcond", "check_key", COND_LO)
        emit_op(enc_adrp(pc + len(insns) * 4, 0x103425000, 16))
        emit_op(0xEB10023F)                                         # cmp x17, x16
        emit_br("bcond", "done", COND_LO)

        # 3) Byte-by-byte NUL-safe match: "money"
        mark("check_key")
        for idx_ch, ch in enumerate(b"money"):
            emit_op(enc_ldrb_uimm(16, 20, idx_ch))
            emit_op(enc_cmp_w_imm(16, ch))
            emit_br("bcond", "done", COND_NE)

        # Check byte[5]: '\0' -> "money"; 'C' -> check "ash\0"
        emit_op(enc_ldrb_uimm(16, 20, 5))
        emit_br("cbz", "is_coins", 16, False)
        emit_op(enc_cmp_w_imm(16, ord("C")))
        emit_br("bcond", "done", COND_NE)
        for idx_ch, ch in enumerate(b"ash\x00", start=6):
            emit_op(enc_ldrb_uimm(16, 20, idx_ch))
            emit_op(enc_cmp_w_imm(16, ch))
            emit_br("bcond", "done", COND_NE)

        # Match "moneyCash": floor at 999,999 (0x000F423F)
        emit_op(0x528847F0)                                         # movz w16, #0x423f
        emit_op(0x72A001F0)                                         # movk w16, #0xf, lsl #16
        emit_op(0xEB10001F)                                         # cmp x0, x16
        emit_op(0x9A90A000)                                         # csel x0, x0, x16, ge
        emit_br("b", "done")

        # Match "money": floor at 9,999,999 (0x0098967F)
        mark("is_coins")
        emit_op(0x5292CFF0)                                         # movz w16, #0x967f
        emit_op(0x72A01310)                                         # movk w16, #0x98, lsl #16
        emit_op(0xEB10001F)                                         # cmp x0, x16
        emit_op(0x9A90A000)                                         # csel x0, x0, x16, ge

        mark("done")
        emit_op(orig_u32)                                           # ldp x29, x30, [sp, #0x30]
        emit_op(enc_b(pc + len(insns) * 4, ret_va))

        # Assemble symbolic list into u32 words
        words: list[int] = []
        for idx_i, item in enumerate(insns):
            kind = item[0]
            if kind == "raw":
                words.append(item[1])
            elif kind == "cbz":
                _, lbl, rt, nz = item
                words.append(enc_cbz(rt, labels[lbl] - idx_i, nz=nz, is64=False))
            elif kind == "cbz64":
                _, lbl, rt, nz = item
                words.append(enc_cbz(rt, labels[lbl] - idx_i, nz=nz, is64=True))
            elif kind == "bcond":
                _, lbl, cond, _ = item
                words.append(enc_bcond(cond, labels[lbl] - idx_i))
            elif kind == "b":
                _, lbl, _, _ = item
                words.append(enc_b(pc + idx_i * 4, pc + labels[lbl] * 4))
            else:
                raise RuntimeError(f"Unknown op kind {kind}")

        tramp_va = emit(words)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx:2d}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)} ({len(words)*4}B)")

    def install_backend_bundleid_spoof(hook_foff: int, orig_u32: int) -> None:
        """
        At 0x101D9D784: orig is `bl 0x1034DD2BC` (GetBundleIdentifier -> std::string in [x8]).
        Replace with `bl SpoofPackageBundleID` in cave, which builds an owned std::string
        holding "com.playrix.township-ios" via game's native helper 0x10003B748.
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} (BundleIDSpoof): expected {hex(orig_u32)}, got {hex(cur)}")

        pc = cursor_va
        lit_va = pc + 12 * 4  # 12 instructions before literal string
        tramp = [
            0xA9BF7BFD,                         # +0  stp x29, x30, [sp, #-0x10]!
            0x910003FD,                         # +4  mov x29, sp
            0xAA0803E0,                         # +8  mov x0, x8
            0x52800301,                         # +12 mov w1, #24
            enc_bl(pc + 16, 0x10003B748),       # +16 bl  std::string::__init_alloc(x0, 24)
            enc_adr(pc + 20, lit_va, 1),        # +20 adr x1, literal_str
            0x3DC00020,                         # +24 ldr q0, [x1]
            0x3D800000,                         # +28 str q0, [x0]
            0xF9400822,                         # +32 ldr x2, [x1, #16]
            0xF9000802,                         # +36 str x2, [x0, #16]
            0x3900601F,                         # +40 strb wzr, [x0, #24]
            0xA8C17BFD,                         # +44 ldp x29, x30, [sp], #0x10
            0xD65F03C0,                         # +48 ret
        ]
        # Fix lit_va because tramp has 13 instructions!
        lit_va = pc + len(tramp) * 4
        tramp[5] = enc_adr(pc + 20, lit_va, 1)
        tramp_va = emit(tramp)
        emit_bytes(b"com.playrix.township-ios\x00")
        struct.pack_into("<I", macho, hook_foff, enc_bl(hook_va, tramp_va))
        print(f"[SHIELD]    BackendPackageBundleIDSpoof  @ {hex(hook_va)} -> cave {hex(tramp_va)} ('com.playrix.township-ios')")

    def hook_game_thread_tick(name: str, hook_foff: int, orig_u32: int, orig_target_va: int) -> None:
        """
        Hook unconditional engine frame-loop call (0x101336074: bl 0x102e89d5c).
        Runs every frame across Town, Match-3, Expedition, and Menus (never skipped by cbz).
        Fast path (99.99% frames): checks byte [FLAG_TABLE_VA + 0x18] == 0 -> immediately returns.
        Slow path: preserves q8/q9 (frame dt in v8), loads callback ptr from [FLAG_TABLE_VA + 0x10],
                   and executes CMGameThreadTick() natively on the real game engine thread.
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_bl(pc, orig_target_va),             # +0  bl  GameField::Update
            enc_adrp(pc + 4, FLAG_TABLE_VA, 16),    # +4  adrp x16, FLAG_TABLE_VA
            enc_ldrb_uimm(17, 16, 0x18),            # +8  ldrb w17, [x16, #0x18] (pending flag)
            enc_cbz(17, 7, nz=False),               # +12 cbz w17, +40 (fast return)
            0xF9400A10,                             # +16 ldr x16, [x16, #0x10] (fn ptr)
            enc_cbz(16, 5, nz=False, is64=True),    # +20 cbz x16, +40 (null guard)
            0xADBF27E8,                             # +24 stp q8, q9, [sp, #-0x20]!
            0xD63F0200,                             # +28 blr x16
            0xACC127E8,                             # +32 ldp q8, q9, [sp], #0x20
            enc_b(pc + 36, ret_va),                 # +36 b ret_va
            enc_b(pc + 40, ret_va),                 # +40 b ret_va
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[ENGINE]    {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)} (cb @ +0x10, flag @ +0x18)")

    def hook_c_int_override(name: str, hook_foff: int, cb_slot_off: int, orig_u32: int) -> None:
        """
        Prologue bridge calling int32_t (*cb)(const void *x0) stored at [FLAG_TABLE_VA + cb_slot_off].
        If cb == NULL or returns < 0: restore x0/x30, execute orig_u32, resume at hook_va+4.
        If cb returns >= 0: return w0 directly to caller!
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        ldr_cb = 0xF9400210 | (((cb_slot_off >> 3) & 0xFFF) << 10)  # ldr x16, [x16, #cb_slot_off]
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),        # +0  adrp x16, FLAG_TABLE_VA
            ldr_cb,                                 # +4  ldr  x16, [x16, #cb_slot_off]
            enc_cbz(16, 7, nz=False, is64=True),    # +8  cbz  x16, +36 (orig_path)
            0xA9BF7BE0,                             # +12 stp  x0, x30, [sp, #-0x10]!
            0xD63F0200,                             # +16 blr  x16
            0xA8C17BF0,                             # +20 ldp  x16, x30, [sp], #0x10
            enc_tbz(0, 31, 2, nz=True),             # +24 tbnz w0, #31, +32 (restore_orig)
            0xD65F03C0,                             # +28 ret  (return w0!)
            0xAA1003E0,                             # +32 mov  x0, x16
            orig_u32,                               # +36 orig_u32
            enc_b(pc + 40, ret_va),                 # +40 b    hook_va + 4
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[BRIDGE]    {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)} (cb @ +{hex(cb_slot_off)})")

    def hook_c_double_override(name: str, hook_foff: int, cb_slot_off: int, orig_u32: int) -> None:
        """
        Prologue bridge calling double (*cb)(const void *x0, int32_t x1) stored at [FLAG_TABLE_VA + cb_slot_off].
        If cb == NULL or returns d0 < 0.0: restore x0/x1/x30, execute orig_u32, resume at hook_va+4.
        If cb returns d0 >= 0.0: return d0 directly to caller!
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        ldr_cb = 0xF9400210 | (((cb_slot_off >> 3) & 0xFFF) << 10)  # ldr x16, [x16, #cb_slot_off]
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),        # +0  adrp x16, FLAG_TABLE_VA
            ldr_cb,                                 # +4  ldr  x16, [x16, #cb_slot_off]
            enc_cbz(16, 9, nz=False, is64=True),    # +8  cbz  x16, +44 (orig_path)
            0xA9BE07E0,                             # +12 stp  x0, x1, [sp, #-0x20]!
            0xF9000BFE,                             # +16 str  x30, [sp, #0x10]
            0xD63F0200,                             # +20 blr  x16
            0xF9400BFE,                             # +24 ldr  x30, [sp, #0x10]
            0xA8C207E0,                             # +28 ldp  x0, x1, [sp], #0x20
            0x1E602008,                             # +32 fcmp d0, #0.0
            enc_bcond(COND_LT, 2),                  # +36 b.lt +44 (orig_path)
            0xD65F03C0,                             # +40 ret  (return d0!)
            orig_u32,                               # +44 orig_u32
            enc_b(pc + 48, ret_va),                 # +48 b    hook_va + 4
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[BRIDGE]    {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)} (cb @ +{hex(cb_slot_off)})")

    def hook_ship_speed99(name: str, hook_foff: int, flag_off: int, orig_u32: int) -> None:
        """
        At Ship::SetTimer (0x10209EB98: str s0, [x0, #0x20]; ret):
        When flag[flag_off] != 0 and s0 > 2.0f:
          s0 = max(1.0f, s0 * 0.01f)  -> 99% island ship travel speedup!
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),        # +0  adrp x16, FLAG_TABLE_VA
            enc_ldrb_uimm(16, 16, flag_off),        # +4  ldrb w16, [x16, #flag_off]
            enc_cbz(16, 9, nz=False),               # +8  cbz  w16, +44 (store)
            0x1E201010,                             # +12 fmov s16, #2.0
            0x1E302000,                             # +16 fcmp s0, s16
            enc_bcond(0xD, 6),                      # +20 b.le +44 (COND_LE=0xD)
            0x529AE151,                             # +24 movz w17, #0xd70a
            0x72A78471,                             # +28 movk w17, #0x3c23, lsl #16 (0.01f)
            0x1E270230,                             # +32 fmov s16, w17
            0x1E300800,                             # +36 fmul s0, s0, s16
            0x1E2E1010,                             # +40 fmov s16, #1.0
            0x1E306800,                             # +44 fmaxnm s0, s0, s16
            orig_u32,                               # +48 str  s0, [x0, #0x20]
            enc_b(pc + 52, ret_va),                 # +52 b    ret_va
        ]
        # Fix cbz/b.le target to +48 (index 12):
        tramp[2] = enc_cbz(16, 10, nz=False)        # +8  -> +48 (10 insns)
        tramp[5] = enc_bcond(0xD, 7)                # +20 -> +48 (7 insns)
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE +{hex(flag_off)}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

    def hook_ret_float_001(name: str, hook_foff: int, flag_off: int, orig_u32: int) -> None:
        """
        When flag[flag_off] != 0, immediately return 0.01f in s0 (99% speedup);
        else execute orig_u32 and resume at hook_va + 4.
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),        # +0  adrp x16, FLAG_TABLE_VA
            enc_ldrb_uimm(16, 16, flag_off),        # +4  ldrb w16, [x16, #flag_off]
            enc_cbz(16, 5, nz=False),               # +8  cbz  w16, +28 (orig)
            0x529AE150,                             # +12 movz w16, #0xd70a
            0x72A78470,                             # +16 movk w16, #0x3c23, lsl #16 (0.01f)
            0x1E270200,                             # +20 fmov s0, w16
            0xD65F03C0,                             # +24 ret
            orig_u32,                               # +28 orig_u32
            enc_b(pc + 32, ret_va),                 # +32 b ret_va
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE +{hex(flag_off)}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)} (ret 0.01f)")

    def hook_branch_if_flag(name: str, hook_foff: int, flag_off: int, orig_u32: int, dst_va: int) -> None:
        """
        When flag[flag_off] != 0, branch directly to dst_va (force unlock path);
        else execute orig_u32 and resume at hook_va + 4.
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),        # +0  adrp x16, FLAG_TABLE_VA
            enc_ldrb_uimm(16, 16, flag_off),        # +4  ldrb w16, [x16, #flag_off]
            enc_cbz(16, 2, nz=False),               # +8  cbz  w16, +16 (orig)
            enc_b(pc + 12, dst_va),                 # +12 b    dst_va (force unlock!)
            orig_u32,                               # +16 orig_u32
            enc_b(pc + 20, ret_va),                 # +20 b    ret_va
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE +{hex(flag_off)}] {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)} (jump {hex(dst_va)})")

    def hook_capture_x0_ptr(name: str, hook_foff: int, slot_off: int, orig_u32: int) -> None:
        """Store x0 into [FLAG_TABLE_VA + slot_off], then execute orig_u32 and resume."""
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        str_x0 = 0xF9000200 | (((slot_off >> 3) & 0xFFF) << 10)  # str x0, [x16, #slot_off]
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),        # +0  adrp x16, FLAG_TABLE_VA
            str_x0,                                 # +4  str  x0, [x16, #slot_off]
            orig_u32,                               # +8  orig_u32
            enc_b(pc + 12, ret_va),                 # +12 b    ret_va
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[ENGINE]    {name:28s} @ {hex(hook_va)} -> cave {hex(tramp_va)} (ptr @ +{hex(slot_off)})")

    # ===== Permanent #31: Backend Package BundleID Spoof =====
    install_backend_bundleid_spoof(0x1D9D784, 0x945CFECE)

    # ===== Live Toggle Trampolines (23 hooks across Flags #0..#15) =====
    # 0: Cash spend (Safe Zero-Spend: mov w8, w0 | Reverse-Add: add w8, w0, w20)
    hook_dual_mode_spend("SpendCash (moneyCash)",      0x3420C30, 0,  0x4B140008, 0x2A0003E8, 0x0B140008)
    # 1: Coins spend (Safe Zero-Spend: mov w8, w0 | Reverse-Add: madd w8, w27, w26, w0)
    hook_dual_mode_spend("SpendCoins (money)",         0x341E58C, 1,  0x1B1A8368, 0x2A0003E8, 0x1B1A0368)
    # 2: Event / Regata / SP spend
    hook_dual_mode_spend("EventCash",                  0x3422CB4, 2,  0x4B140009, 0x2A0003E9, 0x0B140009)
    hook_dual_mode_spend("RegataCash",                 0x3423038, 2,  0xCB080122, 0xAA0903E2, 0x8B080122)
    hook_dual_mode_spend("SPCash",                     0x342361C, 2,  0xCB080122, 0xAA0903E2, 0x8B080122)
    # 3: Barn products no decrease
    hook_barn_adds("BarnProducts",                     0x341C704, 3,  0x2B0002F8, 0x710002FF, 0x1A97B3F1)
    # 4: Barn materials no decrease
    hook_barn_adds("BarnMaterials",                    0x341B9B8, 4,  0x2B000338, 0x7100033F, 0x1A99B3F1)
    # 5: AntiCheat telemetry report mute
    hook_mute_void("AntiCheatReport",                  0x326BCE0, 5,  0xD102C3FF)
    # 6: Unlimited Barn Capacity (9,999,999)
    hook_unlim_barn("UnlimitedBarnCapacity",           0x2809298, 6,  0x37000940, 0x1028093C0)
    # 7: Infinite Mini-Game / Match-3 Lives
    hook_single_insn("InfiniteMiniGameLives",          0x18EC0C8, 7,  0xCB080122, 0xAA0903E2)
    # 8: 10x Coins & Cash Gain
    hook_gain_10x("AddCoins (10x Gain)",               0x341D3F0, 8,  0x8B20C102)
    hook_gain_10x("AddCash  (10x Gain)",               0x341F78C, 8,  0x8B20C102)
    # 10: Free Shop / Bypass Balance Check (non-persistent)
    hook_free_shop_getint("FreeShop (GetInt floor)",   0x20B22A4, 10, 0xA9437BFD)
    # 11: Match-3 Infinite Moves (safe on win bonus)
    hook_moves_no_dec("Match3MovesDirect (no dec)",    0x4678EEC, 11, 0x1E212801)
    hook_moves_no_dec("Match3Moves (no dec)",          0x4678F64, 11, 0x1E212801)
    # 12: Match-3 Free Unlimited Boosters (all 6 Booster::isFree +0x41 read sites)
    hook_single_insn("M3BoosterFree #1 (w8)",          0x48B53BC, 12, 0x39410508, 0x52800028)
    hook_single_insn("M3BoosterFree #2 (w8)",          0x48CC0A0, 12, 0x39410408, 0x52800028)
    hook_single_insn("M3BoosterFree #3 (w24)",         0x48CE17C, 12, 0x39410418, 0x52800038)
    hook_single_insn("M3BoosterFree #4 (w22)",         0x48CFD04, 12, 0x39410676, 0x52800036)
    hook_single_insn("M3BoosterFree #5 (w22)",         0x48D4B34, 12, 0x39410416, 0x52800036)
    hook_single_insn("M3BoosterFree #6 (w8)",          0x48D5008, 12, 0x39410508, 0x52800028)
    # 13: Expedition Infinite Energy (SpendEnergy -> return 1)
    hook_ret_const32("ExpeditionInfEnergy",            0x0776A18, 13, 0xD10203FF, 1)
    # 14: Custom Exp Multiplier (1x/2x/5x/10x)
    hook_exp_multiplier("AddExperience (1x..10x)",     0x340DBC0, 14, 0x8B35C015)
    # 15: Unlimited Town Population Cap (999,999)
    hook_ret_const32("UnlimitedPopulationCap",         0x341A21C, 15, 0xA9BF7BFD, 999999)

    # ===== v5.3: Game-Thread Native Command Pump & Spend HUD Live Sync =====
    hook_game_thread_tick("GameThreadTick (MainLoop)",  0x1336074, 0x946D4F3A, 0x102E89D5C)
    # Sync HUD EventBus delta on SpendCoins / SpendCash so top bar reflects 0-spend or +add live
    hook_dual_mode_spend("SpendCoins HUD delta #1",    0x341E5B0, 1,  0x1B1AFF69, 0x2A1F03E9, 0x1B1A7F69)
    hook_dual_mode_spend("SpendCoins HUD delta #2",    0x341E5DC, 1,  0x1B0AFD29, 0x2A1F03E9, 0x1B0A7D29)
    hook_dual_mode_spend("SpendCash  HUD delta",       0x3420C54, 0,  0x4B1403F7, 0x2A1F03F7, 0x2A1403F7)

    # ===== v6.0/v6.1: Black-Tech 99% Speedups, 1000% Heli Coins, SeasonPass, Skins & Real Profile Unlocks =====
    # C++ dynamic dispatch bridges for all SP_Boost* perks (harvest/farms/build/factory/train/air/heli/market)
    hook_c_int_override("SP::IsBoostActive",           0x2881308, 0x40, 0xA9BC5FF8)
    hook_c_int_override("SP::GetBoostLevel",           0x2881654, 0x48, 0xD101C3FF)
    hook_c_double_override("SP::GetBoostValue",        0x2881850, 0x50, 0x6DBC23E9)
    hook_c_double_override("SP::GetBoostValueMulti",   0x28818F0, 0x50, 0xD10183FF)
    # Train 99% travel speedup (Flag #19 @ +0x23 -> GetTrainTimeMult returns 0.01f regardless of season cfg)
    hook_ret_float_001("Train99Speedup (GetTimeMult)", 0x1C0D0A8, 0x23, 0xD101C3FF)
    # Island ship 99% travel speedup (Flag #20 @ +0x24)
    hook_ship_speed99("IslandShip99Speedup",           0x209EB98, 0x24, 0xBD002000)
    # Golden Pass live unlock (Flag #22 @ +0x26)
    hook_ret_const32("SeasonPassGoldenTicket",         0x1EAA4E8, 0x26, 0xF9402C08, 1)
    # All Skins live unlock (Flag #23 @ +0x27)
    hook_ret_const32("SkinManager::IsSkinOwned",       0x20BA388, 0x27, 0xD10103FF, 1)
    # Capture PlayerProfile* singleton @ RefreshAllUnlocks (0x101A962C4 -> slot +0x58)
    hook_capture_x0_ptr("Profile::CaptureSingleton",   0x1A962C4, 0x58, 0xA9BE4FF4)
    # Real All Profile Unlocks: Frames / Avatars / Signs / Badges / Colored Styles (Flag #24 @ +0x28)
    hook_branch_if_flag("Profile::UnlockAllFrames",    0x1A963B4, 0x28, 0x3940A2A8, 0x101A963CC)
    hook_branch_if_flag("Profile::UnlockAllAvatars",   0x1A96494, 0x28, 0x394142A8, 0x101A964AC)
    hook_branch_if_flag("Profile::UnlockAllSigns",     0x1A96580, 0x28, 0x394142A8, 0x101A96598)
    hook_branch_if_flag("Profile::UnlockAllBadges",    0x1A96674, 0x28, 0x394382A8, 0x101A9668C)
    hook_branch_if_flag("Profile::UnlockAllStyles",    0x1A96760, 0x28, 0x394142A8, 0x101A96778)

    print(f"[CAVE]  Total trampoline code: {cursor_va - CODE_CAVE_VA} bytes @ {hex(CODE_CAVE_VA)}")
    print(f"[FLAGS] Shared toggle table @ {hex(FLAG_TABLE_VA)} (v5: +0x00..0x0F, v6: +0x20..0x2F)")


def inject_lc_load_dylib(macho: bytearray, install_name: str) -> None:
    """
    Strip any legacy mod LC_LOAD_DYLIB entries and place install_name BEFORE LC_CODE_SIGNATURE.
    """
    magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags, reserved = struct.unpack_from(
        "<IIIIIIII", macho, 0
    )
    if magic != 0xFEEDFACF:
        raise RuntimeError(f"Expected 64-bit Mach-O (0xfeedfacf), got {hex(magic)}")

    off = 32
    min_sect_off = 0xFFFFFFFF
    cmds = []
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from("<II", macho, off)
        raw = bytes(macho[off : off + cmdsize])
        if cmd == LC_SEGMENT_64:
            nsects = struct.unpack_from("<I", macho, off + 64)[0]
            soff = off + 72
            for _ in range(nsects):
                foff = struct.unpack_from("<I", macho, soff + 48)[0]
                if foff > 0 and foff < min_sect_off:
                    min_sect_off = foff
                soff += 80
        cmds.append((cmd, raw))
        off += cmdsize

    filtered = []
    code_sig_blob = None
    strip_targets = {install_name} | {f"@rpath/{n}" for n in LEGACY_DYLIB_NAMES}
    for cmd, raw in cmds:
        if cmd in (LC_LOAD_DYLIB, 0x80000018):
            name_off = struct.unpack_from("<I", raw, 8)[0]
            nm = raw[name_off:].split(b"\x00", 1)[0].decode("utf-8", "ignore")
            if nm in strip_targets:
                continue
        if cmd == LC_CODE_SIGNATURE:
            code_sig_blob = raw
            continue
        filtered.append(raw)

    name_bytes = install_name.encode("utf-8") + b"\x00"
    cmd_size = (24 + len(name_bytes) + 7) & ~7
    dylib_blob = struct.pack("<IIIIII", LC_LOAD_DYLIB, cmd_size, 24, 2, 0x00010000, 0x00010000)
    dylib_blob += name_bytes.ljust(cmd_size - 24, b"\x00")

    filtered.append(dylib_blob)
    if code_sig_blob is not None:
        filtered.append(code_sig_blob)

    new_cmds_bytes = b"".join(filtered)
    if 32 + len(new_cmds_bytes) > min_sect_off:
        raise RuntimeError(
            f"Not enough Mach-O header padding: need {len(new_cmds_bytes)}, have {min_sect_off - 32}"
        )

    macho[32 : 32 + max(sizeofcmds, len(new_cmds_bytes))] = b"\x00" * max(sizeofcmds, len(new_cmds_bytes))
    macho[32 : 32 + len(new_cmds_bytes)] = new_cmds_bytes
    struct.pack_into("<II", macho, 16, len(filtered), len(new_cmds_bytes))
    print(f"[INJECT] Placed LC_LOAD_DYLIB '{install_name}' before LC_CODE_SIGNATURE (ncmds={len(filtered)})")


def process_ipa(
    ipa_path: str,
    out_path: str,
    toggleable: bool,
    static_patches: list,
    dylib_path: str | None,
) -> None:
    dylib_name = os.path.basename(dylib_path) if dylib_path else None
    dylib_bytes = open(dylib_path, "rb").read() if dylib_path else None
    dylib_dst = f"Payload/t.app/Frameworks/{dylib_name}" if dylib_name else None
    legacy_paths = {f"Payload/t.app/Frameworks/{n}" for n in LEGACY_DYLIB_NAMES}

    with zipfile.ZipFile(ipa_path, "r") as zin, zipfile.ZipFile(
        out_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6
    ) as zout:
        for info in zin.infolist():
            fn = info.filename
            if "/_CodeSignature/" in fn or "/SC_Info/" in fn or fn.startswith("META-INF/"):
                continue
            if dylib_dst and (fn == dylib_dst or fn in legacy_paths):
                continue

            data = zin.read(fn)
            if fn == "Payload/t.app/t":
                macho = bytearray(data)
                restore_previous_patches(macho)
                if toggleable:
                    apply_toggleable_trampolines(macho)
                elif static_patches:
                    apply_static_patch_list(macho, static_patches)
                if dylib_name:
                    inject_lc_load_dylib(macho, f"@rpath/{dylib_name}")
                data = bytes(macho)

            zout.writestr(info, data)

        if dylib_dst and dylib_bytes is not None:
            zi = zipfile.ZipInfo(dylib_dst)
            zi.create_system = 3
            zi.external_attr = 0o100755 << 16
            zi.compress_type = zipfile.ZIP_DEFLATED
            zout.writestr(zi, dylib_bytes)
            print(f"[PACK]  Added {dylib_dst} ({len(dylib_bytes)} bytes, mode=0755)")

    print(f"[DONE]  Output IPA ready for signing: {out_path}")


def main() -> None:
    ap = argparse.ArgumentParser(description="Township 41.0.0 IPA Patcher & Stealth Dylib Injector (v5.3)")
    ap.add_argument("--ipa", required=True, help="Path to Township 41.0.0 IPA")
    ap.add_argument("--out", required=True, help="Output modified IPA path")
    ap.add_argument("--toggleable", action="store_true", help="Install 31-site Ultra Anti-Ban + 23 live trampolines")
    ap.add_argument("--patch", "--patch-all", dest="patch_all", action="store_true", help="Apply all static always-on patches")
    ap.add_argument("--patch-currency", action="store_true", help="Static: Coins/Cash/Event/Regata/SP spend->add")
    ap.add_argument("--patch-barn", action="store_true", help="Static: Barn products & materials no-decrease")
    ap.add_argument("--patch-anticheat", action="store_true", help="Static: Resign compat + Ultra Anti-Ban")
    ap.add_argument("--inject", default=None, help="Compiled arm64 .dylib to inject into Frameworks/")
    args = ap.parse_args()

    static_patches = []
    if not args.toggleable:
        if args.patch_all or args.patch_currency:
            static_patches.extend(CURRENCY_PATCHES)
        if args.patch_all or args.patch_barn:
            static_patches.extend(BARN_PATCHES)
        if args.patch_all or args.patch_anticheat:
            static_patches.extend(ANTICHEAT_PATCHES)

    if not args.toggleable and not static_patches and not args.inject:
        ap.error("Specify --toggleable, a --patch-* flag, or --inject")

    process_ipa(args.ipa, args.out, args.toggleable, static_patches, args.inject)


if __name__ == "__main__":
    main()
