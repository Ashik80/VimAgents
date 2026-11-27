" :Claude and :Pi open the agent in the current window, named <project>-<tool>.
" :ClaudeNew and :PiNew start another one, named <project>-<tool>-N.
" When the agent exits, its terminal buffer is wiped.
if exists('g:loaded_vimagents') || !(has('nvim') || has('terminal'))
  finish
endif
let g:loaded_vimagents = 1

command! -nargs=0 Claude call s:Open('claude', 0)
command! -nargs=0 ClaudeNew call s:Open('claude', 1)
command! -nargs=0 Pi call s:Open('pi', 0)
command! -nargs=0 PiNew call s:Open('pi', 1)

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
  if !a:new && len(l:found) > 1 && executable('fzf')
    return s:Pick(l:found)
  endif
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

" Lists every agent in fzf and switches to the one picked. Esc keeps the current buffer.
function! s:Pick(found) abort
  let l:names = {}
  for l:nr in values(a:found)
    let l:names[getbufvar(l:nr, 'vimagents_name')] = l:nr
  endfor
  let l:list = tempname()
  let l:out = tempname()
  call writefile(sort(keys(l:names)), l:list)
  let l:from = bufnr('%')
  hide enew
  let l:picker = bufnr('%')
  let l:cmd = ['sh', '-c', 'fzf < ' . shellescape(l:list) . ' > ' . shellescape(l:out)]
  let l:args = [l:names, l:from, l:picker, l:out, l:list]
  if has('nvim')
    call jobstart(l:cmd, {'term': v:true, 'on_exit': function('s:Picked', l:args)})
  else
    call term_start(l:cmd, {'curwin': 1, 'exit_cb': function('s:Picked', l:args)})
  endif
  call s:Insert()
endfunction

function! s:Picked(names, from, picker, out, list, ...) abort
  let l:choice = filereadable(a:out) ? get(readfile(a:out), 0, '') : ''
  call delete(a:out)
  call delete(a:list)
  " Leave the picker before wiping it: wiping the only buffer in a window closes
  " the window, and with it the tab.
  let l:target = get(a:names, l:choice, a:from)
  if l:target != a:picker && bufexists(l:target)
    execute 'hide buffer' l:target
  endif
  if bufnr('%') == a:picker
    enew
  endif
  execute 'bwipeout!' a:picker
  call s:Insert()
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
