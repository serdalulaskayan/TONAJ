-- ============================================================
-- TONAJ v11 Online Beta — Supabase Veritabanı & Otomatik 3dk Chat Temizleme
-- Supabase -> SQL Editor -> New Query -> Yapıştır ve RUN tıkla
-- ============================================================

-- 1) Mevcut tonaj_players tablosunu v11 sütunlarıyla güncelle (veri kaybetmeden!)
CREATE TABLE IF NOT EXISTS public.tonaj_players (
  username_key TEXT PRIMARY KEY,
  username TEXT NOT NULL,
  email TEXT,
  pass_hash TEXT NOT NULL,
  is_admin BOOLEAN NOT NULL DEFAULT false,
  is_pro BOOLEAN NOT NULL DEFAULT false,
  level INT NOT NULL DEFAULT 1,
  score BIGINT NOT NULL DEFAULT 0,
  company_name TEXT,
  coop_name TEXT,
  state JSONB NOT NULL,
  last_seen TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.tonaj_players ADD COLUMN IF NOT EXISTS email TEXT;
ALTER TABLE public.tonaj_players ADD COLUMN IF NOT EXISTS is_pro BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE public.tonaj_players ADD COLUMN IF NOT EXISTS last_seen TIMESTAMPTZ NOT NULL DEFAULT now();
CREATE INDEX IF NOT EXISTS idx_tonaj_players_score ON public.tonaj_players (score DESC);
CREATE INDEX IF NOT EXISTS idx_tonaj_players_seen ON public.tonaj_players (last_seen DESC);

-- 2) Canlı Telsiz Sohbeti + 3 DAKİKADAN ESKİ MESAJLARI OTOMATİK SİLEN TETİKLEYİCİ (Depolama Dostu!)
CREATE TABLE IF NOT EXISTS public.tonaj_chat (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  channel TEXT NOT NULL DEFAULT 'general',
  sender TEXT NOT NULL,
  tag TEXT,
  avatar_idx INT NOT NULL DEFAULT 0,
  is_pro BOOLEAN NOT NULL DEFAULT false,
  is_admin BOOLEAN NOT NULL DEFAULT false,
  text TEXT NOT NULL,
  shared_ad_id TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE public.tonaj_chat ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.tonaj_prune_chat() RETURNS TRIGGER AS $$
BEGIN
  DELETE FROM public.tonaj_chat WHERE created_at < now() - interval '3 minutes';
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_tonaj_prune_chat ON public.tonaj_chat;
CREATE TRIGGER trg_tonaj_prune_chat
AFTER INSERT ON public.tonaj_chat
FOR EACH STATEMENT EXECUTE FUNCTION public.tonaj_prune_chat();

-- 3) Canlı Sefer Havuzu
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

-- 4) Canlı Destek
CREATE TABLE IF NOT EXISTS public.tonaj_support (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  player_username TEXT NOT NULL,
  sender_role TEXT NOT NULL CHECK (sender_role IN ('user', 'admin')),
  sender_name TEXT NOT NULL,
  message TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 5) Gerçek Oyuncu Arkadaşlık Sistemi
CREATE TABLE IF NOT EXISTS public.tonaj_friends (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  from_user TEXT NOT NULL,
  to_user TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 6) Arkadaşlar Arası Özel Mesaj (DM)
CREATE TABLE IF NOT EXISTS public.tonaj_dm (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  from_user TEXT NOT NULL,
  to_user TEXT NOT NULL,
  message TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 7) Gerçek Oyuncu 2. El Araç Pazarı
CREATE TABLE IF NOT EXISTS public.tonaj_used_market (
  id TEXT PRIMARY KEY,
  seller TEXT NOT NULL,
  price INT NOT NULL,
  item_json JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 8) Ödeme / Mağaza Siparişleri
CREATE TABLE IF NOT EXISTS public.tonaj_orders (
  order_ref TEXT PRIMARY KEY,
  username_key TEXT NOT NULL,
  username TEXT NOT NULL,
  item_id TEXT NOT NULL,
  item_name TEXT NOT NULL,
  price_tl NUMERIC(10,2) NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 9) Yetkiler & RLS Politikaları
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT ALL ON TABLE
  public.tonaj_players, public.tonaj_chat, public.tonaj_pool_ads,
  public.tonaj_support, public.tonaj_friends, public.tonaj_dm,
  public.tonaj_used_market, public.tonaj_orders
TO anon, authenticated;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated;

DO $$
DECLARE tbl TEXT;
BEGIN
  FOREACH tbl IN ARRAY ARRAY['tonaj_players','tonaj_chat','tonaj_pool_ads','tonaj_support','tonaj_friends','tonaj_dm','tonaj_used_market','tonaj_orders'] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY;', tbl);
    EXECUTE format('DROP POLICY IF EXISTS "beta_all" ON public.%I;', tbl);
    EXECUTE format('CREATE POLICY "beta_all" ON public.%I FOR ALL USING (true) WITH CHECK (true);', tbl);
  END LOOP;
END $$;

-- 10) Gerçek Zamanlı (Realtime) Akış
DO $$
BEGIN
  BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.tonaj_chat; EXCEPTION WHEN duplicate_object THEN NULL; END;
  BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.tonaj_pool_ads; EXCEPTION WHEN duplicate_object THEN NULL; END;
  BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.tonaj_support; EXCEPTION WHEN duplicate_object THEN NULL; END;
  BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.tonaj_friends; EXCEPTION WHEN duplicate_object THEN NULL; END;
  BEGIN ALTER PUBLICATION supabase_realtime ADD TABLE public.tonaj_dm; EXCEPTION WHEN duplicate_object THEN NULL; END;
END $$;
