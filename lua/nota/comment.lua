local yaml = require("nota.vendor.tinyyaml")
local git = require("nota.git")

local M = {}

local function now_iso()
  -- Neovim's strftime supports %z for the timezone offset (e.g. +0900);
  -- we reformat it to ISO 8601's +09:00.
  local s = vim.fn.strftime("%Y-%m-%dT%H:%M:%S%z")
  return (s:gsub("([+-]%d%d)(%d%d)$", "%1:%2"))
end

local function path_for(root, dir, commit)
  return root .. "/" .. dir .. "/" .. commit .. ".yaml"
end

local function read_file(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local content = f:read("*a")
  f:close()
  return content
end

local function write_file(path, content)
  local dir = vim.fn.fnamemodify(path, ":h")
  vim.fn.mkdir(dir, "p")
  local f, err = io.open(path, "w")
  if not f then error("nota: failed to open " .. path .. ": " .. tostring(err)) end
  f:write(content)
  f:close()
end

local function load_doc(root, dir, commit)
  local path = path_for(root, dir, commit)
  local text = read_file(path)
  if not text then
    return { commit = commit, created_at = now_iso(), comments = {} }, path
  end
  local doc = yaml.parse(text) or {}
  doc.commit = doc.commit or commit
  doc.created_at = doc.created_at or now_iso()
  doc.comments = doc.comments or {}
  return doc, path
end

local function save_doc(path, doc)
  write_file(path, yaml.dump(doc))
end

local function next_id(comments)
  local max = 0
  for _, c in ipairs(comments) do
    if type(c.id) == "number" and c.id > max then max = c.id end
  end
  return max + 1
end

-- Public API ----------------------------------------------------------------

function M.load(root, dir, commit)
  local doc = load_doc(root, dir, commit)
  return doc
end

function M.add(root, dir, commit, file, line, text)
  local doc, path = load_doc(root, dir, commit)
  local entry = {
    id = next_id(doc.comments),
    file = file,
    line = line,
    comment = text,
    created_at = now_iso(),
  }
  table.insert(doc.comments, entry)
  save_doc(path, doc)
  return entry
end

function M.update(root, dir, commit, id, text)
  local doc, path = load_doc(root, dir, commit)
  for _, c in ipairs(doc.comments) do
    if c.id == id then
      c.comment = text
      save_doc(path, doc)
      return c
    end
  end
  return nil
end

function M.delete(root, dir, commit, id)
  local doc, path = load_doc(root, dir, commit)
  for i, c in ipairs(doc.comments) do
    if c.id == id then
      table.remove(doc.comments, i)
      save_doc(path, doc)
      return c
    end
  end
  return nil
end

function M.find_by_line(root, dir, commit, file, line)
  local doc = load_doc(root, dir, commit)
  for _, c in ipairs(doc.comments) do
    if c.file == file and c.line == line then return c end
  end
  return nil
end

function M.for_file(root, dir, commit, file)
  local doc = load_doc(root, dir, commit)
  local out = {}
  for _, c in ipairs(doc.comments) do
    if c.file == file then table.insert(out, c) end
  end
  return out
end

function M.all(root, dir, commit)
  local doc = load_doc(root, dir, commit)
  return doc.comments
end

-- Initialize {root}/{dir} and ensure the directory is in .gitignore.
function M.init_storage(root, dir)
  if not root then return end
  local target = root .. "/" .. dir
  vim.fn.mkdir(target, "p")

  local gi_path = root .. "/.gitignore"
  local content = read_file(gi_path) or ""
  local pattern = dir .. "/"
  local found = false
  for line in (content .. "\n"):gmatch("([^\n]*)\n") do
    local t = (line:gsub("^%s+", ""):gsub("%s+$", ""))
    if t == pattern or t == dir then found = true; break end
  end
  if not found then
    local sep = (content == "" or content:sub(-1) == "\n") and "" or "\n"
    write_file(gi_path, content .. sep .. pattern .. "\n")
  end
end

M._git = git
M._now_iso = now_iso

return M
