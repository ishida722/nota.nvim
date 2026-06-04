-- Minimal TOML reader for nota.nvim's optional config file.
-- Supports top-level key/value pairs only (dir = ".local", context_lines = 3).
local M = {}

local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function strip_comment(line)
  local in_single, in_double = false, false
  for i = 1, #line do
    local c = line:sub(i, i)
    if c == "'" and not in_double then in_single = not in_single
    elseif c == '"' and not in_single then in_double = not in_double
    elseif c == "#" and not in_single and not in_double then
      return line:sub(1, i - 1)
    end
  end
  return line
end

local function parse_value(raw)
  raw = trim(raw)
  if raw == "" then return nil end
  if raw == "true" then return true end
  if raw == "false" then return false end
  local first = raw:sub(1, 1)
  if first == '"' and raw:sub(-1) == '"' then
    local inner = raw:sub(2, -2)
    inner = inner:gsub("\\(.)", function(c)
      if c == "n" then return "\n"
      elseif c == "t" then return "\t"
      elseif c == "r" then return "\r"
      elseif c == "\\" then return "\\"
      elseif c == '"' then return '"'
      else return c end
    end)
    return inner
  end
  if first == "'" and raw:sub(-1) == "'" then
    return raw:sub(2, -2)
  end
  local num = tonumber(raw)
  if num ~= nil then return num end
  return raw
end

function M.parse(text)
  local result = {}
  if not text then return result end
  for raw_line in (text .. "\n"):gmatch("([^\n]*)\n") do
    local line = trim(strip_comment(raw_line))
    if line ~= "" and not line:match("^%[") then
      local k, v = line:match("^([%w_%-]+)%s*=%s*(.*)$")
      if k then
        result[k] = parse_value(v)
      end
    end
  end
  return result
end

return M
