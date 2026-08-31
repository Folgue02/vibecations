# People: everyone you can talk to, in one list.
#
# Friends and Messages used to be two pages — on a phone, two half-empty
# screens, and the one that listed conversations had no way to start one. They
# were briefly two *groups* on one page, which was worse: anyone you had
# messaged appeared twice, and the reader had to work out the difference.
#
# So it is one list (see PeopleList): tapping anyone starts talking to them.
class PeopleController < ApplicationController
  def index
    @people = PeopleList.for(current_user)
  end
end
