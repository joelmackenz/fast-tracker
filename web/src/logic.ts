// The widget's rules, the same as in powershell/. Nothing here touches the page.

export interface Bar {
  id: string
  label: string
  value: number
  max: number
}

export interface Group {
  id: string
  label: string
  bars: Bar[]
}

export interface Progress {
  app?: string
  groups: Group[]
}

export const COLOURS = [
  { name: 'Blue', hex: '#4C9AFF' },
  { name: 'Green', hex: '#3DD68C' },
  { name: 'Yellow', hex: '#FFB224' },
  { name: 'Red', hex: '#F76B6B' },
  { name: 'Purple', hex: '#A78BFA' },
  { name: 'Teal', hex: '#2DD4BF' },
  { name: 'Orange', hex: '#FF8A4C' },
  { name: 'Pink', hex: '#F472B6' },
]

/** How full a bar is, from 0 to 100. */
export function getPercent(bar: Bar): number {
  const value = Number(bar.value)
  const max = Number(bar.max)
  if (Number.isNaN(value) || Number.isNaN(max)) throw new Error(`"${bar.label}" needs a number`)
  if (max <= 0) return 0
  return Math.max(0, Math.min(100, (100 * value) / max))
}

/** The name a bar's colour is saved under. */
export const colourKey = (group: Group, bar: Bar) => `${group.id}/${bar.id}`

/** The bar's saved colour. A new bar takes the next colour in the list, which is added to colours. */
export function getBarColour(colours: Record<string, string>, key: string): string {
  return (colours[key] ??= COLOURS[Object.keys(colours).length % COLOURS.length].hex)
}

/** The first name that isn't blank. */
export const pickName = (...names: (string | undefined)[]) => names.find((name) => name?.trim()) ?? ''

/**
 * A full web address, or nothing if the text isn't one.
 * Only web links are allowed, so the button can never run a script.
 */
export function getLaunchUrl(text: string): string | undefined {
  let address = text.trim()
  if (!address) return
  if (!/^[a-z][a-z0-9+.-]*:\/\//i.test(address)) {
    const scheme = /^(localhost|127\.0\.0\.1)([:/]|$)/i.test(address) ? 'http' : 'https'
    address = `${scheme}://${address}`
  }
  if (!URL.canParse(address)) return
  const url = new URL(address)
  if (url.protocol === 'http:' || url.protocol === 'https:') return url.href
}
