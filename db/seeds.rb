# Sample seeds are strictly restricted to the development environment.
# Production and test environments are never populated with sample data.
if Rails.env.development?
  puts "Seeding development database with sample Ho Ho Hack 2026 data..."

  users_data = [
    { discord_id: "100001", handle: "mark", is_admin: true, avatar_url: "/seed_avatars/mark.png" },
    { discord_id: "100002", handle: "claire", is_admin: false, avatar_url: "/seed_avatars/claire.png" },
    { discord_id: "100003", handle: "devon", is_admin: false, avatar_url: "/seed_avatars/devon.png" },
    { discord_id: "100004", handle: "sam", is_admin: false, avatar_url: "/seed_avatars/sam.png" },
    { discord_id: "100005", handle: "alex", is_admin: false, avatar_url: "/seed_avatars/alex.png" },
    { discord_id: "100006", handle: "riley", is_admin: false, avatar_url: "/seed_avatars/riley.png" }
  ]

  users = {}
  users_data.each do |u|
    user = User.find_or_initialize_by(discord_id: u[:discord_id])
    user.handle = u[:handle]
    user.is_admin = u[:is_admin]
    user.avatar_url = u[:avatar_url]
    user.save!
    identity = user.user_identities.find_or_initialize_by(provider: "discord")
    identity.uid = u[:discord_id]
    identity.handle = u[:handle]
    identity.avatar_url = u[:avatar_url]
    identity.save!
    users[u[:handle]] = user
  end

  wishes_data = [
    { text: "A synthesizer sound or chiptune using a non-standard time signature", author: "mark" },
    { text: "A snow shader or particle effect that reacts to wind", author: "claire" },
    { text: "A 3D low-poly winter cabin or lantern prop", author: "devon" },
    { text: "Something involving a mischievous raccoon in winter", author: "sam" },
    { text: "A 1-bit pixel art postcard from a fictional mountain town", author: "alex" },
    { text: "A short brass fanfare or marching cadence", author: "mark" },
    { text: "A game mechanic where your only control is rotating gravity", author: "riley" },
    { text: "An ASCII art fireplace that crackles", author: "claire" },
    { text: "A procedural snowflake generator", author: "devon" }
  ]

  wishes = wishes_data.map do |w|
    Wish.find_or_create_by!(user: users[w[:author]], text: w[:text])
  end

  if Gift.count == 0
    gifts_data = [
      {
        title: "7/8 Frostbite Boss Theme",
        author: "claire",
        external_url: "https://soundcloud.com/example/7-8-frostbite",
        notes: "Wrote a fast 7/8 chiptune loop in Famistudio with a brass fanfare intro!",
        wish_indices: [0, 5],
        wish_notes: { 0 => "Main loop is in 7/8 time", 5 => "Added a 4-bar trumpet fanfare at the start" }
      },
      {
        title: "Raccoon Gravity Heist",
        author: "mark",
        external_url: "https://itch.io",
        notes: "Small Allegro 5 prototype where you rotate the cabin so the raccoon falls toward the marshmallow jar while snow blows outside.",
        wish_indices: [1, 3, 6],
        wish_notes: { 1 => "Wind vector shifts snow particles horizontally", 3 => "Playable trash panda!", 6 => "Left/Right arrows rotate the gravity vector" }
      },
      {
        title: "Elixir of Spiced Hot Cocoa & Terminal Hearth",
        author: "devon",
        external_url: "https://github.com/example/terminal-hearth",
        notes: "An alchemy page for spiced winter cocoa paired with an ANSI terminal fireplace.",
        wish_indices: [2, 7],
        wish_notes: { 2 => "Written as a 16th-century alchemical treatise", 7 => "Runs in any 80x24 terminal with crackle beeps" }
      },
      {
        title: "Pinecrest Peak 1-Bit Flakes",
        author: "sam",
        external_url: nil,
        notes: "1-bit dithered postcard with procedurally stamped cellular automata snowflakes.",
        wish_indices: [4, 8],
        wish_notes: { 4 => "640x400 1-bit pixel postcard", 8 => "Hexagonal dendritic growth script" }
      },
      {
        title: "5/4 Synth Snowstorm",
        author: "alex",
        external_url: "https://shadertoy.com",
        notes: "WebGL snow shader synced to a 5/4 bass arpeggio.",
        wish_indices: [0, 1],
        wish_notes: { 0 => "5/4 synth sequence", 1 => "GLSL fragment shader wind gusts" }
      },
      {
        title: "Bandit's Winter Alchemy Postcard",
        author: "riley",
        external_url: "https://itch.io",
        notes: "A raccoon brewing winter tonic on a 1-bit mountain postcard.",
        wish_indices: [2, 3, 4],
        wish_notes: {}
      }
    ]

    gifts_data.each_with_index do |g, index|
      gift = Gift.new(
        user: users[g[:author]],
        title: g[:title],
        external_url: g[:external_url],
        notes: g[:notes]
      )
      img_path = Rails.root.join("db/seed_images/artwork_#{(index % 6) + 1}.png")
      gift.screenshots.attach(
        io: File.open(img_path),
        filename: "artwork_#{(index % 6) + 1}.png",
        content_type: "image/png"
      )
      gift.save!
      g[:wish_indices].each do |idx|
        GiftWish.create!(
          gift: gift,
          wish: wishes[idx],
          notes: g[:wish_notes][idx]
        )
      end
      AchievementEvaluator.evaluate_after_gift!(gift, targeted_min_wish: true, dispersion_reduced: true)
    end

    # Add a few sample "Ho Ho! 👍" likes
    Gift.all.each_with_index do |gift, idx|
      users.values.sample(2 + (idx % 4)).each do |liker|
        GiftLike.find_or_create_by!(gift: gift, user: liker)
      end
    end
  end

  puts "Development seed complete: #{User.count} users, #{Wish.count} wishes, #{Gift.count} gifts."
else
  puts "Skipping sample data seeds in #{Rails.env} environment."
end
