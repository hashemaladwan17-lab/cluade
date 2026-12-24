"""Build a standalone Roblox Studio place from the prototype's Luau sources."""
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "src"
OUTPUT = ROOT.parent / "outputs" / "SpellboundAscension.rbxlx"
counter = 0


def item(parent, cls, name):
    global counter
    counter += 1
    obj = ET.SubElement(parent, "Item", {"class": cls, "referent": f"RBX{counter:032X}"})
    props = ET.SubElement(obj, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = name
    return obj, props


def script(parent, cls, name, filename):
    obj, props = item(parent, cls, name)
    path = Path(filename)
    if not path.is_absolute():
        path = SOURCE / path
    ET.SubElement(props, "ProtectedString", {"name": "Source"}).text = path.read_text(encoding="utf-8")
    if cls in ("Script", "LocalScript"):
        ET.SubElement(props, "bool", {"name": "Disabled"}).text = "false"
    return obj


def main():
    root = ET.Element("roblox", {"version": "4", "xmlns:xmime": "http://www.w3.org/2005/05/xmlmime",
                                "xmlns:xsi": "http://www.w3.org/2001/XMLSchema-instance"})
    ET.SubElement(root, "External").text = "null"
    ET.SubElement(root, "External").text = "nil"
    item(root, "Workspace", "Workspace")
    replicated, _ = item(root, "ReplicatedStorage", "ReplicatedStorage")
    script(replicated, "ModuleScript", "SpellboundConfig", "SpellboundConfig.luau")
    client_visuals = ROOT / "Visuals" / "Client"
    if client_visuals.is_dir():
        folder, _ = item(replicated, "Folder", "SpellboundVisuals")
        for path in sorted(client_visuals.glob("*.luau")):
            script(folder, "ModuleScript", path.stem, path)
    server_visuals = ROOT / "Visuals" / "Server"
    if server_visuals.is_dir():
        storage, _ = item(root, "ServerStorage", "ServerStorage")
        folder, _ = item(storage, "Folder", "SpellboundVisuals")
        for path in sorted(server_visuals.glob("*.luau")):
            script(folder, "ModuleScript", path.stem, path)
    server, _ = item(root, "ServerScriptService", "ServerScriptService")
    script(server, "ModuleScript", "WorldFallback", "WorldFallback.luau")
    script(server, "ModuleScript", "SpellboundRules", "SpellboundRules.luau")
    script(server, "Script", "SpellboundServer", "SpellboundServer.server.luau")
    script(server, "Script", "SpellboundSelfTest", "SpellboundSelfTest.server.luau")
    starter, _ = item(root, "StarterPlayer", "StarterPlayer")
    scripts, _ = item(starter, "StarterPlayerScripts", "StarterPlayerScripts")
    script(scripts, "LocalScript", "SpellboundClient", "SpellboundClient.client.luau")
    item(root, "Lighting", "Lighting")
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(root).write(OUTPUT, encoding="utf-8", xml_declaration=True)
    print(OUTPUT)


if __name__ == "__main__":
    main()
