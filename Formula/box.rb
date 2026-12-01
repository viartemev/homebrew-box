# Сгенерировано scripts/formula.sh из internal/deps/deps.lock — не править руками.
# Обновление: scripts/formula.sh <версия> <sha256> > Formula/box.rb в репозитории tap.
class Box < Formula
  desc "Coding agents in a microVM without real tokens"
  homepage "https://github.com/viartemev/box"
  url "https://github.com/viartemev/box/archive/refs/tags/v0.1.4.tar.gz"
  sha256 "d7b2c9ac47f543d8d56dafabff32dbf97863368f859aa66f8248e77f2d3c0ed5"
  license "MIT"
  version "0.1.4"

  bottle do
    root_url "https://github.com/viartemev/box/releases/download/v0.1.4"
    sha256 cellar: :any, arm64_tahoe: "0323c23e3287d5c142c5c99ec9ebda1a7e5a72d47ef7a8aa7c84e6f0084f0c3d"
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
    # через install.sh, а у brew — var/box под префиксом.
    (var/"box/bin").mkpath
    system "go", "build", "-trimpath", "-ldflags", "-s -w -X main.version=#{version}", "-o", libexec/"box-bin", "./cmd/box"
    # var/ переживает переустановку: старую ссылку убираем, иначе brew upgrade
    # падает на EEXIST.
    coredns = var/"box/bin/coredns"
    # var/ переживает установку: старая ссылка может висеть на снесённый keg.
    coredns.delete if coredns.symlink? || coredns.exist?
    coredns.make_relative_symlink(libexec/"coredns")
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
