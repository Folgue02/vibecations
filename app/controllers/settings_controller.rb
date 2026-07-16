class SettingsController < ApplicationController
  # Appearance (theme) section
  def show
    @themes = User::THEMES
  end

  def update
    if current_user.update(theme_params)
      redirect_to settings_path, notice: "Theme updated."
    else
      @themes = User::THEMES
      render :show, status: :unprocessable_entity
    end
  end

  # Account section
  def account
  end

  def update_account
    if current_user.update(account_params)
      redirect_to account_settings_path, notice: "Account updated."
    else
      render :account, status: :unprocessable_entity
    end
  end

  private

  def theme_params
    params.require(:user).permit(:theme)
  end

  def account_params
    params.require(:user).permit(:avatar, :accepts_friend_requests)
  end
end
