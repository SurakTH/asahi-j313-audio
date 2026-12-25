#!/usr/bin/env python3
"""Validate asahi-j313-audio linear graph, presets, DSP guardrails, and privacy hygiene."""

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
    try:
        base = json.loads(BASE_PATH.read_text())
    except Exception as exc:
        print(f"FAIL: cannot parse {BASE_PATH}: {exc}")
        sys.exit(1)

    fg = base.get("filter.graph", {})
    nodes = fg.get("nodes", [])
    nodes_by_name = {n["name"]: n for n in nodes}

    # Required 7-stage linear nodes
    for req in ["gott", "ms_eq", "bassex", "ell", "elr", "convL", "convR", "woofer_bp", "final_lim"]:
        check(req in nodes_by_name, f"base.json missing required node '{req}'")

    # Conservative DSP guardrails
    for conv_name in ["convL", "convR"]:
        gain = nodes_by_name[conv_name].get("config", {}).get("gain", 1.0)
        check(gain <= 1.0, f"{conv_name} gain ({gain}) exceeds stock 1.0 ceiling")

    for vol in fg.get("capture.volumes", []):
        check(vol.get("max", 0.0) <= -2.0, f"capture.volumes max ({vol.get('max')}) exceeds -2.0 dB safety ceiling")

    wb = nodes_by_name["woofer_bp"]["control"]
    check(wb.get("al_0", 1.0) <= 0.725, f"woofer_bp al_0 ({wb.get('al_0')}) looser than stock 0.725")
    check(wb.get("cr_0", 1.0) >= 1.75, f"woofer_bp cr_0 ({wb.get('cr_0')}) looser than stock 1.75")

    fl = nodes_by_name["final_lim"]["control"]
    check(fl.get("boost", 1) == 0, f"final_lim boost must be 0, got {fl.get('boost')}")
    check(fl.get("th", 1.0) <= 0.90, f"final_lim th ({fl.get('th')}) must be <= 0.90 (-0.9 dBFS)")
    check(fl.get("ovs", 0) >= 1, f"final_lim ovs ({fl.get('ovs')}) must be >= 1 for True Peak protection")
    check(fl.get("rt", 20.0) <= 20.0, f"final_lim rt ({fl.get('rt')}) exceeds LV2 20.0 ms max")

    # Verify bassex sits strictly downstream of ms_eq (and gott)
    links = fg.get("links", [])
    link_pairs = [(l["output"].split(":")[0], l["input"].split(":")[0]) for l in links]
    check(("gott", "ms_eq") in link_pairs and ("ms_eq", "bassex") in link_pairs,
          "bassex must sit downstream of gott -> ms_eq so final_hp cuts any sub-200 Hz energy")

    # Validate every preset file
    preset_files = sorted(PRESETS_DIR.glob("*.json"))
    check(len(preset_files) >= 4, f"expected at least 4 presets, found {len(preset_files)}")

    for pf in preset_files:
        try:
            preset = json.loads(pf.read_text())
        except Exception as exc:
            errors.append(f"{pf.name}: invalid JSON: {exc}")
            continue

        check("name" in preset and "description" in preset and "params" in preset,
              f"{pf.name}: missing name/description/params")

        params = preset.get("params", {})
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

        final_hp = float(params.get("bassex:final_hp", nodes_by_name["bassex"]["control"]["final_hp"]))
        check(final_hp >= 200.0, f"{pf.name}: bassex:final_hp ({final_hp}) must be >= 200.0 Hz")

        amt = float(params.get("bassex:amt", 1.6))
        check(0.0 <= amt <= 2.2, f"{pf.name}: bassex:amt ({amt}) out of conservative [0.0..2.2] bounds")

    # Privacy hygiene: no hardcoded /home/<username> paths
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

    print(f"OK: validated 7-stage linear graph/base.json + {len(preset_files)} presets + guardrails + privacy hygiene.")


if __name__ == "__main__":
    main()
