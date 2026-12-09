# Gemini AI — Function Calling Protocol

The AI talks to the local SQLite database through two declared tools
(`lib/services/ai_service.dart`). The model never invents numbers: the system
prompt forces it to call `query_data` first.

## Tools

### `query_data`
Fetches live aggregates:

| query | returns |
| --- | --- |
| `sales_today` / `sales_period(days)` | revenue, cash, qris, kasbon, mixed, profit, expense, count |
| `top_products(days)` | name, qty, sales (ranked) |
| `category_sales(days)` | revenue per category |
| `payment_mix(days)` | revenue per payment method |
| `expenses_summary(days)` | expense per category |
| `kasbon_summary` | open count, outstanding total, overdue count |
| `low_stock` | products at/below minimum |
| `customers_top` | top customers by spend (visits, points) |
| `profit_trend(days)` | daily profit series |
| `sales_velocity` | units sold last 30 days per product |
| `stock_value` | total cost value of stock |
| `supplier_debts` | open supplier debts w/ due dates |
| `expiring_products(days)` | products expiring within N days |

### `generate_chart`
Renders a chart from data the model fetched. Parameters:
`chart_type` ∈ **bar, line, pie, donut, area, stacked_bar, horizontal_bar,
scatter, radar, combo** (10 types), `title`, `labels[]`, `values[]`,
optional `values2[]` (second series for stacked/combo), `series1`, `series2`.

The app executes the call, stores a `ChartSpec` and renders it with
`widgets/charts.dart` (fl_chart; combo overlays a line chart on bars;
horizontal bars use a custom always-readable renderer).

## Conversation flow

1. User question → Gemini with `systemInstruction` (Indonesian warung
   business assistant, must use tools, never invent data).
2. Model replies with `functionCall` part(s) → app executes against SQLite →
   results are appended as `functionResponse` (truncated to 8 KB).
3. Loop up to 5 rounds until the model answers with text (+ optional charts).
4. Every AI chat is audited (`AI_CHAT`).

## Non-chat helpers

- `generateNarrative(period, stats, top)` — writes the narrative block for
  the daily/weekly/monthly PDF reports.
- Smart restock forecast and fraud scan are deterministic (SQL-based) and
  shown in the AI Center; they work **without** an API key, the narrative and
  chat require one.
