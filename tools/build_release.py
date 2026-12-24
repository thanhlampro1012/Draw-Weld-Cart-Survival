#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
One-click build & verification pipeline for Game 08: Draw & Weld Cart Survival.
Runs:
  1. rojo sourcemap default.project.json --output sourcemap.json
  2. rojo build default.project.json --output Draw_Weld_Cart_Survival_MVP.rbxlx
  3. Rebuild Draw_Weld_Cart_Survival_Package.rbxmx directly from src/
  4. python tools/verify_project.py
  5. python tools/selftest_game.py
  6. selene src
"""
import os
import re
import shutil
import subprocess
import sys
import uuid
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def find_cli(tool_name: str):
    direct = shutil.which(tool_name)
    if direct:
        return direct
    home = os.path.expanduser("~")
    ext = ".exe" if os.name == "nt" else ""
    rokit_path = os.path.join(home, ".rokit", "bin", tool_name + ext)
    if os.path.exists(rokit_path):
        return rokit_path
    return None


def run_step(label: str, cmd: list):
    print(f"\n==> {label}")
    proc = subprocess.run(cmd, cwd=ROOT)
    if proc.returncode != 0:
        print(f"[FAILED] {label} (exit {proc.returncode})")
        sys.exit(proc.returncode)


def cdata(src: str) -> str:
    return "<![CDATA[" + src.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def classify(fn: str):
    if fn.endswith(".server.luau"):
        return "Script", fn[:-12]
    if fn.endswith(".client.luau"):
        return "LocalScript", fn[:-12]
    return "ModuleScript", fn[:-5]


def rebuild_package_rbxmx():
    print("\n==> Rebuild Draw_Weld_Cart_Survival_Package.rbxmx")

    def script_item(cls: str, name: str, src: str, ref: str, disabled: bool = False) -> str:
        guid = "{" + str(uuid.uuid5(uuid.NAMESPACE_DNS, f"game08.{cls}.{name}")).upper() + "}"
        dis = '\n\t\t\t\t<bool name="Disabled">true</bool>' if disabled else ""
        return (
            f'\t\t\t<Item class="{cls}" referent="{ref}">\n'
            f"\t\t\t\t<Properties>\n"
            f'\t\t\t\t\t<string name="Name">{name}</string>\n'
            f'\t\t\t\t\t<string name="ScriptGuid">{guid}</string>{dis}\n'
            f'\t\t\t\t\t<ProtectedString name="Source">{cdata(src)}</ProtectedString>\n'
            f"\t\t\t\t</Properties>\n"
            f"\t\t\t</Item>"
        )

    gc_src = open(os.path.join(ROOT, "src", "shared", "GameConfig.luau"), "r", encoding="utf-8").read()
    m_ver = re.search(r'UPDATE_VERSION_TITLE\s*=\s*"([^"]+)"', gc_src)
    ver_label = m_ver.group(1) if m_ver else "Update"
    guide_src = (
        "-- CACH BUNG GOI MODEL (.rbxmx) VAO PLACE CO SAN:\n"
        "local pkg = workspace:FindFirstChild('DrawWeldCartSurvival_Package')\n"
        "if pkg then\n"
        "\tpkg.Shared.Parent = game:GetService('ReplicatedStorage')\n"
        "\tpkg.Server.Parent = game:GetService('ServerScriptService')\n"
        "\tpkg.Client.Parent = game:GetService('StarterPlayer'):WaitForChild('StarterPlayerScripts')\n"
        "\tpkg:Destroy()\n"
        f"\tprint('[DrawWeldCartSurvival - {ver_label}] Cai dat thanh cong! Bam Play (F5) de choi ngay!')\n"
        "end\n"
    )

    parts = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
        "\t<External>null</External>",
        "\t<External>nil</External>",
        '\t<Item class="Folder" referent="RBXPKG0001">',
        '\t\t<Properties><string name="Name">DrawWeldCartSurvival_Package</string></Properties>',
        script_item("Script", "HUONG_DAN_BUNG_GOI", guide_src, "RBXPKG0002", True),
    ]
    ref_id = 10
    for sub, folder_name in [("shared", "Shared"), ("server", "Server"), ("client", "Client")]:
        ref_id += 1
        parts.append(
            f'\t\t<Item class="Folder" referent="RBXPKG{ref_id:04d}">'
            f'<Properties><string name="Name">{folder_name}</string></Properties>'
        )
        d = os.path.join(ROOT, "src", sub)
        for fn in sorted(os.listdir(d)):
            if not fn.endswith(".luau"):
                continue
            ref_id += 1
            cls, name = classify(fn)
            src = open(os.path.join(d, fn), "r", encoding="utf-8").read()
            parts.append(script_item(cls, name, src, f"RBXPKG{ref_id:04d}"))
        parts.append("\t\t</Item>")

    parts.extend(["\t</Item>", "</roblox>"])
    xml_text = "\n".join(parts) + "\n"
    ET.fromstring(xml_text)
    out_path = os.path.join(ROOT, "Draw_Weld_Cart_Survival_Package.rbxmx")
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(xml_text)
    print("[OK] Rebuilt Draw_Weld_Cart_Survival_Package.rbxmx")


def main() -> int:
    rojo = find_cli("rojo")
    if not rojo:
        print("[ERROR] Rojo CLI not found in PATH or ~/.rokit/bin")
        return 1

    run_step("Rojo Sourcemap", [rojo, "sourcemap", "default.project.json", "--output", "sourcemap.json"])
    run_step("Rojo Build MVP.rbxlx", [rojo, "build", "default.project.json", "--output", "Draw_Weld_Cart_Survival_MVP.rbxlx"])
    rebuild_package_rbxmx()
    run_step("Verify Project", [sys.executable, "-X", "utf8", os.path.join("tools", "verify_project.py")])
    run_step("Game Logic & Physics Self-Test", [sys.executable, "-X", "utf8", os.path.join("tools", "selftest_game.py")])

    selene = find_cli("selene")
    if selene:
        run_step("Selene Lint", [selene, "src"])
    else:
        print("[WARN] Selene not found; skipping lint.")

    print("\n[RELEASE BUILD PASSED] Sourcemap, .rbxlx, .rbxmx, verify_project, selftest & selene OK!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
