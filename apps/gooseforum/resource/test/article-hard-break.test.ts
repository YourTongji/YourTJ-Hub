// @vitest-environment happy-dom
import { afterEach, expect, test, vi } from 'vitest'
import type Vditor from 'vditor'
import { insertArticleBreak, preserveArticleHardBreaks } from '../src/runtime/article-hard-break'

afterEach(() => {
  window.getSelection()?.removeAllRanges()
  document.body.replaceChildren()
})

test('Shift+Enter leaves composition, modifiers, ranges, and nested formatting to the editor', () => {
  const editor = document.createElement('div')
  editor.contentEditable = 'true'
  editor.innerHTML = '<p data-block="0">甲<em>乙</em></p><blockquote><p data-block="0">丙</p></blockquote>'
  document.body.append(editor)
  const initial = editor.innerHTML
  const anchor = editor.querySelector('p')!.firstChild!
  const selection = window.getSelection()!
  selection.collapse(anchor, 1)
  const tryKey = (options: KeyboardEventInit = {}) => insertArticleBreak(editor,
    new KeyboardEvent('keydown', { key: 'Enter', shiftKey: true, ...options }))
  for (const options of [{ isComposing: true }, { shiftKey: false }, { ctrlKey: true }, { altKey: true },
    { metaKey: true }, { key: 'Tab' }]) expect(tryKey(options)).toBe(false)
  selection.selectAllChildren(anchor.parentNode!)
  expect(selection.isCollapsed).toBe(false)
  expect(tryKey()).toBe(false)
  for (const nested of editor.querySelectorAll('em, blockquote p')) {
    selection.collapse(nested.firstChild, 1)
    expect(tryKey()).toBe(false)
  }
  expect(editor.innerHTML).toBe(initial)
  selection.collapse(anchor, 1)
  const input = vi.fn()
  editor.addEventListener('input', input)
  expect(tryKey()).toBe(true)
  expect(input).toHaveBeenCalledOnce()
  expect(editor.querySelector('p')!.innerHTML).toBe('甲<br><em>乙</em>')
})

test('only the active article normalizes direct paragraph breaks without accumulating markers', () => {
  const lute = { VditorDOM2Md: (html: string) => html, SpinVditorDOM: (html: string) => html }
  let active = false
  preserveArticleHardBreaks({ vditor: { lute } } as unknown as Vditor, () => active)
  const protectedMarkup = '<blockquote><p data-block="0">甲<br>乙</p></blockquote><p data-block="0">丙<br></p>'
  const html = protectedMarkup + '<p data-block="0"><code>a  </code><br>丁  <br>戊</p>'
  expect(lute.VditorDOM2Md(html)).toBe(html)
  active = true
  const marked = lute.VditorDOM2Md(html)
  expect(marked).toBe(protectedMarkup + '<p data-block="0"><code>a  </code>  <br>丁  <br>戊</p>')
  expect(lute.VditorDOM2Md(marked)).toBe(marked)
})

test('caret after a trailing break retains a line box regardless of self-closing tag serialization', () => {
  const lute = {
    VditorDOM2Md: (html: string) => html,
    SpinVditorDOM: (html: string) => html.replace('<wbr><br>', '<wbr>'),
  }
  preserveArticleHardBreaks({ vditor: { lute } } as unknown as Vditor, () => true)
  expect(lute.SpinVditorDOM('<p data-block="0">甲<br><wbr><br></p>'))
    .toBe('<p data-block="0">甲  <br><wbr><br></p>')
})
