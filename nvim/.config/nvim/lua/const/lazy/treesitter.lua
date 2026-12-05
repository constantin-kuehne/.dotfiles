return {
    "nvim-treesitter/nvim-treesitter",
    build = ":TSUpdate",
    branch = "main",
    lazy = false,
    enabled = true,
    dependencies = { "nvim-treesitter/nvim-treesitter-context",
        {
            "nvim-treesitter/nvim-treesitter-textobjects",
            branch = "main",
            config = function()
                require("nvim-treesitter-textobjects").setup({
                    select = {
                        lookahead = true, -- you can change this if you want
                    },
                })
                vim.keymap.set({ "n" }, "]b", function()
                        require("nvim-treesitter-textobjects.move").goto_next_start("@code_cell.inner")
                    end,
                    { noremap = true, silent = true, desc = "Next code block start" }
                )
                vim.keymap.set({ "n" }, "[b", function()
                        require("nvim-treesitter-textobjects.move").goto_previous_start("@code_cell.inner")
                    end,
                    { noremap = true, silent = true, desc = "Previous code block start" }
                )
                vim.keymap.set({ "n" }, "]B", function()
                        require("nvim-treesitter-textobjects.move").goto_next_end("@code_cell.outer")
                    end,
                    { noremap = true, silent = true, desc = "Next code block end" }
                )
                vim.keymap.set({ "n" }, "[B", function()
                        require("nvim-treesitter-textobjects.move").goto_previous_end("@code_cell.outer")
                    end,
                    { noremap = true, silent = true, desc = "Previous code block end" }
                )
                vim.keymap.set({ "n" }, "<leader>sbl", function()
                        require("nvim-treesitter-textobjects.swap").swap_next("@code_cell.outer")
                    end,
                    { noremap = true, silent = true, desc = "Swap next code block" }
                )
                vim.keymap.set({ "n" }, "<leader>sbh", function()
                        require("nvim-treesitter-textobjects.swap").swap_previous("@code_cell.outer")
                    end,
                    { noremap = true, silent = true, desc = "Swap previous code block" }
                )

                vim.keymap.set({ "v", "o" }, "ib", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@code_cell.inner")
                    end,
                    { noremap = true, silent = true, desc = "Select inner code block" }
                )
                vim.keymap.set({ "v", "o" }, "ab", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@code_cell.outer")
                    end,
                    { noremap = true, silent = true, desc = "Select around code block" }
                )
                vim.keymap.set({ "v", "o" }, "af", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@function.outer")
                    end,
                    { noremap = true, silent = true, desc = "Select around function" }
                )
                vim.keymap.set({ "v", "o" }, "if", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@function.inner")
                    end,
                    { noremap = true, silent = true, desc = "Select inner function" }
                )
                vim.keymap.set({ "v", "o" }, "ac", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@class.outer")
                    end,
                    { noremap = true, silent = true, desc = "Select around class" }
                )
                vim.keymap.set({ "v", "o" }, "ic", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@class.inner")
                    end,
                    { noremap = true, silent = true, desc = "Select inner class" }
                )
                vim.keymap.set({ "v", "o" }, "al", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@outer loop")
                    end,
                    { noremap = true, silent = true, desc = "Select around loop" }
                )
                vim.keymap.set({ "v", "o" }, "il", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@inner loop")
                    end,
                    { noremap = true, silent = true, desc = "Select inner loop" }
                )
                vim.keymap.set({ "v", "o" }, "as", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@outer statement")
                    end,
                    { noremap = true, silent = true, desc = "Select around statement" }
                )
                vim.keymap.set({ "v", "o" }, "ad", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@outer conditional")
                    end,
                    { noremap = true, silent = true, desc = "Select around conditional" }
                )
                vim.keymap.set({ "v", "o" }, "id", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@inner conditional")
                    end,
                    { noremap = true, silent = true, desc = "Select inner conditional" }
                )
                vim.keymap.set({ "v", "o" }, "a#", function()
                        require("nvim-treesitter-textobjects.select").select_textobject("@outer comment")
                    end,
                    { noremap = true, silent = true, desc = "Select around comment" }
                )
            end
        }
        --
    },
    config = function()
        require("nvim-treesitter").setup()
        local ensure_installed = { "python", "lua", "json", "csv", "bash", "yaml", "toml",
            "vim", "vimdoc", "query", "markdown", "markdown_inline", "latex"}

        require("nvim-treesitter").install(ensure_installed)
        require("treesitter-context").setup({
            enable = true,
        })
        local parsers = vim.api.nvim_get_runtime_file('parser/*.so', true)
        local filetypes = vim.tbl_map(function(p)
            return vim.fn.fnamemodify(p, ':t:r')
        end, parsers)

        vim.api.nvim_create_autocmd('FileType', {
            pattern = filetypes,
            callback = function(args)
                vim.treesitter.start(args.buf)

                vim.wo[0][0].foldmethod = 'expr'
                vim.wo[0][0].foldexpr = 'v:lua.vim.treesitter.foldexpr()'

                vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
            end,
        })

        -- vim.api.nvim_create_autocmd('FileType', {
        --     pattern = ensure_installed,
        --     callback = function()
        --         vim.treesitter.start()

        --         vim.wo[0][0].foldexpr = 'v:lua.vim.treesitter.foldexpr()'
        --         vim.wo[0][0].foldmethod = 'expr'
        --         vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        --     end,
        -- })
    end

}
