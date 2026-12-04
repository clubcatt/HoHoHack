require "net/http"
require "json"

module Auth
  class OauthClient
    class AuthError < StandardError; end

    USER_AGENT = "HoHoHack".freeze

    PROVIDERS = {
      "discord" => {
        label: "Discord",
        client_id_env: "DISCORD_CLIENT_ID",
        client_secret_env: "DISCORD_CLIENT_SECRET",
        authorize_url: "https://discord.com/oauth2/authorize",
        token_url: "https://discord.com/api/oauth2/token",
        profile_url: "https://discord.com/api/users/@me",
        scope: "identify",
        send_response_type: true,
        send_grant_type: true
      },
      "github" => {
        label: "GitHub",
        client_id_env: "GITHUB_CLIENT_ID",
        client_secret_env: "GITHUB_CLIENT_SECRET",
        authorize_url: "https://github.com/login/oauth/authorize",
        token_url: "https://github.com/login/oauth/access_token",
        profile_url: "https://api.github.com/user",
        scope: nil,
        send_response_type: false,
        send_grant_type: false
      }
    }.freeze

    def self.supported?(provider)
      PROVIDERS.key?(provider.to_s)
    end

    def self.label_for(provider)
      PROVIDERS.dig(provider.to_s, :label) || provider.to_s.titleize
    end

    def self.configured?(provider, env: ENV)
      config = PROVIDERS[provider.to_s]
      return false unless config

      env[config[:client_id_env]].present?
    end

    def self.enabled?(provider, env: ENV, env_name: Rails.env)
      return false unless supported?(provider)

      env_name == "development" || configured?(provider, env: env)
    end

    def self.enabled_providers(env: ENV, env_name: Rails.env)
      PROVIDERS.keys.select { |p| enabled?(p, env: env, env_name: env_name) }
    end

    def self.authorize_url(provider:, redirect_uri:, state:, env: ENV)
      config = fetch_config!(provider)
      client_id = env[config[:client_id_env]]
      raise AuthError, "#{config[:label]} OAuth is not configured." if client_id.blank?

      params = {
        client_id: client_id,
        redirect_uri: redirect_uri,
        state: state
      }
      params[:response_type] = "code" if config[:send_response_type]
      params[:scope] = config[:scope] if config[:scope].present?

      "#{config[:authorize_url]}?#{URI.encode_www_form(params)}"
    end

    def self.exchange_code!(provider:, code:, redirect_uri:, env: ENV, http_client: Net::HTTP)
      config = fetch_config!(provider)
      client_id = env[config[:client_id_env]]
      client_secret = env[config[:client_secret_env]]
      raise AuthError, "#{config[:label]} OAuth credentials are missing." if client_id.blank? || client_secret.blank?

      token_body = {
        client_id: client_id,
        client_secret: client_secret,
        code: code,
        redirect_uri: redirect_uri
      }
      token_body[:grant_type] = "authorization_code" if config[:send_grant_type]

      token_uri = URI(config[:token_url])
      token_req = Net::HTTP::Post.new(token_uri)
      token_req["Accept"] = "application/json"
      token_req["User-Agent"] = USER_AGENT
      token_req.set_form_data(token_body)

      token_res = perform_request(token_uri, token_req, http_client: http_client)
      token_data = parse_json!(token_res, "#{config[:label]} token exchange")
      access_token = token_data["access_token"]
      raise AuthError, "Could not authenticate with #{config[:label]}." if access_token.blank?

      profile_uri = URI(config[:profile_url])
      profile_req = Net::HTTP::Get.new(profile_uri)
      profile_req["Authorization"] = "Bearer #{access_token}"
      profile_req["Accept"] = "application/json"
      profile_req["User-Agent"] = USER_AGENT

      profile_res = perform_request(profile_uri, profile_req, http_client: http_client)
      profile_data = parse_json!(profile_res, "#{config[:label]} profile fetch")

      normalize_profile(provider.to_s, profile_data)
    end

    def self.fetch_config!(provider)
      PROVIDERS[provider.to_s] || raise(AuthError, "Unsupported sign-in provider.")
    end
    private_class_method :fetch_config!

    def self.perform_request(uri, req, http_client:)
      http_client.start(uri.hostname, uri.port, use_ssl: uri.scheme == "https") do |http|
        http.request(req)
      end
    end
    private_class_method :perform_request

    def self.parse_json!(res, context)
      unless res.code.to_i.between?(200, 299)
        raise AuthError, "#{context} failed with HTTP #{res.code}."
      end

      JSON.parse(res.body.to_s)
    rescue JSON::ParserError
      raise AuthError, "#{context} returned invalid JSON."
    end
    private_class_method :parse_json!

    def self.normalize_profile(provider, data)
      case provider
      when "discord"
        uid = data["id"].to_s.strip
        handle = data["username"].to_s.strip
        avatar_hash = data["avatar"].presence
        avatar_url = avatar_hash ? "https://cdn.discordapp.com/avatars/#{uid}/#{avatar_hash}.png" : nil
      when "github"
        uid = data["id"].to_s.strip
        handle = data["login"].to_s.strip
        avatar_url = data["avatar_url"].presence
      else
        raise AuthError, "Unsupported sign-in provider."
      end

      raise AuthError, "Incomplete profile returned from #{label_for(provider)}." if uid.blank? || handle.blank?

      {
        provider: provider,
        uid: uid,
        handle: handle,
        avatar_url: avatar_url
      }
    end
    private_class_method :normalize_profile
  end
end
