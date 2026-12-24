# The question asked before a client is deleted: a dialog (in the layout's modal frame) listing what
# goes with it. Saying yes is ClientsController#destroy.
class Clients::DeletionsController < ApplicationController
  allow_staff
  require_permission :delete_records
  agent_exempt :show, reason: "the dialog before deleting; delete_client answers with the same counts until with_work is true"

  LISTED = 10

  def show
    @client = Client.find(params[:client_id])
    @works = @client.works.order(created_at: :desc).limit(LISTED).to_a
    @task_counts = Task.where(work_id: @works.map(&:id)).group(:work_id).count
    @contacts = @client.contacts.order(:name).limit(LISTED).to_a
    @loose_tasks = @client.tasks.where(work_id: nil).count
  end

  private
    def current_record = @client
end
