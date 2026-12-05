local python_formatter = {
    "ruff",
}
return {
    {
        "jay-babu/mason-null-ls.nvim",
        event = { "BufReadPre", "BufNewFile" },
        dependencies = { "mason-org/mason.nvim", "nvimtools/none-ls.nvim", "nvimtools/none-ls-extras.nvim", "ThePrimeagen/refactoring.nvim" },
        config = function()
            local null_ls = require("null-ls")

            local formatter = { "prettierd" }
            vim.list_extend(formatter, python_formatter)

            require("mason-null-ls").setup({
                ensure_installed = formatter,
                automatic_installation = false,
                handlers = {
                    -- ["black"] = function()
                    --     null_ls.register(null_ls.builtins.formatting.black.with({
                    --         extra_args = { "--fast" }
                    --     }))
                    -- end,
                    ["clang_format"] = function()
                        null_ls.register(null_ls.builtins.formatting.clang_format.with({
                            extra_args = { "--style=file" }
                        }))
                    end,
                },
            })

            null_ls.setup({
                sources = {
                    null_ls.builtins.code_actions.refactoring
                }
            })
        end,
    },
    {
        'stevearc/conform.nvim',
        enabled = false,
        config = function()
            require('conform').setup {
                notify_on_error = true,
                formatters_by_ft = {
                    quarto = { 'injected' },
                    markdown = { 'injected' },
                }
            }
            require("conform").formatters.injected = {
                options = {
                    ignore_errors = false,
                    lang_to_ft = {
                        python = "python",
                    },
                    lang_to_ext = {
                        bash = "sh",
                        c_sharp = "cs",
                        elixir = "exs",
                        javascript = "js",
                        julia = "jl",
                        latex = "tex",
                        markdown = "md",
                        python = "py",
                        ruby = "rb",
                        rust = "rs",
                        teal = "tl",
                        typescript = "ts",
                    },
                },
            }
        end,
    },
}
