-- voice-typing: native dictation at the caret (Neovim client of the local daemon).
--
-- The plugin is a normal runtimepath plugin (lua/, plugin/, doc/): `plugin/voice_typing.lua`
-- runs setup() with the defaults, and `opts` below is applied on top. Nothing is bound
-- except the mapping listed here. The compositor's voice key (Ctrl+Super+Alt+D ->
-- `voicectl hotkey`) also lands in this editor: Insert mode starts a session, Normal mode
-- enters Insert and starts, a live session stops. While listening you get a badge at the
-- caret and a segment in the statusline (see lua/plugins/mini.lua).
--
-- TODO(dustin) publishing: once integrations/neovim is hosted as its own repository
-- (git subtree split --prefix=integrations/neovim), replace the conditional below with
--   { 'dabstractor/voice-typing.nvim', main = 'voice_typing', opts = { ... } }
-- Until then the shared config only loads it where a voice-typing checkout exists.
local opts = {
  mappings = { { mode = 'i', lhs = '<M-d>', desc = 'Voice: start/stop dictation' } },
}
local local_dir = vim.fn.expand '~/projects/voice-typing/integrations/neovim'
if vim.fn.isdirectory(local_dir) == 0 then
  return {} -- no voice-typing on this machine
end
return {
  name = 'voice-typing',
  dir = local_dir,
  lazy = false,
  main = 'voice_typing',
  opts = opts,
}
