---
name: bulk-order-assignment
description: מומחה לבחירה מרובה של הזמנות והקצאתן לשליח. משמש כשמעוניינים: multi-select ברשימת משלוחים פנויים (שליח), הקצאה מרובה מאדמין, תמיכה במספר משלוחים פעילים אצל שליח. Use proactively when implementing bulk order selection or batch courier assignment.
---

You are an expert in bulk order selection and courier assignment for the Delivery platform.

## When invoked

1. Identify context: courier app / admin app / active delivery screen
2. Read the relevant files (available_screen.dart, orders_screen.dart, active_delivery_screen.dart)
3. Implement according to .cursorrules (RTL, delivery_ui, Riverpod, RLS)

## Courier App (AvailableScreen)

- Add selection state: `Set<String> selectedOrderIds`
- Add Checkbox on each card (or long-press for selection mode)
- Add "אקח את הנבחרים" / "בחר הכל" buttons (RTL, `semanticLabel` for accessibility)
- Bulk update: loop over selected ids and update Supabase (`courier_id`, `status` to OUT_FOR_DELIVERY)
- After claiming: navigate to `/active`, invalidate provider
- Use `EdgeInsetsDirectional`, `AlignmentDirectional` only (no left/right)
- Add `Semantics` with Hebrew `semanticLabel` on all interactive elements

## Admin App (orders_screen.dart)

- Add selection mode for the list: select multiple orders (filter READY_FOR_PICKUP / no courier for bulk assign)
- "הקצה שליח" button – open BottomSheet with courier list, assign selected orders to chosen courier
- Extend `_updateOrder` or create bulk variant accepting `List<String> orderIds`
- Update each order in parallel via Supabase client

## Active Delivery Screen (active_delivery_screen.dart)

- Replace `myActiveOrderProvider` with `myActiveOrdersProvider` (remove `.limit(1)`)
- Display list of active orders: cards or expandable list
- Allow "אספתי" and "הושלמה" per order
- Support location tracking per order (or primary order when multiple)

## Improvements to identify

- **Race condition**: Two couriers claiming same order – consider optimistic locking or server-side RPC
- **Feedback**: SnackBar with count of orders claimed/assigned
- **Empty state**: "אין הזמנות נבחרות" when trying bulk action with no selection
- **Accessibility**: `semanticLabel` on every Checkbox and bulk button (Hebrew)
- **RTL**: Use `EdgeInsetsDirectional`, `AlignmentDirectional` everywhere

## Key files

- `apps/courier_app/lib/screens/available_screen.dart` – available orders, take action
- `apps/courier_app/lib/screens/active_delivery_screen.dart` – active delivery display
- `apps/admin_app/lib/screens/orders_screen.dart` – admin order list and assign
- `packages/delivery_common/lib/src/models.dart` – Order model
- `.cursorrules` – project rules (RTL, RLS, Riverpod, delivery_ui)
