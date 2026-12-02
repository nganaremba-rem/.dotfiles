-- Jupyter notebooks, VS Code style: open a .ipynb, run cells, see output under
-- the cell.
--
-- jupytext turns the .ipynb into a Python buffer with `# %%` cell markers (so
-- pyright, ruff, completion all work) and writes the notebook back on save.
-- molten talks to a Jupyter kernel and shows the output.
--
-- Python side lives in its own venv (pynvim, jupyter_client, ipykernel,
-- jupytext): stdpath('data')/jupyter-venv, made with `uv venv` 2026-12-02.
-- ~/.local/bin/jupytext is a symlink into it. Your normal python3 is untouched.
-- foot has no kitty graphics, so plots show as text; :MoltenImagePopup opens
-- an image in an external viewer.
--
-- Start: open a notebook (or any .py), <leader>ji, pick a kernel.
local VENV = vim.fn.stdpath 'data' .. '/jupyter-venv'

return {
  {
    'benlubas/molten-nvim',
    version = '^1.0.0',
    build = ':UpdateRemotePlugins', -- molten is a Python remote plugin
    cmd = { 'MoltenInit' },
    init = function()
      vim.g.python3_host_prog = VENV .. '/bin/python'
      -- molten writes kernel-<id>.json into Jupyter's runtime dir but never
      -- creates it ("[Errno 2] No such file" on :MoltenInit). Jupyter apps
      -- normally make it on first run; we may never run one.
      vim.fn.mkdir((vim.env.XDG_DATA_HOME or vim.fn.expand '~/.local/share') .. '/jupyter/runtime', 'p', tonumber('700', 8))
      vim.g.molten_image_provider = 'none'
      vim.g.molten_output_win_max_height = 20
      vim.g.molten_virt_text_output = true -- short result stays under the cell
    end,
    keys = {
      { '<leader>ji', '<cmd>MoltenInit<cr>', desc = 'Jupyter: [i]nit kernel' },
      { '<leader>jl', '<cmd>MoltenEvaluateLine<cr>', desc = 'Jupyter: run [l]ine' },
      { '<leader>jr', '<cmd>MoltenReevaluateCell<cr>', desc = 'Jupyter: [r]e-run cell' },
      { '<leader>je', ':<C-u>MoltenEvaluateVisual<cr>gv', mode = 'v', desc = 'Jupyter: run s[e]lection' },
      { '<leader>jo', '<cmd>noautocmd MoltenEnterOutput<cr>', desc = 'Jupyter: enter [o]utput' },
      { '<leader>jh', '<cmd>MoltenHideOutput<cr>', desc = 'Jupyter: [h]ide output' },
      { '<leader>jd', '<cmd>MoltenDelete<cr>', desc = 'Jupyter: [d]elete cell output' },
      { '<leader>jx', '<cmd>MoltenInterrupt<cr>', desc = 'Jupyter: interrupt kernel' },
      { '<leader>jp', '<cmd>MoltenImagePopup<cr>', desc = 'Jupyter: image [p]opup' },
    },
  },
  {
    -- Hooks BufReadCmd *.ipynb; lazy.nvim loads it on that event and replays
    -- the event, so the notebook is converted on first open.
    'GCBallesteros/jupytext.nvim',
    event = 'BufReadCmd *.ipynb',
    opts = {
      style = 'hydrogen',
      output_extension = 'auto',
      -- Default temp copy is foo.py; if an unrelated foo.py sits next to
      -- foo.ipynb, jupytext treats it as the notebook's pair and saving
      -- overwrites the notebook with it. foo.nb.py cannot collide. The temp
      -- file is deleted when the buffer closes.
      custom_language_formatting = {
        python = { extension = 'nb.py', style = 'hydrogen', force_ft = 'python' },
      },
    },
  },
}
