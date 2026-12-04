require "securerandom"

class SessionsController < ApplicationController
  def new
    if logged_in?
      redirect_to root_path
      return
    end

    @enabled_providers = Auth::OauthClient.enabled_providers
  end

  def authorize
    provider = params[:provider].to_s
    unless Auth::OauthClient.supported?(provider)
      redirect_to login_path, alert: "Unsupported sign-in provider."
      return
    end

    unless Auth::OauthClient.configured?(provider)
      if Rails.env.development?
        user = dev_fallback_user_for(provider)
        session[:user_id] = user.id
        redirect_to root_path, notice: "Signed in as @#{user.handle} (dev mode — set #{provider.upcase}_CLIENT_ID for real #{Auth::OauthClient.label_for(provider)} OAuth)."
      else
        redirect_to login_path, alert: "#{Auth::OauthClient.label_for(provider)} sign-in is not configured yet."
      end
      return
    end

    state = SecureRandom.hex(24)
    session[:oauth_state] = state
    session[:oauth_provider] = provider

    url = Auth::OauthClient.authorize_url(
      provider: provider,
      redirect_uri: auth_callback_url(provider: provider),
      state: state
    )
    redirect_to url, allow_other_host: true
  end

  def callback
    provider = params[:provider].to_s
    unless Auth::OauthClient.supported?(provider)
      redirect_to login_path, alert: "Unsupported sign-in provider."
      return
    end

    expected_state = session.delete(:oauth_state)
    expected_provider = session.delete(:oauth_provider)

    if params[:error].present? || params[:code].blank?
      redirect_to login_path, alert: "#{Auth::OauthClient.label_for(provider)} sign-in was cancelled."
      return
    end

    unless valid_oauth_state?(expected_state, params[:state]) && (expected_provider.blank? || expected_provider == provider)
      redirect_to login_path, alert: "Sign-in session expired or was invalid. Please try again."
      return
    end

    profile = Auth::OauthClient.exchange_code!(
      provider: provider,
      code: params[:code],
      redirect_uri: auth_callback_url(provider: provider)
    )
    user = Auth::SignInService.call!(**profile)

    session[:user_id] = user.id
    DiscordRoleSyncService.sync_user!(user) if user.discord_linked?
    redirect_to root_path, notice: "Welcome, @#{user.handle}!"
  rescue Auth::OauthClient::AuthError, StandardError => e
    Rails.logger.error("#{provider} OAuth error: #{e.message}")
    redirect_to login_path, alert: "#{Auth::OauthClient.label_for(provider)} sign-in failed."
  end

  def dev_login
    raise ActionController::RoutingError, "Not Found" unless Rails.env.development? || Rails.env.test?

    user = User.find(params[:user_id])
    session[:user_id] = user.id
    redirect_back fallback_location: root_path, notice: "Switched to @#{user.handle} (dev mode)."
  end

  def destroy
    session.delete(:user_id)
    redirect_to root_path, notice: "Signed out."
  end

  private

  def valid_oauth_state?(expected, actual)
    return false if expected.blank? || actual.blank?
    return false unless expected.bytesize == actual.to_s.bytesize

    ActiveSupport::SecurityUtils.secure_compare(expected, actual.to_s)
  end

  def dev_fallback_user_for(provider)
    if provider == "github"
      Auth::SignInService.call!(
        provider: "github",
        uid: "dev-github-1",
        handle: "octocat",
        avatar_url: nil
      )
    else
      User.where.not(discord_id: nil).first || Auth::SignInService.call!(
        provider: "discord",
        uid: "100001",
        handle: "mark",
        avatar_url: nil
      )
    end
  end
end
