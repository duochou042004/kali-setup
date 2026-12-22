#!/usr/bin/env bash
# tests/smoke.sh - Smoke test chạy TOÀN BỘ kali-setup.sh trong container (root), dùng cho CI và local.
#
#   podman run --rm -v "$PWD:/src:ro" ubuntu:26.04 bash /src/tests/smoke.sh
#   podman run --rm -e KALI_SETUP_CONTAINER=docker -v "$PWD:/src:ro" debian:13 bash /src/tests/smoke.sh
#   (hoặc: tests/run-local.sh)
#
# Tạo user thường có sudo, chạy install.sh bản cục bộ trong pty (giống người dùng thật gõ lệnh),
# rồi kiểm tra kết quả. Container không phải máy thật nên giả lập vài thứ máy thật luôn có.
set -uo pipefail

SRC="${1:-/src}"
export DEBIAN_FRONTEND=noninteractive TZ=UTC
. /etc/os-release
# Debian: bước container hỏi Podman/Docker => chọn sẵn để test không phải chờ (mặc định podman)
ENGINE=podman
[[ "$ID" == debian ]] && ENGINE="${KALI_SETUP_CONTAINER:-podman}"

fail=0
check() {  # check "mô tả" lệnh...
  if "${@:2}" >/dev/null 2>&1; then echo "  ✓ $1"; else echo "  ✗ $1"; fail=1; fi
}

echo "::group::Chuẩn bị container ($PRETTY_NAME${ENGINE:+, $ENGINE})"
ln -fs /usr/share/zoneinfo/UTC /etc/localtime
if [[ "$ID" == fedora ]]; then
  # CI đôi khi gặp mirror Fedora ~20 KB/s: dnf mặc định chỉ bỏ mirror khi < 1 KB/s (minrate=1000) nên
  # treo tới hết 30 phút của job. Trong container test: < 100 KB/s suốt 15s thì chuyển mirror khác.
  printf '[main]\nminrate=100k\ntimeout=15\n' > /etc/dnf/libdnf5.conf.d/90-smoke-test.conf
  # Fedora Workstation có sẵn sudo, script (util-linux), desktop GNOME; image fedora thì tối giản.
  # gnome-shell tối giản (không weak deps) để test bước "GNOME giống Kali" như Debian.
  dnf install -y -q --setopt=install_weak_deps=False sudo util-linux-script tzdata gnome-shell >/dev/null || exit 1
  # Fedora Workstation (gói fedora-release-identity-workstation) có override KHÔNG đánh số chỉ bật
  # background-logo; image fedora không có => giả lập, để test override của script thắng được nó.
  # Kèm file override tên cũ của bản <= v1.5.0 (90_...) để test chạy lại script thì file cũ bị xóa.
  schemas=/usr/share/glib-2.0/schemas
  printf '%s\n' '[org.gnome.shell]' "enabled-extensions=['background-logo@fedorahosted.org']" \
    > "$schemas/org.gnome.shell.gschema.override"
  printf '%s\n' '[org.gnome.shell]' "enabled-extensions=['apps-menu@gnome-shell-extensions.gcampax.github.com']" \
    > "$schemas/90_kali-setup.gschema.override"
  glib-compile-schemas "$schemas" 2>/dev/null || exit 1
else
  pkgs=(sudo tzdata)
  # Kali bản cài đầy đủ luôn có sẵn những gói này (image kali-rolling thì tối giản)
  [[ "$ID" == kali ]] && pkgs+=(zsh zsh-autosuggestions zsh-syntax-highlighting command-not-found
                                 curl wget git gnupg zip unzip im-config ca-certificates)
  apt-get update -qq && apt-get install -y -qq "${pkgs[@]}" >/dev/null || exit 1

  # Máy thật: journald có sẵn (im-config ghi log qua systemd-cat).
  dpkg-divert --local --rename --add /usr/bin/systemd-cat >/dev/null
  printf '#!/bin/sh\n# stub cho container: bỏ các option của systemd-cat, chạy lệnh\nwhile [ "${1#-}" != "$1" ]; do case "$1" in -p|-t) shift;; esac; shift; done\n"$@" >&2\n' \
    > /usr/bin/systemd-cat && chmod +x /usr/bin/systemd-cat
fi
# Máy thật: udev tạo group kvm
groupadd -f -r kvm   # system group như udev tạo (group thường làm postinst của udev lỗi)

# Bước "Chrome + fcitx5": Kali = máy đã cài Chrome (giả lập shortcut của gói google-chrome-stable)
# để test nhánh cấu hình; Ubuntu/Debian = máy cài mới chưa có Chrome để test nhánh "bỏ qua".
if [[ "$ID" == kali ]]; then
  mkdir -p /usr/share/applications
  printf '%s\n' '[Desktop Entry]' 'Exec=/usr/bin/google-chrome-stable %U' \
    '[Desktop Action new-window]' 'Exec=/usr/bin/google-chrome-stable' \
    '[Desktop Action new-private-window]' 'Exec=/usr/bin/google-chrome-stable --incognito' \
    > /usr/share/applications/google-chrome.desktop
fi

# Máy đã chạy bản cũ (<= v1.5.x): glab lấy từ repo WakeMeOps => giả lập file của nó trên Kali
# để test bước duo-apt gỡ repo cũ (nội dung chỉ là comment, apt bỏ qua)
if [[ "$ID" == kali ]]; then
  mkdir -p /etc/apt/keyrings
  echo '# wakemeops (giả lập bản cũ)' > /etc/apt/sources.list.d/wakemeops.list
  : > /etc/apt/keyrings/wakemeops-keyring.asc
fi

# Bước "GNOME giống Kali" (Debian, Fedora): giả lập máy có desktop GNOME (cài gnome-shell tối giản)
if [[ "$ID" == debian ]]; then
  apt-get install -y -qq --no-install-recommends gnome-shell >/dev/null || exit 1
fi

# Debian nhánh Docker: giả lập máy đã tự thêm trixie-backports bằng tay (.list) => script phải dùng lại,
# không khai báo trùng. Nhánh Podman: máy chưa có, script tự thêm.
if [[ "$ID" == debian && "$ENGINE" == docker ]]; then
  echo "deb http://deb.debian.org/debian ${VERSION_CODENAME}-backports main" \
    > "/etc/apt/sources.list.d/${VERSION_CODENAME}-backports.list"
fi

useradd -m -s /bin/bash tester
[[ "$ID" == kali ]] && chsh -s /usr/bin/zsh tester
printf 'tester ALL=(ALL) NOPASSWD:ALL\nDefaults env_keep += "DEBIAN_FRONTEND TZ"\n' > /etc/sudoers.d/tester
cp -r "$SRC" /home/tester/kali-setup && chown -R tester: /home/tester/kali-setup
echo "::endgroup::"

echo "::group::Chạy install.sh (pty)"
# script(1) tạo pty để install.sh có /dev/tty như khi người dùng chạy trong terminal
script -qec "sudo -u tester -i env KALI_SETUP_CONTAINER=$ENGINE ./kali-setup/install.sh" /dev/null </dev/null
rc=$?
echo "::endgroup::"
echo "install.sh exit code: $rc (là mã của 'sudo reboot' cuối script - luôn lỗi trong container)"

log="$(sed 's/\x1b\[[0-9;]*m//g' /home/tester/kali-setup.log)"
mapfile -t failed < <(awk '/^Các bước lỗi:/{f=1; next} f && /^  - /{sub(/^  - /,""); print; next} f && !/^  - /{f=0}' <<<"$log")

echo "Kết quả ($PRETTY_NAME, $ENGINE):"
check "đã chạy tới phần Tổng kết" grep -q '^==> Tổng kết' <<<"$log"
# Không chấp nhận bước lỗi nào: bước không áp dụng được phải báo "bỏ qua" (⊘), không phải lỗi
for s in "${failed[@]}"; do echo "  ✗ bước lỗi: $s"; fail=1; done
(( ${#failed[@]} )) || echo "  ✓ không có bước nào lỗi"
awk '/^Các bước bỏ qua/{f=1; next} f && /^  ⊘ /{sub(/^  ⊘ /,"  ~ bỏ qua: "); print; next} {f=0}' <<<"$log"

if [[ "$ID" == kali ]]; then
  check "Chrome đã cài: shortcut được cấu hình fcitx5" \
    grep -q 'Exec=env GTK_IM_MODULE=fcitx /usr/bin/google-chrome-stable --ozone-platform=x11 --incognito' \
    /home/tester/.local/share/applications/google-chrome.desktop
else
  check "Chrome chưa cài: bước Chrome được bỏ qua có lý do" \
    grep -q '^  ⊘ Chrome + fcitx5: chưa cài Google Chrome' <<<"$log"
fi

if [[ "$ID" == debian || "$ID" == fedora ]]; then
  ext=/usr/share/gnome-shell/extensions
  enabled="$(GSETTINGS_BACKEND=memory gsettings get org.gnome.shell enabled-extensions 2>/dev/null)"
  echo "  enabled-extensions: $enabled"
  check "GNOME: có file gsettings override" test -f /usr/share/glib-2.0/schemas/zz_kali-setup.gschema.override
  check "GNOME: đã xóa override tên cũ (90_)" test ! -e /usr/share/glib-2.0/schemas/90_kali-setup.gschema.override
  check "GNOME: không có cảnh báo mặc định thiếu extension" bash -c '! grep -q "$1" "$2"' _ \
    "mặc định hệ thống vẫn chưa bật" /home/tester/kali-setup.log
  uuids=(apps-menu@gnome-shell-extensions.gcampax.github.com dash-to-dock@micxgx.gmail.com
         user-theme@gnome-shell-extensions.gcampax.github.com tiling-assistant@leleat-on-github
         system-monitor@gnome-shell-extensions.gcampax.github.com
         drive-menu@gnome-shell-extensions.gcampax.github.com
         places-menu@gnome-shell-extensions.gcampax.github.com top-panel-vpnip@kali.org)
  # Fedora: không có DING; AppIndicator giữ UUID gốc
  if [[ "$ID" == debian ]]; then
    uuids+=(ding@rastersoft.com ubuntu-appindicators@ubuntu.com)
    major="$(dpkg-query -W -f='${Version}' gnome-shell)"; major="${major%%.*}"
  else
    uuids+=(appindicatorsupport@rgcjonas.gmail.com)
    major="$(rpm -q --qf '%{VERSION}' gnome-shell)"; major="${major%%.*}"
    check "GNOME: theme GTK3 adw-gtk3-dark như Kali" bash -c \
      '[[ "$(GSETTINGS_BACKEND=memory gsettings get org.gnome.desktop.interface gtk-theme)" == *adw-gtk3-dark* ]]'
  fi
  for u in "${uuids[@]}"; do
    check "GNOME: cài + bật $u" bash -c "[[ -d '$ext/$u' && \"\$1\" == *\"'$u'\"* ]]" _ "$enabled"
  done
  check "GNOME: VPN IP khai báo GNOME $major" grep -q "\"$major\"" "$ext/top-panel-vpnip@kali.org/metadata.json"
  check "GNOME: nút minimize/maximize" bash -c \
    '[[ "$(GSETTINGS_BACKEND=memory gsettings get org.gnome.desktop.wm.preferences button-layout)" == *minimize,maximize* ]]'
  check "GNOME: dark mode" bash -c \
    '[[ "$(GSETTINGS_BACKEND=memory gsettings get org.gnome.desktop.interface color-scheme)" == *prefer-dark* ]]'
fi

check "shell đăng nhập là zsh" bash -c '[[ "$(getent passwd tester | cut -d: -f7)" == */zsh ]]'
check "file ~/.zshrc kiểu Kali" grep -q PROMPT_ALTERNATIVE /home/tester/.zshrc
check "nvm được nạp trong ~/.zshrc" grep -q NVM_DIR /home/tester/.zshrc
check "SDKMAN được nạp trong ~/.zshrc" grep -q sdkman-init /home/tester/.zshrc
if [[ "$ID" == fedora ]]; then
  check "/etc/zprofile nạp /etc/profile" grep -q 'source /etc/profile' /etc/zprofile
  check "fcitx5 là bộ gõ mặc định (imsettings)" test -L /home/tester/.config/imsettings/xinputrc
elif [[ "$ID" != kali ]]; then
  check "/etc/zsh/zprofile nạp /etc/profile" grep -qxF "emulate sh -c '. /etc/profile'" /etc/zsh/zprofile
fi
check "công cụ CLI: wl-copy xclip python pip pip3 shellcheck pipx" \
  bash -c 'for c in wl-copy xclip python pip pip3 shellcheck pipx; do command -v $c || exit 1; done; python -c "import jsonschema"'
check "công cụ CLI: yamllint, PyYAML, qemu-user (aarch64)" \
  bash -c 'command -v yamllint && python -c "import yaml" && { command -v qemu-aarch64 || command -v qemu-aarch64-static; }'
check "fzf: ~/.zshrc nạp đúng 1 lần" bash -c '[[ "$(grep -c "fzf --zsh" /home/tester/.zshrc)" == 1 ]]'
if [[ "$ID" == debian ]]; then
  bpo="${VERSION_CODENAME}-backports"
  for p in git git-man curl libcurl4t64 libcurl3t64-gnutls shellcheck wl-clipboard; do
    check "backports: $p từ $bpo" bash -c \
      'v=$(dpkg-query -W -f="\${Version}" "$1") && apt-cache policy "$1" | grep -A1 -F "*** $v " | grep -qF " $2/"' _ "$p" "$bpo"
  done
  check "backports: khai báo đúng 1 file" bash -c '[[ "$(grep -rl "$1" /etc/apt/sources.list.d | wc -l)" == 1 ]]' _ "$bpo"
  check "backports: apt không báo repo trùng" bash -c '! apt-get update 2>&1 | grep "configured multiple times"'
  # Ngoài các gói được chọn, chỉ thư viện chúng cần (lib*, vd libngtcp2 của curl) được lấy từ backports
  echo "  từ backports: $(dpkg-query -W -f='${Package} ${Version}\n' | awk '/~bpo/ {printf "%s ", $1}')"
  extra="$(dpkg-query -W -f='${Package} ${Version}\n' | grep '~bpo' \
    | grep -Ev '^(git|git-man|curl|shellcheck|wl-clipboard|lib[^ ]*) ')"
  if [[ -z "$extra" ]]; then echo "  ✓ backports: không kéo theo gói khác (trừ thư viện)"; else echo "  ✗ backports kéo theo: $extra"; fail=1; fi
fi
check "python -m venv dùng được" \
  bash -c 'd=$(mktemp -d) && python -m venv "$d/v" && "$d/v/bin/pip" --version && rm -rf "$d"'
if [[ "$ID" != kali ]]; then
  # Ubuntu/Debian/Fedora cài mới không có Java/.NET => các bước gỡ/dọn được bỏ qua có lý do
  check "$NAME: bước gỡ Java bỏ qua có lý do" grep -Eq '^  ⊘ Gỡ Java cũ \((apt|dnf)\): .*không có sẵn Java' <<<"$log"
  check "$NAME: bước gỡ .NET 6 bỏ qua có lý do" grep -q '^  ⊘ Gỡ .NET 6: .*không có sẵn .NET 6' <<<"$log"
fi
if [[ "$ID" != fedora ]]; then
  duo=https://pub-5a5f631b04af4b0686866d0ba0481674.r2.dev
  check "duo-apt: khóa đúng 1 primary + fingerprint đã công bố" bash -c \
    '[[ "$(gpg --show-keys --with-colons /etc/apt/keyrings/duo-apt.asc | awk -F: '"'"'$1=="pub"{n++} $1=="fpr"&&!f{f=$10} END{print n" "f}'"'"')" == "1 51EEBF678BE022FD727AD9DC5A4A644D537FC837" ]]'
  check "duo-apt: repo + pin" bash -c 'grep -q "^URIs: '"$duo"'" /etc/apt/sources.list.d/duo-apt.sources && grep -q "o=duo-apt" /etc/apt/preferences.d/duo-apt'
  for p in glab gitleaks osv-scanner rclone pipx fzf lazygit actionlint; do
    check "duo-apt: $p cài từ duo-apt" bash -c \
      'v=$(dpkg-query -W -f="\${Version}" "$1") && apt-cache policy "$1" | grep -A1 -F "*** $v " | grep -qF "$2"' _ "$p" "$duo"
  done
  check "đã gỡ repo WakeMeOps" bash -c '! ls /etc/apt/sources.list.d/wakemeops* /etc/apt/keyrings/wakemeops* 2>/dev/null | grep -q .'
  check "trivy: repo aquasecurity" grep -q 'aquasecurity.github.io/trivy-repo/deb generic main' /etc/apt/sources.list.d/trivy.list
  check "trivy: cài từ repo Aqua (không phải gói của distro)" bash -c \
    'v=$(dpkg-query -W -f="\${Version}" trivy) && apt-cache policy trivy | grep -A1 -F "*** $v " | grep -qF aquasecurity.github.io'
fi
check "semgrep cài qua pipx của user" sudo -u tester -H bash -c 'pipx list --short | grep -q "^semgrep "'
if [[ "$ENGINE" == docker ]]; then
  check "Docker: tester trong nhóm docker" bash -c 'id -nG tester | grep -qw docker'
  check "Docker: repo download.docker.com" grep -q 'download.docker.com/linux/debian' /etc/apt/sources.list.d/docker.sources
  check "Docker: không cài podman" bash -c '! command -v podman'
fi

# Chạy trong zsh đăng nhập + tương tác, như mở terminal mới sau khi reboot
{ echo "ENGINE=$ENGINE"; cat <<'EOF'
for c in java node npm corepack pnpm dotnet gh glab gitleaks osv-scanner rclone pipx fzf lazygit actionlint semgrep trivy $ENGINE; do
  command -v $c >/dev/null || { echo "thiếu $c"; exit 1; }
done
echo "  java   : $(java -version 2>&1 | head -1)"
echo "  node   : $(node -v)   pnpm: $(pnpm -v)   dotnet: $(dotnet --version)"
[[ "$(node -v)" == v26.* ]] || { echo "node không phải 26.x"; exit 1; }
echo "  gh     : $(gh --version | head -1)"
echo "  glab   : $(glab --version | head -1)   pipx: $(pipx --version)"
echo "  scan   : gitleaks $(gitleaks version)   osv-scanner $(osv-scanner --version | head -1 | awk '{print $NF}')"
echo "  scan   : semgrep $(semgrep --version)   $(trivy --version | head -1)   $(rclone version | head -1)"
echo "  tui    : fzf $(fzf --version)   actionlint $(actionlint -version | head -1)"
echo "  git    : $(git --version)   $(curl --version | head -1 | cut -d' ' -f1,2)"
echo "  $ENGINE : $($ENGINE --version)"
[[ $ENGINE != docker ]] || docker compose version || { echo "thiếu docker compose"; exit 1; }
echo "  prompt : $PROMPT_ALTERNATIVE"
EOF
} > /tmp/tools.zsh
chmod 644 /tmp/tools.zsh
if sudo -u tester -H zsh -lic 'source /tmp/tools.zsh' </dev/null 2>/dev/null; then
  echo "  ✓ java/node 26/pnpm/dotnet/gh/glab/scanner/$ENGINE chạy được từ zsh"
else
  echo "  ✗ thiếu công cụ trong zsh"; fail=1
fi

# Chạy lại script trên máy đã cài xong: không bước nào lỗi, không gỡ .NET 10, không xóa dữ liệu dotnet của user
echo "::group::Chạy install.sh lần 2"
sudo -u tester -H bash -c 'mkdir -p ~/.dotnet/tools ~/.nuget/packages && touch ~/.dotnet/tools/giu-lai ~/.nuget/packages/giu-lai'
host_time() { if [[ "$ID" == fedora ]]; then rpm -q --qf '%{INSTALLTIME}' dotnet-host; else stat -c %Y /var/lib/dpkg/info/dotnet-host*.list; fi; }
before="$(host_time)"
rm -f /home/tester/kali-setup.log
script -qec "sudo -u tester -i env KALI_SETUP_CONTAINER=$ENGINE ./kali-setup/install.sh" /dev/null </dev/null
echo "::endgroup::"
log="$(sed 's/\x1b\[[0-9;]*m//g' /home/tester/kali-setup.log)"
echo "Kết quả chạy lần 2:"
check "lần 2: đã chạy tới phần Tổng kết" grep -q '^==> Tổng kết' <<<"$log"
check "lần 2: không có bước nào lỗi" bash -c '! grep -q "^Các bước lỗi:" <<<"$1"' _ "$log"
check "lần 2: .NET 10 không bị gỡ rồi cài lại" test -n "$before" -a "$before" = "$(host_time)"
check "lần 2: dotnet vẫn chạy" sudo -u tester -H zsh -lic '[[ "$(dotnet --version)" == 10.* ]]'
check "lần 2: giữ ~/.dotnet/tools và ~/.nuget của user" \
  test -e /home/tester/.dotnet/tools/giu-lai -a -e /home/tester/.nuget/packages/giu-lai
check "lần 2: fzf vẫn chỉ nạp 1 lần" bash -c '[[ "$(grep -c "fzf --zsh" /home/tester/.zshrc)" == 1 ]]'

(( fail )) && echo "SMOKE TEST: FAIL" || echo "SMOKE TEST: PASS"
exit "$fail"
