#!/usr/bin/env python3
"""
Reverse-Engineering & Extraction Utility for Vorssaint (macOS -> Linux Port)
Parses Swift/SwiftUI components, models, and services from vorssaint-utils,
extracting design tokens, layout parameters, and Linux mapping specs.
"""
import os, sys, re, json

REPO_ROOT = "/tmp/vorssaint-utils"
SOURCES_DIR = os.path.join(REPO_ROOT, "Sources", "Vorssaint")

def list_features():
    services_dir = os.path.join(SOURCES_DIR, "Services")
    ui_dir = os.path.join(SOURCES_DIR, "UI")
    services = [d for d in os.listdir(services_dir) if os.path.isdir(os.path.join(services_dir, d))]
    ui_modules = [d for d in os.listdir(ui_dir) if os.path.isdir(os.path.join(ui_dir, d))]
    return {
        "services": sorted(services),
        "ui_modules": sorted(ui_modules)
    }

def inspect_service(name):
    target = os.path.join(SOURCES_DIR, "Services", name)
    if not os.path.exists(target):
        return {"error": f"Service {name} not found"}
    
    files_info = {}
    for f in os.listdir(target):
        if f.endswith(".swift"):
            with open(os.path.join(target, f), "r", encoding="utf-8", errors="ignore") as fh:
                code = fh.read()
                # Extract structs, classes, functions
                structs = re.findall(r"(?:struct|class|enum)\s+(\w+)", code)
                methods = re.findall(r"func\s+(\w+)\(", code)
                colors = re.findall(r"Color\([^)]+\)|#[0-9a-fA-F]{6}", code)
                files_info[f] = {
                    "lines": len(code.splitlines()),
                    "types": structs,
                    "methods": methods[:10],
                    "colors": list(set(colors))[:5]
                }
    return files_info

if __name__ == "__main__":
    if len(sys.argv) < 2:
        feats = list_features()
        print(json.dumps(feats, indent=2))
    else:
        info = inspect_service(sys.argv[1])
        print(json.dumps(info, indent=2))
