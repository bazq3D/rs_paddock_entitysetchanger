# rs_paddock_entitysetchanger

An advanced, premium, and resource-optimized in-game Interior Entity Set Manager and Editor for FiveM. It allows administrators to dynamically customize MLO interior layouts and styles directly in-game.

## 🌟 Features

*   **100% Standalone:** No framework (QB-Core, ESX, Qbox, etc.) or target system dependencies.
*   **Coordinate-Based Loader:** Automatically applies entity sets as soon as the MLO streams/loads into player memory (no player-distance calculations or entrance triggers required).
*   **Persistent Styles:** Saves styling configurations to a JSON database (`data/interiors.json`) that persists across server restarts.
*   **Self-Healing Logic:** Dynamic coordinates mapping protects against interior ID shifts after map updates.
*   **Premium Web UI:** Clean, modern NUI (responsively scaled for resolutions from 720p to 4K).

## ⚙️ Configuration (`config.lua`)

Extremely simple configuration:
*   `Config.Debug`: Toggles debug console output.
*   `Config.Locale`: Sets default language (default `'en'`).
*   `Config.UseAcePermissions`: Restricts menu access using ACE checks.
*   `Config.AcePermissions`: Customizable list of allowed ACE permission nodes.
*   `Config.CommandName`: Command to open the UI (default `paddock_entityset`).
*   `Config.Presets`: Preconfigured paddock coordinates and default styles.

## 📋 Commands & Permissions

*   **Command:** `/paddock_entityset` opens the editor interface.
*   **Permissions Setup:** Secure access is handled natively via ACE. Add the following to your `server.cfg`:

```ini
# 1. Grant paddock permission to admin group
add_ace group.admin "rs_paddock.entityset" allow

# 2. Add admin identifiers to group.admin (examples)
add_principal identifier.fivem:530821 group.admin #bazq
add_principal identifier.discord:345199311820292097 group.admin #bazq
add_principal identifier.license:YOUR_HEX_HERE group.admin
```

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](file:///d:/bazq/basez/txData/Qbox_4AEC51.base/resources/%5Bretrostore%5D/rs_paddock_entitysetchanger/LICENSE) file for details. Created by **bazq**.

