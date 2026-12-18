# Preview at http://localhost:3000/rails/mailers/work_mailer (seeded data, bin/rails db:seed:replant).
class WorkMailerPreview < ActionMailer::Preview
  def offer = WorkMailer.with(work: work, recipient: work.client.approvers.first || work.client.contacts.first).offer
  def offer_preview = WorkMailer.with(work: work, recipient: User.people.first).offer

  private
    def work = Work.open.joins(:client).where(clients: { internal: false }).where(client_id: Contact.select(:client_id)).take
end
