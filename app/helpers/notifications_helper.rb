module NotificationsHelper
  # How many unread the bell's menu lists; past that, its link says "See all new".
  TRAY_SIZE = 6

  # A notification in the bell's menu (notifications/_tray_item): a menu item that's a link, out of
  # the menu's frame to the notification (read on the way to its record).
  def notification_menu_item(notification, &)
    ui_tag(:ui_menu_item, { "as-child": "" }, { class: "ui-item notification notification--item", id: dom_id(notification, :tray), data: { slot: "menu-link-item" } },
      link_to(notification_path(notification), class: "notification__link", data: { turbo_frame: "_top" }, &))
  end

  # A notification on /notifications: the link, then the toggle that reads or unreads it in place.
  def notification_tag(notification, &)
    tag.div id: dom_id(notification), class: class_names("notification", unread: !notification.read?),
        data: { filter_target: "item", badge_target: "unread" } do
      link_to(notification_path(notification), class: "notification__link", data: { turbo_frame: "_top", action: "badge#update" }, &) +
        notification_toggle_read_button(notification, url: notification_reading_path(notification))
    end
  end

  def notification_toggle_read_button(notification, url:)
    label = notification.read? ? "Mark as unread" : "Mark as read"
    button_to url, method: (notification.read? ? :delete : :post), class: "ui-button notification__toggle", title: label,
        aria: { label: label }, data: { variant: "ghost", size: "icon-sm", action: "badge#update" }, form: { class: "notification__toggle-form" } do
      safe_join([ icon_tag(notification.read? ? "unseen" : "check"),
                  (tag.span(notification.unread_count, class: "notification__count") if !notification.read? && notification.unread_count > 1) ].compact)
    end
  end

  # What a notification is about: its ref and name, on the line under it.
  def notification_target_label(record)
    case record
    when Work then [ record.title, record.client.name ]
    when Task then record.work ? [ record.work.title, record.client&.name ] : [ Setting.current.term(:task), record.client&.name || record.title ]
    when ScopeItem then [ record.work.title, record.description ]
    when Note then notification_target_label(record.subject)
    when Client then [ "Client", record.name ]
    else [ record.model_name.human, record.try(:search_title) ]
    end
  end

  # A person's Notifications tab (users/_notification_emails): each kind of notification as a
  # switch (User::NotificationEmails), in two groups, in this install's names.
  def notification_email_groups
    task, tasks = term(:task).downcase, term(:task, count: 2).downcase
    work, works = term(:work).downcase, term(:work, count: 2).downcase
    [
      [ term(:task, count: 2), "What happens to the #{tasks} you’re on, never what you did yourself.", [
        [ :email_task_assigned, "Put on a #{task}", "Someone makes you its lead, or adds you to it." ],
        [ :email_task_completed, "A #{task} is done", "A #{task} you’re on, or added, is marked done." ],
        [ :email_task_changed, "Status or due date changes", "A #{task} you’re on moves to another status (blocked, in review…), or its due date moves." ],
        [ :email_task_created, "New #{tasks} on your #{works}", "Someone adds a #{task} to a #{work} you started or have #{tasks} on." ]
      ] ],
      [ "Mentions and requests", "What people ask of you.", [
        [ :email_mention, "Mentions", "Someone mentions you with @ in a #{task} or a note." ],
        [ :email_client_reply, "#{term(:client)} replies", "A #{term(:client).downcase} writes on a #{task} you’re on." ],
        [ :email_request, "Requests", "Something comes into Intake for you: a #{term(:client).downcase}’s request, or what the Intake schedule sends you." ]
      ] ],
      [ term(:work, count: 2), "What #{term(:client, count: 2).downcase} do with the #{works} you send them.", [
        [ :email_work_accepted, "A #{work} is accepted", "A #{term(:client).downcase} accepts a #{work} you sent them, with its price." ]
      ] ]
    ]
  end
end
