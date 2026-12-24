defmodule PukllayClubWeb.Plugs.OutletSEOTest do
  use PukllayClubWeb.ConnCase, async: true

  import PukllayClub.SectionsFixtures

  alias PukllayClub.Catalog.Section
  alias PukllayClub.Repo

  describe "GET /outlet share tags" do
    test "returns Outlet Open Graph tags a WhatsApp crawler can read", %{conn: conn} do
      conn = get(conn, ~p"/outlet")
      body = html_response(conn, 200)

      assert count_occurrences(body, ~s(property="og:title")) == 1
      assert count_occurrences(body, ~s(property="og:description")) == 1
      assert count_occurrences(body, ~s(property="og:url")) == 1
      assert count_occurrences(body, ~s(property="og:image")) == 1

      assert meta_property_content(body, "og:title") == "Outlet"

      assert meta_property_content(body, "og:description") ==
               "Juegos en venta de Pukllay Club, Jujuy. Mirá precios y consultá por WhatsApp."

      assert meta_property_content(body, "og:url") =~ "/outlet"
      assert meta_property_content(body, "og:image") =~ "/images/og-outlet.webp"
      assert meta_name_content(body, "twitter:title") == "Outlet"
    end

    test "GET / keeps the generic club preview", %{conn: conn} do
      conn = get(conn, ~p"/")
      body = html_response(conn, 200)

      assert meta_property_content(body, "og:title") == "PukllayClub"
      refute meta_property_content(body, "og:image") =~ "og-outlet"
    end

    test "the Outlet share card generator bakes a sale description onto the image" do
      source =
        File.read!(Path.expand("../../../tools/og-outlet/generate_og_outlet.py", __DIR__))

      assert source =~ "Mirá precios y consultá por WhatsApp."
    end
  end

  describe "legacy Outlet share URL" do
    test "GET /?sections[]=<outlet id> redirects to /outlet", %{conn: conn} do
      outlet = Repo.get_by!(Section, outlet: true)

      conn = get(conn, "/?sections[]=#{outlet.id}")

      assert redirected_to(conn, 301) == "/outlet"
    end

    test "GET /?sections=<outlet id> redirects to /outlet", %{conn: conn} do
      outlet = Repo.get_by!(Section, outlet: true)

      conn = get(conn, "/?sections=#{outlet.id}")

      assert redirected_to(conn, 301) == "/outlet"
    end

    test "another section filter stays on the catalog", %{conn: conn} do
      section = section_fixture(%{kind: :manual, name: "Otra sección"})

      conn = get(conn, "/?sections=#{section.id}")

      assert html_response(conn, 200)
    end
  end

  defp count_occurrences(haystack, needle) do
    haystack
    |> String.split(needle)
    |> length()
    |> Kernel.-(1)
  end

  defp meta_property_content(html, key) do
    case Regex.run(~r/<meta\s+property="#{Regex.escape(key)}"\s+content="([^"]*)"/, html) do
      [_, value] -> value
      nil -> nil
    end
  end

  defp meta_name_content(html, key) do
    case Regex.run(~r/<meta\s+name="#{Regex.escape(key)}"\s+content="([^"]*)"/, html) do
      [_, value] -> value
      nil -> nil
    end
  end
end
