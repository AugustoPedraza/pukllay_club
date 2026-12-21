defmodule PukllayClub.Catalog.Game do
  @moduledoc """
  A single club board game row.

  Mirrors `priv/repo/migrations/*_create_games.exs`. `csv_row` is the
  historical natural key from the retired CSV seed pipeline (D-09) — the
  ~434 games imported that way keep their original `csv_row` value, but no
  current write path reads or writes rows through it; the database is now
  the sole source of truth and `/admin` is the only editing surface.
  `bgg_id` is nullable because ~9% of the club's original CSV rows carried
  no BGG id (D-18) and `enrichment_status` records why.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias PukllayClub.Catalog.Vocabulary

  @enrichment_statuses ~w(pending enriched no_bgg_id bgg_missing failed)

  schema "games" do
    field :name, :string
    field :csv_row, :integer
    field :bgg_id, :integer
    field :min_players, :integer
    field :max_players, :integer
    field :min_playtime, :integer
    field :max_playtime, :integer
    field :playing_time, :integer
    field :min_age, :integer
    field :year_published, :integer
    field :weight_band, :string
    field :bgg_weight, :float
    field :artists, {:array, :string}, default: []
    field :bgg_rating, :float
    field :bgg_rank, :integer
    field :tags, {:array, :string}, default: []
    field :mechanics, {:array, :string}, default: []
    field :themes, {:array, :string}, default: []
    field :designers, {:array, :string}, default: []
    field :publishers, {:array, :string}, default: []
    field :description, :string
    field :thumbnail_url, :string
    field :cover_url, :string
    field :gallery_urls, {:array, :string}, default: []
    field :bgg_payload, :map
    field :enrichment_status, :string, default: "pending"
    # Set only while rendering the Outlet section. Never stored on the game.
    field :sale_price, :integer, virtual: true
    field :original_price, :integer, virtual: true
    field :sale_condition, :string, virtual: true
    # Lifecycle status (D-04/D-08, migration `add_status_to_games`) — every
    # public read path in `PukllayClub.Catalog` filters on this; the admin
    # read path (`get_game!/1`) does not. Defaults to `:published` because
    # every pre-existing row (the ~434-game live catalog) predates this
    # column and was already public; the admin add-game flow (plan 06) sets
    # `:draft` explicitly on insert, never relying on this default.
    field :status, Ecto.Enum, values: [:draft, :published, :retired], default: :published
    # Real, queryable expansion/promo flag (G-01-5), staff-editable in the
    # admin (D-07, club-owned field). Originally derived at seed time by
    # the CSV seed's (retired, D-09) `ExpansionClassifier` and backfilled
    # for pre-existing rows by the `add_games_is_expansion` migration; any
    # value set from here on is an admin edit and must never be overwritten
    # by an offline task.
    field :is_expansion, :boolean, default: false
    # Postgres-generated `tsvector` column (01-04 migration) — Ecto never
    # writes it (never cast in `seed_changeset/2`) and never loads it back
    # (`load_in_query: false` excludes it from normal SELECTs). Deliberately
    # *not* `read_after_writes: true`: Postgrex decodes `tsvector` as a list
    # of `Postgrex.Lexeme` structs, which `Ecto.Type.load/2` cannot coerce
    # into `:string` — requesting it via a post-insert `RETURNING` clause
    # raised `cannot load ... as type :string`. Nothing in the app reads
    # this field; it exists purely so Ecto's schema/changeset machinery is
    # aware of the column without ever touching its value.
    field :search_vector, :string, load_in_query: false

    # Public-chips data source (D-17, 01.8.1-11) — filled by
    # `PukllayClub.Catalog.put_section_names/1` on every public read that
    # feeds a chip or preview, never cast/persisted. Names of the game's
    # visible (non-hidden, non-featured) `:manual` sections, ordered by
    # section position — the replacement for the retired hashtag-facet
    # chips. `games.tags` itself is untouched (D-22 option A: frozen
    # history, not a live chip source any more).
    field :section_names, {:array, :string}, virtual: true, default: []

    # Staff-only physical storage location (D-10, D-11, 01.8.1-09). This
    # game-level column is legacy: since 01.8.2-01/D-01, the real
    # location model is per-COPY (`Copy.shelf_id`/`Copy.position` below),
    # not per-game — a game can have several copies on several estantes,
    # or none. `games.shelf_id` itself is a separate column from D-31's
    # drop below and still backs `Shelves.location_progress/0`'s
    # dashboard badge (a later plan migrates that read to `copies`).
    # Never rendered on any public page (D-16).
    belongs_to :shelf, PukllayClub.Catalog.Shelf

    # D-01/D-02/D-31 (01.8.2-01/05): every physical copy of this game is
    # its own row — `count(copies)` is the ONLY source of the Copias
    # count (see `PukllayClub.Catalog.Shelves.count_for_game/1`), and
    # each copy carries its own estante + left-to-right position
    # (`Copy.shelf_id`/`Copy.position`), replacing the flat integer
    # count column plan 01.8.2-05's migration removes.
    has_many :copies, PukllayClub.Catalog.Copy

    # Band-audit "keep" override snapshot (D-30, 01.8.1-13, migration
    # `add_band_review_to_games`) — see `Game.band_review_changeset/2` and
    # `PukllayClub.Catalog.BandAudit`. `nil`/`nil` means never reviewed.
    field :band_reviewed_band, :string
    field :band_reviewed_at, :utc_datetime

    timestamps()
  end

  @doc """
  Changeset historically used by the retired CSV seed pipeline (D-09; the
  full-row `Catalog.upsert_game!/1` upsert it fed no longer exists). Casts
  every column; requires only `:name` and `:csv_row` since most fields were
  legitimately absent for a not-yet-enriched or `BGG_ID`-less imported row.
  No current write path uses this changeset for a club-owned field — the
  narrow-allowlist offline tasks (`StatsEnricher`, `GalleryBackfill`,
  `OGCardBackfill`) and the admin write path each cast their own explicit
  field list instead. Still used by `PukllayClub.CatalogFixtures.game_fixture/1`
  to build test rows with every column castable at once.
  """
  def seed_changeset(game, attrs) do
    game
    |> cast(attrs, [
      :name,
      :csv_row,
      :bgg_id,
      :min_players,
      :max_players,
      :min_playtime,
      :max_playtime,
      :playing_time,
      :min_age,
      :year_published,
      :weight_band,
      :bgg_weight,
      :artists,
      :bgg_rating,
      :bgg_rank,
      :tags,
      :mechanics,
      :themes,
      :designers,
      :publishers,
      :description,
      :thumbnail_url,
      :cover_url,
      :gallery_urls,
      :bgg_payload,
      :enrichment_status,
      :is_expansion
    ])
    |> validate_required([:name])
    |> validate_inclusion(:enrichment_status, @enrichment_statuses)
    |> unique_constraint(:csv_row)
  end

  @doc """
  Changeset for a staff-initiated add-by-BGG-id (D-01, 01.8.1-06). Casts
  only `:bgg_id`, requiring a positive integer, and puts the fixed initial
  state every new draft starts in: `status: :draft` (never public until
  `Catalog.publish_game/1`), `enrichment_status: "pending"` (the background
  job has not run yet), and a placeholder `name` the enrichment job later
  replaces with the real BGG name — see `enrichment_changeset/2`'s
  club-owned-value rules.
  """
  def draft_changeset(game, attrs) do
    game
    |> cast(attrs, [:bgg_id])
    |> validate_required([:bgg_id])
    |> validate_number(:bgg_id, greater_than: 0)
    |> put_change(:status, :draft)
    |> put_change(:enrichment_status, "pending")
    |> then(fn changeset ->
      case get_field(changeset, :bgg_id) do
        nil -> changeset
        bgg_id -> put_change(changeset, :name, "Juego ##{bgg_id}")
      end
    end)
  end

  @doc """
  Changeset the background enrichment job (`PukllayClub.Workers.EnrichGameWorker`,
  `PukllayClub.Catalog.Enrichment.enrich/2`) persists BGG-derived facts
  through (D-02, D-01/01.8.1-08). Casts every BGG-derived column plus
  `:enrichment_status`, and `:name`/`:description`/`:is_expansion` — the
  three club-owned-value exceptions the caller only includes in `attrs`
  when the club-owned-value rules (D-07) allow it: `:name` only when it
  still equals the `Juego #<bgg_id>` placeholder, `:description` only
  when the current value is nil/blank, and `:is_expansion` only on that
  same still-placeholder first enrichment. Never casts `:status` — a
  draft stays a draft until staff publish it.
  """
  def enrichment_changeset(game, attrs) do
    game
    |> cast(
      attrs,
      [
        :year_published,
        :min_players,
        :max_players,
        :min_playtime,
        :max_playtime,
        :playing_time,
        :min_age,
        :bgg_weight,
        :bgg_rating,
        :bgg_rank,
        :mechanics,
        :themes,
        :designers,
        :artists,
        :publishers,
        :thumbnail_url,
        :cover_url,
        :gallery_urls,
        :bgg_payload,
        :enrichment_status,
        :name,
        :description,
        :is_expansion
      ]
    )
    |> validate_inclusion(:enrichment_status, @enrichment_statuses)
  end

  @doc """
  Changeset for the D-04/D-08 lifecycle transitions
  (`Catalog.publish_game/1`, `Catalog.retire_game/1`, `Catalog.restore_game/1`)
  — casts and validates only `:status`, never any other field.
  """
  def status_changeset(game, attrs) do
    game
    |> cast(attrs, [:status])
    |> validate_required([:status])
  end

  @doc """
  Changeset for the D-07 admin edit screen
  (`Catalog.change_game_admin/2`, `Catalog.update_game_admin/2`) — casts
  the four club-owned fields staff may edit (`:name`, `:weight_band`,
  `:is_expansion`, `:description`) plus `:shelf_id` (D-10, 01.8.1-09).
  D-31 drops the old count-field from this ceiling outright — the Copias count is
  `count(copies)` (`PukllayClub.Catalog.Shelves.count_for_game/1`),
  never a cast field, so this changeset has no write path to it at all.
  Every BGG-derived fact (players, playtime, age, mechanics, themes,
  designers, artists, publishers, rating, rank, `bgg_weight`, images) is
  read-only in the admin and is never cast here — `status` changes only
  through `status_changeset/2`'s dedicated transition functions
  (`Catalog.publish_game/1`, `retire_game/1`, `restore_game/1`).

  `validate_inclusion/3` skips a `nil` value by Ecto's own
  `validate_change/3` contract, so a blank `weight_band` (the select's
  `Sin nivel` prompt) and a blank `shelf_id` (unassigning) both pass
  through unvalidated rather than needing an explicit `allow_nil` branch.
  """
  def admin_changeset(game, attrs) do
    game
    |> cast(attrs, [:name, :weight_band, :is_expansion, :description, :shelf_id])
    |> validate_required([:name])
    |> validate_length(:name, max: 255)
    |> validate_inclusion(:weight_band, Enum.map(Vocabulary.weight_bands(), & &1.value))
    |> foreign_key_constraint(:shelf_id)
  end

  @doc """
  D-30's publish-gate predicate: true when `game` cannot yet publish because
  it is a non-expansion draft with no `weight_band` — `weight_band` maps 1:1
  onto `Catalog.section_query(:weight_band)`'s own membership condition
  (`g.weight_band == ^band`), so a nivel-less non-expansion game would
  render in NO weight-band row on the home page once published (D-37). An
  expansion carries no nivel condition at all (D-30 is explicit: "and NONE
  for an expansion"). Shared by `Catalog.publish_game/1`'s function-level
  gate and the draft sheet's own live `Publicar`-tap explanation
  (`PukllayClubWeb.Admin.GameLive.Index`, plan 01.8.2-20), so the two can
  never independently drift.
  """
  def needs_nivel_to_publish?(%__MODULE__{is_expansion: true}), do: false
  def needs_nivel_to_publish?(%__MODULE__{weight_band: band}), do: band in [nil, ""]

  @doc """
  Changeset for the D-30 band-audit actions
  (`PukllayClub.Catalog.BandAudit.correct_band/1`, `keep_band/1`) — casts
  only `:weight_band, :band_reviewed_band, :band_reviewed_at`, never any
  other field. `correct_band/1` sets `:weight_band` to the implied band and
  clears both review fields back to `nil`; `keep_band/1` leaves
  `:weight_band` untouched and sets the review snapshot instead.
  """
  def band_review_changeset(game, attrs) do
    game
    |> cast(attrs, [:weight_band, :band_reviewed_band, :band_reviewed_at])
    |> validate_inclusion(:weight_band, Enum.map(Vocabulary.weight_bands(), & &1.value))
  end
end

# THE single canonical param for this schema (quick task 260913-2x6, see
# `docs/decisions/game-url-slug-format.md`): every `~p"/juegos/#{game}"`
# call site (GameCard/GamePreview detail links, `SEO.canonical_url/1`,
# `SitemapController`, the detail page's share control) picks this up
# automatically via `Phoenix.Param.to_param/1`, and
# `PukllayClubWeb.Plugs.GameSEO`/`CatalogLive.Show.handle_params/3` compare
# a request's raw `id` param against this exact function's output to decide
# whether to redirect/patch — making it the one loop-proof source of truth
# for "is this URL already canonical". Colocated with the `Game` schema
# (rather than a separate file) as the idiomatic place for a schema's
# `Phoenix.Param` impl.
defimpl Phoenix.Param, for: PukllayClub.Catalog.Game do
  alias PukllayClub.Catalog.Slug

  # Mirrors Phoenix's own default `Phoenix.Param` impl for a struct with a
  # nil `:id` — raising here (rather than emitting `"nil-<slug>"` or
  # crashing later inside Ecto) surfaces a genuinely unpersisted/unloaded
  # struct immediately, at the one call site responsible for building a URL
  # from it.
  def to_param(%{id: nil} = game) do
    raise ArgumentError, "cannot build a Phoenix.Param for #{inspect(game.__struct__)} with a nil :id"
  end

  # Empty slug (e.g. a name of "!!!") falls back to the bare id, with no
  # trailing dash — this is also what keeps the redirect/patch check
  # loop-proof: the canonical output is always either "<id>" or
  # "<id>-<[a-z0-9-]+>", never "<id>-".
  def to_param(%{id: id, name: name}) do
    case Slug.slugify(name) do
      "" -> Integer.to_string(id)
      slug -> "#{id}-#{slug}"
    end
  end
end
