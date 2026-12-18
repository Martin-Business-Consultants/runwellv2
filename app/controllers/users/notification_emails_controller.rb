# A person's Notifications tab: which notifications they also get by email (User::NotificationEmails),
# and who's copied on the work they send clients (work_offer_cc).
# Their own, or anyone's for whoever manages people. Each switch saves as it flips.
class Users::NotificationEmailsController < ApplicationController
  allow_staff

  agent_tool :update_notification_emails, on: :update, title: "Choose which notifications someone gets by email",
    description: "Every notification shows in the tray; these say which are also emailed. Kinds: mention (someone mentions them), client_reply (a client writes on a task they're on), request (a request comes in for them), task_assigned (someone puts them on a task), task_completed (a task they're on or added is marked done), task_changed (a task they're on changes status or due date), task_created (a task is added to work they're on), work_accepted (a client accepts work they sent). work_offer_cc: addresses (comma separated, at most 10; empty for none) that get a copy of the work they send clients (send_work_offer), without its Accept link; work_accepted_cc: addresses emailed when a client accepts work they sent. Your own, or anyone's if you manage people.",
    params: { user: User::NotificationEmails::ATTRIBUTES.to_h { [ it.to_sym, "boolean" ] }.merge(work_offer_cc: "string", work_accepted_cc: "string") }

  def update
    person = User.people.find(params[:user_id])
    unless person.notification_emails_editable_by?(Current.user)
      return redirect_to(user_path(person), alert: "Only #{person.display_name} or someone who manages people can change which emails they get.")
    end

    unless person.update(params.expect(user: [ *User::NotificationEmails::ATTRIBUTES, *User::NotificationEmails::ADDRESS_LISTS ]))
      return redirect_to(user_path(person, tab: "notifications"), alert: "Not saved: #{person.errors.full_messages.to_sentence}.")
    end

    redirect_to user_path(person, tab: "notifications"),
      notice: "Saved which notifications #{person == Current.user.person ? "you get" : "#{person.display_name} gets"} by email."
  end
end
