// LiveView inserts a patched node with its animation class already set, and
// the browser then does not start that animation. Clearing and restoring
// the property after a reflow starts it. A page-level fade (`.is-entering`)
// owns the travel while it is running, so a block inside that fade stays
// still rather than moving twice.
export function replayAdminEnter(el) {
  if (!el) return
  if (!window.matchMedia("(prefers-reduced-motion: no-preference)").matches) {
    el.style.animation = "none"
    return
  }
  if (el.closest(".is-entering")) return
  el.style.animation = "none"
  void el.offsetWidth
  el.style.removeProperty("animation")
}

const enterSelector =
  ".pk-estantes-shelf-head, .pk-estantes-answer, .pk-estantes-board, .pk-estantes-header-actions, .pk-estantes-search-wrap"

export default {
  mounted() {
    this.arm()
  },

  updated() {
    const next = this.signature()
    if (next === this.armedKey) return
    this.arm()
  },

  destroyed() {
    this.clearTimers()
  },

  signature() {
    const message = this.el.querySelector(".pk-admin-snackbar__message")?.textContent || ""
    return `${this.el.dataset.timeout}|${message}`
  },

  arm() {
    this.armedKey = this.signature()
    replayAdminEnter(this.el)
    this.clearTimers()
    this.el.classList.remove("is-leaving")
    if (!this.el.hasAttribute("data-pk-snackbar")) return
    const ms = Number(this.el.dataset.timeout)
    if (!ms) return
    const dismiss = () => this.el.querySelector("[data-pk-toast-dismiss]")?.click()
    const reduce = !window.matchMedia("(prefers-reduced-motion: no-preference)").matches
    if (reduce) {
      this.removeTimer = setTimeout(dismiss, ms)
      return
    }
    const leaveMs = 280
    this.leaveTimer = setTimeout(() => {
      this.el.classList.add("is-leaving")
      this.removeTimer = setTimeout(dismiss, leaveMs)
    }, Math.max(0, ms - leaveMs))
  },

  clearTimers() {
    clearTimeout(this.leaveTimer)
    clearTimeout(this.removeTimer)
  },
}

export {enterSelector}
