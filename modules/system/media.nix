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
  ];
}
