-- הרץ ב-Supabase Dashboard → SQL Editor כדי לבדוק שכל הטבלאות נוצרו.
-- Run in Supabase Dashboard → SQL Editor to verify all tables exist.

SELECT table_schema, table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;

-- הטבלאות שאמורות להופיע (לפי המיגרציות):
-- profiles, restaurants, menu_groups, menu_items, orders, order_items,
-- courier_locations, user_addresses, disputes, promo_codes
