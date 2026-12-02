class AppVersion
  VERSION = "v1.0.1".freeze

  def self.commit_hash(env: ENV, root: Rails.root)
    raw = env["GIT_COMMIT_HASH"].presence ||
          read_revision_file(root) ||
          read_git_head(root)

    return "dev" if raw.blank?

    raw.strip[0, 7]
  end

  def self.label(env: ENV, root: Rails.root)
    "version #{VERSION} - #{commit_hash(env: env, root: root)}"
  end

  def self.read_revision_file(root)
    path = Pathname(root).join("REVISION")
    return nil unless path.file?

    path.read.strip.presence
  rescue StandardError
    nil
  end

  def self.read_git_head(root)
    git_dir = Pathname(root).join(".git")
    head_file = git_dir.join("HEAD")
    return nil unless head_file.file?

    head = head_file.read.strip
    return head unless head.start_with?("ref:")

    ref_name = head.sub(/\Aref:\s*/, "")
    ref_file = git_dir.join(ref_name)
    return ref_file.read.strip.presence if ref_file.file?

    packed_refs = git_dir.join("packed-refs")
    return nil unless packed_refs.file?

    packed_refs.each_line do |line|
      next if line.start_with?("#", "^")

      sha, ref = line.strip.split(" ", 2)
      return sha if ref == ref_name && sha.present?
    end
    nil
  rescue StandardError
    nil
  end
end
