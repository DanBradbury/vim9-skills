#!/bin/sh
# Run the Vim9 suite headless. Usage: ./run-tests.sh
# VIM_BIN=/path/to/vim ./run-tests.sh
cd "$(dirname "$0")" || exit 2
exec "${VIM_BIN:-vim}" -Nu NONE -i NONE --not-a-term -es \
  -S test/run.vim -c 'cquit 2' </dev/null
