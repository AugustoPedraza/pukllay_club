// Drag a reorder row by its handle. The row lifts and follows the pointer;
// crossing one slot swaps with that neighbour through the same move-up /
// move-down events a tap on the arrows already sends, and the neighbours
// slide into the gap. Releasing drops the row into its slot. A tap that
// does not travel still reveals the arrows.
const prefixes = {
  "shelf-id": "reorder-shelf",
  "copy-id": "estante-copy",
  "section-id": "reorder-section",
  "game-id": "reorder-member"
}

export default {
  mounted() {
    this.drag = null
    this.swallowClick = false
    this.animates = window.matchMedia("(prefers-reduced-motion: no-preference)").matches

    this.onPointerDown = (event) => {
      if (event.button !== 0) return
      const handle = event.target.closest(".pk-admin-reorder-row__handle")
      if (!handle || !this.el.contains(handle)) return
      const row = handle.closest("[data-pk-reorder-row]")
      const match = row?.id?.match(/^(reorder-section|reorder-shelf|estante-copy|reorder-member)-(\d+)$/)
      if (!match) return
      const param = {
        "reorder-shelf": "shelf-id",
        "estante-copy": "copy-id",
        "reorder-member": "game-id"
      }[match[1]] || "section-id"
      const here = this.point(event)
      this.drag = {
        id: Number(match[2]),
        param,
        row,
        pointerId: event.pointerId,
        origin: here,
        client: here,
        lastSwap: here,
        layout: this.place(row),
        shift: 0,
        moved: false,
        tops: null
      }
      try {
        handle.setPointerCapture(event.pointerId)
      } catch (_error) {
        // A pointer that is already gone cannot be captured. The drag
        // still follows move and up events that bubble through the list.
      }
    }

    this.onPointerMove = (event) => {
      if (!this.drag || event.pointerId !== this.drag.pointerId) return
      this.drag.client = this.point(event)
      const delta = this.drag.client - this.drag.origin
      if (!this.drag.moved) {
        if (Math.abs(delta) < 4) return
        this.drag.moved = true
        this.drag.row.classList.add("is-dragging")
        document.body.classList.add("pk-admin-reorder-grabbing")
      }
      this.applyTransform()
      const step = this.drag.client - this.drag.lastSwap
      const threshold = this.animates ? this.rowStep(step) : 36
      if (Math.abs(step) < threshold) return
      this.drag.lastSwap = this.drag.client
      this.rememberTops()
      this.pushEvent(step > 0 ? "move-down" : "move-up", {[this.drag.param]: this.drag.id})
    }

    this.onPointerUp = (event) => {
      if (!this.drag || (event.pointerId !== undefined && event.pointerId !== this.drag.pointerId)) return
      this.releaseCapture()
      document.body.classList.remove("pk-admin-reorder-grabbing")
      if (!this.drag.moved) return this.release()
      this.armClickSwallow()
      this.drag.dropping = true
      if (this.drag.tops) {
        this.dropTimer = setTimeout(() => this.finishDrop(), 400)
        return
      }
      this.finishDrop()
    }

    this.onClick = (event) => {
      if (!this.swallowClick) return
      this.swallowClick = false
      event.preventDefault()
      event.stopPropagation()
    }

    this.el.addEventListener("pointerdown", this.onPointerDown)
    this.el.addEventListener("pointermove", this.onPointerMove)
    this.el.addEventListener("pointerup", this.onPointerUp)
    this.el.addEventListener("pointercancel", this.onPointerUp)
    this.el.addEventListener("click", this.onClick, true)
  },

  updated() {
    if (!this.drag?.moved) return
    const row = this.rowById()
    if (!row) return this.release()
    const before = this.drag.layout
    if (before != null) this.drag.shift += this.place(row) - before
    this.drag.layout = this.place(row)
    this.drag.row = row
    this.animateSiblings()
    row.classList.add("is-dragging")
    this.applyTransform()
    if (this.drag.dropping) {
      clearTimeout(this.dropTimer)
      this.finishDrop()
      return
    }
    this.holdPointer()
  },

  finishDrop() {
    if (!this.drag) return
    clearTimeout(this.dropTimer)
    this.settle(this.drag.row)
    this.release()
  },

  armClickSwallow() {
    this.swallowClick = true
    const swallow = (event) => {
      document.removeEventListener("click", swallow, true)
      if (!this.swallowClick) return
      this.swallowClick = false
      event.preventDefault()
      event.stopPropagation()
    }
    document.addEventListener("click", swallow, true)
    setTimeout(() => {
      document.removeEventListener("click", swallow, true)
      this.swallowClick = false
    }, 400)
  },

  destroyed() {
    this.release()
    this.el.removeEventListener("pointerdown", this.onPointerDown)
    this.el.removeEventListener("pointermove", this.onPointerMove)
    this.el.removeEventListener("pointerup", this.onPointerUp)
    this.el.removeEventListener("pointercancel", this.onPointerUp)
    this.el.removeEventListener("click", this.onClick, true)
  },

  applyTransform() {
    if (!this.animates || !this.drag?.row) return
    const delta = this.drag.client - this.drag.origin
    const axis = this.horizontal() ? "X" : "Y"
    this.drag.row.style.transform = `translate${axis}(${delta - this.drag.shift}px)`
  },

  rowStep(direction) {
    const row = this.drag.row
    const neighbour = direction > 0 ? row.nextElementSibling : row.previousElementSibling
    if (!neighbour?.hasAttribute("data-pk-reorder-row")) return Math.max(36, this.span(row))
    const distance = Math.abs(this.place(neighbour) - this.place(row))
    return Math.max(36, distance || this.span(row))
  },

  rememberTops() {
    this.drag.layout = this.place(this.drag.row)
    this.drag.tops = new Map()
    for (const row of this.el.querySelectorAll("[data-pk-reorder-row]")) {
      this.drag.tops.set(row.id, this.place(row))
    }
  },

  animateSiblings() {
    if (!this.animates || !this.drag.tops) return
    const tops = this.drag.tops
    const draggedId = this.rowDomId()
    this.drag.tops = null
    for (const row of this.el.querySelectorAll("[data-pk-reorder-row]")) {
      if (row.id === draggedId) continue
      const before = tops.get(row.id)
      if (before == null) continue
      const delta = before - this.place(row)
      if (Math.abs(delta) < 1) continue
      const axis = this.horizontal() ? "X" : "Y"
      row.classList.remove("is-settling")
      row.style.transition = "none"
      row.style.transform = `translate${axis}(${delta}px)`
      requestAnimationFrame(() => {
        row.classList.add("is-settling")
        row.style.transition = ""
        row.style.transform = ""
        this.clearSettling(row)
      })
    }
  },

  settle(row) {
    if (!row) return
    const lifted = this.animates ? this.drag.client - this.drag.origin - this.drag.shift : 0
    row.classList.remove("is-dragging")
    if (!this.animates || Math.abs(lifted) < 1) {
      row.style.transform = ""
      return
    }
    row.classList.add("is-settling")
    row.style.transform = ""
    this.clearSettling(row)
  },

  clearSettling(row) {
    const done = (event) => {
      if (event.propertyName !== "transform") return
      row.classList.remove("is-settling")
      row.removeEventListener("transitionend", done)
    }
    row.addEventListener("transitionend", done)
  },

  holdPointer() {
    const handle = this.drag.row?.querySelector(".pk-admin-reorder-row__handle")
    try {
      if (handle && !handle.hasPointerCapture(this.drag.pointerId)) {
        handle.setPointerCapture(this.drag.pointerId)
      }
    } catch (_error) {
      // Capture is optional. The list still receives the bubbling move.
    }
  },

  releaseCapture() {
    const pointerId = this.drag?.pointerId
    const handle = this.drag?.row?.querySelector(".pk-admin-reorder-row__handle")
    try {
      if (handle && pointerId != null && handle.hasPointerCapture(pointerId)) {
        handle.releasePointerCapture(pointerId)
      }
    } catch (_error) {
      // The pointer already ended.
    }
  },

  release() {
    clearTimeout(this.dropTimer)
    this.releaseCapture()
    document.body.classList.remove("pk-admin-reorder-grabbing")
    this.drag = null
  },

  rowDomId() {
    return `${prefixes[this.drag.param]}-${this.drag.id}`
  },

  rowById() {
    return this.el.querySelector(`#${CSS.escape(this.rowDomId())}`)
  },

  horizontal() {
    return this.el.dataset.pkReorderAxis === "x"
  },

  point(event) {
    return this.horizontal() ? event.clientX : event.clientY
  },

  place(row) {
    return this.horizontal() ? row.offsetLeft : row.offsetTop
  },

  span(row) {
    return this.horizontal() ? row.offsetWidth : row.offsetHeight
  }
}
