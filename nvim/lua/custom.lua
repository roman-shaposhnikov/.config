-- Установить количество пробелов на табуляцию
vim.o.tabstop = 4

vim.o.shiftwidth = 4

-- Использовать пробелы вместо табуляции
vim.o.expandtab = true

-- Установить настройки отступа для файлов определённого типа (в данном случае для файлов на языке Lua)
vim.cmd 'autocmd FileType lua setlocal tabstop=4 softtabstop=4 shiftwidth=4 expandtab'
