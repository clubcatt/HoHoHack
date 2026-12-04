require "test_helper"

class OauthClientTest < ActiveSupport::TestCase
  FakeResponse = Struct.new(:code, :body)

  test "GitHub authorize_url includes state and omits scope so no email or repo access is requested" do
    url = Auth::OauthClient.authorize_url(
      provider: "github",
      redirect_uri: "https://hohohack.com/auth/github/callback",
      state: "csrf_state_123",
      env: { "GITHUB_CLIENT_ID" => "gh_client_1" }
    )

    uri = URI(url)
    params = URI.decode_www_form(uri.query).to_h

    assert_equal "github.com", uri.host
    assert_equal "/login/oauth/authorize", uri.path
    assert_equal "gh_client_1", params["client_id"]
    assert_equal "https://hohohack.com/auth/github/callback", params["redirect_uri"]
    assert_equal "csrf_state_123", params["state"]
    assert_nil params["scope"]
  end

  test "Discord authorize_url requests only identify scope and includes state" do
    url = Auth::OauthClient.authorize_url(
      provider: "discord",
      redirect_uri: "https://hohohack.com/auth/discord/callback",
      state: "csrf_state_456",
      env: { "DISCORD_CLIENT_ID" => "disc_client_1" }
    )

    params = URI.decode_www_form(URI(url).query).to_h
    assert_equal "disc_client_1", params["client_id"]
    assert_equal "code", params["response_type"]
    assert_equal "identify", params["scope"]
    assert_equal "csrf_state_456", params["state"]
  end

  test "GitHub exchange_code! sends Accept JSON + User-Agent and returns id, login, avatar_url without email" do
    recorded_requests = []
    responses = [
      FakeResponse.new("200", { access_token: "gho_secret_token" }.to_json),
      FakeResponse.new("200", {
        id: 583231,
        login: "octocat",
        avatar_url: "https://avatars.githubusercontent.com/u/583231?v=4",
        email: "octocat@github.com"
      }.to_json)
    ]

    fake_http = build_fake_http(recorded_requests, responses)

    profile = Auth::OauthClient.exchange_code!(
      provider: "github",
      code: "oauth_code_1",
      redirect_uri: "https://hohohack.com/auth/github/callback",
      env: { "GITHUB_CLIENT_ID" => "gh_id", "GITHUB_CLIENT_SECRET" => "gh_secret" },
      http_client: fake_http
    )

    assert_equal 2, recorded_requests.size
    assert_equal "application/json", recorded_requests[0]["Accept"]
    assert_equal "HoHoHack", recorded_requests[0]["User-Agent"]
    assert_equal "Bearer gho_secret_token", recorded_requests[1]["Authorization"]
    assert_equal "HoHoHack", recorded_requests[1]["User-Agent"]

    assert_equal(
      {
        provider: "github",
        uid: "583231",
        handle: "octocat",
        avatar_url: "https://avatars.githubusercontent.com/u/583231?v=4"
      },
      profile
    )
    assert_not profile.key?(:email)
  end

  test "Discord exchange_code! normalizes uid, handle, and CDN avatar URL" do
    recorded_requests = []
    responses = [
      FakeResponse.new("200", { access_token: "disc_token" }.to_json),
      FakeResponse.new("200", { id: "987654", username: "santa", avatar: "abc123" }.to_json)
    ]

    profile = Auth::OauthClient.exchange_code!(
      provider: "discord",
      code: "code_2",
      redirect_uri: "https://hohohack.com/auth/discord/callback",
      env: { "DISCORD_CLIENT_ID" => "d_id", "DISCORD_CLIENT_SECRET" => "d_secret" },
      http_client: build_fake_http(recorded_requests, responses)
    )

    assert_equal(
      {
        provider: "discord",
        uid: "987654",
        handle: "santa",
        avatar_url: "https://cdn.discordapp.com/avatars/987654/abc123.png"
      },
      profile
    )
  end

  test "exchange_code! raises AuthError when token exchange fails or returns invalid JSON" do
    fake_http = build_fake_http([], [FakeResponse.new("401", "unauthorized")])

    assert_raises(Auth::OauthClient::AuthError) do
      Auth::OauthClient.exchange_code!(
        provider: "github",
        code: "bad_code",
        redirect_uri: "https://hohohack.com/auth/github/callback",
        env: { "GITHUB_CLIENT_ID" => "gh_id", "GITHUB_CLIENT_SECRET" => "gh_secret" },
        http_client: fake_http
      )
    end
  end

  test "enabled? reflects ENV config in production and enables both providers in development" do
    assert_equal %w[discord github], Auth::OauthClient.enabled_providers(env: {}, env_name: "development")
    assert_equal [], Auth::OauthClient.enabled_providers(env: {}, env_name: "production")
    assert_equal %w[discord], Auth::OauthClient.enabled_providers(env: { "DISCORD_CLIENT_ID" => "1" }, env_name: "production")
    assert_equal %w[discord github], Auth::OauthClient.enabled_providers(
      env: { "DISCORD_CLIENT_ID" => "1", "GITHUB_CLIENT_ID" => "2" },
      env_name: "production"
    )
  end

  private

  def build_fake_http(recorded_requests, responses)
    queue = responses.dup
    Class.new do
      define_singleton_method(:start) do |_host, _port, **_opts, &block|
        http = Object.new
        http.define_singleton_method(:request) do |req|
          recorded_requests << req
          queue.shift
        end
        block.call(http)
      end
    end
  end
end
