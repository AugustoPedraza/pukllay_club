defmodule PukllayClubWeb.Plugs.OutletSEO do
  @moduledoc """
  Writes the Outlet Open Graph payload to `conn.assigns[:seo]` before
  `CatalogLive.Outlet` mounts, so a JS-free crawler already sees Outlet
  title, description, and image on the first `/outlet` response.
  """

  import Plug.Conn

  alias PukllayClubWeb.SEO

  def init(opts), do: opts

  def call(conn, _opts), do: assign(conn, :seo, SEO.for_outlet(conn))
end
