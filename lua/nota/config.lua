local toml = require("nota.vendor.toml")

local M = {}

local DEFAULTS = {
  dir = ".local",
  context_lines = 3,
}

local function read_file(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local content = f:read("*a")
  f:close()
  return content
end

-- Merge precedence (low to high): defaults → .nota.toml at root → user setup() opts.
function M.load(root, user_opts)
  local cfg = vim.deepcopy(DEFAULTS)
  if root then
    local text = read_file(root .. "/.nota.toml")
    if text then
      local from_file = toml.parse(text)
      for k, v in pairs(from_file) do cfg[k] = v end
    end
  end
  if user_opts then
    for k, v in pairs(user_opts) do cfg[k] = v end
  end
  return cfg
end

M.DEFAULTS = DEFAULTS

return M
