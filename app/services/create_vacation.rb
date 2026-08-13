# Creates a vacation for +author+ and, in the same transaction, invites the
# selected friends as tourists (pending invitations they must accept). Only
# users who are actually friends with the author can be invited, so a tampered
# id list can't leak strangers into a trip. Returns the vacation (persisted on
# success, with errors otherwise).
class CreateVacation
  def self.call(...)
    new(...).call
  end

  def initialize(author:, attributes:, member_ids: [], status: :planning)
    @author = author
    @attributes = attributes
    @member_ids = Array(member_ids).map(&:to_s)
    @status = status
  end

  def call
    vacation = @author.vacations.build(@attributes)
    vacation.status = @status

    ActiveRecord::Base.transaction do
      vacation.save!
      eligible_member_ids(vacation).each do |friend_id|
        vacation.memberships.create!(user_id: friend_id, invited_by: @author, status: :pending, role: :tourist)
      end
    end

    vacation
  rescue ActiveRecord::RecordInvalid
    vacation
  end

  private

  # Intersect the requested ids with the author's real friends.
  def eligible_member_ids(vacation)
    return [] if @member_ids.empty?

    @author.friends.where(id: @member_ids).pluck(:id).map(&:to_s)
  end
end
