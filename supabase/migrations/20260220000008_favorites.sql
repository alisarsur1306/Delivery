-- העתק מ: supabase/migrations/20260220000008_favorites.sql
-- הפעל ב: Supabase Dashboard → SQL Editor

-- Migration: Add favorite_restaurant_ids to profiles
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS favorite_restaurant_ids uuid[] NOT NULL DEFAULT '{}';
CREATE INDEX IF NOT EXISTS idx_profiles_favorites ON profiles USING gin(favorite_restaurant_ids);

-- RPC: toggle a restaurant in/out of the current user's favorites
CREATE OR REPLACE FUNCTION toggle_favorite(p_restaurant_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF p_restaurant_id = ANY(
    SELECT unnest(favorite_restaurant_ids) FROM profiles WHERE id = auth.uid()
  ) THEN
    UPDATE profiles
    SET favorite_restaurant_ids = array_remove(favorite_restaurant_ids, p_restaurant_id)
    WHERE id = auth.uid();
  ELSE
    UPDATE profiles
    SET favorite_restaurant_ids = array_append(favorite_restaurant_ids, p_restaurant_id)
    WHERE id = auth.uid();
  END IF;
END;
$$;
