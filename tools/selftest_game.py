#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Automated geometry, ballistics, DW1 share-code, economy & server-hygiene self-test
for Game 08: Draw & Weld Cart Survival (Update 1.9).
Pure Python 3 stdlib — zero external dependencies.
"""
import math
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COL_ALPHABET = "123456789ABC"


def read_text(rel_path: str) -> str:
    with open(os.path.join(ROOT, rel_path), "r", encoding="utf-8") as f:
        return f.read()


def fail_list(errors: list, msg: str):
    errors.append(msg)


def test_track_geometry_and_ballistics(gc_src: str, track_src: str, errors: list):
    # 1. MainLaunchRamp top surface flush check: Workshop Y=18.0 at Z=+5, Road Y=0.0 at Z=-120.7
    m_ramp = re.search(
        r'Name\s*=\s*"MainLaunchRamp".*?Size\s*=\s*Vector3\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)'
        r'.*?CFrame\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)\s*\*\s*CFrame\.Angles\(\s*math\.rad\(\s*([\d.-]+)\s*\)',
        track_src,
        re.S,
    )
    if not m_ramp:
        fail_list(errors, "TrackGeometry: Could not parse MainLaunchRamp")
    else:
        _, h, length, _, cy, cz, deg = [float(x) for x in m_ramp.groups()]
        rad = math.radians(deg)
        # Roblox CFrame.Angles(rx, 0, 0): local (0, +h/2, dz) -> world Y = cy + (h/2)*cos(rx) - dz*sin(rx)
        top_y_back = cy + (h * 0.5) * math.cos(rad) - (length * 0.5) * math.sin(rad)
        top_y_front = cy + (h * 0.5) * math.cos(rad) - (-length * 0.5) * math.sin(rad)
        if abs(top_y_back - 18.0) > 0.5 or abs(top_y_front - 0.0) > 0.5:
            fail_list(errors, f"TrackGeometry: MainLaunchRamp seam mismatch (backY={top_y_back:.2f}, frontY={top_y_front:.2f})")

    # 2. Zone 2 JumpRamp ballistics check (F2P cart must clear bridge gap without Nitro!)
    m_boost = re.search(r"RampBoostStripTargetSpeed\s*=\s*([\d.]+)", gc_src)
    m_jump = re.search(
        r'Name\s*=\s*"JumpRamp_".*?Size\s*=\s*Vector3\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)'
        r'.*?CFrame\.new\(\s*0\s*,\s*([\d.-]+)\s*,\s*zStart\s*-\s*([\d.-]+)\s*\)\s*\*\s*CFrame\.Angles\(\s*math\.rad\(\s*([\d.-]+)\s*\)',
        track_src,
        re.S,
    )
    if not m_boost or not m_jump:
        fail_list(errors, "Ballistics: Could not parse Zone 2 JumpRamp or RampBoostStripTargetSpeed")
    else:
        v_boost = float(m_boost.group(1))
        _, jh, jlen, jcy, jcz_off, jdeg = [float(x) for x in m_jump.groups()]
        jrad = math.radians(jdeg)
        # Front lip of jump ramp (local z = -jlen/2):
        lip_z_off = jcz_off + (jlen * 0.5) * math.cos(jrad)
        lip_y = jcy + (jh * 0.5) * math.cos(jrad) + (jlen * 0.5) * math.sin(jrad)
        gap_studs = 200.0 - lip_z_off
        g = 196.2
        vy = v_boost * math.sin(jrad)
        vz = v_boost * math.cos(jrad)
        flight_t = (vy + math.sqrt(vy * vy + 2.0 * g * max(0.0, lip_y))) / g
        range_studs = vz * flight_t
        if gap_studs <= 0 or range_studs < gap_studs + 8.0:
            fail_list(errors, f"Ballistics: F2P jump too short (range={range_studs:.1f} vs gap={gap_studs:.1f} studs)")

    # 3. IceShortcutEntryRamp & ExitRamp flush check (Y=0.0 <-> Y=10.0, tol < 0.35 studs)
    for rname, expect_low, expect_high in (("IceShortcutEntryRamp", 0.0, 10.0), ("IceShortcutExitRamp", 0.0, 10.0)):
        mr = re.search(
            rf'Name\s*=\s*"{rname}".*?Size\s*=\s*Vector3\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)'
            r'.*?CFrame\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)\s*\*\s*CFrame\.Angles\(\s*math\.rad\(\s*([\d.-]+)\s*\)',
            track_src,
            re.S,
        )
        if not mr:
            fail_list(errors, f"TrackGeometry: Could not parse {rname}")
            continue
        _, rh, rlen, _, rcy, _, rdeg = [float(x) for x in mr.groups()]
        rrad = math.radians(rdeg)
        y_a = rcy + (rh * 0.5) * math.cos(rrad) - (rlen * 0.5) * math.sin(rrad)
        y_b = rcy + (rh * 0.5) * math.cos(rrad) + (rlen * 0.5) * math.sin(rrad)
        low_y, high_y = min(y_a, y_b), max(y_a, y_b)
        if abs(low_y - expect_low) > 0.35 or abs(high_y - expect_high) > 0.35:
            fail_list(errors, f"TrackGeometry: {rname} seam bump (low={low_y:.2f}, high={high_y:.2f})")

    # 4. FinishStopWall sits beyond 1,000M goal line and on/before end of Biome5_FinalStretch
    m_start = re.search(r"TRACK_START_Z\s*=\s*([\d.-]+)", gc_src)
    m_spm = re.search(r"STUDS_PER_METER\s*=\s*([\d.-]+)", gc_src)
    m_target = re.search(r"TARGET_DISTANCE_M\s*=\s*([\d.-]+)", gc_src)
    m_wall = re.search(r'Name\s*=\s*"FinishStopWall".*?Position\s*=\s*Vector3\.new\(\s*[\d.-]+\s*,\s*[\d.-]+\s*,\s*([\d.-]+)\s*\)', track_src, re.S)
    m_b5 = re.search(
        r'Name\s*=\s*"Biome5_FinalStretch".*?Size\s*=\s*Vector3\.new\(\s*[\d.-]+\s*,\s*[\d.-]+\s*,\s*([\d.-]+)\s*\)'
        r'.*?Position\s*=\s*Vector3\.new\(\s*[\d.-]+\s*,\s*[\d.-]+\s*,\s*([\d.-]+)\s*\)',
        track_src,
        re.S,
    )
    if not (m_start and m_spm and m_target and m_wall and m_b5):
        fail_list(errors, "TrackGeometry: Could not parse FinishStopWall / Biome5_FinalStretch bounds")
    else:
        goal_z = float(m_start.group(1)) - float(m_target.group(1)) * float(m_spm.group(1))
        wall_z = float(m_wall.group(1))
        b5_end_z = float(m_b5.group(2)) - float(m_b5.group(1)) * 0.5
        if not (b5_end_z <= wall_z < goal_z - 10.0):
            fail_list(errors, f"TrackGeometry: FinishStopWall Z={wall_z} invalid (goal={goal_z}, roadEnd={b5_end_z})")

    # 5. Zone 4 ObsidianLaunchRamp flush seam, side-lane clearance & AirBoostGate_Lava_1 arc check
    m_obs = re.search(
        r'Name\s*=\s*"ObsidianLaunchRamp".*?Size\s*=\s*Vector3\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)'
        r'.*?CFrame\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)\s*\*\s*CFrame\.Angles\(\s*math\.rad\(\s*([\d.-]+)\s*\)',
        track_src,
        re.S,
    )
    m_obs_spd = re.search(r'Name\s*=\s*"ObsidianBoostStrip".*?BoostTargetSpeed",\s*([\d.]+)', track_src, re.S)
    m_gate1 = re.search(
        r'Id\s*=\s*"AirBoostGate_Lava_1",\s*Pos\s*=\s*Vector3\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)',
        track_src,
    )
    if not (m_obs and m_obs_spd and m_gate1):
        fail_list(errors, "TrackGeometry: Could not parse Zone 4 ObsidianLaunchRamp / ObsidianBoostStrip / AirBoostGate_Lava_1")
    else:
        ow, oh, olen, _, ocy, ocz, odeg = [float(x) for x in m_obs.groups()]
        ov = float(m_obs_spd.group(1))
        _, gy, gz = [float(x) for x in m_gate1.groups()]
        orad = math.radians(odeg)
        oy_back = ocy + (oh * 0.5) * math.cos(orad) - (olen * 0.5) * math.sin(orad)
        oy_lip = ocy + (oh * 0.5) * math.cos(orad) + (olen * 0.5) * math.sin(orad)
        oz_lip = ocz - (olen * 0.5) * math.cos(orad)
        if abs(oy_back - 0.0) > 0.25:
            fail_list(errors, f"TrackGeometry: ObsidianLaunchRamp back seam not flush (backY={oy_back:.2f})")
        if ow > 20.0:
            fail_list(errors, f"TrackGeometry: ObsidianLaunchRamp width {ow} too wide; must leave side lanes open")
        g = 196.2
        ovy = ov * math.sin(orad)
        ovz = ov * math.cos(orad)
        t_gate = (oz_lip - gz) / max(1.0, ovz)
        y_at_gate = oy_lip + ovy * t_gate - 0.5 * g * t_gate * t_gate
        t_land = (ovy + math.sqrt(ovy * ovy + 2.0 * g * max(0.0, oy_lip))) / g
        z_land = oz_lip - ovz * t_land
        if t_gate <= 0 or abs(y_at_gate - gy) > 6.5:
            fail_list(errors, f"Ballistics: Zone 4 jump arc misses AirBoostGate_Lava_1 (y_at_gate={y_at_gate:.1f} vs gateY={gy:.1f})")
        if z_land > -2083.0:
            fail_list(errors, f"Ballistics: Zone 4 Obsidian jump lands on LavaStrip_3 (z_land={z_land:.1f} > -2083)")

    # 6. ChampionPedestal clearance check vs EngineerSpawn (0,64, 16x12), LaunchBay_8 (18,42, 8.8x16), GlobalBoard (13.5,72)
    m_ped = re.search(
        r'Name\s*=\s*"ChampionPedestal".*?Size\s*=\s*Vector3\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)'
        r'.*?Position\s*=\s*Vector3\.new\(\s*([\d.-]+)\s*,\s*([\d.-]+)\s*,\s*([\d.-]+)\s*\)',
        track_src,
        re.S,
    )
    if not m_ped:
        fail_list(errors, "TrackGeometry: Could not parse ChampionPedestal")
    else:
        pw, _, pl, px, _, pz = [float(x) for x in m_ped.groups()]
        if (px - pw * 0.5) <= 8.5 or (pz - pl * 0.5) <= 51.0 or (pz + pl * 0.5) >= 71.0 or (px + pw * 0.5) >= 27.0:
            fail_list(errors, f"TrackGeometry: ChampionPedestal ({px},{pz}, {pw}x{pl}) overlaps Workshop layout")


def encode_dw1(cells):
    clean = sorted({(c, r): t for c, r, t in cells}.items())
    return "DW1:" + "".join(f"{COL_ALPHABET[c - 1]}{r}{t}" for (c, r), t in clean)


def decode_dw1(raw: str):
    if len(raw) > 256:
        return None
    compact = re.sub(r"\s+", "", raw).upper()
    if not compact.startswith("DW1:"):
        return None
    body = compact[4:]
    if len(body) < 9 or len(body) > 120 or len(body) % 3 != 0:
        return None
    out = []
    for i in range(0, len(body), 3):
        c_idx = COL_ALPHABET.find(body[i])
        if c_idx < 0 or not body[i + 1].isdigit() or not body[i + 2].isdigit():
            return None
        col, row, ctype = c_idx + 1, int(body[i + 1]), int(body[i + 2])
        if not (1 <= row <= 7 and 1 <= ctype <= 8):
            return None
        out.append((col, row, ctype))
    return out


def test_dw1_sharecode_roundtrip(gc_src: str, errors: list):
    for preset in ("StarterBuggy", "RocketTank", "SkyGlider", "SpringHopper"):
        pm = re.search(rf"{preset}\s*=\s*\{{(.*?)\n\t\}},", gc_src, re.S)
        if not pm:
            fail_list(errors, f"ShareCode: Missing preset {preset}")
            continue
        cells = [(int(a), int(b), int(c)) for a, b, c in re.findall(r"\{\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\}", pm.group(1))]
        code = encode_dw1(cells)
        decoded = decode_dw1(code)
        if decoded is None or set(decoded) != set(cells):
            fail_list(errors, f"ShareCode: Roundtrip mismatch for {preset} ({code})")
        # Mechanical clearance check for F2P presets: wheels must be at/below solid chassis & wheelbase >= 4 cols
        wheel_rows = [r for _, r, t in cells if t == 3]
        wheel_cols = [c for c, _, t in cells if t == 3]
        solid_rows = [r for _, r, t in cells if t in (1, 2, 7)]
        if not wheel_rows or (solid_rows and min(solid_rows) < min(wheel_rows)):
            fail_list(errors, f"PresetMechanics: {preset} has solid chassis lower than wheels (ground scraping!)")
        if wheel_cols and (max(wheel_cols) - min(wheel_cols)) < 4:
            fail_list(errors, f"PresetMechanics: {preset} wheelbase too narrow ({wheel_cols})")
        # Center of Mass balance check for presets (must stay cleanly within 1.2 cols of wheel center)
        w_map = {1: 1.0, 2: 1.2, 3: 0.8, 7: 1.4, 8: 1.1}
        w_sum = sum(w_map[t] for _, _, t in cells if t in w_map)
        c_sum = sum(c * w_map[t] for c, _, t in cells if t in w_map)
        if wheel_cols and w_sum > 0:
            com_off = abs((c_sum / w_sum) - ((min(wheel_cols) + max(wheel_cols)) * 0.5))
            if com_off > 1.2:
                fail_list(errors, f"PresetMechanics: {preset} CoM imbalance ({com_off:.2f} > 1.2 cols)")
    spring_sample = [(3, 2, 3), (6, 3, 2), (6, 2, 8), (9, 2, 3), (8, 3, 4)]
    s_code = encode_dw1(spring_sample)
    s_dec = decode_dw1(s_code)
    if s_dec is None or set(s_dec) != set(spring_sample):
        fail_list(errors, f"ShareCode: SpringBlock (type 8) DW1 roundtrip failed ({s_code})")
    if decode_dw1("DW1:" + "111" * 100) is not None or decode_dw1("BAD:123456789") is not None or decode_dw1("DW1:129221322") is not None:
        fail_list(errors, "ShareCode: Decoder failed negative validation")


def test_economy_curves(gc_src: str, mon_src: str, errors: list):
    def get_cost(table_key: str, item_key: str):
        m = re.search(rf"{item_key}\s*=\s*\{{(.*?)\n\t\}},", gc_src, re.S)
        if not m:
            return None
        cm = re.search(r"CostBolts\s*=\s*(\d+)", m.group(1))
        return int(cm.group(1)) if cm else None

    iron = get_cost("UPGRADES", "IronFrameUpgrade")
    ink = get_cost("UPGRADES", "InkQuotaUpgrade")
    turbo = get_cost("UPGRADES", "TurboNitroUpgrade")
    garage4 = get_cost("UPGRADES", "ExtraGarageSlotUpgrade")
    if not (iron and ink and turbo and garage4 and 0 < iron < ink < turbo < garage4):
        fail_list(errors, f"Economy: Upgrade curve invalid (Iron={iron}, Ink={ink}, Turbo={turbo}, Garage4={garage4})")

    c_orange = get_cost("FLAME_SKINS", "ClassicOrange")
    c_blue = get_cost("FLAME_SKINS", "PlasmaBlue")
    c_void = get_cost("FLAME_SKINS", "VoidPurple")
    c_em = get_cost("FLAME_SKINS", "EmeraldJet")
    if not (c_orange == 0 and c_blue and c_void and c_em and 0 < c_blue < c_void < c_em):
        fail_list(errors, f"Economy: FlameSkin curve invalid ({c_orange}, {c_blue}, {c_void}, {c_em})")

    p_def = get_cost("PAINT_THEMES", "DefaultMaterial")
    p_cyan = get_cost("PAINT_THEMES", "CyberCyan")
    p_crim = get_cost("PAINT_THEMES", "CrimsonRacer")
    p_obs = get_cost("PAINT_THEMES", "ObsidianNeon")
    p_gold = get_cost("PAINT_THEMES", "SolarGold")
    p_em = get_cost("PAINT_THEMES", "PlasmaEmerald")
    if not (p_def == 0 and p_cyan and p_crim and p_obs and p_gold and p_em and 0 < p_cyan < p_crim < p_obs < p_gold < p_em):
        fail_list(errors, f"Economy: PaintTheme curve invalid ({p_def}, {p_cyan}, {p_crim}, {p_obs}, {p_gold}, {p_em})")

    m_legal = re.search(r"MAX_LEGAL_STUDS_PER_SEC\s*=\s*([\d.]+)", gc_src)
    m_slip = re.search(r"SlipstreamMaxSpeedZ\s*=\s*([\d.]+)", gc_src)
    m_air = re.search(r"AirGateForwardSpeed\s*=\s*([\d.]+)", gc_src)
    if not (m_legal and m_slip and float(m_slip.group(1)) < float(m_legal.group(1)) - 40.0):
        fail_list(errors, "PhysicsSafety: SlipstreamMaxSpeedZ must remain safely below MAX_LEGAL_STUDS_PER_SEC")
    if not (m_legal and m_air and float(m_air.group(1)) < float(m_legal.group(1)) - 40.0):
        fail_list(errors, "PhysicsSafety: AirGateForwardSpeed must remain safely below MAX_LEGAL_STUDS_PER_SEC")
    m_spr = re.search(r"SpringMaxSpeedZ\s*=\s*([\d.]+)", gc_src)
    if not (m_legal and m_spr and float(m_spr.group(1)) < float(m_legal.group(1)) - 50.0):
        fail_list(errors, "PhysicsSafety: SpringMaxSpeedZ must remain safely below MAX_LEGAL_STUDS_PER_SEC")
    if "GameConfig.ROOM_SPRINT" not in gc_src or "SPRING28" not in gc_src:
        fail_list(errors, "Update28Config: Missing GameConfig.ROOM_SPRINT or SPRING28 giftcode")
    if "GameConfig.OVERDRIVE" not in gc_src or "GameConfig.AIR_COMBO" not in gc_src or "GameConfig.CHAMPION_VOTE" not in gc_src or "FRONT30" not in gc_src:
        fail_list(errors, "Update30Config: Missing OVERDRIVE, AIR_COMBO, CHAMPION_VOTE or FRONT30")
    if "GLOBAL31" not in gc_src:
        fail_list(errors, "Update31Config: Missing GLOBAL31 giftcode")

    m_streak = re.search(r"LOGIN_STREAK_REWARDS\s*=\s*\{([^}]+)\}", gc_src)
    if not m_streak:
        fail_list(errors, "Economy: Missing LOGIN_STREAK_REWARDS")
    else:
        vals = [int(x) for x in re.findall(r"\d+", m_streak.group(1))]
        if len(vals) != 7 or any(vals[i] >= vals[i + 1] for i in range(6)) or vals[0] <= 0:
            fail_list(errors, f"Economy: LOGIN_STREAK_REWARDS must be 7 strictly increasing positive ints (got {vals})")

    m_weekly = re.search(r"GameConfig\.WEEKLY_CHALLENGES\s*=\s*\{(.*?)\n\}\s*::", gc_src, re.S)
    if not m_weekly:
        fail_list(errors, "Economy: Missing WEEKLY_CHALLENGES table")
    else:
        w_ids = re.findall(r'Id\s*=\s*"([A-Za-z0-9_]+)"', m_weekly.group(1))
        w_targets = [int(x) for x in re.findall(r"Target\s*=\s*(\d+)", m_weekly.group(1))]
        w_rewards = [int(x) for x in re.findall(r"RewardBolts\s*=\s*(\d+)", m_weekly.group(1))]
        if len(w_ids) < 3 or len(w_targets) != len(w_ids) or len(w_rewards) != len(w_ids) or any(x <= 0 for x in w_targets + w_rewards):
            fail_list(errors, f"Economy: WEEKLY_CHALLENGES invalid ({w_ids}, {w_targets}, {w_rewards})")

    # Monetization LIVE readiness guard
    m_dev = re.search(r"DEV_FREE_TEST_IN_STUDIO\s*=\s*(true|false)", mon_src)
    ids = [int(x) for x in re.findall(r"\bId\s*=\s*(\d+)", mon_src)]
    if not m_dev or len(ids) != 6:
        fail_list(errors, f"Monetization: Expected DEV_FREE_TEST_IN_STUDIO and 6 Id fields (found {len(ids)})")
    else:
        is_dev = m_dev.group(1) == "true"
        zero_ids = sum(1 for x in ids if x == 0)
        if not is_dev and zero_ids > 0:
            fail_list(errors, f"Monetization: DEV_FREE_TEST_IN_STUDIO is false (LIVE) but {zero_ids}/6 IDs are still 0!")
        mode = "STUDIO_DEV_TEST" if is_dev else "LIVE_READY"
        print(f"[INFO] Monetization Mode: {mode} (configured IDs: {6 - zero_ids}/6)")


def test_server_hygiene(errors: list):
    main_src = read_text(os.path.join("src", "server", "Main.server.luau"))
    rem_block = re.search(r"Players\.PlayerRemoving:Connect\(function\(.*?\nend\)", main_src, re.S)
    rem_body = rem_block.group(0) if rem_block else ""
    for var_name in re.findall(r"local\s+([A-Za-z0-9_]+)\s*:\s*\{\s*\[Player\]\s*:", main_src):
        if f"{var_name}[player] = nil" not in rem_body:
            fail_list(errors, f"ServerHygiene: Main.server.luau leaks [Player] table '{var_name}' in PlayerRemoving")

    server_dir = os.path.join(ROOT, "src", "server")
    for fn in sorted(os.listdir(server_dir)):
        if not fn.endswith(".luau") or fn == "Main.server.luau":
            continue
        mod_name = fn[:-5]
        src = read_text(os.path.join("src", "server", fn))
        player_maps = re.findall(r"local\s+([A-Za-z0-9_]+)\s*:\s*\{\s*\[Player\]\s*:", src)
        if player_maps:
            cm = re.search(rf"function\s+{mod_name}\.CleanupPlayer\([^)]*\)(.*?)\nend", src, re.S)
            if not cm:
                fail_list(errors, f"ServerHygiene: {fn} stores [Player] tables but lacks {mod_name}.CleanupPlayer")
            else:
                cleanup_body = cm.group(1)
                for var_name in player_maps:
                    cleaned_direct = f"{var_name}[player] = nil" in cleanup_body
                    cleaned_via_destroy = (var_name == "activeCarts" and "DestroyCartOnly(player)" in cleanup_body)
                    if not (cleaned_direct or cleaned_via_destroy):
                        fail_list(errors, f"ServerHygiene: {fn} leaks [Player] table '{var_name}' in CleanupPlayer")
            if f"{mod_name}.CleanupPlayer(" not in rem_body:
                fail_list(errors, f"ServerHygiene: Main.server.luau PlayerRemoving does not call {mod_name}.CleanupPlayer")

    # BumperBlock lateral clearance vs Wheel inner face (prevent rubbing/jamming physics)
    cb_src = read_text(os.path.join("src", "server", "CartBuilderService.luau"))
    m_bmp = re.search(r'bmp\.Size\s*=\s*Vector3\.new\(\s*([^,]+),', cb_src)
    if not m_bmp or ("*" in m_bmp.group(1) and float(re.search(r"[\d.]+", m_bmp.group(1)).group(0)) > 1.01):
        fail_list(errors, f"PhysicsClearance: BumperBlock X size '{m_bmp.group(1) if m_bmp else None}' exceeds cart width and may rub wheels")

    # Damage Visuals contract: every breakable block type must attach MaxBlockHP & BaseColor and heal must restore visuals
    breakable_inits = len(re.findall(r':SetAttribute\("IsBreakableBlock",\s*true\)', cb_src))
    maxhp_inits = len(re.findall(r':SetAttribute\("MaxBlockHP",', cb_src))
    basecol_inits = len(re.findall(r':SetAttribute\("BaseColor",', cb_src))
    if breakable_inits < 4 or maxhp_inits < breakable_inits or basecol_inits < breakable_inits:
        fail_list(
            errors,
            f"DamageVisuals: Breakable block attributes mismatch (breakable={breakable_inits}, maxHP={maxhp_inits}, baseColor={basecol_inits})",
        )
    heal_fn = re.search(r"function\s+CartBuilderService\.RefillAndHealActiveCart\(.*?\nend", cb_src, re.S)
    if not heal_fn or "updateBlockDamageVisual(" not in heal_fn.group(0):
        fail_list(errors, "DamageVisuals: RefillAndHealActiveCart must restore visuals via updateBlockDamageVisual")
    if not heal_fn or "Finished1000M" not in heal_fn.group(0):
        fail_list(errors, "IapSafety: RefillAndHealActiveCart must guard against st.Finished1000M")

    warp_fn = re.search(r"function\s+CartBuilderService\.RocketWarpForward\(.*?\nend", cb_src, re.S)
    if not warp_fn or "Finished1000M" not in warp_fn.group(0):
        fail_list(errors, "IapSafety: RocketWarpForward must guard against st.Finished1000M")

    nitro_fn = re.search(r"function\s+CartBuilderService\.SetNitroState\(.*?\nend", cb_src, re.S)
    if not nitro_fn or "Occupant == nil" not in nitro_fn.group(0):
        fail_list(errors, "DriverlessSafety: SetNitroState must reject active=true when Seat.Occupant == nil")

    if "DataManager.SavePlayer(" in cb_src:
        fail_list(errors, "HeartbeatHygiene: CartBuilderService must use async DataManager.RequestSavePlayer instead of blocking SavePlayer")
    if "SlipstreamAtt" not in cb_src or "otherSt.Seat.Occupant ~= nil" not in cb_src:
        fail_list(errors, "SlipstreamHygiene: SlipstreamFX must use dedicated SlipstreamAtt and require driven rival (Occupant ~= nil)")
    if "WheelDustFX" not in cb_src or "FrontHeadlight" not in cb_src or "TriggeredAirGates" not in cb_src:
        fail_list(errors, "VehiclePolish: CartBuilderService must include WheelDustFX, FrontHeadlight & TriggeredAirGates")
    if "if airGatesFolder and hasDriver then" not in cb_src or "overBridgeGap" not in cb_src:
        fail_list(errors, "VehiclePolish: AirBoostGates must require hasDriver and WheelDustFX must skip Zone 2 bridge gaps")
    flip_fn = re.search(r"function\s+CartBuilderService\.FlipActiveCart\(.*?\nend", cb_src, re.S)
    if not flip_fn or "Occupant == nil" not in flip_fn.group(0) or "Finished1000M" not in flip_fn.group(0) or "pos.Y < -1.5" not in flip_fn.group(0):
        fail_list(errors, "FlipSafety: FlipActiveCart must guard Occupant, Finished1000M and void/air height")
    spring_fn = re.search(r"function\s+CartBuilderService\.TriggerSpringJump\(.*?\nend", cb_src, re.S)
    if not spring_fn or "Occupant == nil" not in spring_fn.group(0) or "Finished1000M" not in spring_fn.group(0) or "pos.Y < -1.5" not in spring_fn.group(0):
        fail_list(errors, "SpringSafety: TriggerSpringJump must guard Occupant, Finished1000M and grounded height")
    if "not stCheck.UsedRocketWarp" not in main_src or "RoomSprintWinner" not in main_src:
        fail_list(errors, "RoomSprint: Main.server.luau must enforce UsedRocketWarp fairness & log RoomSprintWinner")

    # Client 60fps hygiene: SpeedWindFX RenderStepped must never call Instance.new
    fx_src = read_text(os.path.join("src", "client", "SpeedWindFX.client.luau"))
    rs_block = re.search(r"RenderStepped:Connect\(function\(.*$", fx_src, re.S)
    if not rs_block:
        fail_list(errors, "ClientHygiene: Could not find RenderStepped loop in SpeedWindFX.client.luau")
    elif "Instance.new(" in rs_block.group(0):
        fail_list(errors, "ClientHygiene: SpeedWindFX RenderStepped must not allocate via Instance.new per frame")
    if "PersonalBestGhost" not in fx_src or "MAX_GHOST_SAMPLES" not in fx_src or "makeSafeGhostCFrame" not in fx_src or "HidePersonalGhost" not in fx_src:
        fail_list(errors, "GhostHygiene: SpeedWindFX must pre-build PersonalBestGhost with bounded MAX_GHOST_SAMPLES, NaN-safe lookAt & HidePersonalGhost toggle")
    if "LocalEngineHumSound" not in fx_src or "LocalWindLoopSound" not in fx_src or "AudioMuted" not in fx_src or "ChildAdded:Connect" not in fx_src:
        fail_list(errors, "AudioHygiene: SpeedWindFX must manage EngineHum, WindLoop and ChildAdded global AudioMuted sync")
    if "LocalWorkshopBgm" not in fx_src or "EqualizerSoundEffect" not in fx_src or "MusicMuted" not in fx_src:
        fail_list(errors, "AudioPolish: SpeedWindFX must include DSP EqualizerSoundEffect & dynamic LocalWorkshopBgm with MusicMuted toggle")
    track_src_check = read_text(os.path.join("src", "server", "CanyonTrackBuilder.luau"))
    if "ScenicProps" not in track_src_check or "CanyonSunRays" not in track_src_check or "CFrame.Angles(0, 0, math.rad(90))" not in track_src_check:
        fail_list(errors, "ScenicPolish: CanyonTrackBuilder must build ScenicProps, CanyonSunRays & vertically-oriented VictoryTrophyCup")
    if "WheelRim" not in cb_src or "ThrusterNozzle" not in cb_src or "BumperBar" not in cb_src or "RollCageTopBar" not in cb_src:
        fail_list(errors, "CartPolish: CartBuilderService must attach 3D WheelRim, ThrusterNozzle, BumperBar & RollCageTopBar details")

    # Mobile & PC HUD layout safety checks
    hud_src = read_text(os.path.join("src", "client", "CartDesignerHUD.client.luau"))
    m_board = re.search(r"drawBoard\.Size\s*=\s*UDim2\.fromOffset\(\s*(\d+)\s*,\s*(\d+)\s*\)", hud_src)
    if not m_board or int(m_board.group(2)) > 388:
        fail_list(errors, f"HudLayout: drawBoard height exceeds safe 388px mobile window ({m_board.groups() if m_board else None})")
    m_bot = re.search(r"bottomRow\.Size\s*=\s*UDim2\.fromOffset\(\s*(\d+)\s*,", hud_src)
    if not m_bot or int(m_bot.group(1)) > 400:
        fail_list(errors, f"HudLayout: bottomRow width exceeds 400px mobile safe zone ({m_bot.group(1) if m_bot else None})")
    m_ban_z = re.search(r"bannerLbl\.ZIndex\s*=\s*(\d+)", hud_src)
    m_gui_z = re.search(r"guideModal\.ZIndex\s*=\s*(\d+)", hud_src)
    if not (m_ban_z and m_gui_z and int(m_ban_z.group(1)) > int(m_gui_z.group(1))):
        fail_list(errors, "HudLayout: bannerLbl.ZIndex must stay above guideModal.ZIndex")
    if "shareCodeInput:ReleaseFocus()" not in hud_src or "giftcodeInput:ReleaseFocus()" not in hud_src:
        fail_list(errors, "HudLayout: TextBoxes must call ReleaseFocus() when closing modals")
    if "summaryCard.AnchorPoint = Vector2.new(0, 0)" not in hud_src:
        fail_list(errors, "HudLayout: RunSummaryCard must stay left-anchored to avoid Roblox PlayerList overlap")
    if "boardTitle.TextScaled = true" not in hud_src or "Trục Bánh Hẹp!" not in hud_src or "movingExistingSeat" not in hud_src or "ToggleGhostButton" not in hud_src or "Lệch Đầu!" not in hud_src:
        fail_list(errors, "CanvasUX: boardTitle must be TextScaled with wheelbase/CoM warnings, ToggleGhostButton & Seat move at full quota")
    if "Enum.KeyCode.ButtonX" not in hud_src or "Enum.KeyCode.ButtonL1" not in hud_src or "Enum.KeyCode.ButtonR1" not in hud_src or "PromptGameInvite" not in hud_src:
        fail_list(errors, "ConsoleAndSocial: CartDesignerHUD must support Gamepad (ButtonX/L1/R1/Y) and SocialService PromptGameInvite")
    if "OverdriveToggleButton" not in hud_src or "VoteChampionButton" not in hud_src or "ToggleBgmButton" not in hud_src or "TweenService" not in hud_src:
        fail_list(errors, "Update30UX: CartDesignerHUD must include OverdriveToggleButton, VoteChampionButton, ToggleBgmButton & TweenService polish")
    m_skill = re.search(r"driveSkillRow\.Size\s*=\s*UDim2\.fromOffset\(\s*(\d+)\s*,\s*(\d+)\s*\)", hud_src)
    m_flip = re.search(r"btnFlipCart\.Size\s*=\s*UDim2\.fromOffset\(\s*(\d+)\s*,\s*(\d+)\s*\)", hud_src)
    m_spring = re.search(r"btnSpringJump\.Size\s*=\s*UDim2\.fromOffset\(\s*(\d+)\s*,\s*(\d+)\s*\)", hud_src)
    if (
        "LanguageToggleButton" not in hud_src
        or "refreshLanguageUI" not in hud_src
        or 'FireServer("SetLanguage"' not in hud_src
        or "brushBar.Size = UDim2.fromOffset(440, 36)" not in hud_src
        or not m_skill
        or int(m_skill.group(1)) > 304
        or not (44 <= int(m_skill.group(2)) <= 48)
        or not m_flip
        or int(m_flip.group(2)) < 44
        or not m_spring
        or int(m_spring.group(2)) < 44
        or "UISizeConstraint" not in hud_src
    ):
        fail_list(errors, "Update31Global: CartDesignerHUD must include LanguageToggleButton, live refreshLanguageUI, SetLanguage sync & >=44px mobile touch heights")
    if 'cmd == "SetLanguage"' not in main_src or "lastLangSwitchClock" not in main_src:
        fail_list(errors, "Update31Global: Main.server.luau must handle rate-limited SetLanguage command")
    for rel_loc in (
        os.path.join("src", "server", "Main.server.luau"),
        os.path.join("src", "server", "CartBuilderService.luau"),
        os.path.join("src", "server", "MonetizationService.luau"),
        os.path.join("src", "client", "CartDesignerHUD.client.luau"),
        os.path.join("src", "client", "SpeedWindFX.client.luau"),
    ):
        if 'WaitForChild("Localization")' not in read_text(rel_loc):
            fail_list(errors, f"Update31Global: {rel_loc} must require Shared.Localization")

    # Branding & store assets hygiene
    for sub_dir in ("shared", "server", "client"):
        d_path = os.path.join(ROOT, "src", sub_dir)
        for fn in sorted(os.listdir(d_path)):
            if fn.endswith(".luau") and re.search(r"Game[\s_]+08", read_text(os.path.join("src", sub_dir, fn)), re.I):
                fail_list(errors, f"BrandingHygiene: Found legacy 'Game 08' reference in src/{sub_dir}/{fn}")
    for asset_rel in ("assets/game_thumbnail.jpg", "assets/game_icon.jpg"):
        if not os.path.exists(os.path.join(ROOT, asset_rel)):
            fail_list(errors, f"StoreAssets: Missing {asset_rel}")


def main() -> int:
    errors = []
    gc_src = read_text(os.path.join("src", "shared", "GameConfig.luau"))
    mon_src = read_text(os.path.join("src", "shared", "MonetizationConfig.luau"))
    track_src = read_text(os.path.join("src", "server", "CanyonTrackBuilder.luau"))

    test_track_geometry_and_ballistics(gc_src, track_src, errors)
    test_dw1_sharecode_roundtrip(gc_src, errors)
    test_economy_curves(gc_src, mon_src, errors)
    test_server_hygiene(errors)

    if errors:
        print("[SELFTEST FAILED]")
        for e in errors:
            print(" -", e)
        return 1
    print("[SELFTEST PASSED] Track geometry, Zone 2 ballistics, DW1 roundtrip, economy curves & server memory hygiene OK!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
