# One person on a piece of work (Fizzy's). The work's owner is its lead; everyone on it, the lead
# too, has an assignment.
class Assignment < ApplicationRecord
  include LiveRefreshes
  belongs_to :task, inverse_of: :assignments
  belongs_to :user
  belongs_to :assigner, class_name: "User", optional: true

  validates :user_id, uniqueness: { scope: :task_id }

  # Who was put on it, in the task's history (task.assigned), so they hear (Notifier::TaskNotifier).
  after_create_commit :record_assignment, unless: -> { Current.source == "import" }

  private
    def record_assignment
      task.record_event!("task.assigned", payload: { user_id: user_id, name: user.display_name }) if task && !task.destroyed?
    end

    def live_streams = [ task, :tasks, task&.work, task&.client ]
end
