# frozen_string_literal: true

require "securerandom"

module Blog
  module Posts
    TRASH = "_drafts/.trash"
    TRASH_ID = /\A[0-9a-f]{32}\z/
    module_function

    def unready(path, revision)
      locked do
        post = current(path, revision)
        raise Error, "只能将文章退回草稿。" unless path.start_with?("_posts/")

        change_directory(post, "_drafts")
      end
    end

    def trash(path, revision)
      locked do
        post = current(path, revision)
        raise Error, "请先将文章退回草稿。" unless path.start_with?("_drafts/")
        check_draft_name(path)
        history = History.directory(path)
        check_trash_root
        Dir.mkdir(TRASH, 0o700) unless File.directory?(TRASH)
        id = SecureRandom.hex(16)
        entry = File.join(TRASH, id)
        Dir.mkdir(entry, 0o700)
        begin
          move_file(post, path, File.join(entry, File.basename(path)), history, File.join(entry, "history"))
          trash_info(post, id, entry)
        ensure
          Dir.rmdir(entry) if Dir.empty?(entry)
        end
      end
    end

    def trashed
      locked do
        check_trash_root
        next [] unless File.directory?(TRASH)

        Dir.children(TRASH).grep(TRASH_ID).map do |id|
          post, entry = trash_entry(id)
          trash_info(post, id, entry)
        end.sort_by { |item| item[:deleted_at] }.reverse
      end
    end

    def recover(id)
      locked do
        check_trash_root
        post, entry, source = trash_entry(id)
        path = post[:path]
        check_draft_name(path)
        raise Error, "同名草稿已存在，无法覆盖。" if File.exist?(path)
        unique_url!(post)
        history = History.directory(path)
        raise Error, "同名历史已存在，请先保留并移走这份历史。" if File.exist?(history)

        old = File.join(entry, "history")
        parent = File.dirname(history)
        Dir.mkdir(parent, 0o700) if File.directory?(old) && !File.directory?(parent)
        move_file(post, source, path, old, history)
        Dir.rmdir(entry) if Dir.empty?(entry)
        post
      end
    end

    # History is keyed by basename even when a custom YAML slug changes the URL.
    def check_draft_name(path)
      other = path.sub("_drafts/", "_posts/")
      validate_path(other)
      raise Error, "文章目录中存在同名文件，请先处理同名文章。" if File.exist?(other)
    end

    def change_directory(post, dir)
      path = post.fetch(:path)
      target = File.join(dir, File.basename(path))
      validate_path(target)
      Dir.mkdir(dir, dir == "_drafts" ? 0o700 : 0o777) unless File.directory?(dir)
      move_file(post, path, target)
      post.merge(path: target)
    end

    def check_trash_root
      ["_drafts", TRASH].each do |dir|
        raise Error, "回收站目录不支持符号链接。" if File.symlink?(dir)
        raise Error, "回收站目录被其他文件占用。" if File.exist?(dir) && !File.directory?(dir)
      end
    end

    def trash_entry(id)
      raise Error, "回收记录编号无效。" unless id.is_a?(String) && TRASH_ID.match?(id)
      entry = File.join(TRASH, id)
      raise Error, "回收记录不存在或已恢复。" if File.symlink?(entry) || !File.directory?(entry)
      names = Dir.children(entry) - ["history"]
      raise Error, "回收记录不完整，请检查回收站目录。" unless names.length == 1
      path = File.join("_drafts", names.first)
      validate_path(path)
      source = File.join(entry, names.first)
      check_local_file(source)
      [read_from(path, source), entry, source]
    end

    def trash_info(post, id, entry)
      post.slice(:title, :path).merge(id: id, deleted_at: File.mtime(entry).utc.iso8601(6))
    end

    def check_local_file(path)
      stat = File.lstat(path)
      raise Error, "只支持独立的本地文件。" unless stat.file? && stat.nlink == 1
    end

    # Keep the original link until its history has moved. A new file at the
    # destination must never be overwritten, even when created outside the lock.
    def move_file(post, source, target, history = nil, destination = nil)
      check_local_file(source)
      if history
        raise Error, "历史目录不支持符号链接。" if File.symlink?(history)
        if File.exist?(history)
          raise Error, "历史记录目录有误。" unless File.directory?(history)
          Dir.each_child(history) { |name| check_local_file(File.join(history, name)) }
        end
      end
      File.open(source, File::RDONLY | File::NOFOLLOW) do |io|
        File.link(source, target)
        begin
          if history && File.directory?(history)
            raise Error, "目标位置已有历史记录。" if File.exist?(destination) || File.symlink?(destination)
            File.rename(history, destination)
            moved = true
          end
          # Only this move may have two links. Verify both names against the
          # open file after moving the history and before dropping the old name.
          stat = io.stat
          unless stat.file? && stat.nlink == 2 && Digest::SHA256.hexdigest(io.read) == post[:revision] &&
                 !File.symlink?(source) && !File.symlink?(target) && File.identical?(io, source) && File.identical?(io, target)
            raise Conflict, "文件已被修改，请重新载入。"
          end
          io.chmod(stat.mode & 0o600) if target.start_with?("_drafts/") && (stat.mode & 0o177).positive?
          File.unlink(source)
        rescue StandardError
          File.rename(destination, history) if moved
          File.unlink(target) if File.identical?(io, target)
          raise
        end
      end
    end

    private_class_method :check_draft_name, :change_directory, :check_trash_root, :trash_entry, :trash_info,
                         :check_local_file, :move_file
  end
end
