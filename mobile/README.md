# EcoBasket app

The Flutter app. The [main README](../README.md) describes how to run, test, and
publish it. [PLAN.md](../PLAN.md) holds the decisions and task status.

The app gets product data from Open Food Facts (`lib/config/api_config.dart`)
and stores the basket on the device (`lib/services/basket_store.dart`). When
someone signs in, `lib/services/account_service.dart` keeps a copy in their
account.
