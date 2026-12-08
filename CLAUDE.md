# Theta OS（このリポジトリ）での決まりごと

NixOS の flake。Hyprland（と 2 つめのセッションの Niri）＋ Quickshell のシェル（`shell/`）＋ テーマの道具 `theta-theme`（`pkgs/theta-theme/theta_theme.py`）。説明は `README.md`。

## 返事・書き方
- 返事は日本語で、短く。README・コメントも日本語（やさしい言葉）
- コミットのメッセージは英語でよい。モデル名をリポジトリの中身（コミット・コメント・文書）に書かない

## 秘密
- API キー・パスワード・トークンをリポジトリに書かない。Gemini のキーは `~/.config/theta/gemini.key`（600）、場所は `~/.config/theta/location.json`、NAS のパスワードは鍵束
- 利用者の個人の情報を外のサービスに送らない

## 実機で確かめること
- クラウドでは Hyprland・Niri・GPU・音・トラックパッドが動かない。**新しい機能を足して、実機でしか確かめられない所が残ったら、`docs/HARDWARE_CHECK.md` の該当する節に `- [ ]` で足す**（何を・どうやって・関係するファイル）
- 実機で確かめるときの進め方と頼む文は `docs/PROMPT_LOCAL_CLAUDE.md`。確かめた結果は HARDWARE_CHECK に `✓ <機種> 日付`・`✗ <機種>：…` で残す

## 変更と反映
- main は各 PC が毎晩自動で取り込む（`modules/system/auto-upgrade.nix`）。ほかの機種に効く変更は、全ホストの評価が通ることを確かめてから
  - `for h in vbox vmware hyperv utm gpd mba pc live; do nix eval .#nixosConfigurations.theta-$h.config.system.build.toplevel.drvPath; done`
- 機種だけの設定は `hosts/<機種>/`。機種を足したら `hosts/list.tsv`（netinstall の USB が読む一覧）と flake の `nixosConfigurations` にも足す。手元で反映は `rebuild`（= `nh os switch -H $(cat /etc/theta-host)`）
- main への自動 push を行う CI は作らない（作るなら先に聞く）

## Theta Hatch シリーズとの関係
- Hatch のアプリの Linux 版は `pkgs/theta-<名前>-hatch`（Releases の tar.gz を包む）。版上げは `scripts/update-hatch.sh`
- アプリ側の決まりは Theta.Hatch.Series の `spec/THETA_LINUX_SPEC.md`（§9 シェル統合）。進み具合は Theta.Hatch.Series の `progress/desk.md` だけに書く（ほかのアプリの progress は触らない）
