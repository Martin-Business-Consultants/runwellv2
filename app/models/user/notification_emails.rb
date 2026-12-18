# Which notifications someone on the team also gets by email (their profile's Notifications tab):
# every notification shows in the bell's tray; these say which are emailed too. `email_notifications`
# holds only the kinds changed from DEFAULTS, so a kind a release adds starts at its default.
# Each kind is also an attribute (`email_task_completed`), so a form's switch reads and sets it.
module User::NotificationEmails
  extend ActiveSupport::Concern

  # Each kind of notification (Notification#kind) and whether it's emailed until someone says.
  DEFAULTS = {
    "mention" => true,
    "client_reply" => true,
    "request" => true,
    "task_assigned" => true,
    "task_completed" => true,
    "task_changed" => false,
    "task_created" => false,
    "work_accepted" => true
  }.freeze
  KINDS = DEFAULTS.keys.freeze
  ATTRIBUTES = KINDS.map { "email_#{it}" }.freeze

  included do
    KINDS.each do |kind|
      define_method("email_#{kind}") { emails?(kind) }
      alias_method "email_#{kind}?", "email_#{kind}"
      define_method("email_#{kind}=") { |value| set_email_notification(kind, value) }
    end
  end

  def emails?(kind)
    kind = kind.to_s
    email_notifications.to_h.fetch(kind, DEFAULTS.fetch(kind, true))
  end

  # Their own, or anyone's for whoever manages people (to quiet someone's inbox).
  def notification_emails_editable_by?(user)
    user.present? && (user.person == self || user.can?(:manage_people))
  end

  private
    def set_email_notification(kind, value)
      on = ActiveModel::Type::Boolean.new.cast(value)
      kept = email_notifications.to_h.except(kind)
      self.email_notifications = on == DEFAULTS[kind] ? kept.presence : kept.merge(kind => on)
    end
end
