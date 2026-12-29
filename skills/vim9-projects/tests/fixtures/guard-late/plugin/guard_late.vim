vim9script

command! GuardLate echo 'too early'

if exists('g:loaded_guard_late')
  finish
endif
g:loaded_guard_late = 1
