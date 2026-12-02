-- Test runner like VS Code's Testing panel: pass/fail signs next to each test,
-- run nearest / file / project, a summary tree, output, watch mode, and
-- "debug this test" through nvim-dap (Go via nvim-dap-go, Python via debugpy).
-- Loads only when a <leader>n key is used.
--
-- Adapters: vitest + jest (TS/JS), golang, pytest, rust (needs cargo-nextest),
-- dart/flutter. An adapter only claims files of its own project type.
local function nt() return require 'neotest' end

return {
  'nvim-neotest/neotest',
  cmd = 'Neotest',
  dependencies = {
    'nvim-neotest/nvim-nio',
    'nvim-lua/plenary.nvim',
    'marilari88/neotest-vitest',
    'nvim-neotest/neotest-jest',
    'fredrikaverpil/neotest-golang',
    'nvim-neotest/neotest-python',
    'rouge8/neotest-rust',
    'sidlatau/neotest-dart',
  },
  keys = {
    { '<leader>nn', function() nt().run.run() end, desc = 'Test: run [n]earest' },
    { '<leader>nf', function() nt().run.run(vim.fn.expand '%') end, desc = 'Test: run [f]ile' },
    { '<leader>na', function() nt().run.run(vim.uv.cwd()) end, desc = 'Test: run [a]ll in project' },
    { '<leader>nl', function() nt().run.run_last() end, desc = 'Test: run [l]ast' },
    { '<leader>nd', function() nt().run.run { strategy = 'dap' } end, desc = 'Test: [d]ebug nearest' },
    { '<leader>ns', function() nt().summary.toggle() end, desc = 'Test: [s]ummary panel' },
    { '<leader>no', function() nt().output.open { enter = true, auto_close = true } end, desc = 'Test: [o]utput of nearest' },
    { '<leader>nO', function() nt().output_panel.toggle() end, desc = 'Test: [O]utput panel' },
    { '<leader>nw', function() nt().watch.toggle(vim.fn.expand '%') end, desc = 'Test: [w]atch file (re-run on save)' },
    { '<leader>nx', function() nt().run.stop() end, desc = 'Test: stop' },
    { ']n', function() nt().jump.next { status = 'failed' } end, desc = 'Next failed test' },
    { '[n', function() nt().jump.prev { status = 'failed' } end, desc = 'Previous failed test' },
  },
  config = function()
    require('neotest').setup {
      adapters = {
        require 'neotest-vitest',
        require 'neotest-jest' { jestCommand = 'npx jest' },
        require 'neotest-golang',
        require 'neotest-python' { dap = { justMyCode = false } },
        require 'neotest-rust',
        require 'neotest-dart' { command = 'flutter', use_lsp = true },
      },
    }
  end,
}
