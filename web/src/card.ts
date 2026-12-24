import { COLOURS, colourKey, getBarColour, getLaunchUrl, getPercent, pickName, type Bar, type Progress } from './logic'
import { readSettings, saveSettings } from './settings'

/** The gap between the card and the corner it starts in. */
const MARGIN = 16
/** How far an arrow key moves the card. */
const STEP = 16

/** Makes an element. Children given as text are added as text, never as HTML. */
function make<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  props: Partial<HTMLElementTagNameMap[K]> = {},
  ...children: (Node | string)[]
): HTMLElementTagNameMap[K] {
  const element = Object.assign(document.createElement(tag), props)
  element.append(...children)
  return element
}

const clamp = (value: number, max: number) => Math.max(0, Math.min(value, max))

function makeBar(bar: Bar, colour: string) {
  const percent = getPercent(bar)
  const fill = make('div', { className: 'fill' })
  fill.style.width = `${percent}%`
  fill.style.background = colour

  const track = make('div', { className: 'track', role: 'progressbar', ariaLabel: bar.label }, fill)
  track.ariaValueNow = `${Math.round(percent)}`
  return make(
    'div',
    { className: 'bar' },
    make('div', { className: 'bar-text' }, make('span', {}, bar.label), make('span', { className: 'quiet' }, `${Math.round(percent)}%`)),
    track,
  )
}

/** The visible part of the page, without its scroll bars. */
const screenWidth = () => document.documentElement.clientWidth
const screenHeight = () => document.documentElement.clientHeight

/**
 * Adds the card to root, until removed is aborted. fallbackName is used when neither the visitor
 * nor the data names the app.
 */
export function openCard(
  root: ShadowRoot,
  data: Progress,
  fallbackName: string,
  removed: AbortSignal,
  onClose: () => void,
) {
  const settings = readSettings()
  // Set once the data has been shown, so the settings only list bars that work.
  let shown: Progress | undefined

  const dot = make('span', { className: 'dot', role: 'img' })
  const title = make('h2', { className: 'title' })
  const gear = make('button', { type: 'button', className: 'icon', title: 'Settings', ariaLabel: 'Settings', ariaExpanded: 'false' }, '⚙')
  const close = make('button', { type: 'button', className: 'icon', title: 'Close', ariaLabel: 'Close' }, '✕')
  const groups = make('div')
  const launch = make('button', { type: 'button', className: 'launch' })
  const card = make(
    'section',
    { className: 'card', tabIndex: 0, ariaLabel: 'Progress card. Arrow keys move it.' },
    make('header', {}, dot, title, gear, close),
    groups,
    launch,
  )

  const colourRows = make('div')
  const nameBox = make('input', { type: 'text', value: settings.appName })
  const urlBox = make('input', { type: 'text', inputMode: 'url', value: settings.launchUrl })
  const panel = make(
    'section',
    { className: 'panel', hidden: true, tabIndex: -1, ariaLabel: 'Settings' },
    make('h2', {}, 'Settings'),
    colourRows,
    make('label', { className: 'field' }, "App name (blank uses the app's own)", nameBox),
    make('label', { className: 'field' }, 'App link (URL)', urlBox),
  )

  const reopen = make('button', { type: 'button', className: 'launch reopen', hidden: true })

  function updateName() {
    const name = pickName(settings.appName, shown?.app, fallbackName)
    title.textContent = name
    launch.textContent = `Go to ${name}`
    reopen.textContent = `Open ${name}`
  }

  function setStatus(text: string, connected: boolean) {
    dot.classList.toggle('connected', connected)
    dot.title = text
    dot.ariaLabel = text
  }

  function showProgress() {
    try {
      if (!Array.isArray(data?.groups)) throw new Error('The data has no groups')
      // Built first, so bad data leaves the old bars on screen.
      const elements = data.groups.flatMap((group) => [
        make('h3', { className: 'group' }, group.label),
        ...group.bars.map((bar) => makeBar(bar, getBarColour(settings.colours, colourKey(group, bar)))),
      ])
      groups.replaceChildren(...elements)
      shown = data
      saveSettings(settings)
      setStatus('Connected', true)
    } catch (error) {
      setStatus(`No data: ${error instanceof Error ? error.message : error}`, false)
    }
    updateName()
  }

  function moveTo(left: number, top: number) {
    card.style.left = `${clamp(left, screenWidth() - card.offsetWidth)}px`
    card.style.top = `${clamp(top, screenHeight() - card.offsetHeight)}px`
  }

  /** Uses the saved position, or the bottom right corner if that is off-screen. */
  function place() {
    const right = screenWidth() - card.offsetWidth
    const bottom = screenHeight() - card.offsetHeight
    const saved = settings.position
    if (saved && saved.left >= 0 && saved.top >= 0 && saved.left <= right && saved.top <= bottom) {
      moveTo(saved.left, saved.top)
    } else {
      moveTo(right - MARGIN, bottom - MARGIN)
    }
  }

  function savePosition() {
    const { left, top } = card.getBoundingClientRect()
    settings.position = { left, top }
    saveSettings(settings)
  }

  function makeColourRow(label: string, key: string) {
    const current = getBarColour(settings.colours, key)
    const swatch = make('span', { className: 'swatch' })
    swatch.style.background = current
    const select = make('select')
    for (const { name, hex } of COLOURS) {
      const option = make('option', { value: hex, selected: hex === current }, name)
      option.style.background = hex
      select.append(option)
    }
    select.addEventListener('change', () => {
      settings.colours[key] = select.value
      swatch.style.background = select.value
      showProgress()
    })
    return make('label', { className: 'colour-row' }, make('span', {}, label), swatch, select)
  }

  function closeSettings() {
    panel.hidden = true
    gear.ariaExpanded = 'false'
  }

  function openSettings() {
    colourRows.replaceChildren(
      ...(shown?.groups ?? []).flatMap((group) => group.bars.map((bar) => makeColourRow(bar.label, colourKey(group, bar)))),
    )
    panel.hidden = false
    gear.ariaExpanded = 'true'
    // Below the gear, moved in as far as needed to fit on the screen.
    const under = gear.getBoundingClientRect()
    panel.style.left = `${clamp(under.left, screenWidth() - panel.offsetWidth)}px`
    panel.style.top = `${clamp(under.bottom, screenHeight() - panel.offsetHeight)}px`
    panel.focus()
  }

  gear.addEventListener('click', () => (panel.hidden ? openSettings() : closeSettings()))

  panel.addEventListener('keydown', (event) => {
    if (event.key !== 'Escape') return
    closeSettings()
    gear.focus()
  })

  nameBox.addEventListener('input', () => {
    settings.appName = nameBox.value
    saveSettings(settings)
    updateName()
  })

  urlBox.addEventListener('input', () => {
    settings.launchUrl = urlBox.value
    saveSettings(settings)
  })

  launch.addEventListener('click', () => {
    if (!settings.launchUrl.trim()) {
      openSettings()
      urlBox.focus()
      return
    }
    const url = getLaunchUrl(settings.launchUrl)
    if (url) window.open(url, '_blank', 'noopener')
    else alert(`This app link isn't a web address:\n\n${settings.launchUrl}`)
  })

  close.addEventListener('click', () => {
    closeSettings()
    card.hidden = true
    reopen.hidden = false
    reopen.focus()
    onClose()
  })

  reopen.addEventListener('click', () => {
    reopen.hidden = true
    card.hidden = false
    place()
    card.focus()
  })

  card.addEventListener('pointerdown', (event) => {
    if (event.button !== 0 || (event.target as Element).closest('button')) return
    closeSettings()
    const start = card.getBoundingClientRect()
    const grabX = event.clientX - start.left
    const grabY = event.clientY - start.top
    let moved = false
    const drag = new AbortController()
    const { signal } = drag
    const stop = () => {
      drag.abort()
      if (moved) savePosition()
    }
    card.setPointerCapture(event.pointerId)
    card.addEventListener(
      'pointermove',
      (move) => {
        moved = true
        moveTo(move.clientX - grabX, move.clientY - grabY)
      },
      { signal },
    )
    card.addEventListener('pointerup', stop, { signal })
    card.addEventListener('pointercancel', stop, { signal })
  })

  card.addEventListener('keydown', (event) => {
    if (event.target !== card) return
    const move = { ArrowLeft: [-STEP, 0], ArrowRight: [STEP, 0], ArrowUp: [0, -STEP], ArrowDown: [0, STEP] }[event.key]
    if (!move) return
    event.preventDefault()
    closeSettings()
    const { left, top } = card.getBoundingClientRect()
    moveTo(left + move[0], top + move[1])
    savePosition()
  })

  const onResize = () => {
    closeSettings()
    if (!card.hidden) place()
  }
  addEventListener('resize', onResize, { signal: removed })

  showProgress()
  root.append(card, panel, reopen)
  place()
}
