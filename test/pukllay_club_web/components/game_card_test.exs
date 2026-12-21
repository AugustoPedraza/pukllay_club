defmodule PukllayClubWeb.GameCardTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias PukllayClub.Catalog.Game
  alias PukllayClubWeb.GameCard
  alias PukllayClubWeb.GameText

  @with_thumbnail %Game{
    id: 1,
    name: "Catán",
    publishers: ["Devir"],
    thumbnail_url: "https://images.test.invalid/games/1/cover-thumb.webp"
  }

  @no_cover %Game{id: 2, name: "Terraforming Mars", publishers: []}

  defp figure_html(html) do
    [_, figure_body] = Regex.run(~r/<figure[^>]*class="pk-card-poster[^>]*>(.*?)<\/figure>/s, html)
    figure_body
  end

  describe "game_card/1 — cover with a thumbnail (SEO-02, D-10)" do
    setup do
      html = render_component(&GameCard.game_card/1, id: "game-card-1", game: @with_thumbnail)
      %{html: html, figure: figure_html(html)}
    end

    test "the <img> alt equals GameText.cover_alt/1 for the game, and is not empty", %{figure: figure} do
      expected = GameText.cover_alt(@with_thumbnail)

      [img] = Regex.run(~r/<img[^>]*>/, figure)

      assert expected != ""
      assert img =~ ~s(alt="#{expected}")
      refute img =~ ~s(alt="")
    end

    test "the hidden broken-image placeholder carries an image role and the same accessible name", %{figure: figure} do
      expected = GameText.cover_alt(@with_thumbnail)

      # Scoped to the hidden placeholder div (the one gated on @game.thumbnail_url
      # being truthy, distinct from the nil-cover branch below).
      [placeholder] = Regex.run(~r/<div[^>]*class="hidden[^"]*"[^>]*>/, figure)

      assert placeholder =~ ~s(role="img")
      assert placeholder =~ ~s(aria-label="#{expected}")
    end

    test "the js-cover-fallback hook class and hidden/flex visibility contract are unchanged", %{figure: figure} do
      assert figure =~ "js-cover-fallback"
      assert figure =~ ~r/<div[^>]*class="hidden/
    end
  end

  describe "game_card/1 — no cover URL at all (SEO-02, ROADMAP success criterion 5)" do
    test "renders no <img>, and a visible placeholder carrying an image role and the accessible name" do
      html = render_component(&GameCard.game_card/1, id: "game-card-2", game: @no_cover)
      figure = figure_html(html)
      expected = GameText.cover_alt(@no_cover)

      refute figure =~ "<img"

      [placeholder] = Regex.run(~r/<div[^>]*class="flex[^"]*"[^>]*>/, figure)
      assert placeholder =~ ~s(role="img")
      assert placeholder =~ ~s(aria-label="#{expected}")
    end

    test "a game with publishers: [] renders the name-only accessible name form" do
      html = render_component(&GameCard.game_card/1, id: "game-card-2", game: @no_cover)

      assert html =~ "Portada de Terraforming Mars"
      refute html =~ "editado por"
    end
  end

  describe "game_card/1 — labeled similar-games card" do
    test "shows the weight band and the rating under the title" do
      game = %Game{
        id: 4,
        name: "Azul",
        publishers: [],
        weight_band: "ingenio_estratega",
        bgg_rating: 7.8
      }

      html = render_component(&GameCard.game_card/1, id: "game-card-4", game: game, labeled: true)
      [resting | _] = String.split(html, "<template", parts: 2)

      assert resting =~ "pk-similar-card"
      assert resting =~ "Ingenio estratega"
      assert resting =~ "7.8"
      assert resting =~ "hero-star-solid"
    end

    test "a store card puts the name, the weight band, and the rating on the cover" do
      game = %Game{
        id: 5,
        name: "Azul",
        publishers: [],
        weight_band: "ingenio_estratega",
        bgg_rating: 7.8
      }

      html = render_component(&GameCard.game_card/1, id: "game-card-5", game: game, store: true)
      [resting | _] = String.split(html, "<template", parts: 2)

      assert resting =~ "pk-store-card"
      assert resting =~ "pk-store-scrim"
      assert resting =~ "Ingenio estratega"
      assert resting =~ "7.8"
      assert resting =~ "hero-star-solid"
      refute resting =~ "pk-similar-card"
    end

    test "the resting card stays a title under the cover" do
      game = %Game{
        id: 4,
        name: "Azul",
        publishers: [],
        weight_band: "ingenio_estratega",
        bgg_rating: 7.8
      }

      html = render_component(&GameCard.game_card/1, id: "game-card-4", game: game)
      [resting | _] = String.split(html, "<template", parts: 2)

      refute resting =~ "pk-similar-card"
      refute resting =~ "Ingenio estratega"
      refute resting =~ "hero-star-solid"
    end
  end

  describe "game_card/1 — outlet sale link" do
    test "the card and Ver detalles both keep the sale on the detail link" do
      game = %{@with_thumbnail | sale_price: 15_000}

      html = render_component(&GameCard.game_card/1, id: "sale-card", game: game, store: true)

      hrefs =
        ~r/href="([^"]*\/juegos\/[^"]*)"/
        |> Regex.scan(html)
        |> Enum.map(&List.last/1)

      assert hrefs != []
      assert Enum.all?(hrefs, &(&1 =~ "venta=1"))
    end

    test "an Outlet card marks the cover and shows both prices and the condition" do
      game = %{
        @with_thumbnail
        | sale_price: 85_000,
          original_price: 150_000,
          sale_condition: "nuevo"
      }

      html = render_component(&GameCard.game_card/1, id: "sale-card-offer", game: game, store: true)

      assert html =~ "pk-outlet-mark"
      assert html =~ "Outlet"
      assert html =~ "pk-sale-was"
      assert html =~ "$150.000"
      assert html =~ "$85.000"
      assert html =~ "Nuevo"
      assert html =~ ~s(class="pk-sale-off")
      assert html =~ "-43%"
    end

    test "an Outlet card with one price shows that price and no earlier price" do
      game = %{@with_thumbnail | sale_price: 85_000}

      html = render_component(&GameCard.game_card/1, id: "sale-card-one", game: game, store: true)

      assert html =~ "$85.000"
      refute html =~ "pk-sale-was"
      refute html =~ ~s(class="pk-sale-off")
    end

    test "the discount badge rounds the percentage from the earlier price" do
      game = %{@with_thumbnail | sale_price: 65_000, original_price: 86_000}

      html = render_component(&GameCard.game_card/1, id: "sale-card-round", game: game, store: true)

      assert html =~ "-24%"
    end
  end

  describe "game_card/1 — escaping (T-01.8-06)" do
    test "a game name containing & renders escaped in the alt attribute and the component renders without raising" do
      game = %Game{id: 3, name: "Ticket to Ride & Friends", publishers: []}

      html = render_component(&GameCard.game_card/1, id: "game-card-3", game: game)

      assert html =~ "Ticket to Ride &amp; Friends"
      refute html =~ "Ticket to Ride & Friends\""
    end
  end

  describe "Outlet ribbon" do
    test "the Outlet mark is a diagonal corner ribbon in the club primary colors" do
      css = File.read!(Path.expand("../../../assets/css/app.css", __DIR__))

      [_, rule] = Regex.run(~r/\.pk-outlet-mark\s*\{([^}]+)\}/, css)

      assert rule =~ "rotate(-45deg)"
      assert rule =~ "var(--color-primary)"
      assert rule =~ "var(--color-primary-content)"
      assert rule =~ "width: 9.57rem"
      assert rule =~ "font-size: 1.254rem"
      refute rule =~ "border-radius"
    end

    test "the Nuevo or Usado tag is larger than the muted card meta" do
      css = File.read!(Path.expand("../../../assets/css/app.css", __DIR__))

      [_, rule] = Regex.run(~r/(?:^|\n)\.pk-sale-condition\s*\{([^}]+)\}/, css)

      assert rule =~ "font-size: 0.875rem"
      assert rule =~ "padding: 0.2rem 0.55rem"
    end

    test "the discount badge matches the Nuevo or Usado tag size" do
      css = File.read!(Path.expand("../../../assets/css/app.css", __DIR__))

      [_, off] = Regex.run(~r/(?:^|\n)\.pk-sale-off\s*\{([^}]+)\}/, css)
      [_, condition] = Regex.run(~r/(?:^|\n)\.pk-sale-condition\s*\{([^}]+)\}/, css)

      assert off =~ "font-size: 0.875rem"
      assert off =~ "padding: 0.2rem 0.55rem"
      assert condition =~ "font-size: 0.875rem"
      assert condition =~ "padding: 0.2rem 0.55rem"
    end

    test "the cover clips the ribbon to the poster corner" do
      css = File.read!(Path.expand("../../../assets/css/app.css", __DIR__))

      [_, poster] = Regex.run(~r/(?:^|\n)\.pk-card-poster\s*\{([^}]+)\}/, css)
      [_, frame] = Regex.run(~r/(?:^|\n)\.pk-poster-frame\s*\{([^}]+)\}/, css)

      assert poster =~ "overflow: hidden"
      assert poster =~ "position: relative"
      assert frame =~ "overflow: hidden"
    end
  end

  describe "GameCard moduledoc (SEO-02 reversal record)" do
    test "no longer claims the empty alt attribute is the intended accessibility choice" do
      source = File.read!(Path.expand("../../../lib/pukllay_club_web/components/game_card.ex", __DIR__))

      refute source =~ "The image's `alt` is empty because"
      assert source =~ "SEO-02"
      assert source =~ "Reversal"
    end
  end
end
