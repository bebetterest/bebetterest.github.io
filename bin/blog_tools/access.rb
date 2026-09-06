# frozen_string_literal: true

require "digest/sha2"
require "securerandom"
require "tmpdir"
require "openssl"

module Blog
  # The launcher proves access to this OS account without a persistent password.
  # Only hashes of unused, short-lived tickets exist in a private temp directory.
  class Access
    VERSION = 3
    TTL = 60
    TOKEN = /\A[a-f0-9]{64}\z/
    attr_reader :instance

    def initialize
      @guard = Mutex.new
      @instance = SecureRandom.hex(16)
      @dir = self.class.directory(@instance)
      Dir.mkdir(@dir, 0o700)
      @original = File.lstat(@dir)
      @session = SecureRandom.hex(32)
    end

    def self.directory(instance)
      key = Digest::SHA256.hexdigest([File.realpath("."), instance].join("\0"))
      File.join(Dir.tmpdir, "writing-desk-#{key}")
    end

    def self.local?(instance, original: nil)
      return false unless instance.is_a?(String) && instance.ascii_only? && /\A[a-f0-9]{32}\z/.match?(instance)
      stat = File.lstat(directory(instance))
      return false if original && (stat.dev != original.dev || stat.ino != original.ino)
      stat.directory? && stat.uid == Process.euid && (stat.mode & 0o077).zero?
    rescue SystemCallError
      false
    end

    def self.issue(instance)
      raise "写作台实例与本机目录不一致。" unless local?(instance)
      ticket = SecureRandom.hex(32)
      path = File.join(directory(instance), Digest::SHA256.hexdigest(ticket))
      File.open(path, File::WRONLY | File::CREAT | File::EXCL | File::NOFOLLOW, 0o600) {}
      ticket
    end

    def exchange(ticket)
      return unless ticket.is_a?(String) && ticket.ascii_only? && TOKEN.match?(ticket)
      @guard.synchronize do
        return unless @session && own_directory?
        path = File.join(@dir, Digest::SHA256.hexdigest(ticket))
        stat = File.lstat(path)
        return unless marker?(stat)
        File.unlink(path)
        @session if (0..TTL).cover?(Time.now - stat.mtime)
      end
    rescue SystemCallError
      nil
    end

    def authorized?(value)
      session = @session
      !session.nil? && value.is_a?(String) && value.bytesize == session.bytesize && OpenSSL.fixed_length_secure_compare(value, session)
    end

    def close
      @guard.synchronize do
        @session = nil
        cleanup if own_directory?
      end
    end

    private

    def cleanup
      # Never recursively delete unexpected content or a replacement directory.
      Dir.each_child(@dir) do |name|
        next unless name.ascii_only? && TOKEN.match?(name)
        path = File.join(@dir, name)
        File.unlink(path) if marker?(File.lstat(path))
      rescue Errno::ENOENT
        next
      end
      Dir.rmdir(@dir)
    rescue Errno::ENOENT, Errno::ENOTEMPTY
      nil
    end

    def own_directory?
      @dir == self.class.directory(@instance) && self.class.local?(@instance, original: @original)
    end

    def marker?(stat)
      stat.file? && stat.nlink == 1 && stat.size.zero? && stat.uid == Process.euid && (stat.mode & 0o077).zero?
    end
  end
end
