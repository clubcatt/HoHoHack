require "net/http"
require "json"

namespace :discord do
  desc "Create or locate Ho Ho Hack achievement roles on the #allegro Discord server (993415281244393504)"
  task setup_roles: :environment do
    bot_token = ENV["DISCORD_BOT_TOKEN"]
    guild_id = ENV.fetch("DISCORD_GUILD_ID", "993415281244393504")

    if bot_token.blank?
      abort "Error: Please set DISCORD_BOT_TOKEN in your environment first."
    end

    uri = URI("https://discord.com/api/v10/guilds/#{guild_id}/roles")
    req = Net::HTTP::Get.new(uri)
    req["Authorization"] = "Bot #{bot_token}"

    res = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(req) }
    unless res.code.to_i.between?(200, 299)
      abort "Error fetching guild roles (HTTP #{res.code}): #{res.body}"
    end

    existing_roles = JSON.parse(res.body).index_by { |r| r["name"] }
    puts "Connected to guild #{guild_id}. Checking Ho Ho Hack achievement roles...\n\n"

    env_lines = []

    UserAchievement::DEFINITIONS.each do |defn|
      role_name = "HHH: #{defn[:name]}"
      role = existing_roles[role_name] || existing_roles[defn[:name]]

      unless role
        post_req = Net::HTTP::Post.new(uri)
        post_req["Authorization"] = "Bot #{bot_token}"
        post_req["Content-Type"] = "application/json"
        post_req.body = {
          name: role_name,
          color: 0x22C55E, # Ho Ho Hack festive green
          mentionable: false
        }.to_json

        post_res = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(post_req) }
        if post_res.code.to_i.between?(200, 299)
          role = JSON.parse(post_res.body)
          puts "Created role '#{role_name}' -> ID: #{role['id']}"
        else
          puts "Failed to create role '#{role_name}' (HTTP #{post_res.code}): #{post_res.body}"
          next
        end
      else
        puts "Found existing role '#{role['name']}' -> ID: #{role['id']}"
      end

      env_lines << "DISCORD_ROLE_#{defn[:key].upcase}_ID=#{role['id']}"
    end

    puts "\n--- Add these role IDs to your environment / Cloud Run variables ---"
    puts env_lines.join("\n")
  end
end
