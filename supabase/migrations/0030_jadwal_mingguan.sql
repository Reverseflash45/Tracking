-- Jadwal mingguan: pilihan program, alat, jam pengingat, dan centang harian.
--
-- Sampai versi 1.5.0 semuanya cuma disimpan di HP. Begitu ganti HP atau
-- install ulang, centangnya hilang. Dua tabel ini menyimpannya per akun.
-- App tetap menyimpan salinan lokal, jadi centang tanpa sinyal tetap jalan
-- dan dikirim begitu ada sinyal lagi.
--
-- Jalankan file ini di Supabase SQL Editor. Aman dijalankan ulang.

create table if not exists public.jadwal_mingguan_pilihan (
  user_id uuid primary key references auth.users (id) on delete cascade,

  -- Nilainya sama dengan ProgramJadwal.key dan AlatJadwal.key di app.
  program text not null check (program in ('cowok', 'cewek')),
  alat text not null check (alat in ('tanpa_alat', 'dumbbell', 'gym')),

  -- Menit dari tengah malam untuk pengingat harian. Null berarti pengingatnya
  -- mati.
  menit_pengingat int check (menit_pengingat between 0 and 1439),

  updated_at timestamptz not null default now()
);

alter table public.jadwal_mingguan_pilihan enable row level security;

drop policy if exists "jadwal_mingguan_pilihan owner" on public.jadwal_mingguan_pilihan;
create policy "jadwal_mingguan_pilihan owner" on public.jadwal_mingguan_pilihan
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);


-- Satu baris per gerakan yang dicentang pada satu tanggal. Mencentang berarti
-- insert, membatalkan berarti delete. Tidak ada kolom "selesai" yang bisa
-- diubah, jadi dua HP yang mencentang gerakan yang sama tidak bertabrakan.
create table if not exists public.jadwal_mingguan_centang (
  user_id uuid not null references auth.users (id) on delete cascade,
  tanggal date not null,

  -- "program:alat:nama gerakan", sama dengan kunciGerakan() di app.
  kunci text not null check (char_length(kunci) between 1 and 200),

  created_at timestamptz not null default now(),
  primary key (user_id, tanggal, kunci)
);

alter table public.jadwal_mingguan_centang enable row level security;

drop policy if exists "jadwal_mingguan_centang owner" on public.jadwal_mingguan_centang;
create policy "jadwal_mingguan_centang owner" on public.jadwal_mingguan_centang
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
