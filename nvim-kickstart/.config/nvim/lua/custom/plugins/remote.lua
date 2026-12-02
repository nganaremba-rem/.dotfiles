-- Remote work, VS Code "Remote SSH" style: sshfs mounts a server folder so this
-- Neovim (LSP, plugins, keys) edits it like a local folder. Hosts come from
-- ~/.ssh/config. Needs `sshfs` (installed 2026-12-02).
-- ponytail: LSP servers run locally against the mount; huge remote trees are
-- slower than on a real disk. Use <leader>oD for a shell inside a container.
local function docker_shell()
  local out = vim.fn.systemlist { 'docker', 'ps', '--format', '{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Status}}' }
  if vim.v.shell_error ~= 0 then return vim.notify('docker ps failed: ' .. table.concat(out, ' '), vim.log.levels.ERROR) end
  if #out == 0 then return vim.notify 'No running containers' end
  vim.ui.select(out, {
    prompt = 'Shell into container',
    format_item = function(line)
      local _, name, image, status = unpack(vim.split(line, '\t'))
      return ('%s  (%s, %s)'):format(name, image, status)
    end,
  }, function(line)
    if not line then return end
    local id = vim.split(line, '\t')[1]
    -- bash when the image has it, sh otherwise (alpine, distroless-ish images)
    Snacks.terminal.open({ 'docker', 'exec', '-it', id, 'sh', '-c', 'command -v bash >/dev/null && exec bash || exec sh' }, { win = { position = 'float' } })
  end)
end

return {
  'nosduco/remote-sshfs.nvim',
  cmd = { 'RemoteSSHFSConnect', 'RemoteSSHFSDisconnect', 'RemoteSSHFSEdit', 'RemoteSSHFSFindFiles', 'RemoteSSHFSLiveGrep' },
  dependencies = { 'folke/snacks.nvim', 'nvim-lua/plenary.nvim' },
  keys = {
    { '<leader>oc', '<cmd>RemoteSSHFSConnect<cr>', desc = 'Remote: [c]onnect to host (sshfs)' },
    { '<leader>od', '<cmd>RemoteSSHFSDisconnect<cr>', desc = 'Remote: [d]isconnect' },
    { '<leader>oe', '<cmd>RemoteSSHFSEdit<cr>', desc = 'Remote: [e]dit ssh config' },
    { '<leader>of', '<cmd>RemoteSSHFSFindFiles<cr>', desc = 'Remote: [f]ind files' },
    { '<leader>og', '<cmd>RemoteSSHFSLiveGrep<cr>', desc = 'Remote: [g]rep' },
    { '<leader>oD', docker_shell, desc = 'Remote: shell in [D]ocker container' },
  },
  opts = { ui = { picker = 'snacks' } },
}
