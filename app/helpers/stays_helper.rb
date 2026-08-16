module StaysHelper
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
