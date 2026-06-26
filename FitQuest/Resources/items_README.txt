CUSTOM ITEMS
============

items.json is the item catalog. Edit it to add/remove/customize items —
names, tiers, descriptions, and icons. No code changes needed; just rebuild.

Each item:
  {
    "id":   "unique_id",          // stable, unique; inventory references this
    "name": "Display Name",
    "tier": "E",                  // one of: E D C B A S
    "icon": "crown.fill",         // an SF Symbol name (optional; defaults to a cube)
    "description": "Shown when you tap the item or open a chest."
  }

Notes:
- The 6 entries currently in items.json are SAMPLES — replace them.
- Chests roll a TIER first (weighted by chest type), then pick a random item
  of that tier. If a rolled tier has no items, the system falls back to any
  available item. So include at least one item per tier you want droppable.
- Edits take effect on the next build (the file is bundled into the app).
