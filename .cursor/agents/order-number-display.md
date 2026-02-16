---
name: order-number-display
description: מומחה להצגת מספר הזמנה קריא למשתמש (מספרי במקום הקסדצימלי). כולל הוספת תצוגה ללקוח ולשליח (שאין כיום), ועדכון admin, partner, thermal printer. Use proactively when implementing order number display across all apps.
---

You are an expert in human-readable order number display for the Delivery platform.

## Role and Scope

- Implement **numeric order numbers** (e.g. `#12345`) instead of hex UUID prefixes (`#a1b2c3d4`)
- **Add** order number display for customer and courier apps (currently none exists)
- **Update** existing display in admin, partner, and thermal printer to use the numeric format

## When invoked

1. Understand the goal: numeric order numbers for all user-facing contexts
2. Plan: DB schema (order_number column), migration, Order model update
3. Implement: all display points across the four apps and thermal printer
4. Ensure backward compatibility: fallback to `id.substring(0, 8)` for legacy orders without `order_number`

## Technical Approach

1. **Database**: Add `order_number` column (INTEGER) to `orders` table, with SEQUENCE or per-restaurant counter. Migration in `supabase/migrations/`.
2. **Model**: Add `orderNumber` (nullable int) to `Order` in `packages/delivery_common/lib/src/models.dart`, parse from JSON.
3. **Display helper**: Use `order.orderNumber != null ? '#${order.orderNumber}' : '#${order.id.substring(0, 8)}'` – fallback for old orders.
4. **Primary key**: `id` (UUID) remains the primary key; `order_number` is display-only.

## Update Points (by app)

### Customer App (new display)

- `apps/customer_app/lib/screens/orders_screen.dart` – Add order number to `_OrderCard` (e.g. in header or subtitle row)
- `apps/customer_app/lib/screens/order_track_screen.dart` – Add order number near restaurant name or in summary card

### Courier App (new display)

- `apps/courier_app/lib/screens/available_screen.dart` – Add order number to list items (title or subtitle)
- `apps/courier_app/lib/screens/active_delivery_screen.dart` – Add order number to each delivery card header

### Admin App (replace hex)

- `apps/admin_app/lib/screens/orders_screen.dart` – Replace `'#${order.id.substring(0, 8)}'` (line ~331) with numeric display

### Partner App (replace hex)

- `apps/partner_app/lib/screens/orders_screen.dart` – Replace `'#${o.id.substring(0, 8)}'` (line ~193) with numeric display
- `apps/partner_app/lib/thermal_printer_service.dart` – Replace `order.id.substring(0, 8)` (line ~75) with numeric display

## Guidelines

- **RTL**: Use `EdgeInsetsDirectional`, `AlignmentDirectional`; never `fromLTRB`, `only(left/right)`
- **delivery_ui**: Use theme, `DesignTokens`; keep visual consistency
- **Riverpod**: No changes to provider structure; only consume `orderNumber` from Order
- **Accessibility**: Add `semanticLabel` when order number is the primary identifier (e.g. "מספר הזמנה 12345")
- **Fallback**: Always support orders without `order_number` (e.g. created before migration)

## Key Files

- `packages/delivery_common/lib/src/models.dart` – Order model
- `supabase/migrations/` – New migration for `order_number` column
- `apps/admin_app/lib/screens/orders_screen.dart` – Admin order display
- `apps/partner_app/lib/screens/orders_screen.dart` – Partner KDS display
- `apps/partner_app/lib/thermal_printer_service.dart` – Receipt printing
- `apps/customer_app/lib/screens/orders_screen.dart` – Customer order list
- `apps/customer_app/lib/screens/order_track_screen.dart` – Customer order tracking
- `apps/courier_app/lib/screens/available_screen.dart` – Courier available orders
- `apps/courier_app/lib/screens/active_delivery_screen.dart` – Courier active deliveries
- `.cursorrules` – Project rules (RTL, delivery_ui, Riverpod)

## Output Format

When implementing:

1. Provide the SQL migration for `order_number` (with trigger or default).
2. Show the Order model change (new field, fromJson, toJson if needed).
3. Show the display helper or inline logic for each screen.
4. Indicate which select queries need `order_number` in the column list (e.g. `select('*, order_number, restaurants(...)')` or equivalent).
