# frozen_string_literal: true

require "fileutils"
require "minitest/autorun"
require "open3"
require "socket"
require "tmpdir"

# Run only against a private copy. No GUI calls, writes to ~/Applications,
# interaction with the live desk, or external network access are needed.
class BlogLauncherTest < Minitest::Test
  def setup
    @tmp = Dir.mktmpdir("desk-")
    @site = File.join(@tmp, "写作台's workspace")
    FileUtils.mkdir_p(File.join(@site, "bin"))
    FileUtils.cp_r(%w[Gemfile Gemfile.lock _config.yml _pages _plugins _data _bibliography robots.txt], @site)
    FileUtils.cp_r(%w[bin/blog-open bin/blog_tools bin/install-blog-app], File.join(@site, "bin"))
    @env = { "HOME" => @tmp, "BUNDLE_PATH" => File.absolute_path("vendor/bundle"),
             "BUNDLE_GEMFILE" => File.join(@site, "Gemfile") }
  end

  def teardown
    FileUtils.remove_entry(@tmp)
  end

  def test_installer
    skip "macOS only" unless RUBY_PLATFORM.include?("darwin")
    # The installed bundle must resolve an absolute checkout path safely
    # from any directory. Stand in for the real browser-opening command.
    File.write(File.join(@site, "bin/blog-open"), "#!/bin/zsh -f\ntouch \"$HOME/launched\"\n")
    application = File.join(@tmp, "Applications/写作台.app")
    installer = File.join(@site, "bin/install-blog-app")
    2.times do
      output, status = Open3.capture2e(@env, [installer, installer])
      assert status.success?, output
    end
    launcher = File.join(application, "Contents/MacOS/WritingDesk")
    assert system("/usr/bin/plutil", "-lint", "-s", File.join(application, "Contents/Info.plist"))
    assert File.executable?(launcher)
    assert_equal "icns", File.binread(File.join(application, "Contents/Resources/writer.icns"), 4)
    assert system(@env, launcher, chdir: "/")
    assert File.exist?(File.join(@tmp, "launched"))

    other = File.join(@tmp, "other apps")
    foreign = File.join(other, "写作台.app")
    FileUtils.mkdir_p(foreign)
    File.write(File.join(foreign, "existing"), "private")
    _, status = Open3.capture2e(@env, installer, other)
    refute status.success?
    assert_equal "private", File.read(File.join(foreign, "existing"))
  end

  def test_start_reuse_and_reject_another_workspace
    # Record only processes started by this temporary checkout for cleanup.
    FileUtils.cp("bin/blog", File.join(@site, "bin/server"))
    File.write(File.join(@site, "bin/blog"), <<~'SERVER')
      File.open("launches", "a") { |log| log.puts Process.pid }
      exec(RbConfig.ruby, "bin/server", *ARGV)
    SERVER
    port = TCPServer.open("127.0.0.1", 0) { |server| server.addr[1] }
    launcher = File.join(@site, "bin/blog-open")
    args = ["--no-browser", "--port", port.to_s]
    runs = 2.times.map { Thread.new { Open3.capture2e(@env, launcher, *args) } }
    runs.map(&:value).each do |result, status|
      assert status.success?, result
      assert_equal "http://127.0.0.1:#{port}/", result.strip
    end
    assert_equal 1, File.readlines(File.join(@site, "launches")).size
    other = File.join(@tmp, "other/bin")
    FileUtils.mkdir_p(File.join(other,"blog_tools"))
    FileUtils.cp("bin/blog_tools/access.rb", File.join(other,"blog_tools"))
    FileUtils.cp(launcher, other)
    output, status = Open3.capture2e(@env, File.join(other, "blog-open"), *args)
    refute status.success?
    assert_includes output, "已被其他服务"
  ensure
    log = File.join(@site, "launches")
    if File.file?(log)
      File.readlines(log).each do |pid|
        Process.kill("TERM", Integer(pid))
      rescue Errno::ESRCH
        # A failed launch may already have stopped.
      end
    end
  end
end
