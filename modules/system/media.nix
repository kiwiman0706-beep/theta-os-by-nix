{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    ffmpeg
    imagemagick
    (tesseract.override { enableLanguages = [ "eng" "jpn" "jpn_vert" ]; })
    yt-dlp
    jq
    handbrake
    mpv
    imv
    loupe        # 画像ビューア（GTK4。ふだん画像を開くのはこれ）
    papers       # PDF ビューア（GTK4。GNOME の新しい文書ビューア）
    satty        # スクリーンショットに書き込む（Print キー）
    poppler-utils # Yazi で PDF のプレビュー
    # ── ファイルは見れてなんぼ：開く・のぞく・ちょっと直す
    decibels      # 音のファイルを開く（GTK4。波形つき）
    foliate       # 電子書籍（EPUB・MOBI・FB2）を読む
    pinta         # 画像のかんたんな編集（切り抜き・大きさ・文字・塗り）。写真の回転・切り抜きだけなら Loupe でも
    pdfarranger   # PDF のページを並べ替え・回転・削除・結合・分割
    video-trimmer # 動画の前後を切る（画質を落とさない）
    audacity      # 音の編集（切る・つなぐ・音量）
    libreoffice   # Office のファイルを開く・直す（ARM でも動く）。Sushi のプレビューと縮小表示にも使う
  ];
}
