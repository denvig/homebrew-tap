class Denvig < Formula
  desc "A CLI tool to consistently manage cross-discipline projects"
  homepage "https://denvig.com"
  url "https://registry.npmjs.org/denvig/-/denvig-0.7.10.tgz"
  sha256 "936d1c8d1609ff2f1d1a1399de9d112133ae7c2e4d346c88b823ccff74967e48"
  license "MIT"

  livecheck do
    url "https://registry.npmjs.org/denvig/latest"
    strategy :json do |json|
      json["version"]
    end
  end

  depends_on "node"

  # denvig depends on the first-party @denvig/cli, @denvig/sdk and @denvig/tui packages
  # (the last one transitively, via @denvig/cli), which are published in the
  # same release as denvig itself. Homebrew's npm install injects a
  # --min-release-age cooldown that rejects these freshly published deps with an ETARGET
  # "no matching version ... with a date before" error. npm has no per-package cooldown
  # exemption, so we vendor the three first-party tarballs here and install them from disk;
  # the third-party deps (node-forge, semver, tui, yaml, zod) still resolve from the registry
  # under the normal cooldown. These must be bumped in lockstep with the denvig url above
  # (the update-formula workflow does this automatically).
  resource "denvig-cli" do
    url "https://registry.npmjs.org/@denvig/cli/-/cli-0.7.10.tgz", using: :nounzip
    sha256 "fb2f5c9226b79259410c13b5d7f73949896e7b4f9cd848fb5bac0f55acca599f"
  end

  resource "denvig-sdk" do
    url "https://registry.npmjs.org/@denvig/sdk/-/sdk-0.7.10.tgz", using: :nounzip
    sha256 "64fa16c31f8496111baea56e0ef73790dc71a317b68eff4aee5a9badacf9b738"
  end

  resource "denvig-tui" do
    url "https://registry.npmjs.org/@denvig/tui/-/tui-0.7.10.tgz", using: :nounzip
    sha256 "d1fdee99e583baaa38637726384a6afda0246f36e9f478188782d384e99b1002"
  end

  def install
    # Stage the first-party tarballs without extraction.
    vendor = buildpath/"homebrew-vendor"
    vendor.mkpath
    resource("denvig-cli").stage { cp Dir["*"].first, vendor/"denvig-cli.tgz" }
    resource("denvig-sdk").stage { cp Dir["*"].first, vendor/"denvig-sdk.tgz" }
    resource("denvig-tui").stage { cp Dir["*"].first, vendor/"denvig-tui.tgz" }

    # Repoint denvig's own @denvig/* dependencies at the vendored tarballs. A file: dep is
    # installed from disk and skips npm's release-age cooldown, while third-party deps
    # still resolve from the registry under it. (npm refuses an `overrides` entry for a
    # direct dependency, so we rewrite the dependency specs directly.) @denvig/tui is only
    # a dependency of @denvig/cli, so this adds it at the top level, where npm dedupes to it.
    package = buildpath/"package.json"
    pkg_json = JSON.parse(package.read)
    pkg_json["dependencies"]["@denvig/cli"] = "file:#{vendor}/denvig-cli.tgz"
    pkg_json["dependencies"]["@denvig/sdk"] = "file:#{vendor}/denvig-sdk.tgz"
    pkg_json["dependencies"]["@denvig/tui"] = "file:#{vendor}/denvig-tui.tgz"
    package.atomic_write(JSON.pretty_generate(pkg_json))

    system "npm", "install", *std_npm_args
    bin.install_symlink libexec.glob("bin/*")

    generate_completions_from_executable(bin/"denvig", "shell", "completions", shells: [:zsh])
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/denvig --version")
  end
end
