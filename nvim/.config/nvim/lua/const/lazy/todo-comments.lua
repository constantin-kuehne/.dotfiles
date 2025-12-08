return {
    "folke/todo-comments.nvim",
    config = function()
        require("todo-comments").setup({})
        vim.keymap.set("n", "<leader>tt", function ()
            Snacks.picker.todo_comments()
        end, { desc = "Find TODO comments" })
        vim.keymap.set("n", "<leader>tl", "<cmd>TodoLocList<cr>")
    end
}
