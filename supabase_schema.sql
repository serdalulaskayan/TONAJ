-- ============================================================
-- TONAJ: Gerçek Zamanlı Lojistik — Supabase Veritabanı Kurulumu
-- Supabase -> SQL Editor -> New Query -> Yapıştır ve RUN tıkla
-- ============================================================

-- 1) Oyuncu Hesapları ve Bulut Kayıtları
CREATE TABLE IF NOT EXISTS public.tonaj_players (
  username_key TEXT PRIMARY KEY,
  username TEXT NOT NULL,
  pass_hash TEXT NOT NULL,
  is_admin BOOLEAN NOT NULL DEFAULT false,
  level INT NOT NULL DEFAULT 1,
  score BIGINT NOT NULL DEFAULT 0,
  company_name TEXT,
  coop_name TEXT,
  state JSONB NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_tonaj_players_score ON public.tonaj_players (score DESC);

-- 2) Canlı Telsiz Sohbeti (Genel / Birlik / Şirket)
CREATE TABLE IF NOT EXISTS public.tonaj_chat (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  channel TEXT NOT NULL DEFAULT 'general',
  sender TEXT NOT NULL,
  tag TEXT,
  avatar_idx INT NOT NULL DEFAULT 0,
  is_pro BOOLEAN NOT NULL DEFAULT false,
  text TEXT NOT NULL,
  shared_ad_id TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_tonaj_chat_created ON public.tonaj_chat (created_at DESC);

-- 3) Canlı Sefer Havuzu İlanları
CREATE TABLE IF NOT EXISTS public.tonaj_pool_ads (
  id TEXT PRIMARY KEY,
  poster_role TEXT NOT NULL,
  poster_name TEXT NOT NULL,
  from_id TEXT NOT NULL,
  to_id TEXT NOT NULL,
  class_id TEXT NOT NULL,
  cargo_id TEXT NOT NULL,
  price INT NOT NULL,
  taken BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 4) Canlı Destek ve Admin Paneli Mesajları
CREATE TABLE IF NOT EXISTS public.tonaj_support (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  player_username TEXT NOT NULL,
  sender_role TEXT NOT NULL CHECK (sender_role IN ('user', 'admin')),
  sender_name TEXT NOT NULL,
  message TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_tonaj_support_user ON public.tonaj_support (player_username, created_at ASC);

-- 5) Beta RLS (Güvenlik) Politikaları
ALTER TABLE public.tonaj_players ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tonaj_chat ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tonaj_pool_ads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tonaj_support ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "beta_players_all" ON public.tonaj_players;
CREATE POLICY "beta_players_all" ON public.tonaj_players FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "beta_chat_all" ON public.tonaj_chat;
CREATE POLICY "beta_chat_all" ON public.tonaj_chat FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "beta_pool_all" ON public.tonaj_pool_ads;
CREATE POLICY "beta_pool_all" ON public.tonaj_pool_ads FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "beta_support_all" ON public.tonaj_support;
CREATE POLICY "beta_support_all" ON public.tonaj_support FOR ALL USING (true) WITH CHECK (true);

-- 6) Gerçek Zamanlı (Realtime) Canlı Akışı Aç
DO $$
BEGIN
  BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.tonaj_chat; EXCEPTION WHEN duplicate_object THEN NULL; END;
  BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.tonaj_pool_ads; EXCEPTION WHEN duplicate_object THEN NULL; END;
  BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.tonaj_support; EXCEPTION WHEN duplicate_object THEN NULL; END;
END $$;
