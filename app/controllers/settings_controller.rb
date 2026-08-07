class SettingsController < ApplicationController
  # Appearance (theme) section
  def show
    @themes = User::THEMES
  end

  # Theme is saved the instant an option is chosen (see theme_preview
  # controller). It's already applied client-side, so a successful save just
  # returns 204 — no re-render, no flash.
  def update
    if current_user.update(theme_params)
      head :no_content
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
    params.require(:user).permit(:nickname, :avatar, :accepts_friend_requests, :bio, preferences: [])
  end
end
