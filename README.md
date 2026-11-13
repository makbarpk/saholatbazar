# Saholat Bazar Systems 1.3.1

One plugin for the whole Saholat Bazar platform. It replaces eight separate plugins, which now run as **modules**:

| Module | Replaces | Version merged |
|---|---|---|
| Wallet | SB Reseller Wallet (Wallet by Saholat Bazar) | 1.10.4 |
| MultiVendor Marketplace | Saholat Bazar MultiVendor | 0.22.0 |
| Profit & Loss | SB Profit & Loss | 1.3.0 |
| Reseller Checkout | Saholat Bazar Reseller Checkout | 1.5.1 |
| Reseller Dropship | Reseller Dropship by Saholat Bazar | 0.5.1 |
| Courier Tracking | SB Courier Tracking | 2.2.1 |
| Support Tickets | SB Support Tickets | 1.1.1 |
| Staff Manager | Staff Manager for WooCommerce | 2.2.0 |

The module code is the original code of each plugin. Only the start-up lines moved into `modules/<name>/module.php`.
Since 1.1.0 the **SB Reseller Wallet** plugin is the **Wallet** module. Keep the module switched on: MultiVendor and Reseller Dropship use it.
Since 1.2.0 **SB Courier Tracking** is the **Courier Tracking** module and **SB Support Tickets** is the **Support Tickets** module. Keep Courier Tracking switched on: MultiVendor, Reseller Checkout and Reseller Dropship use it for live courier status and the COD amount.
Since 1.3.0 **Staff Manager for WooCommerce** is the **Staff Manager** module.

## One menu for all dashboards

Click **SB Systems**: the Dashboards screen opens with one card per module, and the left menu lists only the modules: Vendors Dashboard, Profit & Loss Dashboard, Dropshipping Dashboard, Checkout Dashboard, Wallet, Courier Tracking, Support Tickets, Staff Manager (then Modules and Data Merge). Click a module and its original screen opens with a navigation bar on top that holds its other screens (for Vendors: Vendors, Settlements, Returns, Pickups and so on). The old separate "Saholat Bazar", "Profit & Loss", "Wallet by Saholat Bazar", "Support Tickets" and "Staff Manager" top-level menus are hidden for administrators. Support agents and supervisors who are not administrators keep their own "Support Tickets" menu, exactly as before. Courier Tracking also stays under WooCommerce -> Courier Tracking.

## Switching over (one time)

1. Upload and activate **Saholat Bazar Systems**. The old plugins can stay active for now. Their modules wait ("standby") so nothing is charged or credited twice.
2. Open **SB Systems -> Modules**. Click **Merge all data & switch off all old plugins**. This runs the data check first, then deactivates the old plugins.
3. Check the site (reseller checkout, vendor dashboard, Profit & Loss). When happy, delete the old plugins from the Plugins page. Do not re-activate them: they use the same class names as the modules and WordPress will refuse.

## Data: how old data reaches the new plugin

* The modules use the **same database tables and option names** as the old plugins (`wp_sbw_*`, `wp_sbmv_*`, `wp_sbpl_*`, `wp_sbrc_*`, `wp_sbst_*`, options starting `sbw_`, `woocommerce_sbw_`, `sbmv_`, `sbpl_`, `sbrc_`, `sbrd_`, `sbct_`, `sbst_`, `sm_roles`, `sm_settings`). So on your site all old data is available the moment a module starts. Nothing is copied and nothing is duplicated.
* Order, product and user meta (for example `_sbmv_payment_mode`, `sbrd_customers`, `_sbw_wallet_paid`, `sbw_accounts`, the tracking numbers in `_sbct_manual` and `_leopards_cn`) stays on the orders, products and users themselves. Wallet receipts and payment slips stay in the uploads folder (`sbw-receipts`, `sbw-payout-slips` and so on); nothing was ever stored inside the old plugin folder.
* **SB Systems -> Data Merge** shows every table (source rows, rows now, not yet copied) and keeps a history of all checks.
* If the old tables are under another database prefix (restored copy, staging), set the prefix under **Data source**. The check then copies the missing rows and settings. "Add missing" never changes existing rows. "Replace" overwrites rows with the same ID and makes a backup copy of each table first.

## The check repeats by itself

The safe check (add missing rows, repair missing tables, count everything) runs:

* once after activation,
* on the first admin page after the plugin is **updated**,
* on the first admin page after a module is **added, removed, updated, switched on/off**, or after an old plugin is switched off,
* once a day (WP-Cron).

Each run is written to the history on the Data Merge page. Problems show as an admin notice.

## Adding another module later

1. Create `modules/<your-module>/` with a `module.json` and `module.php` (templates in `docs/new-module-template/`).
2. In `module.json` list the module's `tables` (table names without the site prefix, for example `mym_items`), `option_prefixes`, `usermeta_prefixes`, `postmeta_prefixes`.
3. Upload the new plugin version. The module is detected automatically, loaded, and its data is included in the next check, which runs by itself. To bring data from a plugin it replaces, fill in `legacy` (plugin file name and a constant that plugin defines) so the module waits while that plugin is active.

`module.json` fields: `id`, `name`, `version`, `description`, `order`, `entry`, `legacy{name,file,constant,class}`, `requires[]`, `schema`, `activate`, `deactivate` (callables as `function_name` or `Class::method`), `tables[]`, `option_prefixes[]`, `usermeta_prefixes[]`, `postmeta_prefixes[]`, `admin_links[]`.

## Wallet: switching over from SB Reseller Wallet

1. Upload Saholat Bazar Systems 1.1.0 over 1.0.4 (the old wallet plugin can stay active for now; the Wallet module waits).
2. Open **SB Systems -> Modules** and click **Merge data & switch off old plugin** on the Wallet row.
3. Check **SB Systems -> Wallet -> Wallets**: the same balances and history as before. Then delete the old "SB Reseller Wallet" plugin from the Plugins page (it has no uninstall step, so no wallet data is deleted).

## Courier Tracking and Support Tickets: switching over (1.2.0)

1. Upload Saholat Bazar Systems 1.2.0 over 1.1.1. The old "SB Courier Tracking" and "SB Support Tickets" plugins can stay active for now; their modules wait.
2. Open **SB Systems -> Modules** and click **Merge data & switch off old plugin** on the Courier Tracking row and on the Support Tickets row (or the "all" button).
3. Check the data:
   * **Courier Tracking**: the same couriers, tracking page and COD rules (`sbct_couriers`, `sbct_page_url`, `sbct_cod_rules`), and the same tracking numbers on every order. The shortcodes `[courier_tracking]` and `[leopards_tracking]` keep working.
   * **Support Tickets**: the same tickets, replies, internal notes, teams and members (`wp_sbst_tickets`, `wp_sbst_replies`, `wp_sbst_teams`, `wp_sbst_members`) and settings (`sbst_settings`). The existing "Support Tickets" page is used again; no second page is created.
4. Delete the two old plugins from the Plugins page. Neither has an uninstall step, so no data is deleted.

## Staff Manager: adding staff and choosing what they may do (1.3.0)

Open **SB Systems -> Staff Manager**.

1. **Roles & Permissions**: the screen shows the "Create a new role" form, and below it only the names of your saved roles. Click a name to see what that role can do and who has it, and to change it or add more permissions. To create one, type a name (for example "Order desk") and tick, per area, what it may do: Products, Orders, Customers, Coupons, Shipments, Vendors & approvals, Reports, each with Read / Write / Edit / Delete own / Delete any (quick presets: Read only, Write + Read, Everything ...). Also choose whether the role may open wp-admin. The role is saved and can be given to any staff member later; changing it changes it for everyone who has it.
2. **Add Staff**: enter username, email, name, (optional) password and pick the role. The login details can be emailed and are shown once on screen.
3. **Staff**: change a person's role, disable / enable, reset the password or delete.

Staff log in on the **Staff Dashboard** page (`[staff_dashboard]`) and see only the tabs their role allows.

Switching over from the old plugin: upload 1.3.0, then **SB Systems -> Modules -> Merge data & switch off old plugin** on the Staff Manager row. Your saved roles (`sm_roles`), settings (`sm_settings`), staff members (users marked `sm_staff`), their roles and the existing Staff Dashboard page are used as they are; the starter roles are only created on a site that has no roles saved yet. Then delete the old plugin (it has no uninstall step).

Tip: to put staff on Support Tickets teams, open **Support Tickets -> Settings -> Who can be on a team** and tick the Staff Manager roles.

## How the Reseller Checkout and Reseller Dropship modules work together

Same as the two separate plugins did: when Reseller Checkout runs, it enters and credits reseller profit (after the 4% COD charge); Reseller Dropship reports it (dashboard, ledger, order page) and its own margin checkout stays off. Nothing is added twice.

## Folder layout

```
saholat-bazar-systems.php     start-up
includes/                     module loader, Data Merge engine, update check, admin screens
modules/wallet/               Wallet 1.10.4 (was SB Reseller Wallet)
modules/multivendor/          MultiVendor 0.22.0
modules/profit-loss/          Profit & Loss 1.3.0
modules/reseller-checkout/    Reseller Checkout 1.5.1
modules/reseller-dropship/    Reseller Dropship 0.5.1
modules/courier-tracking/     Courier Tracking 2.2.1 (was SB Courier Tracking)
modules/support-tickets/      Support Tickets 1.1.1 (was SB Support Tickets)
modules/staff-manager/        Staff Manager 2.2.0 (was Staff Manager for WooCommerce)
docs/                         template for new modules; each module keeps its own docs/ (changelog, setup, testing)
```
