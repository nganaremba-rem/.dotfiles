-- REST client like VS Code's REST Client: write requests in a .http file and
-- run them; the response opens in a split. Uses curl. Loads for .http/.rest
-- files; <leader>Rb opens a scratchpad from anywhere.
-- Keys (kulala's own, prefix <leader>R): Rs send, Ra send all, Rr replay,
-- Ro open the kulala UI, Rb scratchpad.
return {
  'mistweaverco/kulala.nvim',
  -- Pinned: 6.0 moved requests into a downloaded `kulala-core` binary and
  -- 6.32 (2026-09-29) made it need a license token ("All Kulala tools require
  -- a license token"). 5.3.4 is the last pure-Lua + curl release.
  version = '5.3.4',
  ft = { 'http', 'rest' },
  keys = {
    { '<leader>Rb', function() require('kulala').scratchpad() end, desc = 'REST: scratchpad' },
  },
  opts = {
    global_keymaps = true,
    global_keymaps_prefix = '<leader>R',
  },
}
