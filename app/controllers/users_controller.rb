class UsersController < ApplicationController
  # A profile is viewable by any signed-in user; what's shown depends on the
  # viewer's relationship (see ProfilePresenter). Addressed by friend code.
  def show
    @user = User.find_by!(friend_code: params[:friend_code])
    @profile = ProfilePresenter.new(@user, current_user)
  end
end
