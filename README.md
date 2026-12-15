# Theta OS by Nix

kiwi の NixOS 設定です。GitHub のこのリポジトリが「OS の設計図」になっていて、PC 側はここを読んで同じ環境を組み立てます。

- 見た目: **Hyprland** + **Quickshell**（バーとデスクトップの部品を QML で自作）+ Rofi + Kitty。**テーマはその場で切り替え**（`Super + T`）、アプリのアイコンは **Gemini で描き直し**（下の「テーマ」）
- 日本語: `ja_JP.UTF-8`、Noto CJK フォント、**fcitx5 + Mozc**（最初から「日本語キーボード ＋ Mozc」。半角/全角 または Ctrl+Space で切替）
- Theta Hatch: Android 版は Waydroid に（`theta-android hatch`）、Web 版（Meishi・Mensetsu・Oekaki）は Chrome のアプリとして
- Tailscale: 常駐（トレイにアイコン、右上の状態表示に IP）。Hatch の NAS 接続に
- クリエイティブ: **ArtCraft** の PhotoCraft・VectorCraft・DesignCraft・LightCraft・FilmCraft・EffectCraft・PdfCraft を最初から（[artcraft-nix](https://github.com/ipeglin/artcraft-nix)：公式の AppImage を SHA-256 で固定してパッケージ化。非公式・x86_64 のみ）
- Office: WordCraft・DeckCraft・GridCraft などは、アプリ一覧の「ArtCraft」（ArtCraft Launcher）から入れる（AppImage でそのまま動く）
- AI: **Claude・ChatGPT・Gemini** をアプリとして（Chrome の PWA。アプリ一覧に並ぶ）、ターミナル用に **Claude Code（`claude`）・Gemini CLI（`gemini`）・Codex（`codex`）**
- ブラウザ: **Google Chrome**（ARM の UTM では Chromium）。今のテーマに合わせた Chrome のテーマを `theta-theme` が自動で作って入れる
- Android: **Waydroid**（APK はダブルクリックか `theta-android apk`）
- 作る: **GIMP・Inkscape・Krita・darktable・Blender・Kdenlive・Audacity**、DTM は **Ardour**＋シンセ（Surge XT・Vital・Dexed）＋LSP のエフェクト＋MuseScore。`pc` には **DaVinci Resolve** も（`theta.resolve = true` の機種だけ。速い GPU が要る）
- 道具: **Obsidian・OnlyOffice・1Password（アプリ＋`op`）・Syncthing・Speech Note（Flathub）**、メールとカレンダーの TUI（**aerc・neomutt・gcalcli**）。`pc` には手元の AI（**Ollama＋Alpaca**）
- Windows のアプリ: **Bottles**・Wine・winetricks。Office 2007 は `theta-office2007`（下の「Windows のアプリ」）
- ゲーム: **Steam + Proton**（GE 版も）
- 開発: Git / gh / Vim / VS Code / Python 3.12 / Node.js 24 (LTS)
- メディア: ffmpeg / ImageMagick / Tesseract（日本語・縦書き）/ yt-dlp / jq / HandBrake / mpv
- 自動更新: 毎日 4:00 ごろ GitHub の `main` を取り込んで反映

## ホスト

| 名前 | 用途 | CPU |
|---|---|---|
| `theta-vmware` | Windows + VMware Workstation Pro（**おすすめ**。3D あり） | x86_64 |
| `theta-hyperv` | Windows + Hyper-V（3D なし。予備に Sway） | x86_64 |
| `theta-vbox` | Windows + VirtualBox | x86_64 |
| `theta-utm` | Mac (Apple Silicon) + UTM | aarch64 |
| `theta-gpd` | GPD Pocket 2（7 インチ。画面の向き・1.5 倍・US 配列・省電力） | x86_64 |
| `theta-mba` | MacBook Air 13 インチ 2012（8 GB・JIS 配列。英数／かなキー・ファン制御・省電力） | x86_64 |
| `theta-pc` | 将来の実機 PC | x86_64 |
| `theta-live` | LiveUSB（USB から起動して試す。入れない） | x86_64 |

ホスト名 `theta`・ユーザー名 `kiwi` は `flake.nix` の `vars` で変えられます。

## ファイル構成

```
flake.nix                  入口。ホスト一覧と使う部品 (nixpkgs / home-manager / stylix)
modules/system/            OS 全体の設定
  base.nix                 ユーザー・ブート・ネットワーク・音・Nix の設定
  japanese.nix             日本語ロケール・フォント・Mozc
  desktop.nix              Hyprland とログイン画面 (tuigreet)
  theme.nix                テーマの土台 (theta-theme・GTK テーマ・アイコン・書体)
  dev.nix / media.nix      ソフト一覧
  auto-upgrade.nix         GitHub からの自動更新
modules/home/              ユーザー (kiwi) の設定 (Home Manager)
  hyprland.nix             キー操作・ウィンドウの動き（見た目はテーマが上書き）
  theme.nix                各アプリを「今のテーマ」の設定につなぐ
  apps.nix                 ターミナル・ランチャー・Firefox
  shell.nix                zsh + starship とコマンド類
hosts/<名前>/              マシンごとの差分と hardware-configuration.nix
themes/*.json              テーマ (DARK / LIGHT / GAZEE)
pkgs/theta-theme/          テーマ切替とアイコン生成の本体 (Python)
shell/                     Quickshell のシェル (QML)。テーマの作りごとにバー・時計を差し替える
assets/fonts/              Oswald・Share Tech Mono (SIL OFL、Theta Home Hatch と同じ書体)
```

---

## いちばん簡単：VMware に自動で作る（Windows）

VMware Workstation Pro を入れたら、PowerShell に 1 行貼るだけで、ISO のダウンロード・VM 作成（UEFI・3D・メモリ 8GB・CPU 4・ディスク 80GB）・起動まで進みます。

```powershell
irm https://raw.githubusercontent.com/kiwiman0706-beep/theta-os-by-nix/main/scripts/vmware.ps1 | iex
```

VM の画面に `nixos@nixos:~$` と出たら、画面をクリックして 2 行打ちます（VMware には外から文字を打ち込む手段が無いため、ここだけ手で）:

```sh
sudo loadkeys jp106
curl -L https://raw.githubusercontent.com/kiwiman0706-beep/theta-os-by-nix/main/scripts/install.sh | sudo sh
```

（前に作りかけた VM が残っているときは、作り直すか聞かれます。`y` で消して作り直します）

あとは自動です：空のディスクを探してパーティションを作り、この VM 用のハードウェア設定を作って `theta-vmware` をインストールし、設定一式を `~/theta-os-by-nix` に置いて電源を切ります。PowerShell が ISO を外して起動し直します。

- 中身のあるディスクには手を付けません（消すのは空のディスクだけ。消す前に 10 秒待ちます）
- VM の名前や大きさを変えるなら、先に `$ThetaName = "theta2"; $ThetaMemGB = 16` のように決めてから貼ります
- スクリプトの中身：[`scripts/vmware.ps1`](scripts/vmware.ps1)、[`scripts/install.sh`](scripts/install.sh)

## 2 つめのセッション：Niri（試しに）

ログイン画面の **SESSION ◀ ▶** で「Niri」を選ぶと、Hyprland の代わりに [Niri](https://github.com/YaLTeR/niri) で入れます。窓を横一列に並べて、画面の外へ流していく新しい形のデスクトップで、軽いのが特長です。バー・ドック・通知・テーマはそのままです。

| キー | Niri での動き |
|---|---|
| Super + ←→ | 隣の窓へ（並びが流れる）。Shift で窓ごと動かす |
| Super + ↑↓・1〜9 | デスクトップ（縦に積まれている）。Shift で窓を移す |
| Super + Tab（4 本指で上） | 概観（全部のデスクトップと窓を縮めて見る。Niri に付いているもの） |
| Super + R ／ F ／ C | 窓の幅を切り替える ／ 画面の幅いっぱい ／ 真ん中に寄せる |
| Super + , ／ . | 窓を隣の列に重ねる ／ 外す |
| Super + Shift + / | キーの一覧 |

ほかのキー（Super + Enter・Space・E・Q・T、OCR・録画など）は Hyprland と同じです。Hyprland だけのもの（ステージマネージャ、窓の上の帯と ×、夜の色）は Niri では使えません。設定は `modules/home/niri.nix`。

## LiveUSB で試す（いろいろな PC で）

USB メモリから起動して、**PC の中身には触らずに** Theta OS を試せます。電源を切ると、試した変更は消えます。

**1. ISO を作る**（Nix が入った Linux：Theta OS の VM など。30 分〜1 時間ほど、空き 30 GB ほど）

```sh
nix build github:kiwiman0706-beep/theta-os-by-nix#live-iso
ls result/iso/        # theta-os-live-….iso
```

**入れるだけなら軽い USB でも**：アプリ（ブラウザ・開発・Office・1Password・Wine など）を抜いた、インストール用の ISO も作れます。インストーラーはネットから取ってきて入れるので、**入れ終わった Theta OS は同じ**です（作るのも書くのも速い。ただし ISO は 4.2GB ほどあるので USB は 8GB 以上。4GB の USB なら下の「小さい USB で入れる（netinstall）」）

```sh
nix build github:kiwiman0706-beep/theta-os-by-nix#live-mini-iso
ls result/iso/        # theta-os-installer-….iso
```

**2. USB メモリに書き込む**（16 GB 以上。**中身は消えます**）
- Windows：[Rufus](https://rufus.ie/) で ISO を選び、聞かれたら「DD イメージ」で書き込む（または balenaEtcher）
- Mac：[balenaEtcher](https://etcher.balena.io/)
- Linux：`sudo dd if=result/iso/theta-os-live-*.iso of=/dev/sdX bs=4M status=progress oflag=sync`（`sdX` は `lsblk` で USB メモリを確かめて）
- Ventoy の USB メモリなら、ISO を置くだけで選べます

**3. 起動する**：USB メモリを挿して電源を入れ、すぐ起動するものを選ぶキー
- よくあるキー：F12・F11・F10・Esc・F2（メーカーで違う）、GPD Pocket 2 は Fn + F7、Mac（Intel）は **option（⌥）を押したまま**
- 起動しないときは、BIOS／UEFI の設定で **セキュアブートを切る**
- 起動するとそのままデスクトップに入ります（ユーザー `kiwi`・パスワード `theta`。ロックしたときに使う）。無線 LAN は上のバー右のネットワークから

**気に入ったら入れる**：起動すると「ようこそ」の画面が出ます。「この PC にインストール」を押すと、インストーラーが順に聞いてきます（閉じても START の「Theta OS をインストール」で開けます）。
1. ネットワーク（有線はつなぐだけ、無線 LAN はその場で選んでパスワード）
2. 機種（ふつうの PC・MacBook Air 2012・GPD Pocket 2・VM。見当をつけて選んである）
3. 入れる先のディスク（起動に使っている USB メモリは出ない）
4. パスワード → 確認（「消えてよい」に印を付けて「消してインストール」）→ 30 分〜1 時間 → 再起動

**選んだディスクの中身はすべて消えます**（Windows などと並べて入れることはできません）。画面を使わずに入れるときは、ターミナル（Super + Enter）で上の「GPD Pocket 2 に入れる」の手順 3 と同じコマンドを、`THETA_HOST` をその PC に合う名前（`theta-pc` など）にして実行します。

- 試すだけの環境なので、Steam・Android（Waydroid）・ArtCraft のクリエイティブ系・Flatpak のストアは入っていません（入れた後には入ります）
- NVIDIA の GPU は中のドライバー（nouveau）で映すので、動きが重いことがあります
- ISO は 1 つで、ふつうの PC・MacBook Air（Intel）・GPD Pocket 2 に共通です。GPD Pocket 2 のように内蔵の画面が縦向きの部品なら、起動したときに自動で横にして 1.5 倍にします（インストーラーの機種も GPD Pocket 2 が選ばれます）

## 小さい USB で入れる（netinstall）

4GB の USB メモリで足ります。NixOS 公式の最小 ISO に、Theta OS を入れる道具（`theta-netinstall`）を足したもので、**設定とアプリはインストールのときに GitHub とネットから取ってきます**。どの機種にも使えます。

1. ISO を手に入れる：GitHub の [Releases の「netinstall」](https://github.com/kiwiman0706-beep/theta-os-by-nix/releases/tag/netinstall) から `theta-netinstall-x86_64.iso`（と `.sha256`）。自分で作るなら `nix build .#netinstall-iso`
2. USB メモリに書き込む（Windows は Rufus の「DD イメージ」、Mac は balenaEtcher、Linux は `dd`）
3. その PC で USB から起動すると、文字の画面で順に聞いてきます（文字の画面は日本語を出せないので英語）
   1. **Wi-Fi**：近くの Wi-Fi が番号で並ぶので選び、パスワードを打つ（有線・スマホの USB テザリングなら何もしなくてよい）
   2. GitHub から設定を取ってくる
   3. **機種**：`hosts/list.tsv` の一覧から。この PC に合うものに `*` が付いている（Enter でそれ）
   4. **ディスク**：入れる先（**中身は全部消える**。起動に使っている USB は出ない）。Windows が入っていて空きがあれば「Windows と並べるか・全部消すか」を聞く（下の「Windows と並べて入れる」）
   5. **パスワード**（Enter だけなら theta）→ `ERASE`（並べるときは `KEEP`）と打つと始まる → 30 分〜1 時間 → USB を抜いて Enter で再起動

- **Wi-Fi の一覧を USB に入れておく**：netinstall の USB には、書き込める小さな区画 **THETA-DATA**（32MB）が付いています。USB に書いたあと、パソコンに挿し直すと THETA-DATA というドライブが見えるので、そこに `theta-wifi.txt` を作ると、見つかった Wi-Fi に自動でつなぎます（中の `theta-wifi.example.txt` をコピーして名前を変えると楽）。1 行に 1 つ、`SSID` と `パスワード` をタブかカンマで区切る（`#` で始まる行は無視）。ほかの FAT・exFAT のドライブに置いても読みます
  ```
  MyHome-5G	パスワード
  Cafe Wifi,cafepass
  ```
  - パスワードが書いてあるので、入れ終わったら消すと安心です。Windows で THETA-DATA が見えないときは、もう 1 つのドライブ（ISO の方）だけが出ていることがあります。そのときは別の USB メモリに置いても同じです
- 途中でやめたら `sudo theta-netinstall` でもう一度。うまくいかなかったときのログは `/tmp/theta-install.log`
- 機種を足したら `hosts/list.tsv` にも 1 行足す（netinstall はこの一覧を GitHub から読む）

## 1 本の USB にまとめる（Ventoy：インストーラー＋アプリ＋自分のファイル）

大きめの USB メモリ（64GB・128GB など）を、**インストーラーにもふつうのファイル置き場にも**使えます。[Ventoy](https://www.ventoy.net/) を入れた USB は、ISO を**ファイルとして置くだけ**で起動の選択肢に並び、残りの場所は exFAT のドライブ（名前 Ventoy）として Windows・Mac・Linux から読み書きできます。

```
Ventoy（exFAT のドライブ）
├── theta-netinstall-x86_64.iso   … Theta OS のインストーラー（Releases から）
├── Win11_….iso など               … ほかの ISO も置ける
├── theta-wifi.txt                 … Wi-Fi の一覧（任意。書き方は上の netinstall と同じ）
├── theta-extras/                  … 追加パック（Office など。入れるときに選ぶ）
│   ├── office2007.tar.zst
│   └── office2007.txt            … 1 行目＝名前、2 行目＝説明（英語で）
└── 自分のファイル（何でも）
```

1. **USB に Ventoy を入れる**（**USB の中身は消える**ので先に退避）。Theta OS なら `NIXPKGS_ALLOW_UNFREE=1 NIXPKGS_ALLOW_INSECURE=1 nix shell --impure nixpkgs#ventoy -c sudo ventoy -i -g /dev/sdX`（Ventoy は自由でない部品と古い版の部品を含むので、2 つとも許す。`-g` は GPT。消してよいか 2 回聞かれるので `y`。`!` からではパスワード・y を打てないことがあるので、自分のターミナルで）。Windows なら Ventoy2Disk.exe。入れたあと挿し直すと Ventoy のドライブが見える
2. `theta-netinstall-x86_64.iso` をそこへコピー（DD で書く必要はない）
3. **追加パックを作る**（入れ終わった Theta OS で、USB を挿して）
   - Office 2007：`theta-office2007 export`（Wine の中身・メニュー・アイコンを固めて、USB の `theta-extras/` に置く。数分）
   - ほかのソフト：`theta-extra export ID "Name" "Description" <ホームからのパス>...`（例：`theta-extra export mygame "My Game" "Wine game" .wine-mygame .local/share/applications/wine`）。置き場は `-o <フォルダ>` でも選べる
   - 一覧は `theta-extra list`、手で入れるなら `theta-extra install <ファイル>.tar.zst`
4. USB から起動 → Ventoy の画面で `theta-netinstall-x86_64.iso` を選ぶ → いつもの netinstall。**パスワードのあとに USB の追加パックが印付き（`[x]`）で並ぶ**ので、番号で印を付け外しして Enter（`a`＝全部、`n`＝なし）。入れ終わると kiwi のホームに展開される

- 追加パックの中身（Office の本体・プロダクトキーの入った Wine の中身など）は **GitHub に置かない**。USB と手元だけ
- 起動に使っている Ventoy の USB は、インストール先の一覧に出ません
- **LiveUSB の ISO（`theta-os-live-….iso`）も置ける**：Ventoy の画面で選ぶと、試せるデスクトップが起動して、「Theta OS をインストール」からその PC に入れられる。入れる画面の「確認」に USB の追加パックが印付きで並び（押して付け外し）、`theta-wifi.txt` の Wi-Fi が見えれば自分でつなぐ。Ventoy の USB は入れる先に出ない
- **Windows 11 も置ける（Rufus の軽量化と同じ）**：USB に `windows/` を作って Win11 の ISO を置き、`docs/ventoy/` の `ventoy.json`・`win11-light.xml` を USB の `ventoy/` へ。Ventoy が TPM・CPU（GPD Pocket 2 の第 7 世代など）の確認を飛ばし、ISO を選ぶと「win11-light.xml を使うか」を聞く。使うと Microsoft アカウントなし（ローカルアカウント）・プライバシーの質問なし・BitLocker を自動で入れない。ディスクの区切りは自分で選ぶ（Theta OS と並べるなら下の「Windows と並べて入れる」）。Win11 の ISO は Microsoft のサイトからブラウザで（自動で落とすのは Microsoft に止められる）
- **USB を最新にする**：USB を挿して、START の「Theta OS の USB を最新にする」（`theta-usb-update`）。設定を取り込んで LiveUSB の ISO を作り直し（30 分〜1 時間）、netinstall の ISO も Releases から新しくし、聞いてから Office の追加パックを作り直す。どれも中身を照合してから入れ替えるので、途中で止まっても古いものが残る
- 中で使うもの：`pkgs/theta-extra/`（作る・入れる）、`netinstall/theta-netinstall.sh` の `mount_media`・`choose_extras`、LiveUSB は `pkgs/theta-installer/media.sh`・`shell/installer.qml`、最新にするのは `pkgs/theta-usb-update/`

## Windows と並べて入れる（デュアルブート）

Windows 11（10）を残したまま、空いた所に Theta OS を入れます。電源を入れると **Theta OS と Windows を選ぶ画面**が出ます（Windows は自動で並びます）。netinstall の USB で入れます。

**Windows でやっておくこと**
1. **BitLocker（デバイスの暗号化）の回復キーを控える**：設定 → プライバシーとセキュリティ → デバイスの暗号化（または「BitLocker の管理」）。https://aka.ms/myrecoverykey でも見られます。起動のしくみが変わると、次に Windows を起動したとき 1 回だけ聞かれることがあります。心配なら暗号化を切っておく
2. **場所を空ける**：スタートを右クリック →「ディスクの管理」→ C: を右クリック →「ボリュームの縮小」で **60GB 以上**（最低 30GB）。空いた所は「未割り当て」のままにする
3. **高速スタートアップを切る**：コントロール パネル → 電源オプション →「電源ボタンの動作を選択する」→「高速スタートアップを有効にする」を外す（Windows の区画が半分眠ったままになるのを防ぐ）
4. BIOS（UEFI）の設定で **セキュアブートを切る**（Windows 11 は切っても起動します）

**入れる**：netinstall の USB で起動 → ディスクで Windows の入ったディスクを選ぶ → `1) Install next to Windows` → `KEEP` と打つ

- 作る区画：空きの頭に **theta-boot**（1GB。Theta OS の起動のファイル）、残り全部に **theta-root**。Windows の区画と、Windows の起動用の区画（ESP）はそのまま使う（中に起動メニューを足すだけ）
- 時計は Windows に合わせます（行き来しても 9 時間ずれない）
- **入れたらすぐ、その PC の `hosts/<機種>/hardware-configuration.nix` を GitHub に反映**（`cp /etc/nixos/hardware-configuration.nix ~/theta-os-by-nix/hosts/<機種>/` → commit → push）。毎晩の自動の取り込みは GitHub の設定で作り直すので、前の（並べる前の）ままだと起動の区画がずれます
- 設定のしくみ：`modules/system/base.nix` が、hardware-configuration に `/efi` があれば「Windows と並べた PC」として扱う

## GPD Pocket 2 に入れる

**中の Windows は消えます。** 必要なファイルは先に別の場所へ。

1. Windows などで、[NixOS の ISO](https://nixos.org/download/#nixos-iso)（**Graphical ISO**。無線 LAN の設定が楽）を USB メモリに書き込む（Rufus なら「DD イメージ」で）
   - 4GB の USB しかないときは、上の「小さい USB で入れる（netinstall）」のほうが楽です（Wi-Fi・機種・ディスクを聞いてくれる）
2. Pocket 2 に USB メモリを挿し、電源を入れてすぐ **Fn + F7**（起動するものを選ぶ画面）→ USB メモリを選ぶ
3. 起動したら、右上から **Wi-Fi につなぐ**。ターミナル（Console）を開いて：

```sh
curl -L https://raw.githubusercontent.com/kiwiman0706-beep/theta-os-by-nix/main/scripts/install.sh | sudo THETA_HOST=theta-gpd THETA_FORCE=1 sh
```

4. 終わると電源が切れます。USB メモリを抜いて電源を入れる

- インストール先は内蔵の eMMC を自動で選びます（起動に使っている USB メモリは除く）。`THETA_FORCE=1` は「中身のあるディスクでも消してよい」の意味です。消す前に 10 秒待つので、その間に Ctrl + C でやめられます
- **画面が上下逆さまに映ったら**：`hosts/gpd/default.nix` の `transform = 3;` を `1` にして `rebuild`（GPD Pocket 2 の実機では 3 で合った）
- 文字が大きすぎ・小さすぎなら、同じファイルの `scale`（1.25〜2）
- 電池の持ちを優先するときは `powerprofilesctl set power-saver`
- タッチパッドが無いので、タッチパネルを指で払って動かせます（1 本指で画面の端から：右端・左端から → 隣の列、下端から上へ → 一覧、上端から下へ → 上のデスクトップ。Niri：3 本指で左右 → 隣の列、上下 → デスクトップ、4 本指で上 → 一覧。Hyprland：3 本指で左右 → 隣のデスクトップ）。`hosts/gpd/default.nix` の `theta.touchGestures`
- 無線 LAN は、ログイン後に下のバー右のネットワークのアイコンから

## MacBook Air (2012) に入れる

**中の macOS は消えます。** 必要なファイルは先に別の場所へ。

1. Windows などで、[NixOS の ISO](https://nixos.org/download/#nixos-iso)（**Graphical ISO**・x86_64）を USB メモリに書き込む（Rufus なら「DD イメージ」で）
2. MacBook Air に USB メモリを挿し、**option（⌥）キーを押しながら**電源を入れる → 起動ディスクを選ぶ画面で「**EFI Boot**」を選ぶ
3. 起動したら、右上から **Wi-Fi につなぐ**。ターミナル（Console）を開いて：

```sh
curl -L https://raw.githubusercontent.com/kiwiman0706-beep/theta-os-by-nix/main/scripts/install.sh | sudo THETA_HOST=theta-mba THETA_FORCE=1 sh
```

4. 終わると電源が切れます。USB メモリを抜いて電源を入れる

- インストール先は内蔵の SSD を自動で選びます（USB メモリは除く）。消す前に 10 秒待つので、その間に Ctrl + C でやめられます
- **英数** で日本語入力を切り、**かな** で入れます（Mac と同じ）。Ctrl + Space でも切り替え
- **command（⌘）キーが Super**（Super + Space で検索など）。F1〜F12 は fn を押しながら
- 画面は 1440×900 なので、上のバーは詰めた幅になります
- ISO で Wi-Fi が出てこないときは、USB の有線 LAN か iPhone のテザリング（USB）でつなぐ
- 電池の持ちを優先するときは `powerprofilesctl set power-saver`

## インストール手順（仮想マシン・手作業）

### 1. ISO を用意
<https://nixos.org/download/> の **Minimal ISO** を落とします。
- VirtualBox (Windows) → **x86_64** 版
- UTM (Apple Silicon Mac) → **aarch64 (ARM)** 版

### 2. 仮想マシンを作る

> **どれを使う？** Hyprland は GPU 前提なので、VM の 3D 対応で快適さが決まります。
> VMware Workstation Pro（個人利用は無料）が一番よく、VirtualBox は動くこともあるが不安定、Hyper-V は 3D を渡せないのでソフトウェア描画（重い）です。
> Windows で Hyper-V や WSL2 を有効にしていても、VMware・VirtualBox は動きます（Windows のハイパーバイザーの上で動くので、少し遅くなります）。

**VMware Workstation Pro（おすすめ）**
- 新規作成 →「後で OS をインストール」→ Linux / 「その他の Linux 6.x カーネル 64 ビット」
- メモリ 8GB 以上、CPU 4 コア以上、ディスク 60GB 以上
- 作成後の設定：オプション → 詳細 → ファームウェアを **UEFI**（セキュアブートはオフ）／ディスプレイ → **3D グラフィックスのアクセラレーション** を有効、グラフィックメモリ最大
- CD/DVD に NixOS の ISO を指定。インストール手順の `hosts/vbox` を `hosts/vmware`、`.#theta-vbox` を `.#theta-vmware` に読み替え

**Hyper-V**（Windows Pro 以上。3D は使えません）

管理者の PowerShell で（ISO のパスは置き換え）:

```powershell
New-VM -Name theta -Generation 2 -MemoryStartupBytes 8GB -NewVHDPath "$env:PUBLIC\Documents\Hyper-V\theta.vhdx" -NewVHDSizeBytes 60GB -SwitchName "Default Switch"
Set-VMProcessor theta -Count 4
Set-VMMemory theta -DynamicMemoryEnabled $false
Set-VMFirmware theta -EnableSecureBoot Off
Add-VMDvdDrive theta -Path "C:\Users\<あなた>\Downloads\nixos-minimal-x86_64-linux.iso"
Set-VMFirmware theta -FirstBootDevice (Get-VMDvdDrive theta)
Set-VMVideo theta -HorizontalResolution 1920 -VerticalResolution 1080 -ResolutionType Single
Start-VM theta; vmconnect localhost theta
```

- **セキュアブートはオフ**（NixOS の ISO は Microsoft の署名が無いため）。動的メモリもオフにしておく
- インストール手順の `hosts/vbox` を `hosts/hyperv`、`.#theta-vbox` を `.#theta-hyperv` に読み替え
- ログイン画面でセッションを選べます。**Hyprland** が重い・真っ黒のときは **sway**（予備。ソフトウェア描画で確実に動く）を選んでください。バー・地図・テーマ切替（`Super + T`）は Sway でも動きます（窓の枠などの Hyprland の見た目は Hyprland だけ）

**VirtualBox**
- メモリ 4GB 以上（8GB 推奨）、CPU 2 コア以上、ディスク 40GB 以上
- システム → **EFI を有効化**
- ディスプレイ → グラフィックコントローラー **VMSVGA**、**3D アクセラレーション 有効**、ビデオメモリ最大

**UTM**
- 「Virtualize」→ Linux、メモリ 4GB 以上、ディスク 40GB 以上
- 作成後の設定で Display → **virtio-gpu-gl-pci (GPU Supported)**

### 3. ISO から起動してパーティションを作る

起動したら `sudo -i` で root になり、ディスク名を確認します（VirtualBox・VMware・Hyper-V は `/dev/sda`、UTM は `/dev/vda` が多い）。

```sh
lsblk
DISK=/dev/sda   # UTM なら /dev/vda

parted $DISK -- mklabel gpt
parted $DISK -- mkpart ESP fat32 1MB 512MB
parted $DISK -- set 1 esp on
parted $DISK -- mkpart root ext4 512MB 100%

# NVMe ディスク (/dev/nvme0n1) の場合だけ ${DISK}p1 / ${DISK}p2 に読み替え
mkfs.fat -F 32 -n boot ${DISK}1
mkfs.ext4 -L nixos ${DISK}2

mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount -o umask=077 /dev/disk/by-label/boot /mnt/boot
```

### 4. このリポジトリからインストール

```sh
nixos-generate-config --root /mnt          # /mnt/etc/nixos/hardware-configuration.nix ができる
nix-shell -p git
git clone https://github.com/kiwiman0706-beep/theta-os-by-nix /tmp/theta
cp /mnt/etc/nixos/hardware-configuration.nix /tmp/theta/hosts/vbox/   # UTM なら hosts/utm/
cd /tmp/theta && git add -A
nixos-install --flake .#theta-vbox      # UTM なら .#theta-utm
reboot
```

> リポジトリが非公開の場合は、`git clone https://<GitHubのトークン>@github.com/...` のようにトークン付きで clone してください。

### 5. 初回ログイン後

1. ログイン画面でユーザー `kiwi`、パスワード `theta`、セッションに **Hyprland** を選ぶ
2. `Super + Enter` でターミナルを開き、すぐに **`passwd` でパスワードを変更**
3. 実機用の hardware-configuration.nix を GitHub に反映：

```sh
gh auth login
git clone https://github.com/kiwiman0706-beep/theta-os-by-nix ~/theta-os-by-nix
cd ~/theta-os-by-nix
cp /etc/nixos/hardware-configuration.nix hosts/vbox/    # UTM なら hosts/utm/
nix flake lock          # バージョンを固定する flake.lock を作る
git add -A && git commit -m "vbox: 実機の hardware-configuration を反映" && git push
```

## 普段の使い方

- **GitHub で設定を書き換える** → 翌朝 4:00 ごろ自動で反映
- **今すぐ反映**: `sudo nixos-rebuild switch --flake github:kiwiman0706-beep/theta-os-by-nix#theta-vbox --refresh`
- **手元のクローンで試す**: `~/theta-os-by-nix` を編集して `rebuild`（zsh のエイリアス。中身は `nh os switch`：進み具合と、何の版が変わったかの一覧が出る）
- **透け具合**: システムメニュー（または検索）の TRANSPARENCY か、テーマの選択（Super + T）の「透け具合」で 60〜100 %。端末・GTK のアプリ・ランチャー・通知・バーがまとめて変わり、後ろは軽くぼける（実機。VM ではぼかしなし）。テーマごとに覚える。コマンドは `theta-theme opacity 80`
- **動く壁紙と音のグラフ**（SECURED）: ベルベットの上を青と金の淡い光が流れ、金の粒が漂う。音楽・動画の再生中はドックの上に金の棒（cava）。電池のとき・全画面のアプリがあるとき・VM では止まる。入・切はシステムメニューの LIVE WALLPAPER か `theta-theme live`
- **夜の色**: 19 時から 6 時まで画面を暖かい色に（hyprsunset）
- **メモリが足りないとき**: 固まる前に一番重いアプリだけが止まる（systemd-oomd）
- **元に戻す**: 起動メニューで前の世代を選ぶ、または `sudo nixos-rebuild switch --rollback`
- **ソフトを更新**: `nix flake update` → commit → push

> 自動更新は GitHub の**既定ブランチ（main）**を読みます。非公開リポジトリの場合は、root の `~/.config/nix/nix.conf` に `access-tokens = github.com=<トークン>` を書く必要があります（トークンはこのリポジトリにコミットしないこと）。

## テーマ

![SECURED](docs/secured.png)

![DARK・LIGHT・GAZEE](docs/shell.png)

Theta Home Hatch のテーマを移植しています。**ビルドも再起動も要らず**、その場で全体が切り替わります。

| テーマ | 見た目 | アイコン (Gemini) |
|---|---|---|
| **DARK** | 計器盤（HUD）。黒地にオレンジ 1 色、細い線、四角い角。上に細いバー（すべる下線のワークスペース、秒の線、CPU・MEM・VOL の計器）、デスクトップに大きな時刻と 60 の目盛り | 計器盤のステンシル（3 色の型をテーマの色で塗る） |
| **LIGHT** | 明るい計器盤。紙のような地に墨色、濃いオレンジ | DARK と同じ型を使い回す（API を呼ばない） |
| **SECURED** | 紺のベルベットに金の縁取り。SF だけどお堅い、機関の端末。上下のバーで画面を挟む（下の「SECURED のバー」）。中央の金の紋章はシェルが描き、帯には本物の情報（ホスト・利用者・IP・カーネル・テーマ）が回り、内側は時計・秒の目盛り・CPU／メモリ／ディスクの円弧メーター。紋章を押すとシステムモニター（btop）。壁紙はただのベルベット（同梱の画像）、窓は金のグラデーションの枠と青い光の影 | 紺地に金の浮き彫り |
| **GAZEE** | 90 年代のデスクトップ。青い机に灰色の立体的な窓、黄色い札、硬い影、はずむ動き。下に立体ボタンのタスクバー（今の窓は Gemini のアイコン付き）、右上に「Clock」の窓（針の時計） | フルカラーの立体アイコン |

### 切り替える

- **`Super + T`** でテーマを選ぶ画面（見本の絵つき）。バー左端の **θ** を右クリック（DARK ではバー右端のテーマ名を押す）でも開きます。θ の左クリックはシステムメニュー
- コマンドなら `theta-theme apply gazee`、一覧は `theta-theme list`
- 切り替わるもの: ウィンドウの枠・角・影・アニメーション、バーとデスクトップの部品（作りごと差し替え）、ランチャー、ターミナル、通知、画面ロック、壁紙（切り替えアニメーション付き）、GTK アプリの色、アイコン
- GTK アプリ（ファイルなど）は、開き直すと新しい色になります

### アイコンを Gemini で描き直す

1. [Google AI Studio](https://aistudio.google.com/apikey) で API キーを作る
2. `Super + T` →「✦ Gemini の API キーを入れる」に貼る（`~/.config/theta/gemini.key` に、自分だけ読めるように保存。リポジトリには入りません）
3. `Super + T` →「✦ アイコンを Gemini で描き直す」。今のテーマの画風で、入っているアプリのアイコンを描き直します（進み具合は通知に出ます）

![Gemini のアイコン](docs/icons-gemini.png)

- 頼み方は Theta Home Hatch（`IconStyle.kt`）と同じです。モデルは `gemini-3.1-flash-image`（使えなければ `gemini-2.5-flash-image`）
- 描いた絵は `~/.cache/theta/icons/` に取っておき、1 アプリ 1 回しか呼びません。新しいアプリを入れたら、もう一度実行すると足りない分だけ描きます
- 描き直し: `theta-theme icons --force`、一部だけ: `theta-theme icons --only google-chrome kitty`
- まだ描いていないアプリは Papirus のアイコンになります

### SECURED のバー

飾りだけの文字は置かず、どの部分も押せば役に立つものにしています。

- **上・左の θ**：システムメニュー（ロック・ログアウト・再起動・電源・テーマ・システムモニターなど）。右クリックでテーマ一覧
- **上・中央の出っ張り**：検索。押すか **`Super + Space`** で、打つそばから下へ結果が伸びます。アプリ・開いているウインドウ・システムの操作・ファイル（ホームの中を名前で）・計算（`12*3+4` や `=2^10`。Enter で答えをコピー）・最後に Web 検索。↑↓ で選び、Enter で開く、Esc で閉じる
- **上・右**：CPU・メモリ・ネットワーク・VPN（Tailscale）・音量（押すと消音、ホイールで増減）・常駐アプリ（入力方式・ネットワーク・Tailscale など）・日付と時刻。押すと詳細（ディスク・IP・接続先・カーネル・稼働時間と、プロセス・ネットワーク・サウンドの設定へのボタン）
- **下・左**：ワークスペース（窓のあるところに印。ホイールで切り替え）
- **下・中央**：ドック。ピン留めしたアプリと、開いているアプリ（下に印）。押すとその窓へ（複数なら順に）、開いていなければ起動。中クリックでもう 1 つ起動、右クリックでピン留めの付け外し（`~/.config/theta/dock.json`）
- **地**：ターミナル（Kitty・foot）・メニュー（Rofi）・通知・バーから開く板は、黒の半透明（テーマの `glass`。色と不透明度を変えられる）
- **下・左の START**：アプリの一覧（ジャンル別）。長押しで **声で起動**（下の「声でアプリを開く」）
- **下・右**：通知のベル（数字はまだ見ていない通知。押すと一覧、右クリックで通知を止める／戻す）
- **窓の上の細い帯と ×**（Hyprland の追加部品 hyprbars。色はテーマに合わせる）：× で閉じる、□ か帯のダブルクリックで最大化。画面が少し狭くなるので、要らなければシステムメニューの **WINDOW TITLE BARS**（ほかのテーマはテーマのメニュー）か `theta-theme windowbar off` で消せます（`on` で戻す。設定は覚えている）
- **キーの一覧**：`Super + /` か、下のバー右の 󰌌 を押すと、ショートカットの一覧が出ます（Esc・どこかを押すと閉じる）
- **左右の端のタブ**（Linux 版 DeskHatch）：**マウスを乗せる**とその側から引き出しが出て、離れると閉じます。**押すとピン留め**（離れても開いたまま。引き出し右上の 󰐃 でも）、もう一度押す・× ・Esc で閉じる。最初の並びは、左が **DESKTOP**・**COMPUTER**・FILES（ホーム）・DOWNLOADS・CLIPBOARD（コピーの履歴）、右が TODAY（今日からの予定と未読メール）・CALENDAR（月の表）・TIMER（時計・タイマー・ストップウォッチ）・WEB（よく使うサイトをアプリの窓で）・**BOOKMARKS**。並びと中身は帯の右クリック（足す・動かす・名前・幅・消す・DeskHatch から読み込む）か `~/.config/theta/tabs.json` で変えられます（書き方は `shell/Tabs.qml` の先頭）。足せるもの：DESKTOP・COMPUTER・BOOKMARKS・フォルダ・**ジャンルのアプリ**・**人**・**通知**（条件つき）・予定・メール・タイマー・クリップボード・Web
  - **CALENDAR・TODAY**：予定は前 2 か月〜先 13 か月をまとめて読んで取っておくので、月を変えてもすぐ出ます。Google との同期は裏で 15 分ごと（󰃭 の板の SYNC NOW ですぐにも）。**󰃭 で出す暦を選べます**（`~/.config/theta/calendars.json`）
  - **PEOPLE**：Google 連絡先。出ないときは、引き出しの案内どおりにアカウントの「連絡先」をオンにして SYNC NOW
  - **DESKTOP**：デスクトップにはアイコンを置かない代わりに、`~/Desktop` の中身をここに並べます。**何もないデスクトップにファイルをドロップ**すると `~/Desktop` に入り（Shift で移動・ふだんはコピー）、DESKTOP の引き出しが少しの間だけ出ます。Web のリンクを落とすと、そのページへのショートカット（`.url`）になります。どのフォルダの引き出しにもドロップできます
  - **COMPUTER**：Windows の「PC」のような一覧。PLACES（ホーム・ゴミ箱・ネットワーク・Nautilus のブックマーク）・DRIVES（内蔵ディスクと USB メモリ・SD。空きの棒つき。押すと開く、まだならマウント。󰕔 で安全に取り外す）・DEVICES（スマホ・カメラ）・NETWORK（NAS などの共有。Nautilus で `smb://<NAS の名前>/` につないで Ctrl+D でブックマークすると、いつもここに出ます）
  - **BOOKMARKS**：Chrome のブックマーク。フォルダは押して中へ・← で戻る。上の欄で全部から探せます（Enter で 1 つ目を開く）
  - タブが多くて縦に入りきらない画面（GPD など）では、タブは名前を隠してアイコンだけになります

#### 予定とメール（Google アカウント）

TODAY・CALENDAR の **CONNECT ACCOUNT** を押す（またはターミナルで `theta-accounts`）と、アカウントの窓が開きます。Google を選んでブラウザでログインすると、予定とメールが出るようになります（GNOME オンラインアカウントの仕組み。GNOME の画面は入れません）。

- 予定は今日から 3 日分（TODAY）と月の表（CALENDAR。日を押すとその日の予定、二度押しで Google カレンダーを開く）
- メールは受信トレイの未読だけ。押すとそのメールを Gmail で開きます。読むだけで、既読にはしません
- パスワードやトークンは鍵束（gnome-keyring）が預かり、ログインのパスワードで開きます。リポジトリにもファイルにも書きません

#### START とジャンル

- START は左にジャンル（仕事・連絡・写真・カメラ・音楽・動画・ニュース・読む・地図・移動・お金・買い物・ツール・Hatch・ゲーム・設定・端末・開発・AI・Office・文書）、右にアプリ
- **「仕分ける」**：まだジャンルの無いアプリを 1 つずつ見せ、おすすめのジャンルを光らせます。押すだけで決まる（あとで・ひとつ戻る・おわる）
- アプリの右クリック：ジャンルを変える・ピン留め・アイコンを描き直す
- 仕分けは `~/.config/theta/genres.json`。端のタブに「ジャンルのアプリ」として出すこともできます

#### 声でアプリを開く

- **`Super + M`** か START の長押しで聞き取り（最長 7 秒、黙ると止まる）。「クローム開いて」「地図を起動」のように言うと、そのアプリが開きます。はっきり 1 つに決まらないときは START に候補を並べます
- 聞き取りは **Vosk**（パソコンの中だけで動く。声は外に送りません）。**初めて使うときに日本語のモデル（約 48 MB）を落とします**（`~/.local/share/theta/vosk/`）
- アプリの読み（「くろーむ」など）は Gemini で一度だけ作ります（アプリ名だけを送る）。作り直し: `theta-voice readings --force`

#### 人（Google 連絡先）

- 端のタブ「PEOPLE」：Google 連絡先（アカウントをつないだもの）。上にお気に入りの顔、押すと **メールを書く（Gmail）・Meet・電話番号やアドレスのコピー・Google 連絡先で開く**
- **「貼り付けて登録」**：名刺の写真や署名の文をコピーしてから押すと、Gemini が名前・メール・電話・会社・役職を読み取ります。確かめて「Google 連絡先に保存」
- お気に入り（☆）は Google の「スター」か、`~/.config/theta/people.json`

#### 通知

- SECURED では通知をシェル自身が受け取ります（右下に出て、ベルの一覧に残る。再起動しても残る：`~/.local/state/theta/notes.json`）
- 端のタブ「通知」は条件で絞った一覧（例：Slack だけ、bot を除く。`{"apps":["Slack"],"exclude":["bot"]}`）

### 起動からデスクトップまで（SECURED）

電源を入れてからデスクトップまで、同じ背景・同じ上下のバーの形・同じ金の紋章が続きます。

1. **起動中**（Plymouth）：中身の空の上下のバーと、金の紋章。内盤に `THETA OS`・`Loading...`・今起動しているもの（`> NetworkManager` など）。内盤のふちの円が進み具合で満ちていく。金の外輪には光がきらめきながら一周する（ログイン画面・デスクトップの演出でも）。終了・再起動では `Shutting down`・`Restarting`
2. **ログイン**：紋章はそのまま、内盤に USER と PASSWORD の欄（Enter でログイン）。下のバーの右にセッション・RESTART・POWER OFF。通ると ACCESS GRANTED のあと、紋章が少し大きくなりながら消える
3. **デスクトップ**：画面の切り替わりで一瞬暗くなったあと、紋章のない背景と空のバーから、本物のバーと世界地図へ薄れて変わる（ログインごとに 1 回。テーマの切り替えでは出ない）

- **Esc**（起動中）で文字の起動ログへ（紺の地に金の文字、`[ OK ]` は緑、失敗は赤）。もう一度 Esc で紋章へ
- ディスクを暗号化しているときは、合言葉の入力も内盤に出ます
- 文字の画面（Ctrl+Alt+F2 などの TTY）も同じ 16 色
- 中身：`pkgs/theta-plymouth`（絵は `render.py` が描き、ログイン画面とデスクトップも同じ絵を `/etc/plymouth/themes/theta` から読む）、`shell/BootScene.qml`（ログイン画面とデスクトップの演出が共有する場面）、設定は `modules/system/boot-splash.nix`
- 起動の画面は SECURED の見た目のまま（ほかのテーマでもこれ）。ログイン画面とデスクトップの演出は SECURED のときだけ
- 電源直後のメーカーのロゴと、起動メニュー（古い版を選ぶ画面）は変わりません
- 端末にも紋章：`fastfetch` のロゴ（kitty・Ghostty は絵、ほかの端末は文字の絵、TTY は 16 色の版）と、SSH でログインしたときのあいさつ。文字の絵は `pkgs/theta-seal-ans` が chafa で紋章の画像から作る

### 世界地図（SECURED の中央）

![世界地図](docs/world.png)

- 画面全体に広がる太平洋中心の地図（枠なし。上下の端はぼかして背景のベルベットに溶け込む。陸地は薄い青、海岸線は控えめな金）に、**昼と夜**（太陽の位置から計算。薄明も段階的に暗く）、**太陽の真下の地点**、**日付変更線**（実際の折れ曲がりの近似）と両側の日付、**0 時の線**、都市の印と現地時刻
- 都市の時刻は OS のタイムゾーンで計算するので、夏時間も正しい
- 文字や線は控えめにして、背景として邪魔にならないようにしてある
- 左上に UTC と、自分の場所の日の出・日の入り
- 自分の場所は `~/.config/theta/location.json` に書きます（リポジトリには入れません。無ければ東京）:

```json
{ "name": "東京", "lat": 35.68, "lon": 139.77, "tz": "Asia/Tokyo" }
```

- 陸地の形は Natural Earth（パブリックドメイン）の 1:50m を軽くしたもの（`assets/maps/`）

### テーマが効くアプリ

テーマを切り替えると、次のものが一緒に変わります。

| | 変わるもの | 反映 |
|---|---|---|
| デスクトップ | 窓の枠・バー・計器・地図・壁紙・ランチャー・通知・ロック画面・アイコン | すぐ |
| ターミナル | Kitty（予備の foot も）の 16 色、プロンプト（starship）、fzf、bat、btop、vim | Kitty とプロンプト・fzf はすぐ、btop・vim は開き直す |
| VS Code | 画面の色・文字の色（`settings.json` の色の部分だけ書き換え。ほかの設定は残る） | すぐ |
| 日本語入力 | fcitx5 の候補ウィンドウ | すぐ |
| GTK・libadwaita のアプリ | ファイル・HandBrake・設定画面など（色とアクセントカラー） | 開き直す |
| Qt のアプリ | GTK の色に合わせる | 開き直す |
| Chrome | 下の「Chrome のテーマ」 | 開き直す |
| 動画・画像 | mpv の画面表示、imv の背景と文字 | 開き直す |
| ファイラー (Yazi) | 全体の配色 | 開き直す |
| ログイン画面 | Quickshell で今のテーマのまま（壁紙・色・作り）。起動できないときだけ文字のログイン画面に戻る | 次のログイン |

変わらないもの：Steam（見た目を変えるには非公式の改造が必要）、ArtCraft の各アプリ（独自の描画）、Android の中（Waydroid）。

![vim と btop（SECURED）](docs/terminal.png)

![ログイン画面（SECURED・DARK・GAZEE）](docs/login.png)

> VS Code の `settings.json` にコメントを書いていた場合、色を書き込むときにコメントは消えます（設定そのものは残ります）。

### Chrome のテーマ

![Chrome（SECURED と DARK）](docs/chrome.png)

- テーマを切り替えると、`theta-theme` が同じ色・同じ壁紙の Chrome のテーマ（署名付きの拡張機能）を作り直します。**Chrome を開き直すと**新しいテーマになります
- 仕組み：`/usr/share/google-chrome/extensions` を `~/.local/state/theta/chrome-ext` に向けてあり、Chrome は起動時にそこを見て「外部の拡張機能」として入れます。署名の鍵は `~/.config/theta/chrome-theme.pem`（拡張機能の ID が変わらないように取っておく）
- 戻したいときは Chrome の 設定 → デザイン →「デフォルトに戻す」

### AI アプリ（Claude・ChatGPT・Gemini）

- 3 つとも Linux 向けの公式デスクトップアプリが無いので、Chrome の「アプリとしてインストール」で入れています。初めて Chrome を開いたあと、アプリ一覧に Claude・ChatGPT・Gemini が並びます（独立した窓で開き、アイコンはサイトの公式のもの）
- 自動で入れるために Chrome のポリシーを使っているので、Chrome の設定に「組織によって管理されています」と表示されます（入れているのはこの 3 つのアプリだけ）
- ターミナルでは `claude`・`gemini`・`codex`。初回にそれぞれのアカウントでログインします

### Android アプリ（Waydroid）

Google Play 付きの Android と、ARM 用のアプリを動かす **libhoudini** が最初から用意されます（入れたあと、最初にネットにつながったときに裏で 1.3GB ほど落とす。1 回だけ）。

```sh
theta-android setup          # 初めだけ：Android を起動できるようにする（本体がまだなら落とす。VM ならソフトウェア描画に）
theta-android register       # 初めだけ：Google Play を使えるように、この Android を Google に登録する
theta-android store          # Google Play ストアを開く（START にも Android のアプリとして並ぶ）
theta-android apk アプリ.apk  # APK を入れる（ファイルマネージャーで APK をダブルクリックでも）
theta-android show           # Android の画面を全部出す
```

- **Google への登録**（`register`）：Waydroid は Google に認められた端末ではないので、初めに 1 回だけ登録が要ります。ID をコピーして登録のページを開くので、Google にログインして貼り、「登録」。数分〜数十分待ってから `theta-android stop` → `theta-android store` でログインできます
- 銀行・決済・Netflix・一部のゲームは、端末のチェック（Play Integrity）で動きません
- Google を使わないなら、入れる前に `THETA_ANDROID_VANILLA=1 theta-android setup`（本体を落とす前なら Google なしで入る）。あとから Google Play 付きにするなら `sudo waydroid init -f -s GAPPS`
- libhoudini は x86 の PC で ARM 用のアプリを動かす部品です（Intel のもの。AMD でもたいてい動く）。GitHub から取り、コミットの ID で中身を確かめてから入れます。AMD の PC でうまく動かないアプリは、「Waydroid Helper」の拡張機能から **libndk** を試してください。入れたくないときは `THETA_ANDROID_NO_HOUDINI=1`

### ArtCraft（Office・クリエイティブ）

- アプリ一覧の **ArtCraft**（または `artcraft`）で ArtCraft Launcher が開きます。起動のたびに GitHub の最新版を確かめ、新しければ落として SHA-256 を確かめてから入れ替えます（`~/.local/share/artcraft/`）
- ランチャーから PhotoCraft・WordCraft などを入れると AppImage で入り、NixOS の AppImage 対応（`programs.appimage.binfmt`）でそのまま動きます
- まだ **early alpha**（初期の試作段階）です。仕事で確実に使う文書には、しばらく別のアプリも併用するのが安全です

### Theta Hatch と Tailscale

**Linux 版のある Hatch は、そのまま入れてあります**（Releases の Linux 版を NixOS で動くように手直しして `pkgs/theta-*-hatch` に）：

| アプリ | 起動 | 版 |
|---|---|---|
| Theta Music Hatch（NAS の音楽） | START の一覧、または `theta-music-hatch` | `pkgs/theta-music-hatch/default.nix` の `version` |

- 版を上げる：`scripts/update-hatch.sh`（全部）か `scripts/update-hatch.sh music`。Releases の最新の正式版の版と SHA-256 を書き換えるので、commit・push すれば各 PC の自動更新で入ります（手元なら `rebuild`）
- スキン：`theta-theme` がテーマに合うスキンを `~/.config/theta/hatch.json`（`{"ui.skin": "aurum"}` など。SECURED → aurum、DARK → dark、LIGHT → light、GAZEE → gazee）に書きます。Linux 版の Hatch はこれを読んでスキンを合わせる決まりです（Theta.Hatch.Series の `spec/THETA_LINUX_SPEC.md`）
- パスワードは鍵束（gnome-keyring）に入ります

Linux 版の無い Hatch は、Android 版を Waydroid に、Web 版を Chrome のアプリとして入れます。

```sh
sudo tailscale up --operator=$USER   # 初めだけ：Tailscale にログイン（ブラウザが開く）
theta-android setup                  # 初めだけ：Android（Waydroid）の準備
theta-android hatch                  # 更新ハブの Theta Home Hatch を入れる
```

- ほかの Hatch は、Home Hatch の 設定 → HATCH から入れて、更新も Home に任せます（シリーズの決まりどおり）
- まとめて入れるなら `theta-android hatch all`（Fold5 専用の Camera・車載用の Navi は除く）。1 つずつなら `theta-android hatch music book`（一覧は `theta-android hatch list`）。どれも GitHub の最新リリースから取り、SHA-256 を照合してから入れます
- Web 版の Meishi・Mensetsu・Oekaki は、Chrome を初めて開いたあとアプリ一覧に並びます
- Android の中の Hatch（Music・Book・Movie の NAS 接続など）も、PC の Tailscale を通って NAS に届く想定です（未確認）

### Steam と Proton

- アプリ一覧の Steam から。Windows のゲームは Steam の 設定 → 互換性 で Proton を有効に（`GE-Proton` も選べます）
- VM の中では 3D の性能が限られるので、軽いゲーム向きです。実機 PC ならそのまま

### 作るためのアプリ

- 絵・写真・図：GIMP（写真の加工）・Inkscape（線の図・ロゴ）・Krita（絵を描く）・darktable（RAW の現像）
- 3D・動画・音：Blender・Kdenlive（動画の編集。スマホの動画もそのまま）・Audacity
- DTM：Ardour（録音と曲作り）に、シンセの Surge XT・Vital・Dexed、エフェクトの LSP を入れてあります。DAW はプラグインを自動で見つけます（`LV2_PATH`・`VST3_PATH` など）。音のつなぎは qpwgraph、楽譜は MuseScore
  - Windows の VST を使うときは yabridge：`yabridgectl add "<VST のフォルダ>"` → `yabridgectl sync`
- DaVinci Resolve（無料版）は `pc` だけ（`hosts/pc` の `theta.resolve = true`）。Linux の無料版は H.264・AAC（スマホの動画）を読めないので、先に `ffmpeg -i in.mp4 -c:v dnxhd -profile:v dnxhr_hq -c:a pcm_s16le out.mov` などで変える
- LiveUSB には入っていません（入れた後には入ります）

### ふだんの道具

- **Obsidian**（メモ）・**OnlyOffice**（Word・Excel の形式がずれにくい。x86_64 のみ）
- **1Password**：START から。Chrome の拡張とつながります（拡張は Chrome ウェブストアから）。ターミナルでは `op`（設定 → 開発者 →「CLI と連携」を入れる）
- **Syncthing**：いつも動いています。設定は Chrome で http://127.0.0.1:8384 。NAS やスマホ（Android の Syncthing-Fork、iPhone の Möbius Sync）と、クラウドを通さずに同期
- **Speech Note**：声を文字に（オフラインの Whisper）。Flathub から自動で入ります（初回の起動のあと、少しして START に出る）。モデルはアプリの中で選んで落とす
- **手元の AI**（`theta.localAI = true` の機種。今は `pc`）：`ollama pull qwen3:8b` などでモデルを落とし、**Alpaca** で話す。外には何も送りません。NVIDIA・AMD の GPU を使うときは `hosts/pc` で `services.ollama.package` を `pkgs.ollama-cuda`／`pkgs.ollama-rocm` に

### NAS の共有フォルダ（SMB・Tailscale 越し）

`hosts/<機種>/default.nix` に `theta.nas.host = "<Tailscale での NAS の名前>";` と書くと、起動したときに NAS の共有フォルダを全部 `~/NAS/<共有名>` に置きます。フォルダを開いたときにつながり、10 分使わないと切れます（ファイルは開いたものだけ読みに行きます）。

ユーザー名とパスワードは、機種ごとに root だけが読めるファイルに自分で書きます（リポジトリには書きません）：
```
sudo install -m 600 /dev/null /etc/nixos/smb-<NAS の名前>
sudoedit /etc/nixos/smb-<NAS の名前>     # username=…  と  password=…  の 2 行
sudo systemctl restart theta-nas
```

### メールとカレンダー（TUI）

パスワードやトークンはリポジトリに書かず、鍵束（`secret-tool`）か `~/.config` の中に置きます。

- **Gmail**：Google アカウントで 2 段階認証を入れ、「アプリ パスワード」を作る → 鍵束に入れる
  ```
  secret-tool store --label="Gmail" service gmail user <あなた>@gmail.com
  ```
  - **aerc**：`aerc` を起動すると最初に設定の案内が出る。IMAP は `imaps://<あなた>%40gmail.com@imap.gmail.com`、SMTP は `smtps://<あなた>%40gmail.com@smtp.gmail.com`。`~/.config/aerc/accounts.conf` のパスワードの代わりに `source-cred-cmd = secret-tool lookup service gmail user <あなた>@gmail.com`（`outgoing-cred-cmd` も同じ）
  - ドックの **Mail** を押すと、端末の中で aerc が開きます
  - **neomutt**：`~/.config/neomutt/neomuttrc` に `set imap_pass = "`secret-tool lookup service gmail user <あなた>@gmail.com`"` などを書く
- **Google カレンダー**：`gcalcli init`。今の gcalcli は自分の OAuth クライアントが要ります（Google Cloud でプロジェクトを作り、Calendar API を有効にして「デスクトップ アプリ」の OAuth クライアントを作る）。初回はブラウザでログイン。あとは `gcalcli agenda`・`gcalcli calw`・`gcalcli quick "明日 15時 歯医者"`

### Windows のアプリ（Bottles・Office 2007）

- ふつうの Windows のアプリは **Bottles**（START から）。アプリごとに箱（ボトル）を作って入れます。Proton は Steam のゲーム用なので、アプリはこちらで
- **Office 2007**：手元のインストーラーを渡すと、下ごしらえ（Wine の箱・msxml6・riched20・フォントの置き換え）をしてから入れます
  ```
  theta-office2007 /run/media/$USER/<CD>/setup.exe
  ```
  - 箱は `~/.local/share/wine/office2007`。入ると START に Word・Excel・PowerPoint が出ます
  - MS 明朝・MS ゴシック・メイリオは Noto CJK に、Calibri・Cambria・Arial などは幅が同じ Carlito・Caladea・Liberation に置き換えます（LibreOffice で開いてもずれにくい）。本物のフォントがあれば `~/.local/share/wine/office2007/drive_c/windows/Fonts` に置く
  - ネットの認証が通らないときは電話の認証で。サポートの切れた版なので、よそから来たマクロ付きのファイルは開かない
  - Outlook は不安定なので入れないのがおすすめ。インストーラーやプロダクトキーはリポジトリに入れない

### テーマを増やす

`~/.config/theta/themes/<名前>.json` に置くだけで一覧に出ます（ビルド不要）。`themes/dark.json` を写して色を変えるのが早いです。みんなに配るなら、このリポジトリの `themes/` に足して push してください。

主な項目:
- `style`: `hud`（計器盤）・`gazee`（立体の窓）・`agency`（金縁の銘板。SECURED）。バーとデスクトップの部品はこの作りで決まる
- `frame`: 窓の枠の色（`active` に色を並べるとグラデーション、`angle`、`inactive`、影を `glow` にしたときの光の色 `glow`）
- `bar.title`: `agency` の中央の見出し
- `core`: `agency` の中央。`mode` が `seal`（金の紋章）か `map`（世界地図）で、`Super + T` の「中央の表示」や `theta-theme core map` で切り替えられる（自分の好みとして覚える）。`map` は地図の範囲（`center` が中心の経度、`top`・`bottom` が緯度、`fade` が上下のぼかしの幅）、`cities` は時計を出す都市（`name`・`en`・`tz`・`lat`・`lon`、ラベルの位置 `dx`・`dy`）。紋章は`cy`・`r`（位置と大きさ。画面の高さに対する割合）、`ring`（帯の文字。`auto` で本物の情報）、`click`（押したときに開くコマンド）
- `colors`: 地・台・文字・線・アクセントなど
- `shape`: 角の丸み・枠の太さ・すき間
- `effects`: 影（`none`・`soft`・`hard`・`glow`）、ぼかし、動き（`snappy`・`smooth`・`bouncy`）
- `wallpaper.kind`: `hud`・`desk`・`velvet`・`seal`（紋章ごと壁紙に描く）・`gradient`・`image`（`path` に画像）
  - `velvet` はベルベットだけの壁紙。`base` は同梱の `velvet.jpg`（`assets/wallpapers/`）、`~/.config/theta/wallpapers/` の画像、または `velvet`（ベルベットを生成）。`base` に好きな画像を指定すると、それを下地にして紋章を重ねます。`grade`（`colors` に暗→明の色、`amount` に 0〜1）で、明暗と粒を残したまま色だけテーマに寄せられます
- `icons`: `mode` が `tone3`（3 色の型＋`family`: hud・pixel・round・line）か `full`（`prompt` に画風を英語で）

## ふだん使うソフト

| 用途 | ソフト | ひとこと |
|---|---|---|
| ファイラー | **Nautilus**（`Super + E`、フォルダを開くときも） | 写真・動画・PDF・電子書籍・**Word／Excel／PowerPoint・テキスト（メモ・CSV・プログラム）・フォント・音楽のジャケット・カメラの RAW・PSD／XCF／KRA・3D（STL・OBJ・glTF…）・JPEG XL**は縮小表示。**Space で中身をのぞく**（Sushi。Mac の QuickLook と同じ。Office と EPUB の本文も見える。縦書きの本は縦書きのまま）。ネットワークの共有フォルダ・USB も |
| ファイラー（キーボード） | Yazi（`Super + Ctrl + E`） | ターミナルで動く速いファイラー。端末で `y` と打つと開き、閉じたときのフォルダに移る |
| 画像 | Loupe（見る・回す・切り抜く）・Pinta（かんたんな編集） | |
| PDF | Papers（見る）・PDF Arranger（ページの並べ替え・回転・削除・結合） | |
| テキスト | テキスト エディター | .txt・.md・CSV・JSON・プログラムはダブルクリックでこれ |
| Office のファイル | ONLYOFFICE（ARM では LibreOffice） | Word・Excel・PowerPoint をダブルクリックで開いて直せる。LibreOffice も入っている |
| 圧縮ファイル | File Roller | zip・7z・rar・tar の中を見てから取り出せる |
| 電子書籍 | Foliate | EPUB・MOBI・FB2 |
| カメラの RAW | gThumb（見る・軽く直す）・darktable（現像） | CR2・CR3・NEF・ARW・RAF・ORF・RW2・DNG など |
| PSD・XCF・KRA | GIMP・Krita | Photoshop のファイルは GIMP で開く |
| 3D（STL・OBJ・PLY・glTF・FBX） | Blender | ダブルクリックで Blender に読み込んで開く |
| フォント | フォント ビューアー | 見本を見て、そのまま入れられる |
| もう 1 つのファイラー | Thunar | 軽い。ツリー表示（Ctrl+E）・タブ・一括の名前変更。透け具合がよく効く。START から |
| 動画 | mpv（見る）・Video Trimmer（前後を切る） | |
| 音 | Decibels（聞く）・Audacity（切る・つなぐ） | |
| 音量の設定 | pwvucontrol | PipeWire 用の新しい音量設定 |
| スクリーンショット | grim + slurp + satty | 範囲を選んで、矢印や文字を書き込める |
| ブラウザ | Google Chrome | テーマに合わせた Chrome のテーマ入り |
| Office・クリエイティブ | ArtCraft（PhotoCraft・WordCraft など） | |
| 絵・写真・3D・動画 | GIMP・Inkscape・Krita・darktable・Blender・Kdenlive | `pc` は DaVinci Resolve も |
| 音楽（DTM） | Ardour・Surge XT・Vital・Dexed・LSP・MuseScore・Audacity | プラグインは自動で見つかる |
| Windows のアプリ | Bottles・`theta-office2007` | Office 2007 は Wine で |
| メモ・文書 | Obsidian・OnlyOffice | |
| パスワード | 1Password（アプリ＋`op`） | Chrome の拡張とつながる |
| 同期 | Syncthing | http://127.0.0.1:8384 |
| メール・カレンダー（TUI） | aerc・neomutt・gcalcli | |
| 録画・ものづくり | OBS Studio・Upscayl・FreeCAD・KiCad | |
| 声を文字に・手元の AI | Speech Note・Ollama＋Alpaca（`pc`） | 外に送らない |
| 開発 | VS Code・Vim・Claude Code・Gemini CLI・Codex | |
| アプリを入れる | Bazaar（Flathub のストア）・Gear Lever（AppImage） | Nix に無いアプリは Flathub から。`, コマンド`（comma）で入っていないコマンドを一度だけ使える |
| 送り合う | LocalSend | 同じ LAN のスマホ・PC と（iPhone・Android・Windows・Mac にもある） |
| タスクマネージャー | Mission Center | CPU・メモリ・GPU・動いているアプリ |
| プリンタ | 自動で見つかる（設定は「プリンタ」） | |
| 端末 | Kitty（ふだん）・Ghostty（実機。テーマの色つき） | Ctrl+R で履歴を検索（atuin）。フォルダに入ると開発環境が切り替わる（direnv） |

Yazi のおもなキー：Enter 開く ／ ←→ 上下の階層 ／ Space 選ぶ ／ y コピー・x 切り取り・p 貼り付け ／ d ゴミ箱 ／ a 新規（最後に `/` でフォルダ）／ r 名前の変更 ／ `/` 絞り込み ／ z 最近のフォルダへ ／ . 隠しファイル ／ t 新しいタブ ／ O 開くアプリを選ぶ ／ ~ ヘルプ ／ q 終わる

## キー操作（Super = Windows キー / Mac の Command）

| キー | 動作 |
|---|---|
| Super + Enter | ターミナル (Kitty) |
| Super + Space | 検索（SECURED の上のバー。ほかのテーマでは Rofi） |
| Super + D | アプリランチャー (Rofi) |
| Super + E | ファイラー (Nautilus。Space で中身をのぞく) |
| Super + Ctrl + E | ファイラー (Yazi。Kitty の中で) |
| Super + Q | ウィンドウを閉じる（下のドックのアイコンを右クリック →「閉じる」、窓の上の帯の × でも） |
| Super + Tab（3 本指で上・下のバーの DESK・Mac の F3） | ミッションコントロール：窓を並べて見せる。上の列でデスクトップを選ぶ・窓をドラッグして移す・＋で新しいデスクトップ。3 本指で左右＝隣のデスクトップ |
| Super + S | ステージマネージャの入・切：今のアプリだけを真ん中に、ほかのアプリは左の列に縮小図で並ぶ。押すと入れ替わる（ドック・Alt+Tab・新しく開いたアプリでも入れ替わる）。切ると窓は元に戻る |
| Super + B | 上下左右のバーを一時的に隠す・戻す（START のシステム → HIDE BARS でも）。窓の上の帯がバーの下に入って掴めないときに。窓は **Super を押しながらどこでも左ドラッグ**で動かせる（右ドラッグで大きさ） |
| Super + Shift + T | 範囲の文字を読み取ってコピー（OCR。日本語・英語） |
| Super + Shift + R | 画面の録画（範囲を選ぶ。Esc で画面全体。もう一度押すか、上のバーの「● REC」を押すと止める → ~/Videos/Screencasts） |
| Super + Shift + C | 画面の色を拾ってコピー |
| Super + F | 全画面 |
| Super + V | フローティング切替 |
| Super + 矢印 / Super + Shift + 矢印 | フォーカス移動 / ウィンドウ移動 |
| Super + W | Chrome の新しい窓（動いていなければ起動） |
| Super（1 回だけ押して離す） | スタートメニュー（全アプリ。START のないテーマは rofi）。0.3 秒より長く押すとふつうの Super |
| Alt + Tab / Alt + Shift + Tab | 窓を順に前へ出す（全画面・浮いた窓の下に隠れた窓へも戻れる） |
| Super + 1〜9 / Super + Shift + 1〜9 | ワークスペース切替 / ウィンドウを送る |
| Super + マウス左/右ドラッグ | ウィンドウ移動 / サイズ変更 |
| Super + T | テーマを選ぶ |
| Super + M | 声でアプリを開く |
| Super + Ctrl + L | 画面ロック |
| Super + Shift + V | クリップボード履歴 |
| Print | 範囲スクショ → 書き込み画面（satty。Enter でコピー、Ctrl+S で ~/Pictures/Screenshots に保存） |
| Shift + Print | 全画面スクショ（クリップボードへ） |
| Super + Shift + E | ログアウト |

## 見た目をいじるには

- 色・角・影・動き・壁紙は、上の「テーマを増やす」のとおり JSON で
- バーやデスクトップの部品は `shell/` の QML。`HudBar.qml`・`HudDesk.qml`（計器盤）、`GazeeBar.qml`・`GazeeDesk.qml`（GAZEE）、`AgencyBar.qml`・`AgencyDesk.qml`・`AgencyCore.qml`（SECURED。中央の計器は AgencyCore、角を切った板は `Chamfer.qml`）。新しい作りを足すときは同じように 2 つ作り、`shell.qml` で `style` に結びつける
- 部品は `shell.qml` からファイル名で 1 つずつ読み込むので、どれかに誤りがあってもほかは動き続けます（誤りは `qs log` で見られます）
- 色などは `Theme.qml` が `~/.local/state/theta/shell.json` から読みます。試すときは `qs -p shell` で手元のフォルダから起動できます
- ランチャー・ターミナル・通知などの書き出しは `pkgs/theta-theme/theta_theme.py` の `render_*`
- VM ではぼかし (blur) を自動でオフにしています（`theta.isVM`）

## 実機で確かめる

クラウドで作った機能のうち、実機でしか確かめられないものは [docs/HARDWARE_CHECK.md](docs/HARDWARE_CHECK.md) に並んでいます。実機のローカルの Claude Code に確かめて直してもらうときの文は [docs/PROMPT_LOCAL_CLAUDE.md](docs/PROMPT_LOCAL_CLAUDE.md)。

## トラブル時

- **Hyprland が真っ黒 / すぐ落ちる (VM)**: 3D アクセラレーション（UTM は GPU Supported）を確認してください。ログイン画面で `Ctrl+Alt+F2` を押すと TTY に入れて、そこで設定を直せます
- **キー配列が違う**: `modules/home/hyprland.nix` の `kb_layout = "jp"` と `modules/system/japanese.nix` の `console.keyMap` を `us` に
