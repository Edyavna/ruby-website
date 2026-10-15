class SyncBannerIdSequence < ActiveRecord::Migration[8.1]
  def up
    # Earlier single-store code inserted the banner with an explicit ID.
    # PostgreSQL sequences do not advance for explicitly supplied IDs.
    connection.reset_pk_sequence!("banners")
  end

  def down
    # Keep the sequence consistent with existing rows on rollback too.
    connection.reset_pk_sequence!("banners")
  end
end
