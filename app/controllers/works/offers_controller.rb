# A piece of work sent to the contacts picked at its client (Work#send_offer!): what it is, its
# price, and for those who may approve, an Accept link.
class Works::OffersController < ApplicationController
  require_permission :send_works
  agent_tool :send_work_offer, on: :create, title: "Send a piece of work to its client to accept",
    description: "Emails it to the client's contacts named in contact_ids (show_client lists them; each needs an email address): its description, sections with the tasks shared with the client, and its price. Contacts who can approve get an Accept link (good for 30 days, while the price stands); accepting records work.accepted. Only active work that isn't accepted yet. preview_work_offer first to see it.",
    params: { contact_ids: "integer[]!" },
    confirm: "It emails the work and its price to the client's contacts, who can accept it."

  def create
    work = Work.find_by_ref!(params[:work_ref])
    sent = work.send_offer!(Array(params[:contact_ids]).compact_blank)
    redirect_to work, notice: "#{work.title} sent to #{sent.map(&:name).to_sentence}."
  rescue Work::Refused => error
    redirect_to work, alert: error.message
  end
end
