#!/usr/bin/env bash
# Lỡ chạy bằng "zsh kali-setup.sh" / "sh kali-setup.sh" thì tự chạy lại bằng bash
[ -z "$BASH_VERSION" ] && exec bash "$0" "$@"
# kali-setup.sh - Setup developer chuẩn sau khi cài mới Kali Linux
# Hỗ trợ: Kali (chuẩn gốc), Ubuntu, Debian, Fedora. Với Ubuntu/Debian/Fedora script cài gói nền
# và zsh + cấu hình shell giống Kali TRƯỚC, rồi mới chạy các bước như trên Kali.
# Fedora (dnf/rpm) dùng các bước riêng trong fedora-setup.sh, được nạp khi nhận diện ra Fedora.
# Cách chạy (user thường, KHÔNG dùng sudo):  chmod +x kali-setup.sh && ./kali-setup.sh

# Phiên bản: "main" trên nhánh main; scripts/release.sh đổi thành tag (vd "v1.2.0") trong commit phát hành
SETUP_VERSION="v1.7.1"  # @release-ref

# Phải chạy bằng user thường vì có ~/, git config --global, SDKMAN, systemctl --user
if [[ $EUID -eq 0 ]]; then
  echo "Không chạy bằng sudo/root. Chạy lại: ./$(basename "$0")"
  exit 1
fi

# Màu: tắt khi đặt NO_COLOR (https://no-color.org) hoặc output không phải terminal.
# Phải kiểm tra TRƯỚC khi nối stdout vào tee (sau đó stdout luôn là pipe).
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_B=$'\e[1;34m' C_G=$'\e[1;32m' C_R=$'\e[1;31m' C_Y=$'\e[1;33m' C_D=$'\e[2m' C_0=$'\e[0m'
else
  C_B='' C_G='' C_R='' C_Y='' C_D='' C_0=''
fi

# Ghi log để xem lại khi có lỗi
LOG="$HOME/kali-setup.log"
exec > >(tee -a "$LOG") 2>&1

# Nơi lấy tài nguyên đi kèm (dotfiles/, fedora-setup.sh): thư mục repo cục bộ, hoặc tải từ GitHub
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" 2>/dev/null && pwd)"
BASE_URL="${KALI_SETUP_BASE_URL:-https://raw.githubusercontent.com/duochou042004/kali-setup/${KALI_SETUP_REF:-$SETUP_VERSION}}"
fetch_resource() {  # fetch_resource dotfiles/zshrc /đường/dẫn/đích
  local d
  for d in "${KALI_SETUP_SRC_DIR:-}" "$SCRIPT_DIR"; do
    [[ -n "$d" && -f "$d/$1" ]] && { cp -- "$d/$1" "$2"; return; }
  done
  if command -v curl >/dev/null 2>&1; then curl -fsSL --retry 3 -o "$2" "$BASE_URL/$1"
  else wget -q --tries=3 -O "$2" "$BASE_URL/$1"; fi
}

# ---------- Nhận diện distro ----------
# DISTRO_ID: kali | ubuntu | debian | fedora. Distro khác: dừng (KALI_SETUP_FORCE=1 để thử theo ID_LIKE)
os_field() { ( . /etc/os-release 2>/dev/null && eval "echo \"\${$1:-}\"" ); }
DISTRO_ID="$(os_field ID)"
DISTRO_VERSION="$(os_field VERSION_ID)"
DISTRO_CODENAME="$(os_field VERSION_CODENAME)"
DISTRO_NAME="$(os_field PRETTY_NAME)"
case "$DISTRO_ID" in
  kali|ubuntu|debian|fedora) ;;
  *)
    like=" $(os_field ID_LIKE) "
    if [[ "${KALI_SETUP_FORCE:-0}" == "1" && "$like" == *" ubuntu "* ]]; then
      DISTRO_ID=ubuntu; DISTRO_CODENAME="$(os_field UBUNTU_CODENAME)"
    elif [[ "${KALI_SETUP_FORCE:-0}" == "1" && "$like" == *" debian "* ]]; then
      DISTRO_ID=debian
    elif [[ "${KALI_SETUP_FORCE:-0}" == "1" && "$like" == *" fedora "* ]]; then
      DISTRO_ID=fedora
    else
      echo "Distro '${DISTRO_NAME:-unknown}' chưa hỗ trợ (chỉ Kali, Ubuntu, Debian, Fedora)."
      exit 1
    fi
    echo "Chạy thử '${DISTRO_NAME}' như $DISTRO_ID (KALI_SETUP_FORCE=1)"
    ;;
esac
is_kali() { [[ "$DISTRO_ID" == kali ]]; }

# ---------- Danh sách bước ("Tên bước|tên_hàm", chạy theo thứ tự) ----------
STEPS=()
if [[ "$DISTRO_ID" == fedora ]]; then
  # Fedora khác họ với Kali/Ubuntu/Debian (dnf/rpm thay apt/dpkg): danh sách bước và các hàm bước
  # riêng nằm trong fedora-setup.sh (cùng repo, cùng phiên bản). Khung chạy (banner, [n/N], log,
  # tổng kết, reboot) và các bước không phụ thuộc distro (SDKMAN, nvm, Git, kvm, Chrome) dùng chung.
  FEDORA_MODULE="$(mktemp)"
  if ! fetch_resource fedora-setup.sh "$FEDORA_MODULE" || ! bash -n "$FEDORA_MODULE"; then
    echo "Không lấy được fedora-setup.sh hợp lệ (${KALI_SETUP_SRC_DIR:-$BASE_URL})."
    rm -f "$FEDORA_MODULE"; exit 1
  fi
  # shellcheck source=fedora-setup.sh
  source "$FEDORA_MODULE"
  rm -f "$FEDORA_MODULE"
else
# Ubuntu/Debian: dựng môi trường giống Kali TRƯỚC (xem phần "Chạy" bên dưới)
is_kali || STEPS+=("Chuẩn bị môi trường giống Kali (gói nền + zsh)|prepare_env")
# Debian stable: git, curl... trong main bị đóng băng từ lúc phát hành => lấy bản mới từ kho backports
# chính thức. Chạy sớm để các bước sau dùng luôn git/curl mới
[[ "$DISTRO_ID" == debian ]] && STEPS+=("Bật Debian backports + nâng git, curl, shellcheck...|setup_backports")
# Mọi distro (Kali cài mới cũng thiếu wl-clipboard, shellcheck...)
STEPS+=("Cài công cụ CLI (clipboard, Python, shellcheck, yamllint, qemu-user)|install_cli_tools")
STEPS+=(
  "Gỡ Java cũ (apt)|remove_java"
  "Gỡ .NET 6|remove_dotnet6"
  "Dọn dẹp + xóa alternatives|cleanup"
  "Cài Java qua SDKMAN|install_java"
  "Cài .NET SDK 10|install_dotnet10"
  "Cài Node.js 26 LTS + pnpm qua nvm|install_node"
  "Cấu hình Git|git_config"
  "Cài GitHub CLI (gh)|install_gh"
  "Cài glab, lazygit, fzf, actionlint, scanner, rclone, pipx (repo duo-apt)|install_duo_tools"
  "Cài Semgrep qua pipx|install_semgrep"
  "Cài Trivy|install_trivy"
  "Cài Cloudflare WARP|install_warp"
  "Thêm user vào nhóm kvm|setup_kvm"
)
# Debian: podman trong repo cũ (Debian 13: 5.4.x) => cho chọn Podman hoặc Docker (repo docker.com)
if [[ "$DISTRO_ID" == debian ]]; then
  STEPS+=("Cài Podman hoặc Docker (chọn)|install_podman")
else
  STEPS+=("Cài Podman + podman-compose|install_podman")
fi
STEPS+=(
  "Setup fcitx5|setup_fcitx5"
  "Chrome + fcitx5|setup_chrome_fcitx"
)
# Debian thuần: GNOME không có sẵn extension/tweak như Kali (Kali, Ubuntu đã có sẵn bộ riêng)
[[ "$DISTRO_ID" == debian ]] && STEPS+=("GNOME giống Kali (extension + tweak)|setup_gnome")
STEPS+=("apt update/upgrade/clean|system_upgrade")
fi

# Banner kiểu prompt Kali: ┌──(kali-setup v1.5.0)
hr() { local s; printf -v s '%*s' "$1" ''; printf '%s' "${s// /─}"; }  # hr N: N ký tự ─
banner() {
  local title="(kali-setup ${SETUP_VERSION})" width=64
  echo "${C_B}┌──(${C_0}kali-setup ${C_G}${SETUP_VERSION}${C_B})$(hr $((width - 3 - ${#title})))${C_0}"
  echo "${C_B}│${C_0} Distro  : ${DISTRO_NAME:-$DISTRO_ID} ${C_D}($DISTRO_ID ${DISTRO_VERSION:-?} ${DISTRO_CODENAME:-?})${C_0}"
  echo "${C_B}│${C_0} User    : ${USER}@${HOSTNAME}"
  echo "${C_B}│${C_0} Số bước : ${#STEPS[@]}$(is_kali || echo " (gồm bước chuẩn bị môi trường giống Kali)")"
  echo "${C_B}│${C_0} Log     : $LOG"
  echo "${C_B}└$(hr $((width - 1)))${C_0}"
}
banner

# Hỏi mật khẩu sudo 1 lần, giữ phiên sudo sống tới khi script kết thúc
if ! sudo -v; then
  [[ "$DISTRO_ID" == debian ]] && echo "Debian: user chưa có quyền sudo? Chạy: su - -c 'usermod -aG sudo $USER' rồi đăng nhập lại."
  [[ "$DISTRO_ID" == fedora ]] && echo "Fedora: user chưa có quyền sudo? Chạy: su - -c 'usermod -aG wheel $USER' rồi đăng nhập lại."
  exit 1
fi
while true; do sudo -n true; sleep 50; kill -0 "$$" || exit; done 2>/dev/null &

FAILED=()
SKIPPED=()
TIMES=()
STEP_NO=0

# Bước không áp dụng được trên máy này (vd chưa cài Chrome) gọi: skip "lý do"
# => báo "bỏ qua" kèm lý do, KHÔNG tính là lỗi. Hàm bước chạy trong subshell nên lý do
# được chuyển ra qua file tạm.
SKIP_RC=99
SKIP_NOTE="$(mktemp)"
trap 'rm -f "$SKIP_NOTE"' EXIT
skip() { echo "$*" > "$SKIP_NOTE"; echo "  -> bỏ qua: $*"; exit "$SKIP_RC"; }

step() {  # step "Tên bước" ten_ham
  STEP_NO=$((STEP_NO + 1))
  echo -e "\n${C_B}==> [${STEP_NO}/${#STEPS[@]}] $1${C_0}"
  local start=$SECONDS
  # Gọi trần (không kèm ||) để set -e bên trong hàm còn hiệu lực
  "$2"
  local rc=$?
  local d=$((SECONDS - start)) t
  t="$(printf '%dm%02ds' $((d/60)) $((d%60)))"
  if (( rc == SKIP_RC )); then
    local why; why="$(cat "$SKIP_NOTE" 2>/dev/null)"; : > "$SKIP_NOTE"
    echo -e "${C_Y}⊘ Bỏ qua: $1${C_0} ${C_D}($why)${C_0}"
    SKIPPED+=("$1: $why")
    TIMES+=("${C_Y}⊘${C_0} $(printf '%6s' "$t")  $1 ${C_D}(bỏ qua)${C_0}")
  elif (( rc != 0 )); then
    echo -e "${C_R}[LỖI] $1${C_0} (mã $rc, $t)"
    FAILED+=("$1")
    TIMES+=("${C_R}✗ $(printf '%6s' "$t")  $1${C_0}")
  else
    echo -e "${C_G}✓${C_0} $1 ${C_D}($t)${C_0}"
    TIMES+=("${C_G}✓${C_0} $(printf '%6s' "$t")  $1")
  fi
}

# Báo xong: chuông terminal + thông báo desktop (khi đang trong phiên đồ họa có notify-send)
notify_done() {  # notify_done <icon> <nội dung>
  printf '\a' >/dev/tty 2>/dev/null || true
  if command -v notify-send >/dev/null 2>&1 && [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
    notify-send -a kali-setup -i "$1" "kali-setup $SETUP_VERSION" "$2" 2>/dev/null || true
  fi
}

# ---------- Chuẩn bị môi trường giống Kali (chỉ Ubuntu/Debian) ----------

# Kali có sẵn các gói này; Ubuntu/Debian (nhất là bản minimal/server) có thể thiếu
prepare_env() ( set -eE
trap 'echo "  -> lệnh lỗi: $BASH_COMMAND (mã $?)" >&2' ERR
local pkgs=(git curl wget ca-certificates gnupg zip unzip
            zsh zsh-autosuggestions zsh-syntax-highlighting command-not-found
            im-config)
[[ "$DISTRO_ID" == ubuntu ]] && pkgs+=(software-properties-common)  # add-apt-repository cho .NET
sudo apt-get update
sudo apt-get install -y "${pkgs[@]}"

# Cấu hình zsh mặc định của Kali (dotfiles/ = /etc/skel/.zshrc, .zprofile của kali-defaults).
# Đã có ~/.zshrc kiểu Kali (chạy lại script) thì giữ nguyên để không mất dòng SDKMAN/nvm.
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

# Kali (kali-defaults) divert /etc/zsh/zprofile để zsh đăng nhập nạp /etc/profile + /etc/profile.d/*
# (PATH snap/flatpak, biến môi trường của gói khác...). Làm y hệt: dpkg-divert giữ bản gốc ở
# .original nên nâng cấp zsh-common không ghi đè và không hỏi conffile.
local zp=/etc/zsh/zprofile line="emulate sh -c '. /etc/profile'"
if ! grep -qxF "$line" "$zp" 2>/dev/null; then
  if [[ "$(dpkg-divert --truename "$zp")" == "$zp" ]]; then
    sudo dpkg-divert --local --rename --divert "$zp.original" --add "$zp"
  fi
  local base="$zp"
  [[ -f "$base" ]] || base="$(dpkg-divert --truename "$zp")"
  { cat "$base"; printf '\n%s\n' "$line"; } | sudo tee "$zp.kali-setup" >/dev/null
  sudo mv "$zp.kali-setup" "$zp"
fi

# Đổi shell đăng nhập sang zsh (có hiệu lực sau khi đăng nhập lại / reboot cuối script)
local zsh_path cur
zsh_path="$(command -v zsh)"
grep -qx "$zsh_path" /etc/shells || echo "$zsh_path" | sudo tee -a /etc/shells >/dev/null
cur="$(getent passwd "$USER" | cut -d: -f7)"
[[ "$(basename -- "$cur")" == zsh ]] || sudo chsh -s "$zsh_path" "$USER"
getent passwd "$USER" | cut -d: -f7
zsh --version
)

# Bản đang cài của gói $1 có lấy từ repo có chuỗi $2 trong dòng nguồn (apt-cache policy) không
pkg_from_repo() {
  local v; v="$(dpkg-query -W -f='${Version}' "$1" 2>/dev/null)" || return 1
  apt-cache policy "$1" | grep -A1 -F "*** $v " | grep -F -- "$2" >/dev/null
}

# Debian: kho <codename>-backports (gói mới từ testing, build lại cho stable). apt để priority 100 nên
# KHÔNG gói nào tự nhảy sang backports; chỉ nâng các gói dưới đây bằng -t (kèm thư viện chúng cần, vd
# curl cần libngtcp2/libnghttp3 mới). Gói đã lấy từ backports thì
# các lần "apt upgrade" sau vẫn được nâng tiếp trong backports.
# libcurl*: liệt kê rõ vì -t không tự nâng thư viện đang cài nếu bản cũ vẫn thỏa Depends (git dùng
# libcurl3t64-gnutls). Kernel, mesa, openssh, qemu... cũng có nhưng để user tự chọn (xem README).
BACKPORTS_PKGS=(git git-man curl libcurl4t64 libcurl3t64-gnutls shellcheck wl-clipboard)
setup_backports() ( set -eE
trap 'echo "  -> lệnh lỗi: $BASH_COMMAND (mã $?)" >&2' ERR
local suite="${DISTRO_CODENAME}-backports" p code want=()
[[ -n "$DISTRO_CODENAME" ]] || skip "không rõ codename của Debian - không chọn được kho backports"
# Đã tự thêm backports trước đó (file .list/.sources bất kỳ) => dùng luôn, tránh khai báo trùng
if apt-cache policy | grep -F "n=${suite}," >/dev/null; then
  echo "Đã có kho $suite, dùng luôn"
else
  code="$(curl -sIL --retry 3 -o /dev/null -w '%{http_code}' "http://deb.debian.org/debian/dists/${suite}/InRelease" || true)"
  [[ "$code" != 404 ]] || skip "Debian không có kho $suite"
  sudo tee /etc/apt/sources.list.d/debian-backports.sources <<EOF
Types: deb
URIs: http://deb.debian.org/debian
Suites: ${suite}
Components: main
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF
  sudo apt-get update
fi

for p in "${BACKPORTS_PKGS[@]}"; do
  if apt-cache madison "$p" | grep -F " ${suite}/" >/dev/null; then
    want+=("$p")
  else
    echo "  ($p: không có trong $suite, giữ bản của Debian ${DISTRO_VERSION})"
  fi
done
(( ${#want[@]} )) || skip "$suite chưa có gói nào cần nâng"
sudo apt-get install -y -t "$suite" "${want[@]}"
for p in "${want[@]}"; do
  if pkg_from_repo "$p" " ${suite}/"; then code="$suite"; else code="nguồn khác, mới hơn $suite"; fi
  echo "  $p $(dpkg-query -W -f='${Version}' "$p") ($code)"
done
git --version
curl --version | sed -n 1p
)

# Mọi distro: công cụ dòng lệnh hay dùng (clipboard cho Wayland/X11, Python, shellcheck, yamllint) và
# qemu-user (chạy binary/container kiến trúc khác, vd docker run --platform linux/arm64).
# pipx KHÔNG lấy ở đây: bản của distro cũ (Debian 13: 1.7.x) => lấy từ duo-apt (install_duo_tools)
CLI_TOOLS=(wl-clipboard xclip python3-jsonschema python-is-python3 python3-pip python3-venv shellcheck
           python3-yaml yamllint)
install_cli_tools() ( set -e
local p missing=() tools=("${CLI_TOOLS[@]}")
# qemu-user-static: Debian 13 còn gói (kéo theo qemu-user + qemu-user-binfmt); Kali và Ubuntu mới đã bỏ,
# chỉ còn là tên ảo do qemu-user-binfmt cung cấp => cài thẳng 2 gói thật. Đã có 2 gói thật (vd nâng QEMU
# từ backports, lúc đó apt gỡ qemu-user-static) thì không đòi cài lại gói cũ
if ! dpkg-query -W -f='${Status}' qemu-user-binfmt 2>/dev/null | grep 'install ok installed' >/dev/null \
   && apt-cache policy qemu-user-static 2>/dev/null | grep 'Candidate: [0-9]' >/dev/null; then
  tools+=(qemu-user-static)
else
  tools+=(qemu-user qemu-user-binfmt)
fi
for p in "${tools[@]}"; do
  if dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed'; then
    echo "  (đã có $p)"
  else
    missing+=("$p")
  fi
done
if (( ${#missing[@]} )); then
  echo "Cài: ${missing[*]}"
  sudo apt update && sudo apt install -y "${missing[@]}"
else
  echo "Đã có đủ: ${tools[*]}"
fi
python --version
pip --version
shellcheck --version | sed -n 2p
yamllint --version
qemu-aarch64 --version | sed -n 1p
)

# ---------- Setup developer chuẩn ----------

# Kali: gỡ gói mà apt/dpkg biết tới (Kali có sẵn Java/.NET 6 => lệnh y như cũ).
# Ubuntu/Debian cài mới KHÔNG có sẵn Java/.NET => chỉ gỡ gói đang thực sự cài (hoặc còn sót
# cấu hình); không có gói nào thì bỏ qua bước (⊘) kèm lý do. Gọi trong hàm bước (subshell).
apt_purge_known() {  # apt_purge_known "tên nhóm gói" gói...
  local what="$1" p st known=(); shift
  for p in "$@"; do
    if is_kali; then
      if apt-cache show "$p" >/dev/null 2>&1 || dpkg-query -W "$p" >/dev/null 2>&1; then
        known+=("$p")
      else
        echo "  (bỏ qua $p: không có trên ${DISTRO_ID})"
      fi
    else
      st="$(dpkg-query -W -f='${db:Status-Status}' "$p" 2>/dev/null || true)"
      if [[ -n "$st" && "$st" != not-installed ]]; then known+=("$p"); fi
    fi
  done
  if (( ! ${#known[@]} )); then
    is_kali && return 0
    skip "${DISTRO_ID^} cài mới không có sẵn $what như Kali - không có gì để gỡ"
  fi
  sudo apt remove --purge -y "${known[@]}"
}

# Chỉ cài gói có trong repo của distro này (gói extension khác nhau giữa các bản)
apt_install_known() {
  local p known=()
  for p in "$@"; do
    if apt-cache policy "$p" 2>/dev/null | grep -q 'Candidate: [0-9]'; then
      known+=("$p")
    else
      echo "  (bỏ qua $p: không có trên ${DISTRO_ID} ${DISTRO_VERSION})"
    fi
  done
  (( ${#known[@]} )) || return 0
  sudo apt-get install -y "${known[@]}"
}

remove_java() ( set -e
apt_purge_known "Java (apt)" \
  openjdk-25-jre \
  openjdk-25-jre-headless \
  default-jre \
  default-jre-headless \
  ca-certificates-java \
  java-common \
  java-wrappers \
  libatk-wrapper-java \
  libatk-wrapper-java-jni \
  libcommons-logging-java \
  libcommons-parent-java \
  libapache-pom-java \
  libfontbox-java \
  libpdfbox-java
)

remove_dotnet6() ( set -e
# dotnet-host dùng chung cho mọi phiên bản .NET: gỡ nó là apt gỡ luôn .NET 10 (chạy lại script trên máy
# đã cài xong) => chỉ gỡ khi máy không có phiên bản .NET nào khác ngoài 6
local host=(dotnet-host)
if dpkg-query -W -f='${Package} ${db:Status-Status}\n' 'dotnet-hostfxr-*' 2>/dev/null \
   | awk '$2 == "installed" && $1 != "dotnet-hostfxr-6.0" {f=1} END {exit !f}'; then
  echo "  (giữ dotnet-host: đang có .NET phiên bản khác dùng)"
  host=()
fi
apt_purge_known ".NET 6" "${host[@]}" \
  dotnet-sdk-6.0 \
  dotnet-runtime-6.0 \
  dotnet-runtime-deps-6.0 \
  dotnet-hostfxr-6.0 \
  dotnet-apphost-pack-6.0 \
  dotnet-targeting-pack-6.0
)

JAVA_LEFTOVERS=(/usr/lib/jvm/java-25-openjdk-amd64 /usr/lib/jvm/java-1.25.0-openjdk-amd64)
DOTNET_LEFTOVERS=(/usr/share/dotnet "$HOME/.dotnet" "$HOME/.nuget")
# Thư mục Java/.NET còn sót, ghi vào mảng LEFTOVERS (dùng chung với Fedora, gọi trong hàm bước).
# Vẫn còn lệnh dotnet sau bước "Gỡ .NET 6" => .NET đang dùng (vd .NET 10, chạy lại script): KHÔNG phải đồ
# sót. /usr/share/dotnet là nơi gói Microsoft cài .NET 10; ~/.dotnet/tools, ~/.nuget là dữ liệu của user.
find_leftovers() {
  local d dirs=("${JAVA_LEFTOVERS[@]}")
  if command -v dotnet >/dev/null; then
    echo "  (giữ .NET đang dùng, ~/.dotnet và ~/.nuget)"
  else
    dirs+=("${DOTNET_LEFTOVERS[@]}")
  fi
  LEFTOVERS=()
  for d in "${dirs[@]}"; do if [[ -e "$d" ]]; then LEFTOVERS+=("$d"); fi; done
}
cleanup() ( set -e
find_leftovers
# Ubuntu/Debian cài mới: không có Java/.NET sót lại, không có gói thừa => bỏ qua
if ! is_kali; then
  local left=${#LEFTOVERS[@]}
  update-alternatives --list java >/dev/null 2>&1 && left=1
  update-alternatives --list javac >/dev/null 2>&1 && left=1
  apt-get -s autoremove 2>/dev/null | grep -q '^Remv' && left=1
  (( left )) || skip "không có Java/.NET hay gói thừa nào sót lại để dọn"
fi
# Dọn dependencies thừa
sudo apt autoremove --purge -y
sudo apt clean

# Xóa thư mục còn sót
if (( ${#LEFTOVERS[@]} )); then
  echo "Xóa: ${LEFTOVERS[*]}"
  sudo rm -rf -- "${LEFTOVERS[@]}"
fi

# Xóa alternatives
sudo update-alternatives --remove-all java 2>/dev/null || true
sudo update-alternatives --remove-all javac 2>/dev/null || true
)

# Không dùng set -e ở đây: sdkman-init.sh có lệnh trả mã khác 0 vô hại
install_java() (
curl -s "https://get.sdkman.io" | zsh
source "$HOME/.sdkman/bin/sdkman-init.sh"
# Xem các bản Java LTS có sẵn
sdk list java | grep -E "17|21|25"
# Cài bản mặc định LTS mới nhất
sdk install java
java --version
javac --version
)

install_dotnet10() ( set -e
if [[ "$DISTRO_ID" == ubuntu ]]; then
  # Ubuntu: Microsoft khuyến nghị dùng gói của Ubuntu (archive, hoặc PPA dotnet/backports
  # nếu archive chưa có .NET 10) thay vì feed packages.microsoft.com để tránh xung đột gói
  sudo apt-get update
  if ! apt-cache policy dotnet-sdk-10.0 | grep -q 'Candidate: [0-9]'; then
    sudo add-apt-repository -y ppa:dotnet/backports
    sudo apt-get update
  fi
  sudo apt-get install -y dotnet-sdk-10.0
else
# Kali: repo Microsoft cho Debian 13 (như bản gốc). Debian: theo đúng phiên bản (12, 13...)
local deb_ver=13
[[ "$DISTRO_ID" == debian && -n "$DISTRO_VERSION" ]] && deb_ver="$DISTRO_VERSION"
wget "https://packages.microsoft.com/config/debian/${deb_ver}/packages-microsoft-prod.deb" -O packages-microsoft-prod.deb
sudo dpkg -i packages-microsoft-prod.deb
rm packages-microsoft-prod.deb

sudo apt-get update && \
  sudo apt-get install -y dotnet-sdk-10.0
fi

dotnet --version
)

# Không dùng set -e: nvm.sh có lệnh trả mã khác 0 vô hại (giống SDKMAN)
install_node() (
# Theo hướng dẫn chính thức trên nodejs.org (nvm + pnpm qua Corepack)
# Download and install nvm:
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.41.0/install.sh | bash

# in lieu of restarting the shell
\. "$HOME/.nvm/nvm.sh"

# Download and install Node.js:
nvm install 26

# Verify the Node.js version:
node -v # Should print "v26.13.1".

# Install Corepack (từ Node 25 không còn đi kèm Node):
npm install -g corepack

# Download and install pnpm:
corepack enable pnpm

# Verify pnpm version (lần đầu Corepack tải pnpm; tắt câu hỏi "Do you want to continue? [Y/n]"):
COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm -v
)

setup_kvm() ( set -e
sudo usermod -aG kvm $USER
)

# Debian: hỏi cài Podman (repo Debian, bản khá cũ) hay Docker (repo chính chủ docker.com).
# Không trả lời trong 60s / không có terminal => Podman như trước. Chọn sẵn: KALI_SETUP_CONTAINER=podman|docker
install_podman() ( set -e
local engine="${KALI_SETUP_CONTAINER:-}" ans="" ver
if [[ "$DISTRO_ID" != debian ]]; then
  [[ -z "$engine" || "$engine" == podman ]] || echo "  (KALI_SETUP_CONTAINER=$engine chỉ áp dụng cho Debian - cài Podman)"
  engine=podman
elif [[ -z "$engine" ]]; then
  ver="$(apt-cache policy podman 2>/dev/null | awk '/Candidate:/ {print $2}')"
  echo "Podman trong repo Debian ${DISTRO_VERSION}: ${ver:-?} (khá cũ). Có thể cài Docker thay thế:"
  echo "  1) Podman + podman-compose (repo Debian)  [mặc định]"
  echo "  2) Docker CLI + Engine + buildx/compose plugin (repo chính chủ download.docker.com)"
  if [[ -t 0 ]]; then
    read -r -t 60 -p "Chọn 1 hoặc 2 (60s không chọn => 1): " ans || echo
  fi
  case "${ans,,}" in 2|d|docker) engine=docker ;; *) engine=podman ;; esac
fi
echo "=> Cài: $engine"
case "$engine" in
  podman)
    sudo apt install -y podman podman-compose
    podman --version
    podman-compose --version
    ;;
  docker) install_docker ;;
  *) echo "KALI_SETUP_CONTAINER='$engine' không hợp lệ (podman | docker)" >&2; exit 1 ;;
esac
)

# Theo hướng dẫn chính thức: https://docs.docker.com/engine/install/debian/ (gọi trong hàm bước)
install_docker() {
  local codename="$DISTRO_CODENAME"
  # Debian testing/sid hoặc distro chạy thử (KALI_SETUP_FORCE): Docker chưa có repo => dùng trixie
  if ! curl -fsI "https://download.docker.com/linux/debian/dists/${codename}/Release" >/dev/null 2>&1; then
    echo "  -> Docker chưa có repo cho '${codename:-?}', dùng 'trixie'"
    codename=trixie
  fi

  # Add Docker's official GPG key:
  sudo apt update
  sudo apt install -y ca-certificates curl
  sudo install -m 0755 -d /etc/apt/keyrings
  sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
  sudo chmod a+r /etc/apt/keyrings/docker.asc

  # Add the repository to Apt sources:
  sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: ${codename}
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

  sudo apt update
  sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

  # Post-install chính thức: dùng docker không cần sudo (có hiệu lực sau khi đăng nhập lại/reboot)
  sudo usermod -aG docker "$USER"
  docker --version
  docker compose version
  docker buildx version
}

git_config() ( set -e
# Cấu hình Tên (hiển thị trên các commit)
git config --global user.name "duochou042004"

# Cấu hình Email (nên dùng email đăng ký tài khoản GitHub)
git config --global user.email "duongchausky@gmail.com"
)

install_gh() ( set -e
(type -p wget >/dev/null || (sudo apt update && sudo apt install wget -y)) \
	&& sudo mkdir -p -m 755 /etc/apt/keyrings \
	&& out=$(mktemp) && wget -nv -O$out https://cli.github.com/packages/githubcli-archive-keyring.gpg \
	&& cat $out | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null \
	&& sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
	&& sudo mkdir -p -m 755 /etc/apt/sources.list.d \
	&& echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null \
	&& sudo apt update \
	&& sudo apt install gh -y
)

# Phím tắt fzf trong zsh (Ctrl+R lịch sử lệnh, Ctrl+T chọn file, Alt+C cd, **<Tab>). Thêm vào cuối
# ~/.zshrc (sau compinit); đã có dòng "fzf --zsh" (tự thêm tay, chạy lại script) thì giữ nguyên
enable_fzf_zsh() {
  if grep -Eqs '^[^#]*fzf --zsh' ~/.zshrc; then
    echo "Đã nạp fzf trong .zshrc, giữ nguyên"
  else
    cat >> ~/.zshrc <<'EOF'

# fzf: Ctrl+R (lịch sử), Ctrl+T (file), Alt+C (cd), **<Tab>
if command -v fzf >/dev/null; then source <(fzf --zsh); fi
EOF
    echo "Đã bật fzf trong ~/.zshrc"
  fi
}

# Repo apt riêng duo-apt (thay WakeMeOps): glab, lazygit, fzf, actionlint, gitleaks, osv-scanner, rclone,
# pipx bản mới (actionlint không có trong repo distro; lazygit/fzf/pipx của Debian khá cũ).
# Gói "Architecture: all" (pipx) và Go tĩnh => dùng chung cho Kali/Debian/Ubuntu (suite "stable").
DUO_APT_URL=https://pub-5a5f631b04af4b0686866d0ba0481674.r2.dev
DUO_APT_FPR=51EEBF678BE022FD727AD9DC5A4A644D537FC837
DUO_APT_KEY=/etc/apt/keyrings/duo-apt.asc
DUO_APT_SOURCES=/etc/apt/sources.list.d/duo-apt.sources
DUO_APT_PKGS=(glab gitleaks osv-scanner rclone pipx fzf lazygit actionlint)

# Thêm repo duo-apt (gọi trong hàm bước). Khóa phải chứa ĐÚNG MỘT khóa primary và đúng fingerprint
# đã công bố: apt tin MỌI khóa trong file Signed-By, nên file có khóa lạ nối thêm cũng bị từ chối.
# Kiểm tra trên file tạm trước khi đặt vào /etc/apt/keyrings; MISMATCH => xóa khóa + sources, dừng.
setup_duo_apt() {
  sudo apt-get update
  sudo apt-get install -y ca-certificates curl gnupg
  sudo install -d -m 0755 /etc/apt/keyrings

  local tmp pubs
  tmp="$(mktemp)"
  curl -fsSL "$DUO_APT_URL/duo-apt.asc" -o "$tmp"
  pubs=$(gpg --show-keys --with-colons "$tmp" 2>/dev/null \
    | awk -F: '$1=="pub"{n++} $1=="fpr"&&!f{f=$10} END{print n" "f}')
  if [[ "$pubs" != "1 $DUO_APT_FPR" ]]; then
    rm -f "$tmp"
    sudo rm -f "$DUO_APT_KEY" "$DUO_APT_SOURCES"
    echo "MISMATCH: '$pubs' (cần '1 $DUO_APT_FPR') - đã xóa khóa + repo duo-apt, dừng" >&2
    return 1
  fi
  echo "Khóa duo-apt: OK ($DUO_APT_FPR)"
  sudo install -m 0644 "$tmp" "$DUO_APT_KEY"
  rm -f "$tmp"

  sudo tee "$DUO_APT_SOURCES" >/dev/null <<EOF
Types: deb
URIs: $DUO_APT_URL
Suites: stable
Components: main
Architectures: amd64 arm64
Signed-By: $DUO_APT_KEY
EOF

  # Ưu tiên duo-apt cho các gói này (distro có thể có bản cũ cùng tên: pipx, rclone, fzf, lazygit...).
  # 990 > 500 (mặc định) => luôn chọn bản duo-apt; < 1000 nên không bao giờ hạ cấp gói đã cài.
  sudo tee /etc/apt/preferences.d/duo-apt >/dev/null <<EOF
Package: ${DUO_APT_PKGS[*]}
Pin: release o=duo-apt
Pin-Priority: 990
EOF

  # Bỏ repo WakeMeOps của bản cũ (trước v1.6.0 glab lấy từ đó) - duo-apt thay thế
  local f wmo=()
  for f in /etc/apt/sources.list.d/wakemeops.sources /etc/apt/sources.list.d/wakemeops.list \
           /etc/apt/keyrings/wakemeops-keyring.asc /etc/apt/trusted.gpg.d/wakemeops-keyring.gpg; do
    [[ -e "$f" ]] && wmo+=("$f")
  done
  if (( ${#wmo[@]} )); then
    echo "Gỡ repo WakeMeOps cũ: ${wmo[*]}"
    sudo rm -f "${wmo[@]}"
  fi

  sudo apt-get update
}

install_duo_tools() ( set -e
setup_duo_apt
sudo apt-get install -y "${DUO_APT_PKGS[@]}"
# Kiểm tra từng gói thật sự lấy từ duo-apt (không phải bản cũ cùng tên của distro). Ngoại lệ: máy đã
# cài sẵn bản distro mới hơn duo-apt (vd fzf trên Kali) => apt không hạ cấp, giữ nguyên là đúng
local p ver cand
for p in "${DUO_APT_PKGS[@]}"; do
  ver="$(dpkg-query -W -f='${Version}' "$p")"
  cand="$(apt-cache madison "$p" | grep -F "$DUO_APT_URL" | awk 'NR==1 {print $3}')"
  if pkg_from_repo "$p" "$DUO_APT_URL"; then
    echo "  $p $ver (duo-apt)"
  elif [[ -n "$cand" ]] && dpkg --compare-versions "$ver" gt "$cand"; then
    echo "  $p $ver (bản đang cài mới hơn duo-apt $cand, giữ nguyên)"
  else
    echo "  $p $ver KHÔNG phải bản của duo-apt" >&2; exit 1
  fi
done
glab --version
gitleaks version
osv-scanner --version | head -1
rclone version | head -1
pipx --version
fzf --version
lazygit --version
actionlint -version | sed -n 1p
enable_fzf_zsh
)

# Semgrep qua pipx (pipx của duo-apt / Fedora), cài vào ~/.local/bin của user (không sudo).
# Chạy lại script => nâng cấp semgrep thay vì báo "already installed".
install_semgrep() ( set -e
# ~/.local/bin chỉ vào PATH ở lần đăng nhập sau (~/.profile) => thêm tạm để pipx khỏi cảnh báo nhầm
export PATH="$HOME/.local/bin:$PATH"
command -v pipx >/dev/null || { echo "Chưa có pipx (bước cài pipx lỗi?)" >&2; exit 1; }
echo "pipx: $(command -v pipx) $(pipx --version)"
if pipx list --short 2>/dev/null | grep -q '^semgrep '; then
  pipx upgrade semgrep
else
  pipx install semgrep
fi
"$HOME/.local/bin/semgrep" --version
)

# Theo hướng dẫn chính thức: https://trivy.dev/latest/getting-started/installation/ (Debian/Ubuntu)
install_trivy() ( set -eo pipefail
sudo apt-get install -y wget gnupg
wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | gpg --dearmor | sudo tee /usr/share/keyrings/trivy.gpg > /dev/null
echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" | sudo tee /etc/apt/sources.list.d/trivy.list
# Kali có gói trivy riêng (vd 0.76.2-0kali1): cùng số upstream thì apt coi bản Kali mới hơn bản
# Aqua (0.76.2) => ghim trivy vào repo Aqua như duo-apt
sudo tee /etc/apt/preferences.d/trivy >/dev/null <<'EOF'
Package: trivy
Pin: origin aquasecurity.github.io
Pin-Priority: 990
EOF
sudo apt-get update
sudo apt-get install -y trivy
apt-cache policy trivy | grep -A1 '^ \*\*\* ' | grep 'aquasecurity.github.io' >/dev/null \
  || { echo "trivy đã cài KHÔNG phải bản của repo Aqua" >&2; exit 1; }
trivy --version
)

install_warp() ( set -e
# Kali dùng repo trixie (như bản gốc). Ubuntu/Debian: theo codename; Cloudflare chưa có repo
# cho bản Ubuntu interim / Debian testing thì lùi về bản LTS/stable gần nhất (tránh apt update lỗi 404)
local codename=trixie
if ! is_kali; then
  codename="$DISTRO_CODENAME"
  if ! curl -fsI "https://pkg.cloudflareclient.com/dists/${codename}/Release" >/dev/null 2>&1; then
    local fallback=trixie
    [[ "$DISTRO_ID" == ubuntu ]] && fallback=noble
    echo "  -> WARP chưa có repo cho '${codename:-?}', dùng '$fallback'"
    codename="$fallback"
  fi
fi

# Add cloudflare gpg key
curl -fsSL https://pkg.cloudflareclient.com/pubkey.gpg | sudo gpg --yes --dearmor --output /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg

# Add this repo to your apt repositories
echo "deb [signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] https://pkg.cloudflareclient.com/ ${codename} main" | sudo tee /etc/apt/sources.list.d/cloudflare-client.list
# Install
sudo apt-get update && sudo apt-get install -y cloudflare-warp
)

# ---------- Setup fcitx5 (giữ nguyên) ----------

setup_fcitx5() ( set -eE
trap 'echo "  -> lệnh lỗi: $BASH_COMMAND (mã $?)" >&2' ERR
sudo apt install -y fcitx5 fcitx5-unikey fcitx5-config-qt

# im-config 1.1: dùng -w để ghi cấu hình; bản cũ (Ubuntu/Debian cũ) chỉ có -n
if im-config -h 2>&1 | grep -q -- '-w <name>'; then
  im-config -w fcitx5
else
  im-config -n fcitx5
fi
grep -qx 'run_im fcitx5' "$HOME/.xinputrc"

systemctl --user mask ibus-daemon.service 2>/dev/null || true
systemctl --user mask ibus-x11.service 2>/dev/null || true

mkdir -p ~/.config/environment.d
cat > ~/.config/environment.d/fcitx5.conf << 'EOF'
XMODIFIERS=@im=fcitx
EOF

mkdir -p ~/.config/autostart
cp /usr/share/applications/org.fcitx.Fcitx5.desktop ~/.config/autostart/
)

setup_chrome_fcitx() ( set -eE
trap 'echo "  -> lệnh lỗi: $BASH_COMMAND (mã $?)" >&2' ERR
# Bước này chỉ chỉnh shortcut của Google Chrome (gói .deb google-chrome-stable). Kali/Ubuntu/Debian
# cài mới đều KHÔNG có sẵn Chrome => bỏ qua có lý do thay vì báo lỗi.
[[ -f /usr/share/applications/google-chrome.desktop ]] \
  || skip "chưa cài Google Chrome - cài Chrome rồi chạy lại script để bật gõ tiếng Việt cho Chrome"
mkdir -p ~/.local/share/applications
cp /usr/share/applications/google-chrome.desktop \
   ~/.local/share/applications/google-chrome.desktop

sed -i \
  -e 's|Exec=/usr/bin/google-chrome-stable %U|Exec=env GTK_IM_MODULE=fcitx /usr/bin/google-chrome-stable --ozone-platform=x11 %U|' \
  -e 's|Exec=/usr/bin/google-chrome-stable$|Exec=env GTK_IM_MODULE=fcitx /usr/bin/google-chrome-stable --ozone-platform=x11|' \
  -e 's|Exec=/usr/bin/google-chrome-stable --incognito|Exec=env GTK_IM_MODULE=fcitx /usr/bin/google-chrome-stable --ozone-platform=x11 --incognito|' \
  ~/.local/share/applications/google-chrome.desktop
)

# ---------- GNOME giống Kali (chỉ Debian) ----------

# Kali: gói kali-desktop-gnome cài các extension, kali-themes bật chúng + chỉnh GNOME qua file
# gsettings override. Debian có gói cho hầu hết extension đó => cài rồi ghi override tương tự
# (giá trị MẶC ĐỊNH hệ thống: không đè cài đặt user đã tự đổi). VPN IP chỉ có trong repo Kali.
VPNIP_REF="kali/2026.4.0"  # tag của gitlab.com/kalilinux/packages/gnome-shell-extension-vpnip
# Tên bắt đầu "zz_" để xếp SAU mọi file override khác: glib-compile-schemas đọc file override theo
# thứ tự tên (strcmp), file sau thắng. Fedora Workstation có file KHÔNG đánh số
# org.gnome.shell.gschema.override (gói fedora-release-identity-workstation, chỉ bật
# background-logo@fedorahosted.org) - chữ cái xếp sau chữ số nên nó đè "90_..." của bản <= v1.5.0
# => reboot xong mọi extension đều tắt.
GNOME_OVERRIDE=/usr/share/glib-2.0/schemas/zz_kali-setup.gschema.override
GNOME_OVERRIDE_OLD=/usr/share/glib-2.0/schemas/90_kali-setup.gschema.override  # tên cũ (<= v1.5.0)

setup_gnome() ( set -eE
trap 'echo "  -> lệnh lỗi: $BASH_COMMAND (mã $?)" >&2' ERR
command -v gnome-shell >/dev/null \
  || skip "chưa cài GNOME (gnome-shell) - cài desktop GNOME rồi chạy lại script"
local ver major
ver="$(dpkg-query -W -f='${Version}' gnome-shell 2>/dev/null)"
major="${ver%%.*}"; major="${major#*:}"
echo "GNOME Shell ${ver:-?}"

apt_install_known \
  gnome-shell-extension-appindicator gnome-shell-extension-apps-menu \
  gnome-shell-extension-dashtodock gnome-shell-extension-desktop-icons-ng \
  gnome-shell-extension-drive-menu gnome-shell-extension-places-menu \
  gnome-shell-extension-system-monitor gnome-shell-extension-tiling-assistant \
  gnome-shell-extension-user-theme \
  gnome-shell-extension-prefs gnome-shell-extension-manager gnome-tweaks gnome-themes-extra

# adw-gtk3 không có trên Debian => GTK3 dùng Adwaita-dark (gnome-themes-extra)
gnome_like_kali "$major" Adwaita-dark
)

# Phần chung Debian/Fedora (gọi trong hàm bước, sau khi đã cài extension bằng apt/dnf):
# VPN IP + bật extension như Kali + gsettings override. gnome_like_kali <GNOME major> <gtk-theme>
gnome_like_kali() {
local major="$1" gtk_theme="$2"
# VPN IP (top-panel-vpnip@kali.org): lấy mã nguồn từ GitLab Kali (MIT), ghim tag. Mã dùng API
# của GNOME 48+ nên chỉ cài từ 48; metadata chỉ ghi bản GNOME của Kali => thêm bản hiện tại.
local extdir=/usr/share/gnome-shell/extensions
if [[ "$major" =~ ^[0-9]+$ ]] && (( major >= 48 )); then
  local tmp f ok=1 url="https://gitlab.com/kalilinux/packages/gnome-shell-extension-vpnip/-/raw/${VPNIP_REF}"
  tmp="$(mktemp -d)"
  for f in metadata.json extension.js VPNIPAddressIndicator.js utils.js; do
    curl -fsSL --retry 3 -o "$tmp/$f" "$url/$f" || { ok=0; break; }
  done
  if (( ok )); then
    grep -q "\"$major\"" "$tmp/metadata.json" \
      || sed -i -E "s/(\"shell-version\": *\[)/\1\"$major\", /" "$tmp/metadata.json"
    for f in metadata.json extension.js VPNIPAddressIndicator.js utils.js; do
      sudo install -Dm644 "$tmp/$f" "$extdir/top-panel-vpnip@kali.org/$f"
    done
    echo "Đã cài VPN IP ($VPNIP_REF)"
  else
    echo "  -> cảnh báo: không tải được VPN IP từ GitLab Kali, bỏ qua extension này" >&2
  fi
  rm -rf "$tmp"
else
  echo "  (bỏ qua VPN IP: cần GNOME 48+)"
fi

# Bật đúng các extension như Kali (theo thứ tự của Kali) - chỉ những cái đã có trên máy.
# AppIndicator: Debian đặt UUID ubuntu-appindicators@ubuntu.com, Fedora giữ UUID gốc appindicatorsupport@...
local uuid exts=()
for uuid in apps-menu@gnome-shell-extensions.gcampax.github.com dash-to-dock@micxgx.gmail.com \
            ding@rastersoft.com user-theme@gnome-shell-extensions.gcampax.github.com \
            ubuntu-appindicators@ubuntu.com appindicatorsupport@rgcjonas.gmail.com \
            tiling-assistant@leleat-on-github \
            system-monitor@gnome-shell-extensions.gcampax.github.com \
            drive-menu@gnome-shell-extensions.gcampax.github.com \
            places-menu@gnome-shell-extensions.gcampax.github.com top-panel-vpnip@kali.org; do
  if [[ -d "$extdir/$uuid" ]]; then exts+=("'$uuid'"); else echo "  (không có extension $uuid)"; fi
done
local list; list="$(IFS=,; echo "${exts[*]}")"; list="[${list//,/, }]"

# Nội dung lấy từ debian/kali-themes.gsettings-override của Kali, bỏ phần cần theme/app riêng
# của Kali (Kali-Dark, icon Flat-Remix, wallpaper, favorite-apps). gtk-theme: Kali dùng adw-gtk3-dark.
sudo rm -f "$GNOME_OVERRIDE_OLD"
sudo tee "$GNOME_OVERRIDE" >/dev/null <<EOF
# Tạo bởi kali-setup (bước "GNOME giống Kali"). Gỡ: xóa file này rồi chạy
#   sudo glib-compile-schemas /usr/share/glib-2.0/schemas
[org.gnome.shell]
disable-extension-version-validation = true
enabled-extensions = $list

[org.gnome.shell.extensions.dash-to-dock]
custom-theme-shrink = false
show-trash = false
running-indicator-style = 'DOTS'
disable-overview-on-startup = true

[org.gnome.shell.extensions.ding]
icon-size = 'small'
show-home = false
show-trash = false
show-volumes = false

[org.gnome.shell.extensions.system-monitor]
show-swap = false

[org.gnome.shell.extensions.tiling-assistant]
enable-tiling-popup = false
enable-raise-tile-group = false
enable-layout-picker = false

[org.gnome.desktop.interface]
color-scheme = 'prefer-dark'
gtk-theme = '$gtk_theme'
gtk-enable-primary-paste = true

[org.gnome.desktop.wm.preferences]
button-layout = 'appmenu:minimize,maximize,close'

[org.gnome.desktop.wm.keybindings]
show-desktop = ['<Primary><Super>d', '<Primary><Alt>d', '<Super>d']
switch-applications = ['<Super>Tab']
switch-applications-backward = ['<Shift><Super>Tab']
switch-windows = ['<Alt>Tab']
switch-windows-backward = ['<Shift><Alt>Tab']

[org.gtk.Settings.FileChooser]
sort-directories-first = true

[org.gnome.Terminal.Legacy.Profile]
background-transparency-percent = 5
bold-is-bright = true
palette = ['#1F2229', '#D41919', '#5EBDAB', '#FEA44C', '#367bf0', '#9755b3', '#49AEE6', '#E6E6E6', '#198388', '#EC0101', '#47D4B9', '#FF8A18', '#277FFF', '#962ac3', '#05A1F7', '#FFFFFF']
scrollback-unlimited = true
use-theme-colors = true
use-transparent-background = true

[org.gnome.Terminal.Legacy.Settings]
confirm-close = false
theme-variant = 'dark'
EOF
# Override cho schema chưa cài (vd gnome-terminal) chỉ bị bỏ qua kèm cảnh báo, không lỗi
sudo glib-compile-schemas /usr/share/glib-2.0/schemas
echo "enabled-extensions = $list"

# Kiểm tra mặc định hệ thống thật sự (bỏ qua cài đặt riêng của user) có đủ extension không: một
# file override khác của distro/gói có thể vẫn thắng => báo rõ thay vì "✓" mà reboot xong không có gì
local def missing=()
def="$(XDG_CURRENT_DESKTOP=GNOME GSETTINGS_BACKEND=memory gsettings get org.gnome.shell enabled-extensions 2>/dev/null || true)"
if command -v gsettings >/dev/null; then
  for uuid in "${exts[@]}"; do [[ "$def" == *"$uuid"* ]] || missing+=("$uuid"); done
fi
if (( ${#missing[@]} )); then
  echo "  -> cảnh báo: mặc định hệ thống vẫn chưa bật ${missing[*]} - file override khác thắng?" >&2
  echo "     mặc định hiện tại: ${def:-?}" >&2
fi

# Giá trị đang có hiệu lực cho user (giá trị riêng nếu user đã từng tự bật/tắt extension, không thì
# mặc định ở trên) còn thiếu extension => gộp thêm vào cài đặt riêng của user. Cũng là lưới an toàn
# khi mặc định bị override khác đè (chỉ khi đang trong phiên đồ họa có dbus)
if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] && command -v dconf >/dev/null; then
  local cur new
  cur="$(gsettings get org.gnome.shell enabled-extensions 2>/dev/null \
         || dconf read /org/gnome/shell/enabled-extensions 2>/dev/null || true)"
  if [[ -n "$cur" ]]; then
    new="$cur"
    for uuid in "${exts[@]}"; do
      [[ "$new" == *"$uuid"* ]] && continue
      if [[ "$new" == *"[]" ]]; then new="[$uuid]"; else new="${new%]}, $uuid]"; fi
    done
    if [[ "$new" != "$cur" ]]; then
      dconf write /org/gnome/shell/enabled-extensions "$new"
      echo "Đã gộp vào cài đặt riêng của user: $new"
    fi
  fi
fi
}

# ---------- Cập nhật hệ thống (chạy cuối) ----------

system_upgrade() ( set -e
sudo apt update && sudo apt upgrade -y && sudo apt clean && sudo apt autoremove -y
)

# ---------- Chạy ----------

for s in "${STEPS[@]}"; do
  step "${s%%|*}" "${s##*|}"

  if [[ "${s##*|}" == *prepare_env ]]; then
    # Lỗi ở bước chuẩn bị thì các bước sau chắc chắn hỏng (thiếu zsh/curl/git...) => dừng luôn
    if (( ${#FAILED[@]} )); then
      echo -e "${C_R}Chuẩn bị môi trường lỗi - dừng lại. Xem log: $LOG${C_0}"
      notify_done dialog-error "Chuẩn bị môi trường lỗi - xem $LOG"
      exit 1
    fi
    # Shell hiện tại vẫn là bash: báo cho installer (nvm, SDKMAN) rằng shell là zsh như trên Kali,
    # để chúng ghi cấu hình vào ~/.zshrc thay vì ~/.bashrc
    SHELL="$(command -v zsh)"; export SHELL
  fi
done

ok=$(( ${#STEPS[@]} - ${#FAILED[@]} - ${#SKIPPED[@]} ))
skip_txt=""; (( ${#SKIPPED[@]} )) && skip_txt=", ${#SKIPPED[@]} bỏ qua"
echo -e "\n${C_B}==> Tổng kết${C_0} (log: $LOG)"
echo "Thời gian từng bước:"
printf '  %s\n' "${TIMES[@]}"
printf '  Tổng: %dm%02ds  ·  %d/%d bước OK%s\n' $((SECONDS/60)) $((SECONDS%60)) "$ok" "${#STEPS[@]}" "$skip_txt"
if (( ${#SKIPPED[@]} )); then
  echo -e "${C_Y}Các bước bỏ qua (không phải lỗi):${C_0}"
  printf '  ⊘ %s\n' "${SKIPPED[@]}"
fi
if (( ${#FAILED[@]} )); then
  echo -e "${C_R}Các bước lỗi:${C_0}"
  printf '  - %s\n' "${FAILED[@]}"
  notify_done dialog-warning "$ok/${#STEPS[@]} bước OK, ${#FAILED[@]} bước lỗi$skip_txt - xem $LOG"
elif (( ${#SKIPPED[@]} )); then
  echo -e "${C_G}Không có bước nào lỗi.${C_0}"
  notify_done dialog-information "Không có bước nào lỗi ($ok/${#STEPS[@]} OK$skip_txt) - sắp reboot"
else
  echo -e "${C_G}Tất cả các bước OK.${C_0}"
  notify_done dialog-information "Tất cả ${#STEPS[@]} bước OK - sắp reboot"
fi

read -t 15 -p "Reboot sau 15s (Enter để reboot ngay, Ctrl+C để hủy)... " || true
sudo reboot
