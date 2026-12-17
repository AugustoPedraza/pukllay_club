defmodule PukllayClubWeb.Admin.GameLive.Index do
  @moduledoc """
  Juegos list at `/admin/juegos` (D-25, plan 01.8.2-14) — one continuous
  list grouped by `status`: **Borradores · Juegos del club · Retirados**,
  in that order, a group rendered only when it has rows. `status` is
  durable and mutually exclusive (an `Ecto.Enum`, D-04), so the partition
  is guaranteed by the schema rather than by predicate ordering — see
  `Catalog.list_admin_games_by_status/1`. A retired game finally has a
  home: under the superseded flat-table design it landed silently inside
  "Juegos del club", a name asserting exactly what its state denies.

  Superseded by this plan: the daisyUI table render, the load-more pager
  (every matching row is fetched — D-25 groups the whole list, it does not
  page it), and the `estado` filter-chip nav — lifecycle state is now a
  group, never a filter axis, matching 01.8.1-05's "no default status
  filter" admin-read contract (every status is always shown, just
  partitioned).

  Borradores and Retirados are collapsible and **collapsed at rest**
  (D-19g-bis decision 18); Juegos del club never collapses (decision 15 —
  a page whose one job is a catalog must never be able to show zero rows
  because its only section collapsed). `Sin datos` — a draft published
  with no description and no cover image (the same predicate the D-36
  unpublish migration used) — renders as a `kind_tag/1`-style row
  attribute inside Borradores, never a section of its own and never a
  `status_dot/1` (D-19g-bis: "sin datos" is not a status).

  **D-37 gate 4 — the post-add landing behaviour.** The superseded
  post-add `push_patch` onto the drafts filter (line 105 of this module
  before this plan) has no referent once groups replace filters. This
  plan lands on Borradores: a successful add (or a confirmed edition) opens the
  Borradores section if it was collapsed and marks the new row `fresh`
  (076's `.fresh` + scroll-into-view pattern, reused via
  `assets/js/hooks/admin_list.js` rather than re-invented) — the same
  session that just created the game is the one shown where it landed.

  Subscribes to `"admin:games"` (D-01, 01.8.1-06) once connected:
  `Workers.EnrichGameWorker` broadcasts `{:game_enriched, id}` after a
  staff-added draft's background enrichment finishes; this LiveView
  reloads the grouped list live — no page reload. A `pending` draft's row
  shows a skeleton cover and `Juego #<bgg_id> (cargando…)`; a `failed` row
  shows the `Error al traer datos de BGG.` alert with `Reintentar`
  (`Catalog.retry_enrichment/1`). Neither carries a trailing chevron
  (D-19i: a chevron means "opens another page"; a pending/failed row acts
  in place).

  **D-03 (revised 2026-09-14, gap CR-B-01): a known BGG id warns, then
  allows an edition** — unchanged by this plan, see
  `Catalog.add_game_from_bgg/2`.

  **Plan 01.8.3-01 — no back row, no visible title, one pinned search/`+`
  row (D-06/D-07/D-09).** This screen is a tab-bar destination
  (`active_tab={:juegos}` below already labels and highlights it
  persistently), so it renders neither `AdminComponents.back_row/1` nor
  `AdminComponents.page_bar/1` — `Juegos` survives only as an
  `h1.sr-only`. The page's one leading row is a 48px search field with
  the `+` at its right end (`#juegos-search-wrap`), which hides on
  scroll-down and returns on scroll-up; `+` opens the `add-game-sheet`
  bottom sheet on the existing `Catalog.add_game_from_bgg/1` path. The
  pinned SECTION caption (D-19n's other half) is unaffected by this plan
  — see `assets/js/hooks/admin_list.js`'s own header comment for that
  mechanism.

  **The draft sheet and row routing (D-30, plan 01.8.2-20).** A draft row
  carries no chevron (D-19i) and opens the draft sheet in place —
  `"open-draft-sheet"` below — instead of navigating anywhere; a published
  or retired row is unchanged (chevron, navigates to `GameLive.Form`). The
  sheet is a classic form — cover, nombre, descripción, expansión, nivel —
  with one filled, full-width, 52px `Publicar` CTA (the documented S3
  Contorno exception this sheet carries, same shape as D-27's top app bar,
  never a second licence to fill a button elsewhere). Nothing is written
  until `Publicar` is pressed; ✕/Esc/scrim/drag-down all discard the local
  in-sheet state untouched. `GameLive.Form`'s own `mount/3` redirects a
  direct URL to a draft's editor back to `?draft=<id>` here, which this
  module's `handle_params/3` picks up and opens the same sheet — so a
  draft is edited from exactly one place, regardless of how staff arrive.
  On a successful publish the sheet closes and the row is marked `fresh`
  (076's pattern, reused via `assets/js/hooks/admin_list.js`'s existing
  `scrollFreshIntoView`, unmodified) — the row has moved from Borradores
  into Juegos del club, which is never collapsed (decision 15 above), so
  the freshly published row is always on screen to scroll to.
  """
  use PukllayClubWeb, :live_view

  alias Phoenix.LiveView.JS
  alias PukllayClub.Catalog
  alias PukllayClub.Catalog.Game
  alias PukllayClub.Catalog.Shelves
  alias PukllayClub.Catalog.Vocabulary
  alias PukllayClubWeb.AdminComponents

  # D-19g-bis decision 18 / D-25: exceptions first, collapsed at rest;
  # the body section (Juegos del club) is never collapsible (decision 15).
  @sections [
    {:draft, "Borradores"},
    {:published, "Juegos del club"},
    {:retired, "Retirados"}
  ]
  @collapsible_keys [:draft, :retired]

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PukllayClub.PubSub, "admin:games")
    end

    {:ok,
     socket
     |> assign(:page_title, "Juegos")
     |> assign(:loading, not connected?(socket))
     |> assign(:q, "")
     |> assign(:collapsed_sections, MapSet.new(@collapsible_keys))
     |> assign(:fresh_game_id, nil)
     |> assign(:groups, %{draft: [], published: [], retired: []})
     |> assign(:copy_counts, %{})
     |> assign(:total, 0)
     |> assign(:bgg_id_input, "")
     |> assign(:bgg_id_error, nil)
     |> assign(:edition_prompt, nil)
     |> assign(:enrichment_toast, nil)
     |> assign(:add_game_sheet_open, false)
     |> assign(:draft_sheet_open, false)
     |> assign(:draft_sheet_game_id, nil)
     |> assign(:draft_sheet_cover, nil)
     |> assign(:draft_sheet, blank_draft_sheet())
     |> assign(:draft_sheet_error, nil)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    socket =
      socket
      |> assign(:q, params["q"] || "")
      |> load_groups()
      |> maybe_open_draft_from_param(params["draft"])

    {:noreply, socket}
  end

  defp load_groups(socket) do
    if socket.assigns.loading do
      socket
    else
      %{q: q} = socket.assigns
      groups = Catalog.list_admin_games_by_status(q: q)
      all_games = groups.draft ++ groups.published ++ groups.retired

      socket
      |> assign(:groups, groups)
      |> assign(:total, length(all_games))
      |> assign(:copy_counts, Shelves.counts_for_games(Enum.map(all_games, & &1.id)))
    end
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket) do
    {:noreply, push_patch(socket, to: search_path(q))}
  end

  @impl true
  def handle_event("toggle-section", %{"section-key" => key}, socket) do
    case parse_section_key(key) do
      nil -> {:noreply, socket}
      section_key -> {:noreply, update(socket, :collapsed_sections, &toggle_collapsed(&1, section_key))}
    end
  end

  @impl true
  def handle_event("add-game", %{"bgg_id" => bgg_id}, socket) do
    case Catalog.add_game_from_bgg(bgg_id) do
      {:ok, game} ->
        {:noreply,
         socket
         |> assign(:bgg_id_input, "")
         |> assign(:bgg_id_error, nil)
         |> assign(:edition_prompt, nil)
         |> assign(:add_game_sheet_open, false)
         |> put_flash(:success, "Buscando info desde BGG")
         |> land_on_fresh_draft(game)}

      # D-03 (revised 2026-09-14): a BGG id already claimed by any game
      # (draft, published, or retired) — warn and show every current
      # holder instead of rejecting outright; only an explicit
      # "confirm-edition" click inserts a new edition.
      {:existing_editions, games} ->
        {:noreply,
         socket
         |> assign(:bgg_id_input, bgg_id)
         |> assign(:bgg_id_error, nil)
         |> assign(:edition_prompt, %{input: bgg_id, games: games})}

      {:error, _reason} ->
        {:noreply,
         socket
         |> assign(:bgg_id_input, bgg_id)
         |> assign(:bgg_id_error, "Pegá un número de BGG o el link del juego.")
         |> assign(:edition_prompt, nil)}
    end
  end

  # D-07/D-10 (plan 01.8.3-01) — the pinned row's own `+` action. Opening
  # always resets whatever the sheet held from a previous session so a
  # stale error never greets a fresh open; closing does the same, since
  # the sheet always renders (its `open` attr only toggles a CSS class —
  # `AdminComponents.sheet/1`, T-01.8.2-32) rather than being removed from
  # the DOM.
  @impl true
  def handle_event("open-add-game-sheet", _params, socket) do
    {:noreply,
     socket
     |> assign(:add_game_sheet_open, true)
     |> assign(:bgg_id_input, "")
     |> assign(:bgg_id_error, nil)
     |> assign(:edition_prompt, nil)}
  end

  @impl true
  def handle_event("close-add-game-sheet", _params, socket) do
    {:noreply,
     socket
     |> assign(:add_game_sheet_open, false)
     |> assign(:bgg_id_input, "")
     |> assign(:bgg_id_error, nil)
     |> assign(:edition_prompt, nil)}
  end

  # Live-tracks the field so `Agregar`'s `disabled={@bgg_id_input == ""}`
  # (D-10/d52) actually reacts as the field is typed into — the shipped
  # form only had `phx-submit`, never `phx-change`.
  @impl true
  def handle_event("add-game-input", %{"bgg_id" => bgg_id}, socket) do
    {:noreply,
     socket
     |> assign(:bgg_id_input, bgg_id)
     |> assign(:bgg_id_error, nil)}
  end

  # T-01.8.1-69: acknowledged ids come ONLY from the server-side
  # `:edition_prompt` assign — never from client params — so a forged
  # `confirm-edition` payload can't claim an id it was never shown.
  @impl true
  def handle_event("confirm-edition", _params, %{assigns: %{edition_prompt: nil}} = socket) do
    {:noreply, socket}
  end

  def handle_event("confirm-edition", _params, socket) do
    %{edition_prompt: prompt} = socket.assigns

    case Catalog.add_game_from_bgg(prompt.input, acknowledged_game_ids: Enum.map(prompt.games, & &1.id)) do
      {:ok, game} ->
        {:noreply,
         socket
         |> assign(:bgg_id_input, "")
         |> assign(:bgg_id_error, nil)
         |> assign(:edition_prompt, nil)
         |> assign(:add_game_sheet_open, false)
         |> put_flash(:success, "Edición agregada como borrador.")
         |> land_on_fresh_draft(game)}

      # A stale prompt (double-tap, a second tab) never inserts again — it
      # just re-warns with whatever the current holder set now is.
      {:existing_editions, games} ->
        {:noreply, assign(socket, :edition_prompt, %{prompt | games: games})}

      {:error, _reason} ->
        {:noreply,
         socket
         |> assign(:bgg_id_error, "Pegá un número de BGG o el link del juego.")
         |> assign(:edition_prompt, nil)}
    end
  end

  @impl true
  def handle_event("cancel-edition", _params, socket) do
    {:noreply, assign(socket, :edition_prompt, nil)}
  end

  # D-03: `game-id` (never the reserved `value` key — project memory rule)
  # is parsed defensively even though the button only ever renders a real
  # integer id, so a malformed/tampered client payload is ignored rather
  # than crashing the LiveView.
  @impl true
  def handle_event("retry-enrichment", %{"game-id" => game_id}, socket) do
    case Integer.parse(game_id) do
      {int_id, ""} ->
        case int_id |> Catalog.get_game!() |> Catalog.retry_enrichment() do
          {:ok, _updated} -> {:noreply, load_groups(socket)}
          {:error, :no_bgg_id} -> {:noreply, socket}
        end

      _not_an_integer ->
        {:noreply, socket}
    end
  end

  # D-11/D-17 (plan 01.8.3-04): dismiss just clears the toast; edit reads the
  # target id from the server-held `:enrichment_toast` assign (never from
  # client params — `snackbar/1`'s `action` renders no value attributes at
  # all), so a forged payload cannot navigate to a caller-chosen id. A `nil`
  # assign — the toast already dismissed, or a stale double-click — leaves
  # the socket unchanged rather than navigating anywhere.
  @impl true
  def handle_event("dismiss-enrichment-toast", _params, socket) do
    {:noreply, assign(socket, :enrichment_toast, nil)}
  end

  @impl true
  def handle_event("edit-enriched-game", _params, %{assigns: %{enrichment_toast: nil}} = socket) do
    {:noreply, socket}
  end

  def handle_event("edit-enriched-game", _params, socket) do
    %{enrichment_toast: toast} = socket.assigns

    {:noreply,
     socket
     |> assign(:enrichment_toast, nil)
     |> push_navigate(to: ~p"/admin/juegos/#{toast.game_id}/editar")}
  end

  # ============================================================
  # D-30/plan 01.8.2-20 — the draft sheet: a classic form, one filled CTA,
  # nothing written until "publish-draft". Opened either by tapping a
  # draft row (`"open-draft-sheet"`) or by `GameLive.Form`'s own mount
  # guard redirecting a draft's direct editor URL back here via `?draft=`.
  # Grouped with the OTHER `handle_event/3` clauses above (Elixir requires
  # all clauses of a function share one contiguous definition block).
  # ============================================================

  @impl true
  def handle_event("open-draft-sheet", %{"game-id" => game_id}, socket) do
    case Integer.parse(game_id) do
      {int_id, ""} ->
        case safe_get_game(int_id) do
          %Game{status: :draft} = game -> {:noreply, open_draft_sheet(socket, game)}
          _not_an_open_draft -> {:noreply, socket}
        end

      _not_an_integer ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("close-draft-sheet", _params, socket) do
    {:noreply, socket |> close_draft_sheet() |> push_patch(to: search_path(socket.assigns.q))}
  end

  # Live tracking only — nothing reaches `Catalog` here (D-30: "nothing is
  # written until Publicar"). Fields not present in `params` (the nivel
  # `<select>` is not rendered at all while `is_expansion` is checked) keep
  # their prior value rather than being reset.
  @impl true
  def handle_event("draft-sheet-input", params, socket) do
    {:noreply, assign(socket, :draft_sheet, draft_sheet_from_params(params, socket.assigns.draft_sheet))}
  end

  # The one write: persists the four admin-editable fields THEN attempts
  # the status transition, both against the freshly re-read game (not a
  # possibly-stale assign) — a failed publish (nivel_required, Task
  # 01.8.2-20-3) still keeps whatever was typed, since D-30 draws the two
  # as independent ("required to publish, never to save").
  @impl true
  def handle_event("publish-draft", params, socket) do
    case socket.assigns.draft_sheet_game_id do
      nil ->
        {:noreply, socket}

      game_id ->
        game = Catalog.get_game!(game_id)
        merged = draft_sheet_from_params(params, socket.assigns.draft_sheet)

        case Catalog.update_game_admin(game, draft_sheet_admin_attrs(merged)) do
          {:ok, updated} ->
            handle_publish_after_save(socket, updated)

          {:error, _changeset} ->
            {:noreply,
             socket
             |> assign(:draft_sheet, merged)
             |> assign(:draft_sheet_error, "No se pudo guardar. Revisá los datos.")}
        end
    end
  end

  # D-11/D-17 (plan 01.8.3-04): the arrival of a background enrichment now
  # speaks, off the SAME `{:game_enriched, id}` signal this handler already
  # consumed silently — no new PubSub topic/message/broadcast. The row
  # refresh (`load_groups/1`) is existing behaviour and always runs;
  # `enrichment_toast_for/1` returns `nil` for anything other than the two
  # terminal `enrichment_status` values (`"enriched"`/`"failed"`) — a race
  # (row deleted between the worker's broadcast and this handler) or a
  # transient status neither assigns nor clears whatever toast is showing.
  @impl true
  def handle_info({:game_enriched, game_id}, socket) do
    socket = load_groups(socket)

    case safe_get_game(game_id) do
      nil ->
        {:noreply, socket}

      game ->
        case enrichment_toast_for(game) do
          nil -> {:noreply, socket}
          toast -> {:noreply, assign(socket, :enrichment_toast, toast)}
        end
    end
  end

  # D-17's exact copy. Success: `game.name` alone — `Enrichment.build_attrs/4`
  # already overwrites the `Juego #<bgg_id>` placeholder with the real BGG
  # title BEFORE `enrichment_status` flips to `"enriched"`, so no special-
  # casing is needed here. Failure: the `bgg_id`, never `name` — on a
  # failure path the placeholder was never overwritten, so naming it would
  # read as a real title. The single stable `"enrichment-toast"` id means a
  # second arrival's patch replaces the first's DOM outright (`snackbar/1`'s
  # own doc), never stacking two announcements.
  defp enrichment_toast_for(%Game{enrichment_status: "enriched"} = game) do
    %{
      id: "enrichment-toast",
      kind: "success",
      message: "#{game.name} agregado",
      action: %{label: "Editar", event: "edit-enriched-game"},
      game_id: game.id
    }
  end

  defp enrichment_toast_for(%Game{enrichment_status: "failed"} = game) do
    %{
      id: "enrichment-toast",
      kind: "error",
      message: "No pudimos traer los datos BGG de ##{game.bgg_id}",
      action: %{label: "Editar", event: "edit-enriched-game"},
      game_id: game.id
    }
  end

  defp enrichment_toast_for(_game), do: nil

  defp handle_publish_after_save(socket, updated) do
    case Catalog.publish_game(updated) do
      {:ok, published} ->
        {:noreply,
         socket
         |> close_draft_sheet()
         |> assign(:fresh_game_id, published.id)
         |> load_groups()
         |> push_patch(to: search_path(socket.assigns.q))}

      # Task 1's chosen shape (01.8.2-UI-SPEC.md "Live-gate explanation"):
      # a persistent inline line under the gate, stating the consequence —
      # never a required-field message. The fields just saved above stay
      # saved (D-30: "required to publish, never to save") — only the
      # status transition itself refused.
      {:error, :nivel_required} ->
        {:noreply,
         socket
         |> assign(:draft_sheet, draft_sheet_from_game(updated))
         |> assign(:draft_sheet_error, nivel_gate_message(updated))}

      {:error, _other} ->
        {:noreply, assign(socket, :draft_sheet_error, "No se pudo publicar. Probá de nuevo.")}
    end
  end

  defp nivel_gate_message(game), do: "Sin nivel, #{game.name} no va a aparecer en ninguna fila del inicio."

  defp maybe_open_draft_from_param(socket, nil), do: socket

  defp maybe_open_draft_from_param(socket, draft_id) do
    with {int_id, ""} <- Integer.parse(draft_id),
         %Game{status: :draft} = game <- safe_get_game(int_id) do
      open_draft_sheet(socket, game)
    else
      _not_an_open_draft -> socket
    end
  end

  defp safe_get_game(id) do
    Catalog.get_game!(id)
  rescue
    Ecto.NoResultsError -> nil
  end

  defp open_draft_sheet(socket, %Game{status: :draft} = game) do
    socket
    |> assign(:draft_sheet_open, true)
    |> assign(:draft_sheet_game_id, game.id)
    |> assign(:draft_sheet_cover, game.cover_url)
    |> assign(:draft_sheet, draft_sheet_from_game(game))
    |> assign(:draft_sheet_error, nil)
  end

  defp close_draft_sheet(socket) do
    socket
    |> assign(:draft_sheet_open, false)
    |> assign(:draft_sheet_error, nil)
  end

  defp blank_draft_sheet, do: %{name: "", description: "", weight_band: nil, is_expansion: false}

  defp draft_sheet_from_game(game) do
    %{
      name: game.name,
      description: game.description || "",
      weight_band: game.weight_band,
      is_expansion: game.is_expansion
    }
  end

  defp draft_sheet_from_params(params, fallback) do
    %{
      name: Map.get(params, "name", fallback.name),
      description: Map.get(params, "description", fallback.description),
      weight_band: draft_sheet_weight_band(params, fallback),
      is_expansion: draft_sheet_is_expansion(params, fallback)
    }
  end

  defp draft_sheet_weight_band(%{"weight_band" => value}, _fallback), do: normalize_blank(value)
  defp draft_sheet_weight_band(_params, fallback), do: fallback.weight_band

  defp draft_sheet_is_expansion(%{"is_expansion" => value}, _fallback), do: value == "true"
  defp draft_sheet_is_expansion(_params, fallback), do: fallback.is_expansion

  defp normalize_blank(""), do: nil
  defp normalize_blank(value), do: value

  defp draft_sheet_admin_attrs(merged) do
    %{
      "name" => merged.name,
      "description" => merged.description,
      "is_expansion" => merged.is_expansion,
      "weight_band" => merged.weight_band
    }
  end

  defp search_path(""), do: ~p"/admin/juegos"
  defp search_path(q), do: ~p"/admin/juegos?#{%{q: q}}"

  # T-01-37 convention: literal-clause dispatch on client input, never
  # `String.to_atom/1`. `:published` (the body section, D-19g-bis decision
  # 15) is deliberately unreachable here — no `phx-value-section-key` for
  # it is ever rendered — but a forged payload naming it still falls
  # through to `nil` rather than toggling the one section that must never
  # collapse.
  defp parse_section_key("draft"), do: :draft
  defp parse_section_key("retired"), do: :retired
  defp parse_section_key(_unrecognized), do: nil

  defp toggle_collapsed(collapsed, key) do
    if MapSet.member?(collapsed, key) do
      MapSet.delete(collapsed, key)
    else
      MapSet.put(collapsed, key)
    end
  end

  # D-37 gate 4: the chosen post-add landing behaviour — open Borradores
  # (if it was collapsed) and mark the new row `fresh` so
  # `assets/js/hooks/admin_list.js` scrolls it into view, following 076's
  # `.fresh` + scroll-into-view pattern rather than the superseded
  # `push_patch(to: filter_path(:draft, ""))`.
  defp land_on_fresh_draft(socket, game) do
    socket
    |> update(:collapsed_sections, &MapSet.delete(&1, :draft))
    |> assign(:fresh_game_id, game.id)
    |> load_groups()
  end

  defp visible_sections(groups) do
    Enum.filter(@sections, fn {key, _label} -> groups[key] != [] end)
  end

  defp expanded?(collapsed_sections, key), do: key not in collapsed_sections
  defp collapsible?(key), do: key in @collapsible_keys

  defp empty_heading(""), do: "Ningún juego todavía"
  defp empty_heading(_q), do: "Ningún juego coincide con la búsqueda"

  defp empty_body(""), do: "Agregá un juego pegando su ID o link de BGG."
  defp empty_body(_q), do: "Probá con otro nombre."

  defp pending?(game), do: game.status == :draft and game.enrichment_status == "pending"
  defp failed?(game), do: game.status == :draft and game.enrichment_status == "failed"

  # D-36's own predicate, mirrored (not re-derived): a game with no real
  # content at all. Scoped to Borradores rows only (D-25) — a published
  # game this empty would already have been moved to Borradores by the
  # `unpublish_still_empty_games` migration.
  defp missing_data?(%{description: description, cover_url: cover_url}) do
    (is_nil(description) or description == "") and is_nil(cover_url)
  end

  defp game_label(%{enrichment_status: "pending", bgg_id: bgg_id}), do: "Juego ##{bgg_id} (cargando…)"
  defp game_label(%{name: name}), do: name

  # D-03 (revised): natural Spanish list join for the edition-prompt
  # heading — "A", "A y B", "A, B y C". Names render through HEEx
  # escaping via the `<p>` interpolation, never raw.
  defp edition_names(games) do
    games
    |> Enum.map(& &1.name)
    |> join_with_y()
  end

  defp join_with_y([name]), do: name
  defp join_with_y([a, b]), do: "#{a} y #{b}"

  defp join_with_y(names) do
    {last, rest} = List.pop_at(names, -1)
    Enum.join(rest, ", ") <> " y " <> last
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app
      flash={@flash}
      current_scope={@current_scope}
      bottom_collapse
      admin_chrome
      active_tab={:juegos}
    >
      <div class="mx-auto w-full max-w-3xl space-y-6">
        <div id="juegos-page" phx-hook="AdminList" class="pk-admin-juegos space-y-6">
          <%!-- D-06: no back row, no visible title row. `Juegos` survives
          only as an accessible-name-only h1 — the tab bar (active_tab
          above) already names and highlights this page persistently. --%>
          <h1 class="sr-only">Juegos</h1>

          <%!-- D-07/D-08: the page's one pinned row — a 48px search field
          with the `+` at its right end. Hides on scroll-down, returns on
          scroll-up (assets/js/hooks/admin_list.js, ported from
          admin_rail.js), never while `#juegos-search-input` is focused or
          within 140px of the top. A raw `<input>`, not
          `AdminComponents.field/1`: `field/1`'s control is its own 44px
          label-wrapped block, unsuited to sitting inline with a 44px A3
          icon action in one 48px row (estante_live/index.ex:657-669's own
          shipped precedent). --%>
          <div id="juegos-search-wrap" class="pk-admin-juegos-search-wrap">
            <div class="pk-admin-juegos-search-row">
              <form id="juegos-search-form" phx-change="search">
                <input
                  type="text"
                  id="juegos-search-input"
                  name="q"
                  value={@q}
                  placeholder="Buscá un juego"
                  aria-label="Buscá un juego"
                  autocomplete="off"
                  phx-debounce="300"
                  onfocus="this.select()"
                />
              </form>
              <AdminComponents.action
                anatomy="a3"
                role="terciaria"
                id="juegos-add-action"
                aria-label="Agregar juego"
                phx-click="open-add-game-sheet"
              >
                <.icon name="hero-plus" class="size-5" />
              </AdminComponents.action>
            </div>
          </div>

          <%!-- D-10: the `+` sheet — verbatim per 076: header, one field,
          one commit. No `Crear a mano` (d51 — `Game.draft_changeset` does
          `validate_required([:bgg_id])`, there is no by-name insert path)
          and no hint line (d53 — the deleted hint wrongly promised "y el
          nivel", which enrichment never writes). Reuses `phx-submit="add-
          game"` verbatim so the existing handler and its
          `Catalog.add_game_from_bgg/1` call are untouched.

          D-12 (plan 01.8.3-04): the sheet has a SECOND state — the edition
          prompt, swapped in place following `GameLive.Form`'s own
          `bgg_link_sheet/1` precedent (`:if={@edition_prompt}` /
          `:if={!@edition_prompt}`, never both). Nothing renders on the page
          behind the sheet; the former page-level `#edition-prompt` block is
          gone. `confirm-edition`'s server-side guard (T-01.8.1-69) is
          untouched — only its render call site moved — and neither commit
          control below carries a client-suppliable game-id attribute. --%>
          <AdminComponents.sheet
            id="add-game-sheet"
            title="Agregar juego"
            open={@add_game_sheet_open}
            on_close={JS.push("close-add-game-sheet")}
          >
            <div class="pk-admin-juegos-sheet-body">
              <div :if={@edition_prompt} id="add-game-sheet-edition-prompt">
                <p>
                  Ya tenés {edition_names(@edition_prompt.games)} con este BGG ID. ¿Es otra edición?
                </p>
                <ul>
                  <li :for={game <- @edition_prompt.games}>
                    <AdminComponents.action
                      anatomy="a2"
                      role="terciaria"
                      navigate={~p"/admin/juegos/#{game.id}/editar"}
                    >
                      {game.name}
                    </AdminComponents.action>
                    <AdminComponents.status_dot status={game.status} />
                  </li>
                </ul>
                <AdminComponents.action
                  id="confirm-edition"
                  anatomy="a1"
                  role="principal"
                  phx-click="confirm-edition"
                  phx-disable-with="Agregando…"
                >
                  Sí, agregar edición
                </AdminComponents.action>
                <AdminComponents.action
                  id="cancel-edition"
                  anatomy="a2"
                  role="terciaria"
                  phx-click="cancel-edition"
                >
                  Cancelar
                </AdminComponents.action>
              </div>
              <form
                :if={!@edition_prompt}
                id="add-game-sheet-form"
                phx-submit="add-game"
                phx-change="add-game-input"
              >
                <AdminComponents.field
                  type="text"
                  id="add-game-sheet-input"
                  name="bgg_id"
                  label="Número o link de BGG"
                  placeholder="342942"
                  value={@bgg_id_input}
                  errors={if @bgg_id_error, do: [@bgg_id_error], else: []}
                />
                <AdminComponents.action
                  anatomy="a1"
                  role="principal"
                  type="submit"
                  commit
                  disabled={@bgg_id_input == ""}
                  phx-disable-with="Agregando…"
                >
                  Agregar
                </AdminComponents.action>
              </form>
            </div>
          </AdminComponents.sheet>

          <div :if={@loading} class="pk-admin-juegos-loading">
            <div :for={_n <- 1..8} class="skeleton h-10 w-full"></div>
          </div>

          <div :if={!@loading and @total == 0} class="pk-admin-juegos-empty">
            <h2>{empty_heading(@q)}</h2>
            <p>{empty_body(@q)}</p>
          </div>

          <div :if={!@loading and @total > 0} class="pk-admin-juegos-sections">
            <.section
              :for={{key, label} <- visible_sections(@groups)}
              key={key}
              label={label}
              games={@groups[key]}
              expanded={expanded?(@collapsed_sections, key)}
              collapsible={collapsible?(key)}
              copy_counts={@copy_counts}
              fresh_game_id={@fresh_game_id}
            />
          </div>
        </div>
      </div>

      <.draft_sheet
        id="draft-sheet"
        open={@draft_sheet_open}
        cover={@draft_sheet_cover}
        draft={@draft_sheet}
        error={@draft_sheet_error}
      />

      <%!-- D-11/D-17 (plan 01.8.3-04): the enrichment-arrival snackbar, off
      the existing {:game_enriched, id} signal — no new PubSub topic. Placed
      as a sibling of the page content, following estante_live/index.ex's
      own @action_snackbar call site. --%>
      <AdminComponents.snackbar
        :if={@enrichment_toast}
        id={@enrichment_toast.id}
        kind={@enrichment_toast.kind}
        message={@enrichment_toast.message}
        action={@enrichment_toast.action}
        on_close={JS.push("dismiss-enrichment-toast")}
      />
    </Layouts.app>
    """
  end

  # ============================================================
  # D-30's classic-form draft sheet — never mixed with the editor's two
  # field-sheet patterns (`GameLive.Form`'s `choice_sheet/1`/`text_sheet/1`,
  # plan 01.8.2-19): this sheet has exactly one commit control for all four
  # editable fields at once, and nothing writes until it fires.
  # ============================================================

  attr :id, :string, required: true
  attr :open, :boolean, required: true
  attr :cover, :string, default: nil
  attr :draft, :map, required: true
  attr :error, :string, default: nil

  defp draft_sheet(assigns) do
    ~H"""
    <AdminComponents.sheet
      id={@id}
      title="Publicar juego"
      subtitle="Revisá que esté bien y publicalo."
      open={@open}
      on_close={JS.push("close-draft-sheet")}
    >
      <form
        id="draft-sheet-form"
        phx-change="draft-sheet-input"
        phx-submit="publish-draft"
        class="pk-draft-sheet-form"
      >
        <div class="pk-draft-sheet-row pk-draft-sheet-row--cover">
          <img :if={@cover} src={@cover} alt="" class="pk-draft-sheet-cover" />
          <span
            :if={!@cover}
            class="pk-draft-sheet-cover pk-draft-sheet-cover--placeholder"
            aria-hidden="true"
          ></span>
          <p class="pk-draft-sheet-cover-hint">
            La tapa la trajo BoardGameGeek. Si está mal, se corrige desde el juego.
          </p>
        </div>

        <div class="pk-draft-sheet-row">
          <AdminComponents.field
            type="text"
            id="draft-sheet-name"
            name="name"
            label="Nombre"
            value={@draft.name}
          />
        </div>

        <div class="pk-draft-sheet-row">
          <AdminComponents.field
            type="textarea"
            id="draft-sheet-description"
            name="description"
            label="Descripción"
            value={@draft.description}
          />
        </div>

        <div class="pk-draft-sheet-row">
          <AdminComponents.field
            type="checkbox"
            id="draft-sheet-is-expansion"
            name="is_expansion"
            label="Es una expansión"
            checked={@draft.is_expansion}
          />
        </div>

        <div :if={!@draft.is_expansion} class="pk-draft-sheet-row">
          <AdminComponents.field
            type="select"
            id="draft-sheet-weight-band"
            name="weight_band"
            label="Nivel"
            prompt="Sin nivel"
            value={@draft.weight_band}
            options={Enum.map(Vocabulary.weight_bands(), &{&1.label, &1.value})}
          />
        </div>

        <p :if={@error} class="pk-draft-sheet-gate-line" role="alert" data-pk-draft-sheet-gate>
          {@error}
        </p>

        <%!-- D-30's documented S3 Contorno exception, same shape as D-27's
        top app bar: the one other filled, full-width control in the whole
        admin. D-24 keeps it live at all times — a blocked publish is
        explained by @error above, never by graying this button out. --%>
        <button
          type="submit"
          id="draft-sheet-publish"
          class="pk-draft-sheet-cta"
          data-pk-pressable="true"
          phx-disable-with="Publicando…"
        >
          Publicar
        </button>
      </form>
    </AdminComponents.sheet>
    """
  end

  attr :key, :atom, required: true
  attr :label, :string, required: true
  attr :games, :list, required: true
  attr :expanded, :boolean, required: true
  attr :collapsible, :boolean, required: true
  attr :copy_counts, :map, required: true
  attr :fresh_game_id, :integer, default: nil

  defp section(assigns) do
    ~H"""
    <section id={"juegos-section-#{@key}"} class="pk-admin-juegos-section">
      <div class="pk-admin-juegos-sentinel" data-pk-section-sentinel aria-hidden="true"></div>
      <h2 class="pk-admin-juegos-section-heading-wrap" data-pk-section-heading>
        <button
          :if={@collapsible}
          type="button"
          id={"juegos-section-toggle-#{@key}"}
          class="pk-admin-juegos-section-header pk-admin-juegos-section-header--collapsible"
          phx-click="toggle-section"
          phx-value-section-key={@key}
          aria-expanded={to_string(@expanded)}
          data-pk-section-toggle
        >
          <AdminComponents.list_section_label>
            {@label}<span class="pk-admin-juegos-count">{length(@games)}</span>
          </AdminComponents.list_section_label>
          <span class="pk-admin-juegos-caret" aria-hidden="true">
            <.icon name="hero-chevron-down-mini" class="size-4" />
          </span>
        </button>
        <div :if={!@collapsible} class="pk-admin-juegos-section-header">
          <AdminComponents.list_section_label>
            {@label}<span class="pk-admin-juegos-count">{length(@games)}</span>
          </AdminComponents.list_section_label>
        </div>
      </h2>
      <p :if={@expanded and @key == :draft} class="pk-admin-juegos-section-hint">
        Todavía no se ven en la web.
      </p>
      <div :if={@expanded} class="pk-admin-juegos-rows">
        <.game_row
          :for={game <- @games}
          game={game}
          copy_count={Map.get(@copy_counts, game.id, 0)}
          fresh={game.id == @fresh_game_id}
        />
      </div>
    </section>
    """
  end

  attr :game, :map, required: true
  attr :copy_count, :integer, required: true
  attr :fresh, :boolean, default: false

  defp game_row(assigns) do
    cond do
      pending?(assigns.game) -> pending_row(assigns)
      failed?(assigns.game) -> failed_row(assigns)
      assigns.game.status == :draft -> draft_row(assigns)
      true -> normal_row(assigns)
    end
  end

  # `list_row/1` cannot express a loading skeleton in place of its `cover`
  # img (it only ever accepts a URL), so this state is composed directly
  # against `list_row/1`'s own `pk-admin-row` markup shape rather than
  # forking the atom for every caller (D-18: "compose, do not
  # re-implement" — the exception is narrow and named, not a silent fork).
  defp pending_row(assigns) do
    ~H"""
    <div
      id={"game-row-#{@game.id}"}
      class={["pk-admin-row", @fresh && "pk-admin-juegos-row--fresh"]}
      data-pk-pressable="true"
    >
      <div class="skeleton pk-admin-row__cover" aria-hidden="true"></div>
      <span class="pk-admin-row__body">
        <span class="pk-admin-row__name">{game_label(@game)}</span>
      </span>
    </div>
    """
  end

  defp failed_row(assigns) do
    ~H"""
    <div
      id={"game-row-#{@game.id}"}
      class={["pk-admin-row", @fresh && "pk-admin-juegos-row--fresh"]}
      data-pk-pressable="true"
    >
      <span class="pk-admin-row__body">
        <span class="pk-admin-row__name">{game_label(@game)}</span>
        <span class="pk-admin-juegos-row-error" role="alert">
          <span>Error al traer datos de BGG.</span>
          <AdminComponents.action
            anatomy="a2"
            role="terciaria"
            phx-click="retry-enrichment"
            phx-value-game-id={@game.id}
          >
            Reintentar
          </AdminComponents.action>
        </span>
      </span>
    </div>
    """
  end

  # D-30/D-19i: a draft row acts in place (it opens the draft sheet, never
  # navigates), so it carries no chevron — `list_row/1`'s `opens_page`
  # stays at its `false` default. Distinct from `pending_row/1`/
  # `failed_row/1` above (an unfinished BGG fetch): this is any draft whose
  # enrichment already finished, so it renders through `list_row/1`
  # unmodified, same as `normal_row/1` below.
  defp draft_row(assigns) do
    ~H"""
    <AdminComponents.list_row
      id={"game-row-#{@game.id}"}
      cover={@game.thumbnail_url}
      name={@game.name}
      meta={@game.year_published && to_string(@game.year_published)}
      phx-click="open-draft-sheet"
      phx-value-game-id={@game.id}
      class={@fresh && "pk-admin-juegos-row--fresh"}
    >
      <:trailing>
        <AdminComponents.kind_tag :if={missing_data?(@game)} label="Sin datos" />
        <AdminComponents.count_pill count={@copy_count} />
      </:trailing>
    </AdminComponents.list_row>
    """
  end

  defp normal_row(assigns) do
    ~H"""
    <AdminComponents.list_row
      id={"game-row-#{@game.id}"}
      cover={@game.thumbnail_url}
      name={@game.name}
      meta={@game.year_published && to_string(@game.year_published)}
      navigate={~p"/admin/juegos/#{@game.id}/editar"}
      opens_page
      class={@fresh && "pk-admin-juegos-row--fresh"}
    >
      <:trailing>
        <AdminComponents.kind_tag :if={missing_data?(@game)} label="Sin datos" />
        <AdminComponents.count_pill count={@copy_count} />
      </:trailing>
    </AdminComponents.list_row>
    """
  end
end
