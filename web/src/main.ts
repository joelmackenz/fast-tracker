import progress from '../../sample-data/progress.json'
import { openCard } from './card'
import styles from './styles.css?inline'

/**
 * <fast-tracker-card> floats the card over whatever page it's put in, and sends a "close" event
 * when the visitor closes it. The shadow root keeps the page's styles and the card's apart.
 */
class FastTrackerCard extends HTMLElement {
  #removed = new AbortController()

  connectedCallback() {
    this.#removed = new AbortController()
    const root = this.shadowRoot ?? this.attachShadow({ mode: 'open' })
    const style = document.createElement('style')
    style.textContent = styles
    root.replaceChildren(style)
    openCard(root, progress, 'FastTracker', this.#removed.signal, () => this.dispatchEvent(new Event('close')))
  }

  disconnectedCallback() {
    this.#removed.abort()
  }
}

customElements.define('fast-tracker-card', FastTrackerCard)
