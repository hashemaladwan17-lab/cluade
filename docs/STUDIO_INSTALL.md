# Installing repo files into Studio (MCP)

- Create a script: `multi_edit` with `className` (ModuleScript / Script / LocalScript), `file_path` like
  `game.ReplicatedStorage.SOLD.Client.Hud`, one edit `{old_string: "", new_string: <entire file>}`.
  Parent folders must exist (create with execute_luau `Instance.new("Folder")`).
- Replace a script: `execute_luau` `<path>:Destroy()` first, then create as above.
- Verify: in Studio
  `local s=<path>.Source local x=0 for i=1,#s do x=(x+string.byte(s,i)*(((i-1)%9973)+1))%2147483647 end return #s, x, (loadstring(s)~=nil)`
  must equal `python3 tools/checksum.py <file>` (bytes, hash) and compile.
- Rojo mapping: `src/ReplicatedStorage/X/Y.luau` → ModuleScript `ReplicatedStorage.X.Y`;
  `*.server.luau` → Script; `*.client.luau` → LocalScript.
