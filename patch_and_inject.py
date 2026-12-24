#!/usr/bin/env python3
r"""
Township (梦想城镇) v41.0.0 IPA Patcher & Stealth Live-Toggle Dylib Injector (v4.2 Ultra Anti-Ban).

v4.2 Ultra Anti-Ban Architecture:
  1) Permanent Sideload Compatibility & Deep Anti-Ban Shield (30 verified ARM64 sites, always active):
     [9 Resign / Integrity / Keychain fixes]
     - 0x1034D4D1C IsPiratedCheck -> return 0
     - 0x1034D4CF0 IsJailbrokenOrPirated -> return 0
     - 0x10326B694 HSSuspectJB getter -> return 0
     - 0x103894C44 IsAppStoreBuild -> return 1
     - 0x1034F2C68 IsDebuggerOrInjectedDylib -> return 0
     - 0x105C27B8C CryptIdCheck1 -> mov w8, #1
     - 0x105D76490 CryptIdCheck2 -> mov w0, #1
     - 0x1038A44D0 GetSharedKeychainGroupID -> return ""
     - 0x1038A440C GetLocalKeychainGroupID -> return ""
     [21 Anti-Cheat / Anti-Ban / CWv2 / Social Unlock patches]
     - 0x103269E2C IsAntiCheatEnabled (22 callers) -> return 0
     - 0x103269078 IsCheater -> return 0
     - 0x1032696C0 IsHardCheater -> return 0
     - 0x10326970C IsLocalCheaterFlag -> return 0
     - 0x100385C98 IsServerCheaterType2 -> return 0
     - 0x100385CDC IsServerCheaterType1 -> return 0
     - 0x10326C30C VerifyCashGHash -> ret
     - 0x10326E1B4 AntiCheatLogService::Log -> ret
     - 0x105711314 ClientAntiCheatService::Send0 -> ret
     - 0x1057116BC ClientAntiCheatService::Send1 -> ret
     - 0x105711980 ClientAntiCheatService::Send2 -> ret
     - 0x10326AE00 UpdateLocalCheaterFlags -> zero 0x107C6B548..54A & ret
     - 0x1032690E0 OnCheaterDetected -> ret
     - 0x1032697A8 CheckCashAudit (EnableCheckCash) -> return 0
     - 0x10326C214 ReportBanCheater -> ret
     - 0x10326CECC CWv2CashAudit -> ret
     - 0x10326D184 SendCWv2CashEvent -> ret
     - 0x10326D44C SendCWv2Audit2 -> ret
     - 0x10326A5E8 CheckFriendsInterationAvailable -> return 1
     - 0x10326A620 CheckClansInterationAvailable -> return 1
     - 0x103269FDC IsPlayerVisitBlocked -> return 0
  2) Live-Toggleable Feature Trampolines (12 hooks in __TEXT cave 0x106D44100, controlled by
     10-byte flag table in __DATA BSS 0x107D36000..0x107D36009):
     - Flag #0: SpendCash (Flag #9 ON -> 0-spend; OFF -> add)
     - Flag #1: SpendCoins (Flag #9 ON -> 0-spend; OFF -> add)
     - Flag #2: EventCash / RegataCash / SPCash (Flag #9 ON -> 0-spend; OFF -> add)
     - Flag #3: BarnProducts (addProductImpl: never decrease on spend)
     - Flag #4: BarnMaterials (addMaterialImpl: never decrease on spend)
     - Flag #5: AntiCheatReport (0x10326BCE0: mute telemetry report)
     - Flag #6: UnlimitedBarnCapacity (Barn::GetCapacity 0x102809298 -> 9,999,999)
     - Flag #7: InfiniteMiniGameLives (LivesManager::SpendLife 0x1018EC0C8: sub -> mov)
     - Flag #8: 10x Coins & Cash Gain (AddCoins 0x10341D3F0 & AddCash 0x10341F78C)
     - Flag #9: Safe Zero-Spend Mode (governs Flags #0/#1/#2: 0-spend vs reverse-add)
  3) Stealth Dylib Packaging:
     - Strips old TownshipMod.dylib & its LC_LOAD_DYLIB; injects disguised libCoreMetrics.dylib
       BEFORE LC_CODE_SIGNATURE with Unix mode 0755.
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

# Original Township 41.0.0 instructions at all known patch sites (enables clean idempotent re-patching)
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

# Always-on sideload compatibility + Ultra Anti-Ban Shield (30 verified ARM64 sites)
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
        # adrp x8, #0x107c6b000; strb wzr,[x8,#0x548]; strb wzr,[x8,#0x549]; strb wzr,[x8,#0x54a]; ret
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


def enc_ldrb_uimm(rt: int, rn: int, imm12: int) -> int:
    return 0x39400000 | ((imm12 & 0xFFF) << 10) | (rn << 5) | rt


def enc_cbz(rt: int, insn_off: int, nz: bool = False) -> int:
    imm19 = insn_off & 0x7FFFF
    base = 0x35000000 if nz else 0x34000000
    return base | (imm19 << 5) | rt


def enc_tbz(rt: int, bit: int, insn_off: int, nz: bool = False) -> int:
    b5 = (bit >> 5) & 1
    b40 = bit & 0x1F
    imm14 = insn_off & 0x3FFF
    base = 0x37000000 if nz else 0x36000000
    return base | (b5 << 31) | (b40 << 19) | (imm14 << 5) | rt


def enc_b(pc: int, dst: int) -> int:
    imm26 = ((dst - pc) >> 2) & 0x03FFFFFF
    return 0x14000000 | imm26


def restore_previous_patches(macho: bytearray) -> None:
    """Restore any prior patch sites and zero the code cave cleanly."""
    restored = 0
    for off, words in ORIG_INSNS.items():
        cur = list(struct.unpack_from(f"<{len(words)}I", macho, off))
        if cur != words:
            struct.pack_into(f"<{len(words)}I", macho, off, *words)
            restored += 1
    cave_foff = CODE_CAVE_VA - BASE_VA
    if any(b != 0 for b in macho[cave_foff : cave_foff + 4096]):
        macho[cave_foff : cave_foff + 4096] = b"\x00" * 4096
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
    1) Apply permanent resign compatibility + Ultra Anti-Ban Shield (30 sites).
    2) Install 12 live-toggleable ARM64 trampolines into __TEXT cave (0x106D44100),
       gated by 10-byte flag table in __DATA (0x107D36000..0x107D36009).
    """
    apply_static_patch_list(macho, RESIGN_COMPAT_PATCHES)

    cave_foff = CODE_CAVE_VA - BASE_VA
    if any(b != 0 for b in macho[cave_foff : cave_foff + 4096]):
        raise RuntimeError(f"Code cave at {hex(CODE_CAVE_VA)} is not zero-filled!")

    cursor_va = CODE_CAVE_VA

    def emit(words: list[int]) -> int:
        nonlocal cursor_va
        start_va = cursor_va
        foff = start_va - BASE_VA
        struct.pack_into(f"<{len(words)}I", macho, foff, *words)
        cursor_va += len(words) * 4
        return start_va

    def hook_dual_mode_spend(
        name: str, hook_foff: int, flag_idx: int, orig_u32: int, zero_spend_u32: int, add_u32: int
    ) -> None:
        """
        Dual-mode spend hook controlled by flag[flag_idx] and flag[9] (Safe Zero-Spend Mode):
          - flag[flag_idx] == 0 -> orig_u32 (normal deduction)
          - flag[flag_idx] != 0 && flag[9] != 0 -> zero_spend_u32 (no deduction, no balance spike!)
          - flag[flag_idx] != 0 && flag[9] == 0 -> add_u32 (reverse-add on spend)
        """
        hook_va = BASE_VA + hook_foff
        cur = struct.unpack_from("<I", macho, hook_foff)[0]
        if cur != orig_u32:
            raise RuntimeError(f"Mismatch @ {hex(hook_va)} ({name}): expected {hex(orig_u32)}, got {hex(cur)}")
        pc = cursor_va
        ret_va = hook_va + 4
        tramp = [
            enc_adrp(pc, FLAG_TABLE_VA, 16),        # +0  x16 = &FlagTable
            enc_ldrb_uimm(17, 16, flag_idx),        # +4  w17 = flag[flag_idx]
            enc_cbz(17, 3, nz=True),                # +8  if w17 != 0 -> +20
            orig_u32,                               # +12 normal spend
            enc_b(pc + 16, ret_va),                 # +16
            enc_ldrb_uimm(17, 16, 9),               # +20 w17 = flag[9] (Safe Zero-Spend)
            enc_cbz(17, 3, nz=True),                # +24 if w17 != 0 -> +36
            add_u32,                                # +28 reverse-add
            enc_b(pc + 32, ret_va),                 # +32
            zero_spend_u32,                         # +36 zero-spend (keep balance unchanged)
            enc_b(pc + 40, ret_va),                 # +40
        ]
        tramp_va = emit(tramp)
        struct.pack_into("<I", macho, hook_foff, enc_b(hook_va, tramp_va))
        print(f"[TOGGLE #{flag_idx}] {name:26s} @ {hex(hook_va)} -> cave {hex(tramp_va)} (dual 0-spend/add)")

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
        print(f"[TOGGLE #{flag_idx}] {name:26s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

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
        print(f"[TOGGLE #{flag_idx}] {name:26s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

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
        print(f"[TOGGLE #{flag_idx}] {name:26s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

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
        print(f"[TOGGLE #{flag_idx}] {name:26s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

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
        print(f"[TOGGLE #{flag_idx}] {name:26s} @ {hex(hook_va)} -> cave {hex(tramp_va)}")

    # 0: Cash spend (Safe Zero-Spend: mov w8, w0 | Reverse-Add: add w8, w0, w20)
    hook_dual_mode_spend("SpendCash (moneyCash)",  0x3420C30, 0, 0x4B140008, 0x2A0003E8, 0x0B140008)
    # 1: Coins spend (Safe Zero-Spend: mov w8, w0 | Reverse-Add: madd w8, w27, w26, w0)
    hook_dual_mode_spend("SpendCoins (money)",     0x341E58C, 1, 0x1B1A8368, 0x2A0003E8, 0x1B1A0368)
    # 2: Event / Regata / SP spend (Safe Zero-Spend vs Reverse-Add)
    hook_dual_mode_spend("EventCash",              0x3422CB4, 2, 0x4B140009, 0x2A0003E9, 0x0B140009)
    hook_dual_mode_spend("RegataCash",             0x3423038, 2, 0xCB080122, 0xAA0903E2, 0x8B080122)
    hook_dual_mode_spend("SPCash",                 0x342361C, 2, 0xCB080122, 0xAA0903E2, 0x8B080122)
    # 3: Barn products no decrease
    hook_barn_adds("BarnProducts",                 0x341C704, 3, 0x2B0002F8, 0x710002FF, 0x1A97B3F1)
    # 4: Barn materials no decrease
    hook_barn_adds("BarnMaterials",                0x341B9B8, 4, 0x2B000338, 0x7100033F, 0x1A99B3F1)
    # 5: AntiCheat telemetry report mute
    hook_mute_void("AntiCheatReport",              0x326BCE0, 5, 0xD102C3FF)
    # 6: Unlimited Barn Capacity (9,999,999)
    hook_unlim_barn("UnlimitedBarnCapacity",       0x2809298, 6, 0x37000940, 0x1028093C0)
    # 7: Infinite Mini-Game / Match-3 Lives
    hook_single_insn("InfiniteMiniGameLives",      0x18EC0C8, 7, 0xCB080122, 0xAA0903E2)
    # 8: 10x Coins & Cash Gain
    hook_gain_10x("AddCoins (10x Gain)",           0x341D3F0, 8, 0x8B20C102)
    hook_gain_10x("AddCash  (10x Gain)",           0x341F78C, 8, 0x8B20C102)

    print(f"[CAVE]  Total trampoline code: {cursor_va - CODE_CAVE_VA} bytes @ {hex(CODE_CAVE_VA)}")
    print(f"[FLAGS] Shared 10-byte toggle table @ {hex(FLAG_TABLE_VA)}")


def inject_lc_load_dylib(macho: bytearray, install_name: str) -> None:
    """
    Strip any legacy mod LC_LOAD_DYLIB entries (e.g. TownshipMod.dylib) and place
    the new install_name BEFORE LC_CODE_SIGNATURE, keeping LC_CODE_SIGNATURE last.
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
    ap = argparse.ArgumentParser(description="Township 41.0.0 IPA Patcher & Stealth Dylib Injector (v4.2)")
    ap.add_argument("--ipa", required=True, help="Path to Township 41.0.0 IPA")
    ap.add_argument("--out", required=True, help="Output modified IPA path")
    ap.add_argument("--toggleable", action="store_true", help="Install 30-site Ultra Anti-Ban + 12 dual-mode trampolines")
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
