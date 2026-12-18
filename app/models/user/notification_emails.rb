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

  # Most addresses copied on the work someone sends to clients (work_offer_cc).
  OFFER_CC_LIMIT = 10

  included do
    # Who else gets a copy of the work this person sends a client (Work#send_offer!), as typed:
    # addresses separated by commas, spaces or semicolons, kept as "a@x.com, b@y.com".
    normalizes :work_offer_cc, with: ->(text) { text.to_s.split(/[\s,;]+/).map(&:downcase).compact_blank.uniq.join(", ").presence }
    validate :work_offer_cc_addresses_are_emails, if: :work_offer_cc?

    KINDS.each do |kind|
      define_method("email_#{kind}") { emails?(kind) }
      alias_method "email_#{kind}?", "email_#{kind}"
      define_method("email_#{kind}=") { |value| set_email_notification(kind, value) }
    end
  end

  def work_offer_cc_addresses = work_offer_cc.to_s.split(", ")

  def emails?(kind)
    kind = kind.to_s
    email_notifications.to_h.fetch(kind, DEFAULTS.fetch(kind, true))
  end

  # Their own, or anyone's for whoever manages people (to quiet someone's inbox).
  def notification_emails_editable_by?(user)
    user.present? && (user.person == self || user.can?(:manage_people))
  end

  private
    def work_offer_cc_addresses_are_emails
      bad = work_offer_cc_addresses.reject { it.match?(URI::MailTo::EMAIL_REGEXP) }
      errors.add(:work_offer_cc, "has #{bad.to_sentence}, which #{bad.one? ? "isn’t an email address" : "aren’t email addresses"}") if bad.any?
      errors.add(:work_offer_cc, "can hold at most #{OFFER_CC_LIMIT} addresses") if work_offer_cc_addresses.size > OFFER_CC_LIMIT
    end

    def set_email_notification(kind, value)
      on = ActiveModel::Type::Boolean.new.cast(value)
      kept = email_notifications.to_h.except(kind)
      self.email_notifications = on == DEFAULTS[kind] ? kept.presence : kept.merge(kind => on)
    end
end
