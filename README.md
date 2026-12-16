# Claude Gateway Status Tray

Aplikasi kecil untuk Windows dan macOS yang menampilkan ikon di system tray
(Windows) atau menu bar (macOS), menunjukkan Claude Code sedang memakai akun
**Kantor** ("K") atau **Personal** ("P"). Di Windows ikonnya berwarna (kuning dan
hijau, klik kanan untuk berpindah); di macOS hanya huruf yang mengikuti warna menu
bar sistem (klik untuk berpindah). Petunjuk Windows ada di bawah, petunjuk macOS di
bagian [macOS](#macos).

> **Catatan:** Ini proyek pribadi yang dibuat untuk kebutuhan saya sendiri.
> Dibagikan apa adanya, tanpa dukungan atau jaminan. Silakan dipakai atau
> dimodifikasi sesuka Anda.

## Pemakaian

- Klik kanan ikon di tray, lalu pilih profil.
- Atau lewat terminal:

```powershell
claude-switch-kantor
claude-switch-personal
```

## Pasang

1. Salin `env-profiles.example.json` ke `~/.claude/env-profiles.json`, lalu isi
   dengan data Anda sendiri.
2. Tambahkan satu baris ke PowerShell profile (`$PROFILE`) agar perintah terminal tersedia:
   `. "D:\path\ke\taskbar-claude-status\profile-functions.ps1"`
3. Jalankan `build.ps1` untuk membuat `.exe`.
4. Jalankan `install-startup-shortcut.ps1` agar ikon otomatis muncul saat login.

## macOS

Versi macOS ada di folder `mac/`: satu file Swift (`main.swift`) tanpa dependensi.
Perlu Xcode Command Line Tools (`xcode-select --install`) dan macOS 13 ke atas.

```bash
./mac/build.sh
```

Skrip itu akan:

- membangun dan memasang `~/Applications/ClaudeGatewayTray.app` (ikon di menu bar,
  tanpa ikon Dock);
- membuat perintah terminal `~/.local/bin/claude-switch-kantor` dan
  `claude-switch-personal` (pastikan `~/.local/bin` ada di `PATH`);
- membuat `~/.claude/env-profiles.json` dari template jika belum ada (izin 0600).
  Isi `ANTHROPIC_AUTH_TOKEN` profil `kantor` dulu. Selama masih placeholder, switch
  ke Kantor ditolak dan `settings.json` tidak disentuh.

Lalu buka aplikasinya (`open ~/Applications/ClaudeGatewayTray.app`) dan klik
ikon **K** / **P** di menu bar untuk berpindah. Menu juga punya pintasan ke
`env-profiles.json` dan log, serta **Buka saat login** agar ikon otomatis muncul
setelah restart (tidak aktif secara default).

Perilaku sama dengan versi Windows (lihat bagian Perilaku). Bedanya, sinkron Hermes
belum tersedia di macOS, dan `settings.json` dibuat otomatis jika belum ada. Mulai
ulang Claude Code setelah berpindah profil.

### Claude Desktop (macOS)

Klik **Kantor** / **Personal** di menu bar juga memindahkan aplikasi Claude Desktop,
asalkan gateway sudah pernah dipasang sekali lewat **Developer → Configure
Third-Party Inference**. Tray meminta konfirmasi, menutup Claude, mengubah
`deploymentMode` (`3p` / `1p`) di
`~/Library/Application Support/Claude-3p/claude_desktop_config.json` (backup `.bak`),
lalu membukanya lagi. Perintah terminal `claude-switch-*` tidak menyentuh desktop.

Cara ini tidak resmi dan bisa berhenti bekerja setelah Claude Desktop update. Kalau
itu terjadi, pilih mode di layar masuk Claude.

## Sinkron ke Hermes Agent (opsional, eksperimental)

Secara default switcher hanya mengubah `~/.claude/settings.json` (dibaca Claude
Code). Hermes Agent tidak membaca file itu. Agar Hermes ikut berpindah, tambahkan
di `env-profiles.json`:

```json
"_options": { "syncHermes": true }
```

Saat switch ke `kantor`, Hermes diatur ke `model.provider: custom` +
`api_mode: anthropic_messages` + `model.base_url` gateway (lewat `hermes config
set`), dan token ditulis ke `.env` Hermes sebagai `<VENDOR>_API_KEY` yang
diturunkan dari host (mis. `gateway.contoh.com` menjadi `CONTOH_API_KEY`). Saat switch
ke `personal`, base_url dan kunci gateway dihapus dan provider kembali ke
`anthropic` (login default).

Kenapa bukan `ANTHROPIC_TOKEN`: dengan provider `anthropic` + `ANTHROPIC_TOKEN`,
request ke gateway ditolak 401 saat diuji. Jalur `custom` sudah diuji
end-to-end. Opsi lain: `hermesTokenVar`, `hermesHome`, `hermesPersonalProvider`.

**Sesi Hermes yang sudah berjalan tidak ikut berpindah** (sudah diuji): Hermes membaca
provider saat sesi dimulai, jadi sesi lama tetap memakai akun/gateway sebelumnya
dan biayanya tetap ke sana. Mulai sesi baru setelah switch.

## Perilaku

- `settings.json` ditulis atomik dan backup disimpan di `settings.json.bak`.
- Hanya key `env` yang dikelola profil yang diubah; key env lain tetap.
- Gagal switch (file hilang, JSON rusak) tampil sebagai notifikasi, dan dicatat
  di `~/.claude/gateway-switch.log` (tanpa token).
- Hanya satu instance tray yang berjalan.

## Keamanan

Jangan commit file yang berisi token asli. Repo ini hanya menyertakan template
tanpa data rahasia.
