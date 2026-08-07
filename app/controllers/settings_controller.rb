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

  # Profile section — everything shown on your public profile.
  def profile
  end

  def update_profile
    if current_user.update(profile_params)
      redirect_to profile_settings_path, notice: "Profile updated."
    else
      render :profile, status: :unprocessable_entity
    end
  end

  # Account section — friend code and privacy.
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

  def profile_params
    params.require(:user).permit(:nickname, :avatar, :bio, preferences: [])
  end

  def account_params
    params.require(:user).permit(:accepts_friend_requests)
  end
end
