module MessagesHelper
  # Any mention marker, and its exploded parts. Sigils: @ user, # event, $ stay.
  MENTION_MARKER = /([@#$]\[(?:user|event|stay):\d+\])/
  MENTION_PARTS = /\A([@#$])\[(user|event|stay):(\d+)\]\z/
  TYPE_BY_KEY = { "user" => "User", "event" => "Event", "stay" => "Stay" }.freeze

  # A message body as plain text, for a preview that already sits inside a link
  # (Home's chat teaser): mention markers become their labels, never anchors —
  # an <a> inside an <a> is invalid and the inner one would swallow the click.
  def message_preview(message)
    refs = message.message_references.index_by { |r| [ r.referenceable_type, r.referenceable_id ] }
    message.body.to_s.split(MENTION_MARKER).map { |part| mention_plain(part, refs) }.join
  end

  # Candidates for the inline mention picker, as plain hashes the Stimulus
  # controller reads. People (@) carry their friend code + avatar so duplicate
  # names can be told apart; in a vacation channel, the trip's events (#) and
  # stays ($) are offered too (DMs have no trip).
  def mention_candidates(conversation)
    people = conversation.participants.map do |u|
      { sigil: "@", label: u.display_name, code: u.friend_code,
        avatar: (rails_blob_path(u.avatar, only_path: true) if u.avatar.attached?),
        initial: u.display_name.to_s.first.to_s.upcase }
    end
    return people unless conversation.vacation

    events = conversation.vacation.events.map { |e| { sigil: "#", label: e.name } }
    stays = conversation.vacation.stays.map { |s| { sigil: "$", label: s.name } }
    people + events + stays
  end

  # Everything the client needs to group a message row and place day dividers.
  # Grouping can't be decided at render time — a message is rendered once and
  # broadcast to everyone, and rows arrive one at a time — so the row carries its
  # sender, its calendar day and that day's label.
  #
  # Both are **absolute**, and deliberately so. The day key is resolved in the
  # app's zone here because the browser must never derive a message's day from
  # its own clock. The label is absolute because markup is cached in a page that
  # can outlive the day it was rendered on: a relative "Today" baked at 23:59 is
  # a lie at 00:01, and "load earlier" would then stamp it above what has become
  # yesterday. message_group_controller upgrades the wording to "Today" /
  # "Yesterday" when the key matches the reader's own date, and redoes it on
  # every pass.
  def message_row_data(message)
    day = message.created_at.to_date
    { "data-msg-sender" => (message.system? ? "system" : message.user_id.to_s),
      "data-msg-day" => day.iso8601,
      "data-msg-day-label" => day_divider_label(day) }
  end

  # "Monday, Aug 17" / "Aug 17, 2025" — never relative. See above.
  def day_divider_label(day)
    day.year == Date.current.year ? day.strftime("%A, %b %-d") : day.strftime("%b %-d, %Y")
  end

  # Renders a message body, turning mention markers into chips and HTML-escaping
  # everything else. User mentions are plain highlighted chips; event/stay
  # mentions deep-link to their tab on the trip page. A reference whose target no
  # longer exists (or is missing) renders as a muted "broken" chip.
  def message_body_html(message)
    refs = message.message_references.index_by { |r| [ r.referenceable_type, r.referenceable_id ] }
    parts = message.body.to_s.split(MENTION_MARKER)
    safe_join(parts.map { |part| mention_fragment(part, refs) })
  end

  private

  def mention_plain(part, refs)
    match = part.match(MENTION_PARTS)
    return part unless match

    sigil, key, id = match[1], match[2], match[3].to_i
    ref = refs[[ TYPE_BY_KEY[key], id ]]
    return part if ref.nil? # marker-shaped text, not a mention — see mention_fragment

    target = ref.referenceable
    return "#{sigil}#{broken_label(ref)}" if target.nil?

    "#{sigil}#{key == 'user' ? target.display_name : target.name}"
  end

  # What a chip says once its target is gone: the name remembered when the
  # reference was made. References written before that was stored (and markers
  # with no reference row at all) fall back to "unknown". tag.span/safe_join
  # escape it — it is user-supplied text.
  def broken_label(ref)
    ref&.label.presence || "unknown"
  end

  def mention_fragment(part, refs)
    match = part.match(MENTION_PARTS)
    return part unless match # non-safe string → safe_join escapes it

    sigil, key, id = match[1], match[2], match[3].to_i
    ref = refs[[ TYPE_BY_KEY[key], id ]]
    # No reference row means this was never a mention — it's marker-shaped text
    # that arrived some other way, e.g. a stay literally named "$[stay:12]" being
    # quoted into a removal line. Render it as what it is. Only a *resolved*
    # reference whose target is gone gets the remembered-name chip.
    return part if ref.nil?

    target = ref.referenceable
    return tag.span("#{sigil}#{broken_label(ref)}", class: "mention mention-broken") if target.nil?

    # Messages render inside the trip page's #chat frame, so these links need an
    # explicit target or Turbo tries to load the destination *into the chat frame*
    # and renders "Content missing". Events and stays open as the detail sheet
    # (they're only mentionable in trip conversations, so the reader is always a
    # participant); a profile is a full page, so it breaks out to the top.
    case key
    when "user"  then link_to("@#{target.display_name}", user_path(target), class: "mention",
                              title: "#{target.display_name} ##{target.friend_code}",
                              data: { turbo_frame: "_top" })
    when "event" then link_to("##{target.name}", event_path(target), class: "mention",
                              data: { turbo_frame: "modal" })
    when "stay"  then link_to("$#{target.name}", stay_path(target), class: "mention",
                              data: { turbo_frame: "modal" })
    end
  end
end
