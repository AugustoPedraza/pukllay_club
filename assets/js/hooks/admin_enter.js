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
    replayAdminEnter(this.el)
  },
}

export {enterSelector}
