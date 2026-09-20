# Blameless Postmortem - Insiden Kegagalan Deployment Manual

## Ringkasan Insiden
Pada JOB 2, tim Operations gagal menjalankan aplikasi yang diserahkan
Developer karena artefak serah-terima tidak lengkap. Kegagalan tidak
disebabkan oleh kelalaian individu, melainkan oleh cacat pada desain
sistem serah-terima manual.

## Kronologi (timeline)
- 13:55  Ops menerima artefak (src/ + HANDOVER.md, TANPA requirements.txt)
- 13:55  Error #1: ModuleNotFoundError: No module named 'flask'
- 13:56  Error #2: externally-managed-environment saat coba pip install
- 13:57  Error #3: requirements.txt tidak ditemukan di paket serah-terima
- 13:58  Error #4: Versi Flask berbeda (Dev pakai 3.0.3, Ops install 3.1.3)
- 14:00  Aplikasi berhasil dijalankan setelah membuat venv dan install manual
- Total Lead Time: 5 menit
- Total kegagalan: 4

## Dampak
- Waktu terbuang: 5 menit untuk 1 deployment (vs 1 menit dengan otomasi)
- Jumlah kegagalan: 4 error berturut-turut
- Komunikasi Dev-Ops terhalang: Ops tidak boleh bertanya lisan
- Informasi kritis yang absen dari HANDOVER.md:
  * Tidak menyebut requirements.txt
  * Tidak menyebut virtual environment
  * Tidak menyebut versi Flask yang dipakai
  * Tidak menyebut port yang digunakan

## Akar Masalah pada SISTEM (bukan pada orang)
1. Prosedur serah-terima manual tidak memiliki standar kelengkapan artefak.
2. Tidak ada mekanisme otomatis yang memverifikasi kelengkapan dependensi.
3. Tidak ada pipeline CI/CD yang mengecek apakah aplikasi bisa jalan di
   lingkungan bersih sebelum diserahkan ke Ops.
4. Dokumentasi handover bergantung pada kebiasaan individu, bukan template
   yang divalidasi.
5. Tidak ada environment parity antara mesin Dev dan mesin Ops.

## Tindakan Perbaikan (action items) + penanggung jawab
1. Buat skrip otomasi setup.sh yang menggantikan seluruh prosedur manual.
   -> Penanggung jawab: peran Developer
2. Wajibkan requirements.txt dengan versi terkunci (pinned).
   -> Penanggung jawab: peran Developer
3. Terapkan .gitignore untuk mencegah .venv/ dan .env ter-commit.
   -> Penanggung jawab: peran Developer
4. Terapkan health check otomatis pada setup.sh.
   -> Penanggung jawab: peran Operations
5. Review artefak sebelum serah-terima.
   -> Penanggung jawab: peran Operations

## Pelajaran yang Diambil
- Kegagalan bukan akibat kelalaian Developer, tetapi akibat tidak adanya
  standar dan otomasi pada alur serah-terima.
- Prinsip The First Way (Flow) menuntut setiap langkah manual diotomasi
  agar tidak ada informasi yang hilang di tengah jalan.
- Blameless postmortem berfokus pada perbaikan sistem, bukan menyalahkan
  individu. Personel bisa diganti, tetapi sistem yang buruk akan tetap
  menghasilkan kegagalan yang sama.
- Hasil pengukuran metrik DORA:
  * Lead Time turun dari 5 menit menjadi 1 menit setelah otomasi setup.sh
  * Change Failure Rate turun dari 4 error menjadi 0
  * Komunikasi Dev-Ops turun dari 3+ pertanyaan menjadi 0
