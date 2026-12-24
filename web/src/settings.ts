import { COLOURS } from './logic'

/** The visitor's saved choices. */
export interface Settings {
  /** Where the card was left, if it has been moved. */
  position?: { left: number; top: number }
  /** Bar colours, by colourKey. */
  colours: Record<string, string>
  appName: string
  launchUrl: string
}

const KEY = 'fast-tracker'

const asText = (value: unknown) => (typeof value === 'string' ? value : '')

export function readSettings(): Settings {
  const settings: Settings = { colours: {}, appName: '', launchUrl: '' }
  try {
    const saved = JSON.parse(localStorage.getItem(KEY) ?? '{}')
    settings.appName = asText(saved.appName)
    settings.launchUrl = asText(saved.launchUrl)
    if (Number.isFinite(saved.position?.left) && Number.isFinite(saved.position?.top)) {
      settings.position = { left: saved.position.left, top: saved.position.top }
    }
    for (const [key, hex] of Object.entries(saved.colours ?? {})) {
      const known = COLOURS.find((colour) => colour.hex === hex)
      if (known) settings.colours[key] = known.hex
    }
  } catch {
    // Damaged or blocked settings should not stop the card opening.
  }
  return settings
}

export function saveSettings(settings: Settings) {
  try {
    localStorage.setItem(KEY, JSON.stringify(settings))
  } catch {
    // With storage blocked or full, choices still last until the page closes.
  }
}
