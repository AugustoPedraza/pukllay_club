defmodule PukllayClub.Repo.Migrations.AddOutletOfferFields do
  use Ecto.Migration

  def change do
    alter table(:section_games) do
      add :original_price, :integer
      add :condition, :string
    end
  end
end
