function is_obsidian_vault()
    local path = vim.fn.getcwd()
    local stat = vim.loop.fs_stat(path .. "/.obsidian")
    return stat and stat.type == "directory"
end

return {
    {
        "obsidian-nvim/obsidian.nvim",
        version = "*", -- recommended, use latest release instead of latest commit
        lazy = true,
        ft = "markdown",
        -- Replace the above line with this if you only want to load obsidian.nvim for markdown files in your vault:
        event = {
            --     -- If you want to use the home shortcut '~' here you need to call 'vim.fn.expand'.
            --     -- E.g. "BufReadPre " .. vim.fn.expand "~" .. "/my-vault/*.md"
            --     -- refer to `:h file-pattern` for more examples
            "BufReadPre **/*.md",
            "BufNewFile **/*.md",
            "BufReadPre **/*.md",
            --     "BufReadPre /Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/StudyObsidian/*.md",
            --     "BufNewFile /Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/StudyObsidian/*.md",
            --     "BufReadPre /Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/StudyObsidian/**/*.md",
            --     "BufNewFile /Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/StudyObsidian/**/*.md",
            --     "BufReadPre /Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/Notes/Notes/*.md",
            --     "BufNewFile /Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/Notes/Notes/*.md",
            --     "BufReadPre /Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/Notes/Notes/**/*.md",
            --     "BufNewFile /Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/Notes/Notes/**/*.md",
            --     "BufNewFile /Users/constantinkuehne/Library/Mobile Documents/iCloud~md~obsidian/Documents/**/*.md",
            --     "BufReadPre /Users/constantinkuehne/Library/Mobile Documents/iCloud~md~obsidian/Documents/**/*.md",
            --     "BufReadPre oil:///Users/constantinkuehne/Library/Mobile Documents/iCloud~md~obsidian/Documents/Notes/",
        },
        -- cond = function()
        --     return is_obsidian_vault()
        -- end,
        dependencies = {
            -- Required.
            "nvim-lua/plenary.nvim",

            -- see below for full list of optional dependencies 👇
        },
        ---@module 'obsidian'
        ---@type obsidian.config
        opts = {
            legacy_commands = false,
            daily_notes = {
                folder = "dailies",
                date_format = "%Y-%m-%d",
                default_tags = { "daily-notes" },
                template = nil
            },
            ui = {
                enable = true,
                conceallevel = 2
            },
            workspaces = {
                {
                    name = "study",
                    path = "/Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/StudyObsidian",
                },
                {
                    name = "old_notes",
                    path = "/Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/Notes/Notes",
                },
                {
                    name = "notes",
                    path = "/Users/constantinkuehne/Library/Mobile Documents/iCloud~md~obsidian/Documents/Notes",
                    overrides = {
                        daily_notes = { folder = "01_dailies" },
                        templates = {
                            folder = "templates",
                            customizations = {
                                email       = { notes_subdir = "02_emails" },
                                email_de    = { notes_subdir = "02_emails" },
                                meeting     = { notes_subdir = "05_master_thesis" },
                                application = { notes_subdir = "03_future/01_application_notes" },
                                topic       = { notes_subdir = "04_research/topics" },
                            },
                        },
                    },
                },
                {
                    name = "master_thesis",
                    path =
                    "/Users/constantinkuehne/Library/CloudStorage/OneDrive-Personal/Uni/Master/Semester5/Masterarbeit/MasterThesisNotes"
                }
            },
            picker = {
                name = "snacks.picker"
            },
            link = {
                auto_update = true
            }
        },
        config = function(_, opts)
            opts.note_id_func = require("obsidian.builtin").title_id
            require("obsidian").setup(opts)

            vim.keymap.set("n", "<leader>of", "<cmd>Obsidian quick_switch<CR>", { desc = "Quick Switch" })
            vim.keymap.set("n", "<leader>od", "<cmd>Obsidian today<CR>", { desc = "Open Daily Note" })
            vim.keymap.set("n", "<leader>ot", "<cmd>Obsidian template<CR>", { desc = "Insert Template" })
            vim.keymap.set("n", "<leader>ol", "<cmd>Obsidian follow_link<CR>", { desc = "Follow Link" })

            vim.keymap.set("n", "<leader>n", "<cmd>edit " .. vim.env.NOTES_PATH .. "/ToDos.md<CR>",
                { desc = "Open ToDos.md" })

            vim.api.nvim_create_autocmd({ "BufEnter", "BufWinEnter" }, {
                pattern = "*.md",
                callback = function()
                    if is_obsidian_vault() then
                        vim.opt_local.conceallevel = 2
                        vim.opt_local.tabstop = 2
                        vim.opt_local.softtabstop = 2
                        vim.opt_local.shiftwidth = 2
                        return
                    end
                end,
            })
        end,
    },
    {
        "NFrid/due.nvim",
        config = function()
            local date_pattern = '(%d%d)%-(%d%d)'                    -- m, d
            local datetime_pattern = date_pattern .. ' (%d+):(%d%d)' -- m, d, h, min
            local fulldatetime_pattern = '(%d%d%d%d)%-' .. datetime_pattern
            require('due_nvim').setup({
                prescript = 'due: ',      -- prescript to due data
                prescript_hi = 'Comment', -- highlight group of it
                due_hi = 'String',        -- highlight group of the data itself
                ft = '*.md',              -- filename template to apply aucmds :)
                today = 'TODAY',          -- text for today's due
                today_hi = 'Character',   -- highlight group of today's due
                overdue = 'OVERDUE',      -- text for overdued
                overdue_hi = 'Error',     -- highlight group of overdued
                date_hi = 'Number',       -- highlight group of date string
                pattern_start = '@ ',     -- start for a date string pattern
                pattern_end = '|',        -- end for a date string pattern
                -- lua patterns: in brackets are 'groups of data', their order is described
                -- accordingly. More about lua patterns: https://www.lua.org/pil/20.2.html
                date_pattern = date_pattern,                                -- m, d
                datetime_pattern = datetime_pattern,
                datetime12_pattern = datetime_pattern .. ' (%a%a)',         -- m, d, h, min, am/pm
                fulldate_pattern = '(%d%d%d%d)%-' .. date_pattern,          -- y, m, d
                fulldatetime_pattern = fulldatetime_pattern,                -- y, m, d, h, min
                fulldatetime12_pattern = fulldatetime_pattern .. ' (%a%a)', -- y, m, d, h, min, am/pm
            })
        end
    },
}
