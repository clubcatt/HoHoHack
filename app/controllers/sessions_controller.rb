require "net/http"
require "json"

class SessionsController < ApplicationController
  def discord_authorize
    client_id = ENV["DISCORD_CLIENT_ID"]
    if client_id.blank?
      if Rails.env.development?
        user = User.first || User.create!(discord_id: "100001", handle: "mark", is_admin: true)
        session[:user_id] = user.id
        redirect_to root_path, notice: "Signed in as @#{user.handle} (dev mode — set DISCORD_CLIENT_ID for real Discord OAuth)."
      else
        redirect_to root_path, alert: "Discord OAuth is not configured yet."
      end
      return
    end

    query = URI.encode_www_form(
      client_id: client_id,
      redirect_uri: discord_callback_url,
      response_type: "code",
      scope: "identify"
    )
    redirect_to "https://discord.com/oauth2/authorize?#{query}", allow_other_host: true
  end

  def discord_callback
    code = params[:code]
    if code.blank?
      redirect_to root_path, alert: "Discord authorization was cancelled."
      return
    end

    token_uri = URI("https://discord.com/api/oauth2/token")
    token_res = Net::HTTP.post_form(token_uri, {
      client_id: ENV.fetch("DISCORD_CLIENT_ID"),
      client_secret: ENV.fetch("DISCORD_CLIENT_SECRET"),
      grant_type: "authorization_code",
      code: code,
      redirect_uri: discord_callback_url
    })

    token_data = JSON.parse(token_res.body)
    access_token = token_data["access_token"]

    if access_token.blank?
      redirect_to root_path, alert: "Could not authenticate with Discord."
      return
    end

    user_uri = URI("https://discord.com/api/users/@me")
    user_req = Net::HTTP::Get.new(user_uri)
    user_req["Authorization"] = "Bearer #{access_token}"

    user_res = Net::HTTP.start(user_uri.hostname, user_uri.port, use_ssl: true) do |http|
      http.request(user_req)
    end

    discord_user = JSON.parse(user_res.body)
    discord_id = discord_user["id"]
    handle = discord_user["username"]
    avatar_hash = discord_user["avatar"]
    avatar_url = avatar_hash ? "https://cdn.discordapp.com/avatars/#{discord_id}/#{avatar_hash}.png" : nil

    user = User.find_or_initialize_by(discord_id: discord_id)
    user.handle = handle
    user.avatar_url = avatar_url
    user.save!

    session[:user_id] = user.id
    DiscordRoleSyncService.sync_user!(user)
    redirect_to root_path, notice: "Welcome, @#{user.handle}!"
  rescue StandardError => e
    Rails.logger.error("Discord OAuth error: #{e.message}")
    redirect_to root_path, alert: "Discord sign-in failed."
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
end
