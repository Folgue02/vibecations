# Seeds a small, idempotent demo dataset for local development: three users who
# are friends, a vacation with a member, and a couple of events. Safe to run
# repeatedly. Skipped in production to avoid creating demo accounts there.
if Rails.env.production?
  puts "Skipping demo seeds in production."
  return
end

PASSWORD = "password123".freeze

alice = User.find_or_create_by!(email: "alice@example.com") { |u| u.password = PASSWORD }
bob   = User.find_or_create_by!(email: "bob@example.com")   { |u| u.password = PASSWORD }
carol = User.find_or_create_by!(email: "carol@example.com") { |u| u.password = PASSWORD }

# Alice is friends with both Bob and Carol.
[ bob, carol ].each do |friend|
  next if alice.friendship_with(friend)

  Friendship.create!(user: alice, friend: friend, status: :accepted)
end

vacation = Vacation.find_or_create_by!(name: "Summer in Lisbon", author: alice) do |v|
  v.description = "A week exploring Lisbon: food, viewpoints and beach day trips."
  v.start_date = Date.new(2026, 8, 10)
  v.end_date = Date.new(2026, 8, 17)
end

vacation.memberships.find_or_create_by!(user: bob)

[
  { name: "Belém Tower", kind: :place, location: "Belém", expected_price: 8.00,
    all_day: true, starts_at: Time.zone.local(2026, 8, 11) },
  { name: "Tram 28 ride", kind: :activity, location: "Lisbon", expected_price: 3.00,
    starts_at: Time.zone.local(2026, 8, 12, 15, 0), ends_at: Time.zone.local(2026, 8, 12, 17, 0) },
  { name: "Day trip to Sintra", kind: :activity, location: "Sintra", expected_price: 40.00,
    all_day: true, starts_at: Time.zone.local(2026, 8, 13), ends_at: Time.zone.local(2026, 8, 14) }
].each do |attrs|
  vacation.events.find_or_create_by!(name: attrs[:name]) do |e|
    e.assign_attributes(attrs.except(:name))
  end
end

puts "Seeded #{User.count} users and #{Vacation.count} vacation(s)."
puts "Sign in with alice@example.com / #{PASSWORD}"
