# Database schema (SQLite, version 2)

File: `zahi_food_coster.db` in the app's private storage. Foreign keys on.
Money and quantities are stored as TEXT decimals (e.g. `"4500"`, `"0.168"`) and calculated with
the `decimal` package, so there are no floating point rounding errors.
Every business-owned table has `business_id`; every query filters by it, so businesses never mix.
Deleting a business cascades to all its data.

| Table | Purpose |
|---|---|
| businesses | Business profiles (name, owner, phone, address, currency) |
| business_settings | Per-business settings: `target_pct`, `branding` |
| categories | Categories by `type` = ingredient / recipe / packaging |
| ingredients | Current purchase: qty, unit, price, usable_qty (yield), previous_price, base_unit (g/ml/pc), brand, supplier, image |
| ingredient_conversions | Item-specific unit sizes, e.g. 1 packet = 400 g |
| ingredient_purchases | Purchase / price history with unit cost at that time |
| packaging | Packaging items: pieces bought, price, previous price |
| packaging_purchases | Packaging price history |
| pizza_sizes | Editable sizes: name, inches, default dough grams |
| pizza_flavours | Pizza flavours; each size is a recipe linked by pizza_flavour_id + pizza_size_id |
| recipes | Recipe header: output qty/unit, servings, selling price, target %, is_sub_recipe, parent_id (variation) |
| recipe_items | Lines: type ingredient / recipe (sub-recipe), ref_id, qty, unit |
| recipe_packaging | Packaging per recipe with quantity |
| recipe_extras | Other direct costs: labour, electricity, gas, overhead, other |
| recipe_snapshots | Saved cost of a recipe at a moment (on save, price change, sub-recipe change). Historical reports read these, so they never change later |
| price_changes | Each price change of an ingredient / packaging (old and new price and unit cost) |
| price_impacts | Affected recipes for a price change, old and new cost, selling price, target % |
| wastage_records | Wastage calculator records |
| activity_log | Recent activity shown on the dashboard |
| quick_costs | (v2) Quick Cost Calculator sheets: item name, optional selling price |
| quick_cost_items | (v2) Rows of a sheet: name and typed price (empty price = not counted, shown as warning) |

## Costing rules
- Ingredient unit cost = purchase price ÷ usable quantity (in g, ml or pc). Waste is counted once,
  here; recipe quantities are the usable (cleaned) weight.
- Packet / box / bottle / custom units have no standard size; the item must define it.
- Missing price, missing unit size, zero quantity, deleted item → the recipe is marked incomplete
  and shows a warning. Missing costs are never treated as zero.
- Sub-recipe line cost = sub-recipe food cost per g/ml/pc × quantity. Loops are blocked on save.
- Food cost % = food cost ÷ selling price × 100. Total direct cost = food + packaging + other direct costs.
  Gross contribution = selling price − total direct cost. Suggested price = food cost ÷ target %.

## Migrations
`AppDb._migrate(from, to)` runs numbered steps. Add new steps for new versions; never edit old ones.
Backups store `schema_version`; a backup from a newer version is refused. Older backups restore fine (missing tables stay empty).
- v1 → v2 (app 1.0.1): adds quick_costs and quick_cost_items.
