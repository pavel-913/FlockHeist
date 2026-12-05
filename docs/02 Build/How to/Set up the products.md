---
tags: [build, howto]
---

# Set up the products

Three Robux products: two passes and one developer product. Until an Id is set, its shop card reads "Coming soon". Code: `ShopService`; numbers: `Config.Products`. See [[Architecture]] "How cosmetics and purchases work".

## 1. Create the two passes

1. Open [Creator Hub](https://create.roblox.com/dashboard/creations), pick the **Flock Heist** experience.
2. Left menu: **Monetization > Passes**. Click **Create a Pass**.
3. Name **Fancy Flock**, description "5 flight trails and 5 collar colours. Looks only.", upload an icon (512 x 512). Create.
4. Open the pass, **Sales** tab: switch **Item for Sale** on, set the price, save.
5. Copy the pass Id (the number in the pass URL, or the ⋯ menu > Copy Asset ID).
6. Repeat for **Squawk Pack** ("4 new squawk sounds. Sound only.").

## 2. Create the developer product

1. **Monetization > Developer Products > Create a Developer Product**.
2. Name **Feast for All**, description "Your next match is a feast: everyone who scores gets +50% XP and Feathers.", icon, price. Create.
3. Copy its Product Id.

## 3. Paste the Ids

In `src/ReplicatedStorage/FlockHeist/Config.luau`, `Config.Products`:

```lua
FancyFlock = { Kind = "Pass", Id = <Fancy Flock pass Id>, ... },
SquawkPack = { Kind = "Pass", Id = <Squawk Pack pass Id>, ... },
FeastForAll = { Kind = "Product", Id = <Feast for All product Id>, ... },
```

Save (Rojo syncs), playtest, check the Shop shows the prices read from Roblox. Commit.

## 4. Test a purchase safely

- **In Studio**: buying from a prompt is a test purchase; no Robux are charged. Press the price on a Shop card, confirm, and check: a pass card turns "Owned" and its items unlock in the Bird tab; for Feast for All, "Feasts waiting" goes up by one and the output shows `Analytics ... buy_done`. Studio saves go to the Studio store, never the live one.
- **Without products at all**: admin panel (F2) > Progress > "Pretend I own Fancy Flock", "Pretend I own Squawk Pack" (this server only, never saved) and "Give me a feast token" (saved).
- **Live**: do not test with real Robux on the public game. If you must, buy once yourself, then check the Shop and the server output (F9). Refunds are not automatic.

## Rules

- Prices are never typed in Config; the shop reads them from Roblox.
- Nothing sold may change a match: no Lift, speed, Grip, locks, shields, eat times or score. A new product needs a check against this before it ships.
