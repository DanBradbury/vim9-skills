vim9script

if exists('g:loaded_example')
  finish
endif
if v:version < 901
  echoerr 'example.vim requires Vim 9.1 or later'
  finish
endif
g:loaded_example = 1

import autoload 'example.vim' as example

command! Example example.Start()
