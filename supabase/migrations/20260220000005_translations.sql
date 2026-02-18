-- Translation version tracking for dynamic i18n.
-- Apps check this table on startup to determine if they need to
-- download updated translation JSON from Supabase Storage.
--
-- הרצה (Supabase בלבד): Dashboard → SQL Editor → הדבק והרץ.
-- או: supabase link && supabase db push
--
-- אחרי הרצת המיגרציה: העלאת קבצי תרגום ל-Storage: ./scripts/upload-translations.sh

CREATE TABLE IF NOT EXISTS translation_versions (
  locale TEXT PRIMARY KEY,
  version INTEGER NOT NULL DEFAULT 1,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Seed initial versions
INSERT INTO translation_versions (locale, version)
VALUES ('he', 1), ('en', 1), ('ar', 1)
ON CONFLICT (locale) DO NOTHING;

-- RLS: anyone can read versions, only admin can update
ALTER TABLE translation_versions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can read translation versions"
  ON translation_versions FOR SELECT
  USING (true);

CREATE POLICY "Admin can manage translation versions"
  ON translation_versions FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE id = auth.uid() AND role = 'admin'
    )
  );
