# 実機のローカルの Claude Code に頼むときの文

Theta OS を入れた実機で、ターミナル（Super + Enter）を開いて、次を順に打ちます。

```sh
cd ~/theta-os-by-nix
git pull
claude
```

`claude` が開いたら、下の枠の中をそのまま貼ります（`<機種>` は `mba`・`gpd`・`pc` などに、`<範囲>` は「全部」か「3 と 4」のように）。
このリポジトリの `CLAUDE.md`（決まりごと）は、Claude が自分で読みます。

---

```
この PC は Theta OS（このリポジトリの NixOS）を入れた実機です。機種は <機種> です。
docs/HARDWARE_CHECK.md の「実機で確かめること」の <範囲> を、上から順に確かめて、必要なら直してください。

進め方：
1. まず CLAUDE.md と docs/HARDWARE_CHECK.md を読み、確かめる項目の一覧と、それぞれをどう確かめるか（あなたが自分で見られるか、私が目で見て答える必要があるか）を短く示してから始める
2. あなたが自分で確かめられるもの（コマンドの結果・ログ・設定の中身・スクリーンショット）は、自分で確かめる
   - 画面：grim で撮って画像を見る（例：grim /tmp/s.png）。範囲は grim -g "x,y wxh"
   - Hyprland：hyprctl clients / monitors / layers / getoption、hyprctl rollinglog
   - シェル（Quickshell）のログ：qs log -p "$(theta-theme shell-dir)" -t 200
   - シェルを操作：qs ipc -p "$(theta-theme shell-dir)" call theta <overview|stage|start|search|tab id>
   - Niri：niri msg windows / outputs / workspaces
   - 音：wpctl status、playerctl -l、playerctl metadata
   - 起動：journalctl -b -u greetd、systemd-analyze、journalctl --user -b
3. 目で見ないと分からないもの（動き・見た目・キーの手ざわり・トラックパッド・音）は、何をどう操作して、何を見ればよいかを 1 つずつ私に聞く。まとめて 10 個聞かない
4. だめだったら、原因を調べて直す案を出す。直すのは私が「いい」と言ってから
   - 直したら rebuild（nh os switch -H $(cat /etc/theta-host)）して、もう一度確かめる
   - シェル（shell/*.qml）だけの直しは、rebuild の前に、手元のフォルダから試せる：
     pkill -f "^/nix/store/[^ ]*/bin/quickshell -p"; THETA_SHELL_DIR=~/theta-os-by-nix/shell theta-theme boot
     （元に戻すときは pkill -f "^/nix/store/[^ ]*/bin/quickshell -p"; theta-theme boot）
     **試し終わったら必ず戻す**。戻さないと Super+Tab・Super+S などが効かないまま（theta-theme はストアのシェルへ送るため）
5. 確かめた項目は docs/HARDWARE_CHECK.md の [ ] を [x] にし、後ろに「✓ <機種> 日付」を書く。だめだったものは下に「✗ <機種>：何が起きたか」と、直したならその内容を書く
6. 区切りのよい所で、変更をまとめて commit する。push は、どこまで確かめたかを私に見せて、私が「push して」と言ってから main へ
   （main は毎晩ほかの PC にも自動で入るので、この機種だけの直しは hosts/<機種>/ に書く）

守ること：
- API キー・パスワード・トークンはリポジトリに書かない（Gemini のキーは ~/.config/theta/gemini.key、場所は ~/.config/theta/location.json、NAS のパスワードは鍵束）
- ほかの PC にも効く変更（modules/・shell/・pkgs/）は、ほかの機種で困らないかを考えてから
- 返事は日本語で、短く
```

---

## 確かめたあと

- 結果は `docs/HARDWARE_CHECK.md` に残るので、クラウドのセッションに「HARDWARE_CHECK の ✗ を直して」と頼むこともできます
- 新しい機能を足したセッションは、確かめられなかったものを `docs/HARDWARE_CHECK.md` に足していきます

---

## LiveUSB を作ってもらうとき

Nix が入った x86_64 の Linux（Theta OS の実機・VM など）で `claude` を開き、下の枠の中を貼ります。どのフォルダで開いてもかまいません（リポジトリの場所は文の中に書いてあり、なければ clone します）。
Mac・Windows の Claude に貼った場合は、作れる場所（VM など）を案内するところから始めます。
ISO は 1 つで、どの PC（GPD Pocket 2・MacBook Air・ふつうの PC）にも共通です。
入れるだけなら、アプリを抜いた軽い ISO（`nix build .#live-mini-iso`、`theta-os-installer-….iso`）でもよく、入れ終わった Theta OS は同じです。文の中の `.#live-iso` を `.#live-mini-iso` に替えて貼ります。

```
Theta OS の LiveUSB を作りたいです。ISO を作って、USB メモリに書き込むところまで手伝ってください。
リポジトリは https://github.com/kiwiman0706-beep/theta-os-by-nix （公開）。今いるフォルダがそれでなければ、~/theta-os-by-nix にあるか見て、なければ git clone してそこで作業する（Mac・Windows でも、読むために clone してよい）。

進め方：
1. まず CLAUDE.md と README.md の「LiveUSB で試す」、hosts/live/default.nix を読む
2. この PC で作れるかを自分で確かめて、短く報告する
   - uname -m が x86_64 か、nix が使えるか（nix --version）、flakes が有効か
   - 空きが 30 GB ほどあるか（df -h /nix /tmp）、ネットにつながるか
   - 作れない（Mac・Windows・ARM・Nix なし）なら、作れる場所（Theta OS の VM・WSL に Nix など）と手順を示して止まる
3. ISO を作る：このリポジトリの中で nix build .#live-iso -L（30 分〜1 時間）
   - 失敗したらログから原因を調べ、直す案を出す。リポジトリを直すのは私が「いい」と言ってから
   - できたら ls -lh result/iso/ と sha256sum を見せる
4. USB メモリに書き込む（中身は全部消える）
   - lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS で、挿す前と挿した後を比べて、USB メモリ（TRAN が usb）を見つける
   - 書き込む先（/dev/sdX など）と、その大きさ・名前を私に見せ、私が「その USB で書いて」と言うまで書かない
   - 内蔵ディスク（nvme・TRAN が sata/nvme）や、/ や /home がある所には、何があっても書かない
   - マウントされていたら外してから：sudo dd if=result/iso/<ISO> of=/dev/sdX bs=4M status=progress oflag=sync conv=fsync
   - 書いたら sync して、lsblk で THETA_OS_LIVE のラベルが見えるか確かめる
5. 起動のしかた（起動キー・セキュアブートを切る・ユーザー kiwi／パスワード theta）を短く案内する
6. 試した結果は docs/HARDWARE_CHECK.md の「LiveUSB（live）」に、[x] と「✓ <どの PC で> 日付」、だめなら「✗ …」で残す。commit はしてよい。push は私が「push して」と言ってから

守ること：
- API キー・パスワード・トークンはリポジトリに書かない
- 返事は日本語で、短く
```

## 軽量版の USB（アプリ抜きのインストーラー）を作ってもらうとき

`live-mini-iso`：LiveUSB からアプリ（ブラウザ・開発・Office・1Password・Wine など）を抜いた、入れるための ISO。起動すると LiveUSB と同じ絵の画面のインストーラーが出ます。アプリは入れるときにネットから取ってくるので、入れ終わった Theta OS は同じです。
Releases には置いていないので、Nix が入った x86_64 の Linux（Theta OS の実機・VM など）で作ります。**ISO は 4.2GB ほどあるので、USB は 8GB 以上**（4GB の USB なら下の netinstall）。下の枠の中を貼ります。

```
Theta OS の軽量版のインストール用 USB（アプリ抜きの ISO：live-mini-iso）を作りたいです。ISO を作って、USB メモリに書き込むところまで手伝ってください。
リポジトリは https://github.com/kiwiman0706-beep/theta-os-by-nix （公開）。今いるフォルダがそれでなければ、~/theta-os-by-nix にあるか見て、なければ git clone してそこで作業する（git pull で最新にしてから）。

進め方：
1. まず CLAUDE.md と README.md の「LiveUSB で試す」、hosts/live/default.nix、flake.nix の live-mini-iso を読む
2. この PC で作れるかを自分で確かめて、短く報告する
   - uname -m が x86_64 か、nix が使えるか（nix --version）、flakes が有効か
   - 空きが 20 GB ほどあるか（df -h /nix /tmp）、ネットにつながるか
   - 作れない（Mac・Windows・ARM・Nix なし）なら、作れる場所（Theta OS の VM・WSL に Nix など）と手順を示して止まる
3. ISO を作る：リポジトリの中で nix build .#live-mini-iso -L
   - 失敗したらログから原因を調べ、直す案を出す。リポジトリを直すのは私が「いい」と言ってから
   - できたら ls -lh result/iso/（theta-os-installer-….iso）と sha256sum を見せ、何 GB の USB に入るか言う
4. USB メモリに書き込む（中身は全部消える）
   - lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS で、挿す前と挿した後を比べて、USB メモリ（TRAN が usb）を見つける
   - 書き込む先（/dev/sdX など）と、その大きさ・名前を私に見せ、私が「その USB で書いて」と言うまで書かない
   - 内蔵ディスク（nvme・TRAN が sata/nvme）や、/ や /home がある所には、何があっても書かない
   - マウントされていたら外してから：sudo dd if=result/iso/<ISO> of=/dev/sdX bs=4M status=progress oflag=sync conv=fsync
   - 書いたら sync して、lsblk で THETA_OS_LIVE のラベルが見えるか確かめる
5. 使い方を短く案内する：USB を挿して電源を入れ、起動するものを選ぶキー（GPD Pocket 2 は Fn + F7、Mac は option、ほかは F12・F11・Esc など）、セキュアブートは切る。起動したらインストーラーで Wi-Fi（または有線）につないでから入れる（アプリはその時にネットから取ってくる）。ユーザー kiwi／パスワード theta
6. 試した結果は docs/HARDWARE_CHECK.md の「LiveUSB（live）」に、[x] と「✓ <どの PC で> 日付」、だめなら「✗ …」で残す。commit はしてよい。push は私が「push して」と言ってから

守ること：
- API キー・パスワード・トークンはリポジトリに書かない
- 返事は日本語で、短く
```

## 小さい USB（4GB）で入れてもらうとき（netinstall）

netinstall の ISO（NixOS 公式の最小 ISO ＋ `theta-netinstall`。1.5GB ほど）を落として USB に書きます。設定とアプリはインストールのときにネットから取ってきます。どの機種にも使えます（機種は起動したあと画面で選ぶ）。
Mac・Windows・Linux どこの Claude に頼んでもかまいません。下の枠の中を貼ります。

```
Theta OS を入れるための netinstall の USB を作りたいです（手元の USB は 4GB）。ISO を落として USB に書き込むところまで手伝ってください。
リポジトリは https://github.com/kiwiman0706-beep/theta-os-by-nix （公開）。README.md の「小さい USB で入れる（netinstall）」を読んでから進める（読むために clone してよい）。

進め方：
1. この PC の OS（Mac・Windows・Linux）を確かめて、短く報告する
2. ISO を落とす：https://github.com/kiwiman0706-beep/theta-os-by-nix/releases/tag/netinstall の theta-netinstall-x86_64.iso と .sha256
   - sha256 を照合して、合っていることを見せる。大きさが 4GB に入るか確かめる
   - Releases に無ければ、Nix の入った x86_64 の Linux なら nix build .#netinstall-iso で作る。作れない環境なら、そう言って止まる
3. USB メモリに書き込む（中身は全部消える）
   - 書き込む先の USB（名前・大きさ）を私に見せ、私が「その USB で書いて」と言うまで書かない
   - 内蔵ディスクには、何があっても書かない
   - Windows：Rufus で「DD イメージ」モード（または balenaEtcher）
   - Mac：diskutil list で確かめ、diskutil unmountDisk → sudo dd if=<ISO> of=/dev/rdiskN bs=4m
   - Linux：lsblk で確かめ、sudo dd if=<ISO> of=/dev/sdX bs=4M status=progress oflag=sync conv=fsync
4. 書いたあと USB を挿し直すと、THETA-DATA という小さなドライブが見えるはず。私が望めば、そこに theta-wifi.txt を作る手順を案内する（1 行に「SSID,パスワード」。中の theta-wifi.example.txt をコピーして名前を変える）。パスワードはこの会話やリポジトリには書かず、私が自分でファイルに打つ
5. 起動のしかたを短くまとめる：USB を挿して電源を入れ、起動するものを選ぶキー（GPD Pocket 2 は Fn + F7、Mac は option、ほかは F12・F11・Esc など）→ 画面の案内どおり（Wi-Fi → 機種 → ディスク → パスワード → ERASE と打つ）

守ること：
- API キー・パスワード・トークンはリポジトリに書かない
- 返事は日本語で、短く
```

## 1 本の USB にまとめてもらうとき（Ventoy：インストーラー＋Office など＋自分のファイル）

大きい USB（64GB・128GB など）に Ventoy を入れ、netinstall の ISO と追加パック（Office 2007 など）を置きます。Office を入れてある Theta OS の PC（GPD Pocket 2 など）の Claude に、下の枠の中を貼ります。

```
128GB の USB メモリを、Theta OS のインストーラー＋追加パック（Wine の Office 2007 など）＋自分のファイル置き場にしたいです（Ventoy を使う）。
リポジトリは ~/theta-os-by-nix。README.md の「1 本の USB にまとめる（Ventoy…）」を読んでから進める。

進め方：
1. cd ~/theta-os-by-nix && git pull && rebuild。theta-extra と theta-office2007 export が使えるか確かめる（theta-extra help）
2. USB を挿して、lsblk で名前・大きさ・中身を見せる。中身を退避したいか私に聞き、要るなら退避先を決めてコピーする
3. Ventoy を入れる（USB の中身は全部消える）
   - 書き込む先（/dev/sdX・大きさ・型番）を私に見せ、私が「その USB で入れて」と言うまで入れない。内蔵の eMMC・ディスクには何があっても入れない
   - NIXPKGS_ALLOW_INSECURE=1 nix shell --impure nixpkgs#ventoy -c sudo ventoy -i -g /dev/sdX（-g は GPT。古い BIOS の PC でも起動できる）
   - 挿し直すと Ventoy（exFAT）というドライブが見える。マウントされた場所を確かめる
4. インストーラーを置く：https://github.com/kiwiman0706-beep/theta-os-by-nix/releases/tag/netinstall の theta-netinstall-x86_64.iso と .sha256 を落とし、sha256 を照合してから Ventoy のドライブの一番上にコピー（DD はしない）
5. Office 2007 を追加パックにする：theta-office2007 export（USB の theta-extras/ に office2007.tar.zst と office2007.txt ができる）。大きさを報告する
   - 他にも入れたいソフトがあるか私に聞く。あれば theta-extra export ID "Name" "Description" <ホームからのパス>... で同じように（名前と説明は英語。インストーラーの文字の画面は日本語が出ない）
   - theta-extra list で並ぶことを確かめる
6. 私が望めば theta-wifi.txt を Ventoy のドライブの一番上に置く手順を案内する（1 行に「SSID,パスワード」）。パスワードは私が自分で打ち、この会話やリポジトリには書かない
7. 安全に外す（sync → udisksctl unmount → power-off）。できた USB の中身の一覧と、残りの空きを報告
8. 可能なら別の PC か VM で、Ventoy の画面 → theta-netinstall-x86_64.iso → 追加パックが [x] で並ぶ所まで試す（入れるまではしなくてよい）。結果を docs/HARDWARE_CHECK.md の「LiveUSB（live）」の Ventoy・追加パックの項目に ✓ / ✗ で書き、commit → push（git pull --rebase してから）

守ること：
- Office の本体・プロダクトキー・Wine の中身・tar.zst は、絶対に git に入れない・GitHub に上げない（USB と手元だけ）。commit 前に git status で確かめる
- API キー・パスワード・トークンはリポジトリに書かない
- 返事は日本語で、短く
```
