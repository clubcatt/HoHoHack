require "test_helper"
require "base64"
require "stringio"

class GithubAuthTest < ActionDispatch::IntegrationTest
  test "schema stays strictly email-free and supports multiple GitHub users with nil discord_id" do
    assert_not_includes User.column_names, "email"
    assert_not_includes UserIdentity.column_names, "email"

    u1 = Auth::SignInService.call!(provider: "github", uid: "101", handle: "gh_one", avatar_url: "https://avatars.example/1.png")
    u2 = Auth::SignInService.call!(provider: "github", uid: "102", handle: "gh_two", avatar_url: "https://avatars.example/2.png")

    assert_nil u1.discord_id
    assert_nil u2.discord_id
    assert_equal "https://avatars.example/1.png", u1.avatar_url
    assert_equal "github", u1.primary_provider
    assert_equal "101", u1.primary_identity.uid
    assert_equal "gh_one", u1.primary_identity.handle
  end

  test "login page displays configured providers and public sign-in links route to /login" do
    with_env("DISCORD_CLIENT_ID" => "disc_1", "GITHUB_CLIENT_ID" => "gh_1") do
      get login_path
      assert_response :success
      assert_select "form[action='#{auth_provider_path(provider: 'discord')}']"
      assert_select "form[action='#{auth_provider_path(provider: 'github')}']"
      assert_match(/Email-free sign-in/, response.body)
    end

    with_env("DISCORD_CLIENT_ID" => "disc_1", "GITHUB_CLIENT_ID" => nil) do
      get login_path
      assert_response :success
      assert_select "form[action='#{auth_provider_path(provider: 'discord')}']"
      assert_select "form[action='#{auth_provider_path(provider: 'github')}']", count: 0
    end

    get root_path
    assert_response :success
    assert_select "header a[href='#{login_path}']", "Sign in"
  end

  test "first-time and returning GitHub OAuth sign-in creates then reuses user and preserves avatar" do
    profile = {
      provider: "github",
      uid: "777001",
      handle: "octodev",
      avatar_url: "https://avatars.githubusercontent.com/u/777001?v=4"
    }

    with_env("GITHUB_CLIENT_ID" => "gh_id", "GITHUB_CLIENT_SECRET" => "gh_secret") do
      post auth_provider_path(provider: "github")
      assert_response :redirect
      state = URI.decode_www_form(URI(response.redirect_url).query).to_h["state"]
      assert_not_nil state

      with_stubbed_exchange(profile) do
        assert_difference("User.count", 1) do
          assert_difference("UserIdentity.count", 1) do
            get auth_callback_path(provider: "github"), params: { code: "good_code", state: state }
          end
        end
      end

      assert_redirected_to root_path
      user = User.find_by!(handle: "octodev")
      assert_nil user.discord_id
      assert_equal false, user.discord_roles_opt_in?
      assert_equal "https://avatars.githubusercontent.com/u/777001?v=4", user.avatar_url

      # Account page renders privately with sign-in method and no Discord badge checkbox
      get account_path
      assert_response :success
      assert_match(/Signed in via.*GitHub/m, response.body)
      assert_select "input[name='user[discord_roles_opt_in]']", count: 0

      # Returning sign-in reuses the same User and refreshes avatar
      delete logout_path
      post auth_provider_path(provider: "github")
      state2 = URI.decode_www_form(URI(response.redirect_url).query).to_h["state"]

      updated_profile = profile.merge(handle: "octodev_renamed", avatar_url: "https://avatars.githubusercontent.com/u/777001?v=5")
      with_stubbed_exchange(updated_profile) do
        assert_no_difference("User.count") do
          assert_no_difference("UserIdentity.count") do
            get auth_callback_path(provider: "github"), params: { code: "good_code_2", state: state2 }
          end
        end
      end

      assert_redirected_to root_path
      user.reload
      assert_equal "octodev", user.handle
      assert_equal "https://avatars.githubusercontent.com/u/777001?v=5", user.avatar_url
      assert_equal "octodev_renamed", user.primary_identity.handle
    end
  end

  test "handle collisions append plain digits without a dash" do
    User.create!(discord_id: "disc_mark", handle: "mark")

    gh_user = Auth::SignInService.call!(provider: "github", uid: "gh_1", handle: "mark", avatar_url: nil)
    assert_equal "mark2", gh_user.handle
    assert_equal "mark", gh_user.primary_identity.handle

    gh_user_case = Auth::SignInService.call!(provider: "github", uid: "gh_2", handle: "Mark", avatar_url: nil)
    assert_equal "Mark3", gh_user_case.handle
    assert_no_match(/-/, gh_user.handle)
    assert_no_match(/-/, gh_user_case.handle)
  end

  test "rejects OAuth callback when state is missing or tampered and handles cancelled sign-in" do
    with_env("GITHUB_CLIENT_ID" => "gh_id", "GITHUB_CLIENT_SECRET" => "gh_secret") do
      post auth_provider_path(provider: "github")
      assert_response :redirect

      assert_no_difference("User.count") do
        get auth_callback_path(provider: "github"), params: { code: "good_code", state: "tampered_state" }
      end
      assert_redirected_to login_path
      assert_match(/invalid/i, flash[:alert])

      get auth_callback_path(provider: "github"), params: { error: "access_denied" }
      assert_redirected_to login_path
      assert_match(/cancelled/i, flash[:alert])
    end
  end

  test "existing Discord user signs in via legacy /auth/discord flow and attaches UserIdentity without duplication" do
    existing = User.create!(discord_id: "555111", handle: "legacy_elf", avatar_url: nil)
    profile = {
      provider: "discord",
      uid: "555111",
      handle: "legacy_elf",
      avatar_url: "https://cdn.discordapp.com/avatars/555111/hash.png"
    }

    with_env("DISCORD_CLIENT_ID" => "d_id", "DISCORD_CLIENT_SECRET" => "d_secret") do
      get discord_login_path
      assert_response :redirect
      state = URI.decode_www_form(URI(response.redirect_url).query).to_h["state"]

      with_stubbed_exchange(profile) do
        assert_no_difference("User.count") do
          assert_difference("UserIdentity.count", 1) do
            get discord_callback_path, params: { code: "disc_code", state: state }
          end
        end
      end

      assert_redirected_to root_path
      assert_equal "555111", existing.reload.primary_identity.uid
      assert_equal "https://cdn.discordapp.com/avatars/555111/hash.png", existing.avatar_url

      get account_path
      assert_response :success
      assert_select "input[type='checkbox'][name='user[discord_roles_opt_in]']", count: 1
    end
  end

  test "public pages do not expose a GitHub user's auth provider and DiscordRoleSyncService safely skips them" do
    gh_user = Auth::SignInService.call!(provider: "github", uid: "888222", handle: "quietmaker", avatar_url: nil)
    wish = Wish.create!(user: gh_user, text: "A peaceful pixel starfield", created_at: 25.hours.ago)

    png = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")
    gift = Gift.new(user: gh_user, title: "Starfield Mini", status: "published")
    gift.screenshots.attach(io: StringIO.new(png), filename: "star.png", content_type: "image/png")
    gift.save!
    GiftWish.create!(gift: gift, wish: wish)

    [root_path, wish_path(wish), gifts_path, gift_path(gift)].each do |path|
      get path
      assert_response :success
      assert_no_match(/github/i, response.body, "Expected #{path} not to publicly expose GitHub auth provider")
    end

    forbidden_http = Class.new do
      def self.start(*_args)
        raise "FORBIDDEN: Network call attempted for GitHub-only user!"
      end
    end
    assert_equal false, DiscordRoleSyncService.sync_user!(gh_user, http_client: forbidden_http)
  end

  private

  def with_env(overrides)
    originals = {}
    overrides.each do |k, v|
      originals[k] = ENV[k]
      v.nil? ? ENV.delete(k) : ENV[k] = v
    end
    yield
  ensure
    originals.each do |k, v|
      v.nil? ? ENV.delete(k) : ENV[k] = v
    end
  end

  def with_stubbed_exchange(return_value)
    singleton = Auth::OauthClient.singleton_class
    original = Auth::OauthClient.method(:exchange_code!)
    singleton.define_method(:exchange_code!) { |**_kwargs| return_value }
    yield
  ensure
    singleton.define_method(:exchange_code!, original)
  end
end
