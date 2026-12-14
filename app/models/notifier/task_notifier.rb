# Something that happened to a task (Event::Notifying), told to the team's people it concerns, never
# to whoever did it:
# - task.assigned: the person put on it
# - task.status: everyone on it; marked done, also whoever added it. Not a sunset or a decline
#   (they carry a reason), and not when the task has moved on since (an Undo)
# - task.due: everyone on it
# - task.created: whoever started its piece of work or is on any of its tasks, less the people on
#   this one (they hear they were put on it). Not a repeat's next one, which nobody asked for
class Notifier::TaskNotifier < Notifier
  alias event source

  private
    def creator = event.actor_user

    def recipients
      task = Task.includes(:owner, { created_by: :agent_owner }, { work: { created_by: :agent_owner } }, assignments: :user).find_by(id: event.subject_id)
      return [] unless task && current?(task)

      people_for(task).compact.uniq.select { it.active? && !it.agent? && !it.client? && it.id != event.actor_user_id }
    end

    def people_for(task)
      case event.kind
      when "task.assigned" then repeat_start?(task) ? [] : User.where(id: event.detail(:user_id)).to_a
      when "task.status" then event.completion? ? [ *task.owners, task.created_by&.person ] : task.owners
      when "task.created" then repeat_start?(task) ? [] : work_people(task) - task.owners
      else task.owners
      end
    end

    # A status change still stands (it waited Event::Notifying::SETTLE), and wasn't a sunset or a decline.
    def current?(task)
      return true unless event.kind == "task.status"

      task.status == event.detail(:to) && event.detail(:reason).blank?
    end

    def work_people(task)
      return [] unless task.work

      [ task.work.created_by&.person, *User.where(id: Assignment.joins(:task).where(tasks: { work_id: task.work_id }).select(:user_id)) ]
    end

    # Made, with its people, by a repeating task marked done (Task::Repeats).
    def repeat_start?(task) = event.occurred_at <= task.created_at + 2.seconds && task.made_by_repeat?
end
