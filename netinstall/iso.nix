# netinstall の ISO の後ろに、書き込める小さな区画（FAT・32MB・名前 THETA-DATA）を足す
#   USB に書いたあとも、Windows・Mac からふつうのドライブとして見えるので、theta-wifi.txt を置ける
#   起動のしかた（BIOS・UEFI）はそのまま（xorriso の replay で元の起動の設定を引き継ぐ）
{ runCommand, xorriso, dosfstools, mtools, iso }:
runCommand "theta-netinstall-x86_64.iso" { nativeBuildInputs = [ xorriso dosfstools mtools ]; } ''
  src=$(echo ${iso}/iso/*.iso)
  mkdir -p $out/iso
  mkfs.vfat -C -n THETA-DATA data.img 32768 >/dev/null
  cp ${./data/README.txt} README.txt
  cp ${./data/theta-wifi.example.txt} theta-wifi.example.txt
  mcopy -i data.img README.txt theta-wifi.example.txt ::
  xorriso -indev "$src" -outdev $out/iso/theta-netinstall-x86_64.iso \
    -boot_image any replay -append_partition 3 0x0c data.img -commit
''
