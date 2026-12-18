# SmartBite • Food and Drink Ordering System

SmartBite lets a customer order food, a restaurant administrator prepare it and a delivery person collect payment at the door. All three Android apps share the same order record through a Java REST API. They have separate sign-in screens and Android package IDs, so a lecturer can install all three on one phone.

## Applications and responsibilities

| App | Android package | Main tasks |
| --- | --- | --- |
| [Customer](customer_app/lib) | lk.smartbite.customer | Register, browse categories, search products, view discounts, save favourites, manage addresses and cart, place a cash-on-delivery order, track it and submit a review |
| [Admin](admin_app/lib) | lk.smartbite.admin | Manage products, categories, images, offers, customers and riders. Accept or reject orders, assign riders and review sales and customer feedback |
| [Delivery](delivery_app/lib) | lk.smartbite.delivery | Set availability, accept or decline an assignment, record pickup and dispatch, confirm cash collection, complete delivery and view history and reviews |

## Order workflow

1. The customer chooses an address and checks the order total in Sri Lankan rupees. The server checks the current price and availability. If the total changes, the customer must review it before retrying.
2. A new order starts as pending and unpaid. The administrator accepts or rejects it. An accepted order moves through preparation to ready for pickup.
3. The administrator assigns a rider. The rider accepts, confirms pickup and begins delivery.
4. The rider records cash collection and confirms delivery. Payment and delivery have separate statuses.
5. The customer can review a completed order. The administrator can review completed sales and feedback.

The checkout retry key helps prevent duplicate orders. The [order service](backend/src/main/java/com/smartbite/service/OrderService.java) contains the server rules.

## Data and architecture

- **Mobile** — Flutter and Dart. Screens use providers for state and API clients for HTTPS requests. The apps use local storage for selected cached data and pending changes.
- **Server** — Java 21, Spring Boot, Spring Security and JDBC. Role-specific API routes limit access. Passwords are checked using BCrypt. The server looks up sessions using token hashes.
- **Cloud** — Render runs the Java Docker service. Supabase PostgreSQL holds shared data. Supabase Storage handles new catalogue uploads. The backend also serves bundled food images.
- **Configuration** — [Public health check](https://smartbite-api-z484.onrender.com/api/v1/health) · [Dockerfile](backend/Dockerfile) · [Server settings](backend/src/main/resources/application.properties)

The [PostgreSQL schema](backend/src/main/resources/database/postgresql-schema.sql) defines 14 tables.

| Purpose | Tables |
| --- | --- |
| Accounts and access | users, user_sessions |
| Menu | categories, products |
| Shopping | addresses, favourites, cart_items |
| Fulfilment | orders, order_items, delivery_assignments, order_status_history |
| Payment and feedback | payments, reviews |
| Schema tracking | schema_migrations |

A customer can have several addresses and orders. Each order links to its line items, status history, assignment and payment records. Database keys enforce relationships. Server-side access policies protect the shared tables. Local SQLite data supports offline use on the device.

## Online and offline behaviour

| Operation | Connected | Offline after a previous successful session |
| --- | --- | --- |
| Fresh sign-in | Server validates credentials | Requires reconnection |
| Browse menu or history | Refresh from server | Previously cached information only |
| Customer favourites | Save through API | Add or remove locally, then sync on reconnect |
| Profile details | Submit name and phone updates | Keep pending changes for later submission |
| Cart changes and checkout | Server validates changes | Block changes and order submission |
| Admin and rider actions | Receive and update shared orders | Cached views only. No new orders or status changes |

Offline data can become outdated. A saved session is different from a fresh login. An offline profile edit does not change a server password. A new installation needs an online session to populate its cache.

## Building and checking the apps

Use Flutter, Android Studio, Git and the existing private signing configuration for each app. From the original project root run `./Build-SmartBite.ps1` in PowerShell. The script checks backend health, clones GitHub main into a temporary directory and builds the three release APKs using the public API URL. Local uncommitted source edits are excluded. Keep signing files, passwords and server keys out of Git.

The public service may take time to start after inactivity. A successful health response verifies database connectivity. It cannot establish that all mobile screens work.

## Version control and evidence

The original implementation history is on [main](https://github.com/AsjathEsoft/smartbite-app/commits/main). The project added [develop](https://github.com/AsjathEsoft/smartbite-app/commits/develop) and [future](https://github.com/AsjathEsoft/smartbite-app/commits/future) during repository organisation. Earlier commits appearing on multiple branches are inherited history.

| Milestone | Evidence |
| --- | --- |
| PostgreSQL migration and online restrictions | [41aadb2](https://github.com/AsjathEsoft/smartbite-app/commit/41aadb2162942ca160d9c2136382382358db4d1f) |
| Supabase image storage setup | [1c902b3](https://github.com/AsjathEsoft/smartbite-app/commit/1c902b3b9f74d1b14eda96418f176fad5ca3ccc6) |
| Customer image widget correction | [9dd48c9](https://github.com/AsjathEsoft/smartbite-app/commit/9dd48c9292cd4fb6f54e6d83e194b1959a9d08c7) |
| Removal of starter documentation | [dc80586](https://github.com/AsjathEsoft/smartbite-app/commit/dc8058696d376a7eb9736ffbc0cade345f88305d) |

The offline behaviour above describes the implementation intent. Record the observed device results separately for first login, reconnection, account switching, image upload, duplicate checkout and delivery completion.

## Future work

These are proposals for a later version. They have no effect on the current release.

| Priority | Proposed improvement | Acceptance criterion |
| --- | --- | --- |
| 1 | Show the last successful refresh time for cached orders | When the phone goes offline, each role can see when the displayed information was last refreshed. Reconnection updates the timestamp only after a successful request. |
| 2 | Show pending favourite changes and allow retry | Toggle a product offline, restart the app and reconnect. Only the final choice should reach the correct customer account. Failed updates should remain visible. |
| 3 | Notify users about order progress | After a status change, only the relevant customer or assigned rider receives a notification. Opening it shows the matching order. |

Proposed changes should be reviewed in develop before promotion to main. Never automatically submit an order or mark cash collected on reconnection.
