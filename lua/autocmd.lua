-- QMK getreuer/super_leader sequence definitions (*.def): double-inclusion
-- X-macro fragments — they only parse when SEQ_* macros are predefined by the
-- includer, so a .h would fight the LSP. Highlight as plain C.
vim.filetype.add { extension = { def = 'c' } }

vim.cmd [[autocmd FileType markdown set tw=160|set wrap]]

-- Autocmd to track macro recording, And redraw statusline, which trigger
-- macro function of mini.statusline
vim.api.nvim_create_autocmd('RecordingEnter', {
  pattern = '*',
  callback = function()
    vim.cmd 'redrawstatus'
  end,
})

-- Autocmd to track the end of macro recording
vim.api.nvim_create_autocmd('RecordingLeave', {
  pattern = '*',
  callback = function()
    vim.cmd 'redrawstatus'
  end,
})

vim.api.nvim_create_autocmd('BufWritePost', {
  pattern = '.envrc',
  callback = function(args)
    vim.system({ 'direnv', 'allow', args.file }, { text = true }, function()
      vim.schedule(function()
        -- With NotAShelf/direnv.nvim:
        -- require('direnv').check_direnv()
        -- Or with direnv.vim: vim.cmd("DirenvExport")
        vim.fn.execute '! direnv .'
      end)
    end)
  end,
})
