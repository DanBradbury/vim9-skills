vim9script

if exists('g:loaded_help_command')
  finish
endif
g:loaded_help_command = 1

command! Present echo 'ok'
command! Missing echo 'missing'
