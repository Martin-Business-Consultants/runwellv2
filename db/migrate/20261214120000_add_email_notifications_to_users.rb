# Which notification emails each person on the team gets (User::NotificationEmails): only the kinds
# they've changed from the defaults, so a kind a release adds starts at its own default.
class AddEmailNotificationsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :email_notifications, :json
  end
end
