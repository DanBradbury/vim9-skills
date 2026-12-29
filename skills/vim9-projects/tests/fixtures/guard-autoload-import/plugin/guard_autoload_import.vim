vim9script

import autoload 'guard_autoload_import.vim' as fixture

if exists('g:loaded_guard_autoload_import')
  finish
endif
g:loaded_guard_autoload_import = 1

command! GuardAutoload fixture.Start()
