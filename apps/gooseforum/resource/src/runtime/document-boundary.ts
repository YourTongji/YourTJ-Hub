import type { PagePayload } from '@gooseforum/client'

export function pageRequiresDocumentReload(current: PagePayload, next: PagePayload): boolean {
  const from = current.component
  const to = next.component
  // Unload public scripts before mounting a private campus page, and clear
  // private data from page memory when leaving it.
  const campusBoundary = from !== to && (from === 'campus.home' || to === 'campus.home')
  return campusBoundary || current.layout.umamiEnabled !== next.layout.umamiEnabled
}
