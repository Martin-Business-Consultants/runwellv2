# Something that happened to a task, told to the team's people it concerns (Notifier::TaskNotifier):
# someone put on it (task.assigned), it marked done or moved to another status (task.status), its
# due date moved (task.due), or a task added to work someone's on (task.created); and a piece of
# work its client accepted (work.accepted, Notifier::WorkNotifier). Each shows in the
# bell's tray; which kind it is (`notification_kind`) decides whether it's emailed too
# (User::NotificationEmails).
module Event::Notifying
  extend ActiveSupport::Concern

  KINDS = %w[task.created task.assigned task.status task.due].freeze
  WORK_KINDS = %w[work.accepted].freeze
  # A status change waits this long before anyone hears, so an Undo (or a quick change of mind)
  # tells nobody: the notifier checks the task still has that status.
  SETTLE = 1.minute

  included do
    has_many :notifications, as: :source, dependent: :delete_all
    after_create_commit :notify_recipients_later, if: :notifies?
  end

  def notifies? = source != "import" && (subject_type == "Task" ? kind.in?(KINDS) : subject_type == "Work" && kind.in?(WORK_KINDS))

  def notify_recipients
    Notifier.for(self)&.notify
  end

  def notification_kind
    case kind
    when "work.accepted" then "work_accepted"
    when "task.created" then "task_created"
    when "task.assigned" then "task_assigned"
    when "task.status" then completion? ? "task_completed" : "task_changed"
    else "task_changed"
    end
  end

  def completion? = kind == "task.status" && detail(:to) == "done"

  # One value of its payload, whether it was just made (symbol keys) or read back (string keys).
  def detail(key) = payload.to_h.stringify_keys[key.to_s]

  def notifiable_target = subject

  def notification_title
    case kind
    when "work.accepted" then "#{notifier_name} at #{subject.client.name} accepted a #{subject.label_name.downcase}"
    when "task.created" then "#{notifier_name} added a #{task_term}"
    when "task.assigned" then "#{notifier_name} put you on a #{task_term}"
    when "task.status" then completion? ? "#{notifier_name} marked a #{task_term} done" : "#{notifier_name} moved a #{task_term} to #{detail(:to).to_s.humanize}"
    when "task.due"
      due = detail(:to).presence&.then { Date.iso8601(it).strftime("%b %-d") }
      due ? "#{notifier_name} moved a #{task_term}’s due date to #{due}" : "#{notifier_name} took a #{task_term}’s due date off"
    end
  end

  def notification_excerpt = subject.try(:title).to_s

  # Why its person got it, for the email's footer.
  def notification_reason
    case notification_kind
    when "work_accepted" then "you sent this #{Setting.current.term(:work).downcase} to them"
    when "task_assigned" then "someone put you on this #{task_term}"
    when "task_created" then "you’re on this #{Setting.current.term(:work).downcase}"
    else "you’re on this #{task_term}"
    end
  end

  private
    # Seeds run jobs inline, which can't schedule (even a wait of 0), and have no Undo to wait for.
    def notify_recipients_later
      settles = kind == "task.status" && source != "seed"
      (settles ? NotifyRecipientsJob.set(wait: SETTLE) : NotifyRecipientsJob).perform_later(self)
    end

    # A person by their first name, as a mention says; an agent by its name ("Ted's agent").
    def notifier_name
      return actor.presence || "Someone" unless actor_user

      actor_user.agent? ? actor_user.display_name : actor_user.first_name.presence || actor_user.display_name
    end

    def task_term = Setting.current.term(:task).downcase
end
