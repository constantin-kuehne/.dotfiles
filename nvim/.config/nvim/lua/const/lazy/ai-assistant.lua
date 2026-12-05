return {
    {
        "MeanderingProgrammer/render-markdown.nvim",
        -- enabled = function()
        --     local function is_obsidian_vault()
        --         local path = vim.fn.getcwd()
        --         local stat = vim.loop.fs_stat(path .. "/.obsidian")
        --         return stat and stat.type == "directory"
        --     end

        --     return not is_obsidian_vault()
        -- end,
        cond = function()
            return not vim.g.remote_neovim_host
        end,
        opts = {
            file_types = { "markdown", "Avante", "codecompanion" },
            code = {
                style = "full",
                border = "thin"
            },
            bullet = {
                enabled = false
            },
            checkbox = {
                enabled = true,
                custom = {
                    todo = { raw = '[-]', rendered = '󰥔 ', highlight = 'RenderMarkdownTodo', scope_highlight = nil },
                    tilde = { raw = "[~]", rendered = "󰰱 ", highlight = "obsidiantilde", scope_highlight = nil },
                    important = { raw = "[!]", rendered = " ", highlight = "obsidianimportant", scope_highlight = nil },
                    error = { raw = "[>]", rendered = " ", highlight = "obsidianrightarrow", scope_highlight = nil },
                },
            },
            win_options = {
                conceallevel = {
                    default = 2,
                    rendered = 2
                }
            },
            ignore = function(bufnr)
                local function is_buf_in_floating_win(bufnr)
                    for _, win in ipairs(vim.api.nvim_list_wins()) do
                        if vim.api.nvim_win_get_buf(win) == bufnr then
                            local config = vim.api.nvim_win_get_config(win)
                            local is_correct_ft = vim.bo[bufnr].filetype == "markdown"
                            if config.relative == "win" and is_correct_ft then
                                return true
                            end
                        end
                    end
                    return false
                end
                return is_buf_in_floating_win(bufnr) or is_obsidian_vault()
            end,
        },
        ft = { "markdown", "Avante", "codecompanion" },
        config = function(_, opts)
            require("render-markdown").setup(opts)
            vim.api.nvim_set_hl(0, '@markup.strong', { link = 'Function' })
            vim.api.nvim_set_hl(0, '@markup.italic', { link = 'Keyword' })
        end,
    },
    {
        -- "zbirenbaum/copilot-cmp",
        "zbirenbaum/copilot.lua",
        cond = function()
            return not vim.g.remote_neovim_host
        end,
        lazy = false,
        -- dependencies = { { "zbirenbaum/copilot.lua", lazy = false } },
        dependencies = {
            {
                "copilotlsp-nvim/copilot-lsp",
                init = function()
                    vim.g.copilot_nes_debounce = 10
                end
            }
        },
        enabled = true,
        cmd = "Copilot",
        event = "InsertEnter",
        config = function()
            require("copilot").setup({
                suggestion = {
                    enabled = true,
                    auto_trigger = true,
                    hide_during_completion = true,
                    keymap = {
                        accept = "<C-l>",
                        accept_word = false,
                        accept_line = false,
                        next = "<C-j>",
                        prev = "<C-k>",
                        dismiss = "<C-d>",
                    }
                },
                panel = { enabled = true, auto_refresh = true, layout = { position = "right", ratio = 0.3 } },
                nes = {
                    enabled = false,
                    auto_trigger = true,
                    keymap = {
                        accept_and_goto = "<leader>n",
                        accept = false,
                        dismiss = "<ESC>",
                    },
                },
                server_opts_overrides = {
                    settings = {
                        telemetry = {
                            telemetryLevel = "off",
                        },
                    },
                },
            })

            -- local function is_online()
            --     local handle = io.popen("ping -c 1 api.github.com >/dev/null 2>&1 && echo 1 || echo 0")
            --     if not handle then
            --         return false
            --     end
            --     local result = handle:read("*a")
            --     handle:close()
            --     return tonumber(result) == 1
            -- end

            -- vim.api.nvim_create_autocmd("FocusLost", {
            --     callback = function()
            --         if not is_online() then
            --             local plugin_name = "copilot.lua"
            --             require("lazy.core.loader").disable_rtp_plugin(plugin_name)
            --             vim.notify("Unloaded " .. plugin_name .. " due to no internet", vim.log.levels.WARN)
            --         end
            --     end
            -- })

            -- vim.api.nvim_create_autocmd("FocusGained", {
            --     callback = function()
            --         local plugin_name = "copilot.lua"
            --         if is_online() and not require("lazy.core.config").plugins[plugin_name]._.loaded then
            --             vim.cmd("Lazy load " .. plugin_name)
            --             vim.notify("Reloaded " .. plugin_name .. " after regaining internet", vim.log.levels.INFO)
            --         end
            --     end
            -- })
        end,
    },
    {
        "yetone/avante.nvim",
        event = "VeryLazy",
        cond = function()
            return not vim.g.remote_neovim_host
        end,
        enabled = false,
        version = false, -- set this if you want to always pull the latest change
        -- if you want to build from source then do `make BUILD_FROM_SOURCE=true`
        build = "make",
        -- build = "powershell -ExecutionPolicy Bypass -File Build.ps1 -BuildFromSource false" -- for windows
        dependencies = {
            "nvim-lua/plenary.nvim",
            "MunifTanjim/nui.nvim",
            --- The below dependencies are optional,
            "hrsh7th/nvim-cmp", -- autocompletion for avante commands and mentions
            -- "nvim-tree/nvim-web-devicons", -- or echasnovski/mini.icons
            "echasnovski/mini.icons",
            "zbirenbaum/copilot.lua", -- for providers='copilot'
            "folke/snacks.nvim",
            {
                -- support for image pasting
                "HakonHarnes/img-clip.nvim",
                event = "VeryLazy",
                enabled = false,
                opts = {
                    -- recommended settings
                    default = {
                        embed_image_as_base64 = false,
                        prompt_for_file_name = false,
                        drag_and_drop = {
                            insert_mode = true,
                        },
                    },
                },
            },
        },
        ---@module "avante"
        ---@type avante.Config
        opts = {
            input = {
                provider = "snacks",
            },
            selector = {
                provider = "snacks",
            },
            provider = "copilot",
            behaviour = {
                auto_suggestions = false
            },
            windows = {
                ask = {
                    start_insert = false,
                }
            },
            providers = {
                copilot = {
                    endpoint = "https://api.githubcopilot.com",
                    proxy = nil,            -- [protocol://]host[:port] Use this proxy
                    allow_insecure = false, -- Allow insecure server connections
                    timeout = 30000,        -- Timeout in milliseconds
                    extra_request_body = {
                        temperature = 0,
                        max_tokens = 1000000,
                    }
                },
            }
        }
    },
}
