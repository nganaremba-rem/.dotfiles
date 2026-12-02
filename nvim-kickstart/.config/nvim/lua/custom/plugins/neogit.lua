-- VS Code-style Source Control panel: stage/unstage files and hunks, commit,
-- branches, push/pull, stash, rebase. Diffs and merge conflicts open in
-- diffview. lazygit stays on <leader>gg; fugitive stays for :Git commands.
return {
  'NeogitOrg/neogit',
  cmd = 'Neogit',
  dependencies = { 'nvim-lua/plenary.nvim', 'sindrets/diffview.nvim' },
  keys = {
    { '<leader>gn', '<cmd>Neogit<cr>', desc = 'Git: [n]eogit panel (stage / commit / push)' },
  },
  opts = {
    integrations = { diffview = true, snacks = true },
  },
}
