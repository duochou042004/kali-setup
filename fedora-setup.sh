#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2034,SC2154
# fedora-setup.sh - Các bước setup cho Fedora (dnf/rpm), cho KẾT QUẢ giống Debian/Kali:
# zsh + .zshrc của Kali, công cụ CLI, Java/SDKMAN, .NET 10, Node 26 + pnpm, gh, glab + scanner, WARP,
# Podman, fcitx5, GNOME extension + tweak như Kali.
#
# File này KHÔNG chạy riêng: kali-setup.sh nhận diện ra Fedora thì nạp (source) file này để lấy
# danh sách bước STEPS và các hàm fedora_*. Khung chạy (banner, [n/N], log, skip, tổng kết, reboot)
# và các bước không phụ thuộc distro (install_java, install_node, git_config, setup_kvm,
# setup_chrome_fcitx, gnome_like_kali) nằm trong kali-setup.sh.
# (SC2034/SC2154: biến dùng/khai báo ở kali-setup.sh)

# Lỡ chạy trực tiếp ./fedora-setup.sh => chuyển sang kali-setup.sh cùng thư mục
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  exec bash "$(dirname -- "$0")/kali-setup.sh" "$@"
fi

STEPS=(
  "Chuẩn bị môi trường giống Kali (gói nền + zsh)|fedora_prepare_env"
  "Cài công cụ CLI (clipboard, Python, shellcheck, yamllint, qemu-user, pipx)|fedora_install_cli_tools"
  "Gỡ Java cũ (dnf)|fedora_remove_java"
  "Gỡ .NET 6|fedora_remove_dotnet6"
  "Dọn dẹp + xóa alternatives|fedora_cleanup"
  "Cài Java qua SDKMAN|install_java"
  "Cài .NET SDK 10|fedora_install_dotnet10"
  "Cài Node.js 26 LTS + pnpm qua nvm|install_node"
  "Cấu hình Git|git_config"
  "Cài GitHub CLI (gh)|fedora_install_gh"
  "Cài glab, lazygit, fzf, actionlint, scanner, rclone (dnf + GitHub)|fedora_install_scanners"
  "Cài Semgrep qua pipx|install_semgrep"
  "Cài Trivy|fedora_install_trivy"
  "Cài Cloudflare WARP|fedora_install_warp"
  "Thêm user vào nhóm kvm|setup_kvm"
  "Cài Podman + podman-compose|fedora_install_podman"
  "Setup fcitx5|fedora_setup_fcitx5"
  "Chrome + fcitx5|setup_chrome_fcitx"
  "GNOME giống Kali (extension + tweak)|fedora_setup_gnome"
  "dnf upgrade/clean|fedora_system_upgrade"
)

# Gói đã cài chưa (theo tên gói hoặc tên mà gói cung cấp)
rpm_installed() { rpm -q --whatprovides "$1" >/dev/null 2>&1; }

# Chỉ cài gói có trong repo đang bật (extension khác nhau giữa các bản Fedora). Dùng sudo dnf
# (cache của root) - dnf chạy bằng user thường sẽ tải lại toàn bộ metadata vào ~/.cache, rất chậm.
dnf_install_known() {
  local p
  sudo dnf install -y --skip-unavailable "$@"
  for p in "$@"; do
    rpm_installed "$p" || echo "  (bỏ qua $p: không có trên fedora ${DISTRO_VERSION})"
  done
}

# ---------- Chuẩn bị môi trường giống Kali ----------

fedora_prepare_env() ( set -eE
trap 'echo "  -> lệnh lỗi: $BASH_COMMAND (mã $?)" >&2' ERR
# Tương đương gói nền Kali có sẵn. command-not-found: PackageKit-command-not-found (bash/zsh)
sudo dnf install -y git curl wget ca-certificates gnupg2 zip unzip which \
  zsh zsh-autosuggestions zsh-syntax-highlighting PackageKit-command-not-found

# .zshrc/.zprofile mặc định của Kali (giống Debian/Ubuntu)
if [[ -f ~/.zshrc ]] && grep -q 'PROMPT_ALTERNATIVE' ~/.zshrc; then
  echo "Đã có ~/.zshrc kiểu Kali, giữ nguyên"
else
  fetch_resource dotfiles/zshrc ~/.zshrc.kali-setup
  [[ -e ~/.zshrc ]] && cp -a ~/.zshrc ~/.zshrc.bak."$(date +%Y%m%d%H%M%S)"
  mv ~/.zshrc.kali-setup ~/.zshrc
fi
if [[ ! -e ~/.zprofile ]]; then
  fetch_resource dotfiles/zprofile ~/.zprofile
fi

# ~/.zprofile của Kali nạp ~/.profile; trên Debian/Kali file đó (từ /etc/skel) thêm ~/bin, ~/.local/bin
# vào PATH (nơi pipx cài semgrep...). Fedora không có ~/.profile (bash dùng ~/.bash_profile, không đọc
# file này) => thêm đoạn giống /etc/skel/.profile của Debian để zsh có ~/.local/bin như Kali
if ! grep -qs '\.local/bin' ~/.profile; then
  cat >> ~/.profile <<'EOF'

# set PATH so it includes user's private bin if it exists (như /etc/skel/.profile của Debian/Kali)
if [ -d "$HOME/bin" ] ; then
    PATH="$HOME/bin:$PATH"
fi
if [ -d "$HOME/.local/bin" ] ; then
    PATH="$HOME/.local/bin:$PATH"
fi
EOF
fi

# Kali/Debian phải sửa /etc/zsh/zprofile để zsh đăng nhập nạp /etc/profile (+ /etc/profile.d/*).
# Fedora: /etc/zprofile của gói zsh đã làm sẵn => chỉ kiểm tra
if grep -q 'source /etc/profile' /etc/zprofile 2>/dev/null; then
  echo "/etc/zprofile đã nạp /etc/profile (mặc định Fedora)"
else
  printf '\n%s\n' "emulate sh -c '. /etc/profile'" | sudo tee -a /etc/zprofile >/dev/null
fi

# Đổi shell đăng nhập sang zsh (Fedora không còn chsh mặc định => usermod)
local zsh_path cur
zsh_path="$(command -v zsh)"
grep -qx "$zsh_path" /etc/shells || echo "$zsh_path" | sudo tee -a /etc/shells >/dev/null
cur="$(getent passwd "$USER" | cut -d: -f7)"
[[ "$(basename -- "$cur")" == zsh ]] || sudo usermod -s "$zsh_path" "$USER"
getent passwd "$USER" | cut -d: -f7
zsh --version
)

# Cùng bộ công cụ như CLI_TOOLS của Kali/Debian, theo tên gói Fedora
# (python-unversioned-command = python-is-python3; venv có sẵn trong python3)
FEDORA_CLI_TOOLS=(wl-clipboard xclip python3-jsonschema python-unversioned-command python3-pip ShellCheck pipx
                  python3-pyyaml yamllint qemu-user-static)
fedora_install_cli_tools() ( set -e
local p missing=()
for p in "${FEDORA_CLI_TOOLS[@]}"; do
  if rpm_installed "$p"; then echo "  (đã có $p)"; else missing+=("$p"); fi
done
if (( ${#missing[@]} )); then
  echo "Cài: ${missing[*]}"
  sudo dnf install -y "${missing[@]}"
else
  echo "Đã có đủ: ${FEDORA_CLI_TOOLS[*]}"
fi
python --version
pip --version
shellcheck --version | sed -n 2p
yamllint --version
qemu-aarch64-static --version | sed -n 1p
pipx --version
)

# ---------- Setup developer chuẩn ----------

# Như Ubuntu/Debian: chỉ gỡ gói đang cài; Fedora cài mới không có => bỏ qua (⊘) kèm lý do
dnf_remove_installed() {  # dnf_remove_installed "tên nhóm gói" pattern...
  local what="$1" pkgs; shift
  mapfile -t pkgs < <(rpm -qa --qf '%{NAME}\n' "$@" 2>/dev/null | sort -u)
  (( ${#pkgs[@]} )) || skip "Fedora cài mới không có sẵn $what như Kali - không có gì để gỡ"
  sudo dnf remove -y "${pkgs[@]}"
}

fedora_remove_java() ( set -e
dnf_remove_installed "Java (dnf)" 'java-*-openjdk*' 'java-latest-openjdk*'
)

fedora_remove_dotnet6() ( set -e
dnf_remove_installed ".NET 6" 'dotnet-*6.0*' 'aspnetcore-*6.0*'
)

fedora_cleanup() ( set -e
local d left=0
for d in "${JAVA_DOTNET_LEFTOVERS[@]}"; do [[ -e "$d" ]] && left=1; done
alternatives --list 2>/dev/null | grep -qE '^(java|javac)[[:space:]]' && left=1
(( left )) || skip "không có Java/.NET nào sót lại để dọn"
sudo dnf autoremove -y
sudo dnf clean all
sudo rm -rf /usr/share/dotnet /usr/lib/jvm/java-25-openjdk-amd64 /usr/lib/jvm/java-1.25.0-openjdk-amd64
rm -rf ~/.dotnet ~/.nuget
sudo alternatives --remove-all java 2>/dev/null || true
sudo alternatives --remove-all javac 2>/dev/null || true
)

# Microsoft khuyến nghị dùng gói .NET của chính Fedora (không dùng packages.microsoft.com)
fedora_install_dotnet10() ( set -e
sudo dnf install -y dotnet-sdk-10.0
dotnet --version
)

# Theo hướng dẫn chính thức (dnf5): https://github.com/cli/cli/blob/trunk/docs/install_linux.md
fedora_install_gh() ( set -e
sudo dnf install -y dnf5-plugins
sudo dnf config-manager addrepo --overwrite --from-repofile=https://cli.github.com/packages/rpm/gh-cli.repo
sudo dnf install -y gh --repo gh-cli
gh --version | head -1
)

# Tag của bản phát hành mới nhất trên GitHub (theo redirect, không cần API): gh_latest_tag owner/repo
gh_latest_tag() {
  local tag
  tag="$(curl -fsSL -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest")"
  tag="${tag##*/}"
  [[ "$tag" == v* ]] || { echo "Không lấy được bản $1 mới nhất" >&2; return 1; }
  echo "$tag"
}

# Repo duo-apt chỉ có gói .deb. Fedora có sẵn bản mới của glab, lazygit, fzf, gitleaks, rclone, pipx trong
# repo chính thức (pipx đã cài ở bước công cụ CLI). osv-scanner, actionlint không có trong repo Fedora =>
# lấy binary chính thức từ GitHub Releases, kiểm tra SHA256 rồi đặt vào /usr/local/bin.
fedora_install_scanners() ( set -eo pipefail
sudo dnf install -y glab gitleaks rclone fzf
dnf_install_known lazygit   # Fedora cũ có thể chưa có

local arch tag base tmp file
case "$(uname -m)" in
  x86_64) arch=amd64 ;; aarch64) arch=arm64 ;;
  *) echo "osv-scanner/actionlint không có bản cho $(uname -m)" >&2; exit 1 ;;
esac
tag="$(gh_latest_tag google/osv-scanner)"
if [[ "$(osv-scanner --version 2>/dev/null | awk 'NR==1 {print "v"$NF}')" == "$tag" ]]; then
  echo "osv-scanner $tag đã là bản mới nhất"
else
  base="https://github.com/google/osv-scanner/releases/download/$tag"
  tmp="$(mktemp -d)"
  curl -fsSL --retry 3 -o "$tmp/osv-scanner_linux_$arch" "$base/osv-scanner_linux_$arch"
  curl -fsSL --retry 3 -o "$tmp/SHA256SUMS" "$base/osv-scanner_SHA256SUMS"
  ( cd "$tmp" && grep " osv-scanner_linux_$arch\$" SHA256SUMS | sha256sum -c - )
  sudo install -m 0755 "$tmp/osv-scanner_linux_$arch" /usr/local/bin/osv-scanner
  rm -rf "$tmp"
fi

tag="$(gh_latest_tag rhysd/actionlint)"
if [[ "$(actionlint -version 2>/dev/null | sed -n 1p)" == "${tag#v}" ]]; then
  echo "actionlint $tag đã là bản mới nhất"
else
  base="https://github.com/rhysd/actionlint/releases/download/$tag"
  file="actionlint_${tag#v}_linux_$arch.tar.gz"
  tmp="$(mktemp -d)"
  curl -fsSL --retry 3 -o "$tmp/$file" "$base/$file"
  curl -fsSL --retry 3 -o "$tmp/SHA256SUMS" "$base/actionlint_${tag#v}_checksums.txt"
  ( cd "$tmp" && grep " $file\$" SHA256SUMS | sha256sum -c - )
  tar -xzf "$tmp/$file" -C "$tmp" actionlint
  sudo install -m 0755 "$tmp/actionlint" /usr/local/bin/actionlint
  rm -rf "$tmp"
fi

glab --version
gitleaks version
osv-scanner --version | head -1
rclone version | head -1
fzf --version
actionlint -version | sed -n 1p
enable_fzf_zsh
)

# Theo hướng dẫn chính thức: https://trivy.dev/latest/getting-started/installation/ (RHEL/CentOS)
fedora_install_trivy() ( set -e
sudo tee /etc/yum.repos.d/trivy.repo >/dev/null <<'EOF'
[trivy]
name=Trivy repository
baseurl=https://aquasecurity.github.io/trivy-repo/rpm/releases/$basearch/
gpgcheck=1
enabled=1
gpgkey=https://aquasecurity.github.io/trivy-repo/rpm/public.key
EOF
sudo dnf install -y trivy
trivy --version
)

# Theo hướng dẫn của Cloudflare cho RHEL/CentOS/Fedora: https://pkg.cloudflareclient.com/
# File repo dùng baseurl .../rpm/$releasever. Cloudflare thường ra repo cho bản Fedora mới chậm vài
# tháng (vd Fedora 45 chưa có) => lùi về bản Fedora gần nhất đã có (giống fallback codename của Debian)
fedora_install_warp() ( set -e
local base=https://pkg.cloudflareclient.com/rpm v rel=""
for (( v = ${DISTRO_VERSION:-0}; v >= ${DISTRO_VERSION:-0} - 4 && v > 0; v-- )); do
  if curl -fsI "$base/$v/repodata/repomd.xml" >/dev/null 2>&1; then rel=$v; break; fi
done
[[ -n "$rel" ]] || { echo "Không tìm thấy repo WARP cho Fedora ${DISTRO_VERSION} (hay 4 bản trước)" >&2; exit 1; }
[[ "$rel" == "$DISTRO_VERSION" ]] || echo "  -> WARP chưa có repo cho Fedora ${DISTRO_VERSION}, dùng Fedora $rel"

curl -fsSL https://pkg.cloudflareclient.com/cloudflare-warp-ascii.repo \
  | sed "s|/rpm/\$releasever|/rpm/$rel|" | sudo tee /etc/yum.repos.d/cloudflare-warp.repo
sudo dnf install -y cloudflare-warp
)

# Fedora luôn có Podman mới (thường mới nhất) => không cần lựa chọn Docker như Debian
fedora_install_podman() ( set -e
sudo dnf install -y podman podman-compose
podman --version
podman-compose --version
)

# ---------- Setup fcitx5 ----------

# Kết quả như Debian: fcitx5 + Unikey + công cụ cấu hình, fcitx5 là bộ gõ mặc định (thay im-config:
# fcitx5-autostart + imsettings), XMODIFIERS, chặn ibus, tự chạy khi đăng nhập
fedora_setup_fcitx5() ( set -eE
trap 'echo "  -> lệnh lỗi: $BASH_COMMAND (mã $?)" >&2' ERR
sudo dnf install -y fcitx5 fcitx5-unikey fcitx5-configtool fcitx5-gtk fcitx5-qt fcitx5-autostart

# ~/.config/imsettings/xinputrc là bản tương đương ~/.xinputrc "run_im fcitx5" của im-config
if [[ -f /etc/X11/xinit/xinput.d/fcitx5.conf ]]; then
  mkdir -p ~/.config/imsettings
  ln -sfn /etc/X11/xinit/xinput.d/fcitx5.conf ~/.config/imsettings/xinputrc
fi

systemctl --user mask ibus-daemon.service 2>/dev/null || true
systemctl --user mask ibus-x11.service 2>/dev/null || true

mkdir -p ~/.config/environment.d
cat > ~/.config/environment.d/fcitx5.conf << 'EOF'
XMODIFIERS=@im=fcitx
EOF

mkdir -p ~/.config/autostart
cp /usr/share/applications/org.fcitx.Fcitx5.desktop ~/.config/autostart/
)

# ---------- GNOME giống Kali ----------

# Như Debian: cài extension từ repo Fedora rồi dùng chung phần bật extension + override với Debian.
# Repo Fedora không có Desktop Icons NG (DING) và Extension Manager => bỏ qua 2 cái đó.
# Fedora có adw-gtk3 (theme GTK3 Kali dùng) => gtk-theme adw-gtk3-dark giống Kali hơn Debian.
fedora_setup_gnome() ( set -eE
trap 'echo "  -> lệnh lỗi: $BASH_COMMAND (mã $?)" >&2' ERR
command -v gnome-shell >/dev/null \
  || skip "chưa cài GNOME (gnome-shell) - cài desktop GNOME rồi chạy lại script"
local ver major
ver="$(rpm -q --qf '%{VERSION}' gnome-shell 2>/dev/null)"
major="${ver%%.*}"
echo "GNOME Shell ${ver:-?}"

dnf_install_known \
  gnome-shell-extension-appindicator gnome-shell-extension-apps-menu \
  gnome-shell-extension-dash-to-dock gnome-shell-extension-drive-menu \
  gnome-shell-extension-places-menu gnome-shell-extension-system-monitor \
  gnome-shell-extension-tiling-assistant gnome-shell-extension-user-theme \
  gnome-extensions-app gnome-tweaks adw-gtk3-theme

local theme=Adwaita-dark
[[ -d /usr/share/themes/adw-gtk3-dark ]] && theme=adw-gtk3-dark
gnome_like_kali "$major" "$theme"
)

# ---------- Cập nhật hệ thống (chạy cuối) ----------

fedora_system_upgrade() ( set -e
sudo dnf upgrade -y --refresh && sudo dnf clean all && sudo dnf autoremove -y
)
