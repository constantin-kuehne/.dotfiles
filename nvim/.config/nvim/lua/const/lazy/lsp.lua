return {
    {
        "folke/lazydev.nvim",
        ft = "lua", -- only load on lua files
        opts = {
            library = {
                -- See the configuration section for more details
                -- Load luvit types when the `vim.uv` word is found
                { path = "${3rd}/luv/library", words = { "vim%.uv" } },
            },
        },
    },
    {
        "neovim/nvim-lspconfig",
        dependencies = {
            "mason-org/mason.nvim",
            "mason-org/mason-lspconfig.nvim",
            "zbirenbaum/copilot.lua",
            {
                'f3fora/nvim-texlabconfig',
                config = function(config)
                    local config = {
                        cache_activate = true,
                        cache_filetypes = { 'tex', 'bib' },
                        cache_root = vim.fn.stdpath('cache'),
                        reverse_search_start_cmd = function()
                            return true
                        end,
                        reverse_search_edit_cmd = vim.cmd.edit,
                        reverse_search_end_cmd = function()
                            return true
                        end,
                        file_permission_mode = 438,
                    }
                    require('texlabconfig').setup(config)
                end,
                ft = { 'tex', 'bib' },               -- Lazy-load on filetype
                build = 'go build -o ~/.local/bin/', -- Build command to compile the Go binary
                -- build = 'go build -o ~/.bin/' -- if e.g. ~/.bin/ is in $PATH
            },
            {
                "saghen/blink.cmp",
                enabled = false,
                version = 'v0.*',
                opts = {
                    -- 'default' for mappings similar to built-in completion
                    -- 'super-tab' for mappings similar to vscode (tab to accept, arrow keys to navigate)
                    -- 'enter' for mappings similar to 'super-tab' but with 'enter' to accept
                    -- see the "default configuration" section below for full documentation on how to define
                    -- your own keymap.
                    keymap = { preset = 'default' },
                    appearance = {
                        use_nvim_cmp_as_default = true,
                        nerd_font_variant = 'mono'
                    },
                    sources = {
                        default = { 'lsp', 'path', 'snippets', 'buffer' },
                    },
                    signature = { enabled = true }
                },
                opts_extend = { "sources.default" }
            },
            {
                "hrsh7th/nvim-cmp",
                enabled = true,
                dependencies = {
                    "hrsh7th/cmp-nvim-lsp",
                    "hrsh7th/cmp-buffer",
                    "hrsh7th/cmp-path",
                    "hrsh7th/cmp-cmdline",
                }
            },
            {
                "L3MON4D3/LuaSnip",
                enabled = true,
                build = "make install_jsregexp",
                dependencies = {
                    "saadparwaiz1/cmp_luasnip",
                    "rafamadriz/friendly-snippets",
                },
                config = function()
                    local luasnip_vscode = require("luasnip.loaders.from_vscode")
                    luasnip_vscode.lazy_load() -- for friendly snippets
                    luasnip_vscode.lazy_load({
                        paths = { "./snippets" },

                    })
                end,
            },
            -- "j-hui/fidget.nvim",
            "barreiroleo/ltex_extra.nvim"
        },
        config = function()
            local cmp = require("cmp")
            local cmp_lsp = require("cmp_nvim_lsp")
            local capabilities = vim.tbl_deep_extend(
                "force",
                {},
                vim.lsp.protocol.make_client_capabilities(),
                cmp_lsp.default_capabilities()
            )

            local on_attach = function(client, bufnr)
                if client.server_capabilities.inlayHintProvider then
                    vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
                end
            end

            vim.lsp.config("*", {
                capabilities = capabilities,
                on_attach = on_attach,
            })


            local ltex_languages = { "en-US", "en-GB", "de-DE" }
            -- ltex-ls only checks known language IDs ("latex", "bibtex", ...), but
            -- Neovim sends the filetype ("tex", "plaintex", "bib") by default
            local ltex_language_ids = { tex = "latex", plaintex = "latex", bib = "bibtex" }
            local ltex_filetypes = { "tex", "plaintex", "markdown" }

            local function patch_ltex_language(clients, lang)
                for _, client in ipairs(clients) do
                    client.config.settings.ltex = client.config.settings.ltex or {}
                    client.config.settings.ltex.language = lang

                    client:notify("workspace/didChangeConfiguration", {
                        settings = client.config.settings,
                    })
                end
            end

            local function start_ltex_language(lang)
                local client_id = vim.lsp.start({
                    name = "ltex",
                    cmd = { "ltex-ls" },
                    autostart = false,
                    capabilities = capabilities,
                    get_language_id = function(_, filetype)
                        return ltex_language_ids[filetype] or filetype
                    end,
                    on_attach = function(client, bufnr)
                        on_attach(client, bufnr)

                        require("ltex_extra").setup({
                            load_langs = ltex_languages,
                            init_check = true,
                            path = vim.fn.expand("~") .. "/.local/share/ltex",
                        })
                    end,
                    settings = {
                        ltex = {
                            language = lang or "en-US",
                        },
                    },
                })
                if not client_id then
                    return
                end

                -- Attach to all open and later opened LaTeX/Markdown buffers,
                -- not only the one :Ltex was started in (e.g. other chapter files)
                local function attach(bufnr)
                    if vim.tbl_contains(ltex_filetypes, vim.bo[bufnr].filetype) then
                        vim.lsp.buf_attach_client(bufnr, client_id)
                    end
                end
                for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
                    if vim.api.nvim_buf_is_loaded(bufnr) then
                        attach(bufnr)
                    end
                end
                vim.api.nvim_create_autocmd("FileType", {
                    group = vim.api.nvim_create_augroup("LtexAttach", { clear = true }),
                    pattern = ltex_filetypes,
                    callback = function(args)
                        if vim.lsp.get_client_by_id(client_id) then
                            attach(args.buf)
                        end
                    end,
                })
            end

            vim.api.nvim_create_user_command("Ltex", function(cmd)
                local clients = vim.lsp.get_clients({ name = "ltex" })
                if #clients == 0 then
                    start_ltex_language(cmd.fargs[1])
                else
                    patch_ltex_language(clients, cmd.fargs[1])
                end
            end, {
                nargs = "?",
                complete = function(_, line)
                    local l = vim.split(line, "%s")
                    return vim.tbl_filter(function(val)
                        return vim.startswith(val, l[#l])
                    end, ltex_languages)
                end
            })

            vim.api.nvim_create_user_command("LtexStart", function(opts)
                start_ltex_language(opts.fargs[1])
            end, {
                nargs = "?",
                complete = function(_, line)
                    local l = vim.split(line, "%s")
                    return vim.tbl_filter(function(val)
                        return vim.startswith(val, l[#l])
                    end, ltex_languages)
                end
            })

            vim.api.nvim_create_user_command("LtexLang", function(cmd)
                local clients = vim.lsp.get_clients({ name = "ltex" })
                patch_ltex_language(clients, cmd.fargs[1])
            end, {
                nargs = 1,
                complete = function(_, line)
                    local l = vim.split(line, "%s")
                    return vim.tbl_filter(function(val)
                        return vim.startswith(val, l[#l])
                    end, ltex_languages)
                end
            })

            vim.lsp.config["ty"] = {
                capabilities = capabilities,
                on_attach = on_attach,
            }

            vim.lsp.config["basedpyright"] = {
                capabilities = capabilities,
                on_attach = on_attach,
                settings = {
                    python = {
                        pythonPath = "python",
                    },
                    basedpyright = {
                        analysis = {
                            typeCheckingMode = "basic",
                            diagnosticMode = "openFilesOnly",
                            autoSearchPaths = true,
                            autoImportCompletions = true,
                            inlayHints = {
                                variableTypes = true,
                                callArgumentNames = true,
                                functionReturnTypes = true,
                                genericTypes = true,
                            },
                            diagnosticSeverityOverrides = {
                                reportUnusedExpression = "none",
                            },
                        },
                    },
                }
            }

            local function texlab_build()
                local params = {
                    textDocument = { uri = vim.uri_from_bufnr(0) },
                }
                vim.lsp.buf_request(0, 'textDocument/build', params, function(err, result)
                    if err then end
                end)
            end

            vim.api.nvim_create_user_command("TexlabBuild", texlab_build, {})

            local function texlab_preview()
                local pos = vim.api.nvim_win_get_cursor(0)
                local params = {
                    textDocument = { uri = vim.uri_from_bufnr(0) },
                    position = { line = pos[1] - 1, character = pos[2] },
                }
                vim.lsp.buf_request(0, 'textDocument/forwardSearch', params, function(err, _)
                    if err then end
                end)
            end

            vim.api.nvim_create_user_command("TexlabPreview", texlab_preview, {})

            local function texlab_forward_search()
                local pos = vim.api.nvim_win_get_cursor(0)
                local params = {
                    textDocument = { uri = vim.uri_from_bufnr(0) },
                    position = { line = pos[1] - 1, character = pos[2] },
                }
                vim.lsp.buf_request(0, 'textDocument/forwardSearch', params, function(err, result)
                    if err then end
                end)
            end

            -- Create a user command to trigger forward search from
            vim.api.nvim_create_user_command("TexlabForwardSearch", texlab_forward_search, {})

            vim.lsp.config["texlab"] = {
                capabilities = capabilities,
                on_attach = on_attach,
                settings = {
                    texlab = {
                        forwardSearch = {
                            executable = "sioyek",
                            args = {
                                "--reuse-window",
                                "--execute-command",
                                "toggle_synctex", -- Open Sioyek in synctex mode.
                                "--inverse-search",
                                'nvim-texlabconfig -file "%%%1" -line "%%%2" -server ' ..
                                vim.v.servername .. ' -cache_root ' .. vim.fn.stdpath('cache'),
                                "--forward-search-file",
                                "%f",
                                "--forward-search-line",
                                "%l",
                                "%p",
                            }
                        },
                        bibtexFormatter = "texlab",
                        build = {
                            -- args = { "-pdflua", "-pvc", "-bibtex", "-auxdir=./AUX", "-interaction=nonstopmode", "-synctex=1", "%f" },
                            args = {
                                "-pdflua",
                                "-pvc",
                                "-bibtex",
                                "-auxdir=./.latexbuild",
                                "-interaction=nonstopmode",
                                "-synctex=1",
                                "%f",
                            },
                            executable = "latexmk",
                            auxDirectory = "./.latexbuild",
                            logDirectory = "./.latexbuild",
                            pdfDirectory = "./.latexbuild",
                            forwardSearchAfter = true,
                            onSave = false,
                        },
                        chktex = {
                            onEdit = false,
                            onOpenAndSave = false,
                        },
                        diagnosticsDelay = 200,
                        formatterLineLength = 80,
                        latexFormatter = "latexindent",
                        latexindent = {
                            modifyLineBreaks = false,
                        },
                    },
                },
            }

            vim.lsp.config["julials"] = {
                capabilities = (function()
                    local capabilities = vim.lsp.protocol.make_client_capabilities()
                    capabilities.textDocument.completion.completionItem.snippetSupport = true
                    capabilities.textDocument.completion.completionItem.preselectSupport = true
                    capabilities.textDocument.completion.completionItem.tagSupport = { valueSet = { 1 } }
                    capabilities.textDocument.completion.completionItem.deprecatedSupport = true
                    capabilities.textDocument.completion.completionItem.insertReplaceSupport = true
                    capabilities.textDocument.completion.completionItem.labelDetailsSupport = true
                    capabilities.textDocument.completion.completionItem.commitCharactersSupport = true
                    capabilities.textDocument.completion.completionItem.resolveSupport = {
                        properties = { "documentation", "detail", "additionalTextEdits" },
                    }
                    capabilities.textDocument.completion.completionItem.documentationFormat = { "markdown" }
                    capabilities.textDocument.codeAction = {
                        dynamicRegistration = true,
                        codeActionLiteralSupport = {
                            codeActionKind = {
                                valueSet = (function()
                                    local res = vim.tbl_values(vim.lsp.protocol.CodeActionKind)
                                    table.sort(res)
                                    return res
                                end)(),
                            },
                        },
                    }
                    return capabilities
                end)(),
                on_attach = function(client, bufnr)
                    vim.api.nvim_set_option_value("omnifunc", "v:lua.vim.lsp.omnifunc", { buf = bufnr })
                end,
                on_new_config = function(new_config, _)
                    local julia = vim.fn.expand("~/.julia/environments/nvim-lspconfig/bin/julia")
                    if (vim.loop.fs_stat(julia) or {}).type == 'file' then
                        new_config.cmd[1] = julia
                    end
                end,
            }

            vim.lsp.config["lua_ls"] = {
                capabilities = capabilities,
                on_attach = on_attach,
                on_init = function(client)
                    if client.workspace_folders then
                        local path = client.workspace_folders[1].name
                        if
                            path ~= vim.fn.stdpath('config')
                            and (vim.uv.fs_stat(path .. '/.luarc.json') or vim.uv.fs_stat(path .. '/.luarc.jsonc'))
                        then
                            return
                        end
                    end

                    client.config.settings.Lua = vim.tbl_deep_extend('force', client.config.settings.Lua, {
                        runtime = {
                            -- Tell the language server which version of Lua you're using (most
                            -- likely LuaJIT in the case of Neovim)
                            version = 'LuaJIT',
                            -- Tell the language server how to find Lua modules same way as Neovim
                            -- (see `:h lua-module-load`)
                            path = {
                                'lua/?.lua',
                                'lua/?/init.lua',
                            },
                            telemetry = {
                                enable = false,
                            },
                        },
                        -- Make the server aware of Neovim runtime files
                        workspace = {
                            checkThirdParty = false,
                            library = {
                                vim.env.VIMRUNTIME,
                                -- For LSP Settings Type Annotations: https://github.com/neovim/nvim-lspconfig#lsp-settings-type-annotations
                                vim.api.nvim_get_runtime_file("lua/lspconfig", false)[1],
                                -- vim.api.nvim_get_runtime_file('', true),
                            },
                            -- Or pull in all of 'runtimepath'.
                            -- NOTE: this is a lot slower and will cause issues when working on
                            -- your own configuration.
                            -- See https://github.com/neovim/nvim-lspconfig/issues/3189
                            -- library = vim.api.nvim_get_runtime_file('', true),
                        },
                    })
                end,
                settings = {
                    Lua = {},
                }
            }

            -- local capabilities = require('blink.cmp').get_lsp_capabilities()

            require("mason").setup({
                ui = {
                    keymaps = {
                        apply_language_filter = "ff",
                    }
                }
            })


            require("mason-lspconfig").setup({
                automatic_enable = {
                    exclude = { "ltex" }
                },
                ensure_installed = { "gopls" },
            })

            vim.diagnostic.config({
                signs = {
                    text = {
                        [vim.diagnostic.severity.WARN] = "",
                        [vim.diagnostic.severity.INFO] = "",
                        [vim.diagnostic.severity.HINT] = "󰌵",
                        [vim.diagnostic.severity.ERROR] = "",
                    }
                },
                severity_sort = true,
            })


            local cmp_select = {
                behavior = cmp.SelectBehavior.Select,
            }

            local luasnip = require("luasnip")

            local kind_icons = {
                Text = "󰉿",
                Method = "m",
                Function = "󰊕",
                Constructor = "",
                Field = "",
                Variable = "",
                Class = "󰌗",
                Interface = "",
                Module = "",
                Property = "󰜢",
                Unit = "󰑭",
                Value = "󰎠",
                Enum = "",
                Keyword = "󰌋",
                Snippet = "",
                Color = "󰏘",
                File = "󰈙",
                Reference = "",
                Folder = "󰉋",
                EnumMember = "",
                Constant = "",
                Struct = "",
                Event = "",
                Operator = "󰆕",
                TypeParameter = "",
                Misc = " ",
                Copilot = "⛮",
            }

            cmp.setup({
                snippet = {
                    expand = function(args)
                        luasnip.lsp_expand(args.body)
                    end,
                },
                mapping = {
                    ["<C-u>"] = cmp.mapping.scroll_docs(-4),
                    ["<C-d>"] = cmp.mapping.scroll_docs(4),
                    ["<C-Space>"] = (function()
                        if package.loaded["copilot"] then
                            require("copilot.suggestion").toggle_auto_trigger()
                        end
                        return cmp.mapping.complete()
                    end)(),
                    ["<C-e>"] = cmp.mapping({
                        i = cmp.mapping.abort(),
                        c = cmp.mapping.close(),
                    }),
                    ["<CR>"] = cmp.mapping.confirm({
                        select = true,
                    }),
                    -- ["<Tab>"] = cmp.mapping(function(fallback)
                    --     if cmp.visible() then
                    --         cmp.select_next_item()
                    --     elseif luasnip.expandable() then
                    --         luasnip.expand()
                    --     elseif luasnip.expand_or_locally_jumpable() then
                    --         luasnip.expand_or_jump()
                    --     else
                    --         fallback()
                    --     end
                    -- end, { "i", "s" }),
                    ["<C-n>"] = cmp.mapping(function(fallback)
                        if cmp.visible() then
                            cmp.select_next_item()
                        elseif luasnip.expandable() then
                            luasnip.expand()
                        elseif luasnip.expand_or_locally_jumpable() then
                            luasnip.expand_or_jump()
                        else
                            fallback()
                        end
                    end, { "i", "s" }),
                    ["<C-p>"] = cmp.mapping(function(fallback)
                        if cmp.visible() then
                            cmp.select_prev_item()
                        elseif luasnip.locally_jumpable(-1) then
                            luasnip.jump(-1)
                        else
                            fallback()
                        end
                    end, { "i", "s" }),
                    ["<S-Tab>"] = cmp.mapping(function(fallback)
                        if cmp.visible() then
                            cmp.select_prev_item()
                        elseif luasnip.locally_jumpable(-1) then
                            luasnip.jump(-1)
                        else
                            fallback()
                        end
                    end, { "i", "s" }),
                },
                formatting = {
                    expandable_indicator = true,
                    fields = { "kind", "abbr", "menu" },
                    format = function(entry, vim_item)
                        -- Kind icons
                        vim_item.kind = string.format("%s", kind_icons[vim_item.kind])
                        -- vim_item.kind = string.format('%s %s', kind_icons[vim_item.kind], vim_item.kind) -- This concatonates the icons with the name of the item kind
                        -- NOTE: order matters
                        vim_item.menu = ({
                            nvim_lsp = "[LSP]",
                            nvim_lua = "[Nvim]",
                            luasnip = "[Snippet]",
                            buffer = "[Buffer]",
                            path = "[Path]",
                            emoji = "[Emoji]",
                            copilot = "[Copilot]",

                            -- nvim_lsp = "",
                            -- nvim_lua = "",
                            -- luasnip = "",
                            -- buffer = "",
                            -- path = "",
                            -- emoji = "",
                        })[entry.source.name]
                        return vim_item
                    end,
                },
                sources = {
                    {
                        name = "nvim_lsp",
                    },
                    {
                        name = "luasnip",
                    },
                    {
                        name = "buffer",
                    },
                    {
                        name = "path",
                    },
                    {
                        name = "copilot",
                    },
                    {
                        name = "lazydev",
                        group_index = 0,
                    },
                },
            })

            vim.keymap.set("n", "<leader>lf", vim.lsp.buf.format, {
                buffer = 0,
                desc = "Format current buffer",
            })
        end,
    },
}
