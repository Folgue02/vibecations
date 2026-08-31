import { Controller } from "@hotwired/stimulus"

// You cannot leave before you got there.
//
// The two legs are independent — "already there, flying home on the 8th" is an
// ordinary answer — so this only constrains the pickers when *both* dates are in
// play. It lives on the form rather than on a leg because a leg cannot see the
// other one; the server enforces the same rule regardless (TravelPlan).
export default class extends Controller {
  static targets = [ "arrival", "departure" ]

  connect() {
    this.sync()
  }

  sync() {
    if (!this.hasArrivalTarget || !this.hasDepartureTarget) return

    // Only a floor on the departure, never a ceiling on the arrival: capping the
    // arrival by a departure already typed makes the *first* field you fill
    // refuse dates, which reads as the picker being broken.
    const arrival = this.arrivalTarget.value
    if (arrival) this.departureTarget.min = arrival
    else this.departureTarget.removeAttribute("min")
  }
}
