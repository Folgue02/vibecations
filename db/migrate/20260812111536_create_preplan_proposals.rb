class CreatePreplanProposals < ActiveRecord::Migration[8.1]
  def change
    create_table :date_proposals do |t|
      t.references :vacation, null: false, foreign_key: true
      t.references :proposed_by, null: false, foreign_key: { to_table: :users }
      t.date :start_date, null: false
      t.date :end_date, null: false
      t.string :note # optional short "why these dates" from the proposer
      t.timestamps
      # One date proposal per person per trip (their own, editable) option.
      t.index [ :vacation_id, :proposed_by_id ], unique: true, name: "index_one_date_proposal_per_user"
    end

    create_table :visions do |t|
      t.references :vacation, null: false, foreign_key: true
      t.references :proposed_by, null: false, foreign_key: { to_table: :users }
      t.text :body, null: false
      t.timestamps
      t.index [ :vacation_id, :proposed_by_id ], unique: true, name: "index_one_vision_per_user"
    end

    create_table :votes do |t|
      t.references :user, null: false, foreign_key: true
      t.references :vacation, null: false, foreign_key: true
      t.references :votable, polymorphic: true, null: false
      t.timestamps
    end

    # Single-choice: at most one vote per person per proposal kind, per trip
    # (one on dates, one on visions). Re-voting replaces the existing one.
    add_index :votes, [ :user_id, :vacation_id, :votable_type ], unique: true,
              name: "index_votes_single_choice"
  end
end
