class AddSettingsToVacations < ActiveRecord::Migration[8.1]
  def change
    # Trip-level preferences that alter how the modules behave. anonymous_pledges
    # already exists; these join it.
    add_column :vacations, :lock_finances_when_started, :boolean, null: false, default: true
    add_column :vacations, :lock_itinerary_when_started, :boolean, null: false, default: false
    add_column :vacations, :allow_suggestions, :boolean, null: false, default: true
    add_column :vacations, :reactions_enabled, :boolean, null: false, default: true
    # invite_policy: 0 author_only, 1 guides (author + guides), 2 everyone.
    add_column :vacations, :invite_policy, :integer, null: false, default: 1
    add_column :vacations, :guides_manage_lifecycle, :boolean, null: false, default: true
    add_column :vacations, :guides_appoint_guides, :boolean, null: false, default: false
  end
end
