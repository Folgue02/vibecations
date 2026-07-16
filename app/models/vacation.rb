# A trip planned by its +author+, joined by member users (via accepted
# memberships), and filled with events. Members hold a role (tourist/guide);
# the author outranks everyone. See #role_of and the permission predicates.
class Vacation < ApplicationRecord
  belongs_to :author, class_name: "User"

  has_many :memberships, dependent: :destroy
  has_many :accepted_memberships, -> { accepted }, class_name: "Membership", inverse_of: :vacation
  has_many :members, through: :accepted_memberships, source: :user
  has_many :events, dependent: :destroy

  has_one_attached :banner_photo

  validates :name, presence: true
  validates :start_date, presence: true
  validate :end_date_after_start_date

  # Everyone who can see the vacation: the author plus accepted members.
  def participants
    User.where(id: [ author_id, *member_ids ]).distinct
  end

  # The role +user+ holds here: :author, :guide, :tourist, or nil (outsider /
  # only invited). Only accepted memberships count.
  def role_of(user)
    return nil if user.nil?
    return :author if author_id == user.id

    accepted_memberships.find_by(user_id: user.id)&.role&.to_sym
  end

  def author?(user)
    user.present? && author_id == user.id
  end

  # Author or an accepted member of any role can view the vacation.
  def participant?(user)
    role_of(user).present?
  end

  # Author and guides may create/edit/remove events.
  def manages_events?(user)
    %i[author guide].include?(role_of(user))
  end

  # Author and guides may invite plain members (tourists). Only the author may
  # invite guides — enforced in the controller by the requested role.
  def can_add_members?(user)
    %i[author guide].include?(role_of(user))
  end

  # Editing the vacation, deleting it, inviting guides, and changing roles are
  # the author's alone.
  def can_administer?(user)
    author?(user)
  end

  private

  def end_date_after_start_date
    return if end_date.blank? || start_date.blank?

    errors.add(:end_date, "must be on or after the start date") if end_date < start_date
  end
end
