"""Build the early look as a standalone Roblox Studio place. Reuses SpellboundAscension's effects."""
import importlib.util
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parent
OLD = ROOT.parent / "SpellboundAscension"
OUTPUT = ROOT.parent / "outputs" / "Nullborn.rbxlx"

spec = importlib.util.spec_from_file_location("old_build", OLD / "build_place.py")
old = importlib.util.module_from_spec(spec)
spec.loader.exec_module(old)
item, script = old.item, old.script


def main():
    root = ET.Element("roblox", {"version": "4"})
    _, workspace = item(root, "Workspace", "Workspace")
    ET.SubElement(workspace, "bool", {"name": "StreamingEnabled"}).text = "false"
    _, lighting = item(root, "Lighting", "Lighting")
    ET.SubElement(lighting, "token", {"name": "Technology"}).text = "3"  # ShadowMap
    replicated, _ = item(root, "ReplicatedStorage", "ReplicatedStorage")
    script(replicated, "ModuleScript", "Config", ROOT / "src" / "Config.luau")
    script(replicated, "ModuleScript", "SpellboundConfig", OLD / "src" / "SpellboundConfig.luau")
    shared, _ = item(replicated, "Folder", "Shared")
    for name in ("Elements", "Sounds", "VFX"):
        script(shared, "ModuleScript", name, OLD / "Visuals" / "Client" / f"{name}.luau")
    client, _ = item(replicated, "Folder", "Client")
    for name in ("Hud", "Pose"):
        script(client, "ModuleScript", name, ROOT / "src" / "Client" / f"{name}.luau")
    server, _ = item(root, "ServerScriptService", "ServerScriptService")
    for name in ("Rig", "Town"):
        script(server, "ModuleScript", name, ROOT / "src" / f"{name}.luau")
    script(server, "Script", "Combat", ROOT / "src" / "Combat.server.luau")
    starter, _ = item(root, "StarterPlayer", "StarterPlayer")
    scripts, _ = item(starter, "StarterPlayerScripts", "StarterPlayerScripts")
    script(scripts, "LocalScript", "Main", ROOT / "src" / "Client" / "Main.client.luau")
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(root).write(OUTPUT, encoding="utf-8", xml_declaration=True)
    print(OUTPUT)


if __name__ == "__main__":
    main()
