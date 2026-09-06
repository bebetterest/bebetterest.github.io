# frozen_string_literal: true

module Blog
  module Posts
    # Call under Posts.locked, after checking the original post. Moving a draft
    # to _posts keeps the same filename and therefore the same local history.
    module History
      LIMIT = 50
      ID = /\A[a-f0-9]{64}\z/
      module_function

      def directory(path, create: false)
        dir = File.join("_drafts/.history", File.basename(path, ".md"))
        ["_drafts", "_drafts/.history", dir].each do |part|
          raise Error, "历史目录不支持符号链接。" if File.symlink?(part)
          Dir.mkdir(part, 0o700) if create && !File.exist?(part)
          raise Error, "历史目录被其他文件占用。" if File.exist?(part) && !File.directory?(part)
        end
        dir
      end

      def entries(dir)
        Dir.glob("#{dir}/*.json").filter_map do |file|
          id = File.basename(file, ".json")
          next unless ID.match?(id)
          stat = File.lstat(file)
          raise Error, "历史记录必须是独立的本地文件。" unless stat.file? && stat.nlink == 1
          [id, stat.mtime]
        end.sort_by(&:last).reverse
      end

      def archive(post, reason)
        dir = directory(post[:path], create: true)
        id = post[:revision]
        older = entries(dir).reject { |key, _| key == id }
        # One file per content hash. Re-archiving a version refreshes its date.
        Tempfile.create([".snapshot-", ".tmp"], dir) do |file|
          file.write(JSON.generate(post.slice(:title, :source).merge(reason: reason)))
          file.close
          File.rename(file.path, File.join(dir, "#{id}.json"))
        end
        older.drop(LIMIT - 1).each { |key, _| File.unlink(File.join(dir, "#{key}.json")) }
      end

      def list(path)
        dir = directory(path)
        entries(dir).map { |id, time| load_snapshot(dir, id, time).except(:source) }
      end

      def version(path, id)
        dir = directory(path)
        item = entries(dir).assoc(id)
        raise Error, "此版本不存在或已过期。" unless item
        load_snapshot(dir, *item)
      end

      def load_snapshot(dir, id, time)
        file = File.join(dir, "#{id}.json")
        contents = File.open(file, File::RDONLY | File::NOFOLLOW, encoding: "UTF-8") do |io|
          stat = io.stat
          raise Error, "历史记录必须是独立的本地文件。" unless stat.file? && stat.nlink == 1
          io.read
        end
        entry = JSON.parse(contents)
        unless entry.is_a?(Hash) && entry["source"].is_a?(String) && Digest::SHA256.hexdigest(entry["source"]) == id
          raise Error, "历史版本校验失败，未修改原文。"
        end
        { id: id, title: entry["title"], source: entry["source"], size: entry["source"].bytesize,
          created_at: time.utc.iso8601(6), reason: entry["reason"] }
      rescue JSON::ParserError
        raise Error, "历史记录格式有误，未修改原文。"
      end
    end
    private_constant :History
  end
end
