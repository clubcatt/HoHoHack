require "test_helper"
require "tmpdir"

class AppVersionTest < ActiveSupport::TestCase
  test "uses GIT_COMMIT_HASH env var truncated to 7 characters when present" do
    label = AppVersion.label(env: { "GIT_COMMIT_HASH" => "abcdef1234567890" }, root: "/nonexistent")
    assert_equal "version v1.0.3 - abcdef1", label
  end

  test "falls back to reading .git/HEAD ref when GIT_COMMIT_HASH is unset" do
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, ".git/refs/heads"))
      File.write(File.join(dir, ".git/HEAD"), "ref: refs/heads/master\n")
      File.write(File.join(dir, ".git/refs/heads/master"), "1234567890abcdef1234567890abcdef12345678\n")

      assert_equal "1234567", AppVersion.commit_hash(env: {}, root: dir)
      assert_equal "version v1.0.3 - 1234567", AppVersion.label(env: {}, root: dir)
    end
  end

  test "falls back to dev when no env var, REVISION, or .git directory exists" do
    Dir.mktmpdir do |dir|
      assert_equal "version v1.0.3 - dev", AppVersion.label(env: {}, root: dir)
    end
  end
end
