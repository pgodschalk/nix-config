-- Rex's own config. It loads the clauth plugin beside it, which
-- ../clauth.nix builds and links in as clauth/, so the module exists
-- only in the deployed config directory, never in this checkout.
---@diagnostic disable-next-line: unresolved-require
require("clauth").setup({})
