# A piece of work put to its client (Work::Offer): what it is, its sections with the tasks shared
# with them, and its price, with an Accept button for a contact who may approve. To someone on the
# team it's a preview: the same email, marked, its button opening the work in Runwell instead.
class WorkMailer < ApplicationMailer
  def offer
    @work, @recipient = params[:work], params[:recipient]
    @preview = !@recipient.client?
    @contact = @recipient unless @preview
    @client = @work.client
    @sections = @work.offer_sections
    @accept_url = if @preview then work_url(@work)
    elsif @contact.can_approve? && @work.acceptable? then work_acceptance_url(@work.acceptance_token(@contact))
    end
    @approvers = @client.approvers.where.not(email_address: [ nil, "" ]).map(&:name)

    subject = "#{@work.label_name}: #{@work.title}"
    @client.in_time_zone do
      mail to: @recipient.email_address, subject: @preview ? "[Preview] #{subject}" : subject
    end
  end
end
