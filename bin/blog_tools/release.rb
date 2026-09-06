# frozen_string_literal: true

require "open3"
require "securerandom"
require "net/http"
require_relative "release_build"

module Blog
  # A release always starts at the checked remote main. A separate index keeps
  # the user's staged files, working tree and private drafts out of the commit.
  class Release
    REPO = "bebetterest/bebetterest.github.io"
    BRANCH = "refs/heads/main"
    GIT_ENV = {
      "GIT_TERMINAL_PROMPT" => "0", "GIT_NO_LAZY_FETCH" => "1",
      "GIT_DIR" => nil, "GIT_WORK_TREE" => nil, "GIT_COMMON_DIR" => nil,
      "GIT_OBJECT_DIRECTORY" => nil, "GIT_ALTERNATE_OBJECT_DIRECTORIES" => nil,
      "GIT_CONFIG_COUNT" => nil, "GIT_CONFIG_PARAMETERS" => nil, "GIT_NO_REPLACE_OBJECTS" => "1",
      "GIT_SSH_COMMAND" => "ssh -o UseKeychain=no -o AddKeysToAgent=no -o BatchMode=yes " \
        "-o StrictHostKeyChecking=yes -o UpdateHostKeys=no -o ConnectTimeout=10 -o ServerAliveInterval=10 -o ServerAliveCountMax=2"
    }.freeze

    def initialize
      @guard = Mutex.new
      @plans = {}
    end

    def info(path)
      post = Posts.read(path)
      target = path.sub("_drafts/", "_posts/")
      base = git("rev-parse", "HEAD").strip
      entry = git("ls-tree", base, "--", target)
      raise Posts::Error, "主分支存在同名特殊文件。" unless entry.empty? || entry.start_with?("100644 blob ")
      old = Posts.parse(target, git("show", "#{base}:#{target}")) unless entry.empty?
      receipt = @last if @last && @last[:sha] == base && @last[:target] == target
      { base: base, target: target, tracked: !!old, changed: old&.fetch(:revision) != post[:revision], receipt: receipt,
        url: old ? old[:url] : post[:url], title: post[:title], path: path, revision: post[:revision] }
    end

    def prepare(path, revision, operation)
      raise Posts::Error, "不支持此发布操作。" unless %w[publish unpublish].include?(operation)
      plan = info(path)
      post = verify(plan, revision)
      removing = operation == "unpublish"
      if removing
        raise Posts::Error, "该文章不在主分支中。" unless plan[:tracked] && path == plan[:target]
        plan[:action] = "unpublish"
      else
        raise Posts::Error, "已提交过相同内容。" unless plan[:changed]
        raise Posts::Error, "更新时请保留原网址。" unless post[:url] == plan[:url]
        Posts.validate_publishable(post)
        plan[:action] = plan[:tracked] ? "update" : "publish"
      end
      verify_remote(plan)
      Dir.mktmpdir("desk-candidate-") do |tmp|
        dir = File.join(tmp, "source")
        Dir.mkdir(dir)
        archive = File.join(tmp, "source.tar")
        git("archive", "--format=tar", "--output=#{archive}", plan[:base])
        raise Posts::Error, "无法展开发布副本。" unless system("tar", "-xf", archive, "-C", dir)
        file = File.join(dir, plan[:target])
        raise Posts::Error, "文章路径不能是链接。" if File.symlink?(File.dirname(file)) || File.symlink?(file)
        Dir.mkdir(File.dirname(file)) unless File.directory?(File.dirname(file))
        removing ? File.unlink(file) : File.binwrite(file, post[:source])
        plan[:checks] = check_build(dir, plan[:url], !removing)
      end
      verify(plan, revision)
      token = SecureRandom.hex(32)
      @guard.synchronize do
        @plans.delete_if { |_, (_, expiry)| expiry <= Time.now }
        @plans[token] = [plan, Time.now + 600]
      end
      plan.merge(token: token)
    end

    def execute(token)
      @guard.synchronize do
        plan, expiry = @plans.delete(token)
        raise Posts::Error, "发布确认已失效，请重新检查。" unless plan && Time.now < expiry
        verify_remote(plan)
        post = verify(plan, plan[:revision])
        sha = commit(plan, post)
        verify(plan, plan[:revision])
        push_commit(plan[:base], sha)
        # The remote has accepted this exact commit. Never report a failed
        # local reconciliation as a failed push or repeat the external action.
        result = { sha: sha, action: plan[:action], url: plan[:url] }
        begin
          verify(plan, plan[:revision])
          git("update-ref", "-m", "Writing desk: #{plan[:action]}", BRANCH, sha, plan[:base])
          git("restore", "--staged", "--source=#{sha}", "--", plan[:target])
          result[:post] = if plan[:action] == "unpublish"
                            Posts.unready(post[:path], post[:revision])
                          elsif post[:path].start_with?("_drafts/")
                            Posts.ready(post[:path], post[:revision])
                          else
                            post
                          end
        rescue Posts::Error, SystemCallError
          result[:warning] = "GitHub 已接收提交，但本地分支、暂存区或文稿发生变化，未完成同步。请让 agent 核对，勿重复推送。"
        end
        @last = result.except(:post).merge(target: plan[:target])
        result
      end
    end

    def status(sha)
      raise Posts::Error, "提交编号无效。" unless /\A[0-9a-f]{40}\z/.match?(sha)
      uri = URI("https://api.github.com/repos/#{REPO}/actions/workflows/deploy.yml/runs?event=push&head_sha=#{sha}")
      res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 8) do |http|
        http.get(uri.request_uri, "User-Agent" => "Local-Writing-Desk", "Accept" => "application/vnd.github+json")
      end
      raise Posts::Error, "暂时无法查询部署，请打开 GitHub Actions 查看。" unless res.is_a?(Net::HTTPSuccess)
      run = JSON.parse(res.body).fetch("workflow_runs").find { |r| r["head_sha"] == sha && r["head_branch"] == "main" }
      { state: run ? (run["conclusion"] || run["status"]) : "queued", run: run&.fetch("id") }
    rescue IOError, Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError, JSON::ParserError, KeyError
      raise Posts::Error, "无法连接 GitHub Actions，请稍后再查。"
    end

    private

    def expected_remote
      "git@github.com:#{REPO}.git"
    end

    def check_build(dir, url, present)
      ReleaseBuild.check(dir, url: url, present: present)
    end

    def git(*args, input: "", index: nil)
      protocol = expected_remote.start_with?("/") ? "file" : "ssh"
      # Narrow the inherited transport allowlist, never lift a caller's ban.
      protocol = "" unless ENV.fetch("GIT_ALLOW_PROTOCOL", protocol).split(":").include?(protocol)
      env = GIT_ENV.merge("GIT_INDEX_FILE" => index, "GIT_ALLOW_PROTOCOL" => protocol)
      out, _, status = Open3.capture3(env, "git", "-c", "credential.helper=", "-c", "remote.origin.mirror=false",
        "-c", "push.pushOption=", *args, stdin_data: input)
      raise Posts::Error, "Git #{args.first} 未成功，请检查仓库、SSH 权限和网络。" unless status.success?
      out
    end

    def verify(plan, revision)
      post = Posts.read(plan[:path])
      raise Posts::Conflict, "文稿已变化，请重新加载。" unless post[:revision] == revision && revision == plan[:revision]
      unless git("symbolic-ref", "HEAD").strip == BRANCH && git("rev-parse", "HEAD").strip == plan[:base]
        raise Posts::Error, "请先回到 main 分支并重新检查。"
      end
      unless git("diff", "--cached", "--name-only", plan[:base], "--", plan[:target]).empty?
        raise Posts::Error, "这篇文章在 Git 暂存区已有修改，请先处理。"
      end
      other = plan[:path].start_with?("_drafts/") ? plan[:target] : plan[:path].sub("_posts/", "_drafts/")
      Posts.validate_path(other)
      if File.exist?(other) || (plan[:tracked] && plan[:target] != plan[:path])
        raise Posts::Error, "另一目录或主分支已有同名稿件，请先检查。"
      end
      post
    end

    def verify_origin
      urls = [git("remote", "get-url", "--all", "origin"), git("remote", "get-url", "--push", "--all", "origin")]
      helper = git("config", "--default=", "--get", "remote.origin.vcs")
      unless helper == "\n" && urls.all? { |url| url == "#{expected_remote}\n" }
        raise Posts::Error, "请先检查 origin，写作台仅支持本站的 GitHub SSH 仓库。"
      end
    end

    def remote_head
      verify_origin
      refs = git("ls-remote", "--exit-code", "--upload-pack=git-upload-pack", "origin", BRANCH)
      refs[/\A([0-9a-f]{40})\t#{BRANCH}\n\z/, 1]
    end

    def verify_remote(plan)
      raise Posts::Error, "本地与远端 main 不一致。请先让 agent 同步，写作台不会强制推送。" unless remote_head == plan[:base]
    end

    def push_commit(base, sha)
      # Require a single direct child AND an exact old ref. A normal fast-forward
      # alone could recreate a branch deleted after the last remote check.
      unless git("rev-list", "--parents", "-n", "1", sha).strip == "#{sha} #{base}"
        raise Posts::Error, "提交的父版本与预检不一致，已停止。"
      end
      verify_origin
      begin
        git("push", "--no-follow-tags", "--no-recurse-submodules", "--receive-pack=git-receive-pack",
          "--force-with-lease=#{BRANCH}:#{base}", "origin", "#{sha}:#{BRANCH}")
      rescue Posts::Error
        # SSH can disconnect after the server accepts. Never retry the push.
      end
      begin
        return if remote_head == sha
      rescue Posts::Error
        # Treat an unavailable read-back exactly like an unexpected remote tip.
      end
      raise Posts::Error, "推送未确认。请先核对 GitHub 的 main 分支，未移动本地稿件。"
    end

    def commit(plan, post)
      target = plan[:target]
      Dir.mktmpdir("desk-index-") do |tmp|
        index = File.join(tmp, "index")
        git("read-tree", plan[:base], index: index)
        if plan[:action] == "unpublish"
          git("update-index", "--force-remove", "--", target, index: index)
        else
          blob = git("hash-object", "-w", "--stdin", input: post[:source]).strip
          git("update-index", "--add", "--cacheinfo", "100644", blob, target, index: index)
        end
        tree = git("write-tree", index: index).strip
        changed = git("diff", "--name-only", "-z", plan[:base], tree).split("\0")
        raise Posts::Error, "提交中包含非目标文件，已停止。" unless changed == [target]
        verb = { "publish" => "Publish", "update" => "Update", "unpublish" => "Unpublish" }.fetch(plan[:action])
        message = "#{verb} blog post #{File.basename(target, '.md')}\n\nCo-Authored-By: GPT 6 <codex@openai.com>\n"
        git("commit-tree", tree, "-p", plan[:base], input: message).strip
      end
    end
  end
end
