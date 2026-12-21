defmodule PukllayClubWeb.GameCard do
  @moduledoc """
  Stateless card rendering a single `PukllayClub.Catalog.Game` poster-forward
  at rest (CATALOG-01, sketch 002 variant D): cover art plus one truncated
  line of title, and nothing else. Intentionally a `Phoenix.Component`, not
  a `Phoenix.LiveComponent` — filter state and stream updates live in the
  parent `PukllayClubWeb.CatalogLive.Index`, per 01-PATTERNS.md.

  Every secondary fact — players, tiempo, difficulty, one editorial tag,
  the `Ver detalles` CTA — lives behind interaction in
  `PukllayClubWeb.GamePreview`: the desktop hover-intent portal or the
  mobile full-screen sheet. None of it renders on the resting card. The
  card's whole surface is itself a link to the detail page, so a click or
  Enter keypress navigates there without any hover having occurred; the
  full chip set (weight band, mechanics, editorial tags) still renders on
  that detail page via `GameChips`.

  The cover `<img>` carries a `js-cover-fallback` class, not an inline
  `onerror` attribute — inline event-handler attributes are governed by
  `script-src` and are silently refused under this app's
  `PukllayClubWeb.CSP` (01-REVIEW.md CR-01). `assets/js/app.js` delegates a
  capture-phase `error` listener for `.js-cover-fallback` instead: a
  network/404 failure hides the broken image and reveals a hidden sibling
  brand-placeholder element, degrading to the same placeholder the
  nil-cover case already uses (01-UI-SPEC.md's "cover/gallery image load
  failure" row) — distinct from the nil-URL case, which renders the
  placeholder directly with no `<img>` at all.

  **Reversal (SEO-02, D-10):** the cover `<img>`'s `alt` used to be
  deliberately empty — the adjacent caption heading already names the game
  inside the same link, and repeating it seemed redundant to a screen
  reader. SEO-02/D-10 reverses that: the `alt` (and both placeholder
  `<div>`s' `role="img"`/`aria-label`, previously icon-only with no
  accessible name at all) now carry
  `PukllayClubWeb.GameText.cover_alt/1`'s full name-plus-editorial
  accessible name. The overlap with the visible `<h3>` caption for the name
  portion was weighed and accepted, not overlooked — D-10's form adds the
  publisher, information the caption does not provide, and the two broken
  -image/missing-image branches had no accessible name at all before this
  change, which is the actual gap SEO-02 and ROADMAP success criterion 5
  name.

  Accepts an optional `:class` so a caller (the grid vs. a horizontally
  -scrolling `CarouselRow` rail, 01-05) can control the card's width/shrink
  behavior without this component needing to know which context it's in.

  Accepts an optional `:from` (D-08) — the caller's current catalog filter
  query string, as produced by `PukllayClubWeb.CatalogFilters.to_query/1`.
  When present, the detail-page link carries it as a `?from=` param so
  `CatalogLive.Show`'s breadcrumb can return the visitor to this same
  filtered view. Defaults to `nil`, in which case the link is unchanged
  from before this attr existed — only the grid (an active filter/search
  result set) passes a real value; carousel rows never do, since they only
  render when no filter is active (nothing to forward).
  """
  use PukllayClubWeb, :html

  alias PukllayClub.Catalog.Sections
  alias PukllayClub.Catalog.Vocabulary
  alias PukllayClubWeb.GamePreview
  alias PukllayClubWeb.GameText

  attr :id, :string, required: true
  attr :game, PukllayClub.Catalog.Game, required: true
  attr :class, :any, default: nil
  attr :from, :string, default: nil
  # The similar-games row asks for the reference treatment: cover, then the
  # name, the weight band, and the rating stacked under it. Every other
  # caller leaves this false and keeps the title-only resting card.
  attr :labeled, :boolean, default: false
  # Home shelves and the results grid. The name, the weight band, and the
  # rating sit on the cover. Similar-games leaves this false.
  attr :store, :boolean, default: false

  def game_card(assigns) do
    assigns =
      assigns
      |> assign(:cover_alt, GameText.cover_alt(assigns.game))
      |> assign(:band_label, band_label(assigns.game))
      |> assign(:rating_label, rating_label(assigns.game.bgg_rating))

    ~H"""
    <.link
      navigate={detail_path(@game, @from)}
      id={@id}
      data-game-card
      class={[
        "pk-card block",
        @labeled && "pk-similar-card",
        @store && "pk-store-card overflow-hidden rounded-box",
        !@labeled && !@store && "overflow-hidden rounded-box bg-base-200 shadow-sm",
        @class
      ]}
    >
      <figure class={["pk-card-poster overflow-hidden bg-base-300", @labeled && "rounded-box"]}>
        <img
          :if={@game.thumbnail_url}
          src={@game.thumbnail_url}
          alt={@cover_alt}
          loading="lazy"
          class={["pk-poster-img js-cover-fallback", @store && "pk-poster-fill"]}
        />
        <div
          :if={@game.thumbnail_url}
          role="img"
          aria-label={@cover_alt}
          class="hidden h-full w-full items-center justify-center bg-base-300 text-primary"
        >
          <.icon name="hero-puzzle-piece" class="size-12" />
        </div>
        <div
          :if={!@game.thumbnail_url}
          role="img"
          aria-label={@cover_alt}
          class="flex h-full w-full items-center justify-center bg-base-300 text-primary"
        >
          <.icon name="hero-puzzle-piece" class="size-12" />
        </div>
        <span :if={sale_price(@game)} class="pk-outlet-mark">Outlet</span>
        <div :if={@store} class="pk-store-scrim pk-card-caption">
          <h3>{@game.name}</h3>
          <div :if={sale_price(@game) || @band_label || @rating_label} class="pk-store-meta">
            <p :if={sale_price(@game)} class="pk-store-price">
              <span :if={original_price(@game)} class="pk-sale-was">{original_price(@game)}</span>
              <span class="pk-sale-now">
                <span>{sale_price(@game)}</span>
                <span :if={discount_label(@game)} class="pk-sale-off">{discount_label(@game)}</span>
              </span>
            </p>
            <span :if={condition_label(@game)} class="pk-sale-condition">{condition_label(@game)}</span>
            <p :if={!sale_price(@game) && @band_label} class="pk-store-band">{@band_label}</p>
            <p :if={@rating_label} class="pk-store-rating">
              <.icon name="hero-star-solid" class="size-3" />
              <span>{@rating_label}</span>
            </p>
          </div>
        </div>
      </figure>
      <div :if={!@store} class="pk-card-caption">
        <h3>{@game.name}</h3>
        <p :if={@labeled && @band_label} class="pk-similar-meta text-base-content/60">
          {@band_label}
        </p>
        <p :if={@labeled && @rating_label} class="pk-similar-rating text-warning">
          <.icon name="hero-star-solid" class="size-3" />
          <span>{@rating_label}</span>
        </p>
      </div>
      <GamePreview.preview_template game={@game} from={@from} />
    </.link>
    """
  end

  defp band_label(%{weight_band: band}) do
    case Vocabulary.weight_band(band) do
      %{label: label} -> label
      _ -> nil
    end
  end

  defp rating_label(nil), do: nil

  defp rating_label(rating) when is_float(rating) do
    :erlang.float_to_binary(rating, decimals: 1)
  end

  # D-08: three literal clauses, never a dynamic path assembled from raw
  # strings — `nil`/`""` (no active filter to forward, the overwhelming
  # majority of call sites, including every carousel row) returns the
  # plain route; a real query string appends it as `?from=`, letting
  # Phoenix's verified-routes encoder do the percent-encoding.
  defp detail_path(game, from) do
    query =
      []
      |> maybe_query(:from, from)
      |> maybe_query(:venta, if(is_integer(game.sale_price), do: 1))

    case query do
      [] -> ~p"/juegos/#{game}"
      query -> ~p"/juegos/#{game}?#{query}"
    end
  end

  defp maybe_query(query, _key, value) when value in [nil, ""], do: query
  defp maybe_query(query, key, value), do: query ++ [{key, value}]

  defp sale_price(%{sale_price: price}) when is_integer(price) do
    Sections.format_price(price)
  end

  defp sale_price(_game), do: nil

  defp original_price(%{original_price: price, sale_price: sale})
       when is_integer(price) and is_integer(sale) and price > sale do
    Sections.format_price(price)
  end

  defp original_price(_game), do: nil

  defp discount_label(%{original_price: original, sale_price: sale}) do
    Sections.discount_label(original, sale)
  end

  defp discount_label(_game), do: nil

  defp condition_label(%{sale_condition: "nuevo"}), do: "Nuevo"
  defp condition_label(%{sale_condition: "usado"}), do: "Usado"
  defp condition_label(_game), do: nil
end
