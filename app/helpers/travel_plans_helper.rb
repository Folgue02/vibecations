module TravelPlansHelper
  # A leg with no journey means different things on each side: no arrival is
  # "already there", no departure is "staying on". One shared vocabulary so the
  # boarding pass, the members rail and the form can't drift apart.
  NOT_TRAVELLING_LABEL = { arrival: "Already there", departure: "Not leaving" }.freeze

  # The state switch's own label. Not "Arrival"/"Departure" — that's the heading
  # directly above it, and a field labelled the same as its section says nothing.
  LEG_LABEL = { arrival: "Getting there", departure: "Getting back" }.freeze

  # How someone travels. +word+ is what the card shows with no number ("Flight"
  # rather than an empty box); +field+ is what the form calls the number, so a
  # driver is never asked for a flight code. A car has no number to give, so its
  # +field+ is nil and the input is never offered.
  Mode = Struct.new(:key, :icon, :verb, :word, :field, :hint, :example, keyword_init: true)

  MODES = [
    Mode.new(key: "plane", icon: :plane, verb: "Fly", word: "Flight", field: "Flight number",
             example: "e.g. TP1234",
             hint: "So people can track it, or spot that they're on the same one."),
    Mode.new(key: "train", icon: :train, verb: "Train", word: "Train", field: "Train number",
             example: "e.g. AVE 3142",
             hint: "Others can match journeys, or find you on the platform."),
    Mode.new(key: "bus", icon: :bus, verb: "Bus", word: "Bus", field: "Service",
             example: "e.g. FlixBus 412", hint: "The line or service, if it has one."),
    Mode.new(key: "ferry", icon: :ferry, verb: "Ferry", word: "Ferry", field: "Sailing",
             example: "e.g. 09:30 Algeciras", hint: "Whatever identifies the crossing."),
    Mode.new(key: "car", icon: :car, verb: "Drive", word: "Driving", field: nil,
             example: nil, hint: nil)
  ].freeze

  MODES_BY_KEY = MODES.index_by(&:key).freeze

  # The panel exists to say who to expect and when, so people with a journey
  # come first, soonest first. Someone who lives there — "already there" — has
  # nothing to expect and goes last, however early an empty arrival_on sorts in
  # SQL (NULLs lead, which put exactly the wrong people at the top).
  def travel_plans_in_order(plans)
    far_off = Date.new(9999, 12, 31)
    plans.sort_by do |plan|
      [ plan.pass? ? 0 : 1,
        plan.arrival_on || plan.departure_on || far_off,
        plan.user.display_name.to_s.downcase ]
    end
  end

  def travel_mode(key) = MODES_BY_KEY[key.to_s]

  # What the mode chip says. Mode and number ride together, so an unfilled number
  # degrades to a plain word instead of an empty slot — and a leg whose mode was
  # never given has no chip at all rather than a fabricated "Flight".
  def travel_mode_chip(plan, leg)
    mode = travel_mode(plan.public_send(:"#{leg}_mode"))
    return nil if mode.nil?

    reference = plan.public_send(:"#{leg}_reference")
    { icon: mode.icon, text: reference.present? ? "#{mode.word} #{reference}" : mode.word,
      live: reference.present? }
  end

  # The dashed invitation next to an unfilled chip, shown to the owner only. Nil
  # when there's nothing to invite: no mode chosen yet, or a mode with no number.
  def travel_reference_prompt(plan, leg)
    mode = travel_mode(plan.public_send(:"#{leg}_mode"))
    return nil if mode.nil? || mode.field.nil?
    return nil if plan.public_send(:"#{leg}_reference").present?

    mode.field.downcase
  end

  # The members rail's one-line summary — one short sentence about a person, not
  # two half-filled fields. The rail's job is "when do we expect them", so the
  # arrival leads and the departure only speaks up when the arrival has no date
  # to give. The reference is deliberately absent: the rail gives this line about
  # 190px, and the number lives on the card, one click away.
  def travel_member_line(plan)
    return nil if plan.nil? || !plan.answered?

    if plan.arrival?
      on = plan.arrival_on.strftime("%a, %b %-d")
      plan.arrival_time ? "Arrives #{on} · #{plan.arrival_time.strftime('%H:%M')}" : "Arrives #{on}"
    elsif plan.arrival_not_travelling?
      resident_line(plan)
    elsif plan.departure?
      "Leaves #{plan.departure_on.strftime('%a, %b %-d')} · no arrival yet"
    else
      "Not leaving · no arrival yet"
    end
  end

  # Which icon stands for the person's situation at row scale. Deliberately two,
  # not the four the design drew: "already there" and "not leaving" are already
  # told apart by their words, and an ∞ glyph reads as *staying* to nobody.
  def travel_member_icon(plan)
    staying = plan && !plan.arrival? &&
              (plan.arrival_not_travelling? || plan.departure_not_travelling?)
    staying ? :home : :plane
  end

  # What the card says when there is no pass to draw — neither leg is a journey,
  # so the boarding-pass metaphor has nothing to carry. Three quite different
  # situations collapse to one row, and only the silent one gets a call to action.
  def travel_row(plan, you:)
    if plan.arrival_not_travelling? && plan.departure_not_travelling?
      { icon: :home, answered: true,
        title: "Here the whole time — no travel either way",
        body: plan.arrival_note.presence || plan.departure_note.presence ||
              "Nothing to arrange either way." }
    elsif plan.arrival_not_travelling?
      { icon: :home, answered: true,
        title: "Already there — #{you ? "you haven't" : "hasn't"} said when #{you ? 'you' : 'they'} leave",
        body: plan.arrival_note.presence || "No arrival to record.",
        cta: ("Add the other half" if you) }
    elsif plan.departure_not_travelling?
      { icon: :home, answered: true,
        title: "Not leaving — #{you ? "you haven't" : "hasn't"} said when #{you ? 'you' : 'they'} arrive",
        body: plan.departure_note.presence || "No departure to record.",
        cta: ("Add the other half" if you) }
    else
      { icon: :plane, answered: false,
        title: you ? "You haven't shared your travel yet" : "Hasn't shared travel yet",
        body: you ? "A date each way is enough — time, place and number are optional." :
                    "Nobody knows when to expect them.",
        cta: ("Add yours" if you) }
    end
  end

  # What a leg with nothing on it says. The owner is asked; everyone else is told.
  def travel_blank_text(leg, you:)
    return "Not shared yet" unless you

    leg == :arrival ? "You haven't said how you get there" : "You haven't said when you leave"
  end

  private

  def resident_line(plan)
    return "Here the whole time" if plan.departure_not_travelling?
    return "Already there · leaves #{plan.departure_on.strftime('%a, %b %-d')}" if plan.departure?

    "Already there"
  end
end
