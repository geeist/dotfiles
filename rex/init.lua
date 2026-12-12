-- Rex configuration. install.sh links this file to ~/.config/rex/init.lua.
--
-- This file holds key bindings (rex.bind), custom actions (rex.action) and
-- settings (rex.set). Without a line here, the Rex default bindings apply.
-- The theme, the font and the window settings are not in this file: Rex keeps
-- them in its Settings window.
--
-- Check the file:              rex config check
-- Load it into a running Rex:  rex config reload   (Rex does not watch the file)
-- Show the active bindings:    rex keymap
-- Reference: https://www.superlogical.com/rex/docs/customize/config

-- Local layer: machine-specific lines that are not in the repo. Keep this block
-- last, so the local lines come after the repo lines.
-- require looks beside ~/.config/rex/init.lua (the link, not the repo file), so
-- it loads ~/.config/rex/local.lua. A missing file is no error. An error in the
-- file is reported. Template: local/rex.local.lua.example
local ok, err = pcall(require, "local")
if not ok and not tostring(err):find("module '?local'? not found") then
  error(err, 0)
end
