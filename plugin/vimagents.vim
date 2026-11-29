" :Claude and :Pi open the agent in the current window, named <project>-<tool>.
" :ClaudeNew and :PiNew start another one, named <project>-<tool>-N.
" :AgentList picks between this project's running agents.
" When the agent exits, its terminal buffer is wiped.
if exists('g:loaded_vimagents') || !(has('nvim') || has('terminal'))
  finish
endif
let g:loaded_vimagents = 1

command! -nargs=0 Claude call s:Open('claude', 0)
command! -nargs=0 ClaudeNew call s:Open('claude', 1)
command! -nargs=0 Pi call s:Open('pi', 0)
command! -nargs=0 PiNew call s:Open('pi', 1)
command! -nargs=0 AgentList call s:Pick()

function! s:Open(tool, new) abort
  if !executable(a:tool)
    echohl ErrorMsg | echomsg a:tool . ' is not in PATH' | echohl None
    return
  endif
  let l:base = fnamemodify(getcwd(), ':t') . '-' . a:tool
  " Map each existing agent buffer's index (1 = no suffix) to its buffer number.
  let l:found = {}
  for l:info in getbufinfo()
    let l:index = s:Index(getbufvar(l:info.bufnr, 'vimagents_name', ''), l:base)
    if l:index > 0
      let l:found[l:index] = l:info.bufnr
    endif
  endfor
  if !a:new && has_key(l:found, 1)
    execute 'hide buffer' l:found[1]
    return s:Insert()
  endif
  let l:index = max(keys(l:found)) + 1
  let l:name = l:index == 1 ? l:base : l:base . '-' . l:index

  " :hide keeps a running agent alive when it is replaced in this window.
  let l:from = bufnr('%')
  hide enew
  if has('nvim')
    call jobstart([a:tool], {'term': v:true, 'on_exit': function('s:Exited', [l:name])})
    let l:old = bufname('%')
    call nvim_buf_set_name(0, l:name)
    let l:agent = bufnr('%')
    " Renaming leaves an empty copy under the old name; Ctrl-^ would reopen it as a new agent.
    for l:info in getbufinfo()
      if l:info.name ==# l:old && l:info.bufnr != l:agent
        execute 'bwipeout!' l:info.bufnr
      endif
    endfor
    " Show the original buffer once, then the agent again, so Ctrl-^ returns to it.
    execute 'hide buffer' l:from
    execute 'hide buffer' l:agent
  else
    call term_start([a:tool], {'curwin': 1, 'term_name': l:name, 'exit_cb': function('s:Exited', [l:name])})
  endif
  let b:vimagents_name = l:name
  call s:Insert()
endfunction

" Neovim opens terminals in Normal mode; Vim already enters Terminal-Job mode on its own.
function! s:Insert() abort
  if has('nvim')
    startinsert
  endif
endfunction

" Lists this project's running agents in fzf and switches to the one picked. Esc keeps the current buffer.
" Neovim shows the picker in a small floating window, Vim in a split below.
function! s:Pick() abort
  if !executable('fzf')
    echohl ErrorMsg | echomsg 'fzf is not in PATH' | echohl None
    return
  endif
  " Agents of this project only: <project>-<tool>, or <project>-<tool>-N.
  let l:prefix = fnamemodify(getcwd(), ':t') . '-'
  let l:names = {}
  for l:info in getbufinfo()
    let l:name = getbufvar(l:info.bufnr, 'vimagents_name', '')
    if strpart(l:name, 0, len(l:prefix)) ==# l:prefix
      let l:names[l:name] = l:info.bufnr
    endif
  endfor
  if empty(l:names)
    echomsg 'no agent is running for this project'
    return
  endif
  let l:list = tempname()
  call writefile(sort(keys(l:names)), l:list)
  let l:state = {'names': l:names, 'list': l:list, 'output': tempname(),
        \ 'window': win_getid(), 'buffer': -1}
  let l:cmd = [&shell, &shellcmdflag,
        \ 'fzf < ' . shellescape(l:list) . ' > ' . shellescape(l:state.output)]
  let l:height = max([4, min([&lines - 4, len(l:names) + 2])])
  try
    if has('nvim')
      let l:state.buffer = nvim_create_buf(v:false, v:true)
      let l:width = max([1, min([&columns - 2, float2nr(&columns * 0.8)])])
      call nvim_open_win(l:state.buffer, v:true, {
            \ 'relative': 'editor', 'width': l:width, 'height': l:height,
            \ 'col': max([0, (&columns - l:width) / 2 - 1]),
            \ 'row': max([0, (&lines - l:height) / 2 - 1]),
            \ 'style': 'minimal', 'border': 'single'})
      setlocal winhighlight=Normal:Normal,FloatBorder:Normal
      if termopen(l:cmd, {'on_exit': function('s:PickerExited', [l:state])}) <= 0
        throw 'Could not start fzf.'
      endif
    else
      botright new
      execute 'resize ' . l:height
      let l:state.buffer = term_start(l:cmd, {'curwin': 1, 'exit_cb': function('s:PickerExited', [l:state])})
      if l:state.buffer <= 0
        let l:state.buffer = bufnr('%')
        throw 'Could not start fzf.'
      endif
    endif
    startinsert
  catch
    if l:state.buffer > 0 && bufexists(l:state.buffer)
      execute 'silent! bwipeout!' l:state.buffer
    endif
    call win_gotoid(l:state.window)
    call delete(l:list)
    call delete(l:state.output)
    echohl ErrorMsg | echomsg v:exception | echohl None
  endtry
endfunction

function! s:PickerExited(state, ...) abort
  " Defer cleanup until the terminal has finished processing its exit.
  call timer_start(0, function('s:Picked', [a:state]))
endfunction

function! s:Picked(state, timer) abort
  let l:selection = filereadable(a:state.output) ? readfile(a:state.output) : []
  call delete(a:state.output)
  call delete(a:state.list)
  if bufexists(a:state.buffer)
    execute 'silent! bwipeout!' a:state.buffer
  endif
  if !win_gotoid(a:state.window)
    return
  endif
  let l:target = get(a:state.names, get(l:selection, 0, ''), 0)
  if l:target > 0 && bufexists(l:target)
    call s:Focus(l:target)
  endif
endfunction

function! s:Focus(buffer) abort
  let l:windows = win_findbuf(a:buffer)
  if empty(l:windows)
    execute 'hide buffer' a:buffer
  else
    call win_gotoid(l:windows[0])
  endif
  startinsert
endfunction

" Returns 1 for <base>, N for <base>-N, and 0 for anything else.
function! s:Index(name, base) abort
  if a:name ==# a:base
    return 1
  endif
  let l:prefix = a:base . '-'
  if strpart(a:name, 0, len(l:prefix)) ==# l:prefix && strpart(a:name, len(l:prefix)) =~# '^\d\+$'
    return str2nr(strpart(a:name, len(l:prefix)))
  endif
  return 0
endfunction

function! s:Exited(name, ...) abort
  for l:info in getbufinfo()
    if getbufvar(l:info.bufnr, 'vimagents_name') ==# a:name
      execute 'bwipeout!' l:info.bufnr
    endif
  endfor
endfunction
