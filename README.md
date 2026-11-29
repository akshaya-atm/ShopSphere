# 🛒 ShopSphere

A full-stack grocery e-commerce app built on **raw Jakarta Servlets and JDBC, without Spring**. It handles perishable stock with First-Expired-First-Out (FEFO) batch allocation and row-level locking, and includes an AI shopping assistant (LangChain4j + Google Gemini) that can search products, manage the cart and place orders.

▶️ A one-minute demo of the assistant is in [`presentation-deck/assets/demo_ai_assistant.mov`](presentation-deck/assets/demo_ai_assistant.mov).

## ✨ Features

- **Storefront:** browse categories and products, cart, checkout with a saved address, order history and cancellation.
- **Admin dashboard:** manage products, categories, stock batches, discounts and order status.
- **FEFO stock allocation:** each product's stock is held in batches with expiry dates. Checkout takes units from the batch expiring soonest and skips expired batches.
- **No overselling:** batch rows are locked with `SELECT ... FOR UPDATE` while stock is deducted, so two checkouts can't take the same units.
- **Stock ledger:** every sale, restore and cancellation is recorded in `stock_movements`.
- **Discounts:** product discounts, plus one order-level discount chosen at checkout (birthday, delivery pincode or minimum order value). The server re-checks eligibility and never trusts an amount sent by the browser.
- **AI shopping assistant:** a chat widget that works for guests, customers and admins, with tools chosen by the user's role (see below).

## 🛠️ Tech Stack

| Area | Technology |
| :--- | :--- |
| Backend | Java 17, Jakarta Servlet 6.1 on Apache Tomcat 11, JDBC |
| Database | PostgreSQL, Flyway migrations, HikariCP connection pool |
| Security | JWT (JJWT), BCrypt password hashing, servlet filters for user and admin routes |
| AI | LangChain4j 1.19 with Google Gemini |
| Frontend | Vanilla HTML, CSS and JavaScript |

## 🤖 AI Assistant

The chat endpoint (`POST /chat`) is open to guests and logged-in users. The server reads the user's role from the verified JWT and sends the message to an assistant that has **only that role's tools**. A customer's assistant doesn't know admin tools exist, so asking it to "act as admin" can't reach them.

| Role | Tools |
| :--- | :--- |
| Guest | Search categories, list products, view active discounts, register an account |
| Customer | Search and discounts, plus: add to / remove from cart, view cart, view and add addresses, place order, view orders, cancel order |
| Admin | Everything a customer has, plus: suggest products for a clearance sale, and view, add, update or delete discounts |

There are 17 tools in total across `CommonChatTools`, `GuestChatTools`, `AuthChatTools` and `AdminChatTools`. Orders placed through chat are always Cash on Delivery.

## 📦 Checkout and Stock

1. The cart is checked against available stock.
2. For each product, its usable batches are locked (`FOR UPDATE`) in expiry order, units are deducted batch by batch, and a `SALE` entry is written to the ledger, all in one transaction.
3. If any product runs out partway through, the products already deducted are restored and the order fails with a "just sold out" message.
4. The order is saved and the cart is cleared.

Each product's deduction is atomic. The order as a whole is protected by restoring stock on failure, not by a single transaction (see Known Limitations).

## 🚀 Getting Started

### Prerequisites

- Java 17+ and Maven
- PostgreSQL 14+
- Apache Tomcat 11
- A Google Gemini API key

### 1. Create the database

```sql
CREATE ROLE shopsphere WITH LOGIN PASSWORD 'shopsphere';
CREATE DATABASE shopsphere OWNER shopsphere;
```

Flyway creates the tables and demo data on first start.

### 2. Set environment variables

| Variable | Required | Default | Purpose |
| :--- | :--- | :--- | :--- |
| `API_KEY` | Yes | — | Gemini API key |
| `MODEL_NAME` | Yes | — | Gemini model, e.g. `gemini-3.5-flash-lite` |
| `JWT_SECRET` | Recommended | Built-in dev key | JWT signing key, at least 32 characters |
| `SHOPSPHERE_DB_URL` | No | `jdbc:postgresql://localhost:5432/shopsphere` | Database URL |
| `SHOPSPHERE_DB_USER` | No | `shopsphere` | Database user |
| `SHOPSPHERE_DB_PASSWORD` | No | `shopsphere` | Database password |
| `SHOPSPHERE_RESET_DB` | No | `false` | `true` wipes and reseeds the database on startup |

Tomcat must see these variables. The simplest way is a `bin/setenv.sh` file in your Tomcat folder:

```bash
export API_KEY="your_gemini_api_key"
export MODEL_NAME="gemini-3.5-flash-lite"
export JWT_SECRET="<paste a key from: openssl rand -base64 32>"
```

### 3. Build and deploy the backend

```bash
cd ShopSphere-Backend
mvn clean package
cp target/ShopSphere-Backend.war <tomcat>/webapps/
<tomcat>/bin/startup.sh
```

The API runs at `http://localhost:8080/ShopSphere-Backend`.

### 4. Run the frontend

```bash
cd ShopSphere-Frontend
python3 -m http.server 8000
```

Open **http://localhost:8000**. The backend accepts requests from any `localhost` or `127.0.0.1` port.

### Demo logins

All demo accounts use the password **`Demo@1234`**.

| Email | Role |
| :--- | :--- |
| `admin@shopsphere.com` | Admin |
| `customer@shopsphere.com` | Customer |
| `priya@shopsphere.com` | Customer (has a saved address) |

Demo batches expire a few days after the database is first created. To get fresh stock later, start once with `SHOPSPHERE_RESET_DB=true`.

## 📡 API

All paths are under `/ShopSphere-Backend`. Routes marked 🔒 need a customer token; 🛡️ needs an admin token.

| Route | Methods | Description |
| :--- | :--- | :--- |
| `/register`, `/login` | POST | Create an account; log in (returns a JWT) |
| `/products/*`, `/categories/*`, `/batches` | GET | Catalog, categories and batch details |
| `/discounts/*` | GET | Active discounts; `/discounts/evaluate` previews savings |
| `/chat` | POST | AI assistant (`message`, `sessionId`; token optional) |
| 🔒 `/cart` | GET, POST, DELETE | View, add to and remove from the cart |
| 🔒 `/orders/*` | GET, POST, PUT | Order history, place an order, `/orders/cancel` |
| 🔒 `/addresses/*` | GET, POST, PUT, DELETE | Saved addresses; `/addresses/default` |
| 🔒 `/profile/*` | GET, PUT | Profile and `/profile/password` |
| 🛡️ `/admin/products/*`, `/admin/categories`, `/admin/batches/*` | POST, PUT, DELETE (+GET for batches) | Manage catalog and stock |
| 🛡️ `/admin/discounts/*`, `/admin/orders/*` | GET, POST, PUT, DELETE | Manage discounts and order status |

## 📁 Project Structure

```text
ShopSphere/
├── ShopSphere-Backend/
│   ├── src/main/java/com/akshaya/shopsphere/
│   │   ├── address/ auth/ cart/ category/ discount/ order/ product/ profile/ registration/
│   │   │                     Feature packages: servlet → service → repository (JDBC)
│   │   ├── chat/             AI assistant, role-based tool classes, CurrentUser context
│   │   ├── common/           JWT, password hashing, auth/admin/CORS filters
│   │   └── db/               HikariCP connection pool and Flyway startup
│   └── src/main/resources/db/migration/   Flyway SQL migrations and demo data
├── ShopSphere-Frontend/      Storefront, admin dashboard and chat widget (html, css/, js/)
└── presentation-deck/        Technical presentation and the assistant demo video
```

## ⚠️ Known Limitations

- **Checkout isn't one transaction:** stock deduction is atomic per product, but saving the order is a separate step, so a database failure at that point could leave stock deducted without an order.
- **No automated tests yet.**
- **Local setup only:** CORS and the frontend's API address are set for `localhost`, and chat history is kept in memory.
