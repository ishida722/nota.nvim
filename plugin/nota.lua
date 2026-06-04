if vim.g.loaded_nota == 1 then return end
vim.g.loaded_nota = 1

local function lazy(name)
  return function(...) return require("nota")[name](...) end
end

vim.api.nvim_create_user_command("Nota", function(opts)
  require("nota").add(opts.args)
end, { nargs = "*", desc = "Add or replace a comment on the cursor line" })

vim.api.nvim_create_user_command("NotaEdit", lazy("edit"),
  { desc = "Edit the comment on the cursor line" })

vim.api.nvim_create_user_command("NotaDelete", lazy("delete"),
  { desc = "Delete the comment on the cursor line" })

vim.api.nvim_create_user_command("NotaList", lazy("list"),
  { desc = "Show all comments for the current commit in the quickfix list" })

vim.api.nvim_create_user_command("NotaSubmit", lazy("submit"),
  { desc = "Build a prompt from comments and copy it to the clipboard" })
