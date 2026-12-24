#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
One-click LIVE / Studio monetization & DataStore switcher for Game 08: Draw & Weld Cart Survival.

Examples:
  # Preview LIVE switch without modifying files:
  python tools/switch_live.py --dry-run --vip 111 --double 222 --wheels 333 --repair 444 --warp 555 --bolts 666

  # Apply real Roblox Creator Hub IDs and rebuild/verify all release packages:
  python tools/switch_live.py --vip <ID> --double <ID> --wheels <ID> --repair <ID> --warp <ID> --bolts <ID>

  # Revert back to Studio dev-test mode:
  python tools/switch_live.py --revert-studio
"""
import argparse
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MON_PATH = os.path.join(ROOT, "src", "shared", "MonetizationConfig.luau")
DM_PATH = os.path.join(ROOT, "src", "server", "DataManager.luau")

KEY_MAP = [
    ("vip", "TitaniumBlueprintVIP"),
    ("double", "DoubleBoltsPass"),
    ("wheels", "MonsterWheelsPass"),
    ("repair", "MidRunFullRepairNitro"),
    ("warp", "SuperRocketWarp"),
    ("bolts", "BoltPack300"),
]

LIVE_STORES = {
    "DATASTORE_NAME": "DrawWeldCart_LIVE_v1",
    "GLOBAL_BEST_DATASTORE_NAME": "DrawWeldCart_GlobalBestM_LIVE_v1",
    "GLOBAL_SPEEDRUN_DATASTORE_NAME": "DrawWeldCart_GlobalSpeedrun_LIVE_v1",
}

STUDIO_STORES = {
    "DATASTORE_NAME": "DrawWeldCart_Data_v1",
    "GLOBAL_BEST_DATASTORE_NAME": "DrawWeldCart_GlobalBestM_v1",
    "GLOBAL_SPEEDRUN_DATASTORE_NAME": "DrawWeldCart_GlobalSpeedrun_v1",
}


def patch_monetization(src: str, dev_flag: bool, id_by_key: dict) -> str:
    out, count = re.subn(
        r"(MonetizationConfig\.DEV_FREE_TEST_IN_STUDIO\s*=\s*)(true|false)",
        rf"\g<1>{'true' if dev_flag else 'false'}",
        src,
        count=1,
    )
    if count != 1:
        raise ValueError("Could not locate DEV_FREE_TEST_IN_STUDIO in MonetizationConfig.luau")

    for key_name, new_id in id_by_key.items():
        pattern = rf"({key_name}\s*=\s*\{{[^}}]*?\bId\s*=\s*)\d+"
        out, n = re.subn(pattern, rf"\g<1>{new_id}", out, count=1)
        if n != 1:
            raise ValueError(f"Could not locate Id field for {key_name} in MonetizationConfig.luau")
    return out


def patch_datastores(src: str, store_map: dict) -> str:
    out = src
    for const_name, store_val in store_map.items():
        pattern = rf'(local\s+{const_name}\s*=\s*)"[^"]+"'
        out, n = re.subn(pattern, rf'\g<1>"{store_val}"', out, count=1)
        if n != 1:
            raise ValueError(f"Could not locate {const_name} in DataManager.luau")
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description="Switch Game 08 between STUDIO_DEV_TEST and LIVE production.")
    parser.add_argument("--vip", type=int, help="Gamepass ID: TitaniumBlueprintVIP")
    parser.add_argument("--double", type=int, help="Gamepass ID: DoubleBoltsPass")
    parser.add_argument("--wheels", type=int, help="Gamepass ID: MonsterWheelsPass")
    parser.add_argument("--repair", type=int, help="Developer Product ID: MidRunFullRepairNitro")
    parser.add_argument("--warp", type=int, help="Developer Product ID: SuperRocketWarp")
    parser.add_argument("--bolts", type=int, help="Developer Product ID: BoltPack300")
    parser.add_argument("--revert-studio", action="store_true", help="Revert to DEV_FREE_TEST_IN_STUDIO=true and dev DataStores")
    parser.add_argument("--dry-run", action="store_true", help="Validate arguments and preview changes without writing files")
    parser.add_argument("--skip-build", action="store_true", help="Skip running tools/build_release.py after updating files")
    args = parser.parse_args()

    mon_src = open(MON_PATH, "r", encoding="utf-8").read()
    dm_src = open(DM_PATH, "r", encoding="utf-8").read()

    if args.revert_studio:
        provided_ids = [f"--{flag}" for flag, _ in KEY_MAP if getattr(args, flag) is not None]
        if provided_ids:
            print(f"[ERROR] Cannot combine --revert-studio with ID flags ({', '.join(provided_ids)}).")
            return 2
        id_by_key = {k: 0 for _, k in KEY_MAP}
        new_mon = patch_monetization(mon_src, True, id_by_key)
        new_dm = patch_datastores(dm_src, STUDIO_STORES)
        mode_label = "STUDIO_DEV_TEST"
    else:
        id_by_key = {}
        missing = []
        for flag, key in KEY_MAP:
            val = getattr(args, flag)
            if val is None:
                missing.append(f"--{flag} ({key})")
            elif val <= 0:
                print(f"[ERROR] --{flag} ({key}) must be a positive integer > 0 (got {val})")
                return 2
            else:
                id_by_key[key] = val
        if missing:
            print("[ERROR] Missing required Roblox Creator Hub IDs:")
            for m in missing:
                print(" -", m)
            return 2
        if len(set(id_by_key.values())) != len(id_by_key):
            print("[ERROR] Duplicate IDs detected! All 6 Gamepass/Product IDs must be unique.")
            return 2

        new_mon = patch_monetization(mon_src, False, id_by_key)
        new_dm = patch_datastores(dm_src, LIVE_STORES)
        mode_label = "LIVE_PRODUCTION"

    if args.dry_run:
        print(f"[DRY-RUN OK] Ready to switch to {mode_label}:")
        for key, val in id_by_key.items():
            print(f" - {key} = {val}")
        stores = STUDIO_STORES if args.revert_studio else LIVE_STORES
        for cname, sval in stores.items():
            print(f" - {cname} = \"{sval}\"")
        return 0

    with open(MON_PATH, "w", encoding="utf-8", newline="\n") as f:
        f.write(new_mon)
    with open(DM_PATH, "w", encoding="utf-8", newline="\n") as f:
        f.write(new_dm)
    print(f"[OK] Switched MonetizationConfig.luau & DataManager.luau to {mode_label}.")

    if not args.skip_build:
        proc = subprocess.run([sys.executable, "-X", "utf8", os.path.join("tools", "build_release.py")], cwd=ROOT)
        if proc.returncode != 0:
            return proc.returncode
    return 0


if __name__ == "__main__":
    sys.exit(main())
