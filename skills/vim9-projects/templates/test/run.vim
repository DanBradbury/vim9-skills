vim9script
# Minimal Vim9 test runner.
# From the repository root:
#   vim -Nu NONE -i NONE --not-a-term -es -S test/run.vim -c 'cquit 2'
#
# Test files are test/test_*.vim. Each test is a global function:
#   def g:Test_example_opens(): void
#     assert_equal(2, exists(':Example'))
#   enddef

const root: string = expand('<sfile>:p:h:h')
&runtimepath = root .. ',' .. &runtimepath
set nomore noswapfile

var output: list<string> = []

def Print(line: string)
  output->add(line)
  # writefile('/dev/stdout') works when stdout is a file or a terminal.
  # Some captured pipes reject it, so fall back to :echo.
  if has('unix')
    try
      writefile([line], '/dev/stdout', 'a')
      return
    catch
    endtry
  endif
  echo line
enddef

def Finish(failures: number)
  writefile(output, root .. '/test/results.log')
  if failures > 0
    cquit 1
  endif
  qall!
enddef

# Compile every :def in plugin/ and autoload/ so a type error fails the run
# even when no test calls that function.
var compile_errors: list<string> = []
const sources: list<string> = glob(root .. '/plugin/*.vim', true, true)
  + glob(root .. '/autoload/**/*.vim', true, true)
for path in sources
  var rel = path[len(root) + 1 :]->tr('\', '/')
  try
    execute 'runtime' fnameescape(rel)
    var pattern = '\V' .. escape(rel, '\') .. '\$'
    var info = getscriptinfo({name: pattern})
    if !info->empty()
      for fn in getscriptinfo({sid: info[0].sid})[0].functions
        try
          execute 'defcompile' fn
        catch
          compile_errors->add($'{rel}: {fn}: {v:exception}')
        endtry
      endfor
    endif
  catch
    compile_errors->add($'{rel}: {v:exception}')
  endtry
endfor

for file in glob(root .. '/test/test_*.vim', true, true)
  execute 'source' fnameescape(file)
endfor

const tests: list<string> = getcompletion('g:Test_', 'function')
  ->map((_, n) => substitute(n, '(.*', '', ''))
  ->sort()

var failed = empty(tests) || !empty(compile_errors) ? 1 : 0
var passed = 0
for err in compile_errors
  Print('COMPILE ' .. err)
endfor
if empty(tests)
  Print('No Test_* functions found')
endif

for name in tests
  v:errors = []
  try
    call(name, [])
  catch
    v:errors->add($'Uncaught exception: {v:exception} @ {v:throwpoint}')
  endtry
  if empty(v:errors)
    passed += 1
    Print('PASS ' .. name)
  else
    failed += 1
    Print('FAIL ' .. name)
    for e in v:errors
      Print('    ' .. e)
    endfor
  endif
  silent! only!
  silent! %bwipe!
endfor

Print($'{passed} passed, {len(tests) - passed} failed, {len(tests)} total')
Finish(failed)
