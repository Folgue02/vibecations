module MessagesHelper
  # Any mention marker, and its exploded parts. Sigils: @ user, # event, $ stay.
  MENTION_MARKER = /([@#$]\[(?:user|event|stay):\d+\])/
  MENTION_PARTS = /\A([@#$])\[(user|event|stay):(\d+)\]\z/
  TYPE_BY_KEY = { "user" => "User", "event" => "Event", "stay" => "Stay" }.freeze

  # Renders a message body, turning mention markers into chips and HTML-escaping
  # everything else. User mentions are plain highlighted chips; event/stay
  # mentions deep-link to their tab on the trip page. A reference whose target no
  # longer exists (or is missing) renders as a muted "broken" chip.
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

  def message_body_html(message)
    refs = message.message_references.index_by { |r| [ r.referenceable_type, r.referenceable_id ] }
    parts = message.body.to_s.split(MENTION_MARKER)
    safe_join(parts.map { |part| mention_fragment(part, refs) })
  end

  private

  def mention_fragment(part, refs)
    match = part.match(MENTION_PARTS)
    return part unless match # non-safe string → safe_join escapes it

    sigil, key, id = match[1], match[2], match[3].to_i
    target = refs[[ TYPE_BY_KEY[key], id ]]&.referenceable
    return tag.span("#{sigil}unknown", class: "mention mention-broken") if target.nil?

    case key
    when "user"  then tag.span("@#{target.display_name}", class: "mention", title: "#{target.display_name} ##{target.friend_code}")
    when "event" then link_to("##{target.name}", vacation_path(target.vacation, anchor: "events"), class: "mention")
    when "stay"  then link_to("$#{target.name}", vacation_path(target.vacation, anchor: "stays"), class: "mention")
    end
  end
end
