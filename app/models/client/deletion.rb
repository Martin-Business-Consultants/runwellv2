# Deleting a client for good, with everything kept on it: its work (sections, tasks, notes, files
# and history included), the tasks straight on it, its contacts, notes and files. The dialog that
# asks first (Clients::DeletionsController) lists it all. A plain destroy still refuses a client
# with work (has_many :works, restrict_with_error), so only this verb takes the work too.
module Client::Deletion
  extend ActiveSupport::Concern

  # What goes with it: how many of each.
  def deletion_counts
    @deletion_counts ||= {
      works: works.count, tasks: tasks.count, contacts: contacts.count,
      notes: on_client_records(Note, :subject).count, documents: on_client_records(Document, :documentable).count
    }
  end

  # The same in words, in the install's terms: "2 projects, 14 tasks and 1 contact", or nil for none.
  def deletion_summary
    setting = Setting.current
    deletion_counts.filter_map do |kind, count|
      next if count.zero?

      case kind
      when :works then "#{count} #{setting.term(:work, count: count).downcase}"
      when :tasks then "#{count} #{setting.term(:task, count: count).downcase}"
      else "#{count} #{kind.to_s.singularize.pluralize(count)}"
      end
    end.to_sentence.presence
  end

  # All of it or none of it. The client's own history goes too, so the install keeps one event
  # saying who deleted it and what went (client.deleted, in the audit log).
  def erase!(actor: Current.user, source: Current.source)
    payload = { client_id: id, name: name, **deletion_counts, work_refs: works.pluck(:ref) }
    transaction do
      works.to_a.each(&:destroy!)
      reload
      destroy!
      Setting.current.record_event!("client.deleted", actor: actor, source: source, payload: payload)
    end
  end

  private
    # Records of a model that sit on this client, its work, its work's sections or its tasks.
    def on_client_records(model, association)
      work_ids = works.select(:id)
      { "Client" => id, "Work" => work_ids, "Task" => tasks.select(:id), "ScopeItem" => ScopeItem.unscoped.where(work_id: work_ids).select(:id) }
        .map { |type, ids| model.where("#{association}_type": type, "#{association}_id": ids) }.reduce(:or)
    end
end
