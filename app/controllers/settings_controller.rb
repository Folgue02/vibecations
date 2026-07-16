class SettingsController < ApplicationController
  def show
    @themes = User::THEMES
  end

  def update
    if current_user.update(settings_params)
      redirect_to settings_path, notice: "Theme updated."
    else
      @themes = User::THEMES
      render :show, status: :unprocessable_entity
    end
  end

  private

  def settings_params
    params.require(:user).permit(:theme)
  end
end
