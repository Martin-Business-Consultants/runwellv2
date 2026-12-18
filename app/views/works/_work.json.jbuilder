json.merge! agent_ref(work)
json.extract! work, :title, :label, :shape, :cadence, :client_priority
json.type_name work.label_name
json.state work.state
json.state_label work.state_label
json.close_outcome work.close_outcome if work.closed?
json.internal work.internal?
json.client agent_ref(work.client)
json.closed work.closed?
json.price_cents work.price_cents
json.price(work.priced? ? money(work.price_cents) : nil)
json.sent_at work.sent_at
json.accepted work.accepted?
json.accepted_at work.accepted_at
json.accepted_by(work.accepted_by && agent_ref(work.accepted_by))
json.custom_fields work.custom_field_hash
