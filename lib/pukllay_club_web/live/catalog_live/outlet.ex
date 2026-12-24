defmodule PukllayClubWeb.CatalogLive.Outlet do
  @moduledoc """
  Public Outlet page at `/outlet`.

  This is the share destination for games currently on sale. The home
  page still shows the Outlet carousel; this page is the dedicated
  landing with a cover hero and a Consultar CTA. The header keeps the
  same Inicio / Outlet / Quiénes Somos navigation as the home page.
  """
  use PukllayClubWeb, :live_view

  alias PukllayClub.Catalog
  alias PukllayClubWeb.ClubLinks
  alias PukllayClubWeb.GameCard
  alias PukllayClubWeb.GamePreview

  @impl true
  def mount(_params, _session, socket) do
    games = Catalog.list_outlet_games()

    {:ok,
     socket
     |> assign(:page_title, "Outlet")
     |> assign(:games, games)
     |> assign(:hero_covers, hero_covers(games))}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app
      flash={@flash}
      current_scope={@current_scope}
      fullbleed
      sticky
      boundary_collapse
      active_nav={:outlet}
    >
      <:nav_links>
        <.link navigate={~p"/"}>Inicio</.link>
        <.link navigate={~p"/outlet"} aria-current="page">Outlet</.link>
        <.link navigate={~p"/quienes-somos"}>Quiénes Somos</.link>
      </:nav_links>

      <section id="outlet-hero" class="pk-outlet-hero">
        <div class="pk-outlet-hero-covers" aria-hidden="true">
          <img :for={cover <- @hero_covers} src={cover} alt="" />
        </div>
        <div id="outlet-hero-overlay" class="pk-outlet-hero-overlay"></div>

        <div class="pk-outlet-hero-inner mx-auto w-full max-w-7xl pk-gutter">
          <div class="pk-outlet-hero-copyblock">
            <p class="pk-outlet-hero-eyebrow">Pukllay Club</p>
            <h1 class="pk-outlet-hero-title">Outlet</h1>
            <p class="pk-outlet-hero-copy">Juegos en venta. Consultá por WhatsApp.</p>
            <.link
              id="outlet-hero-cta"
              href={ClubLinks.whatsapp_group_url()}
              target="_blank"
              rel="noopener noreferrer"
              class="btn btn-primary min-h-11 pk-outlet-hero-cta"
            >
              Consultar
            </.link>
          </div>
        </div>
      </section>

      <div class="mx-auto w-full max-w-7xl pk-gutter pk-outlet-list">
        <div
          :if={@games != []}
          id="outlet-games"
          class="pk-grid grid grid-cols-2 gap-4 sm:grid-cols-3 lg:grid-cols-4"
        >
          <GameCard.game_card
            :for={game <- @games}
            id={"outlet-game-#{game.id}"}
            game={game}
            store
          />
        </div>

        <p :if={@games == []} class="text-center text-neutral">Ahora no hay juegos en Outlet.</p>

        <GamePreview.preview_host />
      </div>
    </Layouts.app>
    """
  end

  defp hero_covers(games) do
    games
    |> Enum.map(&(&1.cover_url || &1.thumbnail_url))
    |> Enum.reject(&is_nil/1)
    |> Enum.take(4)
  end
end
