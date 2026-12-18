# Addresses a person copies on the work they send to clients (Work::Offer, their Notifications
# tab), comma separated. A column added only: safe on a live install.
class AddWorkOfferCcToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :work_offer_cc, :string
  end
end
