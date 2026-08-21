# Turns typed mentions into canonical markers by matching the text against a set
# of candidates. Three sigils are understood: `@` people, `#` events, `$` stays.
#
#   @[user:ID]   #[event:ID]   $[stay:ID]
#
# People can be mentioned two ways:
#   - Explicitly, via the inline picker, which inserts a self-delimiting token
#     carrying the friend code: `<@Display Name!12345>`. This resolves by code,
#     so duplicate display names are never ambiguous.
#   - By hand, as a bare `@Name`. This resolves by longest-matching the name, but
#     only when it's unambiguous — if two people share that name, it resolves to
#     nobody (the picker is the way to disambiguate).
#
# Candidates are plain hashes so the parser stays decoupled from the models:
#
#   entries = [{ sigil: "@", type: "User", id: 2, label: "Bob", code: "12345" }, ...]
#   MentionParser.new(entries).rewrite("hi <@Bob!12345>")
#   # => ["hi @[user:2]", [{ type: "User", id: 2, label: "Bob" }]]
#
# An entry may carry a `snapshot:` — what to *remember* for this reference, which
# is not always what the reader typed. A person is matched on their display name
# (which may be their email) but remembered by their public name, because a
# remembered label outlives the account and the email is never shown publicly.
class MentionParser
  SIGILS = %w[@ # $].freeze
  MARKER_KEY = { "User" => "user", "Event" => "event", "Stay" => "stay" }.freeze
  SIGIL_BY_TYPE = { "User" => "@", "Event" => "#", "Stay" => "$" }.freeze
  # <@Display Name!12345> — an explicit, code-bearing user mention from the picker.
  EXPLICIT_USER = /\A<@(?<name>[^>\n]*?)!(?<code>\d+)>/

  # The canonical marker for a record — the same token rewrite/1 produces for a
  # typed mention. Lets a caller that already knows its subject (SystemMessage)
  # compose a reference without going through the text matcher.
  def self.marker_for(record)
    type = record.class.name
    "#{SIGIL_BY_TYPE.fetch(type)}[#{MARKER_KEY.fetch(type)}:#{record.id}]"
  end

  def initialize(entries)
    entries = entries.to_a.reject { |e| e[:label].blank? }
    @by_length = entries.sort_by { |e| -e[:label].length }
    @by_code = entries.select { |e| e[:type] == "User" && e[:code].present? }
                      .index_by { |e| e[:code].to_s }
  end

  # Returns [rewritten_body, references] where references is an array of
  # { type:, id:, label: } hashes (deduplicated), in first-seen order. The label
  # is the name matched against — MessageReference keeps it so a chip whose
  # target is later deleted can still name what it pointed at.
  def rewrite(text)
    refs = []
    result = +""
    i = 0
    while i < text.length
      if text[i] == "<" && (m = EXPLICIT_USER.match(text[i..]))
        i += consume_explicit(m, result, refs)
        next
      end

      char = text[i]
      if SIGILS.include?(char) && (i.zero? || !word_char?(text[i - 1]))
        entry = match_at(text, char, i + 1)
        if entry
          append(entry, result, refs)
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

  # Handle an explicit <@name!code> token. Resolves by code; an unknown code
  # (e.g. the person left the trip) is left verbatim rather than risk matching a
  # namesake. Returns how many characters of the token were consumed.
  def consume_explicit(match, result, refs)
    entry = @by_code[match[:code]]
    if entry
      append(entry, result, refs)
    else
      result << match[0]
    end
    match[0].length
  end

  def append(entry, result, refs)
    result << marker(entry)
    refs << { type: entry[:type], id: entry[:id], label: entry[:snapshot] || entry[:label] }
  end

  # The candidate a bare `@Name` / `#Name` / `$Name` resolves to at +pos+: the
  # longest label of that sigil the text starts with, ending on a word boundary.
  # nil when nothing matches, or when the longest match is a name shared by more
  # than one candidate (ambiguous — resolve to nobody).
  def match_at(text, sigil, pos)
    rest = text[pos..].to_s
    matches = @by_length.select do |entry|
      entry[:sigil] == sigil &&
        rest.downcase.start_with?(entry[:label].downcase) &&
        boundary_after?(rest, entry[:label].length)
    end
    return nil if matches.empty?

    longest = matches.first[:label].length # @by_length is sorted longest-first
    top = matches.select { |e| e[:label].length == longest }
    top.map { |e| e[:id] }.uniq.size == 1 ? top.first : nil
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
