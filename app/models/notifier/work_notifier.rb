# Something a client did with a piece of work (Event::Notifying), told to the team's people it
# concerns, never to whoever did it:
# - work.accepted: whoever sent it last, else whoever started it
class Notifier::WorkNotifier < Notifier
  alias event source

  private
    def creator = event.actor_user

    def recipients
      work = Work.includes(created_by: :agent_owner).find_by(id: event.subject_id)
      return [] unless work

      [ work.sender || work.created_by&.person ].compact.select { it.active? && !it.agent? && !it.client? && it.id != event.actor_user_id }
    end
end
