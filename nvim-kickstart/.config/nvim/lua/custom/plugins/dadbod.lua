-- Database browser: connections, tables, saved queries, results in a split.
-- Postgres (psql) and SQLite (sqlite3) work out of the box; add a connection
-- with `A` in the drawer, e.g. postgres://user@localhost/db or sqlite:path.db.
-- Saved connections/queries live in stdpath('data')/db_ui, not in projects.
-- SQL completion (tables/columns) comes through blink.cmp in sql buffers.
return {
  'kristijanhusak/vim-dadbod-ui',
  cmd = { 'DBUI', 'DBUIToggle', 'DBUIAddConnection', 'DBUIFindBuffer' },
  dependencies = {
    { 'tpope/vim-dadbod', lazy = true },
    { 'kristijanhusak/vim-dadbod-completion', ft = { 'sql', 'mysql', 'plsql' }, lazy = true },
  },
  keys = {
    { '<leader>D', '<cmd>DBUIToggle<cr>', desc = '[D]atabase UI' },
  },
  init = function()
    vim.g.db_ui_use_nerd_fonts = 1
    vim.g.db_ui_save_location = vim.fn.stdpath 'data' .. '/db_ui'
  end,
}
