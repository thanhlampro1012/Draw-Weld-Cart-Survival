#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import json, os, re, sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def strip_comments_strings(code: str) -> str:
    # Tokenize comments and strings in one left-to-right pass so "--" inside strings is never treated as a comment!
    pattern = re.compile(
        r'--\[\[.*?\]\]|\[\[.*?\]\]|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|--[^\n]*',
        flags=re.S,
    )
    def _repl(m: re.Match) -> str:
        txt = m.group(0)
        if txt.startswith("--"):
            return " "
        return '""'
    return pattern.sub(_repl, code)


def classify_luau_filename(fn: str):
    if fn.endswith(".server.luau"):
        return "Script", fn[:-12]
    if fn.endswith(".client.luau"):
        return "LocalScript", fn[:-12]
    return "ModuleScript", fn[:-5]


def extract_xml_scripts(path: str):
    tree = ET.parse(path)
    root = tree.getroot()
    found = {}
    for item in root.iter("Item"):
        cls = item.attrib.get("class")
        if cls in ("ModuleScript", "Script", "LocalScript"):
            props = item.find("Properties")
            if props is None:
                continue
            name_el = props.find("./string[@name='Name']")
            src_el = props.find("./ProtectedString[@name='Source']")
            if src_el is None:
                src_el = props.find("./string[@name='Source']")
            if name_el is not None and src_el is not None:
                found[(cls, name_el.text)] = (src_el.text or "").replace("\r\n", "\n")
    return found

def main() -> int:
    errors = []
    for rel in ["default.project.json", "sourcemap.json", ".luaurc", ".vscode/settings.json", ".vscode/tasks.json"]:
        p = os.path.join(ROOT, rel)
        if not os.path.exists(p):
            errors.append(f"Missing config: {rel}")
        else:
            try:
                json.load(open(p, "r", encoding="utf-8"))
            except Exception as e:
                errors.append(f"Invalid JSON {rel}: {e}")

    remotes_code = open(os.path.join(ROOT, "src", "shared", "RemotesInit.luau"), "r", encoding="utf-8").read()
    declared_remotes = set(re.findall(r'"([A-Za-z0-9_]+)"', remotes_code.split("local REMOTE_NAMES")[1].split("}")[0]))

    expr_prefixes = {"=", "return", "(", ",", "{", "or", "and", "not", "+", "-", "*", "/", ".."}
    luau_count = 0
    expected_scripts = {}
    remote_use_counts = {rem: 0 for rem in declared_remotes}
    for dirpath, _, filenames in os.walk(os.path.join(ROOT, "src")):
        for fn in sorted(filenames):
            if not fn.endswith(".luau"):
                continue
            luau_count += 1
            full = os.path.join(dirpath, fn)
            rel = os.path.relpath(full, ROOT)
            code = open(full, "r", encoding="utf-8").read()
            expected_scripts[classify_luau_filename(fn)] = code.replace("\r\n", "\n")
            if not code.startswith("--!strict"):
                errors.append(f"{rel}: Missing --!strict")
            cleaned = strip_comments_strings(code)
            pairs = {')': '(', ']': '[', '}': '{'}
            stack = []
            for ch in cleaned:
                if ch in '([{':
                    stack.append(ch)
                elif ch in ')]}':
                    if not stack or stack[-1] != pairs[ch]:
                        errors.append(f"{rel}: Unbalanced bracket {ch}")
                        break
                    stack.pop()
            if stack:
                errors.append(f"{rel}: Unclosed brackets {stack}")

            toks = re.findall(r'[A-Za-z_][A-Za-z0-9_]*|::|==|~=|<=|>=|\.\.|[^\s]', cleaned)
            depth, prev = 0, ";"
            for t in toks:
                if prev in (".", ":"):
                    prev = t
                    continue
                if t == "function":
                    depth += 1
                elif t == "if" and prev not in expr_prefixes:
                    depth += 1
                elif t in ("do", "repeat"):
                    depth += 1
                elif t in ("end", "until"):
                    depth -= 1
                    if depth < 0:
                        errors.append(f"{rel}: Extra '{t}'")
                        break
                prev = t
            if depth != 0:
                errors.append(f"{rel}: Unbalanced Luau blocks (depth={depth})")

            for m in re.findall(r'GetEvent\("([A-Za-z0-9_]+)"\)', code):
                if m not in declared_remotes:
                    errors.append(f"{rel}: Undeclared RemoteEvent '{m}'")
                else:
                    remote_use_counts[m] += 1

    for rem, cnt in sorted(remote_use_counts.items()):
        if cnt < 2:
            errors.append(f"RemotesInit: RemoteEvent '{rem}' only referenced {cnt} time(s) outside RemotesInit")

    gc_code = expected_scripts.get(("ModuleScript", "GameConfig"), "")
    for preset_name in ("StarterBuggy", "RocketTank", "SkyGlider", "SpringHopper"):
        pm = re.search(rf"{preset_name}\s*=\s*\{{(.*?)\n\t\}},", gc_code, re.S)
        if not pm:
            errors.append(f"GameConfig: Missing preset '{preset_name}'")
            continue
        cells = [(int(a), int(b), int(c)) for a, b, c in re.findall(r"\{\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\}", pm.group(1))]
        seen_coords = set()
        seats = sum(1 for _, _, t in cells if t == 2)
        wheels = sum(1 for _, _, t in cells if t == 3)
        thrusters = sum(1 for _, _, t in cells if t == 4)
        wings = sum(1 for _, _, t in cells if t == 5)
        magnets = sum(1 for _, _, t in cells if t == 6)
        bumpers = sum(1 for _, _, t in cells if t == 7)
        springs = sum(1 for _, _, t in cells if t == 8)
        for c, r, t in cells:
            if not (1 <= c <= 12 and 1 <= r <= 7 and 1 <= t <= 8):
                errors.append(f"GameConfig.{preset_name}: Invalid cell {(c, r, t)}")
            if (c, r) in seen_coords:
                errors.append(f"GameConfig.{preset_name}: Duplicate coord {(c, r)}")
            seen_coords.add((c, r))
        if len(cells) > 18:
            errors.append(f"GameConfig.{preset_name}: {len(cells)} blocks exceeds BASE_MAX_BLOCKS (18)")
        if seats != 1 or wheels < 2 or wheels > 6 or thrusters > 4 or wings > 4 or magnets > 2 or bumpers > 4 or springs > 2:
            errors.append(f"GameConfig.{preset_name}: Invalid component counts (S={seats}, W={wheels}, T={thrusters}, G={wings}, M={magnets}, B={bumpers}, Sp={springs})")

    dm_code = expected_scripts.get(("ModuleScript", "DataManager"), "")
    for gc_list_name, dm_map_name in (
        ("DAILY_QUEST_ORDER", "VALID_DAILY_QUESTS"),
        ("ACHIEVEMENT_ORDER", "VALID_ACHIEVEMENTS"),
    ):
        gm = re.search(rf"GameConfig\.{gc_list_name}\s*=\s*\{{(.*?)\}}", gc_code, re.S)
        dm = re.search(rf"local\s+{dm_map_name}\b[^=]*=\s*\{{(.*?)\}}", dm_code, re.S)
        if not gm or not dm:
            errors.append(f"Whitelist sync: Missing {gc_list_name} or {dm_map_name}")
        else:
            gc_ids = set(re.findall(r'"([A-Za-z0-9_]+)"', gm.group(1)))
            dm_ids = set(re.findall(r"([A-Za-z0-9_]+)\s*=\s*true", dm.group(1)))
            if gc_ids != dm_ids:
                errors.append(f"Whitelist mismatch between GameConfig.{gc_list_name} ({sorted(gc_ids)}) and DataManager.{dm_map_name} ({sorted(dm_ids)})")

    for gc_table_name, dm_map_name in (
        ("FLAME_SKINS", "VALID_FLAME_SKINS"),
        ("PAINT_THEMES", "VALID_PAINT_THEMES"),
    ):
        gc_match = re.search(rf"GameConfig\.{gc_table_name}\s*=\s*\{{(.*?)\n\}}\s*::", gc_code, re.S)
        dm_match = re.search(rf"local\s+{dm_map_name}\b[^=]*=\s*\{{(.*?)\}}", dm_code, re.S)
        if not gc_match or not dm_match:
            errors.append(f"Whitelist sync: Missing {gc_table_name} or {dm_map_name}")
        else:
            gc_ids = set(re.findall(r'Id\s*=\s*"([A-Za-z0-9_]+)"', gc_match.group(1)))
            dm_ids = set(re.findall(r"([A-Za-z0-9_]+)\s*=\s*true", dm_match.group(1)))
            if gc_ids != dm_ids:
                errors.append(f"Whitelist mismatch between GameConfig.{gc_table_name} ({sorted(gc_ids)}) and DataManager.{dm_map_name} ({sorted(dm_ids)})")

    gc_sounds = re.search(r"GameConfig\.SOUNDS\s*=\s*\{(.*?)\}", gc_code, re.S)
    if not gc_sounds:
        errors.append("GameConfig: Missing SOUNDS table")
    else:
        sound_pairs = re.findall(r'([A-Za-z0-9_]+)\s*=\s*"([^"]*)"', gc_sounds.group(1))
        if not sound_pairs:
            errors.append("GameConfig.SOUNDS: No sound entries found")
        for s_key, s_val in sound_pairs:
            if not re.fullmatch(r"rbxassetid://\d+", s_val):
                errors.append(f"GameConfig.SOUNDS.{s_key}: Invalid asset id '{s_val}'")

    # Localization (EN/VI) dictionary coverage sync check
    loc_code = expected_scripts.get(("ModuleScript", "Localization"), "")
    mon_code = expected_scripts.get(("ModuleScript", "MonetizationConfig"), "")
    if not loc_code:
        errors.append("Localization: Missing src/shared/Localization.luau module")
    else:
        biome_m = re.search(r"local\s+BIOME_TITLES\b[^=]*=\s*\{(.*?)\n\}", loc_code, re.S)
        biome_cnt = len(re.findall(r'\bvi\s*=\s*"', biome_m.group(1))) if biome_m else 0
        if biome_cnt != 5:
            errors.append(f"Localization: BIOME_TITLES must define 5 zones (found {biome_cnt})")

        loc_pairs = [
            ("GameConfig.UPGRADES", gc_code, r"GameConfig\.UPGRADES\s*=\s*\{(.*?)\n\}\s*::", r'Id\s*=\s*"([A-Za-z0-9_]+)"', "UPGRADE_NAMES"),
            ("GameConfig.FLAME_SKINS", gc_code, r"GameConfig\.FLAME_SKINS\s*=\s*\{(.*?)\n\}\s*::", r'Id\s*=\s*"([A-Za-z0-9_]+)"', "FLAME_SKIN_NAMES"),
            ("GameConfig.PAINT_THEMES", gc_code, r"GameConfig\.PAINT_THEMES\s*=\s*\{(.*?)\n\}\s*::", r'Id\s*=\s*"([A-Za-z0-9_]+)"', "PAINT_THEME_NAMES"),
            ("GameConfig.DAILY_QUEST_ORDER", gc_code, r"GameConfig\.DAILY_QUEST_ORDER\s*=\s*\{(.*?)\}", r'"([A-Za-z0-9_]+)"', "DAILY_QUEST_TITLES"),
            ("GameConfig.ACHIEVEMENT_ORDER", gc_code, r"GameConfig\.ACHIEVEMENT_ORDER\s*=\s*\{(.*?)\}", r'"([A-Za-z0-9_]+)"', "ACHIEVEMENT_TITLES"),
            ("GameConfig.WEEKLY_CHALLENGES", gc_code, r"GameConfig\.WEEKLY_CHALLENGES\s*=\s*\{(.*?)\n\}\s*::", r'Id\s*=\s*"([A-Za-z0-9_]+)"', "WEEKLY_TITLES"),
            ("GameConfig.LIVE_TRACK_EVENTS", gc_code, r"GameConfig\.LIVE_TRACK_EVENTS\s*=\s*\{(.*?)\n\}\s*::", r'Id\s*=\s*"([A-Za-z0-9_]+)"', "LIVE_EVENT_TEXTS"),
            ("MonetizationConfig.GAMEPASSES", mon_code, r"MonetizationConfig\.GAMEPASSES\s*=\s*\{(.*?)\n\}", r"^\t([A-Za-z0-9_]+)\s*=\s*\{", "GAMEPASS_NAMES"),
        ]
        for src_label, src_txt, src_pat, id_pat, loc_tbl in loc_pairs:
            sm = re.search(src_pat, src_txt, re.S)
            lm = re.search(rf"local\s+{loc_tbl}\b[^=]*=\s*\{{(.*?)\n\}}", loc_code, re.S)
            if not sm or not lm:
                errors.append(f"Localization sync: Missing {src_label} or Localization.{loc_tbl}")
                continue
            expected_ids = set(re.findall(id_pat, sm.group(1), re.M))
            loc_ids = set(re.findall(r"^\t([A-Za-z0-9_]+)\s*=\s*\{", lm.group(1), re.M))
            if expected_ids != loc_ids:
                errors.append(f"Localization mismatch between {src_label} ({sorted(expected_ids)}) and Localization.{loc_tbl} ({sorted(loc_ids)})")

    xml_count = 0
    for fn in sorted(os.listdir(ROOT)):
        if fn.endswith((".rbxlx", ".rbxmx")):
            xml_count += 1
            full_xml = os.path.join(ROOT, fn)
            try:
                xml_scripts = extract_xml_scripts(full_xml)
                for key, expected_src in expected_scripts.items():
                    if key not in xml_scripts:
                        errors.append(f"{fn}: Missing synced script {key}")
                    elif xml_scripts[key].strip() != expected_src.strip():
                        errors.append(f"{fn}: Out-of-sync script {key}")
            except Exception as e:
                errors.append(f"Invalid XML {fn}: {e}")

    if errors:
        print("[VERIFY FAILED]")
        for e in errors:
            print(" -", e)
        return 1
    print(f"[VERIFY PASSED] {luau_count} Luau strict modules, {len(declared_remotes)} RemoteEvents, {xml_count} Roblox XML packages OK!")
    return 0

if __name__ == "__main__":
    sys.exit(main())
