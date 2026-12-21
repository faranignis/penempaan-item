# Pandai Besi (prototype)

Game 3D low-poly: kamu pandai besi. Tempa senjata dan baju zirah, jual ke pelanggan,
servis barang rusak, lalu berburu bahan dan artefak di hutan. Semua model dibangun dari
kode (kotak/silinder), tidak ada aset pihak lain.

## Cara main
- Kiri layar: joystick. Kanan layar: geser untuk memutar kamera. (PC: WASD, panah kiri/kanan, E aksi, Spasi serang)
- Landasan: tempa dan perbaiki barang. Saat menempa, kamera pindah ke sudut pandang orang pertama (FPS):
  ketuk layar/tombol PALU saat penanda ada di zona emas, 5 pukulan (servis 3 pukulan).
- HUD kiri: nama, level, HP, tombol Toko (beli bahan) dan Tas, lalu daftar bahan.
- Meja: pelanggan yang mau beli (butuh jenis + kualitas minimal) atau minta servis.
- Kasur: tidur untuk hari baru dan pelanggan baru. Simpan otomatis.
- Gerbang Hutan: berburu. Senjata buatanmu dipakai otomatis dan durabilitasnya turun.
- Artefak dari monster datang dalam kondisi rusak. Perbaiki di landasan, lalu jual mahal
  atau pakai sebagai inti tempa (kualitas +8, nilai x1.6).
- Naik level pandai besi untuk membuka resep baru.

## Build APK (tanpa PC)
1. Buat repo GitHub baru, upload semua isi folder ini (termasuk folder `.github`).
2. Buka tab Actions, jalankan workflow "Build APK" (atau otomatis setelah push ke main).
3. Selesai (±5-10 menit): buka run-nya, unduh artifact `pandai-besi-apk`, ekstrak, instal `pandai_besi.apk`.
   APK ditandatangani debug key, jadi bisa langsung diinstal tanpa Play Store.

## Build di PC
Buka folder ini di Godot 4.3, Project > Export > Android, atau jalankan
`godot --headless --export-debug "Android" build/pandai_besi.apk`.

## Struktur
- `scripts/game_state.gd`: ekonomi, resep, pelanggan, simpan/muat (autoload `GS`)
- `scripts/main.gd`: dunia desa + bengkel + hutan, interaksi
- `scripts/player.gd`, `scripts/monster.gd`: karakter dan musuh
- `scripts/ui.gd`, `scripts/touch_controls.gd`: HUD, panel, minigame, kontrol sentuh
- `scripts/builder.gd`: pembuat model low-poly
