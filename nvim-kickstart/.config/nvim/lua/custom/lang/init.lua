-- ════════════════════════════════════════════════════════════════════════════
--  custom.lang — reads `custom.languages` (the registry) and produces exactly
--  what each plugin needs. Plugins depend on THIS api, never on the raw data
--  (Open/Closed): adding a language touches only the registry.
--
--  Public API:
--    servers()            -> { server = settings }      (vim.lsp.config/enable)
--    formatters_by_ft()   -> { ft = {...} }             (conform.nvim)
--    linters_by_ft()      -> { ft = {...} }             (nvim-lint)
--    treesitter_ensure()  -> { 'parser', ... }          (nvim-treesitter install)
--    format_on_save_fts() -> { ft = true }              (conform format-on-save)
--    mason_ensure()       -> { 'pkg', ... }             (mason-tool-installer)
--    ensure_for_ft(ft)    -> installs missing Mason pkgs for a filetype, once
--    filetype_extensions()-> { ext = ft }               (vim.filetype.add)
--    auto_lsp(ft)         -> LSP for a filetype the registry does not know
--    tasks_for_ft(ft,buf) -> { run=, build=, test=, file=, serve= } (overseer)
--    task_fts()           -> { ft, ... } that declare any task
--    project_root(buf)    -> detected root dir for the buffer
-- ════════════════════════════════════════════════════════════════════════════

local registry = require 'custom.languages'

local M = {}

-- ── Tool → Mason package translation ─────────────────────────────────────────
-- Formatters/linters whose conform/lint name differs from the Mason package, or
-- that we deliberately DO want Mason to manage. Tools that ship with their own
-- toolchain (rustfmt, gofmt, dart_format) are absent on purpose -> never installed.
local FORMATTER_TO_MASON = {
  stylua = 'stylua',
  prettier = 'prettier',
  prettierd = 'prettierd',
  biome = 'biome',
  black = 'black',
  isort = 'isort',
  ruff_format = 'ruff',
  clang_format = 'clang-format',
  shfmt = 'shfmt',
}

local LINTER_TO_MASON = {
  markdownlint = 'markdownlint',
  eslint_d = 'eslint_d',
  shellcheck = 'shellcheck',
  hadolint = 'hadolint',
}

-- ── Helpers ──────────────────────────────────────────────────────────────────

-- Filetypes a registry entry applies to (defaults to the entry's key).
local function entry_filetypes(name, entry) return entry.filetypes or { name } end

-- conform/nvim-lint tables carry a `stop_after_first` boolean key mixed in with
-- the list — strip it when we only want the actual tool names.
local function tool_names(list)
  local names = {}
  for k, v in pairs(list) do
    if type(k) == 'number' then names[#names + 1] = v end
  end
  return names
end

-- Translate one LSP server name to its Mason package, preferring mason-lspconfig's
-- authoritative mapping and falling back to the server name itself.
local function server_to_mason(server)
  local ok, mlsp = pcall(require, 'mason-lspconfig')
  if ok and mlsp.get_mappings then
    local map = mlsp.get_mappings().lspconfig_to_package
    if map and map[server] then return map[server] end
  end
  return server
end

-- Build deduped lists once; cheap enough to recompute, but memoised for clarity.
local function dedupe(list)
  local seen, out = {}, {}
  for _, v in ipairs(list) do
    if not seen[v] then
      seen[v] = true
      out[#out + 1] = v
    end
  end
  return out
end

-- Tools an entry has opted OUT of Mason for, as a set. Used when the real tool
-- comes from the language's own toolchain (rustup, go, dart) and a Mason copy
-- would be a second, never-run installation that still downloads and updates.
local function mason_excluded(entry)
  local set = {}
  for _, name in ipairs(entry.mason_exclude or {}) do
    set[name] = true
  end
  return set
end

-- Mason package name for a conform/nvim-lint tool, or nil when the tool ships
-- with its own toolchain (rustfmt, gofmt, dart_format) and must never be
-- Mason-installed. Public so `:checkhealth custom` can verify the translation
-- table actually covers every tool the registry references.
function M.mason_pkg_for_tool(tool) return FORMATTER_TO_MASON[tool] or LINTER_TO_MASON[tool] end

-- ── Public API ───────────────────────────────────────────────────────────────

function M.servers()
  local servers = {}
  for _, entry in pairs(registry) do
    for name, settings in pairs(entry.lsp or {}) do
      servers[name] = settings
    end
  end
  return servers
end

function M.formatters_by_ft()
  local by_ft = {}
  for name, entry in pairs(registry) do
    if entry.formatters then
      for _, ft in ipairs(entry_filetypes(name, entry)) do
        by_ft[ft] = entry.formatters
      end
    end
  end
  return by_ft
end

function M.linters_by_ft()
  local by_ft = {}
  for name, entry in pairs(registry) do
    if entry.linters then
      for _, ft in ipairs(entry_filetypes(name, entry)) do
        by_ft[ft] = entry.linters
      end
    end
  end
  return by_ft
end

-- Any filetype that has a formatter is eligible for format-on-save — one list,
-- derived, never maintained by hand.
function M.format_on_save_fts()
  local fts = {}
  for ft in pairs(M.formatters_by_ft()) do
    fts[ft] = true
  end
  return fts
end

-- Parser names come only from explicit `treesitter` fields — filetypes are NOT
-- assumed to be valid parser names (jsonc/sh/scss/... are not). Anything missed
-- here is still auto-installed on demand by the treesitter FileType autocmd.
function M.treesitter_ensure()
  local parsers = {}
  for _, entry in pairs(registry) do
    for _, p in ipairs(entry.treesitter or {}) do
      parsers[#parsers + 1] = p
    end
  end
  return dedupe(parsers)
end

-- Mason packages for mason-tool-installer (startup). LSP server names are passed
-- through verbatim: mason-tool-installer translates them via mason-lspconfig.
function M.mason_ensure()
  local pkgs = {}
  for _, entry in pairs(registry) do
    local skip = mason_excluded(entry)
    for server in pairs(entry.lsp or {}) do
      if not skip[server] then pkgs[#pkgs + 1] = server end
    end
    for _, fmt in ipairs(tool_names(entry.formatters or {})) do
      if FORMATTER_TO_MASON[fmt] and not skip[fmt] then pkgs[#pkgs + 1] = FORMATTER_TO_MASON[fmt] end
    end
    for _, lnt in ipairs(tool_names(entry.linters or {})) do
      if LINTER_TO_MASON[lnt] and not skip[lnt] then pkgs[#pkgs + 1] = LINTER_TO_MASON[lnt] end
    end
    for _, extra in ipairs(entry.mason or {}) do
      pkgs[#pkgs + 1] = extra
    end
  end
  return dedupe(pkgs)
end

-- ── On-demand install ────────────────────────────────────────────────────────
-- Resolve the actual Mason package names a filetype needs (translated, ready to
-- query mason-registry).
local function mason_pkgs_for_ft(ft)
  local pkgs = {}
  for name, entry in pairs(registry) do
    local applies = vim.tbl_contains(entry_filetypes(name, entry), ft)
    -- A server may declare its own broader filetypes (e.g. tailwindcss on html).
    if not applies then
      for _, settings in pairs(entry.lsp or {}) do
        if type(settings) == 'table' and settings.filetypes and vim.tbl_contains(settings.filetypes, ft) then
          applies = true
          break
        end
      end
    end
    if applies then
      local skip = mason_excluded(entry)
      for server in pairs(entry.lsp or {}) do
        if not skip[server] then pkgs[#pkgs + 1] = server_to_mason(server) end
      end
      for _, fmt in ipairs(tool_names(entry.formatters or {})) do
        if FORMATTER_TO_MASON[fmt] and not skip[fmt] then pkgs[#pkgs + 1] = FORMATTER_TO_MASON[fmt] end
      end
      for _, lnt in ipairs(tool_names(entry.linters or {})) do
        if LINTER_TO_MASON[lnt] and not skip[lnt] then pkgs[#pkgs + 1] = LINTER_TO_MASON[lnt] end
      end
      for _, extra in ipairs(entry.mason or {}) do
        pkgs[#pkgs + 1] = extra
      end
    end
  end
  return dedupe(pkgs)
end

-- ── Tasks (overseer) ─────────────────────────────────────────────────────────
-- Registry entries may declare `tasks = { run=, build=, test=, file=, serve= }`.
-- Commands are stored with placeholders and expanded per-buffer at run time.

local ROOT_MARKERS = {
  'package.json',
  'Cargo.toml',
  'go.mod',
  'pubspec.yaml',
  'pyproject.toml',
  'Makefile',
  'CMakeLists.txt',
  '.git',
}

-- Nearest ancestor holding a project marker; falls back to the file's own dir,
-- then cwd for unnamed buffers.
function M.project_root(buf)
  buf = buf or 0
  local name = vim.api.nvim_buf_get_name(buf)
  if name == '' then return vim.uv.cwd() end
  return vim.fs.root(buf, ROOT_MARKERS) or vim.fs.dirname(name)
end

-- Node package manager for a project, chosen by lockfile. Falls back to npm.
local function package_manager(root)
  if vim.uv.fs_stat(root .. '/bun.lockb') or vim.uv.fs_stat(root .. '/bun.lock') then return 'bun' end
  if vim.uv.fs_stat(root .. '/pnpm-lock.yaml') then return 'pnpm' end
  if vim.uv.fs_stat(root .. '/yarn.lock') then return 'yarn' end
  return 'npm'
end

local function expand(cmd, buf)
  local file = vim.api.nvim_buf_get_name(buf)
  local root = M.project_root(buf)
  local tmp = vim.fn.stdpath 'cache' .. '/run'
  vim.fn.mkdir(tmp, 'p')

  local stem = vim.fn.fnamemodify(file, ':t:r')
  -- Identifier-safe form of the stem, for tools that turn a filename into a symbol
  -- (rustc's crate name, javac's class name, …).
  local name = stem:gsub('[^%w_]', '_'):gsub('^(%d)', '_%1')

  local subs = {
    FILE = vim.fn.shellescape(file),
    DIR = vim.fn.shellescape(file ~= '' and vim.fs.dirname(file) or root),
    STEM = vim.fn.shellescape(stem),
    ROOT = vim.fn.shellescape(root),
    TMP = vim.fn.shellescape(tmp),
    -- Pre-joined build output path. Use this instead of `$TMP/$STEM`: joining two
    -- separately-quoted parts yields `'/dir'/name`, which breaks on spaces. The
    -- basename is also sanitised — rustc rejects a crate name containing spaces,
    -- and most toolchains dislike punctuation in an output binary.
    OUT = vim.fn.shellescape(tmp .. '/' .. name),
    NAME = name,
    PM = package_manager(root),
  }

  -- Longer keys first, so $NAME is never partially matched as $N.. by a shorter key.
  for _, key in ipairs { 'FILE', 'STEM', 'ROOT', 'NAME', 'DIR', 'TMP', 'OUT', 'PM' } do
    cmd = cmd:gsub('%$' .. key, (subs[key]:gsub('%%', '%%%%')))
  end
  return cmd
end

-- Resolved task commands for a filetype. Returns an empty table when the
-- filetype declares none.
function M.tasks_for_ft(ft, buf)
  buf = buf or vim.api.nvim_get_current_buf()
  local out = {}
  for name, entry in pairs(registry) do
    if entry.tasks and vim.tbl_contains(entry_filetypes(name, entry), ft) then
      for kind, cmd in pairs(entry.tasks) do
        out[kind] = expand(cmd, buf)
      end
    end
  end
  return out
end

-- Every filetype that declares at least one task — used to scope overseer
-- template registration.
function M.task_fts()
  local fts = {}
  for name, entry in pairs(registry) do
    if entry.tasks then vim.list_extend(fts, entry_filetypes(name, entry)) end
  end
  return dedupe(fts)
end

local seen_fts = {}

-- Install any missing Mason packages for `ft`. Runs at most once per filetype
-- per session and only acts when something is actually missing.
function M.ensure_for_ft(ft)
  if ft == '' or seen_fts[ft] then return end
  seen_fts[ft] = true

  local ok, mr = pcall(require, 'mason-registry')
  if not ok then return end

  local function install_missing()
    for _, name in ipairs(mason_pkgs_for_ft(ft)) do
      if mr.has_package(name) then
        local pkg = mr.get_package(name)
        if not pkg:is_installed() then
          vim.notify(('[mason] installing %s for %s'):format(name, ft), vim.log.levels.INFO)
          pkg:install()
        end
      end
    end
  end

  -- mason-registry may still be refreshing its package list on a cold start.
  if mr.refresh then
    mr.refresh(install_missing)
  else
    install_missing()
  end
end

-- Extra extension → filetype mappings declared by registry entries.
function M.filetype_extensions()
  local map = {}
  for _, entry in pairs(registry) do
    for ext, ft in pairs(entry.extensions or {}) do
      map[ext] = ft
    end
  end
  return map
end

-- ── Automatic LSP for filetypes the registry does not cover ──────────────────
-- nvim-lspconfig ships a config (lsp/<name>.lua) for hundreds of servers, each
-- with its filetypes. For an unknown filetype: one Mason-installable candidate
-- → install and enable it; several → ask once with vim.ui.select. The choice
-- is remembered in stdpath('data')/lang-auto.json, so later sessions enable it
-- without asking. To make it permanent and shareable, copy the choice into
-- custom/languages.lua.
local auto_file = vim.fn.stdpath 'data' .. '/lang-auto.json'
local auto_seen = {}

-- Never auto-pick these: grammar servers that pull a whole Java LanguageTool
-- (hundreds of MB). textlsp was picked for .txt once and crashed on every
-- file. Prose is covered by harper_ls in the registry instead.
local AUTO_SKIP = { textlsp = true, ltex = true, ltex_plus = true }

-- Mason package for a server ONLY when mason-lspconfig knows one. Asking
-- mason-registry about an unknown name is not free: get_package() writes
-- "Cannot find package" to mason.log before has_package() swallows the error.
local function known_mason_pkg(server)
  local ok, mlsp = pcall(require, 'mason-lspconfig')
  local map = ok and mlsp.get_mappings and mlsp.get_mappings().lspconfig_to_package
  return map and map[server] or nil
end

local function auto_read()
  local f = io.open(auto_file, 'r')
  if not f then return {} end
  local ok, data = pcall(vim.json.decode, f:read '*a')
  f:close()
  return ok and type(data) == 'table' and data or {}
end

local function auto_write(data)
  local f = io.open(auto_file, 'w')
  if f then
    f:write(vim.json.encode(data))
    f:close()
  end
end

local function registry_covers(ft)
  for name, entry in pairs(registry) do
    if vim.tbl_contains(entry_filetypes(name, entry), ft) then return true end
    for _, settings in pairs(entry.lsp or {}) do
      if type(settings) == 'table' and settings.filetypes and vim.tbl_contains(settings.filetypes, ft) then return true end
    end
  end
  return false
end

-- Enable a server; install it with Mason first when its command is missing.
local function auto_enable(server, ft)
  local cfg = vim.lsp.config[server]
  local cmd = cfg and type(cfg.cmd) == 'table' and cfg.cmd[1]
  if cmd and vim.fn.executable(cmd) == 1 then return vim.lsp.enable(server) end
  local ok, mr = pcall(require, 'mason-registry')
  local pkg_name = known_mason_pkg(server)
  if not ok or not pkg_name or not mr.has_package(pkg_name) then return end
  local pkg = mr.get_package(pkg_name)
  if pkg:is_installed() then return vim.lsp.enable(server) end
  vim.notify(('[lang] installing %s for %s'):format(pkg_name, ft))
  pkg:install({}, function(success)
    vim.schedule(function()
      if success then
        vim.lsp.enable(server) -- also attaches to buffers that are already open
      else
        vim.notify(('[lang] could not install %s'):format(pkg_name), vim.log.levels.WARN)
      end
    end)
  end)
end

function M.auto_lsp(ft)
  if ft == '' or auto_seen[ft] or registry_covers(ft) then return end
  auto_seen[ft] = true

  local chosen = auto_read()
  if chosen[ft] then return auto_enable(chosen[ft], ft) end

  local ok, mr = pcall(require, 'mason-registry')
  local candidates = {}
  for _, file in ipairs(vim.api.nvim_get_runtime_file('lsp/*.lua', true)) do
    local server = vim.fn.fnamemodify(file, ':t:r')
    local cfg = vim.lsp.config[server]
    -- ≤ 4 filetypes = a server for THIS language (gopls and vtsls have 4). Servers
    -- that claim 20+ filetypes (ast_grep, harper_ls, snyk_ls, …) are generic
    -- add-ons, not a language's LSP; add them by hand in the registry if wanted.
    if not AUTO_SKIP[server] and cfg and type(cfg.filetypes) == 'table' and #cfg.filetypes <= 4 and vim.tbl_contains(cfg.filetypes, ft) then
      local cmd = type(cfg.cmd) == 'table' and cfg.cmd[1]
      local pkg = known_mason_pkg(server)
      if (cmd and vim.fn.executable(cmd) == 1) or (ok and pkg and mr.has_package(pkg)) then candidates[#candidates + 1] = server end
    end
  end
  table.sort(candidates)
  if #candidates == 0 then return end

  local function pick(server)
    if not server then return end
    chosen[ft] = server
    auto_write(chosen)
    auto_enable(server, ft)
  end
  if #candidates == 1 then return pick(candidates[1]) end
  vim.ui.select(candidates, { prompt = ('No LSP set up for "%s". Pick one to install:'):format(ft) }, pick)
end

return M
