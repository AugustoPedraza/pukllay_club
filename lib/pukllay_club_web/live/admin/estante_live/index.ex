defmodule PukllayClubWeb.Admin.EstanteLive.Index do
  @moduledoc """
  `/admin/estantes` (D-08, plan 01.8.2-13) — search-first, one job: find a
  box. This is the real screen the phase tracer (01.8.2-01) was standing
  in for; the tracer's `?estante=` picker is gone outright, replaced by
  D-08's search: idle shows only the prompt and the 48px field, focusing
  the empty field shows up to 3 `Últimas búsquedas` (this LiveView's own
  session state, never persisted), typing shows suggestions via
  `Shelves.search_copies/1`, and picking one raises the page and opens the
  picked copy's estante as a rail (`Shelves.copies_on_shelf/1`) with that
  copy lifted.

  **D-00c (plan 01.8.2-16): placing and moving.** A copy with no spot
  opens the full-height «¿Dónde va?» sheet the instant it is selected —
  no intermediate button (`select_copy_struct/2` below). Its search
  (`Shelves.search_estantes_or_copies/2`) finds an estante by name or an
  already-placed game (resolving to its estante); choosing an empty
  estante places the copy directly as its first box, otherwise staff pick
  the exact spot — before the first box, between any two, or after the
  last — rendered as N+1 "+" slots whose 0-based index is passed straight
  to `Shelves.place_copy/3` with no translation layer. Moving (Task 3's
  `open-mover`, fired from the selected cover's options sheet) opens the
  SAME sheet: the copy keeps its old spot until a new one is chosen, then
  both changes commit through `place_copy/3`'s own single locked
  transaction — never a remove-then-place two-step (T-01.8.2-71).
  Every completed place/move/removal is undoable via `Shelves.
  restore_position/3` (`@undo_snapshot`, `@action_snackbar` — one Deshacer
  mechanism shared by every write this screen makes).

  **`?copy=<id>` (plan 01.8.2-18):** Pendientes' own rows (Sin ubicar,
  and Afuera once Phase 4 exists) navigate here with that literal
  query param instead of inventing a second selection mechanism —
  `mount/3` reads it and calls the SAME `select_copy_struct/2` a
  suggestion-row tap uses, so a Sin ubicar copy opens «¿Dónde va?»
  immediately (its own `shelf_id` is `nil`) and an Afuera copy lands on
  its estante's rail with itself lifted, exactly as picking it from the
  search dropdown would. An unknown/malformed id is silently ignored
  (falls through to the normal idle state) rather than raising, since a
  stale link should degrade, not error.

  Header: a 44px A3 Pendientes icon carrying D-19g's count badge
  (`Shelves.unplaced_copies/0`'s length — the SAME source the dashboard
  box reads, so the two counts can never disagree), then a plus that
  opens Administrar estantes to add a shelf. Order, rename, and delete
  happen on this list: each shelf row has a drag handle, a pencil, and
  a trash icon.

  Subscribes to `"admin:estantes"` (mirrors `Admin.GameLive.Index`'s
  `"admin:games"` subscription) and re-reads live per D-11: a broadcast
  for the estante currently on screen re-renders the rail; a broadcast for
  any other estante only refreshes the Pendientes badge, leaving the
  rail's scroll position alone; and if the SELECTED copy's own location
  changed underneath the viewing staff member (place/move/remove by
  someone else), a quiet 4-second snackbar says so via the shared admin
  snackbar mechanism (`Layouts.admin_flash/1`, D-19c) rather than a
  bespoke one. `Shelves.place_copy/3`/`remove_copy_from_shelf/1`'s own
  transaction re-reads the copy inside the lock (T-01.8.2-73), so a
  client-held slot index can never act on a copy the write path itself
  did not just verify.

  This route lives inside the existing `live_session :require_staff`
  block (T-01.8.2-03) — a signed-out visitor is redirected before this
  module ever mounts. No `/admin/estantes/:id` route exists or is added
  here (D-08: an estante has no page of its own).
  """
  use PukllayClubWeb, :live_view

  alias Phoenix.LiveView.JS
  alias PukllayClub.Catalog.Shelves
  alias PukllayClubWeb.Admin.PlacementSheet
  alias PukllayClubWeb.AdminComponents

  # D-08: "Últimas búsquedas (3)" — a per-session, in-memory recency list,
  # never written to the database (this is not a history feature).
  @max_recent 3

  @impl true
  def mount(params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PukllayClub.PubSub, "admin:estantes")
    end

    socket =
      socket
      |> assign(:page_title, "Estantes")
      |> assign(:query, "")
      |> assign(:suggestions, [])
      |> assign(:recent_searches, [])
      |> assign(:selected_copy, nil)
      |> assign(:open_shelf, nil)
      |> assign(:copies, [])
      |> assign(:copy_counts, %{})
      |> assign(:shelves, [])
      |> assign(:shelf_counts, %{})
      |> assign(:shelf_previews, %{})
      |> assign(:pending_count, pending_count())
      |> assign(:donde_va, nil)
      |> assign(:que_va_aca, nil)
      |> assign(:cover_options_open, false)
      |> assign(:confirm_remove, nil)
      |> assign(:undo_snapshot, nil)
      |> assign(:action_snackbar, nil)
      |> assign(:landed_copy_id, nil)
      |> assign(:revealed_copy_id, nil)
      |> assign(:revealed_shelf_id, nil)
      |> assign(:name_sheet, nil)
      |> assign(:confirm_delete, nil)
      |> assign(:deleted_shelf, nil)
      |> assign(:info_snackbar, nil)

    {:ok, socket |> load_board() |> apply_copy_param(params)}
  end

  defp apply_copy_param(socket, %{"copy" => raw_id}) do
    case parse_id(raw_id) do
      nil -> socket
      id -> select_copy_from_param(socket, id)
    end
  end

  defp apply_copy_param(socket, _params), do: socket

  defp select_copy_from_param(socket, id) do
    copy = Shelves.get_copy!(id)
    select_copy_struct(socket, copy)
  rescue
    Ecto.NoResultsError -> socket
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket) do
    query = String.slice(q, 0, 120)

    {:noreply,
     socket
     |> assign(:query, query)
     |> assign(:suggestions, Shelves.search_copies(query))}
  end

  @impl true
  def handle_event("pick-copy", %{"copy-id" => raw_id}, socket) do
    case parse_id(raw_id) do
      nil -> {:noreply, socket}
      id -> {:noreply, select_copy(socket, id)}
    end
  end

  @impl true
  def handle_event("clear", _params, socket) do
    {:noreply, reset_to_idle(socket)}
  end

  @impl true
  def handle_event("open-shelf", %{"shelf-id" => raw_id}, socket) do
    case parse_id(raw_id) do
      nil ->
        {:noreply, socket}

      shelf_id ->
        shelf = Shelves.get_shelf!(shelf_id)

        {:noreply,
         socket
         |> assign(:selected_copy, nil)
         |> assign(:query, "")
         |> assign(:suggestions, [])
         |> assign(:open_shelf, shelf)
         |> load_rail(%{shelf_id: shelf.id})}
    end
  end

  @impl true
  def handle_event("close-shelf", _params, socket) do
    {:noreply, reset_to_idle(socket)}
  end

  @impl true
  def handle_event("add-to-shelf", _params, socket) do
    shelf = socket.assigns.open_shelf
    copies = socket.assigns.copies

    {:noreply,
     assign(socket, :que_va_aca, %{
       shelf_id: shelf.id,
       index: length(copies),
       query: "",
       results: [],
       snapshot_ids: Enum.map(copies, & &1.id)
     })}
  end

  # ------------------------------------------------------------------
  # «¿Dónde va?» — placing/moving (D-00c, plan 01.8.2-16)
  # ------------------------------------------------------------------

  @impl true
  def handle_event("open-mover", _params, socket) do
    {:noreply,
     socket
     |> assign(:cover_options_open, false)
     |> open_donde_va(socket.assigns.selected_copy)}
  end

  @impl true
  def handle_event("donde-va-search", %{"q" => q}, socket) do
    query = String.slice(q, 0, 120)
    {:noreply, update(socket, :donde_va, &PlacementSheet.search(&1, query))}
  end

  @impl true
  def handle_event("donde-va-field-clear", _params, socket) do
    {:noreply, update(socket, :donde_va, &PlacementSheet.field_clear/1)}
  end

  @impl true
  def handle_event("donde-va-pick-estante", %{"shelf-id" => id}, socket) do
    # WR-03: a raising `String.to_integer/1` crashes the LiveView on a
    # forged/tampered client payload — route through the same `parse_id/1`
    # + no-op-on-`nil` fallback every sibling handler in this file uses.
    case parse_id(id) do
      nil ->
        {:noreply, socket}

      shelf_id ->
        shelf = Shelves.get_shelf!(shelf_id)
        {:noreply, apply_donde_va_pick(socket, PlacementSheet.pick_estante(socket.assigns.donde_va, shelf))}
    end
  end

  @impl true
  def handle_event("donde-va-pick-copy", %{"copy-id" => id}, socket) do
    case parse_id(id) do
      nil ->
        {:noreply, socket}

      copy_id ->
        copy = Shelves.get_copy!(copy_id)
        {:noreply, apply_donde_va_pick(socket, PlacementSheet.pick_copy(socket.assigns.donde_va, copy))}
    end
  end

  @impl true
  def handle_event("donde-va-commit", %{"index" => idx}, socket) do
    case parse_id(idx) do
      nil ->
        {:noreply, socket}

      index ->
        case socket.assigns.donde_va do
          %{estante: %{id: shelf_id}} ->
            {:noreply, commit_donde_va(socket, shelf_id, index)}

          _ ->
            {:noreply, socket}
        end
    end
  end

  @impl true
  def handle_event("donde-va-close", _params, socket) do
    donde_va = socket.assigns.donde_va
    socket = assign(socket, :donde_va, nil)

    # Decision 37/39: ✕ / tap outside / Esc cancels — for a genuinely
    # unplaced copy (this was a PLACE, not a MOVE) there is nothing left
    # to show, so the screen returns to idle. A move leaves the copy
    # exactly where it was (nothing was ever written before commit), so
    # the underlying answered view is simply left as-is.
    if donde_va && is_nil(donde_va.copy.shelf_id) do
      {:noreply, reset_to_idle(socket)}
    else
      {:noreply, socket}
    end
  end

  # ------------------------------------------------------------------
  # "+" slots and «¿Qué juego va acá?» (D-08, plan 01.8.2-16)
  # ------------------------------------------------------------------

  @impl true
  def handle_event("open-que-va-aca", %{"index" => idx}, socket) do
    case parse_id(idx) do
      nil ->
        {:noreply, socket}

      index ->
        copy = socket.assigns.selected_copy
        snapshot_ids = Enum.map(socket.assigns.copies, & &1.id)

        {:noreply,
         assign(socket, :que_va_aca, %{
           shelf_id: copy.shelf_id,
           index: index,
           query: "",
           results: [],
           snapshot_ids: snapshot_ids
         })}
    end
  end

  @impl true
  def handle_event("que-va-aca-search", %{"q" => q}, socket) do
    query = String.slice(q, 0, 120)
    results = if query == "", do: [], else: Shelves.search_copies(query)
    {:noreply, update(socket, :que_va_aca, fn qva -> %{qva | query: query, results: results} end)}
  end

  @impl true
  def handle_event("que-va-aca-pick", %{"copy-id" => id}, socket) do
    qva = socket.assigns.que_va_aca
    current_ids = qva.shelf_id |> Shelves.copies_on_shelf() |> Enum.map(& &1.id)

    with true <- current_ids == qva.snapshot_ids,
         copy_id when not is_nil(copy_id) <- parse_id(id) do
      copy = Shelves.get_copy!(copy_id)
      {:noreply, commit_que_va_aca(socket, qva, copy)}
    else
      false ->
        {:noreply,
         socket
         |> assign(:que_va_aca, nil)
         |> put_flash(:info, "El estante cambió mientras elegías un juego. Probá de nuevo.")}

      nil ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("que-va-aca-close", _params, socket) do
    {:noreply, assign(socket, :que_va_aca, nil)}
  end

  # ------------------------------------------------------------------
  # The selected cover's options sheet and Quitar del estante (D-08,
  # D-19f, D-19e, plan 01.8.2-16)
  # ------------------------------------------------------------------

  @impl true
  def handle_event("open-cover-options", %{"copy-id" => raw_id}, socket) do
    case parse_id(raw_id) do
      nil ->
        {:noreply, assign(socket, :cover_options_open, true)}

      id ->
        {:noreply,
         socket
         |> assign(:selected_copy, Shelves.get_copy!(id))
         |> assign(:cover_options_open, true)}
    end
  rescue
    Ecto.NoResultsError -> {:noreply, socket}
  end

  @impl true
  def handle_event("close-cover-options", _params, socket) do
    {:noreply, assign(socket, :cover_options_open, false)}
  end

  @impl true
  def handle_event("ask-quitar", %{"copy-id" => raw_id}, socket) do
    copy =
      case parse_id(raw_id) do
        nil ->
          socket.assigns.selected_copy

        id ->
          Enum.find(socket.assigns.copies, &(&1.id == id)) || Shelves.get_copy!(id)
      end

    {:noreply,
     socket
     |> assign(:cover_options_open, false)
     |> assign(:confirm_remove, copy)}
  end

  @impl true
  def handle_event("ask-quitar", _params, socket) do
    {:noreply,
     socket
     |> assign(:cover_options_open, false)
     |> assign(:confirm_remove, socket.assigns.selected_copy)}
  end

  @impl true
  def handle_event("reveal-copy", %{"id" => raw_id}, socket) do
    {:noreply, assign(socket, :revealed_copy_id, parse_id(raw_id))}
  end

  @impl true
  def handle_event("move-up", %{"shelf-id" => raw_id}, socket), do: move_board_shelf(socket, raw_id, :up)

  @impl true
  def handle_event("move-up", %{"copy-id" => raw_id}, socket), do: move_copy(socket, raw_id, :up)

  @impl true
  def handle_event("move-down", %{"shelf-id" => raw_id}, socket), do: move_board_shelf(socket, raw_id, :down)

  @impl true
  def handle_event("move-down", %{"copy-id" => raw_id}, socket), do: move_copy(socket, raw_id, :down)

  @impl true
  def handle_event("reveal-shelf", %{"id" => raw_id}, socket) do
    {:noreply, assign(socket, :revealed_shelf_id, parse_id(raw_id))}
  end

  @impl true
  def handle_event("open-new-shelf", _params, socket) do
    next_name = "Estante #{length(socket.assigns.shelves) + 1}"

    {:noreply,
     socket
     |> assign(:confirm_delete, nil)
     |> assign(:name_sheet, %{mode: :new, shelf: nil, name: next_name, error: nil})}
  end

  @impl true
  def handle_event("open-edit-shelf", %{"shelf-id" => raw_id}, socket) do
    case find_board_shelf(socket, raw_id) do
      nil ->
        {:noreply, socket}

      shelf ->
        {:noreply,
         socket
         |> assign(:confirm_delete, nil)
         |> assign(:name_sheet, %{mode: :edit, shelf: shelf, name: shelf.name, error: nil})}
    end
  end

  @impl true
  def handle_event("close-name-sheet", _params, socket) do
    {:noreply, assign(socket, :name_sheet, nil)}
  end

  @impl true
  def handle_event("validate-name", %{"name" => name}, socket) do
    {:noreply, update(socket, :name_sheet, fn sheet -> %{sheet | name: name, error: nil} end)}
  end

  @impl true
  def handle_event("save-name", %{"name" => name}, socket) do
    case socket.assigns.name_sheet do
      %{mode: :new} -> {:noreply, create_board_shelf(socket, name)}
      %{mode: :edit, shelf: shelf} -> {:noreply, rename_board_shelf(socket, shelf, name)}
    end
  end

  @impl true
  def handle_event("ask-delete", %{"shelf-id" => raw_id}, socket) do
    case find_board_shelf(socket, raw_id) do
      nil -> {:noreply, socket}
      shelf -> {:noreply, ask_delete_shelf(socket, shelf)}
    end
  end

  @impl true
  def handle_event("cancel-delete", _params, socket) do
    {:noreply, assign(socket, :confirm_delete, nil)}
  end

  @impl true
  def handle_event("confirm-delete", _params, socket) do
    shelf = socket.assigns.confirm_delete.shelf

    case Shelves.delete_shelf(shelf) do
      {:ok, snapshot} ->
        {:noreply,
         socket
         |> assign(:confirm_delete, nil)
         |> assign(:name_sheet, nil)
         |> assign(:deleted_shelf, snapshot)
         |> load_board()}

      {:error, _reason} ->
        {:noreply, assign(socket, :confirm_delete, nil)}
    end
  end

  @impl true
  def handle_event("undo-delete", _params, socket) do
    case socket.assigns.deleted_shelf do
      nil ->
        {:noreply, socket}

      snapshot ->
        case Shelves.restore_deleted_shelf(snapshot) do
          {:ok, _shelf} ->
            {:noreply, socket |> assign(:deleted_shelf, nil) |> load_board()}

          {:error, _reason} ->
            {:noreply,
             socket
             |> assign(:deleted_shelf, nil)
             |> put_flash(:error, "No se pudo deshacer: ya existe un estante con ese nombre.")}
        end
    end
  end

  @impl true
  def handle_event("dismiss-delete-snackbar", _params, socket) do
    {:noreply, assign(socket, :deleted_shelf, nil)}
  end

  @impl true
  def handle_event("dismiss-info-snackbar", _params, socket) do
    {:noreply, assign(socket, :info_snackbar, nil)}
  end

  @impl true
  def handle_event("cancel-quitar", _params, socket) do
    {:noreply, assign(socket, :confirm_remove, nil)}
  end

  @impl true
  def handle_event("confirm-quitar", _params, socket) do
    copy = socket.assigns.confirm_remove
    previous = %{shelf_id: copy.shelf_id, position: copy.position}

    case Shelves.remove_copy_from_shelf(copy.id) do
      {:ok, removed} ->
        {:noreply,
         socket
         |> assign(:confirm_remove, nil)
         |> assign(:undo_snapshot, %{copy_id: removed.id, shelf_id: previous.shelf_id, position: previous.position})
         |> clear_flash()
         |> assign(:action_snackbar, %{
           id: "estantes-action-snackbar",
           kind: "success",
           message: "Juego quitado del estante",
           action: %{label: "Deshacer", event: "undo-place"}
         })
         |> stay_on_shelf()}

      {:error, _reason} ->
        {:noreply,
         socket
         |> assign(:confirm_remove, nil)
         |> put_flash(:error, "No se pudo quitar el juego.")}
    end
  end

  # ------------------------------------------------------------------
  # The one shared Deshacer mechanism for every write this screen makes
  # ------------------------------------------------------------------

  @impl true
  def handle_event("undo-place", _params, socket) do
    case socket.assigns.undo_snapshot do
      nil ->
        {:noreply, socket}

      %{copy_id: copy_id, shelf_id: shelf_id, position: position} ->
        socket = socket |> assign(:undo_snapshot, nil) |> assign(:action_snackbar, nil)

        case Shelves.restore_position(copy_id, shelf_id, position) do
          {:ok, restored} -> {:noreply, maybe_show_restored(socket, restored)}
          {:error, _reason} -> {:noreply, socket}
        end
    end
  end

  @impl true
  def handle_event("dismiss-action-snackbar", _params, socket) do
    {:noreply, socket |> assign(:action_snackbar, nil) |> assign(:undo_snapshot, nil)}
  end

  @impl true
  def handle_info({:estante_updated, shelf_id}, socket) do
    socket = assign(socket, :pending_count, pending_count())
    {:noreply, reconcile_selection(socket, shelf_id)}
  end

  # No copy selected. The salon board still needs fresh counts, and an
  # open estante needs its rail re-read when that estante changed.
  defp reconcile_selection(%{assigns: %{selected_copy: nil, open_shelf: %{id: open_id}}} = socket, shelf_id) do
    socket = load_board(socket)
    if open_id == shelf_id, do: load_rail(socket, %{shelf_id: open_id}), else: socket
  end

  defp reconcile_selection(%{assigns: %{selected_copy: nil}} = socket, _shelf_id), do: load_board(socket)

  defp reconcile_selection(%{assigns: %{selected_copy: %{shelf_id: current}}} = socket, shelf_id)
       when current != shelf_id do
    # D-11: "a broadcast for a different estante ... does not disturb the
    # rail's scroll position" — leaving every rail-related assign
    # untouched is what keeps the LiveView diff empty for this branch.
    socket
  end

  defp reconcile_selection(%{assigns: %{selected_copy: old_copy}} = socket, _shelf_id) do
    fresh = Shelves.get_copy!(old_copy.id)

    if fresh.shelf_id != old_copy.shelf_id or fresh.position != old_copy.position do
      # D-11: "if a copy you are acting on changed underneath you, a quiet
      # snackbar says so" — routed through the shared admin snackbar
      # (`Layouts.admin_flash/1`, D-19c) rather than composing a second,
      # bespoke one; no `action`, so it takes the default 4s duration.
      socket
      |> put_flash(:info, "«#{fresh.game.name}» cambió de lugar.")
      |> select_copy_struct(fresh)
    else
      reload_rail(socket, fresh)
    end
  rescue
    Ecto.NoResultsError ->
      socket
      |> assign(:selected_copy, nil)
      |> assign(:copies, [])
      |> assign(:copy_counts, %{})
  end

  defp reload_rail(socket, copy) do
    socket
    |> assign(:selected_copy, copy)
    |> assign(:open_shelf, copy.shelf)
    |> load_rail(copy)
  end

  defp select_copy(socket, id) do
    copy = Shelves.get_copy!(id)

    socket
    |> select_copy_struct(copy)
    |> update(:recent_searches, &push_recent_list(&1, copy))
  rescue
    Ecto.NoResultsError -> socket
  end

  defp select_copy_struct(socket, copy) do
    socket =
      socket
      |> assign(:selected_copy, copy)
      |> assign(:query, copy.game.name)
      |> assign(:suggestions, [])
      |> assign(:cover_options_open, false)
      |> assign(:que_va_aca, nil)
      |> assign(:landed_copy_id, nil)
      |> assign(:open_shelf, copy.shelf)
      |> load_rail(copy)

    # D-00c (estante-ui-restart decision 36): a game with no spot opens
    # "¿Dónde va?" the instant it is selected — no intermediate button.
    if is_nil(copy.shelf_id), do: open_donde_va(socket, copy), else: socket
  end

  defp load_rail(socket, %{shelf_id: nil}) do
    socket
    |> assign(:copies, [])
    |> assign(:copy_counts, %{})
  end

  defp load_rail(socket, %{shelf_id: shelf_id}) do
    copies = Shelves.copies_on_shelf(shelf_id)
    game_ids = Enum.map(copies, & &1.game_id)

    socket
    |> assign(:copies, copies)
    |> assign(:copy_counts, Shelves.counts_for_games(game_ids))
  end

  defp stay_on_shelf(%{assigns: %{open_shelf: %{id: shelf_id}}} = socket) do
    socket
    |> assign(:selected_copy, nil)
    |> assign(:query, "")
    |> assign(:suggestions, [])
    |> assign(:cover_options_open, false)
    |> assign(:revealed_copy_id, nil)
    |> load_rail(%{shelf_id: shelf_id})
  end

  defp stay_on_shelf(socket), do: reset_to_idle(socket)

  defp move_copy(socket, raw_id, direction) do
    copies = socket.assigns.copies

    with id when is_integer(id) <- parse_id(raw_id),
         index when is_integer(index) <- Enum.find_index(copies, &(&1.id == id)),
         target when is_integer(target) <- shift_index(index, direction, length(copies)),
         %{id: shelf_id} <- socket.assigns.open_shelf do
      case Shelves.place_copy(id, shelf_id, target) do
        {:ok, _} -> {:noreply, load_rail(socket, %{shelf_id: shelf_id})}
        {:error, _} -> {:noreply, socket}
      end
    else
      _ -> {:noreply, socket}
    end
  end

  defp shift_index(index, :up, _total) when index > 0, do: index - 1
  defp shift_index(index, :down, total) when index < total - 1, do: index + 1
  defp shift_index(_index, _direction, _total), do: :edge

  defp reset_to_idle(socket) do
    socket
    |> assign(:selected_copy, nil)
    |> assign(:query, "")
    |> assign(:suggestions, [])
    |> assign(:copies, [])
    |> assign(:copy_counts, %{})
    |> assign(:cover_options_open, false)
    |> assign(:donde_va, nil)
    |> assign(:que_va_aca, nil)
    |> assign(:landed_copy_id, nil)
    |> assign(:open_shelf, nil)
    |> load_board()
  end

  defp open_donde_va(socket, copy) do
    assign(socket, :donde_va, PlacementSheet.open(copy))
  end

  # Picking an estante places the copy at the end of it and closes.
  defp apply_donde_va_pick(socket, {:commit, shelf_id, index}), do: commit_donde_va(socket, shelf_id, index)

  defp commit_donde_va(socket, shelf_id, index) do
    copy = socket.assigns.donde_va.copy

    socket
    |> assign(:donde_va, nil)
    |> commit_placement(copy, shelf_id, index)
  end

  defp commit_que_va_aca(socket, %{shelf_id: shelf_id, index: index}, copy) do
    socket
    |> assign(:que_va_aca, nil)
    |> commit_placement(copy, shelf_id, index)
  end

  # The one write path behind every "landing" this screen does — Task 1's
  # «¿Dónde va?» commit and Task 2's «¿Qué juego va acá?» commit both
  # funnel through here, so there is exactly one place that decides the
  # snackbar wording, snapshots the undo, and refreshes whichever rail is
  # currently on screen.
  defp commit_placement(socket, copy, shelf_id, index) do
    # WR-01: the previous location comes from `place_copy/3`'s own return
    # (verified under its advisory lock), never from `copy` above — that
    # struct can be stale by the time this commits if a different staff
    # member moved this exact copy while the «¿Dónde va?»/«¿Qué juego va
    # acá?» sheet was still open (PubSub reconciliation here only ever
    # refreshes what's RENDERED, never this already-captured `copy`).
    case Shelves.place_copy(copy.id, shelf_id, index) do
      {:ok, %{moved: moved, previous_shelf_id: previous_shelf_id, previous_position: previous_position}} ->
        fresh = Shelves.get_copy!(moved.id)
        message = if is_nil(previous_shelf_id), do: "Juego ubicado", else: "Juego movido"

        socket
        |> refresh_after_write(fresh)
        |> assign(:undo_snapshot, %{
          copy_id: fresh.id,
          shelf_id: previous_shelf_id,
          position: previous_position
        })
        |> clear_flash()
        |> assign(:action_snackbar, %{
          id: "estantes-action-snackbar",
          kind: "success",
          message: message,
          action: %{label: "Deshacer", event: "undo-place"}
        })
        |> assign(:landed_copy_id, fresh.id)

      {:error, _reason} ->
        put_flash(socket, :error, "No se pudo ubicar el juego.")
    end
  end

  defp refresh_after_write(%{assigns: %{selected_copy: %{id: id}}} = socket, %{id: id} = fresh) do
    reload_rail(socket, fresh)
  end

  defp refresh_after_write(%{assigns: %{selected_copy: %{shelf_id: shelf_id}}} = socket, %{shelf_id: shelf_id})
       when not is_nil(shelf_id) do
    load_rail(socket, socket.assigns.selected_copy)
  end

  defp refresh_after_write(%{assigns: %{open_shelf: %{id: shelf_id}}} = socket, %{shelf_id: shelf_id} = fresh) do
    socket
    |> assign(:selected_copy, fresh)
    |> assign(:query, fresh.game.name)
    |> load_board()
    |> load_rail(fresh)
  end

  defp refresh_after_write(socket, _fresh), do: load_board(socket)

  defp maybe_show_restored(%{assigns: %{selected_copy: %{id: id}}} = socket, %{id: id} = restored) do
    fresh = Shelves.get_copy!(restored.id)
    reload_rail(socket, fresh)
  end

  defp maybe_show_restored(%{assigns: %{selected_copy: %{shelf_id: shelf_id}}} = socket, %{shelf_id: shelf_id})
       when not is_nil(shelf_id) do
    load_rail(socket, socket.assigns.selected_copy)
  end

  defp maybe_show_restored(%{assigns: %{open_shelf: %{id: shelf_id}}} = socket, %{shelf_id: shelf_id} = restored) do
    fresh = Shelves.get_copy!(restored.id)

    socket
    |> assign(:selected_copy, fresh)
    |> load_board()
    |> load_rail(fresh)
  end

  defp maybe_show_restored(socket, _restored), do: load_board(socket)

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {int, ""} -> int
      _not_an_integer -> nil
    end
  end

  defp parse_id(_non_binary), do: nil

  defp find_board_shelf(socket, raw_id) do
    case parse_id(raw_id) do
      nil -> nil
      id -> Enum.find(socket.assigns.shelves, &(&1.id == id))
    end
  end

  defp ask_delete_shelf(socket, shelf) do
    count = Map.get(socket.assigns.shelf_counts, shelf.id, 0)

    socket
    |> assign(:name_sheet, nil)
    |> assign(:confirm_delete, %{shelf: shelf, count: count})
  end

  defp create_board_shelf(socket, name) do
    case Shelves.create_shelf(%{name: name}) do
      {:ok, _shelf} ->
        socket
        |> assign(:name_sheet, nil)
        |> assign(:info_snackbar, %{message: "Estante creado"})
        |> load_board()

      {:error, changeset} ->
        error = changeset.errors |> translate_errors(:name) |> List.first()
        update(socket, :name_sheet, fn sheet -> %{sheet | name: name, error: error} end)
    end
  end

  defp rename_board_shelf(socket, shelf, name) do
    case Shelves.rename_shelf(shelf, name) do
      {:ok, _shelf} ->
        socket = socket |> assign(:name_sheet, nil) |> load_board()

        if shelf.name == name,
          do: socket,
          else: assign(socket, :info_snackbar, %{message: "Nombre guardado"})

      {:error, changeset} ->
        error = changeset.errors |> translate_errors(:name) |> List.first()
        update(socket, :name_sheet, fn sheet -> %{sheet | name: name, error: error} end)
    end
  end

  defp name_sheet_title(%{mode: :new}), do: "Nuevo estante"
  defp name_sheet_title(%{mode: :edit}), do: "Editar estante"

  defp name_sheet_commit(%{mode: :new}), do: "Crear estante"
  defp name_sheet_commit(%{mode: :edit}), do: "Guardar"

  defp name_sheet_subtitle(%{mode: :new}, shelves, _counts), do: "#{length(shelves)} estantes"

  defp name_sheet_subtitle(%{mode: :edit, shelf: shelf}, _shelves, counts) do
    "#{Map.get(counts, shelf.id, 0)} juegos"
  end

  defp move_board_shelf(socket, raw_id, direction) do
    case parse_id(raw_id) do
      nil ->
        {:noreply, socket}

      id ->
        {:ok, _shelf} = id |> Shelves.get_shelf!() |> Shelves.move_shelf(direction)
        {:noreply, load_board(socket)}
    end
  end

  defp load_board(socket) do
    shelves = Shelves.list_shelves()

    socket
    |> assign(:shelves, shelves)
    |> assign(:shelf_counts, Shelves.counts_for_shelves(Enum.map(shelves, & &1.id)))
    |> assign(:shelf_previews, Shelves.preview_covers_by_shelf(4))
    |> assign(:pending_count, pending_count())
  end

  defp shelf_count_label(0), do: "Vacío"
  defp shelf_count_label(1), do: "1 caja"
  defp shelf_count_label(count), do: "#{count} cajas"

  defp pending_count, do: length(Shelves.unplaced_copies())

  defp pendientes_aria_label(0), do: "Pendientes"
  defp pendientes_aria_label(count), do: "Pendientes, #{count} pendientes"

  defp badge_text(count) when count > 99, do: "99+"
  defp badge_text(count), do: Integer.to_string(count)

  # D-03: "copia N de M" (N = the copy's own stable `number`, M = every
  # copy of that game, on or off any estante) appears only when the game
  # has more than one copy; "caja N de M" (D-04) always counts boxes on
  # THIS estante, from the real `position` order — never the render index
  # standing in for either number.
  defp cover_alt(copy, index, total_on_shelf, copy_counts) do
    caja = "caja #{index + 1} de #{total_on_shelf}"
    total_for_game = Map.get(copy_counts, copy.game_id, 1)

    if total_for_game > 1 do
      "#{copy.game.name}, copia #{copy.number} de #{total_for_game}, #{caja}"
    else
      "#{copy.game.name}, #{caja}"
    end
  end

  # Visible second line of a shelf row: where the box sits, and the
  # facts staff use to tell two covers apart (players, time, year).
  defp shelf_game_meta(copy, index, total_on_shelf, copy_counts) do
    caja = "caja #{index + 1} de #{total_on_shelf}"
    total_for_game = Map.get(copy_counts, copy.game_id, 1)

    place =
      if total_for_game > 1 do
        "copia #{copy.number} de #{total_for_game}, #{caja}"
      else
        caja
      end

    [place, players_text(copy.game), tiempo_text(copy.game), year_text(copy.game)]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" · ")
  end

  defp players_text(%{min_players: nil}), do: nil

  defp players_text(%{min_players: min, max_players: max}) when is_nil(max) or min == max, do: "#{min} jugadores"

  defp players_text(%{min_players: min, max_players: max}), do: "#{min}-#{max} jugadores"

  defp tiempo_text(%{min_playtime: nil, max_playtime: nil, playing_time: nil}), do: nil
  defp tiempo_text(%{min_playtime: nil, max_playtime: nil, playing_time: minutes}), do: "#{minutes} min"
  defp tiempo_text(%{min_playtime: nil, max_playtime: max}), do: "#{max} min"
  defp tiempo_text(%{min_playtime: min, max_playtime: nil}), do: "#{min} min"
  defp tiempo_text(%{min_playtime: min, max_playtime: max}) when min == max, do: "#{min} min"
  defp tiempo_text(%{min_playtime: min, max_playtime: max}), do: "#{min}-#{max} min"

  defp year_text(%{year_published: nil}), do: nil
  defp year_text(%{year_published: year}), do: to_string(year)

  defp push_recent_list(recent, copy) do
    Enum.take([copy | Enum.reject(recent, &(&1.id == copy.id))], @max_recent)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app
      flash={@flash}
      current_scope={@current_scope}
      bottom_collapse
      admin_chrome
      active_tab={:estantes}
    >
      <div class="mx-auto w-full max-w-3xl space-y-6">
        <div
          id="estantes-page"
          phx-hook="AdminRail"
          class="pk-estantes"
          data-raised={to_string(@open_shelf != nil)}
        >
          <%!-- The header icons come BEFORE the title in DOM order and are
          absolutely positioned (`.pk-estantes-header-actions`, `.pk-estantes`
          itself is the `position: relative` anchor) so `<h1>`'s own
          `nextElementSibling` is genuine body content, not a header
          sibling — `test/visual/admin_components.mjs`'s D3 check walks
          exactly that sibling to measure the page-head-to-body rhythm, and
          a title+icons flex row where the icons come AFTER the title in
          DOM broke that measurement (found live against this screen,
          `01.8.2-13`'s own Task 3 harness run). Visual order (title left,
          icons right) is unaffected — it is drawn purely by
          `position: absolute`, not by DOM order. --%>
          <div :if={@open_shelf} class="pk-estantes-shelf-head">
            <button
              type="button"
              id="estantes-back"
              class="pk-admin-back-row"
              data-pk-pressable="true"
              phx-click="close-shelf"
            >
              <.icon name="hero-chevron-left-mini" class="size-5" />
              <span>Volver</span>
            </button>
            <h1 class="pk-admin-page-title">{@open_shelf.name}</h1>
          </div>

          <div :if={is_nil(@open_shelf)} class="pk-estantes-header-actions">
            <span class="pk-estantes-icon-badge">
              <AdminComponents.action
                anatomy="a3"
                role="terciaria"
                aria-label={pendientes_aria_label(@pending_count)}
                navigate="/admin/estantes/pendientes"
              >
                <.icon name="hero-inbox" class="size-5" />
              </AdminComponents.action>
              <span
                :if={@pending_count > 0}
                class="pk-estantes-icon-badge__count"
                aria-hidden="true"
              >
                {badge_text(@pending_count)}
              </span>
            </span>
            <AdminComponents.action
              anatomy="a3"
              role="terciaria"
              aria-label="Agregar un estante"
              phx-click="open-new-shelf"
            >
              <.icon name="hero-plus" class="size-5" />
            </AdminComponents.action>
          </div>
          <h1 :if={is_nil(@open_shelf)} class="pk-admin-page-title pk-estantes-title">Estantes</h1>

          <div :if={is_nil(@open_shelf)} id="estantes-search-wrap" class="pk-estantes-search-wrap">
            <form id="estantes-search-form" phx-change="search" class="pk-estantes-search">
              <input
                type="text"
                id="estantes-search-input"
                name="q"
                value={@query}
                placeholder="Buscá un juego"
                aria-label="Buscá un juego"
                autocomplete="off"
                phx-debounce="200"
                onfocus="this.select()"
              />
              <button
                :if={@query != "" or @selected_copy}
                type="button"
                class="pk-estantes-search__clear"
                aria-label="Limpiar búsqueda"
                phx-click="clear"
              >
                <.icon name="hero-x-mark" class="size-5" />
              </button>

              <div class="pk-estantes-dropdown" id="estantes-dropdown">
                <div :if={@query != "" and @suggestions != []} id="estantes-suggestions">
                  <.suggestion_row
                    :for={copy <- @suggestions}
                    id={"suggestion-#{copy.id}"}
                    copy={copy}
                  />
                </div>

                <div :if={@query != "" and @suggestions == []} class="pk-estantes-no-match">
                  <p class="pk-estantes-no-match__hint">Ningún juego se llama así.</p>
                  <AdminComponents.list_row
                    id="estantes-create-row"
                    name={"Crear «#{@query}»"}
                    meta="Agregarlo al catálogo"
                    navigate={~p"/admin/juegos?nombre=#{@query}"}
                    opens_page
                  />
                </div>

                <div :if={@query == "" and @recent_searches != []} id="estantes-recent">
                  <AdminComponents.list_section_label>
                    Últimas búsquedas
                  </AdminComponents.list_section_label>
                  <.suggestion_row
                    :for={copy <- @recent_searches}
                    id={"recent-#{copy.id}"}
                    copy={copy}
                  />
                </div>

                <p :if={@query == "" and @recent_searches == []} class="pk-estantes-no-recent">
                  Todavía no buscaste ningún juego.
                </p>
              </div>
            </form>
          </div>

          <div
            :if={is_nil(@open_shelf)}
            id="estantes-board"
            class="pk-estantes-board"
            phx-hook="AdminReorder"
          >
            <p :if={@shelves == []} class="pk-admin-empty-note">
              Todavía no hay estantes. Tocá + para crear uno.
            </p>

            <.link
              :if={@pending_count > 0}
              id="estantes-sin-ubicar"
              navigate={~p"/admin/estantes/pendientes"}
              class="pk-estantes-queue"
              data-pk-pressable="true"
            >
              <span class="pk-admin-status-dot pk-admin-status-dot--sin_lugar" aria-hidden="true"></span>
              <span>Sin ubicar · {@pending_count}</span>
            </.link>

            <div
              :for={shelf <- @shelves}
              id={"reorder-shelf-#{shelf.id}"}
              class="pk-estantes-board-row"
              data-pk-reorder-row
            >
              <button
                type="button"
                class="pk-admin-reorder-row__handle"
                data-pk-pressable="true"
                aria-label="Reordenar"
                phx-click={JS.push("reveal-shelf", value: %{id: shelf.id})}
              >
                <.icon name="hero-bars-3" class="size-5" />
              </button>
              <div
                :if={@revealed_shelf_id == shelf.id}
                class="pk-admin-reorder-row__arrows"
                role="group"
                aria-label="Orden"
              >
                <button
                  type="button"
                  class="pk-admin-reorder-row__arrow"
                  data-pk-pressable="true"
                  aria-label={"Subir #{shelf.name}"}
                  phx-click={JS.push("move-up", value: %{"shelf-id" => shelf.id})}
                >
                  <.icon name="hero-arrow-up" class="size-4" />
                </button>
                <button
                  type="button"
                  class="pk-admin-reorder-row__arrow"
                  data-pk-pressable="true"
                  aria-label={"Bajar #{shelf.name}"}
                  phx-click={JS.push("move-down", value: %{"shelf-id" => shelf.id})}
                >
                  <.icon name="hero-arrow-down" class="size-4" />
                </button>
              </div>
              <button
                type="button"
                id={"estantes-shelf-#{shelf.id}"}
                class="pk-estantes-shelf"
                data-pk-pressable="true"
                phx-click="open-shelf"
                phx-value-shelf-id={shelf.id}
              >
                <span class="pk-estantes-shelf__top">
                  <span class="pk-estantes-shelf__name">{shelf.name}</span>
                  <span class="pk-estantes-shelf__count">
                    {shelf_count_label(Map.get(@shelf_counts, shelf.id, 0))}
                  </span>
                </span>
                <span
                  :if={Map.get(@shelf_previews, shelf.id, []) != []}
                  class="pk-estantes-strip"
                  aria-hidden="true"
                >
                  <span
                    :for={cover <- Map.get(@shelf_previews, shelf.id, [])}
                    class="pk-estantes-strip__box"
                  >
                    <img :if={cover.thumbnail_url} src={cover.thumbnail_url} alt="" />
                  </span>
                </span>
              </button>
              <span class="pk-admin-reorder-row__actions">
                <button
                  type="button"
                  class="pk-admin-reorder-row__options"
                  data-pk-pressable="true"
                  aria-label={"Editar #{shelf.name}"}
                  phx-click="open-edit-shelf"
                  phx-value-shelf-id={shelf.id}
                >
                  <.icon name="hero-pencil" class="size-5" />
                </button>
                <button
                  type="button"
                  class="pk-admin-reorder-row__options pk-admin-reorder-row__options--danger"
                  data-pk-pressable="true"
                  aria-label={"Eliminar #{shelf.name}"}
                  phx-click="ask-delete"
                  phx-value-shelf-id={shelf.id}
                >
                  <.icon name="hero-trash" class="size-5" />
                </button>
              </span>
            </div>
          </div>

          <div :if={@open_shelf} class="pk-estantes-answer">
            <div :if={@copies == []} class="pk-estantes-empty">
              <p>Este estante está vacío.</p>
            </div>

            <div
              :if={@copies != []}
              id="estantes-shelf-games"
              class="pk-estantes-games"
              phx-hook="AdminReorder"
            >
              <AdminComponents.reorder_row
                :for={{copy, index} <- Enum.with_index(@copies)}
                id={"estante-copy-#{copy.id}"}
                revealed={@revealed_copy_id == copy.id}
                on_reveal={JS.push("reveal-copy", value: %{id: copy.id})}
                on_up={JS.push("move-up", value: %{"copy-id" => copy.id})}
                on_down={JS.push("move-down", value: %{"copy-id" => copy.id})}
                up_label={"Subir #{copy.game.name}"}
                down_label={"Bajar #{copy.game.name}"}
                class={@selected_copy && copy.id == @selected_copy.id && "pk-estantes-game--selected"}
              >
                <span
                  class="pk-estantes-game__main"
                  aria-label={cover_alt(copy, index, length(@copies), @copy_counts)}
                  data-pk-rail-selected={to_string(@selected_copy && copy.id == @selected_copy.id)}
                >
                  <img
                    :if={copy.game.thumbnail_url}
                    src={copy.game.thumbnail_url}
                    alt=""
                    class="pk-admin-row__cover"
                  />
                  <span :if={!copy.game.thumbnail_url} class="pk-admin-row__cover" aria-hidden="true"></span>
                  <span class="pk-admin-row__body">
                    <span class="pk-admin-row__name">{copy.game.name}</span>
                    <span class="pk-admin-row__meta">
                      {shelf_game_meta(copy, index, length(@copies), @copy_counts)}
                    </span>
                  </span>
                </span>
                <.link
                  navigate={~p"/juegos/#{copy.game}"}
                  class="pk-estantes-game__icon"
                  aria-label={"Ver ficha de #{copy.game.name}"}
                >
                  <.icon name="hero-eye" class="size-5" />
                </.link>
                <button
                  type="button"
                  class="pk-estantes-game__icon pk-estantes-game__icon--danger"
                  data-pk-pressable="true"
                  aria-label={"Quitar #{copy.game.name} del estante"}
                  phx-click="ask-quitar"
                  phx-value-copy-id={copy.id}
                >
                  <.icon name="hero-trash" class="size-5" />
                </button>
              </AdminComponents.reorder_row>
            </div>
          </div>
        </div>
      </div>

      <button
        :if={@open_shelf && is_nil(@que_va_aca) && is_nil(@donde_va) && !@cover_options_open}
        type="button"
        id="estantes-add"
        class="pk-estantes-add"
        data-pk-pressable="true"
        phx-click="add-to-shelf"
        aria-label="Poner un juego"
      >
        <.icon name="hero-plus" class="size-6" />
      </button>

      <AdminComponents.placement_sheet :if={@donde_va} id="donde-va-sheet" state={@donde_va} />

      <AdminComponents.sheet
        :if={@que_va_aca}
        id="que-va-aca-sheet"
        title="¿Qué juego va acá?"
        subtitle={
          (@open_shelf && @open_shelf.name) ||
            (@selected_copy && @selected_copy.shelf && @selected_copy.shelf.name)
        }
        open
        on_close={JS.push("que-va-aca-close")}
        class="pk-estantes-sheet--full"
      >
        <:commit>
          <form
            id="que-va-aca-search-form"
            class="pk-donde-va-search"
            phx-change="que-va-aca-search"
            phx-submit="que-va-aca-search"
          >
            <input
              type="text"
              id="que-va-aca-search-input"
              name="q"
              value={@que_va_aca.query}
              placeholder="Buscá el juego que va acá"
              aria-label="Buscá el juego que va acá"
              autocomplete="off"
              phx-debounce="200"
              onfocus="this.select()"
            />
          </form>
        </:commit>

        <div :if={@que_va_aca.query == ""} id="que-va-aca-unplaced">
          <AdminComponents.list_section_label>
            Sin ubicar · {length(Shelves.unplaced_copies())}
          </AdminComponents.list_section_label>
          <AdminComponents.list_row
            :for={copy <- Shelves.unplaced_copies()}
            id={"que-va-aca-unplaced-#{copy.id}"}
            cover={copy.game.thumbnail_url}
            name={copy.game.name}
            phx-click="que-va-aca-pick"
            phx-value-copy-id={copy.id}
          />
        </div>

        <div
          :if={@que_va_aca.query != "" and @que_va_aca.results == []}
          class="pk-estantes-no-match"
        >
          <p class="pk-estantes-no-match__hint">Ningún juego se llama así.</p>
          <%!-- Crear routes to the Juegos new-game editor with the name
          filled in — placing the created game straight into THIS exact
          slot (rather than opening a second "¿Dónde va?") is plan
          01.8.2-20's return-path wiring; this row only names the handoff
          (estante-ui-restart decision 66). --%>
          <AdminComponents.list_row
            id="que-va-aca-create-row"
            name={"Crear «#{@que_va_aca.query}»"}
            meta="Agregarlo al catálogo"
            navigate={~p"/admin/juegos?nombre=#{@que_va_aca.query}"}
            opens_page
          />
        </div>

        <div :if={@que_va_aca.query != "" and @que_va_aca.results != []} id="que-va-aca-results">
          <AdminComponents.list_row
            :for={copy <- @que_va_aca.results}
            id={"que-va-aca-result-#{copy.id}"}
            cover={copy.game.thumbnail_url}
            name={copy.game.name}
            meta={copy.shelf && copy.shelf.name}
            phx-click="que-va-aca-pick"
            phx-value-copy-id={copy.id}
          />
        </div>
      </AdminComponents.sheet>

      <AdminComponents.sheet
        :if={@cover_options_open and @selected_copy}
        id="cover-options-sheet"
        title={@selected_copy.game.name}
        subtitle={@selected_copy.shelf && @selected_copy.shelf.name}
        cover={@selected_copy.game.thumbnail_url}
        open
        on_close={JS.push("close-cover-options")}
      >
        <AdminComponents.action
          anatomy="a4"
          role="terciaria"
          navigate={~p"/juegos/#{@selected_copy.game}"}
        >
          Ver ficha
        </AdminComponents.action>
        <AdminComponents.action anatomy="a4" role="terciaria" phx-click="open-mover">
          Mover
        </AdminComponents.action>
        <AdminComponents.action anatomy="a4" role="peligro" phx-click="ask-quitar">
          Quitar del estante
        </AdminComponents.action>
      </AdminComponents.sheet>

      <AdminComponents.dialog
        :if={@confirm_remove}
        id="confirm-quitar-dialog"
        question={"¿Quitar #{@confirm_remove.game.name} del estante?"}
        consequence="Queda sin lugar hasta que lo vuelvas a ubicar."
        verb="Quitar"
        open
        on_confirm={JS.push("confirm-quitar")}
        on_cancel={JS.push("cancel-quitar")}
      />

      <AdminComponents.snackbar
        :if={@action_snackbar}
        id={@action_snackbar.id}
        kind={@action_snackbar.kind}
        message={@action_snackbar.message}
        action={@action_snackbar.action}
        on_close={JS.push("dismiss-action-snackbar")}
      />

      <AdminComponents.sheet
        :if={@name_sheet}
        id="shelf-name-sheet"
        title={name_sheet_title(@name_sheet)}
        subtitle={name_sheet_subtitle(@name_sheet, @shelves, @shelf_counts)}
        open
        on_close={JS.push("close-name-sheet")}
      >
        <form
          id="shelf-name-form"
          phx-change="validate-name"
          phx-submit="save-name"
          class="pk-admin-stacked-form"
        >
          <AdminComponents.field
            id="shelf-name-input"
            name="name"
            type="text"
            label="Nombre"
            value={@name_sheet.name}
            errors={if @name_sheet.error, do: [@name_sheet.error], else: []}
            maxlength="40"
            autocomplete="off"
            onfocus="this.select()"
          />
          <p class="pk-admin-empty-note">Un nombre que se reconozca en el salón.</p>
          <AdminComponents.action anatomy="a1" role="principal" type="submit">
            {name_sheet_commit(@name_sheet)}
          </AdminComponents.action>
        </form>
      </AdminComponents.sheet>

      <AdminComponents.dialog
        :if={@confirm_delete}
        id="confirm-delete-shelf-dialog"
        question={"¿Eliminar #{@confirm_delete.shelf.name}?"}
        consequence={"Sus #{@confirm_delete.count} juegos quedan sin lugar hasta que los vuelvas a ubicar."}
        verb="Eliminar"
        open
        on_confirm={JS.push("confirm-delete")}
        on_cancel={JS.push("cancel-delete")}
      />

      <AdminComponents.snackbar
        :if={@deleted_shelf}
        id="delete-shelf-snackbar"
        kind="success"
        message="Estante eliminado"
        action={%{label: "Deshacer", event: "undo-delete"}}
        on_close={JS.push("dismiss-delete-snackbar")}
      />

      <AdminComponents.snackbar
        :if={@info_snackbar}
        id="estantes-info-snackbar"
        kind="success"
        message={@info_snackbar.message}
        on_close={JS.push("dismiss-info-snackbar")}
      />
    </Layouts.app>
    """
  end

  attr :id, :string, required: true
  attr :copy, :any, required: true

  defp suggestion_row(assigns) do
    ~H"""
    <AdminComponents.list_row
      id={@id}
      cover={@copy.game.thumbnail_url}
      name={@copy.game.name}
      phx-click="pick-copy"
      phx-value-copy-id={@copy.id}
    >
      <:trailing>
        <span :if={@copy.shelf} class="pk-estantes-row-meta">{@copy.shelf.name}</span>
        <AdminComponents.status_dot :if={is_nil(@copy.shelf_id)} status={:sin_lugar} />
      </:trailing>
    </AdminComponents.list_row>
    """
  end
end
