local M = {}

local function run(cmd, cwd)
  local prefix = cwd and ("cd " .. vim.fn.shellescape(cwd) .. " && ") or ""
  local out = vim.fn.system(prefix .. cmd)
  if vim.v.shell_error ~= 0 then return nil end
  return (out:gsub("%s+$", ""))
end

function M.root(cwd)
  cwd = cwd or vim.fn.getcwd()
  return run("git rev-parse --show-toplevel", cwd)
end

function M.short_head(cwd)
  cwd = cwd or vim.fn.getcwd()
  return run("git rev-parse --short HEAD", cwd)
end

-- Convert an absolute file path to a path relative to the git root.
-- Returns nil if the file is outside the root.
function M.relative(root, abs_path)
  if not root or not abs_path then return nil end
  abs_path = vim.fn.fnamemodify(abs_path, ":p")
  local r = root:gsub("/+$", "") .. "/"
  if abs_path:sub(1, #r) == r then
    return abs_path:sub(#r + 1)
  end
  return nil
end

return M
