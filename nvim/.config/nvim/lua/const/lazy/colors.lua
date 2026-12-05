function ColorMyPencils(color)
    color = color or "tokyonight"
    vim.cmd.colorscheme(color)

    -- vim.api.nvim_set_hl(0, "Normal", {
    --     bg = "none"
    -- })
    -- vim.api.nvim_set_hl(0, "NormalFloat", {
    --     bg = "none"
    -- })
end


local config = {
    { "erikbackman/brightburn.vim", priority = 1000 },
    {
        "ellisonleao/gruvbox.nvim",
        priority = 2000,
        name = "gruvbox",
        config = function()
            require("gruvbox").setup({
                overrides = {
                    SignColumn = {
                        bg = "NONE"
                    },

                    CursorLineNR = {
                        bg = "NONE"
                    },
                    Normal = {
                        bg = "NONE"
                    },

                    GruvboxRedSign = {
                        bg = "NONE"
                    },
                    GruvboxGreenSign = {
                        bg = "NONE"
                    },
                    GruvboxYellowSign = {
                        bg = "NONE"
                    },
                    GruvboxBlueSign = {
                        bg = "NONE"
                    },
                    GruvboxPurpleSign = {
                        bg = "NONE"
                    },
                    GruvboxAquaSign = {
                        bg = "NONE"
                    },
                    GruvboxOrangeSign = {
                        bg = "NONE"
                    }
                }
            })
        end
    },
    {
        "folke/tokyonight.nvim",
        lazy = false,
        priority = 1000,
        name = "tokyonight",
        config = function()
            require("tokyonight").setup({
                -- your configuration comes here
                -- or leave it empty to use the default settings
                style = "night",   -- The theme comes in three styles, `storm`, `moon`, a darker variant `night` and `day`
                transparent = true -- Enable this to disable setting the background color
            })
        end
    },
    {
        "rose-pine/neovim",
        name = "rose-pine",
        priority = 1000,
        config = function()
            require('rose-pine').setup({
                disable_background = true,
                styles = {
                    italic = false
                }
            })
        end

    },
    {
        "catppuccin/nvim",
        name = "catppuccin",
        priority = 1000,
        config = function()
            require("catppuccin").setup({
                transparent_background = true
            })
        end
    },
    {
        -- Light side of colors/system.lua.
        "miikanissi/modus-themes.nvim",
        name = "modus",
        priority = 1000,
    },
    {
        "rebelot/kanagawa.nvim",
        priority = 2000,
        name = "kanagawa",
        opts = {
            overrides = function(colors)
                local theme = colors.theme
                local makeDiagnosticColor = function(color)
                    local c = require("kanagawa.lib.color")
                    return { fg = color, bg = c(color):blend(theme.ui.bg, 0.95):to_hex() }
                end
                return {
                    NormalFloat                = { bg = "none" },
                    FloatBorder                = { bg = "none" },
                    FloatTitle                 = { bg = "none" },

                    -- Save an hlgroup with dark background and dimmed foreground
                    -- so that you can use it where your still want darker windows.
                    -- E.g.: autocmd TermOpen * setlocal winhighlight=Normal:NormalDark
                    NormalDark                 = { fg = theme.ui.fg_dim, bg = theme.ui.bg_m3 },

                    -- Popular plugins that open floats will link to NormalFloat by default;
                    -- set their background accordingly if you wish to keep them dark and borderless
                    LazyNormal                 = { bg = theme.ui.bg_m3, fg = theme.ui.fg_dim },
                    MasonNormal                = { bg = theme.ui.bg_m3, fg = theme.ui.fg_dim },
                    TelescopeTitle             = { fg = theme.ui.special, bold = true },
                    TelescopePromptNormal      = { bg = theme.ui.bg_p1 },
                    TelescopePromptBorder      = { fg = theme.ui.bg_p1, bg = theme.ui.bg_p1 },
                    TelescopeResultsNormal     = { fg = theme.ui.fg_dim, bg = theme.ui.bg_m1 },
                    TelescopeResultsBorder     = { fg = theme.ui.bg_m1, bg = theme.ui.bg_m1 },
                    TelescopePreviewNormal     = { bg = theme.ui.bg_dim },
                    TelescopePreviewBorder     = { bg = theme.ui.bg_dim, fg = theme.ui.bg_dim },

                    DiagnosticVirtualTextHint  = makeDiagnosticColor(theme.diag.hint),
                    DiagnosticVirtualTextInfo  = makeDiagnosticColor(theme.diag.info),
                    DiagnosticVirtualTextWarn  = makeDiagnosticColor(theme.diag.warning),
                    DiagnosticVirtualTextError = makeDiagnosticColor(theme.diag.error),
                }
            end,
            colors = {
                theme = {
                    all = {
                        ui = {
                            bg_gutter = "none"
                        }
                    }
                }
            }
        },
        config = function(_, opts)
            require("kanagawa").setup(opts)
            -- Kanagawa wave when dark, Modus operandi when light, following
            -- macOS; see colors/system.lua.
            ColorMyPencils("system")
        end,
    }
}

return config
