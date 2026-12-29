vim9script

if exists('g:loaded_help_filename')
  finish
endif
g:loaded_help_filename = 1

command! HelpFilename echo 'ok'
