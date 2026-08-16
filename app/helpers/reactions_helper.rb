# View helpers for reactions on any reactable (events, stays). The reactable's
# class supplies the catalog (reaction_meta / reaction_keys_for); see Reactable.
module ReactionsHelper
  # The id of the detail sheet's reaction block. The toggle stream targets it so
  # reacting from inside the sheet refreshes the sheet too, not just the card
  # behind it; on any other page the target is simply absent and the stream is a
  # no-op.
  def sheet_reactions_id(reactable) = "sheet_reactions_#{dom_id(reactable)}"

  # The toggle endpoint for a given reactable.
  def react_path(reactable)
    reactable.is_a?(Event) ? react_event_path(reactable) : react_stay_path(reactable)
  end

  # A stack of up to +limit+ reactor avatars, with a "+N" tile for the rest.
  def reactor_avatars(users, limit: 4)
    shown = users.first(limit)
    overflow = users.size - shown.size
    tiles = shown.map do |u|
      link_to_profile(u, class: "block", title: u.display_name) do
        user_avatar(u, classes: "h-6 w-6 text-[10px] ring-1 ring-[color:var(--bg-base)]")
      end
    end
    if overflow.positive?
      tiles << content_tag(:span, "+#{overflow}",
        class: "h-6 w-6 rounded-lg grid place-items-center text-[10px] font-semibold theme-icon-tile ring-1 ring-[color:var(--bg-base)]")
    end
    safe_join(tiles)
  end

  # Reactions grouped by their specific type for the detail-page breakdown, only
  # for types that actually have votes, in catalog order (positives first). Each
  # entry is [key, meta, [reactors]]. Works off the loaded association, so
  # preload reactions: :user to avoid N+1.
  def reaction_breakdown(reactable)
    by_key = reactable.reactions.group_by(&:reaction)
    reactable.class.reaction_catalog.filter_map do |key, meta|
      reactors = by_key[key]&.map(&:user)
      [ key, meta, reactors ] if reactors.present?
    end
  end

  # How many people picked each reaction key, from the loaded association.
  def reaction_counts(reactable)
    reactable.reactions.each_with_object(Hash.new(0)) { |r, acc| acc[r.reaction] += 1 }
  end

  # A single toggle button for one reaction on a reactable, highlighted when the
  # current user has already picked it. Pass `count:` to show the tally inline
  # (the detail sheet's two-column picker does); `block: true` makes it a
  # full-width row rather than a pill that hugs its label.
  def reaction_chip_button(reactable, key, count: nil, block: false)
    meta = reactable.class.reaction_meta(key)
    active = reactable.reacted?(current_user, key)
    klass = "reaction-chip"
    klass += " reaction-chip-on-#{meta[:polarity] == :positive ? 'pos' : 'neg'}" if active
    klass += " reaction-chip-row flex w-full items-center gap-1.5 text-left" if block

    button_to react_path(reactable), params: { reaction: key }, title: meta[:label],
              class: klass, form_class: ("button_to w-full" if block),
              aria: { pressed: active, label: meta[:label] } do
      parts = [ meta[:emoji], " ", meta[:label] ]
      parts << content_tag(:span, count, class: "ml-auto pl-1 text-xs text-app-muted") if count&.positive?
      safe_join(parts)
    end
  end
end
