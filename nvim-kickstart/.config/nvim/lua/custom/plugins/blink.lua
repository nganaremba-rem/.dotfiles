return { -- Autocompletion
  'saghen/blink.cmp',
  -- CmdlineEnter is required for the `:` / `/` completion menu below:
  -- without it blink stays unloaded until the first insert-mode keystroke.
  event = { 'InsertEnter', 'CmdlineEnter' },
  version = '1.*',
  dependencies = {
    -- Snippet Engine
    {
      'L3MON4D3/LuaSnip',
      version = '2.*',
      build = (function()
        -- Build Step is needed for regex support in snippets.
        -- This step is not supported in many windows environments.
        -- Remove the below condition to re-enable on windows.
        if vim.fn.has 'win32' == 1 or vim.fn.executable 'make' == 0 then return end
        return 'make install_jsregexp'
      end)(),
      dependencies = {
        -- `friendly-snippets` contains a variety of premade snippets.
        --    See the README about individual language/framework/plugin snippets:
        --    https://github.com/rafamadriz/friendly-snippets
        {
          'rafamadriz/friendly-snippets',
          config = function() require('luasnip.loaders.from_vscode').lazy_load() end,
        },
      },
      opts = {},
    },
  },
  ---@module 'blink.cmp'
  ---@type blink.cmp.Config
  opts = {
    keymap = {
      -- 'default' (recommended) for mappings similar to built-in completions
      --   <c-y> to accept ([y]es) the completion.
      --    This will auto-import if your LSP supports it.
      --    This will expand snippets if the LSP sent a snippet.
      -- 'super-tab' for tab to accept
      -- 'enter' for enter to accept
      -- 'none' for no mappings
      --
      -- For an understanding of why the 'default' preset is recommended,
      -- you will need to read `:help ins-completion`
      --
      -- No, but seriously. Please read `:help ins-completion`, it is really good!
      --
      -- All presets have the following mappings:
      -- <tab>/<s-tab>: move to right/left of your snippet expansion
      -- <c-space>: Open menu or open docs if already open
      -- <c-n>/<c-p> or <up>/<down>: Select next/previous item
      -- <c-e>: Hide menu
      -- <c-k>: Toggle signature help
      --
      -- See :h blink-cmp-config-keymap for defining your own keymap
      -- preset = 'default',
      preset = 'super-tab',
      -- 'accept' (not 'select_and_accept'): only takes an item the user has
      -- actually selected. With preselect = false below, plain <CR> after typing
      -- `{` in a jsx/tsx file inserts a newline instead of silently swallowing
      -- the brace by accepting the auto-highlighted first item.
      ['<CR>'] = { 'accept', 'fallback' },
      -- For more advanced Luasnip keymaps (e.g. selecting choice nodes, expansion) see:
      --    https://github.com/L3MON4D3/LuaSnip?tab=readme-ov-file#keymaps
    },

    appearance = {
      -- 'mono' (default) for 'Nerd Font Mono' or 'normal' for 'Nerd Font'
      -- Adjusts spacing to ensure icons are aligned
      nerd_font_variant = 'mono',
    },

    completion = {
      -- Ghost text is OFF here: the AI inline provider (see custom/plugins/ai/
      -- completion.lua) owns ghost text. Two ghost-text sources would collide.
      ghost_text = {
        enabled = false,
      },
      -- By default, you may press `<c-space>` to show the documentation.
      -- Optionally, set `auto_show = true` to show the documentation after a delay.
      documentation = { auto_show = true, auto_show_delay_ms = 500 },
      list = {
        selection = {
          -- Preselect the top item only when the menu was opened by typing a
          -- word, so <CR> accepts it (with LSP auto-import). When the menu was
          -- opened BY a trigger character — `{` in jsx, `.` before you type the
          -- member, `<` in tsx — nothing is selected, so <CR> falls through to
          -- nvim-autopairs and inserts a newline instead of eating the brace.
          preselect = function(ctx) return ctx.trigger.kind ~= 'trigger_character' end,
          auto_insert = false,
        },
      },
    },

    sources = {
      default = { 'lsp', 'path', 'snippets', 'lazydev' },
      -- Table/column names from the connected database (vim-dadbod-ui).
      per_filetype = {
        sql = { 'lsp', 'path', 'snippets', 'dadbod' },
        mysql = { 'lsp', 'path', 'snippets', 'dadbod' },
        plsql = { 'lsp', 'path', 'snippets', 'dadbod' },
      },
      providers = {
        dadbod = { name = 'Dadbod', module = 'vim_dadbod_completion.blink' },
        -- lazydev feeds Neovim-API completions into Lua buffers. score_offset
        -- ranks them above lua_ls's own (often duplicate) suggestions.
        lazydev = { name = 'LazyDev', module = 'lazydev.integrations.blink', score_offset = 100 },
      },
    },

    snippets = { preset = 'luasnip' },

    -- Blink.cmp includes an optional, recommended rust fuzzy matcher,
    -- which automatically downloads a prebuilt binary when enabled.
    --
    -- By default, we use the Lua implementation instead, but you may enable
    -- the rust implementation via `'prefer_rust_with_warning'`
    --
    -- See :h blink-cmp-config-fuzzy for more information
    -- Rust fuzzy matcher: ~5x faster than the Lua fallback, downloads a
    -- prebuilt binary automatically on first use
    fuzzy = { implementation = 'prefer_rust_with_warning' },

    -- Shows a signature help window while you type arguments for a function
    signature = { enabled = true },

    -- Command-line completion: `:h mul`, `:e src/`, `:set numb` pop a menu as
    -- you type, instead of waiting for <Tab>. Blink reads the same candidates
    -- Vim's wildmenu does (getcompletion()), so it knows about help tags,
    -- commands, options, files and user commands with no extra sources.
    cmdline = {
      enabled = true,
      -- Explicit: the top-level 'super-tab' preset is insert-mode shaped and
      -- would otherwise be inherited here, where <Tab> must mean "next item".
      keymap = { preset = 'cmdline' },
      completion = {
        menu = { auto_show = true },
        list = {
          selection = {
            -- Nothing preselected, so <CR> runs what you actually typed;
            -- auto_insert previews the highlighted item on the cmdline.
            preselect = false,
            auto_insert = true,
          },
        },
        ghost_text = { enabled = true },
      },
    },
  },
}
