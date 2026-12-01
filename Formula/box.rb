# Сгенерировано scripts/formula.sh из internal/deps/deps.lock — не править руками.
# Обновление: scripts/formula.sh <версия> <sha256> > Formula/box.rb в репозитории tap.
class Box < Formula
  desc "Coding agents in a microVM without real tokens"
  homepage "https://github.com/viartemev/box"
  url "https://github.com/viartemev/box/archive/refs/tags/v0.1.5.tar.gz"
  sha256 "fd4aceb6e86422c0bbb569769575e009d7661d6ef352ca493709863b4313bece"
  license "MIT"
  version "0.1.5"

  bottle do
    root_url "https://github.com/viartemev/box/releases/download/v0.1.5"
    sha256 cellar: :any, arm64_tahoe: "f9111a35ccaf01dbe596a238b68be4c7be6c70e0860d3a8b0d1e3aee7207cf3c"
  end

  depends_on "go" => :build
  depends_on arch: :arm64 # microsandbox: microVM на libkrun, macOS Apple Silicon

  # microsandbox — сетевой стек VM и подмена заглушек на настоящие токены.
  resource "microsandbox" do
    url "https://github.com/superradcompany/microsandbox/releases/download/v0.7.14/microsandbox-darwin-aarch64.tar.gz"
    sha256 "9cc2bd2874cc1aa98cb139429a9482830b1e64b48255aa9f40a25b8979a23a9f"
  end

  # CoreDNS — резолвер песочниц: внутренние имена в корпоративный DNS, чужие в NXDOMAIN.
  resource "coredns" do
    url "https://github.com/coredns/coredns/releases/download/v1.15.0/coredns_1.15.0_darwin_arm64.tgz"
    sha256 "fd2836620676aa0c86f003e4ac7eebe0caa89eba6b0ca9ee82242ec39237eb4c"
  end

  def install
    # libkrunfw рядом с msb: msb ищет библиотеку по своему каталогу.
    resource("microsandbox").stage do
      libexec.install "msb", "libkrunfw.5.dylib"
    end
    resource("coredns").stage { libexec.install "coredns" }

    # Состояние box — вне Cellar, как и положено: ~/.box остаётся у установки
    # через install.sh, а у brew — var/box под префиксом. CoreDNS живёт в libexec,
    # внутри keg: box находит его сам и берёт через стабильный opt/box. Симлинк в
    # var/ не годится — файл вне keg ломает бутылку при переустановке.
    system "go", "build", "-trimpath", "-ldflags", "-s -w -X main.version=#{version}", "-o", libexec/"box-bin", "./cmd/box"
    # MSB_HOME не выставляется: microsandbox не работает из префикса, куда может
    # писать кто-то ещё ("catalog ancestor … permits path substitution"). msb и
    # libkrunfw лежат в libexec как источник, а box setup копирует их в ~/.microsandbox
    # (sandbox.EnsureMsb) — туда же, куда их ставит install.sh.
    (bin/"box").write_env_script libexec/"box-bin", BOX_HOME: var/"box"
  end

  def caveats
    <<~EOS
      Осталось настроить (роль, агенты, токены, резолвер :5353):

        box setup

      Свои сервисы и роли компании — каталогом поверх встроенного:

        box catalog source <URL git-репозитория>   # docs/catalog.md

      Обновление: brew upgrade box. Установка через install.sh и brew не мешают
      друг другу, но состояние у них разное: ~/.box и <prefix>/var/box.
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/box version")
  end
end
