local git = require("nota.git")
local config = require("nota.config")
local comment = require("nota.comment")
local quickfix = require("nota.quickfix")
local prompt = require("nota.prompt")

local M = {}

local state = {
  user_opts = nil,
  cfg = nil,
  root = nil,
  commit = nil,
  ns_sign = nil,
  ns_virt = nil,
  initialized = false,
}

local SIGN_TEXT = "▶"
local SIGN_HL = "NotaSign"
local VIRT_HL = "NotaVirtualText"

-- Lazily resolve git root / commit / config. Returns nil if not in a git repo.
local function ensure_context()
  local cwd = vim.fn.getcwd()
  local root = git.root(cwd)
  if not root then return nil end
  if state.root ~= root then
    state.root = root
    state.cfg = config.load(root, state.user_opts)
    comment.init_storage(root, state.cfg.dir)
  end
  state.commit = git.short_head(root)
  if not state.commit then return nil end
  return state
end

local function notify_warn(msg)
  vim.notify("nota: " .. msg, vim.log.levels.WARN)
end

local function current_file_rel()
  local ctx = ensure_context()
  if not ctx then return nil, nil end
  local abs = vim.api.nvim_buf_get_name(0)
  if abs == "" then return ctx, nil end
  local rel = git.relative(ctx.root, abs)
  return ctx, rel
end

-- Refresh signs on a buffer based on the current commit's comments.
local function refresh_buffer(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not state.ns_sign then return end
  vim.api.nvim_buf_clear_namespace(bufnr, state.ns_sign, 0, -1)
  local ctx = ensure_context()
  if not ctx then return end
  local abs = vim.api.nvim_buf_get_name(bufnr)
  if abs == "" then return end
  local rel = git.relative(ctx.root, abs)
  if not rel then return end
  local entries = comment.for_file(ctx.root, ctx.cfg.dir, ctx.commit, rel)
  local line_count = vim.api.nvim_buf_line_count(bufnr)
  for _, c in ipairs(entries) do
    if c.line >= 1 and c.line <= line_count then
      vim.api.nvim_buf_set_extmark(bufnr, state.ns_sign, c.line - 1, 0, {
        sign_text = SIGN_TEXT,
        sign_hl_group = SIGN_HL,
      })
    end
  end
end

-- Update the inline virtual text for the line under the cursor.
local function refresh_cursor_virt(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not state.ns_virt then return end
  vim.api.nvim_buf_clear_namespace(bufnr, state.ns_virt, 0, -1)
  local ctx = ensure_context()
  if not ctx then return end
  local abs = vim.api.nvim_buf_get_name(bufnr)
  if abs == "" then return end
  local rel = git.relative(ctx.root, abs)
  if not rel then return end
  local lnum = vim.api.nvim_win_get_cursor(0)[1]
  local entry = comment.find_by_line(ctx.root, ctx.cfg.dir, ctx.commit, rel, lnum)
  if not entry then return end
  vim.api.nvim_buf_set_extmark(bufnr, state.ns_virt, lnum - 1, 0, {
    virt_text = { { "  " .. entry.comment, VIRT_HL } },
    virt_text_pos = "eol",
    hl_mode = "combine",
  })
end

-- Commands ----------------------------------------------------------------

function M.add(text)
  local ctx, rel = current_file_rel()
  if not ctx then return notify_warn("not in a git repository") end
  if not rel then return notify_warn("current buffer is outside the git root") end
  if not text or text == "" then
    text = vim.fn.input("nota> ")
    if text == "" then return end
  end
  local lnum = vim.api.nvim_win_get_cursor(0)[1]
  local existing = comment.find_by_line(ctx.root, ctx.cfg.dir, ctx.commit, rel, lnum)
  if existing then
    comment.update(ctx.root, ctx.cfg.dir, ctx.commit, existing.id, text)
  else
    comment.add(ctx.root, ctx.cfg.dir, ctx.commit, rel, lnum, text)
  end
  refresh_buffer()
  refresh_cursor_virt()
end

function M.edit()
  local ctx, rel = current_file_rel()
  if not ctx then return notify_warn("not in a git repository") end
  if not rel then return notify_warn("current buffer is outside the git root") end
  local lnum = vim.api.nvim_win_get_cursor(0)[1]
  local existing = comment.find_by_line(ctx.root, ctx.cfg.dir, ctx.commit, rel, lnum)
  if not existing then return notify_warn("no comment on this line") end
  local text = vim.fn.input("nota edit> ", existing.comment)
  if text == "" then return end
  comment.update(ctx.root, ctx.cfg.dir, ctx.commit, existing.id, text)
  refresh_buffer()
  refresh_cursor_virt()
end

function M.delete()
  local ctx, rel = current_file_rel()
  if not ctx then return notify_warn("not in a git repository") end
  if not rel then return notify_warn("current buffer is outside the git root") end
  local lnum = vim.api.nvim_win_get_cursor(0)[1]
  local existing = comment.find_by_line(ctx.root, ctx.cfg.dir, ctx.commit, rel, lnum)
  if not existing then return notify_warn("no comment on this line") end
  comment.delete(ctx.root, ctx.cfg.dir, ctx.commit, existing.id)
  refresh_buffer()
  refresh_cursor_virt()
end

function M.list()
  local ctx = ensure_context()
  if not ctx then return notify_warn("not in a git repository") end
  local entries = comment.all(ctx.root, ctx.cfg.dir, ctx.commit)
  if #entries == 0 then return notify_warn("no comments for commit " .. ctx.commit) end
  quickfix.show(ctx.root, entries)
end

function M.submit()
  local ctx = ensure_context()
  if not ctx then return notify_warn("not in a git repository") end
  local entries = comment.all(ctx.root, ctx.cfg.dir, ctx.commit)
  if #entries == 0 then return notify_warn("no comments to submit") end
  local text = prompt.build(ctx.root, entries, ctx.cfg.context_lines)
  vim.fn.setreg("+", text)
  vim.fn.setreg('"', text)
  vim.notify("nota: copied prompt for " .. #entries .. " comment(s) to clipboard", vim.log.levels.INFO)
end

function M.refresh()
  refresh_buffer()
  refresh_cursor_virt()
end

-- Setup -------------------------------------------------------------------

function M.setup(opts)
  state.user_opts = opts or {}
  state.ns_sign = vim.api.nvim_create_namespace("nota_sign")
  state.ns_virt = vim.api.nvim_create_namespace("nota_virt")

  vim.api.nvim_set_hl(0, SIGN_HL, { default = true, link = "DiagnosticSignHint" })
  vim.api.nvim_set_hl(0, VIRT_HL, { default = true, link = "Comment" })

  -- Eager init so .local/ and .gitignore are set up on startup.
  ensure_context()

  local grp = vim.api.nvim_create_augroup("nota", { clear = true })
  vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost", "BufEnter" }, {
    group = grp,
    callback = function(args) refresh_buffer(args.buf) end,
  })
  vim.api.nvim_create_autocmd("CursorMoved", {
    group = grp,
    callback = function(args) refresh_cursor_virt(args.buf) end,
  })
  vim.api.nvim_create_autocmd("DirChanged", {
    group = grp,
    callback = function()
      state.root = nil
      ensure_context()
      refresh_buffer()
    end,
  })

  state.initialized = true
end

return M
