require "test_helper"
require "tempfile"

class SecurityGuardrailsTest < ActiveSupport::TestCase
  test "external env loader strictly refuses to load in test environment" do
    Tempfile.create(["dummy_env", ".env"]) do |file|
      file.write("DISCORD_BOT_TOKEN=fake_test_token_123\n")
      file.flush

      isolated_target = {}
      result = Hohohack::Application.load_external_env!(
        path: file.path,
        env_name: "test",
        target_env: isolated_target
      )

      assert_equal false, result
      assert_empty isolated_target
    end
  end

  test "external env loader parses key-value pairs cleanly into isolated hash in development" do
    Tempfile.create(["dummy_env", ".env"]) do |file|
      file.write("# comment line\n\nSYNTHETIC_KEY='synthetic_val_456'\nEMPTY_VAL=\n")
      file.flush

      isolated_target = {}
      result = Hohohack::Application.load_external_env!(
        path: file.path,
        env_name: "development",
        target_env: isolated_target
      )

      assert_equal true, result
      assert_equal "synthetic_val_456", isolated_target["SYNTHETIC_KEY"]
      assert_nil isolated_target["EMPTY_VAL"]
    end
  end

  test "DiscordRoleSyncService live_sync_enabled? is false in test even if DISCORD_SYNC_ENABLED is true" do
    assert_equal false, DiscordRoleSyncService.live_sync_enabled?(env_name: "test", sync_flag: "true")
    assert_equal false, DiscordRoleSyncService.live_sync_enabled?(env_name: "test", sync_flag: nil)
  end

  test "DiscordRoleSyncService live_sync_enabled? is false in development by default and true only when explicitly enabled" do
    assert_equal false, DiscordRoleSyncService.live_sync_enabled?(env_name: "development", sync_flag: nil)
    assert_equal false, DiscordRoleSyncService.live_sync_enabled?(env_name: "development", sync_flag: "false")
    assert_equal true, DiscordRoleSyncService.live_sync_enabled?(env_name: "development", sync_flag: "true")
  end

  test "DiscordRoleSyncService live_sync_enabled? is true in production" do
    assert_equal true, DiscordRoleSyncService.live_sync_enabled?(env_name: "production", sync_flag: nil)
  end

  test "DiscordRoleSyncService sync_user! never makes network requests in test environment" do
    user = User.create!(discord_id: "999999", handle: "safe_user")
    UserAchievement.award!(user, "gift_giver")

    forbidden_http = Class.new do
      def self.start(*_args)
        raise "FORBIDDEN: Network call attempted during test!"
      end
    end

    result = DiscordRoleSyncService.sync_user!(user, http_client: forbidden_http)
    assert_equal false, result
  end
end
