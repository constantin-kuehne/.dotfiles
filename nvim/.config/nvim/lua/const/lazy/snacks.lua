return {
    "folke/snacks.nvim",
    lazy = false,
    keys = {
        { "<leader>ff", function() Snacks.picker.files() end, desc = "[] Find Files" },
        { "<leader>fl", function() Snacks.picker.grep() end, desc = "[] Live Grep" },
        { "<leader>fb", function() Snacks.picker.buffers() end, desc = "[] Buffers" },
        { "<leader>fh", function() Snacks.picker.help() end, desc = "[] Help Tags" },
        { "<leader>fg", function() Snacks.picker.git_files() end, desc = "[] Git Files" },
        { "<leader>fj", function() Snacks.picker.jumps() end, desc = "[] Jumplist" },
        { "<leader>fk", function() Snacks.picker.keymaps() end, desc = "[] Keymaps" },
        {
            "<leader>fq",
            function()
                vim.cmd("ccl")
                Snacks.picker.qflist()
            end,
            desc = "[] Quickfix"
        },
        { "<leader>fc", function() Snacks.picker.registers() end, desc = "[] Clipboard" },
        { "<leader>fs", function() Snacks.picker.smart() end, desc = "[] Smart" },
        { "<leader>fm", function() Snacks.picker.spelling() end, desc = "[] Spelling Suggestion" },
    },
    ---@module "snacks"
    ---@type snacks.Config
    opts = {
        ---@type table<string, snacks.win.Config>
        styles = {
            input = {
                backdrop = false,
                position = "float",
                border = "rounded",
                title_pos = "center",
                height = 1,
                width = 60,
                noautocmd = true,
                relative = "cursor",
                row = -3,
                col = 2,
                wo = {
                    winhighlight =
                    "NormalFloat:SnacksInputNormal,FloatBorder:SnacksInputBorder,FloatTitle:SnacksInputTitle",
                    cursorline = false,
                },
                bo = {
                    filetype = "snacks_input",
                    buftype = "prompt",
                },
                --- buffer local variables
                b = {
                    completion = false, -- disable blink completions in input
                },
                keys = {
                    n_esc = { "<esc>", { "cmp_close", "cancel" }, mode = "n", expr = true, desc = "Close snacks input" },
                    i_esc = { "<esc>", { "cmp_close", "stopinsert" }, mode = "i", expr = true, desc = "Close snacks input" },
                    i_cr = { "<cr>", { "cmp_accept", "confirm" }, mode = { "i", "n" }, expr = true, desc = "Accept input" },
                    i_tab = { "<tab>", { "cmp_select_next", "cmp" }, mode = "i", expr = true, desc = "Select next completion" },
                    i_ctrl_w = { "<c-w>", "<c-s-w>", mode = "i", expr = true, desc = "Delete word backwards" },
                    i_up = { "<up>", { "hist_up" }, mode = { "i", "n" }, desc = "History up" },
                    i_down = { "<down>", { "hist_down" }, mode = { "i", "n" }, desc = "History down" },
                    q = { "cancel", desc = "Cancel input" },
                },
            },
        },
        ---@type snacks.image.Config
        image = {
            enabled = true,
            doc = {
                enabled = true,
                max_width = 100,
                max_height = 100,
            },
            math = {
                enabled = true,
                latex = {
                    font_size = "small", -- see https://www.sascha-frank.com/latex-font-size.html
                    -- for latex documents, the doc packages are included automatically,
                    -- but you can add more packages here. Useful for markdown documents.
                    packages = { "amsmath", "amssymb", "amsfonts", "amscd", "mathtools" },
                    tpl = [[
        \documentclass[preview,border=0pt,varwidth,12pt]{standalone}
        \usepackage{${packages}}
        \begin{document}
        ${header}
        { \${font_size} \selectfont
          \color[HTML]{${color}}
        ${content}}
        \end{document}]],
                },
            }
        },
        input = {
            enabled = true,
        },
        smooth_scroll = {
            enabled = true,
        },
        picker = {
            enabled = true,
            layout = {
                preset = "ivy",
                layout = { height = 0.5 }
            }
        },
        notify = {
            enabled = true,
        },
    },
    config = function(_, opts)
        require("snacks").setup(opts)
        vim.notify = Snacks.notifier
    end,
}
