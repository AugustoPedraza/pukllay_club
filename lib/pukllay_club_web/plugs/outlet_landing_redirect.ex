defmodule PukllayClubWeb.Plugs.OutletLandingRedirect do
  @moduledoc """
  Sends the old Outlet share URL (`/?sections[]=<outlet id>`) to `/outlet`.

  WhatsApp crawlers request that query URL directly, so the redirect has
  to happen in the plug pipeline rather than after LiveView connects.
  Other catalog filters stay on `/`.
  """

  use PukllayClubWeb, :verified_routes

  import Plug.Conn

  alias PukllayClub.Catalog
  alias PukllayClubWeb.CatalogFilters

  def init(opts), do: opts

  def call(%Plug.Conn{request_path: "/"} = conn, _opts) do
    filters = CatalogFilters.from_params(conn.params)

    if outlet_only?(filters) do
      conn
      |> put_status(:moved_permanently)
      |> Phoenix.Controller.redirect(to: ~p"/outlet")
      |> halt()
    else
      conn
    end
  end

  def call(conn, _opts), do: conn

  defp outlet_only?(filters) do
    case Catalog.outlet_section() do
      %{id: id} ->
        filters.sections == [id] and unfiltered_except_sections?(filters)

      nil ->
        false
    end
  end

  defp unfiltered_except_sections?(filters) do
    filters.q == "" and
      filters.mechanics == [] and
      filters.themes == [] and
      filters.weight_bands == [] and
      filters.designers == [] and
      filters.artists == [] and
      is_nil(filters.players) and
      is_nil(filters.max_playtime) and
      is_nil(filters.min_age) and
      filters.sort == :name_asc
  end
end
