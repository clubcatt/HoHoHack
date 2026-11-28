require "net/http"
require "json"

class DiscordRoleSyncService
  ALLEGRO_GUILD_ID = ENV.fetch("DISCORD_GUILD_ID", "993415281244393504")

  def self.live_sync_enabled?(env_name: Rails.env, sync_flag: ENV["DISCORD_SYNC_ENABLED"])
    return false if env_name == "test"

    env_name == "production" || sync_flag == "true"
  end

  def self.sync_user!(user, http_client: Net::HTTP)
    unless live_sync_enabled?
      Rails.logger.info("[DiscordRoleSyncService] Skipping live role mutation in #{Rails.env} for @#{user.handle}")
      return false
    end

    bot_token = ENV["DISCORD_BOT_TOKEN"]
    return false unless bot_token.present? && user.discord_id.present?

    UserAchievement::DEFINITIONS.each do |defn|
      role_id = ENV["DISCORD_ROLE_#{defn[:key].upcase}_ID"]
      next unless role_id.present?

      has_achievement = user.user_achievements.exists?(achievement_key: defn[:key])
      should_have_role = user.discord_roles_opt_in? && has_achievement

      uri = URI("https://discord.com/api/v10/guilds/#{ALLEGRO_GUILD_ID}/members/#{user.discord_id}/roles/#{role_id}")
      req = should_have_role ? Net::HTTP::Put.new(uri) : Net::HTTP::Delete.new(uri)
      req["Authorization"] = "Bot #{bot_token}"
      req["Content-Length"] = "0"

      http_client.start(uri.hostname, uri.port, use_ssl: true) do |http|
        res = http.request(req)
        if res.code.to_i.between?(200, 299) && has_achievement
          user.user_achievements.where(achievement_key: defn[:key]).update_all(discord_role_synced: should_have_role)
        end
      end
    rescue StandardError => e
      Rails.logger.warn("DiscordRoleSyncService error for user #{user.id}: #{e.message}")
    end
    true
  end
end
