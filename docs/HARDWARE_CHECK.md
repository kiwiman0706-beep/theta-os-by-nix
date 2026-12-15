# 実機で確かめること

クラウドの作業環境では、Hyprland・Niri・GPU・音・無線 LAN・Bluetooth・トラックパッドが動かないので、確かめられなかったものの一覧です。
実機のローカルの Claude Code に確かめさせるときは [PROMPT_LOCAL_CLAUDE.md](PROMPT_LOCAL_CLAUDE.md) を使います。

- 書き方：`- [ ] 何を確かめるか（どうやって）— 関係するファイル`。確かめたら `[x]` にして、機種と日付を後ろに書く（例：`✓ mba 2026-12-10`）
- だめだったら `[ ]` のまま、すぐ下に `  - ✗ mba：何が起きたか` を足す。直したら直した内容とコミットを書く
- 新しい機能を足して、クラウドで確かめられなかったものは、ここに足す（どのセッションでも）

機種の名前：`vbox` `vmware` `hyperv` `utm`（VM）、`gpd`（GPD Pocket 2）、`mba`（MacBook Air 2012）、`pc`（実機 PC）、`live`（LiveUSB）

---

## 1. 起動・ログイン・rebuild

- [ ] 起動の紋章 → ログイン画面 → デスクトップの間に、文字の画面（CUI）が挟まらない — `modules/system/boot-splash.nix`・`pkgs/theta-greeter`
- [ ] ログインした直後に、別のテーマ（DARK）の壁紙が一瞬出ない（awww を `--no-cache` で起動）— `theta_theme.py` の `boot()`
- [ ] 2 回目以降のログインで、壁紙の作り直し（数秒）が起きない（`.stamp` が一致する）— `render_stamp()`
- [ ] デスクトップで `rebuild` しても文字の画面に落ちない（greetd が止まらない）
- [ ] `rebuild` が nh で動く（進み具合が出て、最後に「何の版が変わったか」の一覧）— `modules/home/shell.nix`・`modules/system/everyday.nix`
- [ ] ログイン画面の SESSION ◀ ▶ に Hyprland と Niri が並び、選べる — `shell/greeter.qml`
- [ ] 起動の画面：カドゥケウスの紋章（少し上）、その下に THETA TERMINAL・横の金の進み具合・Loading...・今していること、いちばん下に ⚠ の警告の札。金の輪を光が回る。Esc で起動ログ — `pkgs/theta-plymouth/`（`render.py`・`theta.script`）
- [ ] 起動の画面 → ログイン画面で、紋章が同じ大きさ・同じ位置のまま。進み具合があった所に名前とパスワードの欄が出る。ログインした後、紋章が大きくなりながら消えてデスクトップへ — `shell/BootScene.qml`・`greeter.qml`・`AgencyIntro.qml`
- [ ] ディスクの暗号化を使うとき、起動の画面のパスフレーズの欄が進み具合の下に出る
- [ ] GPD（縦長の画面を回す）・MacBook Air（1440×900）で、紋章と下の文字・警告の札が重ならない

- [ ] 画面ロック（Super+Ctrl+L・ふたを閉じて開く）：SECURED ではログイン画面と同じ並び（上下のバー・紋章・THETA TERMINAL・USER の欄・PASSWORD の欄・下の警告。時計は上のバーの真ん中に小さく）。PASSWORD の欄が絵の USER の欄の真下にぴったり来る（GPD Pocket 2 の 1.5 倍・回転でも）。画面をつなぎ替えたら `theta-theme apply secured` で作り直す。ほかのテーマはパネルの上に紋章 — `pkgs/theta-theme/theta_theme.py` の `make_lock_scene`・`render_hyprlock_secured`（背景は ~/.local/state/theta/current/lock.png）

## 2. バー・ドック・板（SECURED）

- [ ] START と検索（Super+Space）が、ほかの窓を押すと閉じる（Esc を押さなくてよい）。マウスを動かしただけでは閉じない（follow_mouse との相性）— `shell/AgencyStart.qml`・`AgencySearch.qml`・`Ui.qml`
- [ ] 左右のタブ：マウスを乗せると開き、離れると閉じる。押すとピン留めで開いたまま。ピンのボタンで外せる — `shell/AgencyRail.qml`
- [ ] 引き出しの外を押すと閉じる
- [ ] Super+/ と下のバーの 󰌌 で、キーの一覧が出る。Esc・どこかを押すと閉じる — `shell/KeysHelp.qml`
- [ ] CALENDAR：月を変えるとすぐ予定が出る（前は毎回 10 秒以上）。󰃭 で暦を外すと消え、戻すと出る。起きて 15 秒後に裏で同期し、Google で足した予定が出る — `shell/Accounts.qml`・`pkgs/theta-accounts`（`theta-accounts sync`・`events` を手で動かすと時間が分かる）
- [ ] PEOPLE：連絡先が出る。出なければ案内の文が出る（アカウントの連絡先がオフ・同期中など）— `shell/DrawerPeople.qml`
- [ ] 何もないデスクトップへファイルをドロップすると `~/Desktop` にコピーされ（Shift で移動）、DESKTOP の引き出しが少し出て閉じる。awww の壁紙が先に受けてしまわないか・窓の上では反応しないか — `shell/AgencyDrop.qml`・`Tabs.qml` の `dropInto()`
- [ ] フォルダの引き出し（DESKTOP・FILES など）へドロップすると、そのフォルダに入る。Chrome のリンクを落とすと `.url` ができる — `shell/DrawerFolder.qml`
- [ ] COMPUTER：内蔵の区画と USB メモリ・SD が出る（/boot・swap は出ない）。押すと開く・まだならマウントして開く。󰕔 で取り外せる通知が出る。スマホをつなぐと DEVICES、NAS（smb）をブックマークすると NETWORK に出る — `shell/DrawerDrives.qml`
- [ ] BOOKMARKS：Chrome のブックマークが出て、フォルダの出入り・探す・押して Chrome で開く。Chrome で ☆ を足すとすぐ変わる — `shell/DrawerBookmarks.qml`
- [ ] GPD（1280×800）で左のタブが縦に入りきらないとき、アイコンだけの小さいタブになる（DESKTOP・COMPUTER が増えたため）— `AgencyRail.qml` の `compact`
- [ ] START が XP くらいの大きさ（500×560）の表の形の一覧（番号・アイコン・名前と小さな説明・ジャンル、奇数行に薄い金の縞）。↑↓・PageUp/Down で選び、Enter で起動。右クリックのメニューも出る — `shell/AgencyStart.qml`
  - ✓ gpd 2026-12-08：見た目（表の形・番号・アイコン・説明・ジャンル・縞・システムの列・下の段・電源を切るの臙脂の枠）。キー操作と右クリックは未確認
- [ ] 左上の THETA の板がなくなり、下の START ボタンが紋章（カドゥケウス）だけになる。押すと光の輪が出て START が開く。長押しで声の入力 — `shell/AgencyBar.qml`・`AgencyDock.qml`・`shell/images/seal.png`
- [ ] START の左の列に「システム」があり、設定などの道具が並ぶ。下の段のロック・ログアウト・再起動・電源を切るが効く（電源を切るは臙脂の枠）— `shell/AgencyStart.qml`
- [ ] 上下のバーが壁紙より暗く、金の線の内側にバーガンディの縁が出っ張りに沿って通る。実機の画面で強すぎ・弱すぎでないか — `AgencyBar.qml`・`AgencyDock.qml`・`themes/secured.json` の `trim`
- [ ] Super+B・START のシステム → HIDE BARS で、上下左右のバーが消えて窓が画面いっぱいに広がる。もう一度で戻る。Niri でも Super+B で消える — `shell/Ui.qml`（barsHidden）・`theta_theme.py` の `bars()`
  - ✓ gpd 2026-12-09（Hyprland、`qs ipc … bars` で）：予約が 0 になり、窓が 1246×766 に広がる。戻すと 32・50・32・46 に戻る
- [ ] 浮いた窓がバーの下に開いても、バーの内側へずれる（X11 のアプリが自分で (0,0) に置くときも）。開いたあとに自分で動かした窓は動かされない — `shell/KeepInside.qml`
  - ✓ gpd 2026-12-09：xeyes を `-geometry +0+0` で開くと (40,58) へずれた。手で (5,5) へ動かすとそのまま。Synology Drive Client で起きていた（(0,0) に開いて上のバーの下に入った）
- [ ] ドックのアイコンを右クリック → メニュー（閉じる・ピン留め・もう 1 つ開く）が全部見える — `shell/AgencyDock.qml`
- [x] GPD Pocket 2 の狭い画面（論理 1280×800）でバーのボタンがあふれない　✓ gpd 2026-12-08（スクリーンショットで確認）
- [ ] 窓の上の帯と ×・□（hyprbars）が出る。× で閉じる、□ で全画面、帯のダブルクリックで全画面。システムメニューの WINDOW TITLE BARS で消せる・出せる — `theta_theme.py` の `render_windowbar()`
  - ✓ gpd 2026-12-08：帯と ×・□ が出る。`theta-theme windowbar off／on` で消える・出る。× と □ の押し心地・ダブルクリックは未確認
- [ ] Flutter のアプリ（Music Hatch など）で帯が 2 本にならない（なったら Hatch の spec §3 の直しがまだ）

## 3. ミッションコントロール（Super+Tab）

- [x] Super+Tab・下のバーの DESK で開く。もう一度・Esc で閉じる — `shell/Overview.qml`　✓ gpd 2026-12-08（`qs ipc … overview` で開閉。窓の縮小図・デスクトップの列・＋NEW が出た）
- [ ] 窓の縮小図が動いて見える（中身が映る）。開くとき今の位置から並んだ位置へ動き、閉じるとき戻る
- [ ] 窓を押すとその窓へ。× と中クリックで閉じる。←→↑↓・Enter・1〜9 が効く
- [ ] 上の列のデスクトップに中の窓の縮小図が出る。押すとそこへ移る。窓をドラッグして落とすと移る。＋で新しいデスクトップ
- [ ] トラックパッド：3 本指で上 → 開く。3 本指で左右 → 隣のデスクトップ — `modules/home/hyprland.nix` の `gesture`
- [ ] MacBook Air の F3（ミッションコントロールのキー）で開く（`XF86LaunchA` が届くか `wev` で確かめる）
- [ ] 画面を 2 つつないだとき、開いた画面にだけ出る
- [x] Super+Tab・Super+S が実機のキーで効く　✓ gpd 2026-12-10
  - ✗ gpd 2026-12-10：どちらも何も起きなかった。シェルを `THETA_SHELL_DIR=~/theta-os-by-nix/shell` で動かしたまま戻し忘れていたため、`theta-theme` が送る `qs -p <ストアの shell> ipc` の行き先が無かった。**手元のフォルダで試したら、必ず `theta-theme boot` で戻す**

## 4. ステージマネージャ（Super+S）

- [x] Super+S で入ると、今のアプリだけが真ん中、ほかのアプリが左の列に束で出る（窓の縮小図）— `shell/Stage.qml`・`StageStrip.qml`　✓ gpd 2026-12-08（`qs ipc … stage` で）
- [ ] 左の束を押すと入れ替わる
- [ ] ドックで、しまってあるアプリを押したとき、見えないワークスペース（special:stage…）が重なって出たままにならない（いちばん怪しい所）
- [ ] Alt+Tab などで別のアプリに移ったとき・新しくアプリを開いたときに入れ替わる
- [x] 切ると全部の窓が元のデスクトップに戻り、左の余白（gaps_out）も元に戻る　✓ gpd 2026-12-08
  - ✗ gpd 2026-12-08：ステージの間も左の余白が 16 のままで、左の束に本体の窓が重なった。Hyprland 0.55 は `hyprctl keyword general:gaps_out '16 16 16 216'`（空白区切り）を ok と返すのに無視する → カンマ区切りに直した（`shell/Stage.qml`）。直したあと、入ると左が 216、切ると 16 に戻るのを確認
- [ ] デスクトップを替えたとき、デスクトップごとに別の「今のアプリ」になる

### 窓の切り替え・最大化（ステージの外）
- [x] Super+1〜9・Super+Shift+1〜9・Super+F・Super+V が効く　✓ gpd 2026-12-10（`hyprctl dispatch` で）
- ✗ gpd 2026-12-10：SpeechNote がテキストファイル（text/plain）を受け持っていて、開くと自分で最大化し、ほかの窓を全部隠した。最大化した窓からは Super+矢印でほかの窓へ移れない → アプリからの最大化の求めを無視（`suppress_event maximize`）、Alt+Tab（cyclenext ＋ bringactivetotop）を足した、テキストは GNOME テキスト エディターで開く — `modules/home/hyprland.nix`・`modules/system/apps.nix`
- [ ] rebuild のあと：.txt をダブルクリックするとテキスト エディターで開く。SpeechNote が自分で最大化しない。Alt+Tab で窓が順に前へ出る
- [ ] 窓の間の余白（2・4）・細い光（range 6）・ふちのつかめる帯（4px）で、後ろの窓を押せる。窓のふちを引っぱって大きさを変えられる — `themes/*.json`・`theta_theme.py`・`modules/home/hyprland.nix`
- メモ：`wtype -M logo -k Tab` などの「作ったキー」では Hyprland のキーの割り当てが動かなかった（文字の入力・Enter は届く）。キーの確かめは `hyprctl dispatch` か、人の手で
- メモ：hyprlock 0.9.5 は `pkill -USR1 hyprlock` では解けなかった

## 5. 透け具合・すりガラス・見た目

- [x] システムメニューの TRANSPARENCY（または Super+T の「✦ 透け具合」）で 60〜100 % を選ぶと、端末・ランチャー・通知・板・上下のバーがすぐ変わる — `theta_theme.py` の `set_opacity()`　✓ gpd 2026-12-08（`theta-theme opacity 95`→`78`、0.6 秒。端末・通知が変わった）
- [ ] GTK のアプリ（Nautilus・Thunar・設定の窓）が、開き直すと透ける。文字が読みにくくならない（60 % で特に）
- [ ] すりガラス（ぼかし）が実機で効く。GPD・MacBook Air で重くない（窓を動かしてカクつかない）
- [ ] バー・ドック・タブ・ランチャー・通知の後ろもぼける（layerrule）。デスクトップの紋章・地図はぼけない
- [x] 透け具合を変えても、壁紙が作り直されない（すぐ終わる）　✓ gpd 2026-12-08
- [ ] SECURED の板（START・検索・メニュー・タブ・通知など）が、角を切らない四角・1px の細い金の線・二重線なしで出る。窓の枠も 1px（`themes/secured.json` の `shape`）— `shell/Chamfer.qml`
- [ ] START・メモが、少し奥から起き上がるように出る。左右のタブが扉のように開く — `AgencyStart.qml`・`AgencyNotes.qml`・`AgencyRail.qml`
- [x] Chrome にテーマ（Theta ＜テーマ名＞）が入り、色と新しいタブの背景が変わる — `theta_theme.py` の `write_chrome_theme()`・`modules/system/apps.nix`　✓ gpd 2026-12-08
  - ✗ gpd 2026-12-08：一度も入っていなかった。縦長の壁紙（1280×1920）を幅 1920 に伸ばした新しいタブの背景（1920×2880）を、Chrome が「画像をデコードできませんでした」で断り、テーマごと入らない → 16:9 の 1920×1080 に切り抜くようにした
- [x] GTK のダーク・アイコンのテーマ・字・アクセントの色が入る　✓ gpd 2026-12-10（手で）
  - ✗ gpd 2026-12-10：`theta-theme` の `gsettings set …` が「スキーマがインストールされていません」で全部失敗していた（出力を捨てていたので気づかなかった）。dconf に icon-theme も color-scheme も無く、Nautilus は素のアイコンだった → 包みに `THETA_GSETTINGS_SCHEMAS`（gsettings-desktop-schemas）を渡し、gsettings のときだけ `GSETTINGS_SCHEMA_DIR` にする — `pkgs/theta-theme/default.nix`
- [ ] rebuild のあと、テーマを切り替えると `dconf read /org/gnome/desktop/interface/icon-theme` が `'theta-<テーマ>'` になる
- [x] フォルダ・ファイルの形のアイコンも Gemini で描く（角ばった形。`theta-theme icons --only files`）。Papirus の細かい名前（image-png など）は同じ絵へのリンク — `theta_theme.py` の `FILE_ICONS`・`file_alias()`　✓ gpd 2026-12-10（SECURED の 28 個。Nautilus に出た）
- [ ] ほかのテーマ（dark・light・gazee）でも `theta-theme icons <名前> --only files` で描いて、Nautilus で見やすい

## 6. 動く壁紙・音のグラフ（SECURED）

- [ ] 青と金の光がゆっくり流れ、金の粒が漂う（紋章・世界地図の両方）— `shell/Ambient.qml`
- [ ] 電池で動いているとき・全画面のアプリ（動画など）があるときは止まる。電源をつなぐと動き出す
- [ ] 動いているときの CPU・GPU の負担（btop・Mission Center）。MacBook Air・GPD で重ければ止め方を考える
- [ ] システムメニューの LIVE WALLPAPER で止まる・動く
- [ ] 音楽・動画を再生している間だけ、ドックの上に金の棒が出て音に合わせて動く（cava）。止めると消える

## 7. ふだん使いの道具

- [ ] ファイルは見れてなんぼ：Nautilus で Word・Excel・PowerPoint（中に縮小画像のないものも）・テキスト・CSV・フォントの縮小表示が出る。Office は LibreOffice で作るので最初は数秒かかる。出なければ `~/.cache/thumbnails/fail` を消して、`theta-office-thumbnailer 入力 /tmp/a.png 256` を手で動かして確かめる（Nautilus の箱 bwrap の中で LibreOffice が動くか）— `pkgs/theta-thumbnailers`
- [ ] Space（Sushi）で Office・音・動画・テキストの中身が見える
- [ ] Space（Sushi）で EPUB の本文が見える（挿絵・縦書きも）。WebKit の箱から `~/.cache/theta/epub-preview` が読めるか — `pkgs/theta-sushi`
- [ ] 縮小表示（その 2）：音楽のジャケット・RAW（中の JPEG）・PSD／XCF／KRA・3D（STL・OBJ・glTF）・FB2・JPEG XL・woff2 — `pkgs/theta-thumbnailers`（それぞれ `theta-<種類>-thumbnailer 入力 /tmp/a.png 256` で手でも試せる）
- [ ] ダブルクリック（その 2）：RAW → gThumb、PSD → GIMP、KRA → Krita、STL・OBJ → Blender に読み込まれて全体が見える — `modules/system/creative.nix` の `theta-model-open`
- [ ] ダブルクリックで開くもの：テキスト → テキスト エディター、Office → ONLYOFFICE、音 → Decibels、動画 → mpv、zip → File Roller、EPUB → Foliate、フォント → フォント ビューアー — `modules/system/apps.nix` の `xdg.mime.defaultApplications`
- [ ] Super+Shift+T：範囲を選ぶと日本語の文字がコピーされる（縦書きは `theta-ocr vert`）— `modules/home/everyday.nix`
- [x] Super+Shift+R：録画が始まり、上のバーに「● REC 00:00」が出て時間が進む。もう一度押すか REC を押すと止まり、~/Videos/Screencasts に残る — `AgencyBar.qml`　✓ gpd 2026-12-08（`theta-record`。バーに「● REC 00:04」、止めると mp4 が残る）
  - メモ：Claude Code（unstable の claude-code）の中から動かすと、包みが足す `LD_LIBRARY_PATH`（新しい alsa-lib）のせいで wf-recorder が GLIBC_2.43 で落ちる。デスクトップのキーからは関係ない。Claude から試すときは `env -u LD_LIBRARY_PATH theta-record`
- [ ] Super+Shift+C：画面の色が #RRGGBB でコピーされる
- [ ] 19 時に画面が暖かい色になり、6 時に戻る（hyprsunset）
  - ✓ gpd 2026-12-08：23 時に hyprsunset が 4500K。6 時に戻るのは未確認
- [ ] Ghostty（実機）がテーマの色・透け具合で開く。テーマを替えると色が変わる — `render_ghostty()`
- [ ] Ctrl+R で atuin の履歴検索。direnv：`.envrc` のあるフォルダに入ると切り替わる
- [ ] fastfetch のロゴが金の紋章の絵（kitty・Ghostty）。btop の地が透ける
- [ ] SECURED でログインすると、ログイン画面で ACCESS GRANTED → 紋章が少し大きくなりながら消える → 一瞬暗くなる → デスクトップは紋章を出し直さず、背景と空のバーから本物へ薄れる — `shell/greeter.qml`（leave）・`shell/AgencyIntro.qml`
- [ ] 入れたばかりの初めてのログインで、上に「Config error … source= globbing error」が出ず、デスクトップ（バー・壁紙）が出る。✗ GPD Pocket 2 2026-12-08：エラーが出てデスクトップが出ない。原因：modules/home/niri.nix が current を本物のフォルダとして作り、theta-theme apply が差し替えられなかった（6559fa2 で直した。全機種の入れたてで起きていた）。rebuild 後に、新しく入れた機種で出るか未確認 — `modules/home/niri.nix`・`pkgs/theta-theme`
- [ ] kitty・Ghostty 以外の端末（foot など）で `fastfetch` を打つと、紋章の文字の絵（chafa で作った 24bit 色）が左に出て、情報が右に並ぶ。TTY では 16 色の版。SSH でログインすると紋章と「THETA OS 機種名」が出る — `pkgs/theta-seal-ans`・`modules/home/shell.nix`
- [ ] `, cowsay hi`（comma）で、入っていないコマンドが一度だけ動く。入っていないコマンドを打つと、どのパッケージにあるか出る
  - ✓ gpd 2026-12-08：入っていないコマンドで、どのパッケージにあるか出る（端末で）。`, cowsay` は候補が 2 つで選ぶ画面になる所まで
- [ ] Bazaar（ストア）で Flathub のアプリを探して入れられる（Flathub が入手先に入っている：`flatpak remotes`）
- [ ] Mission Center・Gear Lever が START にあり、開ける
- [ ] Thunar：左がツリー表示、⋮ のメニュー、縮小表示、右クリックで圧縮・展開、USB メモリ — `modules/system/desktop.nix`
- [ ] LocalSend：同じ LAN のスマホと送り合える（ファイアウォールで止まらない）
- [ ] プリンタが自動で見つかる（「プリンタ」アプリ）
- [ ] メモリが足りなくなったとき、固まらずに重いアプリだけが止まる（systemd-oomd）
- [ ] `fwupdmgr get-updates` が動く。Bluetooth の機器がつながる
- [ ] `theta-theme icons` で描いたアイコンが、終わった直後に START・ドック・検索・ミッションコントロールに出る（シェルは描いた PNG を直接使う：shell.json の `app_icons`）— `shell/Theme.qml`・`theta_theme.py` の `app_icon_files()`
- [ ] GIMP・Inkscape・Krita・darktable・Blender・Kdenlive・Audacity が START から開く（GPD・MBA で Blender・Kdenlive が重すぎないか）— `modules/system/creative.nix`
- [ ] Ardour で音が出る（PipeWire・JACK）。プラグインの一覧に Surge XT・Vital・Dexed・LSP が出る（`LV2_PATH`・`VST3_PATH`）。音の遅れが気にならない — `creative.nix`
  - ✓ gpd 2026-12-08：VST3 に Surge XT・Vital・Dexed・LSP、LV2 に Surge XT・LSP が入っている（Ardour で音を出すのは未確認）
- [ ] `pc`：DaVinci Resolve が開く（GPU が要る。NVIDIA なら `hosts/pc` に設定を足す）。毎晩の更新で Resolve の取得が失敗して止まらないか — `creative.nix`・`hosts/pc/default.nix`
- [ ] OBS Studio で画面が録れる（Hyprland の画面共有：PipeWire・portal）。Upscayl が GPU（Vulkan）で動く。FreeCAD・KiCad が開く — `creative.nix`
- [ ] 1Password：START から開いてログインでき、Chrome の拡張とつながる。システムの認証（polkit）で開ける。`op` が使える — `modules/system/tools.nix`
- [ ] Chrome のアプリとして Google Docs・Sheets・Slides・Drive が自動で入り、START に出て、独立した窓で開く — `modules/system/apps.nix`（WebAppInstallForceList）
- [ ] ドックの Mail（`theta-mail`）で kitty の中に aerc が開く。開いた窓がドックの Mail のアイコンにまとまる（StartupWMClass）。Gmail の設定は README の「メールとカレンダー（TUI）」— `modules/home/apps.nix`・`shell/AgencyDock.qml`
- [ ] Synology Drive Client が START から開き、NAS につながってフォルダが同期される（x86_64 のみ）— `modules/system/apps.nix`
- [ ] `gpd`：NAS（flag-1）の共有フォルダが全部 ~/NAS/<共有名> に並び、開くとつながって中身が見える。Tailscale を切っても起動が止まらず、つなぎ直すと 30 秒ほどで戻る（`systemctl status theta-nas`・`journalctl -u theta-nas`）— `modules/system/nas.nix`・`hosts/gpd/default.nix`
  - ✓ gpd 2026-12-10：共有フォルダ 15 個が並び、開くとつながる（home・music・photo・Obsidian・日本語名の共有・8Books で中身が見えた。持ち主は kiwi、home に書き込めた）。Tailscale を切ったときの動きは未確認
- [ ] Syncthing が動いている（http://127.0.0.1:8384）。同じ LAN の機器が見つかる — `tools.nix`
- [ ] Speech Note が Flathub から自動で入り、START に出る。日本語の声が文字になる — `tools.nix`（`theta-flatpaks.service`）
  - ✓ gpd 2026-12-08：net.mkiol.SpeechNote が入っている（Flathub が入手先にある）
- [ ] Obsidian・OnlyOffice が開き、日本語が打てる（Electron・Qt の fcitx5）
- [ ] aerc・neomutt で Gmail が読める・送れる（アプリ パスワードを鍵束から）。`gcalcli agenda` が出る — README の「メールとカレンダー（TUI）」
- [ ] `pc`：`ollama pull` でモデルが落ちて、Alpaca で話せる。GPU が使われているか（`ollama ps`）— `tools.nix`・`hosts/pc/default.nix`
- [ ] 入れたあと最初にネットにつながると、Android の本体（Google Play 付き）が裏で落ちてくる（`systemctl status theta-android-init`）。libhoudini も入る（`ls /var/lib/waydroid/overlay/system/lib64/libhoudini.so`、Android の設定 → デバイス情報で ARM の ABI が並ぶ）。ARM 専用のアプリが Play ストアから入って動く。`theta-android setup` → `register` で ID がコピーされ、登録のページが開く。登録のあと Play ストアにログインしてアプリが入る — `pkgs/theta-android`・`modules/system/apps.nix`
  - ✓ gpd 2026-12-08：theta-android-init が終わり、libhoudini.so がある。Play ストアは未確認
- [ ] Bottles が開き、箱を作って Windows のアプリが入る — `modules/system/windows-apps.nix`
- [ ] `theta-office2007 <setup.exe>`：下ごしらえ（msxml6・riched20 の取得）が通り、Office 2007 が入って START に Word・Excel・PowerPoint が出る — `windows-apps.nix`
- [ ] Office 2007 の中で日本語が打てる（fcitx5。XWayland なので候補の位置がずれないか）。MS 明朝・MS ゴシックの文書のレイアウトが大きくずれない。認証が通る（だめなら電話）

## 8. Niri のセッション

- [ ] ログイン画面で Niri を選んで入れる。バー・ドック・通知・壁紙・テーマが出る — `modules/home/niri.nix`
- [ ] キー：Super+Enter・Space・E・Q・T、Super+←→ で窓、Super+↑↓・1〜9 でデスクトップ、Super+Tab で概観
- [ ] 下のバーの DESK で Niri の概観が開く。Super+S を押すと「Niri では使えない」と出る
- [ ] 枠の色がテーマの色。テーマを替えると変わる（`~/.local/state/theta/current/niri.kdl`）
- [ ] X11 のアプリ（Steam など）が動く（xwayland-satellite）
- [ ] GPD Pocket 2 で画面の向き・倍率が正しい
- [ ] START などの板が、ほかの窓を押したときに閉じるか（閉じなければ直し方を考える）
- 入れ子で試した（gpd 2026-12-10）：Hyprland の中で `niri -c <spawn-at-startup と output を抜いた設定>` を窓として動かし、`WAYLAND_DISPLAY=wayland-2 NIRI_SOCKET=… quickshell -p <シェル>` でシェル、kitty を出して `niri msg action …` で操作
  - ✓ 設定が通る（`niri validate`）。シェル（上のバー・左右のタブ・下のドック・地図）が出る。窓を開く・focus-column-left・toggle-overview・maximize-column・switch-preset-column-width が効く
  - ✗ 選んでいる窓の後ろが金茶色に塗られた（Niri は枠の色の板を窓の後ろに敷くので、透ける端末だと見える）→ `window-rule { draw-border-with-background false; }`
  - ✗ kitty が自分で上の帯（⧉ ×）を描いた → `prefer-no-csd`
  - 余白 12 → 4（Hyprland と合わせた）— `modules/home/niri.nix`
  - メモ：`pkill -f "niri -c /tmp/…"` は自分のシェルの行にも当たって、そのシェルごと止まる。止めるのは PID で
- [ ] 本当に Niri でログインして：Super+B（バーを隠す）、ドックの DESK、テーマの切り替えで枠の色が変わる

- [ ] Niri の上のバーの左「列の帯」（SECURED）：札に列が並び、今の列が光る・指でなぞると 1 列ずつ動く・札を押すとその列へ — `shell/NiriStrip.qml`。✓ gpd 2026-12-11：並ぶ・光る・列を移ると追う（試しにリポジトリのシェルで）。無段階には動かせない（Niri に表示の位置を動かす命令が無い。Super + 指で窓をドラッグすると無段階）
- [ ] Wi-Fi の一覧（`shell/WifiPanel.qml`・`theta-theme wifi`・右上の状態 → WI-FI）：鍵のかかった網を押すとパスワードの欄が出て、打てる（Niri・Hyprland の両方で、キーが欄に入るか）・つながる・違うパスワードで「つながりませんでした」。✓ gpd 2026-12-11（Niri）：一覧が出る・同じ名前の電波は 1 行・接続中の網が光る
- [ ] Super + W：Chrome の新しい窓（動いていなければ起動）
- [ ] Super を 1 回だけ押す → スタートメニュー（keyd が F13 に変える）— `modules/system/super-tap.nix`。Super + 文字・Super + マウスで窓を動かすときに START が開かないか

## 9. Hatch のアプリ

- [ ] Theta Music Hatch：NAS につながる・音が出る・MPRIS（バーとメディアキーで操作）・パスワードが鍵束に入る
- [x] `~/.config/theta/hatch.json` の `ui.skin` がテーマに合わせて変わる（SECURED → aurum など）　✓ gpd 2026-12-08（SECURED → aurum）
- [ ] Gemini でアイコンを描き直す（Super+T → ✦ アイコン…）が動く（キーは `~/.config/theta/gemini.key`、600）

## 10. 機種ごと

### MacBook Air 2012（mba）
- [ ] 英数キーで日本語入力が切れ、かなキーで入る
- [ ] 上の段のキーで明るさ・音量。fn を押しながらで F1〜F12
- [ ] 無線 LAN（Broadcom）がつながる。Bluetooth
- [ ] ファンが温度に合わせて回る（mbpfan）。キーボードの明かり
- [ ] ふたを閉じるとスリープ、開くと戻る（画面・無線 LAN・音）
- [ ] 電池の表示。省電力の切り替え（`powerprofilesctl`）
- [ ] 動画の再生が GPU で（`vainfo`）

### GPD Pocket 2（gpd）

- [ ] **Windows 11 と並べて入れる（デュアルブート）**：Windows で C: を縮めて空ける → netinstall で `1) Install next to Windows` → `KEEP`。起動メニューに Theta OS と Windows が出て、どちらも起動する。Windows が回復キーを聞いたら入れる。Windows とで時計がずれない。入れたあと hardware-configuration.nix を push してから毎晩の取り込みが通る — `scripts/install.sh`（THETA_DUALBOOT）・`netinstall/theta-netinstall.sh` の `choose_mode`・`modules/system/base.nix` の `dualBoot`
- [x] 画面とタッチの向きが正しい（逆さなら `transform` を 1 ↔ 3）　✗ GPD Pocket 2：`transform = 1` ではログイン画面・デスクトップが 180° 逆さま（2026-12-08）→ 3 に変えた　✓ GPD Pocket 2 2026-12-08：画面の向きが合い、指で押して反応する（タッチではポインターは動かない）
- [x] 起動の紋章（Plymouth）と文字の画面（TTY）が横向き（`video=eDP-1:panel_orientation=right_side_up`）。前は Linux の機種の見分けが当たらず、90° 傾いて縦のままだった — `hosts/gpd/default.nix`　✗ `video=DSI-1:…` では直らず、90° 傾いたまま。実機の画面の部品は `eDP-1`（`ls /sys/class/drm`：eDP-1・DP-1・HDMI-A-1、1200×1920）で DSI-1 は無い。機種の見分け（DMI）も「Default string」で、ドライバーの記録に向きの行が出ていない → `eDP-1` に直した。rebuild・再起動して確かめる（2026-12-08）
  - ✓ gpd 2026-12-09：起動の紋章が横向き（正しい向き）で出た。カーネルの記録に `cmdline forces connector eDP-1 panel_orientation to 3`。文字の画面（TTY、Ctrl+Alt+F3）も横向きで読める
- [ ] 入れたばかりで一度もログインしていないときも、ログイン画面が SECURED（紋章つき）で出る。前は紋章のない素のログイン画面だった（テーマはログインした後に theta-theme が置くため）— `pkgs/theta-greeter`（firstBoot）
- [ ] 倍率 1.5 で文字の大きさがちょうどよい
- [ ] ふたでスリープ・電池・無線 LAN・Bluetooth
- [ ] 鍵束：ログインしたとき login の鍵束が開く。Chrome を開いてもパスワードを聞かれない
  - ✗ gpd 2026-12-10：Chrome を開くたびに Default_Keyring のパスワードを聞かれる。Chrome が、ログインで開かない別の鍵束（Default_Keyring、`~/.local/share/keyrings/default` がこれを指していた）に入れていた。そのうえ login の鍵束もログインで開いていない（鍵束のパスワードがログインのパスワードと違うらしい）。直し方：パスワードと鍵（seahorse）で login のパスワードをログインのパスワードにそろえ、Default_Keyring の中身を login へ写して login をふだんの鍵束にする（または Default_Keyring を開くとき「ログイン時に自動で開く」に印）
  - 調べたら：23:15 のログインでは鍵束がちゃんと開いていた（`gkr-pam: … unlocked keyring`）。ところが 23:28 に鍵束の係（gnome-keyring-daemon）が D-Bus から起こし直されていて、それは鍵が閉じたまま。そのころに rebuild など何かで最初の係が止まったらしい（原因はまだ）
  - ✓ gpd 2026-12-10：鍵束を作り直した（古いものは `~/.local/share/keyrings.old-20261210`）。`printf <ログインのパスワード> | gnome-keyring-daemon --replace --unlock --components=secrets --daemonize` で新しい login を作り、`keyrings/default` を login に。Chrome を開いてもパスワードを聞かれない。Google のアカウント（GOA）は登録し直し
  - [ ] rebuild のあとも鍵束が開いたままか（`pgrep -a gnome-keyring` の起動時刻と、Chrome を開いて聞かれないか）。閉じるなら、rebuild で係が止まる理由を調べる
- [ ] タッチパネルを払う操作（lisgd）— `modules/system/touch-gestures.nix`・`theta.touchGestures`。rebuild のあと一度ログインし直す（`ls -l /dev/input/theta-touchscreen` があり、`getfacl` で自分に r が付いている。無ければ再起動）
  - Niri：3 本指で左へ払う → 右の列へ・右へ → 左の列へ・上へ → 下のデスクトップ・下へ → 上のデスクトップ・4 本指で上へ → 一覧
  - Hyprland：3 本指で左右 → 隣のデスクトップ
  - 向きが 90° ずれていたら（左右に払って上下が動く）：画面の回転は lisgd が Wayland から読む（270° → `-o 1`）。ずれるなら `-w 1280 -h 800 -o <0〜3>` を足して回転を固定する。指の動きを見るには `lisgd -v -d /dev/input/theta-touchscreen`
  - 3 本指の触れ方が窓の中にも届く（アプリが押されたと受け取る）ことがあるか
  - ✗ gpd 2026-12-10：Niri の画面が 90° 回って縦（論理 800×1280）。Niri はカーネルの `panel_orientation` も自分で足すので、`transform "270"` と合わせて二重に回っていた（`niri msg outputs` が 180°）→ GPD は `theta.panel.niriTransform = 0`。`niri msg output eDP-1 transform normal` で 1280×800 になった
  - ✓ gpd 2026-12-10：Niri で 3 本指・4 本指の払う操作、1 本指で端から払う操作（右端・左端・下端・上端）が動いた。3〜4 本指は小さな画面ではきついので、端から 1 本指をふだん使いに
  - ✗ gpd 2026-12-10：ログインで起こした lisgd が、何も言わずにいなくなっていた（手で起こすと動く）→ 許可が付くまで待つ・止まったら起こし直す・記録を `journalctl --user -t theta-touch-gestures` に出すようにした

### 実機 PC（pc）
- [ ] GPU（NVIDIA なら設定を足す）・画面を 2 つ

### LiveUSB（live）
- [ ] ISO が作れる（頼む文は PROMPT_LOCAL_CLAUDE.md の「LiveUSB を作ってもらうとき」）：`nix build .#live-iso`（VS Code など配布元から落とす物があるので、ネットにつながった PC で）
- [ ] USB から起動して、そのままデスクトップに入る（kiwi / theta）。UEFI・古い BIOS・Mac（option キー）
- [ ] 無線 LAN がつながる
- [ ] netinstall の USB（Releases の `theta-netinstall-x86_64.iso`）で起動すると、tty1 で自動で `theta-netinstall` が始まる。文字が読める大きさ（ter-v24n）。最初の画面の左に紋章（`netinstall/seal.ans`、色つきの █）が崩れずに出る（QEMU では確認済み）。GPD Pocket 2 で文字の画面の向きが合う — `netinstall/`　✗ GPD Pocket 2：USB を挿して起動すると EFI シェルになり、`map -r` → `fs0:` → `\EFI\BOOT\BOOTX64.EFI` と打って起動した。文字の画面は 90° 傾いたまま（起動の紋章と同じ向き）（2026-12-08）
- [ ] netinstall：USB に書いたあと挿し直すと、Windows・Mac で THETA-DATA のドライブが見えて書き込める。そこに置いた theta-wifi.txt で自動でつながる（BIOS・UEFI の起動は QEMU で確認済み）— `netinstall/iso.nix`　✗ Windows 11：Rufus（DD）で書いたあと、THETA-DATA にもどの区画にもドライブ文字が付かない。USB の中身は ISO と同じ。区画 1（ISO 全体・種類 0）と区画 2（EFI）が重なる isohybrid の表を、Windows が読まないため（2026-12-08）
- [x] netinstall：Wi-Fi が番号で並び、選んでパスワードを打つとつながる。`theta-wifi.txt`（別の USB の FAT）があれば自動でつながる。有線・USB テザリングなら飛ばす — `netinstall/theta-netinstall.sh`　✓ GPD Pocket 2 2026-12-08（一覧から選んだ。theta-wifi.txt は未確認）
- [ ] netinstall：機種の一覧に `*`（見当）が付き、GPD Pocket 2・MBA で正しく当たる。JIS の機種では打ったパスワードで入れたあとログインできる（loadkeys jp106）。入れ終わって再起動すると Theta OS が起動する — `hosts/list.tsv`・`scripts/install.sh`（THETA_LANG=en）　✓ GPD Pocket 2 2026-12-08：最後まで入り、再起動で Theta OS が起動した（`*` の当たりははっきり見ていない）
- [x] GitHub Actions の「netinstall ISO」が動き、Releases の「netinstall」に ISO と sha256 が置かれる — `.github/workflows/netinstall-iso.yml`　✓ GitHub Actions 2026-12-08
- [ ] Ventoy の USB：Ventoy を入れた USB に `theta-netinstall-x86_64.iso` をコピーし、Ventoy の画面で選ぶと netinstall が起動する（UEFI・古い BIOS）。インストール先の一覧に Ventoy の USB が出ない（QEMU の BIOS 起動で、起動・追加パックの一覧と印の切り替え・Wi-Fi のファイル・ディスクの一覧まで確認済み） — `netinstall/theta-netinstall.sh`（README「1 本の USB にまとめる」）
- [ ] Ventoy の USB の `theta-wifi.txt` で自動で Wi-Fi につながる（起動中の区画は Ventoy が使っているので、親のディスクからずらして読む `mount_media`）
- [ ] 追加パック：`theta-office2007 export` で USB の `theta-extras/` に office2007.tar.zst ができる。netinstall で `[x]` 付きで並び、番号で外せる。入れ終わった Theta OS で Office 2007 がメニューから起動する（Wine の中身の持ち主が kiwi） — `pkgs/theta-extra/`・`modules/system/windows-apps.nix`
  - ✓ gpd 2026-12-15：512GB（466G）の USB に Ventoy 1.1.12 を GPT で入れた（`-g`）。ISO を置いて sha256 一致、`theta-office2007 export` で office2007.tar.zst（1.4G、zstd -t で壊れていない）ができ、`theta-extra list` に並んだ。theta-wifi.txt も置いた。USB から起動して `[x]` で並ぶ所は、まだ試していない（別の PC で）
- [ ] Ventoy の USB の LiveUSB の ISO：起動 → デスクトップ →「Theta OS をインストール」で、入れる先に Ventoy の USB が出ない・確認の画面に追加パックが印付きで並ぶ・theta-wifi.txt の Wi-Fi に自分でつなぐ・入れ終わると Office がメニューにある — `shell/installer.qml`・`pkgs/theta-installer/media.sh`
- [ ] START の「Theta OS の USB を最新にする」（`theta-usb-update`）：ターミナルの窓で、Ventoy の USB を見つけ、LiveUSB の ISO を作って置き換え、netinstall を新しくし、Office を作り直すか聞く — `pkgs/theta-usb-update/`
  - ✗ README の Ventoy のコマンド：`NIXPKGS_ALLOW_INSECURE=1` だけでは足りず、自由でない部品として止まる → `NIXPKGS_ALLOW_UNFREE=1` も付けるよう直した。`ventoy -i` は y を 2 回聞くので、`!` ではなく自分のターミナルで
- [ ] 軽い USB（`nix build .#live-mini-iso`）が作れ、起動してインストーラーが出て、入れ終わった Theta OS にはアプリが全部ある — `flake.nix` の `live-mini-iso`・`theta.apps`
- [ ] GPD Pocket 2 で LiveUSB を起動すると、デスクトップが横向き・1.5 倍で出る（上下が逆なら `hosts/live/default.nix` の `transform,1` を 3 に）。タッチも合う。インストーラーの機種で「GPD Pocket 2」が選ばれている — `hosts/live/default.nix`・`shell/installer.qml`
- [ ] 起動して 3 秒ほどで「ようこそ」の画面（インストーラー）が真ん中に浮いて出る。「試してみる」で閉じ、START の「Theta OS をインストール」でまた開く — `shell/installer.qml`・`pkgs/theta-installer`・`hosts/live/default.nix`
- [ ] インストーラーのネットワーク：無線 LAN の一覧が出て、選んでパスワードでつながる。つながると緑の点と「次へ」（`nmcli --ask` にパスワードを渡す）
- [ ] 機種の見当が合う（MacBook Air 2012 → mba、VM → その VM、GPD → gpd になるか。GPD は DMI の名前しだいで外れるかも：`cat /sys/class/dmi/id/{sys_vendor,product_name}` を記録）
- [ ] ディスクの一覧に起動中の USB メモリが出ない。内蔵のディスクの今の中身（Windows など）が出る
- [ ] 最後まで入る：進み具合（6 つの段階・部品の数 n / N・最後の数行）が動く。終わったら「再起動」で、USB を抜くと入れた Theta OS が起動し、決めたパスワードで入れる（`/tmp/theta-install.log` に記録）
- [ ] 途中で止まった（ネットが切れたなど）ときに、赤い文字で理由が出て「もう一度」でやり直せる
- [ ] 画面を使わずに入れる道（`curl … install.sh | sudo THETA_HOST=… sh`）も今まで通り動く

## 11. 前から残っているもの（progress/desk.md より）

- [ ] GNOME オンラインアカウントで Google を登録し、メール・カレンダーが読める
- [ ] 声（Super+M）：マイクで聞き取れる・モデルを落とせる
- [ ] 貼り付けて登録で Google 連絡先に保存され、同期される
