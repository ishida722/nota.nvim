local M = {}

function M.show(root, comments)
  local items = {}
  for _, c in ipairs(comments) do
    table.insert(items, {
      filename = root .. "/" .. c.file,
      lnum = c.line,
      col = 1,
      text = c.comment,
    })
  end
  vim.fn.setqflist({}, " ", { title = "nota comments", items = items })
  vim.cmd("copen")
end

return M
