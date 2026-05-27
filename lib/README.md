# Restaurant POS — Project Structure

Beginner-friendly layout. Each folder has one clear job.

| Folder | Purpose |
|--------|---------|
| **screens/** | Full-page UI only. Composes widgets and calls services/providers. |
| **widgets/** | Reusable UI pieces shared across screens (cards, buttons, sheets). |
| **models/** | Plain data classes (table, menu item, order). No UI or Firebase code. |
| **services/** | Business logic and app state (orders, future billing/printer/Firebase). |
| **providers/** | Makes services available to widgets via `OrderProvider.of(context)`. |
| **data/** | Static sample data until you connect a real database or Firebase. |
| **utils/** | Small helpers (formatting, cart building, layout math). |

## Scaling later

- **Waiter app** → `screens/tables/`, `screens/menu/`
- **Kitchen dashboard** → `screens/kitchen/`
- **Billing dashboard** → add `screens/billing/` + `services/billing_service.dart`
- **Printer** → add `services/printer_service.dart`, call from kitchen or billing
- **Firebase sync** → add `services/firebase_order_service.dart` that updates `OrderService`

## Suggested reusable widgets

- `TableCard` — any table grid
- `MenuItemCard` + `QuantitySelector` — ordering flows
- `KitchenOrderCard` + `OrderStatusButtons` — kitchen and future expo screens
- `OrderReviewSheet` — confirm order before sending to kitchen
