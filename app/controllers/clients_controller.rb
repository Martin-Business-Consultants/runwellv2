class ClientsController < ApplicationController
  allow_staff
  require_permission :delete_records, only: :destroy
  agent_tool :list_clients, on: :index, title: "List clients",
    description: "Active clients unless status says otherwise: active (the default), dormant, former or all.",
    params: { status: Client::STATUSES + %w[all] }
  agent_tool :show_client, on: :show, title: "Show a client",
    description: "A client with its contacts, work, open tasks, notes and documents.", next_tools: %i[create_contact create_work add_note]
  agent_tool :create_client, on: :create, title: "Add a client",
    description: "time_zone: where the client is, as a Rails name (\"Pacific Time (US & Canada)\") or IANA (\"America/Los_Angeles\"); blank means ours. Their portal, client-facing pages and emails show times in it. internal: yourself (the business or person running Runwell), whose works are internal projects.",
    params: { client: { name: "string!", status: Client::STATUSES, time_zone: "string", internal: "boolean", custom_fields: {} } }, next_tools: %i[create_contact create_work]
  agent_tool :update_client, on: :update, title: "Change a client",
    description: "time_zone: where the client is, as a Rails name (\"Pacific Time (US & Canada)\") or IANA (\"America/Los_Angeles\"); blank means ours. Their portal, client-facing pages and emails show times in it. internal: yourself (the business or person running Runwell), whose works are internal projects. Setting it dormant or former closes its open work as cancelled and marks its open tasks done; setting it active again reopens nothing.",
    params: { client: { name: "string", status: Client::STATUSES, time_zone: "string", internal: "boolean", custom_fields: {} } }
  agent_tool :delete_client, on: :destroy, title: "Delete a client",
    description: "For good, with its contacts, tasks, notes, documents and history. One with work is refused, saying what would go, until with_work is true, which deletes its work too (owners only). Tell the person what goes and ask first; to keep the records, set its status to former instead.",
    params: { with_work: "boolean" }

  before_action :set_client, only: %i[show edit update destroy]

  sortable_columns name: "clients.name", status: "clients.status"

  def index
    @view = index_view
    @status = params[:status].presence_in(Client::STATUSES + %w[all]) || "active"
    scope = @status == "all" ? Client.all : Client.where(status: @status)
    @clients = paginate sorted(scope.ordered.includes(:contacts, :works, :custom_values))
  end

  def show
    @work_state = Work.filter_from(params, :works)
    @task_state = Task.state_filter(params[:tasks])
    # A tab picked on the page: just the tabs' frame, not the whole page around it.
    render partial: "clients/record_tab", locals: { client: @client, work_state: @work_state, task_state: @task_state } if turbo_frame_request_id == "record_tab"
  end

  def new
    @client = Client.new
  end

  def create
    @client = Client.new(client_params)
    if @client.save
      return render(:create) if from_modal?

      redirect_to @client, notice: "Client added."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    saved = @client.update(client_params)
    return answer_in_place(saved) if params[:from_list] && request.format.turbo_stream?
    return answer_field(saved) if inline?("field")

    if saved
      if params[:from_list]
        redirect_back fallback_location: clients_path, notice: [ "#{@client.name} is #{@client.status.humanize.downcase}.", @client.sunset_summary ].compact.join(" ")
      else
        redirect_to @client, notice: [ "Client updated.", @client.sunset_summary ].compact.join(" ")
      end
    elsif params[:from_list]
      redirect_back fallback_location: clients_path, alert: @client.errors.full_messages.to_sentence
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    refusal = deletion_refusal
    return refuse_deletion(refusal) if refusal

    @client.erase!
    notice = "#{@client.name} deleted."
    return remove_row(@client, notice: notice, also: [ turbo_stream.update("modal") ]) if row_removal?

    redirect_to clients_path, notice: notice
  rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::InvalidForeignKey
    # Something else holds it, such as a plugin's records; nothing was deleted.
    refuse_deletion("#{@client.name} can’t be deleted: other records, such as a plugin’s, still depend on it. Nothing was deleted.")
  end

  private
    def current_record = (@client if @client&.persisted?)

    # Why the client can't be deleted as asked: its work goes only for someone who may erase work,
    # and only when they've said so (the dialog that lists it does, with_work).
    def deletion_refusal
      return if @client.works.none?

      works = Setting.current.term(:work, count: 2).downcase
      if !can?(:erase_works)
        "#{@client.name} has #{works}, so only an owner can delete it."
      elsif !ActiveModel::Type::Boolean.new.cast(params[:with_work])
        "#{@client.name} has #{@client.deletion_summary}, which would be deleted with it. Confirm deleting its #{works} too (with_work)."
      end
    end

    def refuse_deletion(alert)
      return refuse_in_place(alert) if row_removal?

      redirect_to client_path(@client), alert: alert
    end

    # The status badge on the clients table saved: answer with that badge, not the whole list.
    def answer_in_place(saved)
      @client.reload unless saved
      streams = [ turbo_stream.replace(helpers.dom_id(@client, :status), partial: "clients/status_picker", locals: { client: @client }) ]
      if saved
        if @client.sunset_summary
          streams << turbo_stream_flash(notice: "#{@client.name} is #{@client.status.humanize.downcase}. #{@client.sunset_summary}")
          streams << turbo_stream.refresh(request_id: nil) # its work closed and its tasks were marked done
        end
      else
        streams << turbo_stream_flash(alert: @client.errors.full_messages.to_sentence)
      end
      render turbo_stream: streams
    end

    # A field on the client's own page saved (record_fields/_zone in_place, or the name in its
    # header): the client redrawn wherever it shows. A refused save puts the old value back.
    def answer_field(saved)
      @alert = @client.errors.full_messages.to_sentence unless saved
      @client.reload unless saved
      render :update, status: (saved ? :ok : :unprocessable_entity)
    end

  def set_client = @client = Client.find(params[:id])
  # Whether a client is kept out of AI is a person's call, never an agent's.
  def client_params = params.expect(client: [ :name, :status, :time_zone, :internal, custom_fields: {} ])
end
