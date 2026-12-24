defmodule PukllayClubWeb.CatalogLive.OutletTest do
  use PukllayClubWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import PukllayClub.CatalogFixtures

  alias PukllayClub.Catalog.Section
  alias PukllayClub.Catalog.Sections
  alias PukllayClub.Repo

  describe "GET /outlet" do
    test "mounts for an unauthenticated visitor with the Outlet hero", %{conn: conn} do
      outlet = Repo.get_by!(Section, outlet: true)
      game = game_fixture(%{name: "Outlet hero game"})
      {:ok, _} = Sections.add_game(outlet, game.id, 35_000)

      {:ok, view, html} = live(conn, ~p"/outlet")

      assert html =~ ~s(id="outlet-hero")
      assert html =~ ~s(id="outlet-hero-overlay")
      assert html =~ game.cover_url
      assert html =~ "Outlet"
      assert html =~ "Juegos en venta. Consultá por WhatsApp."
      refute html =~ "pk-nav-crumb"
      refute has_element?(view, "#outlet-back")

      nav_links_html =
        html
        |> LazyHTML.from_document()
        |> LazyHTML.query(".pk-nav-links")
        |> LazyHTML.to_html()

      assert nav_links_html =~ ~s(href="/")
      assert nav_links_html =~ "Inicio"
      assert has_element?(view, ~s(.pk-nav-links a[href="/outlet"][aria-current="page"]), "Outlet")
      assert nav_links_html =~ ~s(href="/quienes-somos")
      assert nav_links_html =~ "Quiénes Somos"

      assert has_element?(
               view,
               ~s(#outlet-hero-cta[href="#{PukllayClubWeb.ClubLinks.whatsapp_group_url()}"]),
               "Consultar"
             )
    end

    test "lists Outlet games with the sale price and leaves other games out", %{conn: conn} do
      outlet = Repo.get_by!(Section, outlet: true)
      listed = game_fixture(%{name: "Azul en outlet"})
      outside = game_fixture(%{name: "Juego fuera de outlet"})
      {:ok, _} = Sections.add_game(outlet, listed.id, 85_000, original_price: 150_000, condition: "usado")

      {:ok, _view, html} = live(conn, ~p"/outlet")

      assert html =~ listed.name
      assert html =~ "$85.000"
      assert html =~ "$150.000"
      assert html =~ "Usado"
      assert html =~ "pk-outlet-mark"
      refute html =~ outside.name
    end

    test "an Outlet card opens the sale page", %{conn: conn} do
      outlet = Repo.get_by!(Section, outlet: true)
      game = game_fixture(%{name: "Catán en outlet"})
      {:ok, _} = Sections.add_game(outlet, game.id, 65_000)

      {:ok, view, _html} = live(conn, ~p"/outlet")

      assert has_element?(view, ~s(a[href="/juegos/#{Phoenix.Param.to_param(game)}?venta=1"]))
    end
  end

  describe "landing Outlet row" do
    test "the home page still shows the Outlet section", %{conn: conn} do
      outlet = Repo.get_by!(Section, outlet: true)
      game = game_fixture(%{name: "Outlet en el inicio"})
      {:ok, _} = Sections.add_game(outlet, game.id, 35_000)

      {:ok, _view, html} = live(conn, ~p"/")

      assert html =~ "Outlet"
      assert html =~ game.name
    end

    test "the Outlet row header opens /outlet", %{conn: conn} do
      outlet = Repo.get_by!(Section, outlet: true)
      game = game_fixture(%{name: "Outlet header game"})
      {:ok, _} = Sections.add_game(outlet, game.id, 35_000)

      {:ok, _view, html} = live(conn, ~p"/")

      doc = LazyHTML.from_document(html)
      header_links = LazyHTML.query(doc, "#carousel-section-#{outlet.id} .pk-row-header a.pk-row-link")

      assert Enum.count(header_links) == 1
      assert LazyHTML.attribute(header_links, "href") == ["/outlet"]
    end
  end
end
