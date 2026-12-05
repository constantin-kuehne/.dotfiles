if is_obsidian_vault() then
    vim.opt_local.conceallevel = 2
    vim.opt_local.tabstop = 2
    vim.opt_local.softtabstop = 2
    vim.opt_local.shiftwidth = 2
end

vim.fn.matchadd("Number", [[@ \d\{4}-\d\d-\d\d|]])
