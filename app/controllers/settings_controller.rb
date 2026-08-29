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

  # Notifications section — what you're willing to be interrupted for. The
  # browser permission itself is not stored here: it belongs to the device (see
  # PushSubscription).
  def notifications
  end

  def update_notifications
    if current_user.update(notification_params)
      redirect_to notifications_settings_path, notice: "Notification settings saved."
    else
      render :notifications, status: :unprocessable_entity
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

  # "What you can do" on trip Home is teaching, and once you've learnt it you
  # can switch it off everywhere at once. Two callers: the checkbox on the
  # Appearance page, and the dismiss button on the guidance card itself — which
  # is why this answers with redirect_back rather than a fixed destination.
  def update_tips
    current_user.update(tips_params)
    notice = current_user.hide_trip_tips? ? "Tips hidden on all your trips." : "Tips are back on."
    redirect_back fallback_location: settings_path, notice: notice
  end

  private

  def tips_params
    params.require(:user).permit(:hide_trip_tips)
  end

  def theme_params
    params.require(:user).permit(:theme)
  end

  def profile_params
    params.require(:user).permit(:nickname, :avatar, :bio, preferences: [])
  end

  def notification_params
    params.require(:user).permit(:push_on_mention, :push_on_direct_message,
                                :push_on_invitation, :push_on_friend_request)
  end

  def account_params
    params.require(:user).permit(:accepts_friend_requests)
  end
end
