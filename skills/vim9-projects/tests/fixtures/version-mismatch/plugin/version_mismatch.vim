vim9script

if exists('g:loaded_version_mismatch')
  finish
endif
g:loaded_version_mismatch = 1

command! VersionMismatch echo 'ok'
