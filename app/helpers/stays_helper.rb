module StaysHelper
  # The overlay spec (see shared/_modal_slot) for a stay's detail sheet.
  def stay_sheet_modal(stay)
    {
      tab: "stays",
      title: stay.name,
      partial: "stays/detail_compact", locals: { stay: stay },
      heading: { partial: "shared/sheet_heading", locals: {
        title: stay.name, glyph: icon(:home, classes: "h-5 w-5"), kind_line: stay_kind_line(stay),
        round: false, kind_token: "--kind-stay"
      } },
      footer: { partial: "stays/detail_actions", locals: { stay: stay } }
    }
  end

  # The overlay spec for the add/suggest form; a tourist's stay is a suggestion.
  def stay_form_modal(vacation, stay)
    suggesting = !vacation.manages_events?(current_user)
    {
      tab: "stays",
      title: suggesting ? "Suggest a place to stay" : "Add a place to stay",
      partial: "stays/new_body", locals: { vacation: vacation, stay: stay, suggesting: suggesting }
    }
  end

  # The overlay spec for the edit form.
  def stay_edit_modal(stay)
    { tab: "stays", title: "Edit stay", partial: "stays/form", locals: { vacation: stay.vacation, stay: stay } }
  end

  # The detail sheet's small-caps kind line for a stay: what it is, plus the
  # nights it covers — the thing that defines a stay.
  def stay_kind_line(stay)
    "Stay · #{stay.start_date.strftime('%b %-d')} → #{stay.end_date.strftime('%b %-d')} · #{pluralize(stay.nights, 'night')}"
  end

  # The facts a sparse stay is still missing, as chip labels for
  # shared/_sheet_add_chips. Each chip only opens the stay's edit form. Dates
  # aren't listed: a stay can't exist without them (they're validated).
  def stay_missing_facts(stay)
    labels = []
    labels << "Location" if stay.address.blank? && !stay.located?
    labels << "Price" if stay.price.blank?
    labels << "Notes" if stay.description.blank?
    labels << "Photos" if stay.main_photo.blank?
    labels
  end

  # The stay's dates split for the sheet's facts card: a main line carrying the
  # weekdays and the year the kind line leaves out, and a muted sub-line.
  def stay_schedule_lines(stay)
    {
      main: "#{stay.start_date.strftime('%a, %b %-d')} → #{stay.end_date.strftime('%a, %b %-d, %Y')}",
      sub: "Check-in → check-out · #{pluralize(stay.nights, 'night')}"
    }
  end
end
