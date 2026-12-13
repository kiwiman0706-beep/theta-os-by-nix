Theta OS netinstall - THETA-DATA

This small drive is part of the netinstall USB stick. You can write to it.

Wi-Fi: make a file named theta-wifi.txt here (copy theta-wifi.example.txt).
One network per line: SSID, a Tab or a comma, then the password.
The installer connects to the first one it can see.

このドライブは netinstall の USB の一部で、書き込めます。
Wi-Fi：ここに theta-wifi.txt を作ると、インストーラーが自動でつなぎます
（theta-wifi.example.txt をコピーして名前を変える）。
1 行に 1 つ：SSID、タブかカンマ、パスワード。見つかった最初のものにつなぎます。
パスワードが書いてあるので、使い終わったら消すと安心です。

Big USB stick? Use Ventoy instead: copy the netinstall ISO onto a Ventoy USB.
Put extra app packs (theta-extra export) in theta-extras/ on it; the installer
lets you pick them with checkboxes.
大きい USB なら Ventoy に ISO を置くだけでも使えます（README「1 本の USB にまとめる」）。
