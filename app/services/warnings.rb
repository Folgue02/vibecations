# A generic, reusable collector for light, informational warnings about a
# subject. Subclass it and declare checks with a category tag; each check
# receives the subject and returns a message string (or an array of them, or
# nil for "nothing wrong"). Warnings are exposed flat or grouped by category so
# a UI can list them. Reuse for any subject — see VacationWarnings.
#
#   class OrderWarnings < Warnings
#     check(:shipping) { |order| "No address on file." if order.address.blank? }
#   end
class Warnings
  Warning = Data.define(:category, :message)

  def self.checks
    @checks ||= []
  end

  def self.check(category, &block)
    checks << [ category, block ]
  end

  def initialize(subject)
    @subject = subject
  end

  def all
    @all ||= self.class.checks.flat_map do |category, block|
      Array(block.call(@subject)).compact.map { |message| Warning.new(category, message) }
    end
  end

  def any? = all.any?
  def count = all.size
  def by_category = all.group_by(&:category)
end
