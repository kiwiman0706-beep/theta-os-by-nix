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
  ];
}
