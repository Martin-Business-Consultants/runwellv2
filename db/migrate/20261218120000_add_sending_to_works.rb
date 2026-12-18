# A piece of work's price (whole cents, nil for none) and its offer to the client: when it was last
# sent, and when and by whom it was accepted (Work::Offer). Columns added only: safe on a live install.
class AddSendingToWorks < ActiveRecord::Migration[8.1]
  def change
    add_column :works, :price_cents, :integer
    add_column :works, :sent_at, :datetime
    add_column :works, :accepted_at, :datetime
    add_reference :works, :accepted_by, foreign_key: { to_table: :users, on_delete: :nullify }, index: true
  end
end
