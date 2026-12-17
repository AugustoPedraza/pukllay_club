// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/pukllay_club"
import topbar from "../vendor/topbar"
// AdminSheet (01.8.2-08): a hand-authored, non-colocated hook — see its own
// moduledoc-style header comment for why it isn't a `Phoenix.LiveView.
// ColocatedHook` block like `CarouselRow`'s `.CarouselScroll` (two
// components, `sheet/1` and `dialog/1`, need the identical behaviour).
// Referenced from admin_components.ex via `phx-hook="AdminSheet"` — no
// leading dot, since that syntax is reserved for colocated hooks.
import AdminSheet from "./hooks/admin_sheet"
// AdminRail (plan 01.8.2-13, D-08/D-19n): scroll-to-selected for the
// Estantes rail plus the pinned-search hide/return — same non-colocated
// convention as AdminSheet above, since this one also needs to reach
// across two different subtrees (the search field, the rail) from one
// mount point on the page's own stable wrapper.
import AdminRail from "./hooks/admin_rail"
// AdminList (plan 01.8.2-14, D-19g-bis/D-19n): expand-keeps-position for
// Juegos' collapsible sections, the pinned section-caption IntersectionObserver,
// the pinned page bar's scroll toggle, and the fresh-row scroll-into-view —
// same non-colocated, mount-once-on-the-page's-own-wrapper convention as
// AdminSheet/AdminRail above.
import AdminList from "./hooks/admin_list"
// EditorShell (plan 01.8.2-17, D-27/D-19n): the game editor's scroll-
// driven top-bar title fade-in — same non-colocated, mount-once convention
// as AdminSheet/AdminRail/AdminList above.
import EditorShell from "./hooks/editor_shell"
import AdminReorder from "./hooks/admin_reorder"
import AdminEnter from "./hooks/admin_enter"

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {...colocatedHooks, AdminSheet, AdminRail, AdminList, EditorShell, AdminReorder, AdminEnter},
})

// Show progress bar on live navigation and form submits, and on any
// event PukllayClubWeb.CatalogLive.Index (01.2-16, G-01.2-9) marks with
// `page_loading: true` via Phoenix.LiveView.JS.push/2 — the results-region
// search/filter round trip. shadowColor is set once here and left
// untouched. barColors is read fresh on every show from the theme's own
// `--color-primary` custom property (never a hardcoded hex literal), read
// off `document.documentElement` — the same element daisyUI's `data-theme`
// toggle lives on — so a light/dark switch is picked up automatically with
// no extra listener. Guarded: an empty or missing property leaves
// whatever configuration is already active (default or the last
// successful read) untouched, rather than passing an empty string to
// topbar's config call.
topbar.config({shadowColor: "rgba(0, 0, 0, .3)"})
const adminMotionOk = () =>
  window.matchMedia("(prefers-reduced-motion: no-preference)").matches

let adminNavSkelTimer = null

const adminAppEl = () => document.querySelector(".pk-admin-app")

const clearAdminNav = () => {
  clearTimeout(adminNavSkelTimer)
  adminNavSkelTimer = null
  const app = adminAppEl()
  if (!app) return
  app.classList.remove("is-nav-loading")
  app.removeAttribute("aria-busy")
}

window.addEventListener("phx:page-loading-start", (event) => {
  const primary = getComputedStyle(document.documentElement)
    .getPropertyValue("--color-primary")
    .trim()
  if (primary) topbar.config({barColors: {0: primary}})
  topbar.show(300)

  if (!adminMotionOk() || event.detail?.kind === "error") return
  const app = adminAppEl()
  if (!app) return
  clearTimeout(adminNavSkelTimer)
  adminNavSkelTimer = setTimeout(() => {
    app.classList.add("is-nav-loading")
    app.setAttribute("aria-busy", "true")
  }, 140)
})
let adminEnterTimer = null
let dropAdminEnter = null

window.addEventListener("phx:page-loading-stop", () => {
  topbar.hide()
  const app = adminAppEl()
  clearAdminNav()
  clearTimeout(adminEnterTimer)
  if (app && dropAdminEnter) app.removeEventListener("animationend", dropAdminEnter)
  dropAdminEnter = null
  if (!app || !adminMotionOk()) return

  dropAdminEnter = (event) => {
    if (event && event.target !== app) return
    clearTimeout(adminEnterTimer)
    app.removeEventListener("animationend", dropAdminEnter)
    dropAdminEnter = null
    app.classList.remove("is-entering")
  }

  app.classList.remove("is-entering")
  void app.offsetWidth
  app.addEventListener("animationend", dropAdminEnter)
  app.classList.add("is-entering")
  adminEnterTimer = setTimeout(dropAdminEnter, 400)
})

// Cover-image fallback (01-06, 01-REVIEW.md CR-01): a network/404 failure on
// a `.js-cover-fallback` <img> hides the broken image and reveals its hidden
// sibling brand-placeholder element. Delegated via a capture-phase listener
// (the `error` event does not bubble) instead of an inline `onerror`
// attribute, which `script-src` blocks under this app's CSP.
document.addEventListener("error", (e) => {
  const target = e.target
  if (target?.matches?.(".js-cover-fallback")) {
    target.style.display = "none"
    target.nextElementSibling?.classList.remove("hidden")
  }
}, true)

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", _e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}

