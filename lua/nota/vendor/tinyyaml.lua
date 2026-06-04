-- Minimal YAML reader/writer for nota.nvim.
-- Supports only the shapes used by nota's comment files:
--   top-level mapping with string/integer scalars
--   a single sequence-of-mappings under a known key
local M = {}

local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function indent_of(line)
  local n = line:match("^( *)")
  return n and #n or 0
end

local function unescape_double(s)
  local out = s:gsub("\\(.)", function(c)
    if c == "n" then return "\n"
    elseif c == "t" then return "\t"
    elseif c == "r" then return "\r"
    elseif c == "\\" then return "\\"
    elseif c == '"' then return '"'
    else return c end
  end)
  return out
end

local function unescape_single(s)
  return (s:gsub("''", "'"))
end

local function parse_scalar(raw)
  raw = trim(raw)
  if raw == "" or raw == "~" or raw == "null" then return nil end
  if raw == "true" then return true end
  if raw == "false" then return false end
  local first = raw:sub(1, 1)
  if first == '"' and raw:sub(-1) == '"' then
    return unescape_double(raw:sub(2, -2))
  end
  if first == "'" and raw:sub(-1) == "'" then
    return unescape_single(raw:sub(2, -2))
  end
  if first == "[" and raw:sub(-1) == "]" then
    local inner = trim(raw:sub(2, -2))
    if inner == "" then return {} end
    local items = {}
    for part in inner:gmatch("([^,]+)") do
      table.insert(items, parse_scalar(part))
    end
    return items
  end
  local num = tonumber(raw)
  if num ~= nil then return num end
  return raw
end

-- Split YAML text into logical lines, dropping comments and blank lines.
local function split_lines(text)
  local lines = {}
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    -- strip trailing comment but not inside quoted strings
    local stripped = line
    local in_single, in_double = false, false
    for i = 1, #line do
      local c = line:sub(i, i)
      if c == "'" and not in_double then in_single = not in_single
      elseif c == '"' and not in_single then in_double = not in_double
      elseif c == "#" and not in_single and not in_double then
        stripped = line:sub(1, i - 1)
        break
      end
    end
    if not stripped:match("^%s*$") then
      table.insert(lines, (stripped:gsub("%s+$", "")))
    end
  end
  return lines
end

function M.parse(text)
  if not text or text == "" then return {} end
  local lines = split_lines(text)
  local root = {}
  local i = 1
  while i <= #lines do
    local line = lines[i]
    local key, rest = line:match("^([%w_%-]+):%s*(.*)$")
    if key then
      if rest == "" then
        -- value on following lines (either nested mapping or sequence)
        local next_line = lines[i + 1]
        if next_line and trim(next_line):sub(1, 1) == "-" and indent_of(next_line) > indent_of(line) then
          -- sequence of mappings
          local seq = {}
          local seq_indent = indent_of(next_line)
          i = i + 1
          while i <= #lines do
            local cur = lines[i]
            local cur_indent = indent_of(cur)
            if cur_indent < seq_indent then break end
            local item_marker = trim(cur):match("^%-%s*(.*)$")
            if cur_indent == seq_indent and item_marker ~= nil then
              local item = {}
              -- first key on the dash line
              local k1, v1 = item_marker:match("^([%w_%-]+):%s*(.*)$")
              if k1 then item[k1] = parse_scalar(v1) end
              i = i + 1
              while i <= #lines do
                local sub = lines[i]
                local sub_indent = indent_of(sub)
                if sub_indent <= seq_indent then break end
                local sk, sv = sub:match("^%s*([%w_%-]+):%s*(.*)$")
                if sk then item[sk] = parse_scalar(sv) end
                i = i + 1
              end
              table.insert(seq, item)
            else
              break
            end
          end
          root[key] = seq
        else
          root[key] = {}
          i = i + 1
        end
      else
        root[key] = parse_scalar(rest)
        i = i + 1
      end
    else
      i = i + 1
    end
  end
  return root
end

local function needs_quote(s)
  if type(s) ~= "string" then return false end
  if s == "" then return true end
  if s:match("[:#%-%[%]{}&\\*!|>'\"%%@`,\n]") then return true end
  if s:match("^%s") or s:match("%s$") then return true end
  if s == "true" or s == "false" or s == "null" or s == "~" then return true end
  if tonumber(s) ~= nil then return true end
  return false
end

local function escape_double(s)
  s = s:gsub("\\", "\\\\")
  s = s:gsub('"', '\\"')
  s = s:gsub("\n", "\\n")
  s = s:gsub("\t", "\\t")
  s = s:gsub("\r", "\\r")
  return s
end

local function dump_scalar(v)
  if v == nil then return "null" end
  if type(v) == "boolean" then return v and "true" or "false" end
  if type(v) == "number" then
    if v == math.floor(v) and math.abs(v) < 1e15 then
      return tostring(math.floor(v))
    end
    return tostring(v)
  end
  local s = tostring(v)
  if needs_quote(s) then
    return '"' .. escape_double(s) .. '"'
  end
  return s
end

local function is_array(t)
  if type(t) ~= "table" then return false end
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  for i = 1, n do
    if t[i] == nil then return false end
  end
  return n > 0
end

-- Stable ordering for known nota keys, separate tables for top-level docs
-- vs. items inside the `comments` sequence.
local TOP_ORDER = { commit = 1, created_at = 2, comments = 3 }
local ITEM_ORDER = { id = 1, file = 2, line = 3, comment = 4, created_at = 5 }

local function ordered_keys(t, order)
  local keys = {}
  for k in pairs(t) do table.insert(keys, k) end
  table.sort(keys, function(a, b)
    local oa = order[a] or 100
    local ob = order[b] or 100
    if oa ~= ob then return oa < ob end
    return tostring(a) < tostring(b)
  end)
  return keys
end

local function dump_mapping(t, indent, lines, order)
  order = order or TOP_ORDER
  for _, k in ipairs(ordered_keys(t, order)) do
    local v = t[k]
    if type(v) == "table" then
      if is_array(v) then
        if #v == 0 then
          table.insert(lines, indent .. k .. ": []")
        else
          table.insert(lines, indent .. k .. ":")
          for _, item in ipairs(v) do
            if type(item) == "table" then
              local item_keys = ordered_keys(item, ITEM_ORDER)
              for j, ik in ipairs(item_keys) do
                local prefix = (j == 1) and (indent .. "  - ") or (indent .. "    ")
                table.insert(lines, prefix .. ik .. ": " .. dump_scalar(item[ik]))
              end
            else
              table.insert(lines, indent .. "  - " .. dump_scalar(item))
            end
          end
        end
      else
        table.insert(lines, indent .. k .. ":")
        dump_mapping(v, indent .. "  ", lines, order)
      end
    else
      table.insert(lines, indent .. k .. ": " .. dump_scalar(v))
    end
  end
end

function M.dump(t)
  local lines = {}
  dump_mapping(t or {}, "", lines, TOP_ORDER)
  return table.concat(lines, "\n") .. "\n"
end

return M
