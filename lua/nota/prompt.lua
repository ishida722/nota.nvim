local M = {}

-- File-extension lookup for fenced-code language tags and a per-language
-- line-annotation style (`line` for trailing line comments,
-- `block` for HTML-style block comments).
local LANG = {
  py    = { lang = "python",     style = "line",  token = "#" },
  pyi   = { lang = "python",     style = "line",  token = "#" },
  lua   = { lang = "lua",        style = "line",  token = "--" },
  js    = { lang = "javascript", style = "line",  token = "//" },
  mjs   = { lang = "javascript", style = "line",  token = "//" },
  cjs   = { lang = "javascript", style = "line",  token = "//" },
  ts    = { lang = "typescript", style = "line",  token = "//" },
  tsx   = { lang = "tsx",        style = "line",  token = "//" },
  jsx   = { lang = "jsx",        style = "line",  token = "//" },
  go    = { lang = "go",         style = "line",  token = "//" },
  rs    = { lang = "rust",       style = "line",  token = "//" },
  c     = { lang = "c",          style = "line",  token = "//" },
  h     = { lang = "c",          style = "line",  token = "//" },
  cpp   = { lang = "cpp",        style = "line",  token = "//" },
  hpp   = { lang = "cpp",        style = "line",  token = "//" },
  java  = { lang = "java",       style = "line",  token = "//" },
  kt    = { lang = "kotlin",     style = "line",  token = "//" },
  rb    = { lang = "ruby",       style = "line",  token = "#" },
  sh    = { lang = "bash",       style = "line",  token = "#" },
  bash  = { lang = "bash",       style = "line",  token = "#" },
  zsh   = { lang = "zsh",        style = "line",  token = "#" },
  fish  = { lang = "fish",       style = "line",  token = "#" },
  yaml  = { lang = "yaml",       style = "line",  token = "#" },
  yml   = { lang = "yaml",       style = "line",  token = "#" },
  toml  = { lang = "toml",       style = "line",  token = "#" },
  ini   = { lang = "ini",        style = "line",  token = "#" },
  md    = { lang = "markdown",   style = "block", open = "<!--", close = "-->" },
  html  = { lang = "html",       style = "block", open = "<!--", close = "-->" },
  vue   = { lang = "vue",        style = "block", open = "<!--", close = "-->" },
  sql   = { lang = "sql",        style = "line",  token = "--" },
}

local function info_for(file)
  local ext = file:match("%.([%w]+)$")
  if ext then
    local hit = LANG[ext:lower()]
    if hit then return hit end
  end
  return { lang = "", style = "line", token = "//" }
end

local function read_lines(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local lines = {}
  for line in f:lines() do table.insert(lines, line) end
  f:close()
  return lines
end

local function annotate(line_text, lnum, is_target, info)
  local marker = is_target and (" L" .. lnum .. " ← ここ") or (" L" .. lnum)
  if info.style == "block" then
    return line_text .. " " .. info.open .. marker .. " " .. info.close
  end
  return line_text .. "  " .. info.token .. marker
end

-- Build the markdown block for a single comment.
local function render_entry(root, entry, context_lines)
  local info = info_for(entry.file)
  local lines = read_lines(root .. "/" .. entry.file) or {}
  local target = entry.line
  local start_l = math.max(1, target - context_lines)
  local end_l = math.min(#lines, target + context_lines)

  local out = {}
  table.insert(out, "## " .. entry.file .. "（L" .. target .. "）")
  table.insert(out, "")
  table.insert(out, "```" .. info.lang)
  for i = start_l, end_l do
    table.insert(out, annotate(lines[i] or "", i, i == target, info))
  end
  table.insert(out, "```")
  table.insert(out, "")
  table.insert(out, "**指示**: " .. entry.comment)
  return table.concat(out, "\n")
end

function M.build(root, comments, context_lines)
  context_lines = context_lines or 3
  local parts = { "以下のファイルを修正してください。", "" }
  for _, c in ipairs(comments) do
    table.insert(parts, "---")
    table.insert(parts, "")
    table.insert(parts, render_entry(root, c, context_lines))
    table.insert(parts, "")
  end
  return table.concat(parts, "\n")
end

return M
