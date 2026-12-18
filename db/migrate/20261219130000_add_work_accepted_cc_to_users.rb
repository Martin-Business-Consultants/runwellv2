# Addresses a person has emailed when a client accepts work they sent (Work::Offer, their
# Notifications tab), comma separated. A column added only: safe on a live install.
class AddWorkAcceptedCcToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :work_accepted_cc, :string
  end
end
