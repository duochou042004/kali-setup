# Changelog

Định dạng theo [Keep a Changelog](https://keepachangelog.com/vi/1.1.0/), phiên bản theo [SemVer](https://semver.org/).
Mục của mỗi tag được dùng làm ghi chú GitHub Release.

## [v1.7.1] - 2026-12-22

### Sửa
- **Chạy lại script trên máy đã cài xong làm mất dữ liệu dotnet của user**: bước "Gỡ .NET 6" gỡ `dotnet-host` (gói dùng chung cho mọi phiên bản) nên apt gỡ luôn .NET 10, rồi bước "Dọn dẹp" xóa `/usr/share/dotnet`, `~/.dotnet` (gồm dotnet tool tự cài) và `~/.nuget`; .NET 10 sau đó được cài lại nhưng tool và cache thì mất. Fedora cũng bị xóa `~/.dotnet`, `~/.nuget`. Giờ:
  - Chỉ gỡ `dotnet-host` khi máy không có phiên bản .NET nào khác ngoài 6.
  - Còn .NET đang dùng thì giữ nguyên `/usr/share/dotnet`, `~/.dotnet`, `~/.nuget`. Máy chỉ có .NET 6 (Kali cài mới) vẫn được dọn sạch như trước.

### Thêm
- Smoke test chạy script **lần 2** trên cùng máy: không bước nào lỗi, .NET 10 không bị gỡ, dữ liệu dotnet của user còn nguyên.

## [v1.7.0] - 2026-12-22

### Thêm
- **Debian**: bước **"Bật Debian backports + nâng git, curl, shellcheck..."** ngay sau bước chuẩn bị môi trường. Thêm kho chính thức `<codename>-backports` (`debian-backports.sources`) rồi chỉ nâng `git git-man curl libcurl4t64 libcurl3t64-gnutls shellcheck wl-clipboard` bằng `-t` (Debian 13: git 2.47 → 2.53, curl 8.14 → 8.23, shellcheck 0.10 → 0.11, wl-clipboard 2.2 → 2.3). Kho để priority 100 nên không gói nào khác bị kéo theo (trừ thư viện mà các gói đó cần). Máy đã tự thêm backports thì dùng lại, không khai báo trùng. README có lệnh tự chọn thêm kernel, mesa, QEMU...
- **`fzf`, `lazygit`, `actionlint`** từ duo-apt (Kali/Debian/Ubuntu). Fedora: `fzf`, `lazygit` từ repo Fedora, `actionlint` từ GitHub Releases (kiểm tra SHA-256).
- Bật fzf trong `~/.zshrc` (`source <(fzf --zsh)`: Ctrl+R, Ctrl+T, Alt+C); đã có dòng này thì không thêm lần nữa.
- Bước "Cài công cụ CLI" thêm **`python3-yaml`, `yamllint`, `qemu-user-static`**. Kali và Ubuntu 26.04 đã bỏ gói `qemu-user-static` nên cài `qemu-user qemu-user-binfmt`.
- Smoke test: từng gói đúng nguồn backports, không gói ngoài danh sách bị kéo theo, không khai báo repo trùng (nhánh Debian + Docker giả lập máy đã tự thêm backports), fzf chỉ nạp một lần, các công cụ mới chạy được.
- Smoke test Fedora: tự chuyển mirror khi tải dưới 100 KB/s (CI từng treo hết 30 phút vì mirror ~20 KB/s). Chỉ áp dụng trong container test.

### Sửa
- Bước duo-apt không còn báo lỗi khi máy đã cài sẵn bản distro **mới hơn** duo-apt (apt không hạ cấp): giữ nguyên bản đang có.
- Bước Semgrep: hết cảnh báo nhầm `'~/.local/bin' is not on your PATH` của pipx trong log.

## [v1.6.0] - 2026-12-19

### Thay đổi
- Kali/Debian/Ubuntu: **`glab` lấy từ repo apt riêng duo-apt** thay WakeMeOps. Bước "Cài GitLab CLI (glab)" thành **"Cài glab, gitleaks, osv-scanner, rclone, pipx (repo duo-apt)"**:
  - Khóa `duo-apt.asc` phải chứa đúng **một** khóa primary với fingerprint `51EEBF678BE022FD727AD9DC5A4A644D537FC837` (apt tin mọi khóa trong file `Signed-By`, nên khóa lạ nối thêm cũng bị từ chối). Kiểm tra trước khi đặt vào `/etc/apt/keyrings`; sai thì xóa khóa + repo duo-apt và báo lỗi.
  - Ghim ưu tiên (`/etc/apt/preferences.d/duo-apt`, 990) để 5 gói luôn lấy từ duo-apt thay bản cùng tên của distro, sau khi cài kiểm tra lại nguồn của từng gói.
  - Máy đã chạy bản cũ: gỡ repo WakeMeOps (`wakemeops.sources`/`.list` + khóa).
- **pipx** lấy từ duo-apt (bản của Debian/Kali khá cũ) => bước "Cài công cụ CLI" không cài pipx nữa (Fedora giữ nguyên, pipx của Fedora đủ mới).

### Thêm
- Bước **"Cài Semgrep qua pipx"**: `pipx install semgrep` bằng pipx của duo-apt (Fedora: pipx của Fedora), vào `~/.local/bin`; chạy lại script thì `pipx upgrade`.
- Bước **"Cài Trivy"** theo hướng dẫn chính thức (repo `aquasecurity.github.io/trivy-repo`: deb `generic main`, Fedora dùng repo rpm). Kali có gói `trivy` riêng (`…-0kali1`, cùng số upstream thì apt coi là mới hơn) => ghim `trivy` vào repo Aqua (`/etc/apt/preferences.d/trivy`).
- Fedora: bước **"Cài glab, gitleaks, osv-scanner, rclone (dnf + GitHub)"** — `glab gitleaks rclone` từ repo Fedora; `osv-scanner` không có trong repo Fedora nên tải binary chính thức từ GitHub Releases, kiểm tra `SHA256SUMS`, cài vào `/usr/local/bin`.
- Fedora: zsh đăng nhập có `~/.local/bin` trong PATH như Kali/Debian (nơi pipx cài semgrep): thêm đoạn PATH giống `/etc/skel/.profile` của Debian vào `~/.profile` (`~/.zprofile` của Kali nạp file này; bash trên Fedora dùng `~/.bash_profile` nên không ảnh hưởng).
- Smoke test: kiểm tra khóa/repo/pin duo-apt, từng gói lấy từ duo-apt, repo WakeMeOps cũ bị gỡ (giả lập trên Kali), Semgrep cài qua pipx, và `gitleaks osv-scanner rclone pipx semgrep trivy` chạy được từ zsh.

## [v1.5.1] - 2026-12-17

### Sửa
- **Fedora Workstation**: reboot xong mọi extension GNOME đều tắt (phải tự bật lại trong app Extensions). Nguyên nhân: gói `fedora-release-identity-workstation` có file override **không đánh số** `org.gnome.shell.gschema.override` (chỉ bật `background-logo@fedorahosted.org`); `glib-compile-schemas` áp dụng file override theo thứ tự tên, chữ cái xếp sau chữ số, nên file đó đè `enabled-extensions` trong `90_kali-setup.gschema.override`. Các tweak khác (dark mode, dock, phím tắt...) không bị ảnh hưởng. Debian không có file như vậy nên không bị.
  - Đổi tên override thành **`zz_kali-setup.gschema.override`** (xếp sau mọi file override); chạy lại script thì file `90_` cũ tự bị xóa.
  - Sau khi ghi override, kiểm tra mặc định thật sự có đủ extension, thiếu thì **cảnh báo** thay vì báo ✓.
  - Trong phiên đồ họa: gộp extension còn thiếu vào cài đặt riêng của user dựa trên giá trị **đang có hiệu lực** (trước chỉ khi user đã có giá trị riêng) — lưới an toàn nếu override khác vẫn thắng.
- Smoke test Fedora giả lập file override của Fedora Workstation (image `fedora` không có, nên CI không bắt được lỗi này) và file `90_` cũ.
- `tests/run-local.sh` chạy được trên máy host có SELinux (Fedora): tắt nhãn SELinux cho container test (`--security-opt label=disable`), trước đây báo `Permission denied` khi đọc repo.

## [v1.5.0] - 2026-12-15

### Thêm
- **Fedora** (thử trên Fedora 45): cùng lệnh cài; `kali-setup.sh` nhận diện Fedora rồi nạp các bước riêng từ **`fedora-setup.sh`** (tải cùng phiên bản, kiểm tra cú pháp). Kết quả giống Debian: zsh + `.zshrc` Kali, công cụ CLI, Java/SDKMAN, .NET 10 (gói Fedora), Node 26 + pnpm, gh (repo `gh-cli`), glab (gói Fedora), WARP, Podman + podman-compose, fcitx5 + Unikey (`fcitx5-autostart` + imsettings), GNOME extension + tweak như Kali (theme GTK3 `adw-gtk3-dark`; repo Fedora không có DING và Extension Manager). WARP tự lùi về repo của bản Fedora gần nhất khi Cloudflare chưa có repo cho bản đang dùng.
- **Debian**: bước "Cài Podman hoặc Docker (chọn)" — hỏi cài Podman (repo Debian, bản 5.4.x khá cũ) hay **Docker** (Docker Engine + CLI + buildx/compose plugin từ repo chính chủ `download.docker.com`, theo hướng dẫn chính thức, thêm user vào nhóm `docker`). Không trả lời trong 60s => Podman. Chọn sẵn: `KALI_SETUP_CONTAINER=podman|docker`.
- CI/`tests/run-local.sh`: smoke test thêm Fedora 45 và Debian 13 nhánh Docker. Release kèm `fedora-setup.sh` (có trong `SHA256SUMS`).

### Thay đổi
- Bước "GNOME giống Kali": tách phần chung (VPN IP, bật extension, gsettings override) dùng cho cả Debian và Fedora; nhận cả UUID AppIndicator gốc (`appindicatorsupport@rgcjonas.gmail.com`).

## [v1.4.1] - 2026-11-29

### Thay đổi
- Bước "Cài công cụ CLI" chạy trên **cả Kali** (trước chỉ Ubuntu/Debian): Kali cài mới cũng thiếu `wl-clipboard`, `shellcheck`... Gói đã có thì bỏ qua. Smoke test kiểm tra công cụ CLI trên cả 3 distro.
- Bước "Cài công cụ CLI" cài thêm `python3-pip python3-venv` để giống Kali — có lệnh `pip`/`pip3` và `python -m venv` chạy được (trước đây chỉ có `python`/`python3`). Smoke test kiểm tra `pip`, `pip3` và tạo venv.

## [v1.4.0] - 2026-11-20

### Thay đổi
- Node.js **26 LTS** (thay 24) qua nvm **v0.41.0**, theo hướng dẫn chính thức trên nodejs.org; dùng **pnpm** thay npm: cài Corepack (`npm install -g corepack`, Node 25+ không còn kèm) rồi `corepack enable pnpm`. Không hỏi Y/n khi Corepack tải pnpm lần đầu.
- Ubuntu/Debian: bước "Gỡ Java cũ (apt)", "Gỡ .NET 6" chỉ gỡ gói **đang cài**; máy cài mới không có Java/.NET thì **bỏ qua** (⊘) kèm lý do. "Dọn dẹp + xóa alternatives" bỏ qua khi không có gì sót lại. Kali giữ nguyên như cũ.

### Thêm
- Ubuntu/Debian: bước **"Cài công cụ CLI (clipboard, Python, shellcheck, pipx)"** — kiểm tra và cài gói còn thiếu: `wl-clipboard xclip python3-jsonschema python-is-python3 shellcheck pipx`.
- Phát hành không cần clone: **Actions → Release → Run workflow**, nhập tag — Actions tự chạy `scripts/release.sh` (ghim phiên bản, tạo tag) rồi tạo GitHub Release.
- Smoke test: kiểm tra Node 26, `corepack`, `pnpm`, các công cụ CLI và các bước gỡ Java/.NET được bỏ qua trên Ubuntu/Debian.

## [v1.3.0] - 2026-11-19

### Thêm
- Debian: bước **"GNOME giống Kali (extension + tweak)"** — cài và bật bộ extension như Kali (Apps Menu, Dash to Dock, DING, Places, Removable Drive Menu, System Monitor, Tiling Assistant, AppIndicators, User Themes, VPN IP), GNOME Tweaks, Extension Manager; ghi gsettings override theo `kali-themes` (nút minimize/maximize, dark mode, phím tắt, cấu hình dock, màu GNOME Terminal). VPN IP lấy từ GitLab Kali (ghim tag). Bỏ qua (⊘) khi máy không có GNOME.
- Smoke test: Debian 13 test nhánh có GNOME.

### Thay đổi
- CI/`tests/run-local.sh` chỉ test Ubuntu 26.04, Debian 13, Kali rolling (bỏ Ubuntu 24.04, Debian 12 cho nhanh). Script vẫn chạy trên bản cũ nhưng không còn được test.

## [v1.2.1] - 2026-11-08

### Sửa
- Bước "Chrome + fcitx5" báo **lỗi** trên mọi máy chưa cài Google Chrome (Kali/Ubuntu/Debian cài mới đều chưa có). Giờ báo **bỏ qua** (⊘) kèm lý do và cách xử lý, không tính là lỗi.

### Thêm
- Trạng thái "bỏ qua" cho bước: hàm bước gọi `skip "lý do"`; tổng kết hiện `n/N bước OK, k bỏ qua` và danh sách "Các bước bỏ qua (không phải lỗi)".
- Smoke test không còn chấp nhận bước lỗi nào; Kali test nhánh đã cài Chrome, Ubuntu/Debian test nhánh bỏ qua.

## [v1.2.0] - 2026-11-08

### Thêm
- Tag tự ghim phiên bản: `curl -fsSL .../v1.2.0/install.sh | bash` tự lấy `kali-setup.sh` + `dotfiles/` của đúng tag, không cần `KALI_SETUP_REF`. Phát hành bằng `scripts/release.sh`.
- Giao diện: banner kiểu prompt Kali (phiên bản, distro, số bước, log), tiến độ `[n/N]`, ✓/✗ kèm thời gian sau mỗi bước, tổng kết `n/N bước OK`.
- Khi xong: tiếng bíp + thông báo desktop (`notify-send`) nếu đang trong phiên đồ họa.
- Tắt màu bằng `NO_COLOR=1`; tự tắt màu khi output không phải terminal.
- CI (GitHub Actions): `bash -n`, shellcheck, smoke test chạy toàn bộ script trên Ubuntu 24.04/26.04, Debian 12/13, Kali rolling.
- Release tự động khi push tag: kiểm tra tag đã ghim, tạo GitHub Release với ghi chú từ CHANGELOG, `SHA256SUMS` và lệnh cài kèm checksum.
- `tests/run-local.sh` chạy smoke test song song bằng podman/docker.

### Thay đổi
- Danh sách bước gom vào mảng `STEPS` (thứ tự và nội dung các bước không đổi).

## [v1.1.1] - 2026-11-07

### Thêm
- Ubuntu/Debian: `/etc/zsh/zprofile` nạp `/etc/profile` giống Kali (`dpkg-divert --local`), để zsh đăng nhập có `/etc/profile.d/*`.

## [v1.1.0] - 2026-11-07

### Thêm
- Hỗ trợ Ubuntu và Debian: tự nhận diện distro; bước đầu cài gói nền, zsh + `.zshrc`/`.zprofile` của Kali, đổi shell đăng nhập sang zsh.
- .NET 10 theo distro (Ubuntu: archive/`ppa:dotnet/backports`; Debian: repo Microsoft theo phiên bản); repo WARP theo codename có fallback; `im-config -w`/`-n` theo khả năng.

### Thay đổi
- Chỉ gỡ gói mà apt/dpkg biết tới (trên Kali kết quả không đổi).

## [v1.0.0] - 2026-11-07

### Thêm
- Cài đặt một dòng `curl -fsSL .../install.sh | bash` cho `kali-setup.sh` (setup chuẩn Kali, giữ nguyên).

[v1.2.1]: https://github.com/duochou042004/kali-setup/compare/v1.2.0...v1.2.1
[v1.2.0]: https://github.com/duochou042004/kali-setup/compare/v1.1.1...v1.2.0
[v1.1.1]: https://github.com/duochou042004/kali-setup/compare/v1.1.0...v1.1.1
[v1.1.0]: https://github.com/duochou042004/kali-setup/compare/v1.0.0...v1.1.0
[v1.0.0]: https://github.com/duochou042004/kali-setup/tree/v1.0.0
