# Wording for the People page and the Inbox.
module PeopleHelper
  # A conversation row's timestamp: the clock today, "Yesterday", the weekday
  # inside a week, then a date. What someone would say, not a full date each
  # time — the column is narrow and the point is recency.
  def people_time(at)
    return "" if at.blank?

    days = (Date.current - at.to_date).to_i
    case days
    when 0 then at.strftime("%H:%M")
    when 1 then "Yesterday"
    when 2..6 then at.strftime("%a")
    else at.strftime("%b %-d")
    end
  end

  # Everything waiting for an answer, in one number — the Inbox's whole reason
  # for existing, and what replaced three separate counters in the top bar.
  def inbox_waiting_count(user)
    inbox_invitations(user).size + inbox_friend_requests(user).size + unread_mentions_count(user)
  end

  # Said in words, because "3" tells you to go and look while "a trip invitation
  # and two mentions" often answers the question on the spot.
  def inbox_waiting_summary(user)
    kinds = [
      [ inbox_invitations(user).size, "trip invitation" ],
      [ inbox_friend_requests(user).size, "friend request" ],
      [ unread_mentions_count(user), "mention" ]
    ]
    parts = kinds.select { |count, _| count.positive? }.map { |count, noun| some(count, noun) }

    "#{pluralize(inbox_waiting_count(user), 'thing')} waiting — #{parts.to_sentence}"
  end

  # "a trip invitation", not "1 trip invitation": the count is already in the
  # sentence's first half, and a bare 1 reads like a receipt.
  def some(count, noun)
    return pluralize(count, noun) if count > 1

    "#{noun.start_with?('a', 'e', 'i', 'o', 'u') ? 'an' : 'a'} #{noun}"
  end

  def inbox_invitations(user)
    @inbox_invitations ||= user.pending_vacation_invitations.to_a
  end

  def inbox_friend_requests(user)
    @inbox_friend_requests ||= user.pending_received_requests.to_a
  end

  def unread_mentions_count(user)
    @unread_mentions_count ||= user.notifications.mention.unread.count
  end
end
