# A client's contact accepting a piece of work from the link in its email (Work::Offer): the page
# shows what they're accepting with a button, since mail scanners open links before people do.
# Public: the signed link is the way in, for a contact with or without the portal.
class WorkAcceptancesController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :update, with: -> { redirect_to work_acceptance_path(params[:token]), alert: "Try again later." }
  before_action :set_offer
  around_action { |_, action| @work.client.in_time_zone(&action) }

  layout "public"

  def show
  end

  def update
    @work.accept!(@contact)
    redirect_to work_acceptance_path(params[:token]), notice: "Accepted. Thank you, #{@contact.name.split.first}."
  rescue Work::Refused => error
    redirect_to work_acceptance_path(params[:token]), alert: error.message
  end

  private
    def set_offer
      @work, @contact = Work.from_acceptance_token(params[:token])
      render :expired, status: :not_found unless @work
    end
end
