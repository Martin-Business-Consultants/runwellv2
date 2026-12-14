class Notifications::TraysController < ApplicationController
  allow_staff
  agent_exempt :show, reason: "the footer tray in the browser; list_notifications covers it"

  MAX_ENTRIES_LIMIT = 100

  def show
    @notifications = Notification.with_targets(Current.user.person.notifications.unread.preloaded.ordered.limit(MAX_ENTRIES_LIMIT))
    @unread_total = Current.user.person.notifications.unread.count
    fresh_when etag: Current.user.person.notifications
  end
end
