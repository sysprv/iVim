" Runs inside iVim, sourced from .vimrc by scripts/smoke-test.sh.
" Test functions are called in the order below; they use vim's assert_*().  To
" wait for something, a test returns a list of steps [condition, command]: the
" command runs when the condition is true.
" Results go to ~/smoke.out: "ok <name>" or "FAIL <name>: <why>", then "done".
"
" ~/smoke.state is rewritten all the time with "<pid>|<file>|<buffers>", so
" that the shell script can see what vim is doing, and ~/smoke.focus when vim
" gets or loses the focus.  When ~/smoke.quiet exists, vim does nothing for 8 s.
" When ~/smoke.quit exists, it starts a terminal and quits.

let s:tests = ['Startup', 'Features', 'System', 'SystemList', 'ShellError',
      \ 'ReadShellCommand', 'Pipe', 'Job', 'JobSleep', 'JobStop', 'Ctags', 'Terminal',
      \ 'TerminalWipe', 'TerminalWipeBusy', 'Guifont',
      \ 'WriteFile', 'Runtime', 'Python', 'Vsplit', 'Undotree',
      \ 'Dialog', 'SwapFile']

" errors shown while starting (E484: ..., Error detected ...)
func s:Startup() abort
  call assert_notmatch('\<E\d\+:', execute('messages'))
endfunc

func s:Features() abort
  for l:f in ['ivim', 'ios', 'gui_ios', 'gui_running', 'terminal', 'job',
        \ 'channel', 'timers', 'reltime', 'termguicolors', 'vim9script']
    call assert_equal(1, has(l:f), l:f)
  endfor
  for l:f in ['mac', 'osx', 'clientserver']
    call assert_equal(0, has(l:f), l:f)
  endfor
endfunc

func s:System() abort
  call assert_equal("hi\n", system('echo hi'))
  call assert_equal(0, v:shell_error)
  call assert_equal("hi\n", system('/bin/echo hi'))
endfunc

func s:SystemList() abort
  call assert_equal("a  b\n", system(['echo', 'a  b']))
endfunc

func s:ShellError() abort
  call system('ls /no/such/dir')
  call assert_notequal(0, v:shell_error)
endfunc

" also: no colour codes from ls (command environment)
func s:ReadShellCommand() abort
  call mkdir($HOME .. '/smoke.d/sub', 'p')
  new
  silent read !ls smoke.d
  call assert_equal(['', 'sub'], getline(1, '$'))
  bwipeout!
endfunc

func s:Pipe() abort
  new
  call setline(1, ['b', 'a'])
  silent %!sort
  call assert_equal(['a', 'b'], getline(1, '$'))
  bwipeout!
endfunc

func s:Job() abort
  let g:smoke_out = []
  let g:smoke_exit = -1
  call job_start(['echo', 'from job'], #{
        \ out_cb: {_, l -> add(g:smoke_out, l)},
        \ exit_cb: {_, s -> execute('let g:smoke_exit = ' .. s)}})
  return [['g:smoke_exit != -1 && !empty(g:smoke_out)',
        \ 'call assert_equal([["from job"], 0], [g:smoke_out, g:smoke_exit])']]
endfunc

" output of a running command is read during :sleep, and a terminal is updated
func s:JobSleep() abort
  let g:smoke_out = []
  call writefile(['while running'], 'smoke.running')
  let l:job = job_start('tail -f smoke.running',
        \ #{out_cb: {_, l -> add(g:smoke_out, l)}})
  let s:term = term_start('ivish', #{term_rows: 5})
  for l:i in range(60)
    sleep 50m
    if !empty(g:smoke_out) && s:TermText() =~ '^\$'
      break
    endif
  endfor
  call assert_equal(['while running'], g:smoke_out)
  call assert_match('^\$', s:TermText())
  call job_stop(l:job)
  exe 'bwipeout!' s:term
endfunc

" "tail -f" waits in a system call that is hard to interrupt; the last one is
" stopped before it has really started
func s:JobStop() abort
  let s:jobs = [job_start('cat'), job_start('tail -f smoke.out')]
  return [
        \ ['reltimefloat(reltime(s:since)) > 0.5',
        \  'call job_stop(s:jobs[0], "kill") | call job_stop(s:jobs[1])'],
        \ ['job_status(s:jobs[0]) == "dead" && job_status(s:jobs[1]) == "dead"',
        \  'call add(s:jobs, job_start("cat")) | call job_stop(s:jobs[2])'],
        \ ['job_status(s:jobs[2]) == "dead"',
        \  'call assert_equal(["kill", "term"], [job_info(s:jobs[0]).termsig, job_info(s:jobs[2]).termsig])']]
endfunc

func s:Ctags() abort
  call writefile(['int smoke(void) { return 0; }'], 'smoke.c')
  silent ictags -f smoke.tags smoke.c
  call assert_match('\nsmoke\t', "\n" .. join(readfile('smoke.tags'), "\n"))
  call assert_match('^smoke\t', system('ctags -f - smoke.c'))
  call assert_match('Exuberant', system('ctags --version'))
endfunc

func s:TermText() abort
  return join(map(range(1, 10), 'term_getline(s:term, v:val)'), "\n")
endfunc

func s:Terminal() abort
  let s:term = term_start('ivish', #{term_rows: 10})
  return [
        \ ['s:TermText() =~ "^\\$"',
        \  'call term_sendkeys(s:term, "echo from-ivish | tr f F\r")'],
        \ ['s:TermText() =~ "\\nFrom-ivish"',
        \  'call term_sendkeys(s:term, "exit\r")'],
        \ ['term_getstatus(s:term) =~ "finished"', 'exe "bwipeout!" s:term']]
endfunc

" wiping out a running terminal ends its shell, and a half-typed line isn't run
func s:TerminalWipe() abort
  let s:term = term_start('ivish', #{term_rows: 10})
  let s:job = term_getjob(s:term)
  return [
        \ ['s:TermText() =~ "^\\$"',
        \  'call term_sendkeys(s:term, "touch smoke.half")'],
        \ ['s:TermText() =~ "half"', 'exe "bwipeout!" s:term'],
        \ ['job_status(s:job) == "dead"',
        \  'call assert_equal([0, 0], [bufexists(s:term), filereadable("smoke.half")])']]
endfunc

func s:TerminalWipeBusy() abort
  let s:term = term_start('ivish', #{term_rows: 10})
  let s:job = term_getjob(s:term)
  return [
        \ ['s:TermText() =~ "^\\$"',
        \  'call term_sendkeys(s:term, "tail -f smoke.out\r")'],
        \ ['s:TermText() =~ "ok JobStop"', 'exe "bwipeout!" s:term'],
        \ ['job_status(s:job) == "dead"', 'call s:System()']]
endfunc

" a size with a decimal point, and a font name that isn't the full one
func s:Guifont() abort
  set guifont=Menlo:h14.0
  let s:columns = &columns
  set guifont=Menlo:h7.0
  return [['&columns > s:columns', 'set guifont=Menlo:h14.0'],
        \ ['&columns == s:columns', '']]
endfunc

func s:WriteFile() abort
  edit smoke.txt
  call setline(1, ['blåbær', '日本'])
  silent write
  bwipeout
  call assert_equal(['blåbær', '日本'], readfile('smoke.txt'))
endfunc

func s:Runtime() abort
  help ios
  call assert_equal('help', &buftype)
  bwipeout
  edit smoke.c
  call assert_equal('c', &filetype)
  call assert_equal('c', get(b:, 'current_syntax', ''))
  bwipeout
endfunc

" the library, binary modules, the vim module, and a plugin that uses python
func s:Python() abort
  call assert_equal(1, has('python3'))
  call assert_equal('ios', py3eval('__import__("sys").platform'))
  call assert_match('/iVim.app/iVim$', py3eval('__import__("sys").executable'))
  py3 import ctypes, hashlib, json, sqlite3, ssl, zlib, vim
  call assert_equal([1, #{a: 'å'}], py3eval('json.loads("[1, {\"a\": \"å\"}]")'))
  call assert_equal(64, py3eval('len(hashlib.sha256(b"x").hexdigest())'))
  call assert_equal([[2]], py3eval(
        \ '[list(r) for r in sqlite3.connect(":memory:").execute("select 1+1")]'))
  new
  py3 vim.current.buffer[:] = ['b', 'a']
  py3do return line.upper()
  call assert_equal(['B', 'A'], getline(1, '$'))
  call assert_fails('py3 raise ValueError("no")', 'Traceback')
  set filetype=python
  let g:pythoncomplete_allow_import = 1
  call setline(1, ['import os', 'os.'])
  call cursor(2, 3)
  call assert_match('getcwd', string(python3complete#Complete(0, 'getcw')))
  bwipeout!
endfunc

" no columns lost to scrollbars, which iVim doesn't have
func s:Vsplit() abort
  let l:columns = &columns
  vnew
  call assert_equal(l:columns, &columns)
  bwipeout
endfunc

" the bundled plugin; its diff panel runs an external diff
func s:Undotree() abort
  packadd undotree
  let g:undotree_DiffCommand = '/usr/bin/diff -u'
  enew
  call setline(1, 'first')
  let &undolevels = &undolevels
  call append(1, 'second')
  silent undo
  call append(1, 'other branch')
  UndotreeToggle
  let l:panels = map(getbufinfo(#{bufloaded: 1}),
        \ 'v:val.name =~ "undotree_\\|diffpanel_" ? getbufline(v:val.bufnr, 1, "$") : []')
  let l:text = join(flattennew(l:panels), "\n")
  call assert_match('>3<', l:text)
  call assert_match('\n+other branch', l:text)
  UndotreeToggle
  bwipeout!
endfunc

" a question is asked, and not answered by itself
func s:Dialog() abort
  call feedkeys('n', 'L')
  call assert_equal(2, confirm('Really?', "&Yes\n&No\n&Cancel"))
endfunc

" vim removes a swap file without changes when the vim that left it has ended
" (process 1 isn't iVim), and asks when there are changes
func s:SwapFile() abort
  let s:asked = 0
  augroup smoke
    autocmd SwapExists * let s:asked += 1 | let v:swapchoice = 'e'
  augroup END
  call writefile(['saved'], 'smoke.swap')
  for l:changed in [0, 1]
    silent edit smoke.swap
    if l:changed
      call setline(1, 'unsaved')
      silent preserve
    endif
    let l:name = swapname('%')
    let l:swap = readblob(l:name)
    bwipeout!
    " b0_pid in struct block0, memline.c
    let l:swap[24:27] = 0z01000000
    call writefile(l:swap, l:name)
    silent edit smoke.swap
    call assert_equal(l:changed, s:asked, 'changed: ' .. l:changed)
    bwipeout!
    call delete(l:name)
  endfor
  autocmd! smoke
endfunc

func s:Log(line) abort
  call writefile([a:line], $HOME .. '/smoke.out', 'a')
endfunc

" start the next test
func s:Next(_) abort
  if empty(s:tests)
    silent! only!
    call s:Log('done')
    return
  endif
  let s:name = remove(s:tests, 0)
  let v:errors = []
  let s:steps = []
  try
    let l:steps = call('s:' .. s:name, [])
    let s:steps = type(l:steps) == v:t_list ? l:steps : []
  catch
    call add(v:errors, v:exception .. ' at ' .. v:throwpoint)
  endtry
  let s:since = reltime()
  call s:Poll(0)
endfunc

" do the steps of the current test, then report it
func s:Poll(_) abort
  if !empty(s:steps) && empty(v:errors)
    let [l:condition, l:command] = s:steps[0]
    try
      if eval(l:condition)
        exe l:command
        call remove(s:steps, 0)
        let s:since = reltime()
      elseif reltimefloat(reltime(s:since)) > 10
        call add(v:errors, 'timeout: ' .. l:condition)
      endif
    catch
      call add(v:errors, v:exception)
    endtry
    call timer_start(50, function('s:Poll'))
    return
  endif
  call s:Log(empty(v:errors) ? 'ok ' .. s:name :
        \ 'FAIL ' .. s:name .. ': ' .. join(v:errors, '; '))
  call timer_start(10, function('s:Next'))
endfunc

autocmd FocusGained * call writefile(['focus'], $HOME .. '/smoke.focus')
autocmd FocusLost * call writefile(['no focus'], $HOME .. '/smoke.focus')

" timers and a blinking cursor make vim check the focus again
func s:Quiet() abort
  call delete($HOME .. '/smoke.quiet')
  call timer_stopall()
  set guicursor+=a:blinkon0
  call timer_start(8000,
        \ {_ -> timer_start(200, function('s:State'), #{repeat: -1})})
endfunc

func s:State(_) abort
  if filereadable($HOME .. '/smoke.quiet')
    call s:Quiet()
    return
  endif
  if filereadable($HOME .. '/smoke.quit')
    call timer_stopall()
    call term_start('ivish')
    call timer_start(1500, {_ -> execute('qall!')})
    return
  endif
  let l:bufs = map(getbufinfo(#{buflisted: 1}), 'fnamemodify(v:val.name, ":t")')
  call writefile([join([getpid(), expand('%:t'), join(l:bufs, ',')], '|')],
        \ $HOME .. '/smoke.state')
endfunc

" some tests cause errors; the simulator beeps on the Mac's speakers
set belloff=all

call timer_start(200, function('s:State'), #{repeat: -1})
" iVim restores the last session after startup and shows its intro
if filereadable($HOME .. '/smoke.run')
  call delete($HOME .. '/smoke.run')
  call s:Log('version ' .. v:versionlong)
  call timer_start(2000, function('s:Next'))
endif
