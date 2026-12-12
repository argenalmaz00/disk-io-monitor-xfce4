#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════
#  Установка Disk I/O Monitor (xfce4-genmon)
#  Скрипты ставятся в /usr/local/bin, элемент на панель XFCE
#  добавляется автоматически (если XFCE найден)
# ═══════════════════════════════════════════════════════════
set -e

BIN_MAIN="/usr/local/bin/disk-io-monitor"
BIN_CFG="/usr/local/bin/disk-io-monitor-settings"

echo "═══════════════════════════════════════════════════"
echo "  💾  Disk I/O Monitor — установка"
echo "═══════════════════════════════════════════════════"
echo ""

# ── 1. Зависимости ──────────────────────────────
echo "▶ [1/5] Проверка зависимостей..."

# Python3
python3 --version &>/dev/null && echo "  ✓ Python3" || { echo "  ✗ Python3 не найден!"; exit 1; }

# pycairo — для рендера PNG-баров
if python3 -c "import cairo" 2>/dev/null; then
    echo "  ✓ pycairo"
else
    echo "  ⚙  Устанавливаю pycairo..."
    if command -v apt-get &>/dev/null; then
        sudo apt-get install -y python3-cairo
    elif command -v pacman &>/dev/null; then
        sudo pacman -S --noconfirm python-cairo
    elif command -v dnf &>/dev/null; then
        sudo dnf install -y python3-cairo
    else
        pip3 install pycairo --break-system-packages
    fi
fi

# python3-gi — для диалога настроек
if python3 -c "import gi" 2>/dev/null; then
    echo "  ✓ python3-gi (PyGObject)"
else
    echo "  ⚙  Устанавливаю python3-gi..."
    if command -v apt-get &>/dev/null; then
        sudo apt-get install -y python3-gi gir1.2-gtk-3.0
    elif command -v pacman &>/dev/null; then
        sudo pacman -S --noconfirm python-gobject
    elif command -v dnf &>/dev/null; then
        sudo dnf install -y python3-gobject gtk3
    fi
fi

# xfce4-genmon-plugin
if dpkg -l xfce4-genmon-plugin &>/dev/null 2>&1 || \
   pacman -Qq xfce4-genmon-plugin &>/dev/null 2>&1 || \
   rpm -q xfce4-genmon-plugin &>/dev/null 2>&1; then
    echo "  ✓ xfce4-genmon-plugin"
else
    echo "  ⚙  Устанавливаю xfce4-genmon-plugin..."
    if command -v apt-get &>/dev/null; then
        sudo apt-get install -y xfce4-genmon-plugin
    elif command -v pacman &>/dev/null; then
        sudo pacman -S --noconfirm xfce4-genmon-plugin
    elif command -v dnf &>/dev/null; then
        sudo dnf install -y xfce4-genmon-plugin
    else
        echo "  ⚠  Установи вручную: xfce4-genmon-plugin"
    fi
fi

# ── 2. Копирование скриптов ──────────────────────
echo ""
echo "▶ [2/5] Установка скриптов..."

sudo install -m 755 disk-io-monitor          "$BIN_MAIN"
sudo install -m 755 disk-io-monitor-settings "$BIN_CFG"
echo "  ✓ $BIN_MAIN"
echo "  ✓ $BIN_CFG"

# ── 3. Тест ──────────────────────────────────────
echo ""
echo "▶ [3/5] Тест запуска..."
OUTPUT=$(python3 "$BIN_MAIN" 2>&1 || true)
if echo "$OUTPUT" | grep -q "<img>\|<txt>"; then
    echo "  ✓ Скрипт работает"
    echo "  ℹ  Вывод:"
    echo "$OUTPUT" | head -3 | sed 's/^/     /'
else
    echo "  ✗ Ошибка:"
    echo "$OUTPUT"
    exit 1
fi

# ── 4. Элемент на панель XFCE ────────────────────
echo ""
echo "▶ [4/5] Элемент на панель XFCE..."
if command -v xfce4-panel &>/dev/null && command -v xfconf-query &>/dev/null; then
    # Настройка пишется в конфиг текущего пользователя, поэтому при запуске
    # через sudo передаём её обратно владельцу вместе с сессией (DISPLAY/DBus).
    if [ "$(id -u)" = "0" ] && [ -n "${SUDO_USER:-}" ]; then
        TARGET_USER="$SUDO_USER"
    else
        TARGET_USER="$(id -un)"
    fi
    TARGET_UID="$(id -u "$TARGET_USER")"
    # Если переменная сессии не дошла до скрипта — берём стандартный сокет.
    DBUS_ADDR="${DBUS_SESSION_BUS_ADDRESS:-unix:path=/run/user/$TARGET_UID/bus}"

    if [ "$TARGET_USER" != "$(id -un)" ]; then
        sudo -u "$TARGET_USER" -H env \
            DISPLAY="$DISPLAY" \
            XAUTHORITY="${XAUTHORITY:-$HOME/.Xauthority}" \
            DBUS_SESSION_BUS_ADDRESS="$DBUS_ADDR" \
            XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$TARGET_UID}" \
            "$BIN_MAIN" --setup-panel || true
    else
        DBUS_SESSION_BUS_ADDRESS="$DBUS_ADDR" "$BIN_MAIN" --setup-panel || true
    fi
else
    echo "  ⚠  XFCE не найден — пропускаю, добавь элемент вручную"
fi

# ── 5. Инструкция ────────────────────────────────
echo ""
echo "▶ [5/5] Готово!"
echo ""
echo "═══════════════════════════════════════════════════"
echo "  ✅  Установка завершена"
echo ""
echo "  📊  На панели:"
echo "      sda1 || sda2 || nvme0n1p1 ||"
echo "      (имя партиции + 2 бара: чтение │ запись)"
echo "      Рамка бара = максимум (100%), тонкая линия = 50%"
echo ""
echo "  🖱  Клик по виджету — настройки."
echo "     Там же кнопка «➕ На панель»: добавит или починит"
echo "     элемент Generic Monitor и перезапустит панель."
echo ""
echo "  ⚙  Режим отображения (в настройках):"
echo "      • Партиции (по умолчанию) — sda1, sda2, nvme0n1p1"
echo "      • Диски                   — sda, nvme0n1"
echo "      • Диски и партиции        — всё сразу"
echo ""
echo "  📈  В tooltip показывается:"
echo "      • Полное имя диска и его устройство (/dev/...)"
echo "      • Цветные прогресс-бары Read / Write / Total"
echo "      • % чтения, записи и общей загрузки (busy time)"
echo "      • Скорость (MB/s, KB/s и т.д.)"
echo ""
echo "  💡  Повторный запуск install.sh безопасен:"
echo "      уже настроенный элемент он не трогает."
echo "═══════════════════════════════════════════════════"
