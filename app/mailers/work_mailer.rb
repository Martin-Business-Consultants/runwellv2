# A piece of work put to its client (Work::Offer): what it is, its sections with the tasks shared
# with them, and its price, with an Accept button for a contact who may approve. To someone on the
# team it's a preview: the same email, marked, its button opening the work in Runwell instead. To
# the addresses its sender copies (cc:, User#work_offer_cc) it's a copy naming who it went to
# (sent_to:), with no Accept button: each is its contact's own.
class WorkMailer < ApplicationMailer
  # A client accepted it (Work#accept!): to the addresses its sender lists for that
  # (User#work_accepted_cc). The sender hears through their own notification.
  def accepted
    @work, @contact = params[:work], params[:work].accepted_by
    return unless @work.accepted? && params[:to].present?

    @url = work_url(@work)
    mail to: params[:to], subject: "Accepted: #{@work.title}"
  end

  def offer
    @work, @recipient, @cc, @sent_to = params[:work], params[:recipient], params[:cc], params[:sent_to]
    @copy = @cc.present?
    @preview = !@copy && !@recipient.client?
    @contact = @recipient unless @preview || @copy
    @client = @work.client
    @sections = @work.offer_sections
    @accept_url = if @copy then nil
    elsif @preview then work_url(@work)
    elsif @contact.can_approve? && @work.acceptable? then work_acceptance_url(@work.acceptance_token(@contact))
    end
    @approvers = @client.approvers.where.not(email_address: [ nil, "" ]).map(&:name)

    subject = "#{@work.label_name}: #{@work.title}"
    @client.in_time_zone do
      mail to: (@copy ? @cc : @recipient.email_address), subject: @preview ? "[Preview] #{subject}" : subject
    end
  end
end
