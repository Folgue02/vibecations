# Turns typed mentions into canonical markers by longest-matching the text after
# a sigil against a set of candidates (case-insensitive). There is no reliance on
# autocomplete — people may type the name by hand — so matching happens here, at
# post time. Three sigils are understood: `@` people, `#` events, `$` stays.
#
#   @[user:ID]   #[event:ID]   $[stay:ID]
#
# Candidates are plain hashes so the parser stays decoupled from the models:
#
#   entries = [{ sigil: "@", type: "User", id: 2, label: "Bob the Builder" }, ...]
#   MentionParser.new(entries).rewrite("hi @Bob the Builder!")
#   # => ["hi @[user:2]!", [{ type: "User", id: 2 }]]
class MentionParser
  SIGILS = %w[@ # $].freeze
  MARKER_KEY = { "User" => "user", "Event" => "event", "Stay" => "stay" }.freeze

  def initialize(entries)
    @by_length = entries.to_a
                        .reject { |e| e[:label].blank? }
                        .sort_by { |e| -e[:label].length }
  end

  # Returns [rewritten_body, references] where references is an array of
  # { type:, id: } hashes (deduplicated), in first-seen order.
  def rewrite(text)
    refs = []
    result = +""
    i = 0
    while i < text.length
      char = text[i]
      if SIGILS.include?(char) && (i.zero? || !word_char?(text[i - 1]))
        entry = match_at(text, char, i + 1)
        if entry
          result << marker(entry)
          refs << { type: entry[:type], id: entry[:id] }
          i += 1 + entry[:label].length
          next
        end
      end
      result << char
      i += 1
    end
    [ result, refs.uniq ]
  end

  private

  # The longest candidate of the given +sigil+ whose label the text (from +pos+)
  # starts with, ending on a word boundary. nil if none.
  def match_at(text, sigil, pos)
    rest = text[pos..].to_s
    @by_length.find do |entry|
      entry[:sigil] == sigil &&
        rest.downcase.start_with?(entry[:label].downcase) &&
        boundary_after?(rest, entry[:label].length)
    end
  end

  def marker(entry)
    "#{entry[:sigil]}[#{MARKER_KEY.fetch(entry[:type])}:#{entry[:id]}]"
  end

  def boundary_after?(rest, len)
    nextc = rest[len]
    nextc.nil? || !word_char?(nextc)
  end

  def word_char?(char)
    char.match?(/[A-Za-z0-9_]/)
  end
end
