import type Vditor from 'vditor'

/** A paragraph caret and a text caret must produce the same explicit break.
 * Vditor otherwise inserts a plain LF for the first, and leaves the second
 * to the browser (a br in Chromium, sometimes a new paragraph in WebKit).
 * Keep IME, selection replacement, lists and formatted spans on their native path.
 */
export function insertArticleBreak(editor: HTMLElement, event: KeyboardEvent): boolean {
  if (event.key !== 'Enter' || !event.shiftKey || event.metaKey || event.ctrlKey || event.altKey ||
      event.isComposing || event.defaultPrevented || !editor.isContentEditable) return false
  const selection = editor.ownerDocument.getSelection()
  if (!selection?.isCollapsed || !selection.rangeCount) return false
  const range = selection.getRangeAt(0)
  const node = range.startContainer
  const paragraph = node.nodeType === Node.TEXT_NODE ? node.parentElement : node
  if (!(paragraph instanceof HTMLParagraphElement) || paragraph.parentElement !== editor ||
      !paragraph.hasAttribute('data-block')) return false

  const br = editor.ownerDocument.createElement('br')
  range.insertNode(br)
  // A terminal br alone has no following line box for a caret. The second,
  // empty br only holds the caret and must not become a second hard break.
  const rest = br.nextSibling
  if (!rest || (rest instanceof Text && !rest.length && !rest.nextSibling)) br.after(br.cloneNode())
  range.setStartAfter(br)
  range.collapse(true)
  editor.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertLineBreak' }))
  return true
}

// Only pass Markdown's two spaces to the converter. Never inject them
// into the live editor, which must keep the DOM selection unchanged.
export function preserveArticleHardBreaks(v: Vditor, active: () => boolean) {
  const lute = v.vditor.lute
  for (const method of ['SpinVditorDOM', 'VditorDOM2Md'] as const) {
    const convert = lute[method].bind(lute)
    lute[method] = (html: string) => {
      if (!active() || !html.includes('<br')) return convert(html)
      const template = document.createElement('template')
      template.innerHTML = html
      let changed = false
      let trailingCaret = false
      for (const br of template.content.querySelectorAll('p[data-block] > br')) {
        if (br.parentNode?.parentNode !== template.content || !br.previousSibling || !br.nextSibling) continue
        const next = br.nextSibling
        if (next.nodeName === 'WBR' && next.nextSibling?.nodeName === 'BR' && !next.nextSibling.nextSibling) {
          trailingCaret = true
        }
        if (br.previousSibling.nodeType !== Node.TEXT_NODE || !br.previousSibling.textContent?.endsWith('  ')) {
          br.before('  ')
          changed = true
        }
      }
      const result = convert(changed ? template.innerHTML : html)
      if (method !== 'SpinVditorDOM' || !trailingCaret) return result
      template.innerHTML = result
      const caret = template.content.querySelector('p > br + wbr:last-child')
      if (caret?.parentNode?.parentNode !== template.content) return result
      caret.after(document.createElement('br'))
      return template.innerHTML
    }
  }
}
