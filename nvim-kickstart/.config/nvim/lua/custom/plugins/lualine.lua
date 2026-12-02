return {
  'nvim-lualine/lualine.nvim',
  -- Draw after the first screen (~6 ms off startup). Until then show an empty
  -- statusline (file given) or none (dashboard), so nothing jumps.
  event = 'VeryLazy',
  init = function()
    vim.g.lualine_laststatus = vim.o.laststatus
    if vim.fn.argc(-1) > 0 then
      vim.o.statusline = ' '
    else
      vim.o.laststatus = 0
    end
  end,
  config = function()
    vim.o.laststatus = vim.g.lualine_laststatus
    -- Hard-requiring the colorscheme module would turn "I switched themes" into
    -- an error on every startup. Fall back to lualine's own 'auto' theme instead.
    local ok, c = pcall(function() return require('tokyonight.colors').setup() end)
    if not ok then
      require('lualine').setup { options = { theme = 'auto', globalstatus = true } }
      return
    end

    -- ── transparent per-mode theme ────────────────────────────────────
    local theme = {
      normal = { a = { fg = c.black, bg = c.blue, gui = 'bold' }, b = { fg = c.blue, bg = 'NONE' }, c = { fg = c.fg, bg = 'NONE' } },
      insert = { a = { fg = c.black, bg = c.green, gui = 'bold' }, b = { fg = c.green, bg = 'NONE' }, c = { fg = c.fg, bg = 'NONE' } },
      visual = { a = { fg = c.black, bg = c.magenta, gui = 'bold' }, b = { fg = c.magenta, bg = 'NONE' }, c = { fg = c.fg, bg = 'NONE' } },
      replace = { a = { fg = c.black, bg = c.red, gui = 'bold' }, b = { fg = c.red, bg = 'NONE' }, c = { fg = c.fg, bg = 'NONE' } },
      command = { a = { fg = c.black, bg = c.yellow, gui = 'bold' }, b = { fg = c.yellow, bg = 'NONE' }, c = { fg = c.fg, bg = 'NONE' } },
      inactive = { a = { fg = c.comment, bg = 'NONE' }, b = { fg = c.comment, bg = 'NONE' }, c = { fg = c.comment, bg = 'NONE' } },
    }

    local function macro_recording()
      local reg = vim.fn.reg_recording()
      if reg == '' then return '' end
      return '󰑊 @' .. reg
    end

    local function search_count()
      if vim.v.hlsearch == 0 then return '' end
      local ok, result = pcall(vim.fn.searchcount, { maxcount = 999, timeout = 50 })
      if not ok or result.total == 0 then return '' end
      return ('󰍉 [%d/%d]'):format(result.current, result.total)
    end

    local function lsp_clients()
      local clients = vim.lsp.get_clients { bufnr = 0 }
      if #clients == 0 then return '' end
      local names = vim.tbl_map(function(cl) return cl.name end, clients)
      return '󰒋 ' .. table.concat(names, ' ')
    end

    local function indent_info()
      if vim.bo.expandtab then
        return '󱁐 ' .. vim.bo.shiftwidth
      else
        return '󰌒 ' .. vim.bo.tabstop
      end
    end

    local function file_size()
      local size = vim.fn.getfsize(vim.fn.expand '%')
      if size <= 0 then return '' end
      local units = { 'B', 'KB', 'MB', 'GB' }
      local i = 1
      while size >= 1024 and i < #units do
        size = size / 1024
        i = i + 1
      end
      return ('󰉉 %.1f%s'):format(size, units[i])
    end

    local function lazy_updates()
      local ok, lazy = pcall(require, 'lazy.status')
      if ok and lazy.has_updates() then return '󰚰 ' .. lazy.updates() end
      return ''
    end

    local function clock() return '󱑍 ' .. os.date '%H:%M' end

    require('lualine').setup {
      options = {
        theme = theme,
        icons_enabled = true,
        globalstatus = true,
        -- How often lualine checks for a queued redraw. Default 16 ms = a timer
        -- waking nvim 60x/s even when idle (~0.5% CPU, measured 2026-12-02).
        -- 50 ms is still below what the eye notices on a mode change.
        refresh = { refresh_time = 50 },
        section_separators = { left = '', right = '' },
        component_separators = { left = '│', right = '│' },
        disabled_filetypes = {
          statusline = { 'neo-tree', 'alpha', 'dashboard', 'lazy' },
        },
      },

      sections = {
        lualine_a = { 'mode' },

        lualine_b = {
          { 'branch', icon = '' },
          { 'diff', symbols = { added = ' ', modified = ' ', removed = ' ' } },
        },

        lualine_c = {
          { 'filename', path = 1, symbols = { modified = '●', readonly = '', unnamed = '[No Name]', newfile = '[New]' } },
          { 'diagnostics', sources = { 'nvim_lsp', 'nvim_diagnostic' }, symbols = { error = ' ', warn = ' ', info = ' ', hint = '󰠠 ' }, colored = true },
          { macro_recording, color = { fg = c.red, gui = 'bold' } },
          { search_count, color = { fg = c.yellow } },
        },

        lualine_x = {
          { lazy_updates, color = { fg = c.yellow } },
          { lsp_clients, color = { fg = c.cyan } },
          { indent_info, color = { fg = c.comment } },
          { file_size, color = { fg = c.comment } },
          { 'encoding' },
          { 'fileformat', symbols = { unix = 'LF', dos = 'CRLF', mac = 'CR' } },
          { 'filetype' },
        },

        lualine_y = { 'progress' },

        lualine_z = {
          'location',
          { clock, color = { fg = c.black, bg = c.blue } },
        },
      },

      inactive_sections = {
        lualine_c = { { 'filename', path = 1 } },
        lualine_x = { 'location' },
      },

      extensions = { 'neo-tree', 'lazy', 'mason', 'trouble', 'quickfix', 'overseer' },
    }

    vim.api.nvim_create_autocmd({ 'RecordingEnter', 'RecordingLeave' }, {
      callback = function() require('lualine').refresh() end,
    })
  end,
}
