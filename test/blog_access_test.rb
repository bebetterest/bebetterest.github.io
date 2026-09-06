# frozen_string_literal: true

require "minitest/autorun"
require "tmpdir"
require_relative "../bin/blog_tools/access"

class BlogAccessTest < Minitest::Test
  Access = Blog::Access

  def run
    Dir.mktmpdir("desk-access-") do |tmp|
      Dir.stub(:tmpdir, tmp) do
        Dir.chdir(tmp) { super }
      end
    end
  end

  def setup
    @access = Access.new
    @instance = @access.instance
    @dir = Access.directory(@instance)
  end

  def teardown
    @access.close
  end

  def test_private_marker_single_exchange_and_session
    assert Access.local?(@instance)
    assert_equal 0o700, File.stat(@dir).mode & 0o777
    ticket = Access.issue(@instance)
    path = marker(ticket)
    assert_equal [File.basename(path)], Dir.children(@dir)
    assert File.zero?(path)
    assert_equal 0o600, File.stat(path).mode & 0o777
    refute @access.authorized?(ticket)
    session = @access.exchange(ticket)
    assert @access.authorized?(session)
    refute File.exist?(path)
    refute @access.exchange(ticket)
    refute @access.authorized?(SecureRandom.hex(32))
    assert @access.authorized?(@access.exchange(Access.issue(@instance)))
  end

  def test_invalid_inputs_fail_closed
    [nil, 3, [], "", "../other", "a" * 63, "g" * 64, "\xff"].each do |value|
      refute Access.local?(value)
      refute @access.exchange(value)
      refute @access.authorized?(value)
    end
    assert_raises(RuntimeError) { Access.issue("../other") }
    refute @access.exchange(SecureRandom.hex(32))
  end

  def test_ticket_age_including_future_clock_and_expiry
    issued = Time.at(1_700_000_000)
    [-1, 0, Access::TTL, Access::TTL + 1].each do |age|
      ticket = Access.issue(@instance)
      File.utime(issued, issued, marker(ticket))
      result = Time.stub(:now, issued + age) { @access.exchange(ticket) }
      assert_equal (0..Access::TTL).cover?(age), @access.authorized?(result)
      refute File.exist?(marker(ticket))
    end
  end

  def test_tickets_are_scoped_to_checkout_and_instance
    ticket = Access.issue(@instance)
    Dir.mkdir("other")
    Dir.chdir("other") do
      refute Access.local?(@instance)
      assert_raises(RuntimeError) { Access.issue(@instance) }
      refute @access.exchange(ticket)
    end
    other = Access.new
    refute other.exchange(ticket)
    session = @access.exchange(ticket)
    assert @access.authorized?(session)
    refute other.authorized?(session)
  ensure
    other&.close
  end

  def test_only_one_concurrent_redemption_succeeds
    ticket = Access.issue(@instance)
    gate = Queue.new
    attempts = 8.times.map do
      Thread.new { gate.pop; @access.exchange(ticket) }
    end
    gate.close
    sessions = attempts.map(&:value).compact
    assert_equal 1, sessions.size
    assert @access.authorized?(sessions.first)
  end

  def test_unsafe_permissions_and_linked_markers_are_rejected
    ticket = Access.issue(@instance)
    path = marker(ticket)
    File.chmod(0o755, @dir)
    refute Access.local?(@instance)
    assert_raises(RuntimeError) { Access.issue(@instance) }
    refute @access.exchange(ticket)
    File.chmod(0o700, @dir)
    File.chmod(0o644, path)
    refute @access.exchange(ticket)
    File.chmod(0o600, path)
    File.link(path, "outside")
    refute @access.exchange(ticket)
    File.unlink(path)
    File.symlink(File.expand_path("outside"), path)
    refute @access.exchange(ticket)
    @access.close
    assert File.exist?("outside")
    assert File.symlink?(path)
  end

  def test_replaced_directory_is_never_used_or_deleted
    ticket = Access.issue(@instance)
    File.rename(@dir, "original")
    File.symlink("original", @dir)
    refute Access.local?(@instance)
    refute @access.exchange(ticket)
    File.unlink(@dir)
    Dir.mkdir(@dir, 0o700)
    File.open(marker(ticket), "w", 0o600) {}
    refute @access.exchange(ticket)
    @access.close
    assert File.exist?(marker(ticket))
  end

  def test_close_invalidates_session_and_cleans_pending_tickets
    session = @access.exchange(Access.issue(@instance))
    assert @access.authorized?(session)
    pending = Access.issue(@instance)
    @access.close
    refute @access.authorized?(session)
    refute @access.exchange(pending)
    refute Access.local?(@instance)
    refute File.exist?(@dir)
  end

  private

  def marker(ticket)
    File.join(@dir, Digest::SHA256.hexdigest(ticket))
  end
end
