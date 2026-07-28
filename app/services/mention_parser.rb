# Turns @name mentions typed in a message body into canonical markers
# (`@[user:ID]`) by longest-matching the text after each `@` against the
# conversation's participants (case-insensitive). There is no autocomplete —
# people type the name — so matching is done here, at post time.
#
#   MentionParser.new(participants).rewrite("hi @Bob the Builder!")
#   # => ["hi @[user:2]!", [2]]
class MentionParser
  def initialize(participants)
    @by_length = participants.to_a
                             .reject { |u| u.display_name.blank? }
                             .sort_by { |u| -u.display_name.length }
  end

  # Returns [rewritten_body, mentioned_user_ids].
  def rewrite(text)
    mentioned = []
    result = +""
    i = 0
    while i < text.length
      if text[i] == "@" && (i.zero? || !word_char?(text[i - 1]))
        user = match_at(text, i + 1)
        if user
          result << "@[user:#{user.id}]"
          mentioned << user.id
          i += 1 + user.display_name.length
          next
        end
      end
      result << text[i]
      i += 1
    end
    [ result, mentioned.uniq ]
  end

  private

  # The longest participant whose display name the text (from +pos+) starts with,
  # ending on a word boundary. nil if none.
  def match_at(text, pos)
    rest = text[pos..].to_s
    @by_length.find do |user|
      name = user.display_name
      rest.downcase.start_with?(name.downcase) && boundary_after?(rest, name.length)
    end
  end

  def boundary_after?(rest, len)
    nextc = rest[len]
    nextc.nil? || !word_char?(nextc)
  end

  def word_char?(char)
    char.match?(/[A-Za-z0-9_]/)
  end
end
