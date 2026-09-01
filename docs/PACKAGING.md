# Packaging

## Linux desktop
```bash
cd app
flutter build linux --release
# bundle at build/linux/x64/release/bundle/
# deb via fpm
fpm -s dir -t deb -n second-brain -v 0.1.0 --prefix /opt/second-brain build/linux/x64/release/bundle/=/
```
`linux/CMakeLists.txt` already sets `BINARY_NAME=second_brain`. Add `.desktop` in `app/linux/` if needed.

## Server
```bash
cargo build --release -p second-brain-server
# binary at server/target/release/second-brain-server
sudo cp server/target/release/second-brain-server /usr/local/bin/
# systemd
cat > /etc/systemd/system/second-brain.service <<'EOF'
[Unit]
Description=Second Brain sync hub
After=network.target
[Service]
ExecStart=/usr/local/bin/second-brain-server --vault /home/$USER/SecondBrain --port 2718
Environment=SYNC_TOKEN=change-me
Restart=always
[Install]
WantedBy=multi-user.target
EOF
systemctl enable --now second-brain
# docker-compose
# see server/docker-compose.yml
```

## Android (phone + tablet — Samsung Notes-grade)
```bash
cd app
flutter build apk --release
# output build/app/outputs/flutter-apk/app-release.apk
# bundle for Play: flutter build appbundle --release
# sign via keystore if publishing (see android/key.properties)
```
- Edge-to-edge One UI: `main.dart` sets `SystemUiMode.edgeToEdge` + transparent nav/status; scaffolds use `SafeArea(top:false)` + `viewInsets` — gesture nav never overlaps FAB/nav.
- Responsive: verified on 360dp phone, 600dp tablet portrait, 840dp tablet landscape + foldable inner. Test with `flutter run -d emulator` and resize.
- Ink: release PNGs ≥840w (auto-upscale in `ink_canvas.dart:exportInkPng`) — ML Kit OCR quality preserved even for phone-sized pages.

## Notes
- Vault location `~/SecondBrain` seeded from repo `vault/` on first run if empty.
- DB at `.secondbrain/db.sqlite` (drift WAL).
- Git auto-commit toggled in Settings → Vault.
