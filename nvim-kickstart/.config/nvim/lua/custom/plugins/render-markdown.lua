-- Pretty markdown in normal buffers: headings, tables, code blocks, checkboxes.
-- Used to come in as a dependency of avante.nvim; avante is gone (2026-12-02,
-- Claude Code covers chat/edits), but rendering .md files is its own feature.
return {
  'MeanderingProgrammer/render-markdown.nvim',
  ft = { 'markdown' },
  opts = { file_types = { 'markdown' } },
}
