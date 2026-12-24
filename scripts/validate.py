#!/usr/bin/env python3
"""Validate asahi-j313-audio graph, presets, DSP guardrails, and privacy hygiene."""

import json
import pathlib
import re
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
BASE_PATH = REPO / "graph" / "base.json"
PRESETS_DIR = REPO / "presets"

errors = []


def check(cond, msg):
    if not cond:
        errors.append(msg)


def main():
    # 1. Load & validate base.json
    try:
        base = json.loads(BASE_PATH.read_text())
    except Exception as exc:
        print(f"FAIL: cannot parse {BASE_PATH}: {exc}")
        sys.exit(1)

    fg = base.get("filter.graph", {})
    nodes = fg.get("nodes", [])
    nodes_by_name = {n["name"]: n for n in nodes}

    # Check required nodes exist
    for req in ["gott", "ms_eq", "xtc_hp_l", "xtc_lp_l", "xtc_del_l", "xtc_hp_r", "xtc_lp_r", "xtc_del_r", "xtc_mix_l", "xtc_mix_r", "bassex", "ell", "elr", "convL", "convR", "woofer_bp", "final_lim"]:
        check(req in nodes_by_name, f"base.json missing required node '{req}'")

    # Check base structural safety guardrails
    for conv_name in ["convL", "convR"]:
        gain = nodes_by_name[conv_name].get("config", {}).get("gain", 1.0)
        check(gain <= 1.0, f"{conv_name} gain ({gain}) exceeds stock 1.0 ceiling")

    for vol in fg.get("capture.volumes", []):
        check(vol.get("max", 0.0) <= 0.0, f"capture.volumes max ({vol.get('max')}) exceeds 0.0 dB ceiling")

    wb = nodes_by_name["woofer_bp"]["control"]
    check(wb.get("al_0", 1.0) <= 0.725, f"woofer_bp al_0 ({wb.get('al_0')}) looser than stock 0.725")
    check(wb.get("cr_0", 1.0) >= 1.75, f"woofer_bp cr_0 ({wb.get('cr_0')}) looser than stock 1.75")

    fl = nodes_by_name["final_lim"]["control"]
    check(fl.get("boost", 1) == 0, f"final_lim boost must be 0, got {fl.get('boost')}")
    check(fl.get("th", 1.0) <= 0.90, f"final_lim th ({fl.get('th')}) must be <= 0.90 (-0.9 dBFS)")

    # Verify bassex is strictly downstream of gott, ms_eq, and xtc_mix
    links = fg.get("links", [])
    link_pairs = [(l["output"].split(":")[0], l["input"].split(":")[0]) for l in links]
    check(("xtc_mix_l", "bassex") in link_pairs and ("xtc_mix_r", "bassex") in link_pairs,
          "bassex must sit downstream of xtc_mix_l/r so final_hp cuts any sub-200 Hz energy")

    # 2. Validate every preset file
    preset_files = sorted(PRESETS_DIR.glob("*.json"))
    check(len(preset_files) >= 5, f"expected at least 5 presets, found {len(preset_files)}")

    for pf in preset_files:
        try:
            preset = json.loads(pf.read_text())
        except Exception as exc:
            errors.append(f"{pf.name}: invalid JSON: {exc}")
            continue

        check("name" in preset and "description" in preset and "params" in preset,
              f"{pf.name}: missing name/description/params")

        params = preset.get("params", {})
        # Verify every param targets a real node & control in base.json
        for full_key, val in params.items():
            if ":" not in full_key:
                errors.append(f"{pf.name}: invalid param key '{full_key}'")
                continue
            node_name, ctrl = full_key.split(":", 1)
            if node_name not in nodes_by_name:
                errors.append(f"{pf.name}: unknown node '{node_name}' in '{full_key}'")
                continue
            node_ctrls = nodes_by_name[node_name].get("control", {})
            if ctrl not in node_ctrls:
                errors.append(f"{pf.name}: unknown control '{ctrl}' on node '{node_name}'")

        # Check compiled preset safety guardrails
        final_hp = float(params.get("bassex:final_hp", nodes_by_name["bassex"]["control"]["final_hp"]))
        check(final_hp >= 200.0, f"{pf.name}: bassex:final_hp ({final_hp}) must be >= 200.0 Hz")

        for side in ["xtc_mix_l:Gain 2", "xtc_mix_r:Gain 2"]:
            g2 = float(params.get(side, 0.0))
            check(0.0 <= g2 <= 0.45, f"{pf.name}: {side} ({g2}) out of safe [0.0..0.45] bounds")

        amt = float(params.get("bassex:amt", 1.6))
        check(0.0 <= amt <= 2.2, f"{pf.name}: bassex:amt ({amt}) out of conservative [0.0..2.2] bounds")

    # 3. Privacy hygiene: no hardcoded /home/<username> paths
    home_pat = re.compile(r"/home/[A-Za-z0-9._-]+")
    for p in REPO.rglob("*"):
        if p.is_file() and ".git" not in p.parts:
            text = p.read_text(errors="ignore")
            matches = home_pat.findall(text)
            if matches:
                errors.append(f"{p.relative_to(REPO)}: hardcoded home path found: {set(matches)}")

    if errors:
        print("VALIDATION FAILED:")
        for e in errors:
            print(f"  - {e}")
        sys.exit(1)

    print(f"OK: validated graph/base.json + {len(preset_files)} presets + guardrails + privacy hygiene.")


if __name__ == "__main__":
    main()
