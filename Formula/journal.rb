class Journal < Formula
  desc     "A local-first curiosity journal with privacy-preserving redaction"
  homepage "https://github.com/tadigotla/curiosity-journal"
  url      "https://github.com/tadigotla/curiosity-journal/archive/refs/tags/v0.1.0.tar.gz"
  sha256   "0000000000000000000000000000000000000000000000000000000000000000" # TODO: update on release
  license  "MIT"
  head     "https://github.com/tadigotla/curiosity-journal.git", branch: "main"

  depends_on xcode: ["15.0", :build]

  def install
    system "swift", "build", "-c", "release", "--disable-sandbox"
    bin.install ".build/release/CLI" => "journal"
  end

  test do
    system bin/"journal", "--help"
  end
end
