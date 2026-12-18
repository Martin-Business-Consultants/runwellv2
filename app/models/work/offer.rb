# A piece of work put to its client: its price, emailed to the contacts someone picks (after, if
# they like, a preview to themselves), and accepted by one who may say yes for their company
# (can_approve) from the signed link in that email (WorkAcceptancesController). Its moves: an
# active, unaccepted piece of work is sent (as often as needed) and accepted once; closed work is
# neither. Each records its event (work.sent, work.accepted), and an acceptance tells whoever sent
# it (Notifier::WorkNotifier).
module Work::Offer
  extend ActiveSupport::Concern

  # How long an emailed Accept link stays good.
  ACCEPTANCE_LINK_LIFE = 30.days

  included do
    belongs_to :accepted_by, class_name: "Contact", optional: true

    validates :price_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
    # Blank or nothing is no price (the money field sends 0 for an empty box).
    normalizes :price_cents, with: ->(cents) { cents.to_s.strip.presence&.to_i&.nonzero? }
    after_update :record_price_change, if: :saved_change_to_price_cents?
  end

  class_methods do
    # The work and the contact an emailed Accept link was made for, while it's good: the contact
    # still active, at the work's client and able to approve, and the price what it was when sent
    # (a changed price needs a new email). Nil otherwise.
    def from_acceptance_token(token)
      work_id, contact_id, price = acceptance_verifier.verified(token.to_s, purpose: :work_acceptance)
      work = find_by(id: work_id)
      contact = Contact.active.find_by(id: contact_id, can_approve: true)
      return unless work && contact && contact.client_id == work.client_id && work.price_cents == price

      [ work, contact ]
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      nil
    end

    def acceptance_verifier = Rails.application.message_verifier(:work_acceptance)
  end

  def priced? = price_cents.present?
  def accepted? = accepted_at.present?

  # Sent to the client: while it's active and not yet accepted, and not the business's own work.
  def sendable? = active? && !internal? && !accepted?
  def acceptable? = active? && !accepted?

  # Why it can't be sent now, in words, for the page, the controller and agents.
  def unsendable_reason
    if internal? then "#{title} is the business’s own, so there’s nobody to send it to."
    elsif closed? then "#{title} is #{state_label.downcase}."
    elsif accepted? then "#{title} was already accepted by #{accepted_by&.name || "the client"}."
    end
  end

  # Who it can go to: the client's active contacts with an address, those who may accept first.
  def recipients = client.contacts.active.where.not(email_address: [ nil, "" ]).order(can_approve: :desc, name: :asc)

  # The email as the client would get it, to the person (an agent's goes to its person). Changes
  # nothing on the work.
  def preview_offer!(to: Current.user)
    person = to&.person
    raise Work::Refused, "Nobody to send a preview to." unless person&.email_address.present?

    WorkMailer.with(work: self, recipient: person).offer.deliver_later
    person
  end

  # Emailed to the contacts picked (only the client's, with an address); those who may approve get
  # an Accept link of their own. Whoever sends it may have addresses copied on what they send
  # (User#work_offer_cc, their Notifications tab): those get one copy saying who it went to, with
  # no Accept link (each is its contact's own). Returns who it went to.
  def send_offer!(contacts, actor: Current.user, source: Current.source)
    raise Work::Refused, unsendable_reason unless sendable?

    contacts = recipients.where(id: Array(contacts).map { it.try(:id) || it }).to_a
    cc = actor&.person&.work_offer_cc_addresses.to_a
    raise Work::Refused, "Pick who at #{client.name} gets it: one of its contacts with an email address." if contacts.empty?

    transaction do
      update!(sent_at: Time.current)
      record_event!("work.sent", actor: actor, source: source,
        payload: { contact_ids: contacts.map(&:id), to: contacts.map(&:name), cc: cc, price_cents: price_cents }.compact_blank)
    end
    contacts.each { WorkMailer.with(work: self, recipient: it).offer.deliver_later }
    WorkMailer.with(work: self, cc: cc, sent_to: contacts.map(&:name)).offer.deliver_later if cc.any?
    contacts
  end

  # The signed link in the email to an approver, good for ACCEPTANCE_LINK_LIFE and only while the
  # price stands.
  def acceptance_token(contact)
    self.class.acceptance_verifier.generate([ id, contact.id, price_cents ], purpose: :work_acceptance, expires_in: ACCEPTANCE_LINK_LIFE)
  end

  # Their yes, for their company: once, while it's open. Its event keeps what was accepted.
  # Whoever sent it hears (Notifier::WorkNotifier), and the addresses they list for it
  # (User#work_accepted_cc) are emailed (WorkMailer#accepted).
  def accept!(contact, source: "email")
    raise Work::Refused, unsendable_reason || "#{title} can’t be accepted now." unless acceptable?
    raise Work::Refused, "#{contact.name} can’t accept for #{client.name}." unless contact.can_approve? && contact.client_id == client_id

    transaction do
      update!(accepted_at: Time.current, accepted_by: contact)
      record_event!("work.accepted", actor: contact, actor_label: nil, source: source,
        payload: { contact_id: contact.id, price_cents: price_cents, title: title })
    end
    addresses = sender&.work_accepted_cc_addresses.to_a
    WorkMailer.with(work: self, to: addresses).accepted.deliver_later if addresses.any?
  end

  # What the client is shown of it, in the email and on the Accept page: each section's name with
  # its tasks shared with the client (not declined ones), then those in no section (named nil).
  def offer_sections
    shown = tasks.client_visible.where(declined_at: nil).group_by(&:scope_item_id)
    sections = scope_items.map { [ it.description, shown.fetch(it.id, []) ] }
    shown.key?(nil) ? sections + [ [ nil, shown[nil] ] ] : sections
  end

  # Whoever sent it last (an agent's person), to hear it was accepted.
  def sender = events.where(kind: "work.sent").order(:occurred_at).last&.actor_user&.person

  private
    def record_price_change
      from, to = saved_change_to_price_cents
      record_event!("work.priced", payload: { from_cents: from, to_cents: to })
    end
end
