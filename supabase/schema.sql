-- Chạy toàn bộ file này một lần trong Supabase: SQL Editor → New query → dán → Run.
-- Tạo bảng lưu bài đọc theo tài khoản và kho ảnh riêng cho từng người dùng.

-- 1. Bảng bài đọc ------------------------------------------------------------
create table if not exists public.lessons (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name          text not null check (char_length(name) between 1 and 150),
  snapshot      jsonb not null,
  photo_path    text,
  photo_name    text,
  photo_visible boolean not null default false,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  unique (user_id, name)
);

alter table public.lessons enable row level security;

-- Mỗi người chỉ xem, thêm, sửa, xóa được bài của chính mình.
drop policy if exists "lessons_select_own" on public.lessons;
drop policy if exists "lessons_insert_own" on public.lessons;
drop policy if exists "lessons_update_own" on public.lessons;
drop policy if exists "lessons_delete_own" on public.lessons;
create policy "lessons_select_own" on public.lessons for select to authenticated using ((select auth.uid()) = user_id);
create policy "lessons_insert_own" on public.lessons for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "lessons_update_own" on public.lessons for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "lessons_delete_own" on public.lessons for delete to authenticated using ((select auth.uid()) = user_id);

-- Chỉ người đã đăng nhập mới được gọi bảng này qua Data API.
revoke all on public.lessons from anon;
grant select, insert, update, delete on public.lessons to authenticated;

-- 2. Kho ảnh bài đọc (riêng tư) ---------------------------------------------
-- Ảnh được lưu theo đường dẫn  <user_id>/<tên tệp>, nên mỗi người chỉ chạm được thư mục của mình.
insert into storage.buckets (id, name, public, file_size_limit)
values ('lesson-photos', 'lesson-photos', false, 10485760)
on conflict (id) do nothing;

drop policy if exists "lesson_photos_select_own" on storage.objects;
drop policy if exists "lesson_photos_insert_own" on storage.objects;
drop policy if exists "lesson_photos_update_own" on storage.objects;
drop policy if exists "lesson_photos_delete_own" on storage.objects;
create policy "lesson_photos_select_own" on storage.objects for select to authenticated
  using (bucket_id = 'lesson-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "lesson_photos_insert_own" on storage.objects for insert to authenticated
  with check (bucket_id = 'lesson-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "lesson_photos_update_own" on storage.objects for update to authenticated
  using (bucket_id = 'lesson-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "lesson_photos_delete_own" on storage.objects for delete to authenticated
  using (bucket_id = 'lesson-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
