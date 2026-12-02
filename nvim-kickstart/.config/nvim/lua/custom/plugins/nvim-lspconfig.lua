-- LSP configuration.
--
-- Servers themselves are NOT listed here — they live in the language registry
-- (`custom.languages`) and are pulled in via `custom.lang`. This file owns only
-- the cross-cutting concerns: keymaps on attach, Mason installation (startup +
-- on-demand), and wiring the registry into Neovim's native LSP.
return {
  'neovim/nvim-lspconfig',
  -- Load when a real file opens, not at startup (~16 ms with mason + fidget).
  -- BufReadPre fires before FileType, so servers still attach to that buffer.
  event = { 'BufReadPre', 'BufNewFile' },
  -- Jupyter notebooks are read by jupytext's BufReadCmd, which skips
  -- BufReadPre; they open as python buffers, so load on that filetype too.
  ft = { 'python' },
  dependencies = {
    -- `cmd` lets :Mason work before any file is open.
    {
      'mason-org/mason.nvim',
      cmd = { 'Mason', 'MasonInstall', 'MasonUninstall', 'MasonUpdate', 'MasonLog' },
      opts = {},
    },
    'mason-org/mason-lspconfig.nvim',
    'WhoIsSethDaniel/mason-tool-installer.nvim',
    -- LSP progress UI (bottom-right spinner).
    { 'j-hui/fidget.nvim', opts = {} },
  },
  config = function()
    local lang = require 'custom.lang'
    local gs_roots = {} -- Apps Script roots whose .gs files are already attached (see vtsls block)

    -- Buffer-local setup that runs whenever any LSP attaches.
    vim.api.nvim_create_autocmd('LspAttach', {
      group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
      callback = function(event)
        local map = function(keys, func, desc, mode)
          mode = mode or 'n'
          vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
        end

        map('grn', vim.lsp.buf.rename, '[R]e[n]ame')
        map('gra', vim.lsp.buf.code_action, '[G]oto Code [A]ction', { 'n', 'x' })
        map('grD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

        -- Previously supplied by lspsaga (now disabled). Native hover takes a
        -- border since 0.11; noice still owns the markdown styling.
        map('K', function() vim.lsp.buf.hover { border = 'rounded' } end, 'Hover documentation')
        map('<leader>ca', vim.lsp.buf.code_action, 'Code [a]ction', { 'n', 'x' })
        map('<leader>cD', vim.lsp.buf.declaration, 'Code: goto [D]eclaration')
        -- Signature help is <C-k> in insert mode, owned by blink.cmp's super-tab
        -- preset — do not bind it here as well.

        local client = vim.lsp.get_client_by_id(event.data.client_id)

        -- ── rust-analyzer: make single-file .rs buffers work ────────────────
        --
        -- A .rs file that is not inside a cargo project gets NO completions, no
        -- hover and no diagnostics: rust-analyzer attaches, reports
        -- `completionProvider`, and then answers every request with an empty
        -- list because it has no workspace to analyse. Nothing looks broken —
        -- the menu is simply always empty, which reads as "suggestions don't
        -- work in Rust".
        --
        -- The fix is rust-analyzer's own `linkedProjects`, which accepts a path
        -- to a `.rs` file and treats it as a standalone project. Files inside a
        -- real cargo project are left completely alone.
        --
        -- This lives here rather than in the registry because nvim-lspconfig
        -- already defines `on_attach` for rust_analyzer (it creates
        -- :LspCargoReload) and `vim.lsp.config` merges with `force` — declaring
        -- our own would silently drop that command.
        if client and client.name == 'rust_analyzer' then
          local fname = vim.api.nvim_buf_get_name(event.buf)
          if fname ~= '' and not vim.fs.root(fname, { 'Cargo.toml', 'rust-project.json' }) then
            local settings = vim.deepcopy(client.settings or {})
            local ra = settings['rust-analyzer'] or {}
            local linked = ra.linkedProjects or {}
            if not vim.tbl_contains(linked, fname) then
              table.insert(linked, fname)
              ra.linkedProjects = linked
              settings['rust-analyzer'] = ra
              client.settings = settings
              client:notify('workspace/didChangeConfiguration', { settings = settings })
            end
          end
        end

        -- ── vtsls: Google Apps Script (.gs) projects ───────────────────────
        --
        -- All .gs files of an Apps Script project share ONE global scope, with
        -- no imports. tsserver ignores the unknown .gs extension in jsconfig
        -- `include`, so a function from another .gs file shows "Could not find
        -- name" and go-to-definition finds nothing. Attaching every .gs file of
        -- the project to the same client puts them all in one program.
        -- The project root is the folder with appsscript.json (or .clasp.json).
        -- Apps Script globals (SpreadsheetApp, …) come from @types/google-apps-script
        -- in any ancestor node_modules, e.g. ~/work/appscripts/node_modules.
        if client and client.name == 'vtsls' and vim.api.nvim_buf_get_name(event.buf):match '%.gs$' then
          local root = vim.fs.root(event.buf, { 'appsscript.json', '.clasp.json' })
          local key = root and (root .. '#' .. client.id)
          if key and not gs_roots[key] then
            gs_roots[key] = true
            local files = vim.fs.find(function(name) return name:match '%.gs$' end, { path = root, type = 'file', limit = math.huge })
            for _, file in ipairs(files) do
              -- bufadd() makes an unlisted buffer, so these stay out of the buffer line.
              local b = vim.fn.bufadd(file)
              vim.fn.bufload(b)
              -- Inside an autocmd, bufload() does not run filetype detection (autocmds
              -- are not nested), and vtsls takes the languageId from 'filetype'.
              if vim.bo[b].filetype == '' then vim.bo[b].filetype = 'javascript' end
              if not vim.lsp.buf_is_attached(b, client.id) then vim.lsp.buf_attach_client(b, client.id) end
            end
          end
        end

        -- Highlight references of the symbol under the cursor on CursorHold.
        if client and client:supports_method('textDocument/documentHighlight', event.buf) then
          local highlight_augroup = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = false })
          vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
            buffer = event.buf,
            group = highlight_augroup,
            callback = vim.lsp.buf.document_highlight,
          })
          vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
            buffer = event.buf,
            group = highlight_augroup,
            callback = vim.lsp.buf.clear_references,
          })
          vim.api.nvim_create_autocmd('LspDetach', {
            group = vim.api.nvim_create_augroup('kickstart-lsp-detach', { clear = true }),
            callback = function(event2)
              vim.lsp.buf.clear_references()
              vim.api.nvim_clear_autocmds { group = 'kickstart-lsp-highlight', buffer = event2.buf }
            end,
          })
        end

        -- Inlay hints are toggled by the global <leader>uh in custom/config/keymaps.lua.
        -- A buffer-local duplicate used to live on <leader>th; that prefix now belongs
        -- to the terminal group.
      end,
    })

    -- Install everything the registry asks for at startup...
    -- (off the startup path, and at most every 12 h: checking all registry tools
    -- on every start was wasted work. Opening a filetype still installs what it
    -- needs right away via ensure_for_ft below.)
    require('mason-tool-installer').setup {
      ensure_installed = lang.mason_ensure(),
      start_delay = 3000,
      debounce_hours = 12,
    }

    -- ...and lazily install anything missing the first time you open a filetype.
    vim.api.nvim_create_autocmd('FileType', {
      group = vim.api.nvim_create_augroup('lang-ensure-on-demand', { clear = true }),
      callback = function(event)
        lang.ensure_for_ft(event.match)
        -- A filetype not in the registry: find a server for it automatically.
        lang.auto_lsp(event.match)
      end,
    })

    -- Register and enable every server defined in the registry.
    for name, settings in pairs(lang.servers()) do
      vim.lsp.config(name, settings)
      vim.lsp.enable(name)
    end
  end,
}
