# Claude Gateway Status Tray

Pindah antara akun Claude **Kantor** (gateway) dan **Personal** dengan sekali klik, di
**Windows** dan **macOS**. Ikon **K** / **P** menunjukkan profil yang aktif.

| | Windows | macOS |
| --- | --- | --- |
| Lokasi ikon | System tray | Menu bar |
| Claude Code (terminal) | ✅ | ✅ |
| Claude Desktop | ❌ | ✅ (tidak resmi) |
| Hermes Agent | ✅ (eksperimental) | ❌ |

> Proyek pribadi, dibagikan apa adanya tanpa dukungan atau jaminan.

## Pasang di Windows

1. Salin `env-profiles.example.json` ke `~/.claude/env-profiles.json`, lalu isi datamu.
2. Tambahkan baris ini ke PowerShell profile (`$PROFILE`):
   `. "D:\path\ke\taskbar-claude-status\profile-functions.ps1"`
3. Jalankan `build.ps1` untuk membuat `.exe`.
4. Jalankan `install-startup-shortcut.ps1` agar ikon muncul saat login.

## Pasang di macOS

Butuh macOS 13+ dan Xcode Command Line Tools (`xcode-select --install`).

1. Jalankan `./mac/build.sh`.
2. Isi `ANTHROPIC_AUTH_TOKEN` profil `kantor` di `~/.claude/env-profiles.json`.
3. Jalankan `open ~/Applications/ClaudeGatewayTray.app`.

Agar ikon muncul saat login, centang **Buka saat login** di menu.
Pastikan `~/.local/bin` ada di `PATH` supaya perintah terminal bisa dipakai.

## Cara pakai

Klik ikon (di Windows: klik kanan), lalu pilih profil. Atau lewat terminal:

```bash
claude-switch-kantor
claude-switch-personal
```

Setelah pindah, mulai ulang Claude Code.

## Claude Desktop (khusus macOS)

**Persiapan, cukup sekali:** pasang gateway di Claude Desktop lewat
**Developer → Configure Third-Party Inference**.

Setelah itu, pilihan di menu bar juga memindahkan Claude Desktop. Aplikasinya akan
di-restart setelah kamu konfirmasi. Perintah terminal tidak memengaruhi Claude Desktop.

> ⚠️ Cara ini tidak resmi: tray mengubah `deploymentMode` di
> `~/Library/Application Support/Claude-3p/claude_desktop_config.json`. Jika berhenti
> bekerja setelah Claude di-update, pilih mode di layar masuk Claude.

## Hermes Agent (khusus Windows, opsional)

Agar Hermes ikut berpindah, tambahkan di `env-profiles.json`:

```json
"_options": { "syncHermes": true }
```

- **Kantor:** Hermes memakai provider `custom` dengan alamat gateway. Token ditulis ke
  `.env` Hermes sebagai `<VENDOR>_API_KEY` (contoh: `gateway.contoh.com` menjadi
  `CONTOH_API_KEY`).
- **Personal:** pengaturan gateway dihapus, provider kembali ke `anthropic`.
- Opsi lain: `hermesTokenVar`, `hermesHome`, `hermesPersonalProvider`.

⚠️ Sesi Hermes yang sedang berjalan **tidak ikut pindah** dan biayanya tetap ke akun
lama. Mulai sesi baru setelah pindah.

## Yang perlu diketahui

- Hanya key `env` milik profil yang diubah di `~/.claude/settings.json`. Backup-nya ada
  di `settings.json.bak`.
- Jika gagal pindah, muncul notifikasi dan dicatat di `~/.claude/gateway-switch.log`
  (tanpa token).
- Jangan commit file yang berisi token asli.
