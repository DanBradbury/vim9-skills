vim9script

if exists('g:loaded_good')
  finish
endif
g:loaded_good = 1

import autoload 'good.vim' as good
command! Good good.Start()
