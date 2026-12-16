// Drag a Web reorder row by its handle. A drag past one row swaps with
// that neighbour through the same move-up / move-down events a tap on
// the arrows already sends. A tap that does not travel still reveals
// the arrows.
export default {
  mounted() {
    this.drag = null
    this.suppressClick = false

    this.onPointerDown = (event) => {
      if (event.button !== 0) return
      const handle = event.target.closest(".pk-admin-reorder-row__handle")
      if (!handle || !this.el.contains(handle)) return
      const row = handle.closest("[data-pk-reorder-row]")
      const id = Number(row?.id?.replace(/^reorder-section-/, ""))
      if (!Number.isInteger(id)) return
      this.drag = {id, y: event.clientY, moved: false}
    }

    this.onPointerMove = (event) => {
      if (!this.drag) return
      const delta = event.clientY - this.drag.y
      if (Math.abs(delta) < 36) return
      this.drag.moved = true
      this.drag.y = event.clientY
      this.pushEvent(delta > 0 ? "move-down" : "move-up", {"section-id": this.drag.id})
    }

    this.onPointerUp = () => {
      if (this.drag?.moved) this.suppressClick = true
      this.drag = null
    }

    this.onClick = (event) => {
      if (!this.suppressClick) return
      if (!event.target.closest(".pk-admin-reorder-row__handle")) return
      event.preventDefault()
      event.stopPropagation()
      this.suppressClick = false
    }

    this.el.addEventListener("pointerdown", this.onPointerDown)
    this.el.addEventListener("pointermove", this.onPointerMove)
    this.el.addEventListener("pointerup", this.onPointerUp)
    this.el.addEventListener("pointercancel", this.onPointerUp)
    this.el.addEventListener("click", this.onClick, true)
  },

  destroyed() {
    this.el.removeEventListener("pointerdown", this.onPointerDown)
    this.el.removeEventListener("pointermove", this.onPointerMove)
    this.el.removeEventListener("pointerup", this.onPointerUp)
    this.el.removeEventListener("pointercancel", this.onPointerUp)
    this.el.removeEventListener("click", this.onClick, true)
  }
}
