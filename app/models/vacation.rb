# A trip planned by its +author+, joined by member users, and filled with
# events (places to visit and activities).
class Vacation < ApplicationRecord
  belongs_to :author, class_name: "User"

  has_many :memberships, dependent: :destroy
  has_many :members, through: :memberships, source: :user
  has_many :events, dependent: :destroy

  has_one_attached :banner_photo

  validates :name, presence: true
  validates :start_date, presence: true
  validate :end_date_after_start_date

  # Everyone who can see and contribute to the vacation: the author plus members.
  def participants
    User.where(id: [ author_id, *member_ids ]).distinct
  end

  # True if +user+ is the author or a member.
  def participant?(user)
    return false if user.nil?

    author_id == user.id || members.exists?(user.id)
  end

  private

  def end_date_after_start_date
    return if end_date.blank? || start_date.blank?

    errors.add(:end_date, "must be on or after the start date") if end_date < start_date
  end
end
