module MessagesHelper
  MENTION_MARKER = /(@\[user:\d+\])/
  MENTION_ID = /\A@\[user:(\d+)\]\z/

  # Renders a message body, turning @[user:ID] markers into mention chips and
  # HTML-escaping everything else. A reference whose target no longer exists (or
  # is missing) renders as a muted "broken" chip.
  def message_body_html(message)
    users = message.message_references
                   .select { |r| r.referenceable_type == "User" }
                   .index_by(&:referenceable_id)

    parts = message.body.to_s.split(MENTION_MARKER)
    safe_join(parts.map { |part| mention_fragment(part, users) })
  end

  private

  def mention_fragment(part, users)
    if (id = part[MENTION_ID, 1])
      user = users[id.to_i]&.referenceable
      if user
        tag.span "@#{user.display_name}", class: "mention"
      else
        tag.span "@unknown", class: "mention mention-broken"
      end
    else
      part # non-safe string → safe_join escapes it
    end
  end
end
