if vim.o.background == "light" then
    require("modus-themes").load({ style = "modus_operandi" })
else
    require("kanagawa").load("wave")
end

vim.g.colors_name = "system"
