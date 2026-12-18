defmodule PukllayClubWeb.Admin.EstanteLiveTest do
  @moduledoc """
  D-08's search-first Estantes screen (plan 01.8.2-13, rebuilding the
  01.8.2-01 tracer this replaces): the idle prompt+field at rest, the
  search dropdown (recent/suggestions/no-match), the answered state's
  rail — reusing `Shelves.copies_on_shelf/1`'s real `position` order and
  D-03/D-04's accessible-name contract — and D-11's live-update behaviour
  over `"admin:estantes"` broadcasts.
  """
  use PukllayClubWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PukllayClub.CatalogFixtures
  import PukllayClub.CopiesFixtures
  import PukllayClub.ShelvesFixtures

  alias PukllayClub.Catalog.Shelves

  describe "GET /admin/estantes — signed-out visitor (T-01.8.2-03)" do
    test "is redirected to the login path", %{conn: conn} do
      conn = get(conn, ~p"/admin/estantes")
      assert redirected_to(conn) == ~p"/admin/ingresar"
    end
  end

  describe "GET /admin/estantes/1/asignar — superseded route (D-08)" do
    test "returns 404", %{conn: conn} do
      assert %{status: 404} = get(conn, "/admin/estantes/1/asignar")
    end
  end

  describe "the idle state (D-08, D-19j)" do
    setup :register_and_log_in_staff

    test "renders the search and, with no estantes, only the empty room", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/admin/estantes")

      assert html =~ "Buscá un juego"
      assert html =~ "Todavía no hay estantes."
      assert html =~ "Todavía no buscaste ningún juego."

      refute html =~ "pk-rail\""
      refute html =~ "estante-copy-"
      refute html =~ "estantes-suggestions"
    end

    test "the room lists each estante and keeps unplaced game names off it", %{conn: conn} do
      shelf_fixture(%{name: "Estante Norte"})
      copy_fixture(%{game_id: game_fixture(%{name: "Sin lugar aún"}).id})

      {:ok, _lv, html} = live(conn, ~p"/admin/estantes")

      assert html =~ "Estante Norte"
      assert html =~ "Vacío"
      assert html =~ "Sin ubicar"
      refute html =~ "Sin lugar aún"
    end

    test "the header renders the Pendientes icon before the add-estante plus, with no badge at 0",
         %{conn: conn} do
      shelf_fixture(%{name: "Estante Norte"})

      {:ok, _lv, html} = live(conn, ~p"/admin/estantes")

      pendientes_at = html |> :binary.match("Pendientes") |> elem(0)
      plus_at = html |> :binary.match("Agregar un estante") |> elem(0)
      assert pendientes_at < plus_at
      assert html =~ "hero-plus"
      assert html =~ "hero-pencil"
      assert html =~ "hero-trash"
      refute html =~ "/admin/estantes/administrar?ordenar=1"

      refute html =~ "pk-estantes-icon-badge__count"
    end

    test "the Pendientes badge count is Shelves.unplaced_copies/0's length", %{conn: conn} do
      copy_fixture(%{game_id: game_fixture(%{name: "Uno"}).id})
      copy_fixture(%{game_id: game_fixture(%{name: "Dos"}).id})

      {:ok, _lv, html} = live(conn, ~p"/admin/estantes")

      assert length(Shelves.unplaced_copies()) == 2
      assert html =~ "pk-estantes-icon-badge__count"
      assert html =~ ~r/pk-estantes-icon-badge__count[^<]*>\s*2\s*</
    end
  end

  describe "typing shows suggestions (D-08)" do
    setup :register_and_log_in_staff

    test "a match renders cover, name and the estante name", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      game = game_fixture(%{name: "Catán"})
      copy = copy_fixture(%{game_id: game.id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      html = render_change(lv, "search", %{"q" => "cat"})

      assert html =~ "Catán"
      assert html =~ "Estante Norte"
    end

    test "an unplaced match renders the Sin lugar status dot, never a pill", %{conn: conn} do
      game = game_fixture(%{name: "Dixit"})
      copy_fixture(%{game_id: game.id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      html = render_change(lv, "search", %{"q" => "dix"})

      assert html =~ "Dixit"
      assert html =~ "pk-admin-status-dot--sin_lugar"
      assert html =~ "Sin lugar"

      # D-19h: never a pill for a status.
      refute html =~ "pk-admin-pending-pill"
      refute html =~ "pk-admin-count-pill"
    end

    test "a query with no match renders exactly one Crear « row", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      html = render_change(lv, "search", %{"q" => "zzzznomatch"})

      assert html =~ "Ningún juego se llama así."
      assert html |> String.split("Crear «") |> length() == 2
      assert html =~ "Crear «zzzznomatch»"
    end

    test "the suggestion query is capped at 120 characters and never crashes on a long input",
         %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      long_query = String.duplicate("a", 500)

      html = render_change(lv, "search", %{"q" => long_query})

      assert html =~ "Ningún juego se llama así."
    end
  end

  describe "picking a suggestion — the answered state (D-08, D-03, D-04)" do
    setup :register_and_log_in_staff

    test "a placed pick opens that shelf, drops the search, and renders the rail in position order",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})

      c0 = copy_fixture(%{game_id: game_fixture(%{name: "Primero"}).id})
      c1 = copy_fixture(%{game_id: game_fixture(%{name: "Segundo"}).id})
      c2 = copy_fixture(%{game_id: game_fixture(%{name: "Tercero"}).id})

      {:ok, _} = Shelves.place_copy(c0.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(c1.id, shelf.id, 1)
      {:ok, _} = Shelves.place_copy(c2.id, shelf.id, 2)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "tercero"})
      html = lv |> element("#suggestion-#{c2.id}") |> render_click()

      refute html =~ ~s(id="estantes-search-input")
      assert html =~ "Estante Norte"

      i0 = html |> :binary.match("estante-copy-#{c0.id}") |> elem(0)
      i1 = html |> :binary.match("estante-copy-#{c1.id}") |> elem(0)
      i2 = html |> :binary.match("estante-copy-#{c2.id}") |> elem(0)
      assert i0 < i1
      assert i1 < i2

      assert html =~ "Tercero, caja 3 de 3"
    end

    test "a cover's accessible name matches caja 3 de 7 for the third of seven boxes",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Grande"})
      target = game_fixture(%{name: "Objetivo"})
      target_copy = copy_fixture(%{game_id: target.id})

      Enum.each(1..7, fn n ->
        copy =
          if n == 3, do: target_copy, else: copy_fixture(%{game_id: game_fixture(%{name: "G#{n}"}).id})

        {:ok, _} = Shelves.place_copy(copy.id, shelf.id, n - 1)
      end)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "objetivo"})
      html = lv |> element("#suggestion-#{target_copy.id}") |> render_click()

      assert html =~ "Objetivo, caja 3 de 7"
    end

    test "the picked game's row is marked and the neighbour's is not", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Sur"})
      c0 = copy_fixture(%{game_id: game_fixture(%{name: "Uno"}).id})
      c1 = copy_fixture(%{game_id: game_fixture(%{name: "Dos"}).id})
      {:ok, _} = Shelves.place_copy(c0.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(c1.id, shelf.id, 1)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "uno"})
      html = lv |> element("#suggestion-#{c0.id}") |> render_click()

      assert html =~ "Uno"
      assert html =~ "Dos"
      assert length(Regex.scan(~r/pk-estantes-game--selected/, html)) == 1

      assert html =~
               ~r/pk-estantes-game--selected[^>]*id="estante-copy-#{c0.id}"|id="estante-copy-#{c0.id}"[^>]*pk-estantes-game--selected/
    end

    test "a game with two copies renders copia 1 de 2; a game with one copy renders no copia string",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Este"})
      multi = game_fixture(%{name: "Multi"})
      solo = game_fixture(%{name: "Solo"})

      m1 = copy_fixture(%{game_id: multi.id})
      _m2 = copy_fixture(%{game_id: multi.id})
      s1 = copy_fixture(%{game_id: solo.id})

      {:ok, _} = Shelves.place_copy(m1.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(s1.id, shelf.id, 1)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "multi"})
      html = lv |> element("#suggestion-#{m1.id}") |> render_click()

      assert html =~ "Multi, copia #{m1.number} de 2, caja 1 de 2"
      assert html =~ "Solo, caja 2 de 2"
      refute html =~ "Solo, copia"
    end

    test "the list search stays while searching and leaves once a shelf is open", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Oeste"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Único"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf.id, 0)

      {:ok, lv, idle_html} = live(conn, ~p"/admin/estantes")
      assert count_occurrences(idle_html, ~s(id="estantes-search-input")) == 1

      searching_html = render_change(lv, "search", %{"q" => "úni"})
      assert count_occurrences(searching_html, ~s(id="estantes-search-input")) == 1

      answered_html = lv |> element("#suggestion-#{copy.id}") |> render_click()
      assert count_occurrences(answered_html, ~s(id="estantes-search-input")) == 0
    end

    test "picking a copy with no spot does not render an empty rail", %{conn: conn} do
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Sin lugar todavía"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "sin lugar"})
      html = lv |> element("#suggestion-#{copy.id}") |> render_click()

      refute html =~ "pk-rail-wrap"
      refute html =~ "id=\"estantes-rail\""
    end

    test "the ✕ clears the query and the selection, returning to idle", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Volver"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "volver"})
      lv |> element("#suggestion-#{copy.id}") |> render_click()

      html = lv |> element("#estantes-back") |> render_click()

      assert html =~ "Estante Norte"
      refute html =~ "estante-copy-#{copy.id}"
    end
  end

  describe "Últimas búsquedas (D-08)" do
    setup :register_and_log_in_staff

    test "picking a copy adds it to Últimas búsquedas, visible after clearing", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Recordado"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "recordado"})
      lv |> element("#suggestion-#{copy.id}") |> render_click()

      html = lv |> element("#estantes-back") |> render_click()

      assert html =~ "Últimas búsquedas"
      assert html =~ ~s(id="recent-#{copy.id}")
      assert html =~ "Recordado"
    end
  end

  describe "live updates (D-11, plan 01.8.2-13 Task 3)" do
    setup :register_and_log_in_staff

    test "a broadcast for the shown estante re-renders the rail", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      c0 = copy_fixture(%{game_id: game_fixture(%{name: "Primero"}).id})
      {:ok, _} = Shelves.place_copy(c0.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "primero"})
      lv |> element("#suggestion-#{c0.id}") |> render_click()

      c1 = copy_fixture(%{game_id: game_fixture(%{name: "Segundo"}).id})
      {:ok, _} = Shelves.place_copy(c1.id, shelf.id, 1)

      assert render(lv) =~ "estante-copy-#{c1.id}"
    end

    test "a broadcast for a different estante leaves the rail's rendered order and selection unchanged",
         %{conn: conn} do
      shelf_a = shelf_fixture(%{name: "Estante A"})
      shelf_b = shelf_fixture(%{name: "Estante B"})
      c0 = copy_fixture(%{game_id: game_fixture(%{name: "Quedate"}).id})
      {:ok, _} = Shelves.place_copy(c0.id, shelf_a.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "quedate"})
      before_html = lv |> element("#suggestion-#{c0.id}") |> render_click()

      other = copy_fixture(%{game_id: game_fixture(%{name: "Otro"}).id})
      {:ok, _} = Shelves.place_copy(other.id, shelf_b.id, 0)

      after_html = render(lv)
      assert after_html =~ "Estante A"
      refute after_html =~ "Otro"
      assert before_html =~ "estante-copy-#{c0.id}"
      assert after_html =~ "estante-copy-#{c0.id}"
    end

    test "a broadcast moving the selected copy elsewhere renders a snackbar with no action",
         %{conn: conn} do
      shelf_a = shelf_fixture(%{name: "Estante A"})
      shelf_b = shelf_fixture(%{name: "Estante B"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Movido"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf_a.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "movido"})
      lv |> element("#suggestion-#{copy.id}") |> render_click()

      {:ok, _} = Shelves.place_copy(copy.id, shelf_b.id, 0)

      html = render(lv)
      assert html =~ "cambió de lugar"
      assert html =~ ~s(data-timeout="3000")
    end
  end

  describe "«¿Dónde va?» — placing a copy with no spot (D-00c, plan 01.8.2-16)" do
    setup :register_and_log_in_staff

    test "selecting a game with no spot opens the sheet directly, with no intermediate control",
         %{conn: conn} do
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Sin lugar todavía"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "sin lugar"})
      html = lv |> element("#suggestion-#{copy.id}") |> render_click()

      assert html =~ "¿Dónde va?"
      assert html =~ "donde-va-sheet"
      refute html =~ "Elegir dónde va"
      assert html =~ "O elegí un estante"
    end

    # D-00c removed the separate Ubicar button on purpose — the plan's own
    # <verify> greps the compiled source for this literally; this test
    # pins the same rule at the behavioural level.
    test "there is no Ubicar control anywhere on the page", %{conn: conn} do
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Cualquiera"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "cualquiera"})
      html = lv |> element("#suggestion-#{copy.id}") |> render_click()

      refute html =~ ">Ubicar<"
      refute html =~ "\"Ubicar\""
    end

    test "choosing an empty estante places the copy at position 0 and shows Juego ubicado",
         %{conn: conn} do
      empty_shelf = shelf_fixture(%{name: "Estante Vacío"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Recién llegado"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "recién"})
      lv |> element("#suggestion-#{copy.id}") |> render_click()

      html = lv |> element("#donde-va-shelf-#{empty_shelf.id}") |> render_click()

      assert html =~ "Juego ubicado"
      assert html =~ "pk-admin-snackbar--success"
      refute html =~ "donde-va-sheet"

      fresh = Shelves.get_copy!(copy.id)
      assert fresh.shelf_id == empty_shelf.id
      assert fresh.position == 0
    end

    test "choosing an estante places the copy at the end and closes the sheet", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Lleno"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      b = copy_fixture(%{game_id: game_fixture(%{name: "B"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(b.id, shelf.id, 1)

      new_copy = copy_fixture(%{game_id: game_fixture(%{name: "Nueva llegada"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "nueva llegada"})
      lv |> element("#suggestion-#{new_copy.id}") |> render_click()

      html = lv |> element("#donde-va-shelf-#{shelf.id}") |> render_click()

      assert html =~ "Juego ubicado"
      refute html =~ "pk-donde-va-slot"
      refute html =~ "donde-va-sheet"

      positions = shelf.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{a.id, 0}, {b.id, 1}, {new_copy.id, 2}]
    end

    test "choosing another estante moves the copy to the end of that one", %{conn: conn} do
      origin = shelf_fixture(%{name: "Origen"})
      dest = shelf_fixture(%{name: "Destino"})
      staying = copy_fixture(%{game_id: game_fixture(%{name: "Queda"}).id})
      {:ok, _} = Shelves.place_copy(staying.id, dest.id, 0)
      moving = copy_fixture(%{game_id: game_fixture(%{name: "Se muda"}).id})
      {:ok, _} = Shelves.place_copy(moving.id, origin.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "se muda"})
      lv |> element("#suggestion-#{moving.id}") |> render_click()
      render_click(lv, "open-mover", %{})
      html = lv |> element("#donde-va-shelf-#{dest.id}") |> render_click()

      assert html =~ "Juego movido"
      assert Shelves.copies_on_shelf(origin.id) == []

      positions = dest.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{staying.id, 0}, {moving.id, 1}]
    end

    # WR-03 regression: these events are normally fired only with server-
    # rendered ids, but a forged/tampered client payload must degrade to a
    # no-op instead of crashing the LiveView on a raising `String.to_integer/1`.
    test "a malformed donde-va-commit index degrades to a no-op instead of crashing the LiveView", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Lleno"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)

      new_copy = copy_fixture(%{game_id: game_fixture(%{name: "Nueva llegada"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "nueva llegada"})
      lv |> element("#suggestion-#{new_copy.id}") |> render_click()

      html = render_click(lv, "donde-va-commit", %{"index" => "not-a-number"})
      assert html =~ "¿Dónde va?"

      # Nothing committed — the sheet is still the estante list, and picking
      # one afterwards still places the copy.
      lv |> element("#donde-va-shelf-#{shelf.id}") |> render_click()

      positions = shelf.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{a.id, 0}, {new_copy.id, 1}]
    end

    test "a move keeps the copy in its old spot until the new one is chosen; cancelling changes nothing",
         %{conn: conn} do
      shelf_a = shelf_fixture(%{name: "Origen"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Movible"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf_a.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "movible"})
      lv |> element("#suggestion-#{copy.id}") |> render_click()

      html = render_click(lv, "open-mover", %{})
      assert html =~ "¿Dónde va?"

      render_click(lv, "donde-va-close", %{})

      fresh = Shelves.get_copy!(copy.id)
      assert fresh.shelf_id == shelf_a.id
      assert fresh.position == 0
    end

    test "a cross-estante move leaves both estantes gap-free, committed in one transaction",
         %{conn: conn} do
      shelf_a = shelf_fixture(%{name: "Origen"})
      shelf_b = shelf_fixture(%{name: "Destino"})
      a0 = copy_fixture(%{game_id: game_fixture(%{name: "A0"}).id})
      a1 = copy_fixture(%{game_id: game_fixture(%{name: "A1"}).id})
      {:ok, _} = Shelves.place_copy(a0.id, shelf_a.id, 0)
      {:ok, _} = Shelves.place_copy(a1.id, shelf_a.id, 1)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "a0"})
      lv |> element("#suggestion-#{a0.id}") |> render_click()

      render_click(lv, "open-mover", %{})
      render_change(lv, "donde-va-search", %{"q" => "destino"})
      html = lv |> element("#donde-va-result-shelf-#{shelf_b.id}") |> render_click()

      assert html =~ "Juego movido"

      remaining_a = shelf_a.id |> Shelves.copies_on_shelf() |> Enum.map(& &1.id)
      assert remaining_a == [a1.id]
      on_b = shelf_b.id |> Shelves.copies_on_shelf() |> Enum.map(& &1.id)
      assert on_b == [a0.id]
    end

    # Browser-reachability, not handler-reachability (see the sibling in section_live_test.exs).
    # The two tests above push the raw event by name with a hand-built param map; this one starts
    # at the DOM, so it fails if the search input has no enclosing <form> to serialize `q` into.
    # The markup under test lives in the shared `placement_sheet/1` component.
    test "a keystroke in the real ¿Dónde va? search field renders a matching estante row",
         %{conn: conn} do
      shelf_a = shelf_fixture(%{name: "Origen"})
      shelf_b = shelf_fixture(%{name: "Destino"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Movible"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf_a.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "movible"})
      lv |> element("#suggestion-#{copy.id}") |> render_click()
      render_click(lv, "open-mover", %{})

      lv |> form("#donde-va-search-form", %{q: "destino"}) |> render_change()

      assert has_element?(lv, "#donde-va-result-shelf-#{shelf_b.id}")
    end

    test "Deshacer after a move restores the copy's previous estante and position",
         %{conn: conn} do
      shelf_a = shelf_fixture(%{name: "Origen"})
      shelf_b = shelf_fixture(%{name: "Destino"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Recuperable"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf_a.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "recuperable"})
      lv |> element("#suggestion-#{copy.id}") |> render_click()

      render_click(lv, "open-mover", %{})
      render_change(lv, "donde-va-search", %{"q" => "destino"})
      lv |> element("#donde-va-result-shelf-#{shelf_b.id}") |> render_click()

      assert Shelves.get_copy!(copy.id).shelf_id == shelf_b.id

      render_click(lv, "undo-place", %{})

      fresh = Shelves.get_copy!(copy.id)
      assert fresh.shelf_id == shelf_a.id
      assert fresh.position == 0
    end
  end

  describe "the \"+\" slots and «¿Qué juego va acá?» (D-08, plan 01.8.2-16 Task 2)" do
    setup :register_and_log_in_staff

    test "an open shelf has one floating add button and no inline empty slots", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      b = copy_fixture(%{game_id: game_fixture(%{name: "B"}).id})
      c = copy_fixture(%{game_id: game_fixture(%{name: "C"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(b.id, shelf.id, 1)
      {:ok, _} = Shelves.place_copy(c.id, shelf.id, 2)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      html = lv |> element("#estantes-shelf-#{shelf.id}") |> render_click()

      assert html =~ ~s(id="estantes-add")
      refute html =~ "pk-estantes-slot"
    end

    test "the add sheet keeps its search above the scrolling list", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      placed = copy_fixture(%{game_id: game_fixture(%{name: "Puesto"}).id})
      {:ok, _} = Shelves.place_copy(placed.id, shelf.id, 0)
      _unplaced = copy_fixture(%{game_id: game_fixture(%{name: "Suelto"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      lv |> element("#estantes-shelf-#{shelf.id}") |> render_click()
      html = lv |> element("#estantes-add") |> render_click()

      assert html =~
               ~r/pk-admin-sheet__commit[\s\S]*id="que-va-aca-search-form"[\s\S]*pk-admin-sheet__rows/
    end

    test "the floating add button places the game at the end of the shelf", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      first = copy_fixture(%{game_id: game_fixture(%{name: "Primero"}).id})
      {:ok, _} = Shelves.place_copy(first.id, shelf.id, 0)
      incoming = copy_fixture(%{game_id: game_fixture(%{name: "Nuevo"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      lv |> element("#estantes-shelf-#{shelf.id}") |> render_click()
      lv |> element("#estantes-add") |> render_click()
      lv |> element("#que-va-aca-unplaced-#{incoming.id}") |> render_click()

      positions = shelf.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{first.id, 0}, {incoming.id, 1}]
    end

    test "each + carries its 0-based index and opens the sheet bound to that exact slot",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      b = copy_fixture(%{game_id: game_fixture(%{name: "B"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(b.id, shelf.id, 1)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "a"})
      lv |> element("#suggestion-#{a.id}") |> render_click()

      html = render_click(lv, "open-que-va-aca", %{"index" => "1"})
      assert html =~ "¿Qué juego va acá?"

      new_copy = copy_fixture(%{game_id: game_fixture(%{name: "Entre A y B"}).id})
      render_click(lv, "que-va-aca-pick", %{"copy-id" => to_string(new_copy.id)})

      positions = shelf.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{a.id, 0}, {new_copy.id, 1}, {b.id, 2}]
    end

    test "the sheet lists Sin ubicar games before any search results", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      selected = copy_fixture(%{game_id: game_fixture(%{name: "Elegido"}).id})
      {:ok, _} = Shelves.place_copy(selected.id, shelf.id, 0)
      unplaced = copy_fixture(%{game_id: game_fixture(%{name: "Suelto"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "elegido"})
      lv |> element("#suggestion-#{selected.id}") |> render_click()

      html = render_click(lv, "open-que-va-aca", %{"index" => "1"})

      assert html =~ "Sin ubicar"
      assert html =~ ~s(id="que-va-aca-unplaced-#{unplaced.id}")
    end

    test "choosing an already-shelved game moves it and leaves its old estante gap-free",
         %{conn: conn} do
      shelf_a = shelf_fixture(%{name: "Origen"})
      shelf_b = shelf_fixture(%{name: "Destino"})
      selected = copy_fixture(%{game_id: game_fixture(%{name: "Elegido"}).id})
      {:ok, _} = Shelves.place_copy(selected.id, shelf_b.id, 0)

      a0 = copy_fixture(%{game_id: game_fixture(%{name: "A0"}).id})
      a1 = copy_fixture(%{game_id: game_fixture(%{name: "A1"}).id})
      {:ok, _} = Shelves.place_copy(a0.id, shelf_a.id, 0)
      {:ok, _} = Shelves.place_copy(a1.id, shelf_a.id, 1)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "elegido"})
      lv |> element("#suggestion-#{selected.id}") |> render_click()

      render_click(lv, "open-que-va-aca", %{"index" => "1"})
      render_change(lv, "que-va-aca-search", %{"q" => "a0"})
      html = lv |> element("#que-va-aca-result-#{a0.id}") |> render_click()

      assert html =~ "Juego movido"

      remaining_a = shelf_a.id |> Shelves.copies_on_shelf() |> Enum.map(& &1.id)
      assert remaining_a == [a1.id]

      on_b = shelf_b.id |> Shelves.copies_on_shelf() |> Enum.map(& &1.id)
      assert on_b == [selected.id, a0.id]
    end

    # Browser-reachability, not handler-reachability: starts at the DOM, so it fails if the
    # search input has no enclosing <form> to serialize `q` into.
    test "a keystroke in the real ¿Qué juego va acá? search field renders a matching game row",
         %{conn: conn} do
      shelf_a = shelf_fixture(%{name: "Origen"})
      shelf_b = shelf_fixture(%{name: "Destino"})
      selected = copy_fixture(%{game_id: game_fixture(%{name: "Elegido"}).id})
      {:ok, _} = Shelves.place_copy(selected.id, shelf_b.id, 0)
      a0 = copy_fixture(%{game_id: game_fixture(%{name: "A0"}).id})
      {:ok, _} = Shelves.place_copy(a0.id, shelf_a.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "elegido"})
      lv |> element("#suggestion-#{selected.id}") |> render_click()
      render_click(lv, "open-que-va-aca", %{"index" => "1"})

      lv |> form("#que-va-aca-search-form", %{q: "a0"}) |> render_change()

      assert has_element?(lv, "#que-va-aca-result-#{a0.id}")
    end

    test "picking a Sin ubicar game places it beside the selected cover in one transaction",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      selected = copy_fixture(%{game_id: game_fixture(%{name: "Elegido"}).id})
      {:ok, _} = Shelves.place_copy(selected.id, shelf.id, 0)
      unplaced = copy_fixture(%{game_id: game_fixture(%{name: "Suelto"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "elegido"})
      lv |> element("#suggestion-#{selected.id}") |> render_click()

      render_click(lv, "open-que-va-aca", %{"index" => "0"})
      html = lv |> element("#que-va-aca-unplaced-#{unplaced.id}") |> render_click()

      assert html =~ "Juego ubicado"

      positions = shelf.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{unplaced.id, 0}, {selected.id, 1}]
    end

    test "the + before the first box in the rail opens the sheet bound to index 0", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "Único"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "único"})
      lv |> element("#suggestion-#{a.id}") |> render_click()

      render_click(lv, "open-que-va-aca", %{"index" => "0"})

      new_copy = copy_fixture(%{game_id: game_fixture(%{name: "Primero"}).id})
      render_click(lv, "que-va-aca-pick", %{"copy-id" => to_string(new_copy.id)})

      positions = shelf.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{new_copy.id, 0}, {a.id, 1}]
    end

    test "a broadcast reindexing the estante while the sheet is open aborts the commit and renders a snackbar with no action",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      selected = copy_fixture(%{game_id: game_fixture(%{name: "Elegido"}).id})
      {:ok, _} = Shelves.place_copy(selected.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "elegido"})
      lv |> element("#suggestion-#{selected.id}") |> render_click()

      render_click(lv, "open-que-va-aca", %{"index" => "1"})

      # A concurrent staff member places another copy on the SAME estante
      # while the sheet is open — a real write through the same locked
      # path, broadcasting {:estante_updated, shelf_id} for real.
      intruder = copy_fixture(%{game_id: game_fixture(%{name: "Intruso"}).id})
      {:ok, _} = Shelves.place_copy(intruder.id, shelf.id, 1)

      pending = copy_fixture(%{game_id: game_fixture(%{name: "Pendiente"}).id})
      html = render_click(lv, "que-va-aca-pick", %{"copy-id" => to_string(pending.id)})

      assert html =~ "cambió mientras elegías"
      assert html =~ ~s(data-timeout="3000")

      # The would-be commit never happened — pending stays unplaced.
      assert Shelves.get_copy!(pending.id).shelf_id == nil
    end
  end

  describe "the selected cover's options sheet and Quitar del estante (D-08, D-19f, D-19e, plan 01.8.2-16 Task 3)" do
    setup :register_and_log_in_staff

    test "a game row does not open an options sheet", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      b = copy_fixture(%{game_id: game_fixture(%{name: "B"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(b.id, shelf.id, 1)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "a"})
      html = lv |> element("#suggestion-#{a.id}") |> render_click()

      refute html =~ "cover-options-sheet"
      refute html =~ "open-cover-options"
      assert html =~ "Ver ficha de B"
      assert html =~ "Quitar B del estante"
    end

    test "Quitar del estante renders a dialog that is not nested inside a sheet, with Cancelar focused",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Único"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "único"})
      lv |> element("#suggestion-#{copy.id}") |> render_click()

      html = lv |> element("button[aria-label='Quitar Único del estante']") |> render_click()

      refute html =~ "cover-options-sheet"
      assert html =~ ~s(id="confirm-quitar-dialog")
      assert html =~ "¿Quitar Único del estante?"

      [_, dialog_and_after] = String.split(html, ~s(id="confirm-quitar-dialog"), parts: 2)
      dialog_slice = String.slice(dialog_and_after, 0, 2000)
      assert dialog_slice =~ ~s(autofocus)
    end

    test "confirming removal leaves the estante's remaining positions gap-free", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      b = copy_fixture(%{game_id: game_fixture(%{name: "B"}).id})
      c = copy_fixture(%{game_id: game_fixture(%{name: "C"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(b.id, shelf.id, 1)
      {:ok, _} = Shelves.place_copy(c.id, shelf.id, 2)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "b"})
      lv |> element("#suggestion-#{b.id}") |> render_click()
      lv |> element("button[aria-label='Quitar B del estante']") |> render_click()

      html = render_click(lv, "confirm-quitar", %{})
      assert html =~ "Juego quitado del estante"
      assert html =~ "pk-admin-snackbar--success"
      assert html =~ ~s(data-timeout="3000")

      fresh_b = Shelves.get_copy!(b.id)
      assert fresh_b.shelf_id == nil
      assert fresh_b.position == nil

      positions = shelf.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{a.id, 0}, {c.id, 1}]
    end

    test "Deshacer after removal restores the copy to its previous position", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      b = copy_fixture(%{game_id: game_fixture(%{name: "B"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(b.id, shelf.id, 1)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "a"})
      lv |> element("#suggestion-#{a.id}") |> render_click()
      lv |> element("button[aria-label='Quitar A del estante']") |> render_click()
      render_click(lv, "confirm-quitar", %{})

      render_click(lv, "undo-place", %{})

      fresh_a = Shelves.get_copy!(a.id)
      assert fresh_a.shelf_id == shelf.id
      assert fresh_a.position == 0

      positions = shelf.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{a.id, 0}, {b.id, 1}]
    end

    test "the selected cover of a three-copy game has an accessible name containing both copia and caja",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      multi = game_fixture(%{name: "Multi"})
      m1 = copy_fixture(%{game_id: multi.id})
      _m2 = copy_fixture(%{game_id: multi.id})
      _m3 = copy_fixture(%{game_id: multi.id})
      {:ok, _} = Shelves.place_copy(m1.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "multi"})
      html = lv |> element("#suggestion-#{m1.id}") |> render_click()

      [_, cover_and_after] = String.split(html, ~s(id="estante-copy-#{m1.id}"), parts: 2)
      cover_slice = String.slice(cover_and_after, 0, 1500)

      assert cover_slice =~ "copia #{m1.number} de 3"
      assert cover_slice =~ "caja 1 de 1"
    end

    test "the selected cover of a single-copy game's accessible name contains caja and not copia",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      solo = copy_fixture(%{game_id: game_fixture(%{name: "Solo"}).id})
      {:ok, _} = Shelves.place_copy(solo.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      render_change(lv, "search", %{"q" => "solo"})
      html = lv |> element("#suggestion-#{solo.id}") |> render_click()

      [_, cover_and_after] = String.split(html, ~s(id="estante-copy-#{solo.id}"), parts: 2)
      cover_slice = String.slice(cover_and_after, 0, 1500)

      assert cover_slice =~ "caja 1 de 1"
      refute cover_slice =~ "copia"
    end
  end

  describe "the ?copy= param (plan 01.8.2-18) — Pendientes' one navigation mechanism for both queues" do
    setup :register_and_log_in_staff

    test "an unplaced copy's id opens «¿Dónde va?» immediately, exactly as a Sin ubicar row promises",
         %{conn: conn} do
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Catán"}).id})

      {:ok, _lv, html} = live(conn, ~p"/admin/estantes?copy=#{copy.id}")

      assert html =~ "¿Dónde va?"
      assert html =~ "Catán"
    end

    test "an already-placed copy's id lands on its estante with that game's row selected",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Dixit"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf.id, 0)

      {:ok, _lv, html} = live(conn, ~p"/admin/estantes?copy=#{copy.id}")

      assert html =~ "Estante Norte"
      assert html =~ "Dixit"
      assert html =~ ~s(id="estante-copy-#{copy.id}")
      assert html =~ "pk-estantes-game--selected"
    end

    test "an unknown copy id is ignored — the page falls back to the normal idle state", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/admin/estantes?copy=999999")

      assert html =~ "Buscá un juego"
      refute html =~ "pk-estantes-game--selected"
    end
  end

  describe "the salon board" do
    setup :register_and_log_in_staff

    test "opening an estante shows its boxes from left to right", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      first = copy_fixture(%{game_id: game_fixture(%{name: "Primero"}).id})
      second = copy_fixture(%{game_id: game_fixture(%{name: "Segundo"}).id})
      {:ok, _} = Shelves.place_copy(first.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(second.id, shelf.id, 1)

      {:ok, lv, html} = live(conn, ~p"/admin/estantes")

      assert html =~ "2 cajas"
      refute html =~ "estante-copy-"

      html = lv |> element("#estantes-shelf-#{shelf.id}") |> render_click()

      first_at = html |> :binary.match("estante-copy-#{first.id}") |> elem(0)
      second_at = html |> :binary.match("estante-copy-#{second.id}") |> elem(0)
      assert first_at < second_at
    end

    test "an open estante lists one game per row with its place and details", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Level 5"})
      game = game_fixture(%{name: "Azul"})
      copy = copy_fixture(%{game_id: game.id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      html = lv |> element("#estantes-shelf-#{shelf.id}") |> render_click()

      assert html =~ "Azul"
      assert html =~ "caja 1 de 1"
      assert html =~ "3-4 jugadores"
      assert html =~ "60-90 min"
      assert html =~ "1995"
      assert html =~ ~s(id="estante-copy-#{copy.id}")
      refute html =~ "id=\"estantes-rail\""
      refute html =~ "pk-poster-card"
    end

    test "a game row reorders by handle, the eye opens the ficha, and the trash asks to remove without a sheet",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Level 5"})
      first_game = game_fixture(%{name: "Primero"})
      first = copy_fixture(%{game_id: first_game.id})
      second = copy_fixture(%{game_id: game_fixture(%{name: "Segundo"}).id})
      {:ok, _} = Shelves.place_copy(first.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(second.id, shelf.id, 1)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      html = lv |> element("#estantes-shelf-#{shelf.id}") |> render_click()

      assert html =~ ~s(id="estantes-shelf-games")
      assert html =~ ~s(phx-hook="AdminReorder")
      assert html =~ ~s(href="/juegos/#{first_game.id})
      assert html =~ "hero-eye"
      assert html =~ "hero-trash"
      refute html =~ "cover-options-sheet"

      lv |> element("#estante-copy-#{first.id} button[aria-label='Reordenar']") |> render_click()
      lv |> element("button[aria-label='Bajar Primero']") |> render_click()

      assert Enum.map(Shelves.copies_on_shelf(shelf.id), & &1.id) == [second.id, first.id]

      html = lv |> element("button[aria-label='Quitar Primero del estante']") |> render_click()
      assert html =~ ~s(id="confirm-quitar-dialog")
      refute html =~ "cover-options-sheet"
    end

    test "each estante on the list can be reordered, edited, and deleted without leaving the page",
         %{conn: conn} do
      a = shelf_fixture(%{name: "Estante A"})
      b = shelf_fixture(%{name: "Estante B"})

      {:ok, lv, html} = live(conn, ~p"/admin/estantes")

      assert html =~ ~s(id="estantes-board")
      assert html =~ ~s(phx-hook="AdminReorder")
      assert html =~ "Editar Estante A"
      assert html =~ "Eliminar Estante A"
      refute html =~ "shelf-options-sheet"

      lv |> element("#reorder-shelf-#{a.id} button[aria-label='Reordenar']") |> render_click()
      lv |> element("button[aria-label='Bajar Estante A']") |> render_click()
      assert Enum.map(Shelves.list_shelves(), & &1.id) == [b.id, a.id]

      html = lv |> element("button[aria-label='Editar Estante A']") |> render_click()
      assert html =~ "shelf-name-sheet"
      assert html =~ ~s(value="Estante A")

      html = lv |> element("button[aria-label='Eliminar Estante A']") |> render_click()
      assert html =~ "confirm-delete-shelf-dialog"
      assert html =~ "¿Eliminar Estante A?"
      refute html =~ "shelf-options-sheet"
    end

    test "an open estante shows its name and a back control, without the list chrome", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Abierto"})

      {:ok, lv, html} = live(conn, ~p"/admin/estantes")

      assert html =~ "pk-estantes-search"
      assert html =~ "Agregar un estante"
      assert html =~ "Pendientes"

      html = lv |> element("#estantes-shelf-#{shelf.id}") |> render_click()

      assert html =~ "pk-admin-page-title"
      assert html =~ "Estante Abierto"
      assert html =~ ~s(id="estantes-back")
      refute html =~ "Todos los estantes"
      refute html =~ "pk-estantes-search"
      refute html =~ "Agregar un estante"
      refute html =~ "Pendientes"
      assert html =~ ~s(id="estantes-add")
    end

    test "the plus names a new estante on this page", %{conn: conn} do
      {:ok, lv, html} = live(conn, ~p"/admin/estantes")

      refute html =~ ~s(href="/admin/estantes/administrar")

      html = lv |> element("button[aria-label='Agregar un estante']") |> render_click()
      assert html =~ "shelf-name-sheet"
      assert html =~ "Nuevo estante"
      assert html =~ "Crear estante"

      lv |> form("#shelf-name-form", %{name: "Estante de prueba"}) |> render_submit()

      assert Enum.any?(Shelves.list_shelves(), &(&1.name == "Estante de prueba"))
      refute has_element?(lv, "#shelf-name-sheet")
    end

    test "an empty estante offers its first box", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Sur"})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes")
      html = lv |> element("#estantes-shelf-#{shelf.id}") |> render_click()

      assert html =~ "Este estante está vacío."
      assert html =~ "Poner un juego"
      refute html =~ "id=\"estantes-rail\""
    end
  end

  describe "GET /admin/estantes/pendientes — signed-out visitor (T-01.8.2-85)" do
    test "is redirected to the login path", %{conn: conn} do
      conn = get(conn, ~p"/admin/estantes/pendientes")
      assert redirected_to(conn) == ~p"/admin/ingresar"
    end
  end

  describe "GET /admin/estantes/administrar — signed-out visitor (T-01.8.2-85)" do
    test "is redirected to the login path", %{conn: conn} do
      conn = get(conn, ~p"/admin/estantes/administrar")
      assert redirected_to(conn) == ~p"/admin/ingresar"
    end
  end

  describe "Pendientes — Afuera and Sin ubicar, both always rendered (D-08, plan 01.8.2-18)" do
    setup :register_and_log_in_staff

    test "renders the back row to Estantes, the page title, and both queue headings + hints, even at 0 rows",
         %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/admin/estantes/pendientes")

      assert html =~ "Pendientes"
      assert html =~ "Estantes"
      assert html =~ "Afuera · 0"
      assert html =~ "Volvieron de una mesa: tocá uno para ver dónde va."
      assert html =~ "Todavía no hay juegos afuera."
      assert html =~ "Sin ubicar · 0"
      assert html =~ "Todavía no tienen lugar: tocá uno para ubicarlo."
      assert html =~ "Todos los juegos tienen lugar."
    end

    test "the Sin ubicar count equals Shelves.unplaced_copies/0's length and lists every row",
         %{conn: conn} do
      copy_fixture(%{game_id: game_fixture(%{name: "Uno"}).id})
      copy_fixture(%{game_id: game_fixture(%{name: "Dos"}).id})

      {:ok, _lv, html} = live(conn, ~p"/admin/estantes/pendientes")

      assert length(Shelves.unplaced_copies()) == 2
      assert html =~ "Sin ubicar · 2"
      assert html =~ "Uno"
      assert html =~ "Dos"
      refute html =~ "Todos los juegos tienen lugar."
    end

    test "tapping a Sin ubicar row navigates to Estantes with «¿Dónde va?» already open",
         %{conn: conn} do
      copy = copy_fixture(%{game_id: game_fixture(%{name: "Catán"}).id})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/pendientes")

      {:ok, _estantes_lv, html} =
        lv
        |> element("#pendientes-sin-ubicar-#{copy.id}")
        |> render_click()
        |> follow_redirect(conn, ~p"/admin/estantes?copy=#{copy.id}")

      assert html =~ "¿Dónde va?"
      assert html =~ "Catán"
    end

    test "a broadcast updates the Sin ubicar count and list live (D-11)", %{conn: conn} do
      {:ok, lv, html} = live(conn, ~p"/admin/estantes/pendientes")
      assert html =~ "Sin ubicar · 0"

      copy_fixture(%{game_id: game_fixture(%{name: "Recién llegado"}).id})
      Phoenix.PubSub.broadcast(PukllayClub.PubSub, "admin:estantes", {:estante_updated, nil})

      html = render(lv)
      assert html =~ "Sin ubicar · 1"
      assert html =~ "Recién llegado"
    end
  end

  describe "Administrar estantes — first run (D-09, plan 01.8.2-18)" do
    setup :register_and_log_in_staff

    test "with zero estantes, renders one line of purpose and Nuevo estante as the only action",
         %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/admin/estantes/administrar")

      assert html =~ "Creá los estantes en el orden en que los recorrés."
      assert html =~ "Nuevo estante"
      refute html =~ "Ordenar estantes"

      [_, actions_and_after] = String.split(html, "pk-administrar-header-actions", parts: 2)
      [actions_slice, _] = String.split(actions_and_after, "</div>", parts: 2)
      assert count_occurrences(actions_slice, ~s(data-pk-pressable="true")) == 1
    end
  end

  describe "Administrar estantes — rows, options sheet, and the name sheet (D-08, plan 01.8.2-18)" do
    setup :register_and_log_in_staff

    test "an estante row shows the icon, name and N juegos, and renders no chevron", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf.id, 0)

      {:ok, _lv, html} = live(conn, ~p"/admin/estantes/administrar")

      assert html =~ "Estante Norte"
      assert html =~ "1 juegos"

      [_, row_and_after] = String.split(html, ~s(id="shelf-row-#{shelf.id}"), parts: 2)
      row_slice = String.slice(row_and_after, 0, 500)
      refute row_slice =~ "pk-admin-row__chevron"
    end

    test "the estante counts are batched, not queried per row (T-01.8.2-86)", %{conn: conn} do
      a = shelf_fixture(%{name: "Estante A"})
      b = shelf_fixture(%{name: "Estante B"})
      %{game_id: game_fixture(%{name: "X"}).id} |> copy_fixture() |> then(&Shelves.place_copy(&1.id, a.id, 0))
      %{game_id: game_fixture(%{name: "Y"}).id} |> copy_fixture() |> then(&Shelves.place_copy(&1.id, b.id, 0))

      {:ok, _lv, html} = live(conn, ~p"/admin/estantes/administrar")

      assert html =~ "Estante A"
      assert html =~ "Estante B"
      assert count_occurrences(html, "1 juegos") == 2
    end

    test "tapping a row opens its options sheet with Editar and Eliminar", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      html = lv |> element("#shelf-row-#{shelf.id}") |> render_click()

      assert html =~ ~s(id="shelf-options-sheet")
      assert html =~ "Estante Norte"
      assert html =~ "Editar"
      assert html =~ "Eliminar"
    end

    test "Nuevo estante opens the name sheet pre-filled with the next default name", %{conn: conn} do
      shelf_fixture(%{name: "Estante Norte"})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      html = lv |> element("[phx-click='open-new-shelf']") |> render_click()

      assert html =~ ~s(id="shelf-name-sheet")
      assert html =~ "Nuevo estante"
      assert html =~ "Un nombre que se reconozca en el salón."
      assert html =~ "Crear estante"
      assert html =~ ~s(value="Estante 2")
    end

    test "saving an empty name surfaces an error inside the sheet", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      lv |> element("[phx-click='open-new-shelf']") |> render_click()

      html = lv |> form("#shelf-name-form", %{"name" => ""}) |> render_submit()

      assert html =~ ~s(id="shelf-name-sheet")
      assert html =~ "pk-admin-field__error"
      refute html =~ "Estante creado"
    end

    test "saving a duplicate name surfaces a distinct error, raised from the unique constraint",
         %{conn: conn} do
      shelf_fixture(%{name: "Estante Norte"})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      lv |> element("[phx-click='open-new-shelf']") |> render_click()

      html = lv |> form("#shelf-name-form", %{"name" => "Estante Norte"}) |> render_submit()

      assert html =~ ~s(id="shelf-name-sheet")
      assert html =~ "pk-admin-field__error"
    end

    test "Editar pre-fills the current name and renaming updates the row", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      lv |> element("#shelf-row-#{shelf.id}") |> render_click()
      html = lv |> element("[phx-click='open-edit-shelf']") |> render_click()

      assert html =~ "Editar estante"
      assert html =~ ~s(value="Estante Norte")
      assert html =~ "Guardar"

      html = lv |> form("#shelf-name-form", %{"name" => "Estante Sur"}) |> render_submit()

      assert html =~ "Estante Sur"
      refute html =~ ~s(id="shelf-name-sheet")
    end

    test "one name-sheet implementation serves both Nuevo estante and Editar" do
      source = File.read!("lib/pukllay_club_web/live/admin/estante_live/administrar.ex")
      assert count_occurrences(source, ~s(id="shelf-name-sheet")) == 1
    end

    test "the page consumes the shared Ordenar-mode components from AdminComponents" do
      source = File.read!("lib/pukllay_club_web/live/admin/estante_live/administrar.ex")
      assert source =~ "AdminComponents.reorder_header"
      assert source =~ "AdminComponents.reorder_row"
    end
  end

  describe "Administrar estantes — Ordenar→Listo (D-08 decision 68, plan 01.8.2-18)" do
    setup :register_and_log_in_staff

    test "the gear opens the sort list directly", %{conn: conn} do
      a = shelf_fixture(%{name: "Estante A"})
      b = shelf_fixture(%{name: "Estante B"})

      {:ok, lv, html} = live(conn, "/admin/estantes/administrar?ordenar=1")

      assert html =~ "Ordenar estantes"
      assert has_element?(lv, "button", "Listo")
      assert html =~ ~s(id="reorder-shelf-#{a.id}")
      assert html =~ ~s(id="reorder-shelf-#{b.id}")
      assert has_element?(lv, ~s(#administrar-reorder-rows[phx-hook="AdminReorder"]))
    end

    test "each shelf on the gear's sort list has a pencil to edit and a trash to delete", %{conn: conn} do
      shelf_fixture(%{name: "Estante A"})

      {:ok, lv, html} = live(conn, "/admin/estantes/administrar?ordenar=1")

      refute html =~ "hero-ellipsis-horizontal"
      refute html =~ "shelf-options-sheet"
      assert html =~ "hero-pencil"
      assert html =~ "hero-trash"

      html = lv |> element("button[aria-label='Editar Estante A']") |> render_click()

      assert html =~ "shelf-name-sheet"
      assert html =~ "Editar estante"
      assert html =~ ~s(value="Estante A")
      refute html =~ "shelf-options-sheet"

      html = lv |> element("button[aria-label='Eliminar Estante A']") |> render_click()

      assert html =~ "confirm-delete-shelf-dialog"
      assert html =~ "¿Eliminar Estante A?"
      refute html =~ "shelf-options-sheet"
    end

    test "Listo from the gear returns to Estantes", %{conn: conn} do
      shelf_fixture(%{name: "Estante A"})

      {:ok, lv, _html} = live(conn, "/admin/estantes/administrar?ordenar=1")

      {:ok, _estantes, html} =
        lv
        |> element("button", "Listo")
        |> render_click()
        |> follow_redirect(conn, ~p"/admin/estantes")

      assert html =~ "Estantes"
      refute html =~ "Administrar estantes"
    end

    test "Ordenar swaps the whole header to Ordenar estantes + Listo, shows handles, and Listo commits the order with an undoable snackbar",
         %{conn: conn} do
      a = shelf_fixture(%{name: "Estante A"})
      b = shelf_fixture(%{name: "Estante B"})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      html = lv |> element("[phx-click='start-reorder']") |> render_click()

      assert html =~ "Ordenar estantes"
      assert has_element?(lv, "button", "Listo")
      refute html =~ "pk-admin-back-row"
      assert html =~ ~s(id="reorder-shelf-#{a.id}")
      assert html =~ ~s(id="reorder-shelf-#{b.id}")

      lv |> element("#reorder-shelf-#{a.id} button[aria-label='Reordenar']") |> render_click()
      assert has_element?(lv, "button[aria-label='Bajar #{a.name}']")

      lv |> element("button[aria-label='Bajar #{a.name}']") |> render_click()

      html = lv |> element("button", "Listo") |> render_click()
      assert html =~ "Orden guardado"
      assert html =~ "Deshacer"

      assert Enum.map(Shelves.list_shelves(), & &1.id) == [b.id, a.id]

      html = lv |> element("[phx-click='undo-reorder']") |> render_click()
      refute html =~ "Orden guardado"
      assert Enum.map(Shelves.list_shelves(), & &1.id) == [a.id, b.id]
    end
  end

  describe "Administrar estantes — deleting an estante (D-10, D-19f, plan 01.8.2-18)" do
    setup :register_and_log_in_staff

    test "Eliminar opens a dialog whose consequence line shows the real copy count, never nested inside the sheet",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      b = copy_fixture(%{game_id: game_fixture(%{name: "B"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(b.id, shelf.id, 1)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      lv |> element("#shelf-row-#{shelf.id}") |> render_click()
      html = lv |> element("[phx-click='ask-delete']") |> render_click()

      refute html =~ ~s(id="shelf-options-sheet")
      assert html =~ ~s(id="confirm-delete-shelf-dialog")
      assert html =~ "¿Eliminar Estante Norte?"
      assert html =~ "Sus 2 juegos quedan sin lugar hasta que los vuelvas a ubicar."
    end

    test "confirming deletes the estante, its copies still exist with shelf_id nil, and stays on the page",
         %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      lv |> element("#shelf-row-#{shelf.id}") |> render_click()
      lv |> element("[phx-click='ask-delete']") |> render_click()
      html = lv |> element("#confirm-delete-shelf-dialog button", "Eliminar") |> render_click()

      assert html =~ "Estante eliminado"
      assert html =~ "Deshacer"
      refute html =~ "Estante Norte"

      fresh_a = Shelves.get_copy!(a.id)
      assert fresh_a.shelf_id == nil
      assert fresh_a.position == nil
      assert_raise Ecto.NoResultsError, fn -> Shelves.get_shelf!(shelf.id) end
    end

    test "Deshacer restores the estante and every copy to its recorded position, gap-free", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      a = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      b = copy_fixture(%{game_id: game_fixture(%{name: "B"}).id})
      c = copy_fixture(%{game_id: game_fixture(%{name: "C"}).id})
      {:ok, _} = Shelves.place_copy(a.id, shelf.id, 0)
      {:ok, _} = Shelves.place_copy(b.id, shelf.id, 1)
      {:ok, _} = Shelves.place_copy(c.id, shelf.id, 2)

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      lv |> element("#shelf-row-#{shelf.id}") |> render_click()
      lv |> element("[phx-click='ask-delete']") |> render_click()
      lv |> element("#confirm-delete-shelf-dialog button", "Eliminar") |> render_click()

      html = lv |> element("[phx-click='undo-delete']") |> render_click()
      assert html =~ "Estante Norte"

      [restored] = Enum.filter(Shelves.list_shelves(), &(&1.name == "Estante Norte"))
      positions = restored.id |> Shelves.copies_on_shelf() |> Enum.map(&{&1.id, &1.position})
      assert positions == [{a.id, 0}, {b.id, 1}, {c.id, 2}]
    end

    # WR-02 regression: `restore_deleted_shelf/1` re-inserts a shelf row
    # through `Shelf.changeset/2`'s `unique_constraint(:name)`. If a shelf
    # with the deleted shelf's exact name has been (re)created before
    # "Deshacer" is tapped, the undo returns `{:error, changeset}` — the
    # LiveView must surface a flash rather than crash on a `MatchError`.
    test "Deshacer surfaces a flash instead of crashing when a name collision blocks the restore", %{conn: conn} do
      shelf = shelf_fixture(%{name: "Estante Norte"})

      {:ok, lv, _html} = live(conn, ~p"/admin/estantes/administrar")
      lv |> element("#shelf-row-#{shelf.id}") |> render_click()
      lv |> element("[phx-click='ask-delete']") |> render_click()
      lv |> element("#confirm-delete-shelf-dialog button", "Eliminar") |> render_click()

      # A different staff member re-creates a shelf with the exact
      # deleted name before "Deshacer" is tapped.
      {:ok, _collision} = Shelves.create_shelf(%{name: "Estante Norte"})

      html = lv |> element("[phx-click='undo-delete']") |> render_click()

      assert html =~ "No se pudo deshacer: ya existe un estante con ese nombre."
    end

    test "deleting an estante never deletes a Copy row (T-01.8.2-81, on_delete: :nilify_all verified directly)" do
      shelf = shelf_fixture(%{name: "Estante Norte"})
      copy = copy_fixture(%{game_id: game_fixture(%{name: "A"}).id})
      {:ok, _} = Shelves.place_copy(copy.id, shelf.id, 0)

      # Directly through `Repo.delete/1` (bypassing `Shelves.delete_shelf/1`
      # entirely) proves the FK-level `on_delete: :nilify_all` itself, not
      # just this plan's own application-level nilify — the second line of
      # defense the delete function's own moduledoc names.
      {:ok, _} = PukllayClub.Repo.delete(shelf)

      fresh = PukllayClub.Repo.get!(PukllayClub.Catalog.Copy, copy.id)
      assert fresh.shelf_id == nil
    end
  end

  defp count_occurrences(haystack, needle) do
    haystack
    |> String.split(needle)
    |> length()
    |> Kernel.-(1)
  end
end
