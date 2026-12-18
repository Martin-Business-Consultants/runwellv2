class Notification < ApplicationRecord
  include LiveRefreshes
  belongs_to :user
  # Nobody we know, for a request emailed by someone not on file.
  belongs_to :creator, class_name: "User", optional: true
  belongs_to :source, polymorphic: true

  scope :unread, -> { where(read_at: nil) }
  scope :read, -> { where.not(read_at: nil) }
  scope :ordered, -> { order(read_at: :desc, updated_at: :desc) }
  scope :preloaded, -> { preload(:creator, :source) }

  after_create_commit :deliver_later

  # What it says, whatever it's about: a mention, a client's reply, a request that came in, or
  # something that happened to a task someone's on or to work they sent (an Event, Event::Notifying).
  delegate :notifiable_target, :notification_title, :notification_excerpt, to: :source
  alias_method :title, :notification_title
  alias_method :excerpt, :notification_excerpt

  # Which kind it is, for whether its person wants it by email (User::NotificationEmails).
  def kind
    case source
    when Mention then "mention"
    when Note then "client_reply"
    when Event then source.notification_kind
    else "request"
    end
  end

  # Why its person got it, for the email's footer.
  def reason
    case source
    when Mention then "someone mentioned you"
    when Note then "you’re on this #{Setting.current.term(:task).downcase}"
    when Event then source.notification_reason
    else IntakeShift.exists? ? "you’re on the Intake schedule" : "you take requests on"
    end
  end

  class << self
    # Loads a list with what each one is about, for the tray and /notifications: an event's task with
    # its work and client (the line under it), which the polymorphic `preloaded` can't reach.
    def with_targets(relation)
      relation.to_a.tap do |notifications|
        events = notifications.map(&:source).grep(Event)
        ActiveRecord::Associations::Preloader.new(records: events, associations: :subject).call if events.any?
        { Task => %i[work client], Work => :client }.each do |model, associations|
          subjects = events.map(&:subject).grep(model)
          ActiveRecord::Associations::Preloader.new(records: subjects, associations: associations).call if subjects.any?
        end
      end
    end

    # In one statement, then one refresh for each person whose notifications they were.
    def read_all
      users = User.where(id: distinct.select(:user_id)).to_a
      update_all(read_at: Time.current, unread_count: 0, updated_at: Time.current)
      users.each { Turbo::StreamsChannel.broadcast_refresh_to(it, :notifications) }
    end
  end

  def read
    update!(read_at: Time.current, unread_count: 0)
  end

  def unread
    update!(read_at: nil, unread_count: 1)
  end

  def read?
    read_at.present?
  end

  private
    # Always in the tray; by email only when its person wants this kind.
    def deliver_later
      NotificationMailer.notification(self).deliver_later if user.emails?(kind)
    end

    def live_streams = [ [ user, :notifications ] ]
end
