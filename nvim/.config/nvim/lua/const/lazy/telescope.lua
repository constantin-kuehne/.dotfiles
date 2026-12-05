return {
    "nvim-telescope/telescope.nvim",
    dependencies = {
        "echasnovski/mini.icons",
        { 'nvim-telescope/telescope-fzf-native.nvim', build = 'make' }
    },
    config = function()
        local telescope = require("telescope")
        local actions = require("telescope.actions")
        local action_state = require("telescope.actions.state")

        telescope.setup({
            defaults = require('telescope.themes').get_ivy({
                file_ignore_patterns = { ".git/", "venv", "__pycache__", "wandb" },
            }),
            extensions = {
                fzf = {
                    fuzzy = true,                   -- false will only do exact matching
                    override_generic_sorter = true, -- override the generic sorter
                    override_file_sorter = true,    -- override the file sorter
                    case_mode = "smart_case",       -- or "ignore_case" or "respect_case"
                    -- the default case_mode is "smart_case"
                }
            }
        })

        telescope.load_extension("fzf")
    end
}
