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
     pkill -f "qs -p"; THETA_SHELL_DIR=~/theta-os-by-nix/shell theta-theme boot
     （元に戻すときは pkill -f "qs -p"; theta-theme boot）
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
