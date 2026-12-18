defmodule PukllayClubWeb.Admin.PlacementSheet do
  @moduledoc """
  The pure state transitions behind the "¿Dónde va?" sheet, extracted
  (plan 01.8.2-21, D-32) so `EstanteLive.Index` and `GameLive.Form`'s
  ESTANTE block share ONE placement path. Picking an estante places the
  copy at the end of that shelf and closes. Picking a different estante
  later moves it there.

  Every function here is pure state-shaping over the sheet's own map
  (`%{copy:, query:, results:, estante:, copies:}`) — the actual write
  (`Shelves.place_copy/3`, the snackbar/Deshacer wiring) stays owned by
  each caller's own `handle_event/3`, since the two screens differ in
  surrounding chrome (a full rail vs. an editor row) and in what a
  successful commit should refresh. `AdminComponents.placement_sheet/1`
  is the matching shared RENDER half.
  """

  alias PukllayClub.Catalog.Shelves

  @doc "Initial sheet state for placing/moving `copy` (D-00c)."
  @spec open(struct()) :: map()
  def open(copy), do: %{copy: copy, query: "", results: [], estante: nil, copies: []}

  @doc """
  Live search-as-you-type over estantes and already-placed copies
  (`Shelves.search_estantes_or_copies/2`), excluding the copy being
  placed/moved from its own results.
  """
  @spec search(map(), String.t()) :: map()
  def search(state, query) do
    results = if query == "", do: [], else: Shelves.search_estantes_or_copies(query, state.copy.id)
    %{state | query: query, results: results, estante: nil, copies: []}
  end

  @doc "Clears the search field back to the estante-list idle state."
  @spec field_clear(map()) :: map()
  def field_clear(state), do: %{state | query: "", results: [], estante: nil, copies: []}

  @doc """
  Picks an estante and finishes. The copy goes at the end of that shelf.
  An empty shelf is index 0. Picking a different estante later moves the
  copy to the end of the new one. There is no second step to choose a gap.
  """
  @spec pick_estante(map(), struct()) :: {:commit, integer(), non_neg_integer()}
  def pick_estante(state, %{id: shelf_id}) do
    index =
      shelf_id
      |> Shelves.copies_on_shelf()
      |> Enum.reject(&(&1.id == state.copy.id))
      |> length()

    {:commit, shelf_id, index}
  end

  @doc "Picks an already-placed copy from search results — resolves to ITS estante."
  @spec pick_copy(map(), struct()) :: {:commit, integer(), non_neg_integer()}
  def pick_copy(state, copy), do: pick_estante(state, copy.shelf)
end
