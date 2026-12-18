// AdminRail — the Estantes screen's own interaction layer (plan
// 01.8.2-13, D-08/D-19n). Registered as a plain (non-colocated) hook in
// `app.js`'s `hooks` object (`phx-hook="AdminRail"`, no leading dot — the
// leading-dot form is reserved for `Phoenix.LiveView.ColocatedHook`
// blocks), mirroring `AdminSheet`'s own non-colocated convention: this
// hook is mounted once on the page's own stable wrapper (`#estantes-page`)
// rather than on the rail or the search field directly, because both of
// those are conditionally re-rendered (the rail only exists once a game
// is picked; `:if={@query != ""}` swaps the dropdown's own children) — a
// hook mounted on a conditionally-present element would be torn down and
// remounted on every idle<->answered transition, losing its scroll-
// tracking and listener state each time.
//
// Two independent jobs:
//   1. Scroll the picked copy's cover into view when the rail opens (or
//      when a different copy becomes selected on an already-open rail).
//   2. D-19n's pinned-search hide/return: the SAME search field (never a
//      second, synced copy — see `pk-estantes-search-wrap`'s CSS) hides
//      on scroll-down and returns on scroll-up, never while the field is
//      focused, and never within 140px of the top (a new screen always
//      starts at scrollTop 0, so the pinned state never appears on a page
//      nobody scrolled).
import {enterSelector, replayAdminEnter} from "./admin_enter"

export default {
  mounted() {
    this.searchWrap = this.el.querySelector("#estantes-search-wrap")
    this.searchInput = this.el.querySelector("#estantes-search-input")
    this.lastScrollY = window.scrollY
    this.lastScrolledId = null

    // ---- scroll-to-selected ----
    this.scrollToSelected = () => {
      const selected = this.el.querySelector("[data-pk-rail-selected='true']")
      if (!selected || selected.id === this.lastScrolledId) return
      this.lastScrolledId = selected.id
      const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
      selected.scrollIntoView({
        behavior: reducedMotion ? "auto" : "smooth",
        inline: "center",
        block: "nearest",
      })
    }
    this.scrollToSelected()

    // Every cover rail on this page grabs like the public sliders: a mouse
    // or pen drags the row, a finger keeps the native swipe. A drag must
    // not also open the cover or the end plus that the pointer landed on.
    // Listen on the page, not one rail, so Otras filas get the same grab
    // Destacados already had.
    this.drag = null
    this.suppressClick = false
    this.coastFrame = null
    this.coastRail = null

    this.stopCoast = () => {
      if (this.coastFrame) cancelAnimationFrame(this.coastFrame)
      this.coastFrame = null
      if (this.coastRail) this.coastRail.classList.remove("is-coasting")
      this.coastRail = null
    }

    // A short glide after the pointer lets go. The row still tracks the
    // pointer one-to-one while it is held; only the release eases out.
    // Reduced motion stops where the pointer stopped.
    this.coast = (rail, velocity) => {
      this.stopCoast()
      const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
      if (reduced || Math.abs(velocity) < 0.2) return
      const speed = Math.max(-1.6, Math.min(1.6, velocity))
      rail.classList.add("is-coasting")
      this.coastRail = rail
      let v = speed
      const tick = () => {
        v *= 0.9
        rail.scrollLeft += v * 16
        const max = rail.scrollWidth - rail.clientWidth
        const edge = rail.scrollLeft <= 0 || rail.scrollLeft >= max - 1
        if (edge || Math.abs(v) < 0.04) {
          this.coastFrame = null
          rail.classList.remove("is-coasting")
          this.coastRail = null
          return
        }
        this.coastFrame = requestAnimationFrame(tick)
      }
      this.coastFrame = requestAnimationFrame(tick)
    }

    this.onPointerDown = (event) => {
      const rail = event.target.closest(".pk-admin-web-rail")
      if (!rail || !this.el.contains(rail)) return
      if (event.pointerType === "touch" || event.button !== 0) return
      // The end plus is a button or a link. Capturing the pointer here
      // would retarget its click onto the rail, so it would never open.
      if (event.target.closest(".pk-admin-web-slot")) return
      this.stopCoast()
      this.drag = {
        rail,
        x: event.clientX,
        scroll: rail.scrollLeft,
        moved: false,
        id: event.pointerId,
        points: [{x: event.clientX, t: performance.now()}]
      }
    }

    this.onDragStart = (event) => {
      if (event.target.closest(".pk-admin-web-rail")) event.preventDefault()
    }

    this.onPointerMove = (event) => {
      if (!this.drag || event.pointerId !== this.drag.id) return
      const dx = event.clientX - this.drag.x
      if (!this.drag.moved) {
        if (Math.abs(dx) <= 4) return
        this.drag.moved = true
        this.drag.rail.classList.add("is-grabbing")
        try {
          this.drag.rail.setPointerCapture(event.pointerId)
        } catch (_error) {}
      }
      this.drag.rail.scrollLeft = this.drag.scroll - dx
      this.drag.points.push({x: event.clientX, t: performance.now()})
      if (this.drag.points.length > 8) this.drag.points.shift()
    }

    this.onPointerUp = (event) => {
      if (!this.drag || (event.pointerId && event.pointerId !== this.drag.id)) return
      this.suppressClick = this.drag.moved
      const {rail, points, moved} = this.drag
      rail.classList.remove("is-grabbing")
      this.drag = null
      if (moved) this.coast(rail, releaseVelocity(points))
    }

    this.onDragClick = (event) => {
      if (!this.suppressClick) return
      if (!event.target.closest(".pk-admin-web-rail")) return
      event.preventDefault()
      event.stopPropagation()
      this.suppressClick = false
    }

    this.el.addEventListener("dragstart", this.onDragStart)
    this.el.addEventListener("pointerdown", this.onPointerDown)
    this.el.addEventListener("pointermove", this.onPointerMove)
    this.el.addEventListener("pointerup", this.onPointerUp)
    this.el.addEventListener("pointercancel", this.onPointerUp)
    this.el.addEventListener("click", this.onDragClick, true)

    // ---- D-19n pinned search ----
    this.onScroll = () => {
      if (!this.searchWrap) return

      const y = window.scrollY
      const goingDown = y > this.lastScrollY
      this.lastScrollY = y

      const focused = document.activeElement === this.searchInput
      // Never within 140px of the top, regardless of scroll direction —
      // a new screen always starts at scrollTop 0, so the pinned state
      // never appears on a page nobody scrolled.
      const nearTop = y <= 140

      if (focused || nearTop) {
        this.searchWrap.removeAttribute("data-pinned-hidden")
      } else if (goingDown) {
        this.searchWrap.setAttribute("data-pinned-hidden", "true")
      } else {
        this.searchWrap.removeAttribute("data-pinned-hidden")
      }
    }
    window.addEventListener("scroll", this.onScroll, {passive: true})

    // Opening a shelf and coming back reuse the same nodes, so the CSS
    // animation never restarts on its own. Replay it when that switch
    // changes (`data-raised`), and once on mount for a live navigation.
    if (this.el.id === "estantes-page") {
      this.lastRaised = this.el.getAttribute("data-raised")
      this.el.querySelectorAll(enterSelector).forEach((el) => replayAdminEnter(el))
    }
  },

  // Fires on every LiveView diff touching this hook's subtree — a no-op
  // unless the selected cover actually changed id (guarded by
  // `lastScrolledId` above), so a same-estante rail refresh from a
  // `{:estante_updated, _}` broadcast does not re-scroll on every
  // update, only when the selection itself moved.
  updated() {
    this.scrollToSelected()
    if (this.el.id !== "estantes-page") return
    const raised = this.el.getAttribute("data-raised")
    if (raised === this.lastRaised) return
    this.lastRaised = raised
    this.el.querySelectorAll(enterSelector).forEach((el) => replayAdminEnter(el))
  },

  destroyed() {
    this.stopCoast()
    window.removeEventListener("scroll", this.onScroll)
    this.el.removeEventListener("dragstart", this.onDragStart)
    this.el.removeEventListener("pointerdown", this.onPointerDown)
    this.el.removeEventListener("pointermove", this.onPointerMove)
    this.el.removeEventListener("pointerup", this.onPointerUp)
    this.el.removeEventListener("pointercancel", this.onPointerUp)
    this.el.removeEventListener("click", this.onDragClick, true)
  },
}

// Scroll speed, in pixels per millisecond, from the last moment of the
// drag. Positive means the row keeps moving toward the covers on the right.
function releaseVelocity(points) {
  if (points.length < 2) return 0
  const last = points[points.length - 1]
  const recent = points.filter((point) => last.t - point.t <= 100)
  const span = recent.length >= 2 ? recent : points.slice(-2)
  const start = span[0]
  const dt = last.t - start.t
  if (dt < 16) return 0
  return (start.x - last.x) / dt
}
