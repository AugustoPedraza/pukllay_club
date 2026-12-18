defmodule PukllayClub.Repo.Migrations.AddOutletSection do
  use Ecto.Migration

  @moduledoc """
  One sale row on the home page. `sections.outlet` marks it (at most one,
  same shape as the featured partial index). The price lives on the
  membership (`section_games.price`, whole pesos), never on the game, so a
  game only has a price while it sits in Outlet.
  """

  def change do
    alter table(:sections) do
      add :outlet, :boolean, null: false, default: false
    end

    create unique_index(:sections, [:outlet],
             where: "outlet",
             name: :sections_one_outlet_index
           )

    alter table(:section_games) do
      add :price, :integer
    end

    execute(
      """
      DO $$
      BEGIN
        IF EXISTS (SELECT 1 FROM sections WHERE name = 'Outlet') THEN
          UPDATE sections
          SET outlet = true
          WHERE id = (SELECT id FROM sections WHERE name = 'Outlet' ORDER BY id LIMIT 1);
        ELSE
          INSERT INTO sections
            (name, subtitle, position, featured, hidden, kind, rule_value, sort, outlet, inserted_at, updated_at)
          VALUES (
            'Outlet',
            'Juegos a la venta',
            COALESCE((SELECT MAX(position) FROM sections), 0) + 1,
            false,
            false,
            'manual',
            NULL,
            'manual',
            true,
            now(),
            now()
          );
        END IF;
      END $$;
      """,
      """
      DELETE FROM sections WHERE name = 'Outlet' AND subtitle = 'Juegos a la venta';
      UPDATE sections SET outlet = false WHERE outlet;
      """
    )
  end
end
