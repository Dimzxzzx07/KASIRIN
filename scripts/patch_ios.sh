#!/usr/bin/env bash
# Adds camera / FaceID / Bluetooth usage descriptions to the iOS Info.plist
# after `flutter create --platforms=ios .` regenerates the platform folder.
set -euo pipefail

PL="ios/Runner/Info.plist"
[ -f "$PL" ] || { echo "Info.plist not found"; exit 0; }

add_key() {
  /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$PL" 2>/dev/null || true
}

add_key NSCameraUsageDescription "KASIRIN membutuhkan kamera untuk memindai barcode produk (product barcode scanning)."
add_key NSFaceIDUsageDescription "KASIRIN menggunakan Face ID untuk membuka kunci aplikasi (app lock)."
add_key NSBluetoothAlwaysUsageDescription "KASIRIN menggunakan Bluetooth untuk mencetak struk ke printer thermal."
add_key NSPhotoLibraryUsageDescription "KASIRIN dapat menyimpan foto produk."

echo "iOS Info.plist patched."
