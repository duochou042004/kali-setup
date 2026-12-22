# kali-setup

[![CI](https://github.com/duochou042004/kali-setup/actions/workflows/ci.yml/badge.svg)](https://github.com/duochou042004/kali-setup/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/duochou042004/kali-setup)](https://github.com/duochou042004/kali-setup/releases/latest)

Setup developer chuẩn sau khi cài mới Kali Linux (Java/SDKMAN, .NET 10, Node 26 LTS/nvm + pnpm, gh, glab, lazygit, fzf, actionlint, security scanner (gitleaks, osv-scanner, Semgrep, Trivy), WARP, Podman/Docker, fcitx5...).

Hỗ trợ **Kali** (chuẩn gốc), **Ubuntu**, **Debian** và **Fedora** — script tự nhận diện distro qua `/etc/os-release`.
Fedora (họ RPM/dnf) dùng các bước riêng trong [fedora-setup.sh](fedora-setup.sh) nhưng cho **kết quả giống Debian**
([xem dưới](#fedora)). Cùng một lệnh cài cho mọi distro.

## Cài đặt một dòng

Chạy bằng **user thường** có quyền sudo (không chạy bằng `sudo`), trong một terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/duochou042004/kali-setup/main/install.sh | bash
```

Debian/Ubuntu bản tối giản chưa có `curl` (Fedora có sẵn `curl`):

```bash
wget -qO- https://raw.githubusercontent.com/duochou042004/kali-setup/main/install.sh | bash
```

> Máy sẽ **tự reboot** ở cuối (Ctrl+C trong 15s để hủy). Log: `~/kali-setup.log`.

`| bash` chỉ là chương trình đọc script (script viết bằng cú pháp bash) — không đổi terminal của bạn,
nên trên Kali đang dùng zsh vẫn chạy y như vậy.

### Cố định phiên bản

Thay `main` bằng tag (xem [Releases](https://github.com/duochou042004/kali-setup/releases)) — từ **v1.2.0**,
`install.sh` của tag nào tự lấy `kali-setup.sh` + `dotfiles/` của đúng tag đó:

```bash
curl -fsSL https://raw.githubusercontent.com/duochou042004/kali-setup/v1.7.1/install.sh | bash
```

Mỗi GitHub Release có sẵn lệnh cài kèm checksum (`KALI_SETUP_SHA256`) và file `SHA256SUMS`.

> Tag cũ (v1.0.0 – v1.1.1) chưa tự ghim, cần thêm `KALI_SETUP_REF=<tag>` trước `bash`.

### Khi chạy trông như thế nào

```text
┌──(kali-setup v1.5.0)──────────────────────────────────────────
│ Distro  : Ubuntu 24.04.3 LTS (ubuntu 24.04 noble)
│ User    : duong@laptop
│ Số bước : 19 (gồm bước chuẩn bị môi trường giống Kali)
│ Log     : /home/duong/kali-setup.log
└───────────────────────────────────────────────────────────────

==> [1/19] Chuẩn bị môi trường giống Kali (gói nền + zsh)
...
✓ Chuẩn bị môi trường giống Kali (gói nền + zsh) (1m01s)

==> Tổng kết (log: /home/duong/kali-setup.log)
Thời gian từng bước:
  ✓  1m01s  Chuẩn bị môi trường giống Kali (gói nền + zsh)
  ✓  0m25s  Cài công cụ CLI (clipboard, Python, shellcheck)
  ⊘  0m00s  Gỡ Java cũ (apt) (bỏ qua)
  ...
  ⊘  0m00s  Chrome + fcitx5 (bỏ qua)
  ✓  0m09s  apt update/upgrade/clean
  Tổng: 4m36s  ·  15/19 bước OK, 4 bỏ qua
Các bước bỏ qua (không phải lỗi):
  ⊘ Gỡ Java cũ (apt): Ubuntu cài mới không có sẵn Java (apt) như Kali - không có gì để gỡ
  ...
  ⊘ Chrome + fcitx5: chưa cài Google Chrome - cài Chrome rồi chạy lại script để bật gõ tiếng Việt cho Chrome
Không có bước nào lỗi.
```

- `✓` thành công · `✗` lỗi (liệt kê ở "Các bước lỗi", xem log) · `⊘` **bỏ qua**: bước không áp dụng được
  trên máy này, có ghi lý do, **không phải lỗi**.
- **"Chrome + fcitx5"** bị bỏ qua khi chưa cài Google Chrome: bước này chỉ chỉnh shortcut của Chrome
  (gói `google-chrome-stable`), mà Kali/Ubuntu/Debian cài mới đều chưa có Chrome. Cài Chrome rồi chạy lại script.
- **"Gỡ Java cũ" / "Gỡ .NET 6" / "Dọn dẹp"** trên Ubuntu/Debian bị bỏ qua khi máy không có sẵn
  Java/.NET (máy cài mới đều vậy — khác Kali có sẵn OpenJDK). Nếu bạn đã tự cài các gói đó thì vẫn gỡ như Kali.
  Chạy lại script thì .NET đang dùng (vd .NET 10), `~/.dotnet` và `~/.nuget` được giữ nguyên.
- **"GNOME giống Kali"** (Debian, Fedora) bị bỏ qua khi máy không có desktop GNOME (`gnome-shell`).
- **Debian**: tới bước **"Cài Podman hoặc Docker (chọn)"** script dừng lại hỏi ([xem dưới](#podman-hoặc-docker-debian)).

Xong sẽ có tiếng bíp + thông báo desktop (`notify-send`, nếu có). Tắt màu: `NO_COLOR=1`.

## Khác biệt theo distro

| | Kali | Debian | Ubuntu | Fedora |
|---|---|---|---|---|
| Chuẩn bị môi trường | — (đã có sẵn) | cài gói nền + zsh kiểu Kali | cài gói nền + zsh kiểu Kali | cài gói nền + zsh kiểu Kali (dnf) |
| git, curl, shellcheck, wl-clipboard | repo Kali (rolling) | **trixie-backports** ([xem dưới](#debian-backports)) | repo Ubuntu | repo Fedora |
| .NET 10 | repo Microsoft `debian/13` | repo Microsoft `debian/<VERSION_ID>` | gói Ubuntu / `ppa:dotnet/backports` | gói Fedora `dotnet-sdk-10.0` |
| gh | repo cli.github.com | như Kali | như Kali | repo `gh-cli` (dnf5) |
| glab, lazygit, fzf, actionlint, gitleaks, osv-scanner, rclone, pipx | repo **duo-apt** ([xem dưới](#glab-lazygit-fzf-scanner-repo-duo-apt)) | như Kali | như Kali | gói Fedora; osv-scanner, actionlint từ GitHub Releases |
| Semgrep / Trivy | `pipx install semgrep` / repo Trivy (deb) | như Kali | như Kali | như Kali / repo Trivy (rpm) |
| Repo WARP | `trixie` | codename (fallback `trixie`) | codename (fallback `noble`) | `rpm/<VERSION_ID>` (fallback bản Fedora gần nhất) |
| Container | Podman | **hỏi: Podman hoặc Docker** | Podman | Podman (bản mới của Fedora) |
| Bộ gõ mặc định | `im-config -w` | `-w` nếu có, không thì `-n` | `-w` nếu có, không thì `-n` | `fcitx5-autostart` + imsettings |
| Công cụ CLI | cài nếu thiếu | cài nếu thiếu | cài nếu thiếu | cài nếu thiếu (tên gói Fedora) |
| Gỡ Java/.NET 6 cũ | gỡ (Kali có sẵn) | chỉ gỡ gói đang cài, không có thì bỏ qua | chỉ gỡ gói đang cài, không có thì bỏ qua | chỉ gỡ gói đang cài, không có thì bỏ qua |
| GNOME extension + tweak | — (đã có sẵn) | cài + bật như Kali ([xem dưới](#gnome-giống-kali-debian-fedora)) | — (dùng bộ của Ubuntu) | như Debian (trừ DING, Extension Manager) |

Công cụ CLI: `wl-clipboard xclip python3-jsonschema python-is-python3 python3-pip python3-venv shellcheck python3-yaml yamllint qemu-user-static` (pipx lấy từ duo-apt)
(Fedora: `wl-clipboard xclip python3-jsonschema python-unversioned-command python3-pip ShellCheck pipx python3-pyyaml yamllint qemu-user-static`).

`qemu-user-static` để chạy binary/container kiến trúc khác (vd `docker run --platform linux/arm64 ...`). Kali và Ubuntu 26.04
đã bỏ gói này → script cài `qemu-user qemu-user-binfmt` thay thế (lệnh là `qemu-aarch64`, không có đuôi `-static`).

Trên Ubuntu/Debian/Fedora, bước **"Chuẩn bị môi trường giống Kali"** chạy đầu tiên:

1. Cài gói mà Kali có sẵn: `git curl wget gnupg zip unzip zsh zsh-autosuggestions zsh-syntax-highlighting command-not-found im-config` (+ `software-properties-common` trên Ubuntu).
2. Cài `~/.zshrc`, `~/.zprofile` mặc định của Kali ([dotfiles/](dotfiles/), lấy từ `/etc/skel` của gói `kali-defaults`) — prompt `┌──(user㉿host)-[~]`, gợi ý lệnh, tô màu cú pháp, Tab completion dạng menu. `~/.zshrc` cũ được backup thành `~/.zshrc.bak.<thời gian>`.
3. Giống Kali: `/etc/zsh/zprofile` nạp thêm `/etc/profile` (+ `/etc/profile.d/*`, ví dụ PATH snap/flatpak). Làm bằng `dpkg-divert --local` (bản gốc giữ ở `/etc/zsh/zprofile.original`) nên nâng cấp `zsh-common` không ghi đè. Fedora: `/etc/zprofile` của Fedora đã làm sẵn việc này.
4. Đổi shell đăng nhập sang zsh (`chsh`, Fedora: `usermod -s`), có hiệu lực sau reboot cuối script.
5. Các bước sau chạy với `SHELL=zsh` để nvm/SDKMAN ghi cấu hình vào `~/.zshrc` giống trên Kali.

Nếu bước này lỗi, script dừng luôn (các bước sau phụ thuộc vào nó).

Riêng Debian, ngay sau đó là bước **"Bật Debian backports..."** ([xem dưới](#debian-backports)).

Tiếp theo là bước **"Cài công cụ CLI"** (chạy trên cả Kali, vì Kali cài mới cũng thiếu `wl-clipboard`, `shellcheck`...): kiểm tra và cài gói còn thiếu trong
danh sách ở trên
(`wl-copy`/`xclip` cho clipboard Wayland/X11; giống Kali: `python` trỏ tới `python3`, có `pip`/`pip3` và `python -m venv`).

### Debian backports

Gói trong Debian stable bị đóng băng từ lúc phát hành (Debian 13: git 2.47, curl 8.14). `<codename>-backports` là kho
chính thức của Debian, chứa gói mới từ nhánh testing được build lại cho stable. Bước
**"Bật Debian backports + nâng git, curl, shellcheck..."** chạy ngay sau bước chuẩn bị môi trường để các bước sau dùng luôn bản mới:

1. Thêm `/etc/apt/sources.list.d/debian-backports.sources`. Máy đã tự thêm backports từ trước thì dùng luôn, không khai báo trùng.
2. Chỉ nâng các gói sau (`apt install -t trixie-backports`): `git git-man curl libcurl4t64 libcurl3t64-gnutls shellcheck wl-clipboard`.

apt để backports ở priority 100 nên **không gói nào khác tự nhảy sang backports** (trừ thư viện mà các gói trên cần, vd HTTP/3 của curl); các gói đã lấy từ đó thì `apt upgrade`
vẫn nâng tiếp. Script cố ý không nâng những thứ dưới đây, cần thì tự chọn (backports nhận bản vá bảo mật chậm hơn
stable, nên chỉ lấy gói thật sự cần):

| Cần gì | Lệnh |
|---|---|
| Phần cứng mới (kernel + driver GPU) | `sudo apt install -t trixie-backports linux-image-amd64 mesa-vulkan-drivers libgl1-mesa-dri` |
| Máy ảo QEMU/KVM mới (thay luôn `qemu-user-static` bằng `qemu-user` 11.x) | `sudo apt install -t trixie-backports qemu-system-x86` |
| Công cụ build, terminal | `sudo apt install -t trixie-backports cmake golang-go tmux` |
| Xem các gói đang cài từ backports | `dpkg -l \| grep '~bpo'` |

**Podman không có trong trixie-backports** (vẫn 5.4.x) → muốn bản mới thì chọn [Docker](#podman-hoặc-docker-debian).

### glab, lazygit, fzf, scanner (repo duo-apt)

Kali/Debian/Ubuntu: `glab`, `lazygit`, `fzf`, `actionlint`, `gitleaks`, `osv-scanner`, `rclone`, `pipx` lấy từ repo apt riêng
**duo-apt** (thay WakeMeOps của bản cũ; `pipx`, `lazygit`, `fzf` của Debian khá cũ, `actionlint` thì distro không có).
Bước **"Cài glab, lazygit, fzf, actionlint, scanner, rclone, pipx"**:

1. Tải khóa `duo-apt.asc`, kiểm tra file chứa **đúng một** khóa primary và fingerprint là
   `51EEBF678BE022FD727AD9DC5A4A644D537FC837` (apt tin **mọi** khóa trong file `Signed-By`, nên khóa lạ nối thêm
   cũng bị từ chối). Kiểm tra trên file tạm; sai => **MISMATCH**, xóa khóa + repo duo-apt, bước báo lỗi.
2. Ghi `/etc/apt/keyrings/duo-apt.asc`, `/etc/apt/sources.list.d/duo-apt.sources` (suite `stable`, amd64/arm64).
3. Ghim ưu tiên (`/etc/apt/preferences.d/duo-apt`, priority 990) để các gói này lấy từ duo-apt thay vì bản
   cùng tên của distro; sau khi cài, script kiểm tra từng gói đúng là bản của duo-apt (máy đã cài sẵn bản distro
   mới hơn thì giữ nguyên, không hạ cấp).
4. Máy đã chạy bản cũ: gỡ repo WakeMeOps (`wakemeops.sources`/`.list` + khóa); `glab` được nâng lên bản duo-apt.
5. Bật fzf trong `~/.zshrc` (`source <(fzf --zsh)`): **Ctrl+R** tìm lịch sử lệnh, **Ctrl+T** chọn file, **Alt+C** `cd`,
   `**<Tab>` hoàn tất. Đã có dòng này thì không thêm lần nữa.

Tiếp theo: **Semgrep** cài bằng `pipx install semgrep` — dùng pipx của duo-apt, cài vào `~/.local/bin` của user
(chạy lại script thì `pipx upgrade semgrep`). **Trivy** theo hướng dẫn chính thức (repo
`aquasecurity.github.io/trivy-repo`, deb `generic main` / rpm); Kali có gói `trivy` riêng nên `trivy` được ghim vào repo Aqua.

Fedora không dùng được repo apt: `glab lazygit fzf gitleaks rclone pipx` có bản mới trong repo Fedora; `osv-scanner` và
`actionlint` không có trong repo Fedora nên lấy binary chính thức từ GitHub Releases (kiểm tra SHA-256) vào `/usr/local/bin`.

### Node.js + pnpm

Theo hướng dẫn chính thức trên [nodejs.org](https://nodejs.org/en/download): nvm `v0.41.0` → `nvm install 26`
(Node.js 26 LTS) → `npm install -g corepack` (từ Node 25 Corepack không còn đi kèm) → `corepack enable pnpm`.
Dùng `pnpm` thay cho `npm` (`pnpm install`, `pnpm add <gói>`, `pnpm dlx <lệnh>` thay `npx`).

### Podman hoặc Docker (Debian)

Podman trong repo Debian 13 là bản 5.4.x — dùng được nhưng khá cũ. Trên Debian, tới bước
**"Cài Podman hoặc Docker (chọn)"** script hỏi:

```text
Podman trong repo Debian 13: 5.4.2+ds1-2+b2 (khá cũ). Có thể cài Docker thay thế:
  1) Podman + podman-compose (repo Debian)  [mặc định]
  2) Docker CLI + Engine + buildx/compose plugin (repo chính chủ download.docker.com)
Chọn 1 hoặc 2 (60s không chọn => 1):
```

- **1 / Enter / hết 60s** → `podman` + `podman-compose` như trước.
- **2** → cài theo [hướng dẫn chính thức của Docker](https://docs.docker.com/engine/install/debian/): khóa GPG
  `/etc/apt/keyrings/docker.asc`, repo `/etc/apt/sources.list.d/docker.sources`, gói
  `docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin`, rồi thêm user vào nhóm
  `docker` (dùng `docker` không cần `sudo` sau khi reboot). Dùng `docker compose` thay `podman-compose`.
- Chọn sẵn, không hỏi: `curl -fsSL .../install.sh | KALI_SETUP_CONTAINER=docker bash` (hoặc `=podman`).

Kali, Ubuntu, Fedora có Podman đủ mới nên không hỏi.

### Fedora

Fedora khác họ với Kali/Ubuntu/Debian (dnf/rpm thay apt/dpkg) nên các bước nằm ở file riêng
[fedora-setup.sh](fedora-setup.sh). `kali-setup.sh` nhận diện ra Fedora thì tải `fedora-setup.sh` cùng phiên bản
(hoặc lấy bản cạnh nó khi chạy cục bộ), kiểm tra cú pháp rồi nạp vào — banner, tiến độ `[n/N]`, log, tổng kết,
reboot vẫn y như trên các distro khác. Các bước không phụ thuộc distro (SDKMAN, nvm + pnpm, Git, kvm,
Chrome + fcitx5, phần tweak GNOME) dùng chung code với Debian.

Kết quả giống Debian: zsh + `.zshrc` Kali làm shell mặc định, cùng bộ công cụ CLI, Java (SDKMAN), .NET 10,
Node 26 + pnpm, gh, glab + security scanner, WARP, Podman + podman-compose, fcitx5 + Unikey làm bộ gõ mặc định, GNOME như Kali.
Khác biệt nhỏ:

- Repo Fedora không có **Desktop Icons NG (DING)** và **Extension Manager** → không cài 2 cái này
  (app **Extensions** có sẵn để bật/tắt extension).
- GTK3 dùng theme **`adw-gtk3-dark`** (đúng theme Kali dùng) thay `Adwaita-dark` như Debian.
- Cloudflare thường ra repo WARP cho bản Fedora mới chậm vài tháng (Fedora 45 chưa có) → tự dùng repo của bản
  Fedora gần nhất (vd 44).
- Podman lấy từ repo Fedora (Fedora 45: 6.x, mới) nên không cần lựa chọn Docker.

User cần thuộc nhóm `wheel` để dùng `sudo` (tick "Administrator" khi cài Fedora).

> Ký tự `㉿` trong prompt cần font có hỗ trợ (Ubuntu Desktop thường có sẵn; nếu hiện ô vuông: `sudo apt install fonts-noto-cjk`).
> Màu/font của ứng dụng terminal (qterminal trên Kali, GNOME Terminal trên Ubuntu) là cài đặt riêng của ứng dụng, script không đổi.

### GNOME giống Kali (Debian, Fedora)

Kali và Ubuntu cài sẵn, bật sẵn một bộ GNOME extension; Debian và Fedora Workstation cài GNOME thuần thì không có.
Trên Debian/Fedora có desktop GNOME, bước **"GNOME giống Kali (extension + tweak)"** làm giống Kali
(theo gói `kali-desktop-gnome` và file `kali-themes.gsettings-override`):

1. Cài extension từ repo Debian/Fedora: Apps Menu, Dash to Dock, Desktop Icons NG (DING), Places Status Indicator,
   Removable Drive Menu, System Monitor, Tiling Assistant, AppIndicators, User Themes — cùng app
   **Extensions**, **Extension Manager**, **GNOME Tweaks**. Gói nào distro không có thì bỏ qua (Fedora: không có DING, Extension Manager).
2. **VPN IP** (hiện IP VPN trên thanh trên cùng) chỉ có trong repo Kali: tải mã nguồn từ
   [gnome-shell-extension-vpnip](https://gitlab.com/kalilinux/packages/gnome-shell-extension-vpnip) (MIT, ghim tag
   `VPNIP_REF` trong script) vào `/usr/share/gnome-shell/extensions/`. Cần GNOME 48+ (Debian 13, Fedora 42+).
3. Ghi mặc định hệ thống `/usr/share/glib-2.0/schemas/zz_kali-setup.gschema.override` (tên `zz_` để xếp sau mọi
   file override khác, kể cả file không đánh số của Fedora Workstation — glib áp dụng file xếp sau cùng): bật các extension trên,
   cấu hình Dash to Dock / DING / Tiling Assistant / System Monitor như Kali, nút minimize/maximize, dark mode
   (`prefer-dark` + `Adwaita-dark`, Fedora `adw-gtk3-dark`), phím tắt Super+Tab / Super+D, GNOME Terminal màu Kali.
   Đây là giá trị **mặc định** — cài đặt bạn đã tự đổi được giữ nguyên (riêng danh sách extension: chỉ gộp thêm).
4. Không đổi theme Kali-Dark, icon, wallpaper, font (không có trên Debian/Fedora).

Có hiệu lực sau khi đăng nhập lại (script tự reboot ở cuối). Gỡ phần tweak:

```bash
sudo rm /usr/share/glib-2.0/schemas/zz_kali-setup.gschema.override && sudo glib-compile-schemas /usr/share/glib-2.0/schemas
```

## Biến môi trường

Đặt trước `bash`, ví dụ `curl -fsSL .../install.sh | NO_COLOR=1 bash`.

| Biến                | Mặc định                     | Ý nghĩa                                   |
|---------------------|------------------------------|-------------------------------------------|
| `KALI_SETUP_REPO`   | `duochou042004/kali-setup`   | Repo GitHub chứa `kali-setup.sh`          |
| `KALI_SETUP_REF`    | phiên bản của `install.sh`   | Branch / tag / commit                     |
| `KALI_SETUP_URL`    | (tính từ REPO/REF)           | URL đầy đủ tới `kali-setup.sh`            |
| `KALI_SETUP_SHA256` | (trống)                      | Bắt buộc khớp SHA-256 trước khi chạy      |
| `KALI_SETUP_FORCE`  | `0`                          | `1` = thử distro khác theo `ID_LIKE` (Mint, Pop!_OS, Nobara...) |
| `KALI_SETUP_CONTAINER` | (hỏi)                     | Debian: `podman` hoặc `docker` — chọn sẵn, không hỏi |
| `NO_COLOR`          | (trống)                      | Đặt bất kỳ giá trị nào để tắt màu         |

> `KALI_SETUP_SHA256` chỉ kiểm tra `kali-setup.sh`; `dotfiles/` và `fedora-setup.sh` được tải từ cùng ref (ghim tag để
> cố định; checksum của chúng có trong `SHA256SUMS` của Release).

## Chạy cục bộ

```bash
git clone https://github.com/duochou042004/kali-setup && cd kali-setup && ./kali-setup.sh
```

> Đừng pipe trực tiếp `kali-setup.sh` vào bash — hãy dùng `install.sh`.

## Phát triển

| File | Vai trò |
|---|---|
| [kali-setup.sh](kali-setup.sh) | Script chính; danh sách bước nằm trong mảng `STEPS` |
| [fedora-setup.sh](fedora-setup.sh) | Các bước riêng cho Fedora (dnf), được `kali-setup.sh` nạp khi nhận diện ra Fedora |
| [install.sh](install.sh) | Bootstrapper cho `curl \| bash` |
| [dotfiles/](dotfiles/) | `.zshrc`/`.zprofile` của Kali cho Ubuntu/Debian |
| [tests/smoke.sh](tests/smoke.sh) | Chạy toàn bộ script 2 lần trong container (cài mới + chạy lại) rồi kiểm tra kết quả |
| [tests/run-local.sh](tests/run-local.sh) | Chạy smoke test song song (như CI) bằng podman/docker |
| [scripts/release.sh](scripts/release.sh) | Phát hành tag tự ghim phiên bản |
| [CHANGELOG.md](CHANGELOG.md) | Lịch sử thay đổi (ghi chú cho GitHub Release lấy từ đây) |

**Test:** `tests/run-local.sh` (hoặc `tests/run-local.sh debian:13` cho 1 distro, `debian:13+docker` cho nhánh Docker).
CI chạy shellcheck + smoke test trên Ubuntu 26.04, Debian 13 (Podman), Debian 13 (Docker), Kali rolling, Fedora 45
mỗi lần push lên `main`.
Smoke test **không chấp nhận bước lỗi nào**; Kali giả lập máy đã cài Chrome (test nhánh cấu hình),
Ubuntu/Debian là máy chưa có Chrome (test nhánh bỏ qua).
Debian 13 và Fedora 45 giả lập máy có GNOME (test cài extension).

Bước mới không áp dụng được trên mọi máy thì gọi `skip "lý do"` trong hàm bước (đừng để nó báo lỗi).

**Phát hành phiên bản mới:**

1. Thêm mục `## [vX.Y.Z] - YYYY-MM-DD` vào [CHANGELOG.md](CHANGELOG.md), commit, push `main`, chờ CI xanh.
2. `scripts/release.sh vX.Y.Z --dry-run` để xem trước, rồi `scripts/release.sh vX.Y.Z`.
   Không cần clone: vào **Actions → Release → Run workflow** (nhánh `main`), nhập `vX.Y.Z` —
   GitHub Actions tự chạy `scripts/release.sh` rồi tạo Release.

`release.sh` tạo một commit phát hành (con của `main`, không nằm trên `main`) đổi dòng
`"main"  # @release-ref` trong `install.sh` và `kali-setup.sh` thành tag, gắn tag vào commit đó và push tag.
GitHub Actions kiểm tra tag đã ghim đúng rồi tạo GitHub Release kèm `SHA256SUMS`.
Vì vậy trên GitHub, commit của tag hiện "does not belong to any branch" — đó là chủ ý.

## Ghi công

`dotfiles/zshrc` và `dotfiles/zprofile` sao chép nguyên vẹn từ `/etc/skel` của gói
[kali-defaults](https://gitlab.com/kalilinux/packages/kali-defaults) (Kali Linux).
