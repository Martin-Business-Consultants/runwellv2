# A piece of work's email to its client, sent first to whoever asks (Work#preview_offer!), so they
# see what the client will get before choosing who gets it (Works::OffersController).
class Works::OfferPreviewsController < ApplicationController
  require_permission :send_works
  agent_tool :preview_work_offer, on: :create, title: "Email yourself a preview of a piece of work's offer",
    description: "Emails the person (never the client) the email send_work_offer would send: its sections with the tasks shared with the client, its price (price_cents on update_work) and an Accept button that, in the preview, opens it in Runwell. Changes nothing.",
    next_tools: %i[send_work_offer]

  def create
    work = Work.find_by_ref!(params[:work_ref])
    person = work.preview_offer!
    redirect_to work, notice: "Preview on its way to #{person.email_address}."
  rescue Work::Refused => error
    redirect_to work, alert: error.message
  end
end
